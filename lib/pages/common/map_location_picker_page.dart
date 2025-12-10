import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:amap_flutter_map/amap_flutter_map.dart';
import 'package:amap_flutter_base/amap_flutter_base.dart';
import 'package:http/http.dart' as http;
import 'package:starfood_merchant/config/amap_config.dart';
import 'package:starfood_merchant/services/location_service.dart';

/// 地图选址页面（美团样式）
class MapLocationPickerPage extends StatefulWidget {
  final double? initialLongitude;
  final double? initialLatitude;
  final String? initialAddress;
  final String? initialCity;
  final String? initialDistrict;
  final String? initialDetailAddress;

  const MapLocationPickerPage({
    Key? key,
    this.initialLongitude,
    this.initialLatitude,
    this.initialAddress,
    this.initialCity,
    this.initialDistrict,
    this.initialDetailAddress,
  }) : super(key: key);

  @override
  State<MapLocationPickerPage> createState() => _MapLocationPickerPageState();
}

class _MapLocationPickerPageState extends State<MapLocationPickerPage>
    with WidgetsBindingObserver {
  AMapController? _mapController;
  final LocationService _locationService = Get.find<LocationService>();

  // 默认位置（广州天环广场）
  static const double _defaultLatitude = 23.132257;
  static const double _defaultLongitude = 113.324701;

  // 当前选中的位置
  double _currentLatitude = _defaultLatitude;
  double _currentLongitude = _defaultLongitude;
  String _currentProvince = '';
  String _currentCity = '';
  String _currentDistrict = '';
  String _currentStreet = '';

  // 详细地址输入
  final TextEditingController _detailAddressController =
      TextEditingController();

  // POI搜索结果
  List<Map<String, dynamic>> _poiList = [];

  // 加载状态
  bool _isLoading = true;
  bool _isRelocating = false;

  // 地图是否已创建
  bool _mapCreated = false;
  LatLng? _pendingCameraPosition;

  // 地图是否正在拖动
  bool _isMapDragging = false;

  // 定位是否完成（用于控制地图初始化）
  bool _locationReady = false;

  // 地址搜索结果
  List<Map<String, dynamic>> _addressSearchResults = [];
  bool _isSearchingAddress = false;

  // 详细地址输入框焦点
  final FocusNode _detailAddressFocusNode = FocusNode();
  String _lastSearchedAddress = '';

  // 记录键盘状态
  bool _isKeyboardVisible = false;

  // 是否是程序自动移动地图（而非用户拖动）
  bool _isProgrammaticMove = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _initData();
    _initLocation();
    // 监听详细地址输入框焦点变化
    _detailAddressFocusNode.addListener(_onDetailAddressFocusChange);
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    // 监听键盘显示/隐藏
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final bottomInset = MediaQuery.of(context).viewInsets.bottom;
      final keyboardVisible = bottomInset > 0;
      
      if (_isKeyboardVisible && !keyboardVisible) {
        // 键盘从显示变为隐藏，触发地址搜索
        _onKeyboardHidden();
      }
      _isKeyboardVisible = keyboardVisible;
    });
  }

  /// 键盘隐藏时触发
  void _onKeyboardHidden() {
    if (_detailAddressFocusNode.hasFocus) {
      _detailAddressFocusNode.unfocus();
    } else {
      // 如果已经失去焦点，直接触发搜索
      final currentText = _detailAddressController.text.trim();
      if (currentText.isNotEmpty && currentText != _lastSearchedAddress) {
        _lastSearchedAddress = currentText;
        _searchAndLocateByAddress(currentText);
      }
    }
  }

  /// 详细地址输入框焦点变化
  void _onDetailAddressFocusChange() {
    if (!_detailAddressFocusNode.hasFocus) {
      // 失去焦点时，如果内容有变化则搜索
      final currentText = _detailAddressController.text.trim();
      if (currentText.isNotEmpty && currentText != _lastSearchedAddress) {
        _lastSearchedAddress = currentText;
        _searchAndLocateByAddress(currentText);
      }
    }
  }

  /// 根据地址搜索并定位
  Future<void> _searchAndLocateByAddress(String keyword) async {
    if (keyword.isEmpty || _currentCity.isEmpty) return;

    setState(() => _isSearchingAddress = true);

    try {
      final searchKeyword = '$_currentCity$_currentDistrict$keyword';
      final url = Uri.parse(
        'https://restapi.amap.com/v3/place/text?'
        'key=${AMapConfig.webKey}'
        '&keywords=$searchKeyword'
        '&city=$_currentCity'
        '&citylimit=true'
        '&offset=5'
        '&page=1'
        '&extensions=all',
      );

      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == '1' && data['pois'] != null) {
          final results = List<Map<String, dynamic>>.from(data['pois']);
          setState(() {
            _addressSearchResults = results;
          });

          // 如果有搜索结果，移动到第一个结果的位置
          if (results.isNotEmpty) {
            final firstPoi = results.first;
            final location = firstPoi['location']?.toString().split(',');
            if (location != null && location.length == 2) {
              final lng = double.tryParse(location[0]) ?? _currentLongitude;
              final lat = double.tryParse(location[1]) ?? _currentLatitude;

              setState(() {
                _currentLatitude = lat;
                _currentLongitude = lng;
              });

              _isProgrammaticMove = true;
              _mapController?.moveCamera(CameraUpdate.newLatLng(LatLng(lat, lng)));
            }
          }
        }
      }
    } catch (e) {
      print('地址搜索失败: $e');
    }

    setState(() => _isSearchingAddress = false);
  }

  void _initData() {
    if (widget.initialDetailAddress != null) {
      _detailAddressController.text = widget.initialDetailAddress!;
    }
    if (widget.initialCity != null) {
      _currentCity = widget.initialCity!;
    }
    if (widget.initialDistrict != null) {
      _currentDistrict = widget.initialDistrict!;
    }
  }

  /// 初始化定位
  Future<void> _initLocation() async {
    setState(() => _isLoading = true);

    if (widget.initialLatitude != null && widget.initialLongitude != null) {
      _currentLatitude = widget.initialLatitude!;
      _currentLongitude = widget.initialLongitude!;
      await _reverseGeocode(_currentLatitude, _currentLongitude);
      await _searchNearbyPOI();
    } else {
      await _doLocate();
    }

    setState(() {
      _isLoading = false;
      _locationReady = true; // 定位完成，可以显示地图
    });
  }

  /// 重新定位
  Future<void> _relocate() async {
    setState(() => _isRelocating = true);
    await _doLocate(forceRefresh: true); // 强制刷新定位
    setState(() => _isRelocating = false);
  }

  /// 执行定位
  /// [forceRefresh] 是否强制刷新，默认false使用缓存
  Future<void> _doLocate({bool forceRefresh = false}) async {
    try {
      print('开始获取定位... forceRefresh=$forceRefresh');
      final locationData =
          await _locationService.getLocationInfo(forceRefresh: forceRefresh);
      print('定位结果: $locationData');

      final lat = locationData['latitude'];
      final lng = locationData['longitude'];

      if (lat != null && lng != null && lat != 0.0 && lng != 0.0) {
        _currentLatitude = lat is double
            ? lat
            : double.tryParse(lat.toString()) ?? _defaultLatitude;
        _currentLongitude = lng is double
            ? lng
            : double.tryParse(lng.toString()) ?? _defaultLongitude;
        _currentProvince = locationData['province']?.toString() ?? '';
        _currentCity = locationData['city']?.toString() ?? '';
        _currentDistrict = locationData['district']?.toString() ?? '';
        _currentStreet = locationData['street']?.toString() ?? '';
        print('定位成功: 经度=$_currentLongitude, 纬度=$_currentLatitude');
      } else {
        print('定位数据无效，使用默认位置');
        _currentLatitude = _defaultLatitude;
        _currentLongitude = _defaultLongitude;
        await _reverseGeocode(_currentLatitude, _currentLongitude);
      }

      _moveCameraToCurrentLocation();
      await _searchNearbyPOI();
    } catch (e) {
      print('定位失败: $e，使用默认位置');
      _currentLatitude = _defaultLatitude;
      _currentLongitude = _defaultLongitude;
      await _reverseGeocode(_currentLatitude, _currentLongitude);
      await _searchNearbyPOI();
    }
  }

  /// 移动地图到当前位置
  void _moveCameraToCurrentLocation() {
    final targetPosition = LatLng(_currentLatitude, _currentLongitude);
    if (_mapCreated && _mapController != null) {
      _mapController!.moveCamera(CameraUpdate.newLatLng(targetPosition));
    } else {
      _pendingCameraPosition = targetPosition;
    }
  }

  /// 搜索附近POI
  Future<void> _searchNearbyPOI() async {
    try {
      final url = Uri.parse(
        'https://restapi.amap.com/v3/place/around?'
        'key=${AMapConfig.webKey}'
        '&location=$_currentLongitude,$_currentLatitude'
        '&radius=500'
        '&types=商务住宅|餐饮服务|生活服务'
        '&offset=10'
        '&page=1'
        '&extensions=all',
      );

      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == '1' && data['pois'] != null) {
          setState(() {
            _poiList = List<Map<String, dynamic>>.from(data['pois']);
          });
        }
      }
    } catch (e) {
      print('搜索POI失败: $e');
    }
  }

  /// 逆地理编码
  Future<void> _reverseGeocode(double lat, double lng) async {
    try {
      final url = Uri.parse(
        'https://restapi.amap.com/v3/geocode/regeo?'
        'key=${AMapConfig.webKey}'
        '&location=$lng,$lat'
        '&extensions=base',
      );

      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == '1' && data['regeocode'] != null) {
          final regeocode = data['regeocode'];
          final addressComponent = regeocode['addressComponent'];
          if (addressComponent != null) {
            setState(() {
              _currentProvince = addressComponent['province']?.toString() ?? '';
              _currentCity = addressComponent['city']?.toString() ?? '';
              if (_currentCity.isEmpty) {
                _currentCity = _currentProvince; // 直辖市
              }
              _currentDistrict = addressComponent['district']?.toString() ?? '';
              _currentStreet =
                  addressComponent['streetNumber']?['street']?.toString() ?? '';
            });
          }
        }
      }
    } catch (e) {
      print('逆地理编码失败: $e');
    }
  }

  /// 使用POI
  void _usePOI(Map<String, dynamic> poi) {
    final location = poi['location']?.toString().split(',');
    if (location != null && location.length == 2) {
      final lng = double.tryParse(location[0]) ?? _currentLongitude;
      final lat = double.tryParse(location[1]) ?? _currentLatitude;

      // 获取省市区
      final pname = poi['pname']?.toString() ?? '';
      final cityname = poi['cityname']?.toString() ?? '';
      final adname = poi['adname']?.toString() ?? '';
      // 获取详细地址（街道+门牌号+POI名称）
      final address = poi['address']?.toString() ?? '';
      final name = poi['name']?.toString() ?? '';
      // 详细地址 = 街道地址 + POI名称
      final detailAddress = address.isNotEmpty ? '$address$name' : name;

      setState(() {
        _currentLatitude = lat;
        _currentLongitude = lng;
        _currentProvince = pname;
        _currentCity = cityname.isNotEmpty ? cityname : pname; // 直辖市
        _currentDistrict = adname;
        _currentStreet = address;
        _detailAddressController.text = detailAddress;
      });

      _mapController?.moveCamera(CameraUpdate.newLatLng(LatLng(lat, lng)));
    }
  }

  /// 确认选择
  void _confirmSelection() {
    if (_currentCity.isEmpty || _currentDistrict.isEmpty) {
      Get.snackbar('提示', '请选择所在城市');
      return;
    }
    if (_detailAddressController.text.isEmpty) {
      Get.snackbar('提示', '请填写详细地址');
      return;
    }

    final result = {
      'latitude': _currentLatitude,
      'longitude': _currentLongitude,
      'province': _currentProvince,
      'city': _currentCity,
      'district': _currentDistrict,
      'street': _currentStreet,
      'detailAddress': _detailAddressController.text,
      'fullAddress':
          '$_currentProvince$_currentCity$_currentDistrict${_detailAddressController.text}',
    };
    Get.back(result: result);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20.sp),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '填写文本地址',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading ? _buildSkeletonLoading() : _buildContent(),
    );
  }

  Widget _buildContent() {
    return Column(
      children: [
        // 顶部提示
        _buildTopTip(),
        // 地图区域（增大高度）
        Expanded(
          flex: 5,
          child: _buildMapArea(),
        ),
        // 底部表单区域
        Expanded(
          flex: 4,
          child: _buildBottomForm(),
        ),
      ],
    );
  }

  /// 顶部提示
  Widget _buildTopTip() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 16.w),
      color: const Color(0xFFFFF3E0),
      child: Text(
        '该定位只用于辅助文本填写，不用于审核',
        style: TextStyle(
          fontSize: 12.sp,
          color: const Color(0xFFFF6B35),
        ),
        textAlign: TextAlign.center,
      ),
    );
  }

  /// 地图区域
  Widget _buildMapArea() {
    // 定位未完成时显示加载状态
    if (!_locationReady) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const CircularProgressIndicator(color: Colors.blue),
            SizedBox(height: 16.h),
            Text('正在获取位置...',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey)),
          ],
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        // 点击地图区域收起键盘，触发地址搜索
        _detailAddressFocusNode.unfocus();
      },
      child: Stack(
        children: [
          AMapWidget(
          apiKey: AMapConfig.amapApiKeys,
          privacyStatement: AMapConfig.amapPrivacyStatement,
          initialCameraPosition: CameraPosition(
            target: LatLng(_currentLatitude, _currentLongitude),
            zoom: 16,
          ),
          onMapCreated: (controller) {
            _mapController = controller;
            _mapCreated = true;
            if (_pendingCameraPosition != null) {
              Future.delayed(const Duration(milliseconds: 300), () {
                _mapController?.moveCamera(
                    CameraUpdate.newLatLng(_pendingCameraPosition!));
                _pendingCameraPosition = null;
              });
            }
          },
          onCameraMove: (position) {
            if (!_isMapDragging) {
              setState(() {
                _isMapDragging = true;
              });
            }
          },
          onCameraMoveEnd: (position) async {
            // 如果是程序自动移动，不清空搜索结果
            if (_isProgrammaticMove) {
              setState(() {
                _isMapDragging = false;
                _isProgrammaticMove = false;
              });
              return;
            }
            setState(() {
              _isMapDragging = false;
              _currentLatitude = position.target.latitude;
              _currentLongitude = position.target.longitude;
              // 用户拖动结束时清空地址搜索结果，显示POI列表
              _addressSearchResults = [];
            });
            await _reverseGeocode(
                position.target.latitude, position.target.longitude);
            await _searchNearbyPOI();
          },
        ),
        // 中心点标记
        Center(
          child: Padding(
            padding: EdgeInsets.only(bottom: 20.h),
            child: Icon(
              Icons.location_on,
              color: Colors.blue,
              size: 36.sp,
            ),
          ),
        ),
        // POI列表悬浮弹窗（拖动时隐藏，没有地址搜索结果时显示）
        if (!_isMapDragging && _addressSearchResults.isEmpty && !_isSearchingAddress)
          Positioned(
            left: 16.w,
            right: 16.w,
            bottom: 10.h,
            child: _buildPOIList(),
          ),
        // 地址搜索结果（和POI列表同一位置）
        if (!_isMapDragging && (_addressSearchResults.isNotEmpty || _isSearchingAddress))
          Positioned(
            left: 16.w,
            right: 16.w,
            bottom: 10.h,
            child: _buildAddressSearchResultsInForm(),
          ),
        // 定位按钮
        Positioned(
          right: 16.w,
          bottom: 100.h,
          child: GestureDetector(
            onTap: () {
              _detailAddressFocusNode.unfocus();
              if (!_isRelocating) _relocate();
            },
            child: Container(
              width: 36.w,
              height: 36.w,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: _isRelocating
                  ? Padding(
                      padding: EdgeInsets.all(8.w),
                      child: const CircularProgressIndicator(
                        color: Colors.blue,
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(Icons.my_location, color: Colors.blue, size: 20.sp),
            ),
          ),
        ),
        ],
      ),
    );
  }

  /// 地址搜索结果（和POI列表同样式）
  Widget _buildAddressSearchResultsInForm() {
    // 搜索中状态
    if (_isSearchingAddress) {
      return Container(
        padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.15),
              blurRadius: 10,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            SizedBox(
              width: 16.sp,
              height: 16.sp,
              child: const CircularProgressIndicator(
                strokeWidth: 2,
                color: Colors.blue,
              ),
            ),
            SizedBox(width: 8.w),
            Text('正在搜索地址...',
                style: TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
          ],
        ),
      );
    }

    // 搜索结果列表（只显示2个）
    final displayResults = _addressSearchResults.take(2).toList();
    
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: displayResults.asMap().entries.map((entry) {
          final index = entry.key;
          final poi = entry.value;
          return _buildPOIItem(
            poi: poi,
            isLast: index == displayResults.length - 1,
            onTap: () => _selectAddressResult(poi),
          );
        }).toList(),
      ),
    );
  }

  /// 选择地址搜索结果
  void _selectAddressResult(Map<String, dynamic> poi) {
    final location = poi['location']?.toString().split(',');
    if (location != null && location.length == 2) {
      final lng = double.tryParse(location[0]) ?? _currentLongitude;
      final lat = double.tryParse(location[1]) ?? _currentLatitude;

      final address = poi['address']?.toString() ?? '';
      final name = poi['name']?.toString() ?? '';
      final detailAddress = address.isNotEmpty ? '$address$name' : name;

      setState(() {
        _currentLatitude = lat;
        _currentLongitude = lng;
        _detailAddressController.text = detailAddress;
        _lastSearchedAddress = detailAddress;
        _addressSearchResults = [];
      });

      _isProgrammaticMove = true;
      _mapController?.moveCamera(CameraUpdate.newLatLng(LatLng(lat, lng)));
      _searchNearbyPOI();
    }
  }

  /// POI列表（悬浮弹窗样式，只显示2个）
  Widget _buildPOIList() {
    // 如果有地址搜索结果，隐藏POI列表
    if (_addressSearchResults.isNotEmpty || _poiList.isEmpty) {
      return const SizedBox.shrink();
    }

    // 只取2个POI
    final displayList = _poiList.take(2).toList();

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.15),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: displayList.asMap().entries.map((entry) {
          final index = entry.key;
          final poi = entry.value;
          return _buildPOIItem(
            poi: poi,
            isLast: index == displayList.length - 1,
            onTap: () => _usePOI(poi),
          );
        }).toList(),
      ),
    );
  }

  /// 统一的POI列表项组件
  Widget _buildPOIItem({
    required Map<String, dynamic> poi,
    required bool isLast,
    required VoidCallback onTap,
  }) {
    final name = poi['name']?.toString() ?? '';
    final address =
        '${poi['pname'] ?? ''}${poi['cityname'] ?? ''}${poi['adname'] ?? ''}${poi['address'] ?? ''}';

    return Container(
      padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
      decoration: BoxDecoration(
        border: !isLast
            ? Border(bottom: BorderSide(color: Colors.grey[200]!, width: 0.5))
            : null,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                SizedBox(height: 4.h),
                Text(
                  address,
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ],
            ),
          ),
          SizedBox(width: 12.w),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(4),
              ),
              child: Text(
                '使用',
                style: TextStyle(fontSize: 12.sp, color: Colors.black87),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 底部表单
  Widget _buildBottomForm() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 所在城市
            _buildCityField(),
            SizedBox(height: 16.h),
            // 详细地址
            _buildDetailAddressField(),
            SizedBox(height: 24.h),
            // 完成按钮
            _buildConfirmButton(),
          ],
        ),
      ),
    );
  }

  /// 所在城市
  Widget _buildCityField() {
    return GestureDetector(
      onTap: () {
        _detailAddressFocusNode.unfocus();
        _showAreaPicker();
      },
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          border:
              Border(bottom: BorderSide(color: Colors.grey[200]!, width: 0.5)),
        ),
        child: Row(
          children: [
            RichText(
              text: TextSpan(
                children: [
                  TextSpan(
                    text: '所在城市',
                    style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                  ),
                  TextSpan(
                    text: '*',
                    style: TextStyle(fontSize: 14.sp, color: Colors.red),
                  ),
                ],
              ),
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Text(
                _currentCity.isNotEmpty && _currentDistrict.isNotEmpty
                    ? '$_currentProvince/$_currentCity/$_currentDistrict'
                    : '请选择',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: _currentCity.isNotEmpty
                      ? Colors.black87
                      : Colors.grey[400],
                ),
              ),
            ),
            Icon(Icons.chevron_right, size: 20.sp, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  /// 显示省市区选择器
  void _showAreaPicker() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _AreaPickerSheet(
        initialProvince: _currentProvince,
        initialCity: _currentCity,
        initialDistrict: _currentDistrict,
        onConfirm: (province, city, district) {
          setState(() {
            _currentProvince = province;
            _currentCity = city;
            _currentDistrict = district;
          });
        },
      ),
    );
  }

  /// 详细地址
  Widget _buildDetailAddressField() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            children: [
              TextSpan(
                text: '详细地址',
                style: TextStyle(fontSize: 14.sp, color: Colors.black87),
              ),
              TextSpan(
                text: '*',
                style: TextStyle(fontSize: 14.sp, color: Colors.red),
              ),
            ],
          ),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: _detailAddressController,
          focusNode: _detailAddressFocusNode,
          style: TextStyle(fontSize: 14.sp, color: Colors.black87),
          maxLines: 2,
          decoration: InputDecoration(
            hintText: '精确到道路、门牌号、单元室等',
            hintStyle: TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: const BorderSide(color: Colors.blue),
            ),
            contentPadding: EdgeInsets.all(12.w),
            suffixIcon: _detailAddressController.text.isNotEmpty
                ? IconButton(
                    icon: Icon(Icons.clear,
                        size: 18.sp, color: Colors.grey[400]),
                    onPressed: () {
                      _detailAddressController.clear();
                      setState(() {
                        _addressSearchResults = [];
                        _lastSearchedAddress = '';
                      });
                    },
                  )
                : null,
          ),
          onChanged: (value) => setState(() {}),
        ),
      ],
    );
  }

  /// 确认按钮
  Widget _buildConfirmButton() {
    final isValid = _currentCity.isNotEmpty &&
        _currentDistrict.isNotEmpty &&
        _detailAddressController.text.isNotEmpty;

    return SizedBox(
      width: double.infinity,
      height: 48.h,
      child: ElevatedButton(
        onPressed: isValid
            ? () {
                _detailAddressFocusNode.unfocus();
                _confirmSelection();
              }
            : null,
        style: ElevatedButton.styleFrom(
          backgroundColor: Colors.blue,
          disabledBackgroundColor: Colors.grey[300],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 0,
        ),
        child: Text(
          '完成',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
      ),
    );
  }

  /// 骨架屏
  Widget _buildSkeletonLoading() {
    return Column(
      children: [
        Container(
          height: 32.h,
          color: Colors.grey[200],
        ),
        Expanded(
          flex: 2,
          child: Container(
            color: Colors.grey[200],
            child: Center(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const CircularProgressIndicator(color: Colors.blue),
                  SizedBox(height: 16.h),
                  Text(
                    '正在获取定位...',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
                  ),
                ],
              ),
            ),
          ),
        ),
        Expanded(
          flex: 3,
          child: Container(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(height: 40.h, color: Colors.grey[200]),
                SizedBox(height: 16.h),
                Container(height: 40.h, color: Colors.grey[200]),
                SizedBox(height: 16.h),
                Container(height: 80.h, color: Colors.grey[200]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _detailAddressFocusNode.removeListener(_onDetailAddressFocusChange);
    _detailAddressFocusNode.dispose();
    _detailAddressController.dispose();
    super.dispose();
  }
}

/// 省市区选择器弹窗
class _AreaPickerSheet extends StatefulWidget {
  final String initialProvince;
  final String initialCity;
  final String initialDistrict;
  final Function(String province, String city, String district) onConfirm;

  const _AreaPickerSheet({
    Key? key,
    required this.initialProvince,
    required this.initialCity,
    required this.initialDistrict,
    required this.onConfirm,
  }) : super(key: key);

  @override
  State<_AreaPickerSheet> createState() => _AreaPickerSheetState();
}

class _AreaPickerSheetState extends State<_AreaPickerSheet> {
  String _selectedProvince = '';
  String _selectedCity = '';
  String _selectedDistrict = '';

  int _currentLevel = 0; // 0: 省, 1: 市, 2: 区

  List<Map<String, dynamic>> _provinces = [];
  List<Map<String, dynamic>> _cities = [];
  List<Map<String, dynamic>> _districts = [];

  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _selectedProvince = widget.initialProvince;
    _selectedCity = widget.initialCity;
    _selectedDistrict = widget.initialDistrict;
    _loadProvinces();
  }

  /// 加载省份列表
  Future<void> _loadProvinces() async {
    setState(() => _isLoading = true);
    try {
      final url = Uri.parse(
        'https://restapi.amap.com/v3/config/district?'
        'key=${AMapConfig.webKey}'
        '&keywords=中国'
        '&subdistrict=1'
        '&extensions=base',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == '1' && data['districts'] != null) {
          final districts = data['districts'] as List;
          if (districts.isNotEmpty && districts[0]['districts'] != null) {
            setState(() {
              _provinces =
                  List<Map<String, dynamic>>.from(districts[0]['districts']);
            });
          }
        }
      }
    } catch (e) {
      print('加载省份失败: $e');
    }
    setState(() => _isLoading = false);
  }

  /// 加载城市列表
  Future<void> _loadCities(String province) async {
    setState(() => _isLoading = true);
    try {
      final url = Uri.parse(
        'https://restapi.amap.com/v3/config/district?'
        'key=${AMapConfig.webKey}'
        '&keywords=$province'
        '&subdistrict=1'
        '&extensions=base',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == '1' && data['districts'] != null) {
          final districts = data['districts'] as List;
          if (districts.isNotEmpty && districts[0]['districts'] != null) {
            setState(() {
              _cities =
                  List<Map<String, dynamic>>.from(districts[0]['districts']);
            });
          }
        }
      }
    } catch (e) {
      print('加载城市失败: $e');
    }
    setState(() => _isLoading = false);
  }

  /// 加载区县列表
  Future<void> _loadDistricts(String city) async {
    setState(() => _isLoading = true);
    try {
      final url = Uri.parse(
        'https://restapi.amap.com/v3/config/district?'
        'key=${AMapConfig.webKey}'
        '&keywords=$city'
        '&subdistrict=1'
        '&extensions=base',
      );
      final response = await http.get(url);
      if (response.statusCode == 200) {
        final data = json.decode(response.body);
        if (data['status'] == '1' && data['districts'] != null) {
          final districts = data['districts'] as List;
          if (districts.isNotEmpty && districts[0]['districts'] != null) {
            setState(() {
              _districts =
                  List<Map<String, dynamic>>.from(districts[0]['districts']);
            });
          }
        }
      }
    } catch (e) {
      print('加载区县失败: $e');
    }
    setState(() => _isLoading = false);
  }

  /// 选择省份
  void _selectProvince(String name) {
    setState(() {
      _selectedProvince = name;
      _selectedCity = '';
      _selectedDistrict = '';
      _currentLevel = 1;
    });
    _loadCities(name);
  }

  /// 选择城市
  void _selectCity(String name) {
    setState(() {
      _selectedCity = name;
      _selectedDistrict = '';
      _currentLevel = 2;
    });
    _loadDistricts(name);
  }

  /// 选择区县
  void _selectDistrict(String name) {
    setState(() {
      _selectedDistrict = name;
    });
    // 选择完成，返回结果
    widget.onConfirm(_selectedProvince, _selectedCity, _selectedDistrict);
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
      ),
      child: Column(
        children: [
          // 标题栏
          _buildHeader(),
          // 已选择的层级
          _buildSelectedPath(),
          // 分割线
          Divider(height: 1, color: Colors.grey[200]),
          // 列表
          Expanded(child: _buildList()),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          const SizedBox(width: 24),
          Text(
            '所在地区',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          GestureDetector(
            onTap: () => Navigator.pop(context),
            child: Icon(Icons.close, size: 24.sp, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedPath() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: Row(
        children: [
          GestureDetector(
            onTap: () {
              setState(() {
                _currentLevel = 0;
              });
            },
            child: Text(
              _selectedProvince.isNotEmpty ? _selectedProvince : '请选择',
              style: TextStyle(
                fontSize: 14.sp,
                color: _currentLevel == 0 ? Colors.blue : Colors.black87,
                fontWeight:
                    _currentLevel == 0 ? FontWeight.w500 : FontWeight.normal,
              ),
            ),
          ),
          if (_selectedProvince.isNotEmpty) ...[
            SizedBox(width: 16.w),
            GestureDetector(
              onTap: () {
                if (_selectedProvince.isNotEmpty) {
                  setState(() {
                    _currentLevel = 1;
                  });
                  _loadCities(_selectedProvince);
                }
              },
              child: Text(
                _selectedCity.isNotEmpty ? _selectedCity : '请选择',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: _currentLevel == 1 ? Colors.blue : Colors.black87,
                  fontWeight:
                      _currentLevel == 1 ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
          ],
          if (_selectedCity.isNotEmpty) ...[
            SizedBox(width: 16.w),
            GestureDetector(
              onTap: () {
                if (_selectedCity.isNotEmpty) {
                  setState(() {
                    _currentLevel = 2;
                  });
                  _loadDistricts(_selectedCity);
                }
              },
              child: Text(
                _selectedDistrict.isNotEmpty ? _selectedDistrict : '请选择',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: _currentLevel == 2 ? Colors.blue : Colors.black87,
                  fontWeight:
                      _currentLevel == 2 ? FontWeight.w500 : FontWeight.normal,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 获取中文拼音首字母
  String _getPinyinFirstLetter(String chinese) {
    if (chinese.isEmpty) return '#';
    final code = chinese.codeUnitAt(0);
    // 非中文字符直接返回大写
    if (code < 0x4E00 || code > 0x9FA5) {
      return chinese[0].toUpperCase();
    }
    // 常用省市区首字母映射
    const Map<int, String> firstLetterMap = {
      0x5317: 'B', // 北
      0x4E0A: 'S', // 上
      0x5E7F: 'G', // 广
      0x6DF1: 'S', // 深
      0x5929: 'T', // 天
      0x89C2: 'G', // 观
      0x82B1: 'H', // 花
      0x6EAA: 'X', // 溪
      0x9633: 'Y', // 阳
      0x4E4C: 'W', // 乌
      0x5F53: 'D', // 当
      0x5E02: 'S', // 市
      0x533A: 'Q', // 区
      0x53BF: 'X', // 县
      0x9547: 'Z', // 镇
      0x4E1C: 'D', // 东
      0x4E2D: 'Z', // 中
      0x6C11: 'M', // 民
      0x6587: 'W', // 文
      0x5316: 'H', // 化
      0x53D1: 'F', // 发
      0x9AD8: 'G', // 高
      0x6E05: 'Q', // 清
      0x767D: 'B', // 白
      0x9F99: 'L', // 龙
      0x864E: 'H', // 虎
      0x6C34: 'S', // 水
      0x91D1: 'J', // 金
      0x6728: 'M', // 木
      0x571F: 'T', // 土
      0x706B: 'H', // 火
      0x5149: 'G', // 光
      0x5730: 'D', // 地
      0x4EBA: 'R', // 人
      0x548C: 'H', // 和
      0x5E73: 'P', // 平
      0x5B9A: 'D', // 定
      0x5174: 'X', // 兴
      0x5EFA: 'J', // 建
      0x8BBE: 'S', // 设
      0x5DE5: 'G', // 工
      0x4E1A: 'Y', // 业
      0x519C: 'N', // 农
      0x6751: 'C', // 村
      0x57CE: 'C', // 城
    };

    if (firstLetterMap.containsKey(code)) {
      return firstLetterMap[code]!;
    }

    // 使用Unicode范围估算拼音首字母
    final List<List<dynamic>> pinyinTable = [
      ['A', 0x554A],
      ['B', 0x5E03],
      ['C', 0x5693],
      ['D', 0x5566],
      ['E', 0x86FE],
      ['F', 0x5983],
      ['G', 0x5676],
      ['H', 0x54C8],
      ['J', 0x4E0C],
      ['K', 0x5494],
      ['L', 0x5783],
      ['M', 0x5452],
      ['N', 0x5514],
      ['O', 0x54E6],
      ['P', 0x5991],
      ['Q', 0x4E03],
      ['R', 0x5465],
      ['S', 0x4EE8],
      ['T', 0x4ED6],
      ['W', 0x5140],
      ['X', 0x5915],
      ['Y', 0x4E2B],
      ['Z', 0x5E00],
    ];

    for (int i = pinyinTable.length - 1; i >= 0; i--) {
      if (code >= (pinyinTable[i][1] as int)) {
        return pinyinTable[i][0] as String;
      }
    }
    return 'A';
  }

  Widget _buildList() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator(color: Colors.blue));
    }

    List<Map<String, dynamic>> items;
    String selectedName;
    void Function(String) onSelect;

    switch (_currentLevel) {
      case 0:
        items = _provinces;
        selectedName = _selectedProvince;
        onSelect = _selectProvince;
        break;
      case 1:
        items = _cities;
        selectedName = _selectedCity;
        onSelect = _selectCity;
        break;
      case 2:
        items = _districts;
        selectedName = _selectedDistrict;
        onSelect = _selectDistrict;
        break;
      default:
        items = [];
        selectedName = '';
        onSelect = (_) {};
    }

    if (items.isEmpty) {
      return Center(
        child:
            Text('暂无数据', style: TextStyle(fontSize: 14.sp, color: Colors.grey)),
      );
    }

    // 按拼音首字母分组
    final Map<String, List<Map<String, dynamic>>> grouped = {};
    for (var item in items) {
      final name = item['name']?.toString() ?? '';
      final firstLetter = _getPinyinFirstLetter(name);
      grouped.putIfAbsent(firstLetter, () => []).add(item);
    }
    final sortedKeys = grouped.keys.toList()..sort();

    return ListView.builder(
      itemCount: sortedKeys.length,
      itemBuilder: (context, index) {
        final key = sortedKeys[index];
        final groupItems = grouped[key]!;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 分组标题
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
              color: Colors.grey[100],
              width: double.infinity,
              child: Text(
                key,
                style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
              ),
            ),
            // 分组内容
            ...groupItems.map((item) {
              final name = item['name']?.toString() ?? '';
              final isSelected = name == selectedName;
              return InkWell(
                onTap: () => onSelect(name),
                child: Container(
                  width: double.infinity,
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                        bottom:
                            BorderSide(color: Colors.grey[100]!, width: 0.5)),
                  ),
                  child: Text(
                    name,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: isSelected ? Colors.blue : Colors.black87,
                    ),
                  ),
                ),
              );
            }).toList(),
          ],
        );
      },
    );
  }
}

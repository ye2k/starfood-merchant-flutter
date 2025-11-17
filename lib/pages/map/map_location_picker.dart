import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:amap_flutter_map/amap_flutter_map.dart';
import 'package:amap_flutter_location/amap_flutter_location.dart';
import 'package:amap_flutter_location/amap_location_option.dart';
import 'package:amap_flutter_base/amap_flutter_base.dart';
import 'package:permission_handler/permission_handler.dart';

class MapLocationPicker extends StatefulWidget {
  const MapLocationPicker({Key? key}) : super(key: key);

  @override
  State<MapLocationPicker> createState() => _MapLocationPickerState();
}

class _MapLocationPickerState extends State<MapLocationPicker> {
  AMapController? _mapController;
  final AMapFlutterLocation _locationPlugin = AMapFlutterLocation();
  
  // 地图中心坐标
  LatLng _centerPosition = const LatLng(23.125178, 113.280637); // 广州默认坐标
  
  // 选中的地址信息
  String _selectedCity = '';
  String _selectedAddress = '';
  String _selectedProvince = '';
  String _selectedDistrict = '';
  
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    _initLocation();
  }

  @override
  void dispose() {
    _locationPlugin.destroy();
    super.dispose();
  }

  // 初始化定位
  Future<void> _initLocation() async {
    // 申请定位权限
    if (await _checkPermissions()) {
      try {
        // 设置定位参数
        AMapLocationOption locationOption = AMapLocationOption(
          needAddress: true,
          onceLocation: false,
        );
        _locationPlugin.setLocationOption(locationOption);
        
        // 开始定位
        _locationPlugin.onLocationChanged().listen((Map<String, Object> result) {
          if (result['latitude'] != null && result['longitude'] != null) {
            setState(() {
              _centerPosition = LatLng(
                result['latitude'] as double,
                result['longitude'] as double,
              );
              _selectedCity = result['city']?.toString() ?? '';
              _selectedProvince = result['province']?.toString() ?? '';
              _selectedDistrict = result['district']?.toString() ?? '';
              _selectedAddress = result['street']?.toString() ?? '';
            });
            
            // 定位成功后停止定位
            _locationPlugin.stopLocation();
            
            // 移动地图到当前位置
            _mapController?.moveCamera(
              CameraUpdate.newLatLng(_centerPosition),
              animated: true,
            );
          }
        });
        
        _locationPlugin.startLocation();
      } catch (e) {
        print('定位初始化失败: $e');
      }
    }
  }

  // 检查并申请定位权限
  Future<bool> _checkPermissions() async {
    var status = await Permission.location.status;
    if (status.isGranted) {
      return true;
    }
    
    status = await Permission.location.request();
    return status.isGranted;
  }

  // 地图创建完成
  void _onMapCreated(AMapController controller) {
    setState(() {
      _mapController = controller;
    });
  }

  // 地图移动
  void _onCameraMove(CameraPosition position) {
    setState(() {
      _centerPosition = position.target;
    });
  }

  // 地图移动结束，进行逆地理编码
  void _onCameraMoveEnd(CameraPosition position) {
    _getAddressFromLatLng(position.target);
  }

  // 逆地理编码获取地址
  Future<void> _getAddressFromLatLng(LatLng latLng) async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 这里需要使用高德地图的逆地理编码API
      // 简化版本：使用location插件的地址信息
      // 实际项目中应该使用高德的Web服务API或者第三方地理编码服务
      
      // 模拟地址获取（实际项目中需要调用API）
      setState(() {
        _selectedAddress = '经度: ${latLng.longitude.toStringAsFixed(6)}, 纬度: ${latLng.latitude.toStringAsFixed(6)}';
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      print('获取地址失败: $e');
    }
  }

  // 完成选择
  void _confirmLocation() {
    Get.back(result: {
      'province': _selectedProvince,
      'city': _selectedCity,
      'district': _selectedDistrict,
      'address': _selectedAddress,
      'fullAddress': '$_selectedProvince$_selectedCity$_selectedDistrict$_selectedAddress',
      'latitude': _centerPosition.latitude,
      'longitude': _centerPosition.longitude,
    });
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
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // 地图
          AMapWidget(
            apiKey: const AMapApiKey(
              androidKey: '0f6cd2900a85c04f4b6cd985df4485a4',
              iosKey: '设置你的苹果key',
            ),
            privacyStatement: const AMapPrivacyStatement(
              hasContains: true,
              hasShow: true,
              hasAgree: true,
            ),
            initialCameraPosition: CameraPosition(
              target: _centerPosition,
              zoom: 16,
            ),
            onMapCreated: _onMapCreated,
            onCameraMove: _onCameraMove,
            onCameraMoveEnd: _onCameraMoveEnd,
          ),
          
          // 中心标记点
          Center(
            child: Container(
              margin: EdgeInsets.only(bottom: 40.h),
              child: Icon(
                Icons.location_on,
                size: 48.sp,
                color: const Color(0xFFFF6B35),
              ),
            ),
          ),
          
          // 顶部提示
          Positioned(
            top: 16.h,
            left: 16.w,
            right: 16.w,
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFFF3E0),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                '该定位只用于辅助文本填写，不用于审核',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: const Color(0xFFFF6B35),
                ),
              ),
            ),
          ),
          
          // 底部信息卡片
          Positioned(
            bottom: 0,
            left: 0,
            right: 0,
            child: Container(
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.grey.withOpacity(0.2),
                    spreadRadius: 0,
                    blurRadius: 10,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 提示文字
                  Row(
                    children: [
                      Icon(
                        Icons.push_pin,
                        size: 18.sp,
                        color: Colors.grey[600],
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '粘贴文本至此处，自动识别地址',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () {
                          // TODO: 实现粘贴文本识别地址功能
                        },
                        child: Text(
                          '粘贴并识别',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: const Color(0xFFFF6B35),
                          ),
                        ),
                      ),
                    ],
                  ),
                  
                  SizedBox(height: 16.h),
                  
                  // 所在城市
                  Row(
                    children: [
                      Text(
                        '所在城市',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                      Text(
                        ' *',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  GestureDetector(
                    onTap: () {
                      // TODO: 打开城市选择器
                    },
                    child: Container(
                      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            _selectedCity.isEmpty 
                                ? (_selectedProvince.isEmpty 
                                    ? '选择城市' 
                                    : '$_selectedProvince/$_selectedCity')
                                : '$_selectedProvince/$_selectedCity/$_selectedDistrict',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: _selectedCity.isEmpty ? Colors.grey[400] : Colors.black87,
                            ),
                          ),
                          Icon(Icons.arrow_forward_ios, size: 16.sp, color: Colors.grey[400]),
                        ],
                      ),
                    ),
                  ),
                  
                  SizedBox(height: 16.h),
                  
                  // 详细地址
                  Row(
                    children: [
                      Text(
                        '详细地址',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                      Text(
                        ' *',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey[300]!),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Text(
                      _selectedAddress.isEmpty ? '请移动地图选择位置' : _selectedAddress,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: _selectedAddress.isEmpty ? Colors.grey[400] : Colors.black87,
                      ),
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  
                  SizedBox(height: 8.h),
                  
                  Text(
                    '精确到道路、门牌号、单元室等',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                  
                  SizedBox(height: 24.h),
                  
                  // 完成按钮
                  SizedBox(
                    width: double.infinity,
                    height: 48.h,
                    child: ElevatedButton(
                      onPressed: _selectedAddress.isEmpty || _isLoading ? null : _confirmLocation,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(24),
                        ),
                        elevation: 0,
                        disabledBackgroundColor: Colors.grey[300],
                      ),
                      child: _isLoading
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                color: Colors.white,
                                strokeWidth: 2,
                              ),
                            )
                          : Text(
                              '完成',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w500,
                                color: Colors.white,
                              ),
                            ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

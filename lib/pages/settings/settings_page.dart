import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';

import '../../config/api_config.dart';
import '../../routes/app_routes.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../shop/business_status_page.dart';
import 'avatar_edit_page.dart';
import 'business_qualification_page.dart';
import 'restaurant_type_page.dart';
import 'store_address_edit_page.dart';
import 'store_name_edit_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final ApiService _apiService = ApiService();
  final AuthService _authService = AuthService();

  bool _isLoading = true;
  Map<String, dynamic>? _merchantData;
  bool _isLoggedIn = false;
  bool _isGuestMode = false;

  @override
  void initState() {
    super.initState();
    _loadMerchantInfo();
  }

  Future<void> _loadMerchantInfo() async {
    try {
      setState(() => _isLoading = true);

      final isLoggedIn = await _authService.isLoggedIn();
      if (!mounted) {
        return;
      }

      if (!isLoggedIn) {
        setState(() {
          _isLoggedIn = false;
          _isGuestMode = true;
          _merchantData = null;
          _isLoading = false;
        });
        return;
      }

      final response = await _apiService.post(
        ApiConfig.switchRole,
        data: {'target_role': 'merchant'},
      );

      if (!mounted) {
        return;
      }

      if (response.data['code'] == 200) {
        setState(() {
          _isLoggedIn = true;
          _isGuestMode = false;
          _merchantData = response.data['data']?['role_data'];
          _isLoading = false;
        });
      } else {
        setState(() {
          _isLoggedIn = true;
          _isGuestMode = false;
          _isLoading = false;
        });
        Fluttertoast.showToast(msg: '获取门店信息失败');
      }
    } on DioException catch (e) {
      if (!mounted) {
        return;
      }

      final isUnauthorized = e.response?.statusCode == 401;
      setState(() {
        _isLoggedIn = false;
        _isGuestMode = isUnauthorized;
        _merchantData = null;
        _isLoading = false;
      });

      if (!isUnauthorized) {
        Fluttertoast.showToast(msg: '加载门店信息失败');
      }
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _isGuestMode = false;
      });
      Fluttertoast.showToast(msg: '加载门店信息失败');
    }
  }

  bool get _canEdit => _isLoggedIn && !_isGuestMode;

  Map<String, dynamic>? get _restaurant {
    final restaurants = _merchantData?['restaurants'] as List?;
    if (restaurants == null || restaurants.isEmpty) {
      return null;
    }
    return Map<String, dynamic>.from(restaurants.first as Map);
  }

  int? get _restaurantId {
    final value = _restaurant?['id'];
    if (value is int) {
      return value;
    }
    return int.tryParse(value?.toString() ?? '');
  }

  List<String> _toStringList(dynamic value) {
    if (value == null) {
      return <String>[];
    }
    if (value is List) {
      return value
          .map((item) => item.toString())
          .where((e) => e.isNotEmpty)
          .toList();
    }
    if (value is String && value.isNotEmpty) {
      try {
        final decoded = json.decode(value);
        if (decoded is List) {
          return decoded
              .map((item) => item.toString())
              .where((e) => e.isNotEmpty)
              .toList();
        }
      } catch (_) {
        return <String>[value];
      }
    }
    return <String>[];
  }

  String _getStoreName() {
    if (_isGuestMode) {
      return '示例门店';
    }
    return _restaurant?['name']?.toString() ??
        _merchantData?['username']?.toString() ??
        '未设置';
  }

  String _getRestaurantTypesDisplay() {
    if (_isGuestMode) {
      return '中餐厅';
    }
    final restaurantTypes = _restaurant?['restaurant_types'];
    final typesList = _toStringList(restaurantTypes);
    if (typesList.isEmpty) {
      final type = _restaurant?['type']?.toString();
      return _getRestaurantTypeName(type);
    }

    final typeNames =
        typesList.map((code) => _getRestaurantTypeNameByCode(code)).toList();
    if (typeNames.length <= 2) {
      return typeNames.join('、');
    }
    return '${typeNames.take(2).join('、')}等${typeNames.length}种';
  }

  String _getRestaurantTypeNameByCode(String code) {
    const typeNameMap = {
      'michelin': '米其林餐厅',
      'banquet': '酒楼',
      'localfood': '当地老字号美食',
      'outdoor': '户外餐厅',
      'nightsnack': '深夜美食',
      'normal': '中餐厅',
      'fastfood': '快餐厅',
    };
    return typeNameMap[code] ?? code;
  }

  String _getRestaurantTypeName(String? type) {
    switch (type) {
      case 'michelinrestaurants':
        return '米其林餐厅';
      case 'banquetrestaurant':
        return '酒楼餐厅';
      case 'localfoodrestaurant':
        return '本地美食';
      case 'outdoorsrestaurant':
        return '户外餐厅';
      case 'nightsnackrestaurant':
        return '夜宵餐厅';
      case 'normalrestaurant':
        return '中餐厅';
      case 'fastfoodrestaurant':
        return '快餐厅';
      default:
        return type == null || type.isEmpty ? '未设置' : type;
    }
  }

  String? _getShopAvatar() {
    final coverImages = _toStringList(_restaurant?['cover_images']);
    if (coverImages.isNotEmpty) {
      return coverImages.first;
    }
    final avatar = _merchantData?['avatar']?.toString();
    if (avatar != null && avatar.isNotEmpty) {
      return avatar;
    }
    return null;
  }

  String _getBusinessStatusText() {
    if (_isGuestMode) {
      return '正常营业';
    }
    final status = _restaurant?['status']?.toString() ??
        _merchantData?['status']?.toString();
    switch (status) {
      case 'active':
      case 'operating':
        return '正常营业';
      case 'inactive':
      case 'paused':
        return '暂停营业';
      case 'closed':
        return '已打烊';
      case 'suspended':
        return '已停业';
      default:
        return '未设置';
    }
  }

  String _getPhoneText() {
    if (_isGuestMode) {
      return '138****8888';
    }
    return _restaurant?['phone_number']?.toString() ??
        _merchantData?['phone']?.toString() ??
        '未设置';
  }

  String _getAddressText() {
    if (_isGuestMode) {
      return '广州市天河区珠江新城花城大道85号';
    }
    final restaurant = _restaurant;
    if (restaurant == null) {
      return '未设置';
    }

    final parts = <String>[
      restaurant['province']?.toString() ?? '',
      restaurant['city']?.toString() ?? '',
      restaurant['district']?.toString() ?? '',
      restaurant['address']?.toString() ?? '',
    ].where((item) => item.trim().isNotEmpty).toList();

    return parts.isEmpty ? '未设置' : parts.join('');
  }

  String _formatBusinessHours(dynamic businessHours) {
    if (_isGuestMode) {
      return '09:00 - 22:00';
    }
    if (businessHours == null || businessHours.toString().isEmpty) {
      return '未设置';
    }

    try {
      Map<String, dynamic> hours;
      if (businessHours is String) {
        hours = Map<String, dynamic>.from(json.decode(businessHours) as Map);
      } else if (businessHours is Map) {
        hours = Map<String, dynamic>.from(businessHours);
      } else {
        return '未设置';
      }

      const orderedKeys = <String>[
        'monday',
        'tuesday',
        'wednesday',
        'thursday',
        'friday',
        'saturday',
        'sunday',
      ];

      for (final key in orderedKeys) {
        final value = hours[key];
        if (value == '24hours') {
          return '24小时营业';
        }
        if (value is List && value.isNotEmpty) {
          final firstSlot = value.first;
          if (firstSlot is Map &&
              firstSlot['start'] != null &&
              firstSlot['end'] != null) {
            return '${firstSlot['start']} - ${firstSlot['end']}';
          }
        }
      }
    } catch (e) {
      debugPrint('解析营业时间失败: $e');
    }

    return '查看详情';
  }

  String _getAveragePriceText() {
    if (_isGuestMode) {
      return '¥80-120';
    }
    final value = _restaurant?['average_price'];
    if (value == null || value.toString().isEmpty) {
      return '未设置';
    }
    return '¥${value.toString()}/人';
  }

  String _getWebsiteText() {
    if (_isGuestMode) {
      return 'www.example.com';
    }
    final value = _restaurant?['website']?.toString();
    if (value == null || value.trim().isEmpty) {
      return '未设置';
    }
    return value;
  }

  String _getParkingInfoText() {
    if (_isGuestMode) {
      return '离停车场123米';
    }
    final restaurant = _restaurant;
    if (restaurant == null) {
      return '未设置';
    }

    final parking = restaurant['is_parking_available'];
    final hasParking = parking == true || parking == 1 || parking == '1';
    if (!hasParking) {
      return '无停车位';
    }

    final distance =
        int.tryParse(restaurant['parking_distance']?.toString() ?? '');
    if (distance != null && distance > 0) {
      return '离停车场$distance米';
    }
    return '有停车位';
  }

  String _getQualificationText() {
    if (_isGuestMode) {
      return '已上传 3 项';
    }
    final restaurant = _restaurant;
    if (restaurant == null) {
      return _merchantData?['is_verified'] == true ? '已认证' : '未上传';
    }

    var uploadedCount = 0;
    if (_toStringList(restaurant['storefront_images']).isNotEmpty) {
      uploadedCount++;
    }
    if (_toStringList(restaurant['cover_images']).isNotEmpty) {
      uploadedCount++;
    }

    final businessLicense =
        restaurant['business_license_image']?.toString() ?? '';
    if (businessLicense.isNotEmpty) {
      uploadedCount++;
    }

    if (uploadedCount == 0) {
      return _merchantData?['is_verified'] == true ? '已认证' : '未上传';
    }
    return '已上传 $uploadedCount 项';
  }

  Future<Map<String, dynamic>?> _fetchLatestRestaurantForSheet() async {
    final response = await _apiService.post(
      ApiConfig.switchRole,
      data: {'target_role': 'merchant'},
    );

    final code = response.data['code'];
    if (code != 200) {
      throw Exception(response.data['message'] ?? '获取门店信息失败');
    }

    final merchantData = response.data['data']?['role_data'];
    final restaurants = merchantData?['restaurants'] as List?;
    Map<String, dynamic>? latestRestaurant;
    if (restaurants != null && restaurants.isNotEmpty) {
      latestRestaurant = Map<String, dynamic>.from(restaurants.first as Map);
    }

    if (mounted) {
      setState(() {
        _isLoggedIn = true;
        _isGuestMode = false;
        _merchantData = merchantData;
      });
    }

    return latestRestaurant;
  }

  Future<void> _saveRestaurantInfoSheetData(
    _RestaurantInfoSheetType sheetType,
    _RestaurantInfoSheetValue value,
  ) async {
    final restaurantId = _restaurantId;
    if (restaurantId == null) {
      throw Exception('餐厅ID不存在');
    }

    final requestData = <String, dynamic>{'restaurant_id': restaurantId};
    switch (sheetType) {
      case _RestaurantInfoSheetType.phone:
        requestData['phone_number'] = value.textValue?.trim() ?? '';
        break;
      case _RestaurantInfoSheetType.averagePrice:
        final priceText = value.textValue?.trim() ?? '';
        requestData['average_price'] =
            priceText.isEmpty ? null : int.tryParse(priceText);
        break;
      case _RestaurantInfoSheetType.website:
        requestData['website'] = value.textValue?.trim() ?? '';
        break;
      case _RestaurantInfoSheetType.parking:
        requestData['is_parking_available'] = value.hasParking ?? false;
        requestData['parking_distance'] =
            (value.hasParking ?? false) ? value.parkingDistance : null;
        break;
    }

    final response = await _apiService.post(
      ApiConfig.updateMerchantBasicInfo,
      data: requestData,
    );
    final isSuccess =
        response.data['success'] == true || response.data['code'] == 200;
    if (!isSuccess) {
      throw Exception(response.data['message'] ?? '保存失败');
    }

    await _loadMerchantInfo();
  }

  Future<void> _openRestaurantInfoBottomSheet(
    _RestaurantInfoSheetType sheetType,
  ) async {
    if (!_ensureLoggedIn()) {
      return;
    }

    if (_restaurantId == null) {
      Fluttertoast.showToast(msg: '暂无可编辑的餐厅信息');
      return;
    }

    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (sheetContext) => _RestaurantInfoBottomSheet(
        sheetType: sheetType,
        loadRestaurant: _fetchLatestRestaurantForSheet,
        onSave: _saveRestaurantInfoSheetData,
      ),
    );
  }

  bool _ensureLoggedIn() {
    if (_canEdit) {
      return true;
    }
    Fluttertoast.showToast(msg: '当前未登录，请重新登录');
    Get.offAllNamed(AppRoutes.login);
    return false;
  }

  Future<void> _goToLoginAfterLogout() async {
    await _authService.logout();
    if (!mounted) {
      return;
    }
    Fluttertoast.showToast(msg: _isLoggedIn ? '已退出登录' : '请重新登录');
    Get.offAllNamed(AppRoutes.login);
  }

  Future<void> _openBusinessStatusPage() async {
    if (!_ensureLoggedIn()) {
      return;
    }
    await Get.to(() => const BusinessStatusPage());
    _loadMerchantInfo();
  }

  Future<void> _openStoreNamePage() async {
    if (!_ensureLoggedIn()) {
      return;
    }
    final restaurant = _restaurant;
    final storefrontImages = _toStringList(restaurant?['storefront_images']);

    await Get.to(
      () => StoreNameEditPage(
        currentStoreName: _getStoreName(),
        currentStorefrontImages: storefrontImages,
        restaurantId: _restaurantId,
        onUpdated: _loadMerchantInfo,
      ),
    );
    _loadMerchantInfo();
  }

  Future<void> _openRestaurantTypePage() async {
    if (!_ensureLoggedIn()) {
      return;
    }
    await Get.to(
      () => RestaurantTypePage(
        restaurantTypes: _toStringList(_restaurant?['restaurant_types']),
      ),
    );
  }

  Future<void> _openAvatarPage() async {
    if (!_ensureLoggedIn()) {
      return;
    }
    await Get.to(
      () => AvatarEditPage(
        currentAvatarUrl: _getShopAvatar(),
        onAvatarUpdated: _loadMerchantInfo,
      ),
    );
    _loadMerchantInfo();
  }

  Future<void> _openAddressPage() async {
    if (!_ensureLoggedIn()) {
      return;
    }
    final restaurant = _restaurant;
    if (restaurant == null) {
      Fluttertoast.showToast(msg: '暂无门店地址信息');
      return;
    }

    await Get.to(
      () => StoreAddressEditPage(
        currentProvince: restaurant['province']?.toString() ?? '',
        currentCity: restaurant['city']?.toString() ?? '',
        currentDistrict: restaurant['district']?.toString() ?? '',
        currentDetailedAddress: restaurant['address']?.toString() ?? '',
        restaurantId: _restaurantId,
        onUpdated: _loadMerchantInfo,
      ),
    );
    _loadMerchantInfo();
  }

  Future<void> _openQualificationPage() async {
    if (!_ensureLoggedIn()) {
      return;
    }
    final merchantData = _merchantData;
    if (merchantData == null) {
      return;
    }
    await Get.to(() => BusinessQualificationPage(merchantData: merchantData));
    _loadMerchantInfo();
  }

  Widget _buildValueText(String text) {
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 220),
      child: Text(
        text,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        textAlign: TextAlign.right,
        style: const TextStyle(
          fontSize: 15,
          color: Color(0xFF999999),
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _buildAvatarPreview() {
    final avatarUrl = _getShopAvatar();
    if (_isGuestMode || avatarUrl == null || avatarUrl.isEmpty) {
      return Container(
        width: 46,
        height: 46,
        decoration: const BoxDecoration(
          color: Color(0xFFF4F4F4),
          shape: BoxShape.circle,
        ),
        child: const Icon(
          Icons.storefront_outlined,
          color: Color(0xFFBBBBBB),
        ),
      );
    }

    return ClipOval(
      child: CachedNetworkImage(
        imageUrl: avatarUrl,
        width: 46,
        height: 46,
        fit: BoxFit.cover,
        placeholder: (context, url) => Container(
          width: 46,
          height: 46,
          color: const Color(0xFFF4F4F4),
          alignment: Alignment.center,
          child: const SizedBox(
            width: 16,
            height: 16,
            child: CircularProgressIndicator(strokeWidth: 2),
          ),
        ),
        errorWidget: (context, url, error) => Container(
          width: 46,
          height: 46,
          decoration: const BoxDecoration(
            color: Color(0xFFF4F4F4),
            shape: BoxShape.circle,
          ),
          child: const Icon(
            Icons.storefront_outlined,
            color: Color(0xFFBBBBBB),
          ),
        ),
      ),
    );
  }

  Widget _buildLoginActionSection() {
    final buttonText = _isLoggedIn ? '退出登录' : '重新登录';
    final tipText = _isLoggedIn ? '退出当前账号后返回登录页' : '当前未登录，点击返回登录页';

    return Column(
      children: [
        const SizedBox(height: 16),
        Text(
          tipText,
          style: const TextStyle(
            fontSize: 13,
            color: Color(0xFF999999),
          ),
        ),
        const SizedBox(height: 10),
        SizedBox(
          width: double.infinity,
          height: 44,
          child: ElevatedButton(
            onPressed: _goToLoginAfterLogout,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF4D3A),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: Text(
              buttonText,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildSettingRow({
    required IconData icon,
    required String title,
    required Widget value,
    required VoidCallback onTap,
    bool showDivider = true,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(18),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            child: Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: const BoxDecoration(
                    color: Color(0xFFFFF2EF),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    icon,
                    color: const Color(0xFFFF4D3A),
                    size: 20,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Text(
                    title,
                    style: const TextStyle(
                      fontSize: 16,
                      color: Color(0xFF222222),
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                Flexible(
                    child:
                        Align(alignment: Alignment.centerRight, child: value)),
                const SizedBox(width: 8),
                const Icon(
                  Icons.chevron_right_rounded,
                  color: Color(0xFFC6C6C6),
                  size: 22,
                ),
              ],
            ),
          ),
        ),
        if (showDivider)
          const Padding(
            padding: EdgeInsets.only(left: 68),
            child: Divider(height: 1, thickness: 1, color: Color(0xFFF2F2F2)),
          ),
      ],
    );
  }

  Widget _buildContent() {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_merchantData == null && !_isGuestMode) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.inbox_outlined,
                size: 60, color: Color(0xFFBDBDBD)),
            const SizedBox(height: 12),
            const Text(
              '门店信息加载失败',
              style: TextStyle(fontSize: 16, color: Color(0xFF666666)),
            ),
            const SizedBox(height: 16),
            ElevatedButton(
              onPressed: _loadMerchantInfo,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF4D3A),
                foregroundColor: Colors.white,
              ),
              child: const Text('重新加载'),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadMerchantInfo,
      color: const Color(0xFFFF4D3A),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
        children: [
          Container(
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
            ),
            child: Column(
              children: [
                _buildSettingRow(
                  icon: Icons.store_mall_directory_outlined,
                  title: '门店名称',
                  value: _buildValueText(_getStoreName()),
                  onTap: _openStoreNamePage,
                ),
                _buildSettingRow(
                  icon: Icons.restaurant_menu_outlined,
                  title: '餐厅类型',
                  value: _buildValueText(_getRestaurantTypesDisplay()),
                  onTap: _openRestaurantTypePage,
                ),
                _buildSettingRow(
                  icon: Icons.storefront_outlined,
                  title: '店铺头像',
                  value: _buildAvatarPreview(),
                  onTap: _openAvatarPage,
                ),
                _buildSettingRow(
                  icon: Icons.local_fire_department_outlined,
                  title: '营业状态',
                  value: _buildValueText(_getBusinessStatusText()),
                  onTap: _openBusinessStatusPage,
                ),
                _buildSettingRow(
                  icon: Icons.call_outlined,
                  title: '餐厅电话',
                  value: _buildValueText(_getPhoneText()),
                  onTap: () => _openRestaurantInfoBottomSheet(
                      _RestaurantInfoSheetType.phone),
                ),
                _buildSettingRow(
                  icon: Icons.location_on_outlined,
                  title: '餐厅地址',
                  value: _buildValueText(_getAddressText()),
                  onTap: _openAddressPage,
                ),
                _buildSettingRow(
                  icon: Icons.access_time_outlined,
                  title: '营业时间',
                  value: _buildValueText(
                    _formatBusinessHours(_restaurant?['business_hours']),
                  ),
                  onTap: _openBusinessStatusPage,
                ),
                _buildSettingRow(
                  icon: Icons.person_outline,
                  title: '人均消费',
                  value: _buildValueText(_getAveragePriceText()),
                  onTap: () => _openRestaurantInfoBottomSheet(
                    _RestaurantInfoSheetType.averagePrice,
                  ),
                ),
                _buildSettingRow(
                  icon: Icons.language_outlined,
                  title: '官方网址',
                  value: _buildValueText(_getWebsiteText()),
                  onTap: () => _openRestaurantInfoBottomSheet(
                      _RestaurantInfoSheetType.website),
                ),
                _buildSettingRow(
                  icon: Icons.local_parking_outlined,
                  title: '停车信息',
                  value: _buildValueText(_getParkingInfoText()),
                  onTap: () => _openRestaurantInfoBottomSheet(
                      _RestaurantInfoSheetType.parking),
                ),
                _buildSettingRow(
                  icon: Icons.verified_user_outlined,
                  title: '营业资质',
                  value: _buildValueText(_getQualificationText()),
                  onTap: _openQualificationPage,
                  showDivider: false,
                ),
              ],
            ),
          ),
          _buildLoginActionSection(),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F7),
      appBar: AppBar(
        backgroundColor: const Color(0xFFF7F7F7),
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: const Color(0xFFF7F7F7),
        shadowColor: Colors.transparent,
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded,
              color: Colors.black87),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          '门店设置',
          style: TextStyle(
            color: Colors.black,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        // actions: [
        //   TextButton(
        //     onPressed: _handleSave,
        //     child: const Text(
        //       '保存',
        //       style: TextStyle(
        //         color: Color(0xFFFF4D3A),
        //         fontSize: 17,
        //         fontWeight: FontWeight.w600,
        //       ),
        //     ),
        //   ),
        // ],
      ),
      body: SafeArea(top: false, child: _buildContent()),
    );
  }
}

enum _RestaurantInfoSheetType {
  phone,
  averagePrice,
  website,
  parking,
}

class _RestaurantInfoSheetValue {
  const _RestaurantInfoSheetValue({
    this.textValue,
    this.hasParking,
    this.parkingDistance,
  });

  final String? textValue;
  final bool? hasParking;
  final int? parkingDistance;
}

class _RestaurantInfoBottomSheet extends StatefulWidget {
  const _RestaurantInfoBottomSheet({
    required this.sheetType,
    required this.loadRestaurant,
    required this.onSave,
  });

  final _RestaurantInfoSheetType sheetType;
  final Future<Map<String, dynamic>?> Function() loadRestaurant;
  final Future<void> Function(
    _RestaurantInfoSheetType sheetType,
    _RestaurantInfoSheetValue value,
  ) onSave;

  @override
  State<_RestaurantInfoBottomSheet> createState() =>
      _RestaurantInfoBottomSheetState();
}

class _RestaurantInfoBottomSheetState
    extends State<_RestaurantInfoBottomSheet> {
  late final TextEditingController _textController;
  bool _isLoading = true;
  bool _isSaving = false;
  bool _hasParkingValue = false;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _textController = TextEditingController();
    _loadRestaurant();
  }

  @override
  void dispose() {
    _textController.dispose();
    super.dispose();
  }

  String get _title {
    switch (widget.sheetType) {
      case _RestaurantInfoSheetType.phone:
        return '餐厅电话';
      case _RestaurantInfoSheetType.averagePrice:
        return '人均消费';
      case _RestaurantInfoSheetType.website:
        return '官方网址';
      case _RestaurantInfoSheetType.parking:
        return '停车信息';
    }
  }

  Future<void> _loadRestaurant() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final restaurant = await widget.loadRestaurant();
      if (!mounted) {
        return;
      }
      if (restaurant == null) {
        setState(() {
          _isLoading = false;
          _errorMessage = '暂无餐厅信息';
        });
        return;
      }

      switch (widget.sheetType) {
        case _RestaurantInfoSheetType.phone:
          _textController.text = restaurant['phone_number']?.toString() ?? '';
          break;
        case _RestaurantInfoSheetType.averagePrice:
          _textController.text = restaurant['average_price']?.toString() ?? '';
          break;
        case _RestaurantInfoSheetType.website:
          _textController.text = restaurant['website']?.toString() ?? '';
          break;
        case _RestaurantInfoSheetType.parking:
          final parking = restaurant['is_parking_available'];
          _hasParkingValue = parking == true || parking == 1 || parking == '1';
          _textController.text = _hasParkingValue
              ? restaurant['parking_distance']?.toString() ?? ''
              : '';
          break;
      }

      setState(() {
        _isLoading = false;
      });
    } on DioException catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = e.response?.data?['message']?.toString() ?? '加载信息失败';
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isLoading = false;
        _errorMessage = e.toString().replaceFirst('Exception: ', '');
      });
    }
  }

  Future<void> _handleSave() async {
    if (_isSaving) {
      return;
    }

    if (widget.sheetType == _RestaurantInfoSheetType.phone &&
        _textController.text.trim().isEmpty) {
      Fluttertoast.showToast(msg: '请输入餐厅电话');
      return;
    }

    if (widget.sheetType == _RestaurantInfoSheetType.parking &&
        _hasParkingValue &&
        _textController.text.trim().isNotEmpty &&
        int.tryParse(_textController.text.trim()) == null) {
      Fluttertoast.showToast(msg: '请输入正确的停车距离');
      return;
    }

    setState(() {
      _isSaving = true;
    });

    try {
      await widget.onSave(widget.sheetType, _buildSheetValue());
      if (!mounted) {
        return;
      }
      Fluttertoast.showToast(msg: '保存成功');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _isSaving = false;
      });
      final errorMessage = e.toString().replaceFirst('Exception: ', '');
      Fluttertoast.showToast(msg: errorMessage.isEmpty ? '保存失败' : errorMessage);
    }
  }

  _RestaurantInfoSheetValue _buildSheetValue() {
    switch (widget.sheetType) {
      case _RestaurantInfoSheetType.phone:
      case _RestaurantInfoSheetType.averagePrice:
      case _RestaurantInfoSheetType.website:
        return _RestaurantInfoSheetValue(textValue: _textController.text);
      case _RestaurantInfoSheetType.parking:
        return _RestaurantInfoSheetValue(
          hasParking: _hasParkingValue,
          parkingDistance: _hasParkingValue
              ? int.tryParse(_textController.text.trim())
              : null,
        );
    }
  }

  Widget _buildInputContent() {
    switch (widget.sheetType) {
      case _RestaurantInfoSheetType.phone:
        return TextField(
          controller: _textController,
          keyboardType: TextInputType.phone,
          decoration: InputDecoration(
            hintText: '请输入餐厅电话',
            prefixIcon: const Icon(Icons.phone),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: Colors.grey[50],
          ),
        );
      case _RestaurantInfoSheetType.averagePrice:
        return TextField(
          controller: _textController,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly],
          decoration: InputDecoration(
            hintText: '请输入人均消费金额',
            prefixIcon: const Icon(Icons.attach_money),
            suffixText: '元/人',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: Colors.grey[50],
          ),
        );
      case _RestaurantInfoSheetType.website:
        return TextField(
          controller: _textController,
          keyboardType: TextInputType.url,
          decoration: InputDecoration(
            hintText: '请输入官方网址（如：https://www.example.com）',
            prefixIcon: const Icon(Icons.language),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
            ),
            filled: true,
            fillColor: Colors.grey[50],
          ),
        );
      case _RestaurantInfoSheetType.parking:
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Row(
                    children: [
                      Icon(Icons.local_parking, color: Colors.blue),
                      SizedBox(width: 12),
                      Text(
                        '是否有停车位',
                        style: TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Switch(
                    value: _hasParkingValue,
                    onChanged: (value) {
                      setState(() {
                        _hasParkingValue = value;
                        if (!value) {
                          _textController.clear();
                        }
                      });
                    },
                    activeColor: const Color(0xFFFF6B35),
                  ),
                ],
              ),
            ),
            if (_hasParkingValue) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _textController,
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                decoration: InputDecoration(
                  labelText: '停车场距离',
                  hintText: '请输入距离餐厅的距离',
                  prefixIcon: const Icon(Icons.straighten),
                  suffixText: '米',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
            ],
          ],
        );
    }
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const SizedBox(
        height: 180,
        child: Center(child: CircularProgressIndicator()),
      );
    }

    if (_errorMessage != null) {
      return SizedBox(
        height: 180,
        child: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _errorMessage!,
                style: const TextStyle(color: Color(0xFF666666)),
              ),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: _loadRestaurant,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                ),
                child: const Text('重试'),
              ),
            ],
          ),
        ),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildInputContent(),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          height: 48,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _handleSave,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isSaving
                ? const SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                    ),
                  )
                : const Text(
                    '保存',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return AnimatedPadding(
      duration: const Duration(milliseconds: 200),
      curve: Curves.easeOut,
      padding: EdgeInsets.only(bottom: bottomInset),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
        ),
        child: SafeArea(
          top: false,
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _title,
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.of(context).pop(),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                _buildBody(),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

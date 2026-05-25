import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import 'package:cached_network_image/cached_network_image.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../shop/business_status_page.dart';
import 'business_qualification_page.dart';
import 'avatar_edit_page.dart';
import 'restaurant_type_page.dart';
import 'store_name_edit_page.dart';
import 'store_address_edit_page.dart';

class AccountInfoPage extends StatefulWidget {
  const AccountInfoPage({super.key});

  @override
  State<AccountInfoPage> createState() => _AccountInfoPageState();
}

class _AccountInfoPageState extends State<AccountInfoPage> {
  final ApiService _apiService = ApiService();

  bool _isLoading = true;
  Map<String, dynamic>? _merchantData;

  @override
  void initState() {
    super.initState();
    _loadMerchantInfo();
  }

  /// 加载商家信息
  Future<void> _loadMerchantInfo() async {
    try {
      setState(() => _isLoading = true);

      final response = await _apiService.post(
        ApiConfig.switchRole,
        data: {'target_role': 'merchant'},
      );

      if (response.data['code'] == 200) {
        setState(() {
          _merchantData = response.data['data']['role_data'];
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
        Fluttertoast.showToast(msg: '获取商家信息失败');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      Fluttertoast.showToast(msg: '加载失败：$e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('门店设置'),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _merchantData == null
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.error_outline,
                          size: 64, color: Colors.grey),
                      SizedBox(height: 16.h),
                      const Text('加载失败'),
                      SizedBox(height: 16.h),
                      ElevatedButton(
                        onPressed: _loadMerchantInfo,
                        child: const Text('重新加载'),
                      ),
                    ],
                  ),
                )
              : RefreshIndicator(
                  onRefresh: _loadMerchantInfo,
                  child: ListView(
                    children: [
                      // 商家基本信息卡片
                      Container(
                        color: Colors.white,
                        child: Column(
                          children: [
                            _buildListTileInCard(
                              title: '门店名称',
                              trailing: _merchantData!['username'] ?? '-',
                              onTap: () {
                                _navigateToStoreNameEditPage();
                              },
                            ),
                            _buildListTileInCard(
                              title: '餐厅类型',
                              trailing: _getRestaurantTypesDisplay(),
                              onTap: () {
                                _navigateToRestaurantTypePage();
                              },
                            ),
                            _buildListTileInCard(
                              title: '店铺头像',
                              trailing: null,
                              showImage: true,
                              imageUrl: _getShopAvatar(),
                              onTap: () {
                                // 点击行的其他区域，跳转到修改头像页面
                                Get.to(() => AvatarEditPage(
                                      currentAvatarUrl: _getShopAvatar(),
                                      onAvatarUpdated: _loadMerchantInfo,
                                    ));
                              },
                              onImageTap: () {
                                // 点击头像图片，预览大图
                                final imageUrl = _getShopAvatar();
                                // 如果没有真实图片，使用随机占位图
                                final displayUrl = (imageUrl != null &&
                                        imageUrl.isNotEmpty)
                                    ? imageUrl
                                    : 'https://picsum.photos/1004/1004?random=1';
                                _showImagePreview(displayUrl);
                              },
                            ),
                            _buildListTileInCard(
                              title: '营业状态',
                              trailing:
                                  _getStatusText(_merchantData!['status']),
                              trailingColor:
                                  _getStatusColor(_merchantData!['status']),
                              showDot: true,
                              isLast: true,
                              onTap: () {},
                            ),
                          ],
                        ),
                      ),

                      SizedBox(height: 12.h),

                      // 餐厅详细信息卡片（如果有餐厅）
                      if (_merchantData!['restaurants'] != null &&
                          (_merchantData!['restaurants'] as List).isNotEmpty)
                        _buildRestaurantInfoCard(),

                      SizedBox(height: 12.h),

                      // 营业资质卡片（入口）
                      Container(
                        color: Colors.white,
                        child: _buildListTileInCard(
                          title: '营业资质',
                          trailing:
                              _merchantData!['is_verified'] ? '已认证' : '未认证',
                          trailingColor: _merchantData!['is_verified']
                              ? Colors.green
                              : Colors.orange,
                          showDot: true,
                          isLast: true,
                          onTap: () {
                            Get.to(() => BusinessQualificationPage(
                                  merchantData: _merchantData!,
                                ));
                          },
                        ),
                      ),
                    ],
                  ),
                ),
    );
  }

  /// 构建卡片内的列表项（无边距）
  Widget _buildListTileInCard({
    required String title,
    String? trailing,
    Color? trailingColor,
    bool showDot = false,
    bool showImage = false,
    String? imageUrl,
    bool isLast = false,
    VoidCallback? onTap,
    VoidCallback? onImageTap, // 新增：图片单独点击回调
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      child: InkWell(
        onTap: onTap,
        child: Row(
          children: [
            // 左侧标题，固定宽度不换行
            Text(
              title,
              style: TextStyle(
                fontSize: 15.sp,
                color: Colors.black87,
              ),
            ),
            SizedBox(width: 16.w),
            // 右侧内容区域，使用Expanded占据剩余空间
            Expanded(
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  if (showDot && trailingColor != null) ...[
                    Container(
                      width: 8.w,
                      height: 8.w,
                      decoration: BoxDecoration(
                        color: trailingColor,
                        shape: BoxShape.circle,
                      ),
                    ),
                    SizedBox(width: 6.w),
                  ],
                  if (showImage) ...[
                    GestureDetector(
                      onTap: onImageTap, // 图片单独点击事件
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(6),
                        child: CachedNetworkImage(
                          imageUrl: imageUrl ??
                              'https://picsum.photos/1004/1004?random=1',
                          width: 50.w,
                          height: 50.w,
                          fit: BoxFit.cover,
                          placeholder: (context, url) => Container(
                            width: 50.w,
                            height: 50.w,
                            decoration: BoxDecoration(
                              color: Colors.grey[200],
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Center(
                              child: CircularProgressIndicator(strokeWidth: 2),
                            ),
                          ),
                          errorWidget: (context, url, error) {
                            // 如果原图加载失败，尝试加载随机占位图
                            return CachedNetworkImage(
                              imageUrl:
                                  'https://picsum.photos/1004/1004?random=1',
                              width: 50.w,
                              height: 50.w,
                              fit: BoxFit.cover,
                              errorWidget: (context, url, error) => Container(
                                width: 50.w,
                                height: 50.w,
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(6),
                                ),
                                child: Icon(Icons.restaurant,
                                    color: Colors.grey[400], size: 24.sp),
                              ),
                            );
                          },
                        ),
                      ),
                    ),
                    SizedBox(width: 4.w),
                  ],
                  if (trailing != null)
                    Flexible(
                      child: Text(
                        trailing,
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: trailingColor ?? Colors.grey[600],
                        ),
                        textAlign: TextAlign.right,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  SizedBox(width: 4.w),
                  Icon(Icons.chevron_right,
                      color: Colors.grey[400], size: 20.sp),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建列表项
  Widget _buildListTile({
    required String title,
    String? trailing,
    Color? trailingColor,
    bool showDot = false,
    bool showImage = false,
    String? imageUrl,
    bool showArrow = true,
    VoidCallback? onTap,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 4,
            offset: const Offset(0, 1),
          ),
        ],
      ),
      child: ListTile(
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        title: Text(
          title,
          style: TextStyle(
            fontSize: 15.sp,
            color: Colors.black87,
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (showDot && trailingColor != null) ...[
              Container(
                width: 8.w,
                height: 8.w,
                decoration: BoxDecoration(
                  color: trailingColor,
                  shape: BoxShape.circle,
                ),
              ),
              SizedBox(width: 6.w),
            ],
            if (showImage && imageUrl != null) ...[
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Image.network(
                  imageUrl,
                  width: 50.w,
                  height: 50.w,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      width: 50.w,
                      height: 50.w,
                      decoration: BoxDecoration(
                        color: Colors.grey[200],
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: Icon(Icons.restaurant,
                          color: Colors.grey[400], size: 24.sp),
                    );
                  },
                ),
              ),
              SizedBox(width: 4.w),
            ] else if (showImage) ...[
              Container(
                width: 50.w,
                height: 50.w,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Icon(Icons.restaurant,
                    color: Colors.grey[400], size: 24.sp),
              ),
              SizedBox(width: 4.w),
            ],
            if (trailing != null)
              Flexible(
                child: Text(
                  trailing,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: trailingColor ?? Colors.grey[600],
                  ),
                  textAlign: TextAlign.right,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            if (showArrow) ...[
              SizedBox(width: 4.w),
              Icon(Icons.chevron_right, color: Colors.grey[400], size: 20.sp),
            ],
          ],
        ),
        onTap: onTap,
      ),
    );
  }

  /// 构建餐厅信息卡片
  Widget _buildRestaurantInfoCard() {
    final restaurants = _merchantData!['restaurants'] as List? ?? [];
    if (restaurants.isEmpty) return SizedBox.shrink();

    // 获取第一个餐厅的信息
    final restaurant = restaurants[0];

    return Container(
      color: Colors.white,
      child: Column(
        children: [
          _buildListTileInCard(
            title: '餐厅电话',
            trailing: restaurant['phone_number'] ?? '未设置',
            onTap: () {
              _showPhoneEditDialog(restaurant);
            },
          ),
          _buildListTileInCard(
            title: '餐厅地址',
            trailing:
                '${restaurant['city'] ?? ''} ${restaurant['district'] ?? ''} ${restaurant['address'] ?? ''}',
            onTap: () {
              _showAddressEditPage(restaurant);
            },
          ),
          _buildListTileInCard(
            title: '营业时间',
            trailing: _formatBusinessHours(restaurant['business_hours']),
            onTap: () {
              Get.to(() => const BusinessStatusPage());
            },
          ),
          // 人均消费
          _buildListTileInCard(
            title: '人均消费',
            trailing: restaurant['average_price'] != null
                ? '¥${restaurant['average_price']}/人'
                : '未设置',
            onTap: () {
              _showAveragePriceDialog(restaurant);
            },
          ),
          // 官方网址
          _buildListTileInCard(
            title: '官方网址',
            trailing: restaurant['website'] != null &&
                    restaurant['website'].toString().isNotEmpty
                ? restaurant['website']
                : '未设置',
            onTap: () {
              _showWebsiteEditDialog(restaurant);
            },
          ),
          // 停车信息
          _buildListTileInCard(
            title: '停车信息',
            trailing: _getParkingInfoText(restaurant),
            isLast: true,
            onTap: () {
              _showParkingEditDialog(restaurant);
            },
          ),
        ],
      ),
    );
  }

  /// 获取停车信息显示文本
  String _getParkingInfoText(Map<String, dynamic> restaurant) {
    // 处理 is_parking_available 可能是 bool 或 int 的情况
    final isParking = restaurant['is_parking_available'];
    final hasParking = (isParking == true || isParking == 1);

    if (!hasParking) {
      return '无停车位';
    }

    // 处理 parking_distance 可能是 int 或 String 的情况
    final distance = restaurant['parking_distance'];
    if (distance != null) {
      final distanceValue =
          distance is int ? distance : int.tryParse(distance.toString());
      if (distanceValue != null && distanceValue > 0) {
        return '离停车场${distanceValue}米';
      }
    }

    return '有停车位';
  }

  /// 显示门店公告编辑页面
  void _showAnnouncementPage(Map<String, dynamic> restaurant) {
    Fluttertoast.showToast(msg: '门店公告编辑功能开发中');
    // TODO: 跳转到门店公告编辑页面
  }

  /// 显示餐厅电话编辑弹窗
  void _showPhoneEditDialog(Map<String, dynamic> restaurant) {
    final controller = TextEditingController(
      text: restaurant['phone_number'] ?? '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '餐厅电话',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                // 输入框
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.phone,
                  decoration: InputDecoration(
                    hintText: '请输入餐厅电话',
                    prefixIcon: const Icon(Icons.phone),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                SizedBox(height: 20.h),
                // 保存按钮
                SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _updateRestaurantField(
                        restaurant,
                        'phone_number',
                        controller.text,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      '保存',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 显示人均消费编辑弹窗
  void _showAveragePriceDialog(Map<String, dynamic> restaurant) {
    final controller = TextEditingController(
      text: restaurant['average_price']?.toString() ?? '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '人均消费',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                  decoration: InputDecoration(
                    hintText: '请输入人均消费金额',
                    prefixIcon: const Icon(Icons.attach_money),
                    suffixText: '元/人',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                SizedBox(height: 20.h),
                SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _updateRestaurantField(
                        restaurant,
                        'average_price',
                        controller.text.isEmpty
                            ? null
                            : int.parse(controller.text),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      '保存',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 显示官方网址编辑弹窗
  void _showWebsiteEditDialog(Map<String, dynamic> restaurant) {
    final controller = TextEditingController(
      text: restaurant['website'] ?? '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      '官方网址',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
                SizedBox(height: 20.h),
                TextField(
                  controller: controller,
                  keyboardType: TextInputType.url,
                  decoration: InputDecoration(
                    hintText: '请输入官方网址（如：https://www.example.com）',
                    prefixIcon: const Icon(Icons.language),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
                SizedBox(height: 20.h),
                SizedBox(
                  width: double.infinity,
                  height: 48.h,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(context);
                      _updateRestaurantField(
                        restaurant,
                        'website',
                        controller.text,
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      '保存',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 显示停车信息编辑弹窗
  void _showParkingEditDialog(Map<String, dynamic> restaurant) {
    // 处理 is_parking_available 可能是 bool 或 int 的情况
    final isParking = restaurant['is_parking_available'];
    bool hasParkingValue = (isParking == true || isParking == 1);

    // 处理 parking_distance 可能是 int 或 String 的情况
    final distance = restaurant['parking_distance'];
    final controller = TextEditingController(
      text: distance != null && distance.toString().isNotEmpty
          ? distance.toString()
          : '',
    );

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Container(
          padding: EdgeInsets.only(
            bottom: MediaQuery.of(context).viewInsets.bottom,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        '停车信息',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                  SizedBox(height: 20.h),
                  // 是否有停车位开关
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      color: Colors.grey[50],
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(Icons.local_parking, color: Colors.blue),
                            SizedBox(width: 12.w),
                            Text(
                              '是否有停车位',
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        Switch(
                          value: hasParkingValue,
                          onChanged: (value) {
                            setModalState(() {
                              hasParkingValue = value;
                              if (!value) {
                                controller.clear();
                              }
                            });
                          },
                          activeColor: const Color(0xFFFF6B35),
                        ),
                      ],
                    ),
                  ),
                  // 停车距离输入框（只有开启停车位时才显示）
                  if (hasParkingValue) ...[
                    SizedBox(height: 16.h),
                    TextField(
                      controller: controller,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        labelText: '停车场距离',
                        hintText: '请输入距离餐厅的距离',
                        prefixIcon: const Icon(Icons.straighten),
                        suffixText: '米',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                    ),
                  ],
                  SizedBox(height: 20.h),
                  SizedBox(
                    width: double.infinity,
                    height: 48.h,
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _updateParkingInfo(
                          restaurant,
                          hasParkingValue,
                          controller.text.isEmpty
                              ? null
                              : int.parse(controller.text),
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        '保存',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 显示餐厅地址编辑页面
  void _showAddressEditPage(Map<String, dynamic> restaurant) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => StoreAddressEditPage(
          currentProvince: restaurant['province']?.toString() ?? '',
          currentCity: restaurant['city']?.toString() ?? '',
          currentDistrict: restaurant['district']?.toString() ?? '',
          currentDetailedAddress: restaurant['address']?.toString() ?? '',
          restaurantId: restaurant['id'],
          onUpdated: () => _loadMerchantInfo(),
        ),
      ),
    );
  }

  /// 更新餐厅字段（通用方法）
  Future<void> _updateRestaurantField(
    Map<String, dynamic> restaurant,
    String fieldName,
    dynamic value,
  ) async {
    try {
      final restaurantId = restaurant['id'];
      if (restaurantId == null) {
        Fluttertoast.showToast(msg: '❌ 餐厅ID不存在');
        return;
      }

      final response = await _apiService.post(
        '/merchant/update-basic-info/',
        data: {
          'restaurant_id': restaurantId,
          fieldName: value,
        },
      );

      if (response.data['success'] == true) {
        setState(() {
          restaurant[fieldName] = value;
        });
        Fluttertoast.showToast(msg: '✅ 保存成功');
      } else {
        Fluttertoast.showToast(
            msg: '❌ 保存失败：${response.data['message'] ?? '未知错误'}');
      }
    } catch (e) {
      print('更新餐厅信息失败: $e');
      Fluttertoast.showToast(msg: '❌ 保存失败：$e');
    }
  }

  /// 更新停车信息
  Future<void> _updateParkingInfo(
    Map<String, dynamic> restaurant,
    bool hasParking,
    int? distance,
  ) async {
    try {
      final restaurantId = restaurant['id'];
      if (restaurantId == null) {
        Fluttertoast.showToast(msg: '❌ 餐厅ID不存在');
        return;
      }

      final response = await _apiService.post(
        '/merchant/update-basic-info/',
        data: {
          'restaurant_id': restaurantId,
          'is_parking_available': hasParking,
          'parking_distance': distance,
        },
      );

      if (response.data['success'] == true) {
        setState(() {
          restaurant['is_parking_available'] = hasParking;
          restaurant['parking_distance'] = distance;
        });
        Fluttertoast.showToast(msg: '✅ 保存成功');
      } else {
        Fluttertoast.showToast(
            msg: '❌ 保存失败：${response.data['message'] ?? '未知错误'}');
      }
    } catch (e) {
      print('更新停车信息失败: $e');
      Fluttertoast.showToast(msg: '❌ 保存失败：$e');
    }
  }

  /// 获取店铺头像
  String? _getShopAvatar() {
    // 优先使用第一个餐厅的封面图
    final restaurants = _merchantData!['restaurants'] as List? ?? [];
    if (restaurants.isNotEmpty) {
      final restaurant = restaurants[0];
      final coverImages = restaurant['cover_images'] as List? ?? [];
      if (coverImages.isNotEmpty) {
        return coverImages[0];
      }
    }
    // 如果没有餐厅封面图，使用商家头像
    return _merchantData!['avatar'];
  }

  /// 获取餐厅类型显示（显示数量）
  String _getRestaurantTypesDisplay() {
    final restaurants = _merchantData!['restaurants'] as List? ?? [];
    if (restaurants.isEmpty) {
      return '暂无餐厅';
    }

    // 获取第一个餐厅的类型列表
    final restaurant = restaurants[0];
    final restaurantTypes = restaurant['restaurant_types'];

    if (restaurantTypes == null) {
      // 兼容旧的 type 字段
      final type = restaurant['type'];
      return _getRestaurantTypeName(type);
    }

    // 处理 restaurant_types 列表
    List<String> typesList = [];
    if (restaurantTypes is List) {
      typesList = restaurantTypes.cast<String>();
    } else if (restaurantTypes is String) {
      // 如果是字符串，尝试解析
      try {
        final parsed = json.decode(restaurantTypes);
        if (parsed is List) {
          typesList = parsed.cast<String>();
        }
      } catch (e) {
        typesList = [restaurantTypes];
      }
    }

    if (typesList.isEmpty) {
      return '未设置';
    }

    // 显示类型名称
    final typeNames =
        typesList.map((code) => _getRestaurantTypeNameByCode(code)).toList();
    if (typeNames.length <= 2) {
      return typeNames.join('、');
    } else {
      return '${typeNames.take(2).join('、')}等${typeNames.length}种';
    }
  }

  /// 根据类型代码获取中文名称
  String _getRestaurantTypeNameByCode(String code) {
    const typeNameMap = {
      'michelin': '米其林餐厅',
      'banquet': '酒宴',
      'localfood': '当地老字号美食',
      'outdoor': '户外餐厅',
      'nightsnack': '深夜美食',
      'normal': '餐厅',
      'fastfood': '快餐厅',
    };
    return typeNameMap[code] ?? code;
  }

  /// 跳转到门店名称编辑页面
  void _navigateToStoreNameEditPage() {
    final restaurants = _merchantData!['restaurants'] as List? ?? [];

    // 获取当前门店名称
    String currentName = _merchantData!['username'] ?? '';

    // 获取餐厅ID和门头照
    int? restaurantId;
    List<String> storefrontImages = [];

    if (restaurants.isNotEmpty) {
      final restaurant = restaurants[0];
      restaurantId = restaurant['id'];
      currentName = restaurant['name'] ?? currentName;

      // 获取门头照（storefront_images）
      final images = restaurant['storefront_images'];
      if (images != null) {
        if (images is List) {
          storefrontImages = images.cast<String>();
        } else if (images is String) {
          try {
            final parsed = json.decode(images);
            if (parsed is List) {
              storefrontImages = parsed.cast<String>();
            }
          } catch (e) {
            // 解析失败，忽略
          }
        }
      }
    }

    Get.to(() => StoreNameEditPage(
          currentStoreName: currentName,
          currentStorefrontImages: storefrontImages,
          restaurantId: restaurantId,
          onUpdated: _loadMerchantInfo,
        ));
  }

  /// 跳转到餐厅类型页面
  void _navigateToRestaurantTypePage() {
    final restaurants = _merchantData!['restaurants'] as List? ?? [];
    if (restaurants.isEmpty) {
      Fluttertoast.showToast(msg: '暂无餐厅信息');
      return;
    }

    // 获取第一个餐厅的类型列表
    final restaurant = restaurants[0];
    final restaurantTypes = restaurant['restaurant_types'];

    List<String> typesList = [];
    if (restaurantTypes is List) {
      typesList = restaurantTypes.cast<String>();
    } else if (restaurantTypes is String) {
      try {
        final parsed = json.decode(restaurantTypes);
        if (parsed is List) {
          typesList = parsed.cast<String>();
        }
      } catch (e) {
        typesList = [restaurantTypes];
      }
    }

    Get.to(() => RestaurantTypePage(restaurantTypes: typesList));
  }

  /// 格式化日期
  String _formatDate(String? dateStr) {
    if (dateStr == null) return '-';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
          '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateStr;
    }
  }

  /// 获取商家类型文本
  String _getMerchantTypeText(String? type) {
    switch (type) {
      case 'individual':
        return '个体工商户';
      case 'enterprise':
        return '企业';
      case 'chain':
        return '连锁品牌';
      default:
        return type ?? '-';
    }
  }

  /// 获取状态文本
  String _getStatusText(String? status) {
    switch (status) {
      case 'active':
        return '正常营业';
      case 'inactive':
        return '暂停营业';
      case 'suspended':
        return '已停业';
      case 'closed':
        return '已关闭';
      default:
        return status ?? '-';
    }
  }

  /// 获取状态颜色
  Color _getStatusColor(String? status) {
    switch (status) {
      case 'active':
        return Colors.green;
      case 'inactive':
        return Colors.orange;
      case 'suspended':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// 获取餐厅状态文本
  String _getRestaurantStatusText(String? status) {
    switch (status) {
      case 'operating':
        return '营业中';
      case 'closed':
        return '休息中';
      case 'paused':
        return '暂停营业';
      default:
        return status ?? '-';
    }
  }

  /// 获取餐厅状态颜色
  Color _getRestaurantStatusColor(String? status) {
    switch (status) {
      case 'operating':
        return Colors.green;
      case 'closed':
        return Colors.grey;
      case 'paused':
        return Colors.orange;
      default:
        return Colors.grey;
    }
  }

  /// 获取餐厅类型名称
  String _getRestaurantTypeName(String? type) {
    switch (type) {
      case 'michelinrestaurants':
        return '米其林餐厅';
      case 'banquetrestaurant':
        return '酒宴餐厅';
      case 'localfoodrestaurant':
        return '本地美食';
      case 'outdoorsrestaurant':
        return '户外餐厅';
      case 'nightsnackrestaurant':
        return '夜宵餐厅';
      case 'normalrestaurant':
        return '普通餐厅';
      case 'fastfoodrestaurant':
        return '快餐';
      default:
        return type ?? '-';
    }
  }

  /// 获取角色文本
  String _getRoleText(String? role) {
    switch (role) {
      case 'owner':
        return '所有者';
      case 'manager':
        return '管理员';
      case 'staff':
        return '员工';
      default:
        return role ?? '-';
    }
  }

  /// 格式化营业时间
  String _formatBusinessHours(dynamic businessHours) {
    if (businessHours == null || businessHours.toString().isEmpty) {
      return '未设置';
    }

    try {
      Map<String, dynamic> hours;

      // 如果是字符串，尝试解析JSON
      if (businessHours is String) {
        hours = json.decode(businessHours);
      } else if (businessHours is Map) {
        hours = Map<String, dynamic>.from(businessHours);
      } else {
        return '未设置';
      }

      // 简化显示：只显示周一的营业时间作为示例
      if (hours.containsKey('monday')) {
        final mondayHours = hours['monday'];
        if (mondayHours is List && mondayHours.isNotEmpty) {
          final firstSlot = mondayHours[0];
          if (firstSlot is Map &&
              firstSlot.containsKey('start') &&
              firstSlot.containsKey('end')) {
            return '${firstSlot['start']} - ${firstSlot['end']}';
          }
        } else if (mondayHours == '24hours') {
          return '24小时营业';
        }
      }

      return '查看详情';
    } catch (e) {
      print('解析营业时间失败: $e');
      return '未设置';
    }
  }

  /// 显示图片预览对话框
  void _showImagePreview(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // 图片
              InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  errorWidget: (context, url, error) => const Center(
                    child: Icon(
                      Icons.error_outline,
                      color: Colors.white,
                      size: 64,
                    ),
                  ),
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              // 关闭按钮
              Positioned(
                top: 40.h,
                right: 20.w,
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

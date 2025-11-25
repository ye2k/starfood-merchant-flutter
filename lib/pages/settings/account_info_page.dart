import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../shop/business_status_page.dart';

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
                      const Icon(Icons.error_outline, size: 64, color: Colors.grey),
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
                              onTap: () {},
                            ),
                            _buildListTileInCard(
                              title: '经营品类',
                              trailing: _getMerchantTypeText(_merchantData!['merchant_type']),
                              onTap: () {},
                            ),
                            _buildListTileInCard(
                              title: '餐厅类型',
                              trailing: _getRestaurantTypesDisplay(),
                              onTap: () {},
                            ),
                            _buildListTileInCard(
                              title: '店铺头像',
                              trailing: null,
                              showImage: true,
                              imageUrl: _getShopAvatar(),
                              onTap: () {},
                            ),
                            _buildListTileInCard(
                              title: '营业状态',
                              trailing: _getStatusText(_merchantData!['status']),
                              trailingColor: _getStatusColor(_merchantData!['status']),
                              showDot: true,
                              isLast: true,
                              onTap: () {},
                            ),
                          ],
                        ),
                      ),
                      
                      SizedBox(height: 12.h),
                      
                      // 餐厅详细信息卡片（如果有餐厅）
                      if (_merchantData!['restaurants'] != null && (_merchantData!['restaurants'] as List).isNotEmpty)
                        _buildRestaurantInfoCard(),
                      
                      SizedBox(height: 12.h),
                      
                      // 营业资质卡片
                      Container(
                        color: Colors.white,
                        child: Column(
                          children: [
                            _buildListTileInCard(
                              title: '认证状态',
                              trailing: _merchantData!['is_verified'] ? '已认证' : '未认证',
                              trailingColor: _merchantData!['is_verified'] ? Colors.green : Colors.orange,
                              onTap: () {},
                            ),
                            _buildListTileInCard(
                              title: '营业执照',
                              trailing: _merchantData!['business_license'] ?? '-',
                              onTap: () {},
                            ),
                            _buildListTileInCard(
                              title: '法人代表',
                              trailing: _merchantData!['legal_person'] ?? '-',
                              onTap: () {},
                            ),
                            if (_merchantData!['created_at'] != null)
                              _buildListTileInCard(
                                title: '入驻时间',
                                trailing: _formatDate(_merchantData!['created_at']),
                                isLast: true,
                                onTap: () {},
                              ),
                          ],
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
  }) {
    return ListTile(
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
                    child: Icon(Icons.restaurant, color: Colors.grey[400], size: 24.sp),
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
              child: Icon(Icons.restaurant, color: Colors.grey[400], size: 24.sp),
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
          Icon(Icons.chevron_right, color: Colors.grey[400], size: 20.sp),
        ],
      ),
      onTap: onTap,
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
                      child: Icon(Icons.restaurant, color: Colors.grey[400], size: 24.sp),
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
                child: Icon(Icons.restaurant, color: Colors.grey[400], size: 24.sp),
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
            title: '门店公告',
            trailing: '门店公告',
            onTap: () {},
          ),
          _buildListTileInCard(
            title: '餐厅电话',
            trailing: restaurant['phone_number'] ?? '-',
            onTap: () {},
          ),
          _buildListTileInCard(
            title: '餐厅地址',
            trailing: '${restaurant['city'] ?? ''} ${restaurant['district'] ?? ''} ${restaurant['address'] ?? ''}',
            onTap: () {},
          ),
          _buildListTileInCard(
            title: '营业时间',
            trailing: _formatBusinessHours(restaurant['business_hours']),
            onTap: () {
              Get.to(() => const BusinessStatusPage());
            },
          ),
          if (restaurant['is_parking_available'] == true)
            _buildListTileInCard(
              title: '配送信息',
              trailing: '有停车位',
              isLast: true,
              onTap: () {},
            ),
        ],
      ),
    );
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
    final count = restaurants.length;
    
    if (count == 0) {
      return '暂无餐厅';
    } else if (count == 1) {
      // 如果只有一个餐厅，显示类型名称
      final type = restaurants[0]['type'];
      return _getRestaurantTypeName(type);
    } else {
      // 如果有多个餐厅，显示数量
      return '$count';
    }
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
          if (firstSlot is Map && firstSlot.containsKey('start') && firstSlot.containsKey('end')) {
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
}

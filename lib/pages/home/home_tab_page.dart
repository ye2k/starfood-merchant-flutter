import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../settings/booking_config_display_page.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class HomeTabPage extends StatefulWidget {
  const HomeTabPage({super.key});

  @override
  State<HomeTabPage> createState() => _HomeTabPageState();
}

class _HomeTabPageState extends State<HomeTabPage> {
  final ApiService _apiService = ApiService();

  // 商家信息
  Map<String, dynamic>? _merchantData;
  bool _isLoading = true;

  // 营业状态相关
  Map<String, dynamic>? _businessStatusData;
  bool _isBusinessLoading = true;
  bool _isUpdatingStatus = false;

  // 今日统计数据
  Map<String, dynamic>? _dailyStatsData;
  bool _isDailyStatsLoading = true;

  // 待处理订单数据
  Map<String, dynamic>? _pendingOrdersData;
  bool _isPendingOrdersLoading = true;

  @override
  void initState() {
    super.initState();
    _loadMerchantInfo();
    _loadBusinessStatus();
    _loadDailyStats();
    _loadPendingOrders();
  }

  // 加载商家信息
  Future<void> _loadMerchantInfo() async {
    try {
      setState(() => _isLoading = true);

      // 调用切换角色API获取商家信息
      final response = await _apiService.post(
        ApiConfig.switchRole,
        data: {'target_role': 'merchant'},
      );

      if (response.data['code'] == 200) {
        final roleData = response.data['data']['role_data'];
        setState(() {
          _merchantData = roleData;
          _isLoading = false;
        });

        // 打印商家信息到控制台
        print('\n' + '=' * 60);
        print('📊 商家信息加载成功');
        print('=' * 60);
        print('👤 商家名称: ${roleData['username']}');
        print('📱 手机号: ${roleData['phone']}');
        print('🏢 营业执照: ${roleData['business_license']}');
        print('👔 法人: ${roleData['legal_person']}');
        print('✅ 认证状态: ${roleData['is_verified'] ? "已认证" : "未认证"}');
        print('📅 认证时间: ${roleData['verified_at'] ?? "未认证"}');
        print('🏪 管理餐厅数: ${roleData['total_restaurants']}');
        print('\n🍽️  管理的餐厅列表:');

        final restaurants = roleData['restaurants'] as List?;
        if (restaurants != null && restaurants.isNotEmpty) {
          // 保存第一个餐厅信息到SharedPreferences
          final firstRestaurant = restaurants[0];
          final restaurantTypes = firstRestaurant['restaurant_types'] as List?;
          final restaurantType =
              (restaurantTypes != null && restaurantTypes.isNotEmpty)
                  ? restaurantTypes[0]
                  : 'normal';

          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              'selected_restaurant',
              jsonEncode({
                'id': firstRestaurant['id'],
                'type': restaurantType,
                'name': firstRestaurant['name'],
              }));

          print(
              '💾 已保存餐厅信息: ID=${firstRestaurant['id']}, Type=$restaurantType, Name=${firstRestaurant['name']}');

          for (var i = 0; i < restaurants.length; i++) {
            final restaurant = restaurants[i];

            // 获取餐厅类型列表
            final typeNames = restaurant['restaurant_type_names'] as List?;
            final typesDisplay = typeNames != null && typeNames.isNotEmpty
                ? typeNames.join(' + ')
                : '未设置类型';

            print('  ${i + 1}. ${restaurant['name']}');
            print('     餐厅分类: $typesDisplay');
            print(
                '     地址: ${restaurant['city']} ${restaurant['district']} ${restaurant['address']}');
            print('     电话: ${restaurant['phone_number']}');
            print('     状态: ${restaurant['status']}');
            print('     角色: ${restaurant['role']}');

            // 如果有米其林星级，显示出来
            if (restaurant['michelin_level'] != null &&
                restaurant['michelin_level'] != '') {
              print('     ⭐ 米其林: ${restaurant['michelin_level']}');
            }

            // 如果有传承年份，显示出来
            if (restaurant['heritage_years'] != null &&
                restaurant['heritage_years'] > 0) {
              print('     🏛️  传承: ${restaurant['heritage_years']}年');
            }

            print('');
          }
        } else {
          print('  暂无餐厅');
        }
        print('=' * 60 + '\n');
      } else {
        setState(() => _isLoading = false);
        print('❌ 获取商家信息失败: ${response.data['message']}');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      print('❌ 加载商家信息出错: $e');
    }
  }

  // 获取营业状态
  Future<void> _loadBusinessStatus() async {
    try {
      setState(() => _isBusinessLoading = true);

      final response = await _apiService.get(ApiConfig.businessStatus);

      if (response.data['success'] == true) {
        setState(() {
          _businessStatusData = response.data['data'];
          _isBusinessLoading = false;
        });
        print('✅ 营业状态获取成功: ${response.data['data']}');
      } else {
        setState(() => _isBusinessLoading = false);
        print('❌ 获取营业状态失败: ${response.data['message']}');
      }
    } catch (e) {
      setState(() => _isBusinessLoading = false);
      print('❌ 获取营业状态出错: $e');
    }
  }

  // 更新营业状态
  Future<void> _updateBusinessStatus(bool isOperating) async {
    try {
      setState(() => _isUpdatingStatus = true);

      final newStatus = isOperating ? 'operating' : 'manually_stopped';
      final response = await _apiService.post(
        ApiConfig.businessStatus,
        data: {'status': newStatus},
      );

      if (response.data['success'] == true) {
        setState(() {
          _businessStatusData = response.data['data'];
          _isUpdatingStatus = false;
        });
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '状态更新成功',
          backgroundColor: Colors.green,
        );
        print('✅ 营业状态更新成功: ${response.data['data']}');
      } else {
        setState(() => _isUpdatingStatus = false);
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '状态更新失败',
          backgroundColor: Colors.red,
        );
      }
    } catch (e) {
      setState(() => _isUpdatingStatus = false);
      Fluttertoast.showToast(
        msg: '更新失败: $e',
        backgroundColor: Colors.red,
      );
      print('❌ 更新营业状态出错: $e');
    }
  }

  // 获取今日统计数据
  Future<void> _loadDailyStats() async {
    try {
      setState(() => _isDailyStatsLoading = true);

      final response = await _apiService.get(ApiConfig.dailyStats);

      if (response.data['success'] == true) {
        setState(() {
          _dailyStatsData = response.data['data'];
          _isDailyStatsLoading = false;
        });
        print('✅ 今日统计数据获取成功: ${response.data['data']}');
      } else {
        setState(() => _isDailyStatsLoading = false);
        print('❌ 获取今日统计数据失败: ${response.data['message']}');
      }
    } catch (e) {
      setState(() => _isDailyStatsLoading = false);
      print('❌ 获取今日统计数据出错: $e');
    }
  }

  // 获取待处理订单数据
  Future<void> _loadPendingOrders() async {
    try {
      setState(() => _isPendingOrdersLoading = true);

      final response = await _apiService.get(ApiConfig.pendingOrders);

      if (response.data['success'] == true) {
        setState(() {
          _pendingOrdersData = response.data['data'];
          _isPendingOrdersLoading = false;
        });
        print('✅ 待处理订单数据获取成功: ${response.data['data']}');
      } else {
        setState(() => _isPendingOrdersLoading = false);
        print('❌ 获取待处理订单数据失败: ${response.data['message']}');
      }
    } catch (e) {
      setState(() => _isPendingOrdersLoading = false);
      print('❌ 获取待处理订单数据出错: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('商家中心'),
        actions: [
          IconButton(
            icon: const Icon(Icons.notifications_outlined),
            onPressed: () {
              // TODO: 通知功能
            },
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 店铺状态卡片
            _buildShopStatusCard(),

            SizedBox(height: 16.h),

            // 今日数据概览
            _buildTodayOverview(),

            SizedBox(height: 16.h),

            // 快捷功能
            _buildQuickActions(),

            SizedBox(height: 16.h),

            // 待处理事项
            _buildPendingItems(),
          ],
        ),
      ),
    );
  }

  Widget _buildShopStatusCard() {
    if (_isLoading || _isBusinessLoading) {
      return Container(
        margin: EdgeInsets.all(16.w),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFF6B35), Color(0xFFFF8C42)],
          ),
          borderRadius: BorderRadius.circular(16),
        ),
        child: Center(
          child: CircularProgressIndicator(color: Colors.white),
        ),
      );
    }

    final restaurantName = _businessStatusData?['restaurant_name'] ??
        _merchantData?['username'] ??
        '我的餐厅';
    final status = _businessStatusData?['status'] ?? 'unknown';
    final statusDisplay = _businessStatusData?['status_display'] ?? '未知状态';
    final isOperating = status == 'operating';

    return Container(
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF6B35), Color(0xFFFF8C42)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6B35).withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 5),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 店铺名称行
          Row(
            children: [
              Text(
                '🍽️',
                style: TextStyle(fontSize: 24.sp),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  restaurantName,
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),

          SizedBox(height: 12.h),

          // 状态和开关行
          Row(
            children: [
              Text(
                '状态：',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.sp,
                ),
              ),
              Text(
                isOperating ? '🟢' : '🔴',
                style: TextStyle(fontSize: 16.sp),
              ),
              SizedBox(width: 4.w),
              Text(
                statusDisplay,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              _isUpdatingStatus
                  ? SizedBox(
                      width: 20.w,
                      height: 20.w,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : Switch(
                      value: isOperating,
                      activeColor: Colors.white,
                      inactiveTrackColor: Colors.white.withOpacity(0.3),
                      onChanged: (value) {
                        _updateBusinessStatus(value);
                      },
                    ),
            ],
          ),

          SizedBox(height: 8.h),

          // 营业时间行
          Text(
            '今日营业时间 10:00–22:00',
            style: TextStyle(
              color: Colors.white.withOpacity(0.9),
              fontSize: 14.sp,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTodayOverview() {
    if (_isDailyStatsLoading) {
      return Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '今日数据',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 16.h),
            Center(
              child: CircularProgressIndicator(
                color: const Color(0xFFFF6B35),
              ),
            ),
          ],
        ),
      );
    }

    final orderCount = _dailyStatsData?['order_count'] ?? 0;
    final revenue = _dailyStatsData?['revenue'] ?? 0.0;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '今日数据',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 16.h),
          Row(
            children: [
              Expanded(
                child: _buildDataItem('订单量', '$orderCount', Icons.receipt_long),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: _buildDataItem('营业额', '¥${revenue.toStringAsFixed(2)}',
                    Icons.attach_money),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDataItem(String label, String value, IconData icon) {
    return Column(
      children: [
        Icon(icon, size: 32.sp, color: const Color(0xFFFF6B35)),
        SizedBox(height: 8.h),
        Text(
          value,
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey,
          ),
        ),
      ],
    );
  }

  Widget _buildQuickActions() {
    final actions = [
      {
        'icon': Icons.restaurant_menu,
        'label': '菜品管理',
        'onTap': () => Get.toNamed(AppRoutes.dishList),
      },
      {
        'icon': Icons.event_available,
        'label': '设置预约',
        'onTap': () {
          // 获取第一个餐厅ID
          if (_merchantData != null && _merchantData!['restaurants'] != null) {
            final restaurants = _merchantData!['restaurants'] as List;
            if (restaurants.isNotEmpty) {
              final restaurantId = restaurants[0]['id'];
              // 进入预约配置展示页面（先查看，再编辑）
              Get.to(
                  () => BookingConfigDisplayPage(restaurantId: restaurantId));
            } else {
              Fluttertoast.showToast(msg: '暂无餐厅信息');
            }
          } else {
            Fluttertoast.showToast(msg: '请先加载商家信息');
          }
        },
      },
      {
        'icon': Icons.add_box,
        'label': '参与活动',
        'onTap': () {},
      },
      // {
      //   'icon': Icons.local_offer,
      //   'label': '优惠券',
      //   'onTap': () {},
      // },
      // {
      //   'icon': Icons.assessment,
      //   'label': '经营报告',
      //   'onTap': () {},
      // },
    ];

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '快捷功能',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 16.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 4,
              childAspectRatio: 1,
            ),
            itemCount: actions.length,
            itemBuilder: (context, index) {
              final action = actions[index];
              return GestureDetector(
                onTap: action['onTap'] as VoidCallback,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 50.w,
                      height: 50.w,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Icon(
                        action['icon'] as IconData,
                        color: const Color(0xFFFF6B35),
                        size: 28.sp,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      action['label'] as String,
                      style: TextStyle(fontSize: 12.sp),
                    ),
                  ],
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPendingItems() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '待处理',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 16.h),
          _buildPendingItem(
            Icons.receipt_long,
            '待处理订单',
            _isPendingOrdersLoading
                ? '...'
                : '${_pendingOrdersData?['pending_count'] ?? 0}',
            Colors.orange,
          ),
          Divider(height: 24.h),
          _buildPendingItem(
            Icons.rate_review,
            '待回复评价',
            '0',
            Colors.blue,
          ),
          Divider(height: 24.h),
          _buildPendingItem(
            Icons.notification_important,
            '系统通知',
            '0',
            Colors.red,
          ),
        ],
      ),
    );
  }

  Widget _buildPendingItem(
      IconData icon, String title, String count, Color color) {
    return Row(
      children: [
        Container(
          width: 40.w,
          height: 40.w,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 24.sp),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Text(
            title,
            style: TextStyle(fontSize: 16.sp),
          ),
        ),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            count,
            style: TextStyle(
              color: Colors.white,
              fontSize: 14.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Icon(Icons.chevron_right, color: Colors.grey),
      ],
    );
  }
}

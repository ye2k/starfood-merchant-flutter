import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../settings/booking_config_display_page.dart';
import '../shop/business_status_page.dart';
import '../../widgets/skeleton_loader.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class HomeTabPage extends StatefulWidget {
  final Function({int? orderTabIndex})? onSwitchToOrderTab;

  const HomeTabPage({
    super.key,
    this.onSwitchToOrderTab,
  });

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

  // 营业时间相关
  Map<String, dynamic>? _businessHoursData;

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
    _loadBusinessHours();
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

  // 获取营业时间
  Future<void> _loadBusinessHours() async {
    try {
      final response = await _apiService.get(ApiConfig.businessHours);

      if (response.data['code'] == 200 && response.data['data'] != null) {
        setState(() {
          _businessHoursData = response.data['data'];
        });
        print('✅ 营业时间获取成功: ${response.data['data']}');
      } else {
        print('❌ 获取营业时间失败: ${response.data['message']}');
      }
    } catch (e) {
      print('❌ 获取营业时间出错: $e');
    }
  }

  /// 格式化今日营业时间
  String _getFormattedBusinessHours() {
    if (_businessHoursData == null) return '10:00–22:00';

    final businessHours = _businessHoursData?['businessHours'];
    if (businessHours == null) return '10:00–22:00';

    // 计算今日营业时间
    final now = DateTime.now();
    final weekdays = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday'
    ];
    final todayKey = weekdays[now.weekday - 1];

    final todayData = businessHours[todayKey];
    if (todayData == null) return '今日休息';

    if (todayData == '24hours') {
      return '24小时营业';
    }

    if (todayData is List && todayData.isNotEmpty) {
      return todayData.map((slot) {
        return '${slot['start']}-${slot['end']}';
      }).join(',');
    }

    return '10:00–22:00'; // 默认值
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
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        title: Text(
          '商家中心',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 20.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          Container(
            margin: EdgeInsets.only(right: 16.w),
            child: Stack(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.notifications_outlined,
                    color: Colors.black87,
                    size: 24.sp,
                  ),
                  onPressed: () {
                    // TODO: 通知功能
                  },
                ),
                Positioned(
                  right: 8.w,
                  top: 8.h,
                  child: Container(
                    width: 8.w,
                    height: 8.h,
                    decoration: const BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        color: const Color(0xFFFF6B35),
        onRefresh: () async {
          await Future.wait([
            _loadMerchantInfo(),
            _loadBusinessStatus(),
            _loadBusinessHours(),
            _loadDailyStats(),
            _loadPendingOrders(),
          ]);
        },
        child: SingleChildScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          child: Column(
            children: [
              SizedBox(height: 8.h),

              // 店铺状态卡片
              _buildShopStatusCard(),

              SizedBox(height: 20.h),

              // 今日数据概览
              _buildTodayOverview(),

              SizedBox(height: 20.h),

              // 快捷功能
              _buildQuickActions(),

              SizedBox(height: 20.h),

              // 待处理事项
              _buildPendingItems(),

              // 底部安全区域
              SizedBox(height: 32.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildShopStatusCard() {
    if (_isLoading || _isBusinessLoading) {
      return const ShopStatusSkeleton();
    }

    final restaurantName = _businessStatusData?['restaurant_name'] ??
        _merchantData?['username'] ??
        '我的餐厅';
    final status = _businessStatusData?['status'] ?? 'unknown';
    final statusDisplay = _businessStatusData?['status_display'] ?? '未知状态';
    final isOperating = status == 'operating';

    return GestureDetector(
      onTap: () {
        Get.to(() => const BusinessStatusPage());
      },
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        padding: EdgeInsets.all(24.w),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [Color(0xFFFF6B35), Color(0xFFFF8C42), Color(0xFFFFA726)],
          ),
          borderRadius: BorderRadius.circular(20),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF6B35).withOpacity(0.4),
              blurRadius: 20,
              offset: const Offset(0, 8),
              spreadRadius: 0,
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

            // 状态行（移除开关）
            Row(
              children: [
                // Text(
                //   '状态：',
                //   style: TextStyle(
                //     color: Colors.white,
                //     fontSize: 16.sp,
                //   ),
                // ),
                // Text(
                //   isOperating ? '🟢' : '🔴',
                //   style: TextStyle(fontSize: 16.sp),
                // ),
                // SizedBox(width: 4.w),
                // Text(
                //   statusDisplay,
                //   style: TextStyle(
                //     color: Colors.white,
                //     fontSize: 16.sp,
                //     fontWeight: FontWeight.w500,
                //   ),
                // ),

                // 营业时间行
                Text(
                  '$statusDisplay · 今日 ${_getFormattedBusinessHours()}',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 14.sp,
                  ),
                ),
                const Spacer(),
                // 添加箭头图标提示可以点击
                Icon(
                  Icons.arrow_forward_ios,
                  color: Colors.white.withOpacity(0.8),
                  size: 16.sp,
                ),
              ],
            ),
//
            // SizedBox(height: 8.h),

            // // 营业时间行
            // Text(
            //   // '今日营业时间 10:00–22:00',
            //   '营业中 · 今日 10:00–22:00',
            //   style: TextStyle(
            //     color: Colors.white.withOpacity(0.9),
            //     fontSize: 14.sp,
            //   ),
            // ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayOverview() {
    if (_isDailyStatsLoading) {
      return const TodayOverviewSkeleton();
    }

    final orderCount = _dailyStatsData?['order_count'] ?? 0;
    final revenue = _dailyStatsData?['revenue'] ?? 0.0;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.analytics_outlined,
                  color: const Color(0xFFFF6B35),
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Text(
                '今日数据',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Row(
            children: [
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    widget.onSwitchToOrderTab?.call(orderTabIndex: 0);
                  },
                  child:
                      _buildDataItem('订单量', '$orderCount', Icons.receipt_long),
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    widget.onSwitchToOrderTab?.call(orderTabIndex: 0);
                  },
                  child: _buildDataItem('营业额', '¥${revenue.toStringAsFixed(2)}',
                      Icons.attach_money),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDataItem(String label, String value, IconData icon) {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 24.sp,
              fontWeight: FontWeight.w800,
              color: const Color(0xFFFF6B35),
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            label,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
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
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.apps_outlined,
                  color: const Color(0xFFFF6B35),
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Text(
                '快捷功能',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3, // 改为3列，避免拥挤
              childAspectRatio: 0.9, // 调整高宽比，给文字更多空间
              crossAxisSpacing: 16.w,
              mainAxisSpacing: 16.h,
            ),
            itemCount: actions.length,
            itemBuilder: (context, index) {
              final action = actions[index];
              return GestureDetector(
                onTap: action['onTap'] as VoidCallback,
                child: Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F9FA),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: Colors.grey.withOpacity(0.1),
                      width: 1,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Container(
                        width: 48.w,
                        height: 48.w,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: Icon(
                          action['icon'] as IconData,
                          color: const Color(0xFFFF6B35),
                          size: 24.sp,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        action['label'] as String,
                        style: TextStyle(
                          fontSize: 11.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _buildPendingItems() {
    if (_isPendingOrdersLoading) {
      return const PendingItemsSkeleton();
    }

    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 0), // 移除底部边距，在外层处理
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Icon(
                  Icons.pending_actions_outlined,
                  color: const Color(0xFFFF6B35),
                  size: 20.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Text(
                '待处理',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          GestureDetector(
            onTap: () {
              widget.onSwitchToOrderTab?.call(orderTabIndex: 1);
            },
            child: _buildPendingItem(
              Icons.receipt_long,
              '待处理订单',
              _isPendingOrdersLoading
                  ? '...'
                  : '${_pendingOrdersData?['pending_count'] ?? 0}',
              Colors.orange,
              showBadgeAlways: true, // 待处理订单徽标一直显示
            ),
          ),
          Divider(
            height: 24.h,
            color: Colors.grey[200],
            thickness: 1,
            indent: 60.w,
          ),
          _buildPendingItem(
            Icons.rate_review,
            '待回复评价',
            '0', // 这里应该从API获取真实数据
            Colors.blue,
            // showBadgeAlways默认为false，只有非0才显示徽标
          ),
          Divider(
            height: 24.h,
            color: Colors.grey[200],
            thickness: 1,
            indent: 60.w,
          ),
          _buildPendingItem(
            Icons.notification_important,
            '系统通知',
            '0', // 这里应该从API获取真实数据
            Colors.red,
            // showBadgeAlways默认为false，只有非0才显示徽标
          ),
        ],
      ),
    );
  }

  Widget _buildPendingItem(
      IconData icon, String title, String count, Color color,
      {bool showBadgeAlways = false}) {
    // 判断是否显示徽标
    bool shouldShowBadge =
        showBadgeAlways || (count != '0' && count.isNotEmpty);

    return Container(
      padding: EdgeInsets.symmetric(vertical: 8.h),
      child: Row(
        children: [
          Container(
            width: 44.w,
            height: 44.w,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: color, size: 22.sp),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Text(
              title,
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ),
          // 条件显示徽标
          if (shouldShowBadge) ...[
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: color,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: color.withOpacity(0.3),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Text(
                count,
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
            SizedBox(width: 12.w),
          ] else
            SizedBox(width: 12.w), // 保持布局一致性
          Icon(
            Icons.chevron_right_rounded,
            color: Colors.grey[400],
            size: 20.sp,
          ),
        ],
      ),
    );
  }
}

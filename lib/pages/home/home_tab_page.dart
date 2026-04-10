import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import 'package:starfood_merchant/pages/member/member_benefit_page.dart';
import '../../routes/app_routes.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../settings/booking_config_display_page.dart';
import '../shop/business_status_page.dart';
import '../member/member_benefit_display_page.dart';
import '../../widgets/skeleton_loader.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../utils/permission_helper.dart';
import '../../widgets/verification_dialogs.dart';

class HomeTabPage extends StatefulWidget {
  final Function({int? orderTabIndex})? onSwitchToOrderTab;

  const HomeTabPage({
    super.key,
    this.onSwitchToOrderTab,
  });

  @override
  State<HomeTabPage> createState() => _HomeTabPageState();
}

class _HomeTabPageState extends State<HomeTabPage> with WidgetsBindingObserver {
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

  // 待处理投诉通知计数（WS 推送实时更新）
  int _complaintCount = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _restorePermissions();
    _loadMerchantInfo();
    _loadBusinessStatus();
    _loadBusinessHours();
    _loadDailyStats();
    _loadPendingOrders();
    _loadComplaintCount();
  }

  /// 从 API 加载待处理投诉数量
  Future<void> _loadComplaintCount() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final info = prefs.getString('selected_restaurant');
      if (info == null) return;
      final restaurantId = jsonDecode(info)['id'];
      final response = await _apiService.get(
        ApiConfig.merchantComplaints,
        params: {'restaurant_id': restaurantId.toString()},
      );
      if (response.data['status'] == 'success') {
        final list = response.data['data'] as List;
        final pending = list.where((c) => c['status'] == 'pending').length;
        if (mounted) setState(() => _complaintCount = pending);
      }
    } catch (e) {
      print('❌ [首页] 加载投诉数量失败: $e');
    }
  }

  /// WS 新投诉回调（由 MainPage 调用）
  void onNewComplaint(Map<String, dynamic> data) {
    if (mounted) setState(() => _complaintCount++);
    print('🚨 [首页] 新投诉通知，当前计数: $_complaintCount');
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      // 应用从后台恢复或热加载时，重新加载数据
      refreshAllData();
    }
  }

  /// 刷新所有数据（公开方法，供外部调用）
  Future<void> refreshAllData() async {
    await Future.wait([
      _loadMerchantInfo(),
      _loadBusinessStatus(),
      _loadBusinessHours(),
      _loadDailyStats(),
      _loadPendingOrders(),
      _loadComplaintCount(),
    ]);
  }

  /// 恢复权限状态
  Future<void> _restorePermissions() async {
    await PermissionHelper.restorePermissionsFromStorage();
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

      // 🔐 员工可以查看营业状态，只是不能修改
      final response = await _apiService.get(ApiConfig.businessStatus);

      if (response.data['success'] == true) {
        setState(() {
          _businessStatusData = response.data['data'];
          // 根据权限设置是否可编辑
          _businessStatusData!['can_edit'] =
              PermissionHelper.canEditBusinessStatus();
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
      // 🔐 员工可以查看营业时间，只是不能修改
      final response = await _apiService.get(ApiConfig.businessHours);

      if (response.data['code'] == 200 && response.data['data'] != null) {
        setState(() {
          _businessHoursData = response.data['data'];
          // 根据权限设置是否可编辑
          _businessHoursData!['can_edit'] =
              PermissionHelper.canEditBusinessHours();
        });
        print('✅ 营业时间获取成功: ${response.data['data']}');
      } else {
        print('❌ 获取营业时间失败: ${response.data['message']}');
      }
    } catch (e) {
      setState(() {
        // 如果API调用失败，设置默认营业时间
        _businessHoursData = {
          'businessHours': {
            'monday': [
              {'start': '10:00', 'end': '22:00'}
            ],
            'tuesday': [
              {'start': '10:00', 'end': '22:00'}
            ],
            'wednesday': [
              {'start': '10:00', 'end': '22:00'}
            ],
            'thursday': [
              {'start': '10:00', 'end': '22:00'}
            ],
            'friday': [
              {'start': '10:00', 'end': '22:00'}
            ],
            'saturday': [
              {'start': '10:00', 'end': '22:00'}
            ],
            'sunday': [
              {'start': '10:00', 'end': '22:00'}
            ],
          },
          'can_edit': false, // 标记不可编辑
        };
      });
      print('❌ 获取营业时间出错，使用默认时间: $e');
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

      // 🔐 检查权限：员工无权查看营收数据
      if (!PermissionHelper.canViewRevenue()) {
        // 员工用户：只显示订单量，隐藏营收数据
        setState(() {
          _dailyStatsData = {
            'total_orders': 0, // 订单量可以显示（会从待处理订单API获取）
            'total_revenue': 0, // 营收隐藏
            'avg_order_value': 0, // 客单价隐藏
            'can_view_revenue': false, // 标记无权限查看营收
          };
          _isDailyStatsLoading = false;
        });
        print('ℹ️ [权限控制] 员工权限，隐藏营收数据');
        return;
      }

      final response = await _apiService.get(ApiConfig.dailyStats);

      if (response.data['success'] == true) {
        setState(() {
          _dailyStatsData = response.data['data'];
          _dailyStatsData!['can_view_revenue'] = true; // 管理员可查看营收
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
          Stack(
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
          GestureDetector(
            onTap: () {
              Get.toNamed(AppRoutes.settings);
            },
            child: Container(
              margin: EdgeInsets.only(right: 16.w),
              child: CircleAvatar(
                radius: 18.r,
                backgroundColor: const Color(0xFFFF6B35).withOpacity(0.15),
                backgroundImage: (_merchantData?['avatar'] != null &&
                        (_merchantData!['avatar'] as String).isNotEmpty)
                    ? NetworkImage(_merchantData!['avatar'] as String)
                    : null,
                child: (_merchantData?['avatar'] == null ||
                        (_merchantData!['avatar'] as String).isEmpty)
                    ? Icon(
                        Icons.person,
                        color: const Color(0xFFFF6B35),
                        size: 20.sp,
                      )
                    : null,
              ),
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
        // 🔐 检查权限：只有管理员可以进入营业状态编辑页面
        if (PermissionHelper.canEditBusinessStatus()) {
          Get.to(() => const BusinessStatusPage());
        } else {
          // 员工用户提示无权限
          Fluttertoast.showToast(msg: '员工权限无法修改营业状态，如需修改请联系管理员');
        }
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

    // 🔐 根据权限决定营业额显示内容
    final revenueDisplay = PermissionHelper.canViewRevenue()
        ? '¥${revenue.toStringAsFixed(2)}' // 管理员：显示真实营收
        : '---'; // 员工：显示占位符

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
                  onTap: PermissionHelper.canViewRevenue()
                      ? () {
                          widget.onSwitchToOrderTab?.call(orderTabIndex: 0);
                        }
                      : () {
                          // 员工点击营业额时提示无权限
                          Fluttertoast.showToast(msg: '员工权限无法查看营收数据');
                        },
                  child:
                      _buildDataItem('营业额', revenueDisplay, Icons.attach_money),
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
    // 🔐 根据权限筛选可用的快捷功能
    final allActions = [
      {
        'icon': Icons.restaurant_menu,
        'label': '菜品管理',
        'onTap': () => Get.toNamed(AppRoutes.dishList),
        'permission': 'edit_dish_price', // 需要菜品编辑权限
      },
      {
        'icon': Icons.event_available,
        'label': '设置预约',
        'onTap': () async {
          // 从SharedPreferences获取餐厅信息
          try {
            final prefs = await SharedPreferences.getInstance();
            final restaurantInfoStr = prefs.getString('selected_restaurant');

            if (restaurantInfoStr != null) {
              final restaurantInfo = jsonDecode(restaurantInfoStr);
              final restaurantId = restaurantInfo['id'];
              print('📍 [设置预约] 使用餐厅ID: $restaurantId');

              // 进入预约配置展示页面（先查看，再编辑）
              Get.to(
                  () => BookingConfigDisplayPage(restaurantId: restaurantId));
            } else {
              Fluttertoast.showToast(msg: '暂无餐厅信息，请先选择餐厅');
            }
          } catch (e) {
            print('❌ [设置预约] 获取餐厅信息失败: $e');
            Fluttertoast.showToast(msg: '获取餐厅信息失败');
          }
        },
        'permission': 'edit_reservation_config', // 需要预约配置编辑权限
      },
      {
        'icon': Icons.add_box,
        'label': '参与活动',
        'onTap': () {
          // 导航到商家活动参与页面
          Get.toNamed(AppRoutes.merchantActivities);
        },
        'permission': 'view_marketing', // 需要营销活动权限
      },
      {
        'icon': Icons.group,
        'label': '成员管理',
        'onTap': () {
          Get.toNamed(AppRoutes.memberManagement);
        },
        'permission': 'access_member_management', // 需要成员管理权限
      },
      {
        'icon': Icons.card_membership,
        'label': '会员优惠',
        'onTap': () async {
          // 从SharedPreferences获取餐厅信息
          try {
            final prefs = await SharedPreferences.getInstance();
            final restaurantInfoStr = prefs.getString('selected_restaurant');

            if (restaurantInfoStr != null) {
              final restaurantInfo = jsonDecode(restaurantInfoStr);
              final restaurantId = restaurantInfo['id'];
              print('📍 [会员优惠] 使用餐厅ID: $restaurantId');

              // 进入会员优惠展示页面（先查看，再编辑）
              Get.to(() => MemberBenefitPage(restaurantId: restaurantId));
            } else {
              Fluttertoast.showToast(msg: '暂无餐厅信息，请先选择餐厅');
            }
          } catch (e) {
            print('❌ [会员优惠] 获取餐厅信息失败: $e');
            Fluttertoast.showToast(msg: '获取餐厅信息失败');
          }
        },
        'permission': 'edit_member_benefit', // 需要会员优惠编辑权限
      },
      {
        'icon': Icons.verified_user,
        'label': '到店验证',
        'onTap': () async {
          // 显示完整的验证+桌号选择流程
          final result =
              await VerificationDialogs.showVerificationAndTableFlow(context);
          if (result != null && result.verified) {
            try {
              // 显示加载提示
              Fluttertoast.showToast(
                msg: '正在确认到店...',
                backgroundColor: Colors.orange,
              );

              // 调用确认到店API
              final response = await _apiService.post(
                ApiConfig.confirmArrival,
                data: {
                  'verification_code': result.verificationCode,
                  'table_name': result.selectedTable,
                  'confirmed_by': 'merchant', // 标识是商家确认
                },
              );

              if (response.data['success'] == true) {
                // 到店确认成功
                Fluttertoast.showToast(
                  msg: result.selectedTable != null
                      ? '到店确认成功！桌号：${result.selectedTable}'
                      : '到店确认成功！',
                  backgroundColor: Colors.green,
                );
                print(
                    '🎉 到店确认成功 - 验证码: ${result.verificationCode}, 桌号: ${result.selectedTable}');

                // 刷新数据
                await Future.wait([
                  _loadDailyStats(),
                  _loadPendingOrders(),
                ]);
              } else {
                // 确认失败
                Fluttertoast.showToast(
                  msg: response.data['message'] ?? '到店确认失败',
                  backgroundColor: Colors.red,
                );
              }
            } catch (e) {
              print('❌ 到店确认API错误: $e');
              Fluttertoast.showToast(
                msg: '网络错误，请重试',
                backgroundColor: Colors.red,
              );
            }
          }
        },
        'permission': 'scan_checkin', // 需要扫码到店权限
      },
      {
        'icon': Icons.rule,
        'label': '预订限制',
        'onTap': () async {
          // 从SharedPreferences获取餐厅信息
          try {
            final prefs = await SharedPreferences.getInstance();
            final restaurantInfoStr = prefs.getString('selected_restaurant');

            if (restaurantInfoStr != null) {
              final restaurantInfo = jsonDecode(restaurantInfoStr);
              final restaurantId = restaurantInfo['id'];
              print(' [预订限制规则] 使用餐厅ID: $restaurantId');

              // 进入违约规则配置页面
              Get.toNamed(AppRoutes.violationRules, arguments: {
                'restaurantId': restaurantId,
                'restaurantName': restaurantInfo['name'] ?? '餐厅',
              });
            } else {
              Fluttertoast.showToast(msg: '暂无餐厅信息，请先选择餐厅');
            }
          } catch (e) {
            print(' [预订限制规则] 获取餐厅信息失败: $e');
            Fluttertoast.showToast(msg: '获取餐厅信息失败');
          }
        },
        'permission': 'edit_violation_rules', // 需要违约规则编辑权限
      },
      {
        'icon': Icons.block,
        'label': '黑名单管理',
        'onTap': () {
          // 进入黑名单管理页面
          Get.toNamed(AppRoutes.blacklistManagement);
        },
        'permission': 'manage_blacklist', // 需要黑名单管理权限
      },
    ];

    // 店长显示所有功能，其他角色根据权限筛选
    final actions = PermissionHelper.isOwner()
        ? allActions // 店长显示所有快捷功能
        : allActions.where((action) {
            final permission = action['permission'] as String;
            switch (permission) {
              case 'edit_dish_price':
                return PermissionHelper.canEditDishPrice();
              case 'edit_reservation_config':
                return PermissionHelper.hasPermission(
                    'edit_reservation_config');
              case 'view_marketing':
                return PermissionHelper.canViewMarketing();
              case 'access_member_management':
                return PermissionHelper.canAccessMemberManagement();
              case 'edit_member_benefit':
                return PermissionHelper.canEditMemberBenefit();
              case 'scan_checkin':
                return PermissionHelper.hasPermission('scan_checkin'); // 到店验证权限
              case 'edit_violation_rules':
                return PermissionHelper.hasPermission(
                    'edit_violation_rules'); // 预订限制权限
              case 'manage_blacklist':
                return PermissionHelper.hasPermission(
                    'manage_blacklist'); // 黑名单管理权限
              default:
                return true;
            }
          }).toList();

    // 🔍 如果员工没有任何快捷功能权限，显示提示
    if (actions.isEmpty) {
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
                  '快捷功能1',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            SizedBox(height: 16.h),
            Container(
              padding: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                color: const Color(0xFFF8F9FA),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.grey[600],
                    size: 20.sp,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      '员工权限暂无可用的快捷功能\n如需使用相关功能，请联系管理员',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      );
    }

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
                '快捷功能3',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          LayoutBuilder(
            builder: (context, constraints) {
              const int columns = 4;
              const double hGap = 8;
              const double vGap = 12;
              // 每格实际可用宽度
              final double itemWidth =
                  (constraints.maxWidth - hGap * (columns - 1)) / columns;
              // 图标容器占格宽的 60%
              final double iconBox = itemWidth * 0.60;
              // 图标本身占容器的 55%
              final double iconSize = iconBox * 0.55;
              // 文字高度估算（单行）
              const double textH = 13.0;
              // 每格总高度 = 上内边距 + 图标 + 间隔 + 文字 + 下内边距
              final double itemHeight = 8 + iconBox + 6 + textH + 8;
              final double aspectRatio = itemWidth / itemHeight;

              return GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  childAspectRatio: aspectRatio,
                  crossAxisSpacing: hGap,
                  mainAxisSpacing: vGap,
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
                          width: iconBox,
                          height: iconBox,
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Icon(
                            action['icon'] as IconData,
                            color: const Color(0xFFFF6B35),
                            size: iconSize,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          action['label'] as String,
                          style: TextStyle(
                            fontSize: 10.sp,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                          textAlign: TextAlign.center,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ),
                  );
                },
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
          Divider(
            height: 24.h,
            color: Colors.grey[200],
            thickness: 1,
            indent: 60.w,
          ),
          GestureDetector(
            onTap: () async {
              final prefs = await SharedPreferences.getInstance();
              final info = prefs.getString('selected_restaurant');
              if (info != null) {
                final restaurantId = jsonDecode(info)['id'];
                await Get.toNamed(
                  AppRoutes.complaintNotifications,
                  arguments: {'restaurantId': restaurantId},
                );
                _loadComplaintCount();
              }
            },
            child: _buildPendingItem(
              Icons.warning_amber_rounded,
              '待处理通知',
              '$_complaintCount',
              Colors.deepOrange,
              showBadgeAlways: true,
            ),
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

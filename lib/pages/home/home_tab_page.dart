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
import '../order/merchant_create_order_page.dart';
import '../../widgets/skeleton_loader.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../utils/permission_helper.dart';
import '../../widgets/verification_dialogs.dart';
import 'dish_analysis_page.dart';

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

            // 如果有老字号年份，显示出来
            if (restaurant['heritage_years'] != null &&
                restaurant['heritage_years'] > 0) {
              print('     🏛️  老字号: ${restaurant['heritage_years']}年');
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
      final response = await _apiService.get(ApiConfig.pendingOrders);

      if (response.data['success'] == true) {
        print('✅ 待处理订单数据获取成功: ${response.data['data']}');
      } else {
        print('❌ 获取待处理订单数据失败: ${response.data['message']}');
      }
    } catch (e) {
      print('❌ 获取待处理订单数据出错: $e');
    }
  }

  String _formatNumberWithCommas(double number) {
    List<String> parts = number.toStringAsFixed(2).split('.');
    String integerPart = parts[0];
    String decimalPart = parts[1];

    RegExp reg = RegExp(r'(\d{1,3})(?=(\d{3})+(?!\d))');
    integerPart = integerPart.replaceAllMapped(reg, (Match m) => '${m[1]},');

    return '$integerPart.$decimalPart';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: const Color(0xFFF5F7FB),
        titleSpacing: 20.w,
        automaticallyImplyLeading: false,
        title: Text(
          '商家中心',
          style: TextStyle(
            color: Colors.black,
            fontSize: 26.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        actions: [
          // 消息通知
          GestureDetector(
            onTap: () {
              Get.toNamed(AppRoutes.systemNotifications);
            },
            child: Container(
              margin: EdgeInsets.symmetric(vertical: 10.h),
              width: 44.w,
              height: 44.h,
              alignment: Alignment.center,
              child: Stack(
                alignment: Alignment.center,
                children: [
                  Icon(
                    Icons.notifications_none_rounded,
                    color: Colors.black,
                    size: 26.sp,
                  ),
                  Positioned(
                    right: 4.w,
                    top: 4.h,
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
          ),
          // 到店验证/扫码
          GestureDetector(
            onTap: () async {
              final result =
                  await VerificationDialogs.showVerificationAndTableFlow(
                      context);
              if (result != null && result.verified) {
                try {
                  Fluttertoast.showToast(
                    msg: '正在确认到店...',
                    backgroundColor: Colors.orange,
                  );
                  final response = await _apiService.post(
                    ApiConfig.confirmArrival,
                    data: {
                      'verification_code': result.verificationCode,
                      'table_name': result.selectedTable,
                      'confirmed_by': 'merchant',
                    },
                  );
                  if (response.data['success'] == true) {
                    Fluttertoast.showToast(
                      msg: result.selectedTable != null
                          ? '到店确认成功！桌号：${result.selectedTable}'
                          : '到店确认成功！',
                      backgroundColor: Colors.green,
                    );
                    await Future.wait([
                      _loadDailyStats(),
                      _loadPendingOrders(),
                    ]);
                  } else {
                    Fluttertoast.showToast(
                      msg: response.data['message'] ?? '到店确认失败',
                      backgroundColor: Colors.red,
                    );
                  }
                } catch (e) {
                  Fluttertoast.showToast(
                    msg: '网络错误，请重试',
                    backgroundColor: Colors.red,
                  );
                }
              }
            },
            child: Container(
              margin: EdgeInsets.only(right: 16.w, left: 8.w),
              width: 44.w,
              height: 44.h,
              alignment: Alignment.center,
              child: Icon(
                Icons.qr_code_scanner_rounded,
                color: Colors.black,
                size: 26.sp,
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
        '味来小馆';
    final statusDisplay = _businessStatusData?['status_display'] ?? '营业中';

    // 获取头像/店铺封面
    final String? avatarUrl = _merchantData?['avatar'] as String?;
    String? coverImage = avatarUrl;
    String typesDisplay = '川菜 · 家常菜';
    final List? restaurants = _merchantData?['restaurants'] as List?;
    if (restaurants != null && restaurants.isNotEmpty) {
      final restaurant = restaurants[0];
      if (coverImage == null || coverImage.isEmpty) {
        coverImage = restaurant['cover_image'] as String?;
      }
      final typeNames = restaurant['restaurant_type_names'] as List?;
      if (typeNames != null && typeNames.isNotEmpty) {
        typesDisplay = typeNames.join(' · ');
      }
    }

    Widget imageWidget;
    if (coverImage != null && coverImage.isNotEmpty) {
      imageWidget = ClipRRect(
        borderRadius: BorderRadius.circular(16.r),
        child: Image.network(
          coverImage,
          width: 64.w,
          height: 64.w,
          fit: BoxFit.cover,
          errorBuilder: (context, error, stackTrace) => Container(
            width: 64.w,
            height: 64.w,
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35).withOpacity(0.1),
              borderRadius: BorderRadius.circular(16.r),
            ),
            alignment: Alignment.center,
            child: Icon(
              Icons.storefront_rounded,
              color: const Color(0xFFFF6B35),
              size: 32.sp,
            ),
          ),
        ),
      );
    } else {
      imageWidget = Container(
        width: 64.w,
        height: 64.w,
        decoration: BoxDecoration(
          color: const Color(0xFFFF6B35).withOpacity(0.1),
          borderRadius: BorderRadius.circular(16.r),
        ),
        alignment: Alignment.center,
        child: Icon(
          Icons.storefront_rounded,
          color: const Color(0xFFFF6B35),
          size: 32.sp,
        ),
      );
    }

    return GestureDetector(
      onTap: () {
        // 🔐 检查权限：只有管理员可以进入营业状态编辑页面
        if (PermissionHelper.canEditBusinessStatus()) {
          Get.to(() => const BusinessStatusPage());
        } else {
          Fluttertoast.showToast(msg: '员工权限无法修改营业状态，如需修改请联系管理员');
        }
      },
      child: Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10.r,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            // 左边图片
            imageWidget,
            SizedBox(width: 16.w),
            // 中间内容
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          restaurantName,
                          style: TextStyle(
                            color: Colors.black87,
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      // 营业状态标签 "营业中"
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F7F0),
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Text(
                          statusDisplay,
                          style: TextStyle(
                            color: const Color(0xFF00B578),
                            fontSize: 10.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          typesDisplay,
                          style: TextStyle(
                            color: Colors.grey[500],
                            fontSize: 13.sp,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 4.w),
                      // Icon(
                      //   Icons.chevron_right_rounded,
                      //   color: Colors.grey[400],
                      //   size: 16.sp,
                      // ),
                    ],
                  ),
                ],
              ),
            ),
            // 最右侧箭头
            Icon(
              Icons.chevron_right_rounded,
              color: Colors.grey[400],
              size: 24.sp,
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTodayOverview() {
    if (_isDailyStatsLoading) {
      return const TodayOverviewSkeleton();
    }

    final orderCount = _dailyStatsData?['order_count'] ?? 128;
    final revenue = _dailyStatsData?['revenue'] ?? 8680.0;

    // 格式化营业额
    final String formattedRevenue = PermissionHelper.canViewRevenue()
        ? _formatNumberWithCommas(revenue.toDouble())
        : '---';

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10.r,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '今日数据',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black,
                ),
              ),
              GestureDetector(
                onTap: () {
                  widget.onSwitchToOrderTab?.call(orderTabIndex: 0);
                },
                child: Row(
                  children: [
                    Text(
                      '更多',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                    Icon(
                      Icons.chevron_right_rounded,
                      color: Colors.grey[400],
                      size: 16.sp,
                    ),
                  ],
                ),
              ),
            ],
          ),
          SizedBox(height: 24.h),
          Row(
            children: [
              // 营业额
              Expanded(
                child: GestureDetector(
                  onTap: PermissionHelper.canViewRevenue()
                      ? () {
                          widget.onSwitchToOrderTab?.call(orderTabIndex: 0);
                        }
                      : () {
                          Fluttertoast.showToast(msg: '员工权限无法查看营收数据');
                        },
                  child: Column(
                    children: [
                      Container(
                        width: 44.w,
                        height: 44.w,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE8F2FF),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        alignment: Alignment.center,
                        child: Text(
                          '¥',
                          style: TextStyle(
                            color: const Color(0xFF2F80ED),
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '营业额(元)',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        formattedRevenue,
                        style: TextStyle(
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              // 有效订单
              Expanded(
                child: GestureDetector(
                  onTap: () {
                    widget.onSwitchToOrderTab?.call(orderTabIndex: 0);
                  },
                  child: Column(
                    children: [
                      Container(
                        width: 44.w,
                        height: 44.w,
                        decoration: BoxDecoration(
                          color: const Color(0xFFE6F7F0),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        alignment: Alignment.center,
                        child: Icon(
                          Icons.local_mall_rounded,
                          color: const Color(0xFF00B578),
                          size: 20.sp,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '有效订单(单)',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[500],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '$orderCount',
                        style: TextStyle(
                          fontSize: 20.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    // 🔐 根据权限筛选可用的快捷功能
    final allActions = [
      {
        'icon': Icons.room_service_rounded,
        'label': '菜品管理',
        'color': const Color(0xFFFF8F00),
        'onTap': () => Get.toNamed(AppRoutes.dishList),
        'permission': 'edit_dish_price',
      },
      {
        'icon': Icons.person_rounded,
        'label': '成员管理',
        'color': const Color(0xFF2F80ED),
        'onTap': () => Get.toNamed(AppRoutes.memberManagement),
        'permission': 'access_member_management',
      },
      {
        'icon': Icons.bar_chart_rounded,
        'label': '菜品分析',
        'color': const Color(0xFF00B578),
        'onTap': () => Get.to(() => const DishAnalysisPage()),
        'permission': 'view_marketing',
      },
      {
        'icon': Icons.assignment_rounded,
        'label': '创建订单',
        'color': const Color(0xFFFFB900),
        'onTap': () => Get.to(() => const MerchantCreateOrderPage()),
        'permission': 'edit_dish_price',
      },
      {
        'icon': Icons.qr_code_scanner_rounded,
        'label': '到店验证',
        'color': const Color(0xFF2D9CDB),
        'onTap': () async {
          final result =
              await VerificationDialogs.showVerificationAndTableFlow(context);
          if (result != null && result.verified) {
            try {
              Fluttertoast.showToast(
                  msg: '正在确认到店...', backgroundColor: Colors.orange);
              final response = await _apiService.post(
                ApiConfig.confirmArrival,
                data: {
                  'verification_code': result.verificationCode,
                  'table_name': result.selectedTable,
                  'confirmed_by': 'merchant',
                },
              );
              if (response.data['success'] == true) {
                Fluttertoast.showToast(
                  msg: result.selectedTable != null
                      ? '到店确认成功！桌号：${result.selectedTable}'
                      : '到店确认成功！',
                  backgroundColor: Colors.green,
                );
                await Future.wait([_loadDailyStats(), _loadPendingOrders()]);
              } else {
                Fluttertoast.showToast(
                  msg: response.data['message'] ?? '到店确认失败',
                  backgroundColor: Colors.red,
                );
              }
            } catch (e) {
              Fluttertoast.showToast(
                  msg: '网络错误，请重试', backgroundColor: Colors.red);
            }
          }
        },
        'permission': 'scan_checkin',
      },
      {
        'icon': Icons.admin_panel_settings_rounded,
        'label': '黑名单管理',
        'color': const Color(0xFFEB5757),
        'onTap': () => Get.toNamed(AppRoutes.blacklistManagement),
        'permission': 'manage_blacklist',
      },
      {
        'icon': Icons.event_available_rounded,
        'label': '设置预约',
        'color': const Color(0xFF9B51E0),
        'onTap': () async {
          try {
            final prefs = await SharedPreferences.getInstance();
            final restaurantInfoStr = prefs.getString('selected_restaurant');
            if (restaurantInfoStr != null) {
              final restaurantInfo = jsonDecode(restaurantInfoStr);
              final restaurantId = restaurantInfo['id'];
              Get.to(
                  () => BookingConfigDisplayPage(restaurantId: restaurantId));
            } else {
              Fluttertoast.showToast(msg: '暂无餐厅信息，请先选择餐厅');
            }
          } catch (e) {
            Fluttertoast.showToast(msg: '获取餐厅信息失败');
          }
        },
        'permission': 'edit_reservation_config',
      },
      {
        'icon': Icons.schedule_rounded,
        'label': '预订限制',
        'color': const Color(0xFF2F80ED),
        'onTap': () async {
          try {
            final prefs = await SharedPreferences.getInstance();
            final restaurantInfoStr = prefs.getString('selected_restaurant');
            if (restaurantInfoStr != null) {
              final restaurantInfo = jsonDecode(restaurantInfoStr);
              final restaurantId = restaurantInfo['id'];
              Get.toNamed(AppRoutes.violationRules, arguments: {
                'restaurantId': restaurantId,
                'restaurantName': restaurantInfo['name'] ?? '餐厅',
              });
            } else {
              Fluttertoast.showToast(msg: '暂无餐厅信息，请先选择餐厅');
            }
          } catch (e) {
            Fluttertoast.showToast(msg: '获取餐厅信息失败');
          }
        },
        'permission': 'edit_violation_rules',
      },
      {
        'icon': Icons.card_giftcard_rounded,
        'label': '参与活动',
        'color': const Color(0xFFF45B96),
        'onTap': () => Get.toNamed(AppRoutes.merchantActivities),
        'permission': 'view_marketing',
      },
      {
        'icon': Icons.local_offer_rounded,
        'label': '添加标签',
        'color': const Color(0xFF13C2C2),
        'onTap': () => Get.toNamed(AppRoutes.storeTags),
        'permission': 'manage_store_tags',
      },
    ];

    final actions = PermissionHelper.isOwner()
        ? allActions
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
                return PermissionHelper.hasPermission('scan_checkin');
              case 'edit_violation_rules':
                return PermissionHelper.hasPermission('edit_violation_rules');
              case 'manage_store_tags':
                return PermissionHelper.hasPermission('manage_store_tags');
              case 'manage_blacklist':
                return PermissionHelper.hasPermission('manage_blacklist');
              default:
                return true;
            }
          }).toList();

    if (actions.isEmpty) {
      return Container(
        margin: EdgeInsets.symmetric(horizontal: 16.w),
        padding: EdgeInsets.all(20.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(20.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.02),
              blurRadius: 10.r,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: Row(
          children: [
            Icon(Icons.info_outline, color: Colors.grey[600], size: 20.sp),
            SizedBox(width: 8.w),
            Expanded(
              child: Text(
                '员工权限暂无可用的快捷功能\n如需使用相关功能，请联系管理员',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.fromLTRB(12.w, 24.h, 12.w, 16.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 10.r,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: LayoutBuilder(
        builder: (context, constraints) {
          const int columns = 4;
          const double hGap = 8;
          const double vGap = 20;

          final double itemWidth =
              (constraints.maxWidth - hGap * (columns - 1)) / columns;
          final double iconBoxSize = 48.w;

          return GridView.builder(
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: columns,
              childAspectRatio: itemWidth / (iconBoxSize + 28.h),
              crossAxisSpacing: hGap,
              mainAxisSpacing: vGap,
            ),
            itemCount: actions.length,
            itemBuilder: (context, index) {
              final action = actions[index];
              return GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: action['onTap'] as VoidCallback,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.start,
                  children: [
                    Container(
                      width: iconBoxSize,
                      height: iconBoxSize,
                      decoration: BoxDecoration(
                        color: action['color'] as Color,
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      alignment: Alignment.center,
                      child: Icon(
                        action['icon'] as IconData,
                        color: Colors.white,
                        size: 24.sp,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      action['label'] as String,
                      style: TextStyle(
                        fontSize: 11.5.sp,
                        fontWeight: FontWeight.w500,
                        color: const Color(0xFF333333),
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
    );
  }
}

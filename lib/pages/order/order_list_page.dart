import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../config/api_config.dart';
import '../../services/api_service.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'package:url_launcher/url_launcher.dart';
import 'order_add_dish_page.dart';
import 'order_edit_dishes_page.dart';
import '../../services/merchant_websocket_service.dart';
import '../../controllers/notification_badge_controller.dart';
import '../../utils/permission_helper.dart';
import 'package:intl/intl.dart';
import '../../routes/app_routes.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'dart:io';
import '../../widgets/verification_dialogs.dart';
import '../../widgets/table_selection_dialog.dart';

// 自定义异常类
class AlreadyBlacklistedException implements Exception {
  final String message;
  final String reason;
  final String duration;
  final String createdAt;
  final String expireInfo;

  AlreadyBlacklistedException({
    required this.message,
    required this.reason,
    required this.duration,
    required this.createdAt,
    required this.expireInfo,
  });

  @override
  String toString() => message;
}

class OrderListPage extends StatefulWidget {
  final NotificationBadgeController? badgeController;
  final MerchantWebSocketService? wsService;
  final int? initialTabIndex; // 添加初始标签索引参数

  const OrderListPage({
    super.key,
    this.badgeController,
    this.wsService,
    this.initialTabIndex, // 可选的初始标签索引
  });

  @override
  State<OrderListPage> createState() => _OrderListPageState();
}

class _OrderListPageState extends State<OrderListPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ApiService _apiService = ApiService();

  // 使用传入的共享 WebSocket 服务，如果没有则创建本地实例（向后兼容）
  late final MerchantWebSocketService _wsService;
  StreamSubscription? _wsSubscription;
  StreamSubscription? _newOrderSubscription;
  StreamSubscription? _fullPaymentSubscription;

  // 订单状态类型
  final List<String> _tabLabels = [
    '全部',
    '堂食未核销',
    '待确认',
    '已确认',
    '未支付',
    '已支付',
    '已完成',
    '已取消',
    '退款',
    '商家创建',
  ];

  // 加载状态
  bool _isLoading = false;

  // 订单数据
  List<Map<String, dynamic>> _allOrders = [];

  // 餐厅信息
  String? _restaurantType;
  int? _restaurantId;

  // 统计数据
  Map<String, int> _statistics = {
    'total': 0,
    'pending': 0,
    'confirmed': 0,
    'dine_in_pending': 0,
    'verifying': 0,
    'paid': 0,
    'completed': 0,
    'cancelled': 0,
    'refund': 0,
    'merchant_created': 0,
  };

  // 时间筛选相关状态
  String _selectedDateFilter = 'today'; // 当前选择的时间维度，默认今天
  final List<Map<String, String>> _dateFilterOptions = [
    {'key': 'today', 'label': '今天'},
    {'key': 'yesterday', 'label': '昨天'},
    {'key': 'last_7_days', 'label': '近7天'},
    {'key': 'pending_refunds', 'label': '待退款'},
  ];
  DateTime? _selectedDate;

  // 已联系用户的退款订单ID集合（拨打电话后才能拒绝退款）
  final Set<int> _calledRefundOrders = {};

  // 已展开菜品列表的订单ID集合
  final Set<int> _expandedDishOrders = {};
  final Set<String> _expandedCombos = {};

  // 全局待处理订单数量（不受时间筛选影响）
  int _globalPendingCount = 0;

  @override
  void initState() {
    super.initState();

    // 使用传入的共享服务或创建新实例
    _wsService = widget.wsService ?? MerchantWebSocketService();

    _tabController = TabController(
      length: _tabLabels.length,
      vsync: this,
      initialIndex: widget.initialTabIndex ?? 0, // 使用传入的初始索引，默认为0
    );

    // 监听标签切换，当切换到退款标签时重新加载数据（使用不同的筛选参数）
    _tabController.addListener(() {
      if (!_tabController.indexIsChanging) {
        // 当切换到退款标签(index 8)或从退款标签切走时，需要重新加载数据
        if (_tabController.index == 8 || _tabController.previousIndex == 8) {
          _loadOrders();
        }
      }
    });

    _loadRestaurantInfo();
    _setupWebSocket();
  }

  /// 切换到指定标签
  void switchToTab(int tabIndex) {
    if (tabIndex >= 0 && tabIndex < _tabLabels.length) {
      _tabController.animateTo(tabIndex);
    }
  }

  /// 设置 WebSocket 监听
  void _setupWebSocket() {
    // 监听核销完成事件
    _wsSubscription = _wsService.verificationCompleteStream.listen((data) {
      print('🔔 [订单页] 收到核销完成事件: $data');
      _showVerificationCompleteDialog(data);
      _loadOrders(); // 刷新订单列表
    });

    // 监听用户全款支付完成事件（弹窗由 MainPage 统一处理，这里只刷新列表）
    _fullPaymentSubscription =
        _wsService.fullPaymentCompleteStream.listen((data) {
      print('💰 [订单页] 收到用户全款支付完成事件，刷新订单列表');
      _loadOrders();
    });

    // 只有当使用本地 WebSocket 服务时才监听新订单事件
    // 如果使用共享服务，MainPage 已经处理了新订单通知
    if (widget.wsService == null) {
      _newOrderSubscription = _wsService.newOrderStream.listen((data) {
        print('🆕 [订单页-本地] 收到新订单事件: $data');
        _loadOrders(); // 刷新订单列表（会自动更新徽标）
        _showNewOrderNotification(); // 显示新订单通知
      });
    } else {
      print('📡 [订单页] 使用共享 WebSocket 服务，MainPage 负责处理新订单通知');
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _wsSubscription?.cancel();
    _newOrderSubscription?.cancel();
    _fullPaymentSubscription?.cancel();

    // 只有当使用本地 WebSocket 服务时才 dispose
    // 共享服务由 MainPage 管理
    if (widget.wsService == null) {
      _wsService.dispose();
    }

    super.dispose();
  }

  /// 公共方法：刷新订单列表（用户点击订单 Tab 时调用）
  Future<void> refreshOrders() async {
    await _loadOrders();
    // 注意：徽标会在 _loadOrders 中根据实际待确认订单数量自动更新
  }

  /// 公共方法：从 WebSocket 事件刷新订单列表（MainPage 调用）
  Future<void> refreshOrdersFromWebSocket() async {
    print('📱 [订单页] 收到 MainPage 的刷新请求');
    await _loadOrders();
  }

  /// 加载全局待处理订单数量（跨时间，不受时间筛选影响）
  Future<void> _loadGlobalPendingCount() async {
    if (_restaurantId == null) return;
    try {
      final response = await _apiService.get(ApiConfig.pendingOrders);
      if (response.statusCode == 200 && response.data['success'] == true) {
        final data = response.data['data'];
        if (mounted) {
          setState(() {
            _globalPendingCount = (data['total_pending'] as num?)?.toInt() ?? 0;
          });
        }
      }
    } catch (e) {
      print('⚠️ [待处理] 加载全局待处理数量失败: $e');
    }
  }

  /// 加载餐厅信息
  Future<void> _loadRestaurantInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final restaurantInfoStr = prefs.getString('selected_restaurant');

      if (restaurantInfoStr != null) {
        final restaurantInfo = jsonDecode(restaurantInfoStr);
        _restaurantType = restaurantInfo['type'];
        _restaurantId = restaurantInfo['id'];

        print(
            '📍 [订单页] 当前餐厅：type=$_restaurantType, id=$_restaurantId, name=${restaurantInfo['name']}');

        // 只有使用本地 WebSocket 服务时才需要连接
        // 共享服务已经由 MainPage 连接
        if (widget.wsService == null) {
          print('🔌 [订单页-本地] 连接 WebSocket');
          await _wsService.connect(_restaurantId!);
        } else {
          print('📡 [订单页] 使用 MainPage 的共享 WebSocket 连接');
        }

        await _loadOrders();
      } else {
        print('⚠️ 未找到餐厅信息，请先进入首页加载商家信息');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('请先进入首页加载商家信息')),
          );
        }
      }
    } catch (e) {
      print('加载餐厅信息失败: $e');
    }
  }

  /// 加载订单列表
  Future<void> _loadOrders() async {
    if (_restaurantType == null || _restaurantId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      print('📡 正在请求订单列表...');
      print('   restaurant_type: $_restaurantType');
      print('   restaurant_id: $_restaurantId');
      print('   date_filter: $_selectedDateFilter');
      if (_selectedDateFilter == 'custom' && _selectedDate != null) {
        print(
            '   custom_date: ${DateFormat('yyyy-MM-dd').format(_selectedDate!)}');
      }

      // 构建请求参数
      final params = {
        'restaurant_type': _restaurantType,
        'restaurant_id': _restaurantId.toString(),
        'page': 1,
        'page_size': 100,
      };

      // 添加时间筛选参数
      // 如果当前在"退款"标签（index 8），强制使用 pending_refunds 筛选，按退款申请时间排序
      final isRefundTab = _tabController.index == 8;
      if (isRefundTab) {
        params['date_filter'] = 'pending_refunds';
        print('📋 [退款标签] 使用 pending_refunds 筛选，按退款申请时间排序');
      } else if (_selectedDateFilter.isNotEmpty) {
        params['date_filter'] = _selectedDateFilter;

        // 如果是自定义日期，添加日期参数
        if (_selectedDateFilter == 'custom' && _selectedDate != null) {
          params['start_date'] =
              DateFormat('yyyy-MM-dd').format(_selectedDate!);
          params['end_date'] = DateFormat('yyyy-MM-dd').format(_selectedDate!);
        }
      }

      final response = await _apiService.get(
        ApiConfig.merchantReservations,
        params: params,
      );

      print('✅ API响应: ${response.data}');

      if (response.data['success'] == true) {
        final data = response.data['data'];
        final orders = List<Map<String, dynamic>>.from(data['orders'] ?? []);
        final stats = Map<String, int>.from(data['statistics'] ?? {});

        print('📊 订单数量: ${orders.length}');
        print('📊 统计信息: $stats');

        // 打印每个订单的详细信息
        for (var i = 0; i < orders.length && i < 3; i++) {
          final order = orders[i];
          print('\n订单 ${i + 1}:');
          print('  order_id: ${order['order_id']}');
          print(
              '  customer_name: ${order['customer_name']} (类型: ${order['customer_name'].runtimeType})');
          print(
              '  customer_phone: ${order['customer_phone']} (类型: ${order['customer_phone'].runtimeType})');
          print('  status: ${order['status']}');
          print('  booking_date: ${order['booking_date']}');
          print('  booking_time: ${order['booking_time']}');
        }

        setState(() {
          _allOrders = orders;
          _statistics = stats;
        });

        // 更新徽标：显示需要处理的订单数量（待确认 + 堂食未核销 + 待退款）
        final pendingCount = stats['pending'] ?? 0;
        final dineInPendingCount = stats['dine_in_pending'] ?? 0;
        final refundCount = stats['refund'] ?? 0;
        final badgeCount = pendingCount + dineInPendingCount + refundCount;

        if (widget.badgeController != null) {
          widget.badgeController!.setOrderBadgeCount(badgeCount);
          print(
              '✅ [订单页] 徽标已更新: $badgeCount (待确认: $pendingCount, 堂食未核销: $dineInPendingCount, 待退款: $refundCount)');
        } else {
          print('⚠️ [订单页] badgeController 为 null，无法更新徽标');
        }
      } else {
        print('❌ API返回失败: ${response.data['message']}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] ?? '加载失败')),
        );
      }
    } catch (e) {
      print('❌ 加载订单失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加载订单失败: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
    // 同步刷新全局待处理数量（不受时间筛选影响）
    _loadGlobalPendingCount();
  }

  /// 根据tab索引过滤订单
  List<Map<String, dynamic>> _getOrdersByStatus(int tabIndex) {
    if (tabIndex == 0) {
      return _allOrders; // 全部
    } else if (tabIndex == 1) {
      return _allOrders
          .where((order) => order['status'] == 'dine_in_pending')
          .toList(); // 堂食未核销
    } else if (tabIndex == 2) {
      return _allOrders
          .where((order) => order['status'] == 'pending')
          .toList(); // 待确认
    } else if (tabIndex == 3) {
      return _allOrders
          .where((order) => order['status'] == 'confirmed')
          .toList(); // 已确认
    } else if (tabIndex == 4) {
      return _allOrders
          .where((order) => order['status'] == 'verifying')
          .toList(); // 未支付
    } else if (tabIndex == 5) {
      return _allOrders
          .where((order) => order['status'] == 'paid')
          .toList(); // 已支付
    } else if (tabIndex == 6) {
      return _allOrders
          .where((order) => order['status'] == 'completed')
          .toList(); // 已完成
    } else if (tabIndex == 7) {
      // 已取消包含多种取消状态
      return _allOrders
          .where((order) =>
              order['status'] == 'cancelled_by_user' ||
              order['status'] == 'cancelled_by_merchant' ||
              order['status'] == 'cancelled_by_system')
          .toList();
    } else if (tabIndex == 8) {
      // 退款：有pending退款申请的订单
      return _allOrders
          .where((order) => order['has_pending_refund'] == true)
          .toList();
    } else if (tabIndex == 9) {
      return _allOrders
          .where((order) => order['is_merchant_created'] == true)
          .toList();
    } else {
      return _allOrders;
    }
  }

  /// 获取订单状态文本和颜色
  Map<String, dynamic> _getStatusInfo(String status) {
    switch (status) {
      case 'pending':
        return {'text': '待确认', 'color': const Color(0xFFFF9800)};
      case 'confirmed':
        return {'text': '已确认', 'color': const Color(0xFF4CAF50)};
      case 'dine_in_pending':
        return {'text': '堂食未核销', 'color': const Color(0xFF43A047)};
      case 'verifying':
        return {'text': '待支付', 'color': const Color(0xFFFF6B35)};
      case 'paid':
        return {'text': '已支付', 'color': const Color(0xFF2196F3)};
      case 'completed':
        return {'text': '已完成', 'color': const Color(0xFF9E9E9E)};
      case 'cancelled_by_user':
      case 'cancelled_by_merchant':
      case 'cancelled_by_system':
        return {'text': '已取消', 'color': const Color(0xFFFF5252)};
      default:
        return {'text': '未知', 'color': Colors.grey};
    }
  }

  /// 确认订单
  void _confirmOrder(int reservationId, String orderId) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部图标
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF4CAF50), Color(0xFF45A049)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4CAF50).withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.check_circle_outline,
                  size: 36.sp,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 20.h),

              // 标题
              Text(
                '确认预约',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                  letterSpacing: 0.5,
                ),
              ),
              SizedBox(height: 16.h),

              // 订单编号卡片
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.green[50]!,
                      Colors.green[100]!.withOpacity(0.5),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: Colors.green[200]!,
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.receipt_long,
                      size: 20.sp,
                      color: Colors.green[700],
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '订单编号',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.green[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            orderId,
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.green[900],
                              fontWeight: FontWeight.bold,
                              fontFamily: 'monospace',
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20.h),

              // 提示文字
              Text(
                '确定接受这个订单吗？',
                style: TextStyle(
                  fontSize: 15.sp,
                  color: Colors.grey[700],
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),

              // 按钮组
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        side: BorderSide(
                          color: Colors.grey[300]!,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await _updateOrderStatus(reservationId, 'confirm');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4CAF50),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        elevation: 0,
                        shadowColor: const Color(0xFF4CAF50).withOpacity(0.3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        '确定',
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 选择拒绝理由弹窗
  Future<String?> _showReasonPicker() async {
    // 预设拒绝理由
    final List<String> rejectReasons = [
      '座位已订满',
      '预约时段非营业时间',
      '菜品/食材缺货',
      '店铺临时故障/停业',
      '其他',
    ];

    String? selectedReason;
    final customReasonController = TextEditingController();

    return await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部指示条
                Container(
                  margin: EdgeInsets.only(top: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(height: 20.h),

                // 标题
                Text(
                  '选择拒绝理由',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 20.h),

                // 可滚动的理由列表
                Flexible(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20.w),
                      child: Column(
                        children: [
                          ...rejectReasons.map((reason) {
                            return Container(
                              margin: EdgeInsets.only(bottom: 10.h),
                              child: InkWell(
                                onTap: () {
                                  setState(() {
                                    selectedReason = reason;
                                  });
                                },
                                borderRadius: BorderRadius.circular(10.r),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 16.w,
                                    vertical: 14.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: selectedReason == reason
                                        ? const Color(0xFFFF5252)
                                            .withOpacity(0.1)
                                        : Colors.grey[50],
                                    borderRadius: BorderRadius.circular(10.r),
                                    border: Border.all(
                                      color: selectedReason == reason
                                          ? const Color(0xFFFF5252)
                                          : Colors.grey[200]!,
                                      width: selectedReason == reason ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      Icon(
                                        selectedReason == reason
                                            ? Icons.radio_button_checked
                                            : Icons.radio_button_unchecked,
                                        size: 20.sp,
                                        color: selectedReason == reason
                                            ? const Color(0xFFFF5252)
                                            : Colors.grey[400],
                                      ),
                                      SizedBox(width: 12.w),
                                      Expanded(
                                        child: Text(
                                          reason,
                                          style: TextStyle(
                                            fontSize: 15.sp,
                                            color: selectedReason == reason
                                                ? const Color(0xFFFF5252)
                                                : Colors.black87,
                                            fontWeight: selectedReason == reason
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),

                          // 如果选择"其他"，显示输入框
                          if (selectedReason == '其他') ...[
                            SizedBox(height: 8.h),
                            TextField(
                              controller: customReasonController,
                              autofocus: true,
                              decoration: InputDecoration(
                                hintText: '请输入其他理由...',
                                hintStyle: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 14.sp,
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 12.h,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10.r),
                                  borderSide:
                                      BorderSide(color: Colors.grey[300]!),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10.r),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFFF5252),
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                          ],

                          SizedBox(height: 20.h),
                        ],
                      ),
                    ),
                  ),
                ),

                // 底部确认按钮（固定在底部）
                Container(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 16.h),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: () {
                        if (selectedReason == null) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('请选择拒绝理由'),
                              backgroundColor: Colors.red,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                          );
                          return;
                        }

                        // 如果选择"其他"，需要检查自定义理由
                        if (selectedReason == '其他') {
                          if (customReasonController.text.trim().isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('请输入其他理由'),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                              ),
                            );
                            return;
                          }
                          Navigator.pop(
                              context, customReasonController.text.trim());
                        } else {
                          Navigator.pop(context, selectedReason);
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5252),
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        '确定',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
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

  /// 显示更多操作选项的底部弹窗
  void _showMoreOptionsBottomSheet(Map<String, dynamic> order) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 20,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部指示条
              Container(
                margin: EdgeInsets.only(top: 12.h),
                width: 48.w,
                height: 5.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(3.r),
                ),
              ),
              SizedBox(height: 20.h),

              // 标题区域
              Container(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(10.w),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF6B35), Color(0xFFFF8A50)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(12.r),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF6B35).withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.more_horiz,
                        size: 24.sp,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 16.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '更多操作',
                            style: TextStyle(
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.w, vertical: 3.h),
                            decoration: BoxDecoration(
                              color: Colors.grey[100],
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text(
                              '订单 ${order['order_id'] ?? ''}',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: Colors.grey[600],
                                fontFamily: 'monospace',
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24.h),

              // 分隔线
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20.w),
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.grey[200]!.withOpacity(0),
                      Colors.grey[300]!,
                      Colors.grey[200]!.withOpacity(0),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16.h),

              // 操作选项列表
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Builder(
                  builder: (context) {
                    // 判断订单是否已完结（已完成或已取消）
                    final orderStatus = (order['status'] ?? '').toString();
                    final bool isOrderFinished = orderStatus == 'completed' ||
                        orderStatus == 'cancelled_by_system' ||
                        orderStatus == 'cancelled_by_user' ||
                        orderStatus == 'cancelled_by_merchant';

                    return Column(
                      children: [
                        _buildOptionItem(
                          icon: Icons.table_restaurant_outlined,
                          title: '修改桌号',
                          subtitle: isOrderFinished ? '订单已完结，无法修改' : '更改预约桌号',
                          isDisabled: isOrderFinished,
                          onTap: () {
                            Navigator.pop(context);
                            _modifyTableNumber(order);
                          },
                        ),
                        _buildOptionItem(
                          icon: Icons.group_outlined,
                          title: '修改就餐人数',
                          subtitle: isOrderFinished ? '订单已完结，无法修改' : '调整用餐人数',
                          isDisabled: isOrderFinished,
                          onTap: () {
                            Navigator.pop(context);
                            _modifyGuestCount(order);
                          },
                        ),
                        _buildOptionItem(
                          icon: Icons.restaurant_menu_outlined,
                          title: '修改菜品',
                          subtitle: isOrderFinished ? '订单已完结，无法修改' : '进入编辑模式',
                          isDisabled: isOrderFinished,
                          onTap: () {
                            Navigator.pop(context);
                            _modifyDishes(order);
                          },
                        ),
                        _buildOptionItem(
                          icon: Icons.cancel_outlined,
                          title: '取消订单',
                          subtitle: isOrderFinished ? '订单已完结，无法取消' : '取消此预约订单',
                          isDestructive: !isOrderFinished,
                          isDisabled: isOrderFinished,
                          onTap: () {
                            Navigator.pop(context);
                            final status = (order['status'] ?? '').toString();
                            if (status != 'pending' && status != 'confirmed') {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('该状态暂不允许取消'),
                                  backgroundColor: Colors.orange,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                              );
                              return;
                            }
                            _cancelOrder(order);
                          },
                        ),
                        // 撤销到店确认选项（核销后的订单可撤销）
                        if (order['status'] == 'verifying' ||
                            order['status'] == 'paid')
                          _buildOptionItem(
                            icon: Icons.undo_outlined,
                            title: '撤销到店确认',
                            subtitle: '撤销到店状态，回退到已确认',
                            isDestructive: true,
                            onTap: () {
                              Navigator.pop(context);
                              _showCancelArrivalDialog(order);
                            },
                          ),
                        _buildOptionItem(
                          icon: Icons.note_outlined,
                          title: '备注',
                          subtitle: isOrderFinished ? '订单已完结，无法修改' : '添加或修改备注',
                          isDisabled: isOrderFinished,
                          onTap: () {
                            Navigator.pop(context);
                            _editOrderNote(order);
                          },
                        ),
                        // 设置黑名单选项（仅对完成或取消的订单显示）
                        if (isOrderFinished)
                          _buildOptionItem(
                            icon: Icons.block_outlined,
                            title: '设置黑名单',
                            subtitle: '将用户加入黑名单',
                            isDestructive: true,
                            onTap: () {
                              Navigator.pop(context);
                              _showAddToBlacklistDialog(order);
                            },
                          ),
                      ],
                    );
                  },
                ),
              ),

              SizedBox(height: 16.h),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建选项项
  Widget _buildOptionItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
    bool isDestructive = false,
    bool isDisabled = false,
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      child: InkWell(
        onTap: isDisabled ? null : onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: isDisabled
                ? Colors.grey[100]
                : (isDestructive ? Colors.red[50] : Colors.grey[50]),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isDisabled
                  ? Colors.grey[300]!
                  : (isDestructive ? Colors.red[200]! : Colors.grey[200]!),
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: isDisabled
                      ? Colors.grey[200]
                      : (isDestructive ? Colors.red[100] : Colors.blue[100]),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 20.sp,
                  color: isDisabled
                      ? Colors.grey[400]
                      : (isDestructive ? Colors.red[600] : Colors.blue[600]),
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: isDisabled
                            ? Colors.grey[400]
                            : (isDestructive
                                ? Colors.red[600]
                                : Colors.black87),
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: isDisabled ? Colors.grey[400] : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                size: 16.sp,
                color: isDisabled ? Colors.grey[300] : Colors.grey[400],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 拒绝订单
  void _rejectOrder(int reservationId, String orderId) {
    final reasonController = TextEditingController();
    String? selectedReason;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: SafeArea(
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 顶部指示条
                  Container(
                    margin: EdgeInsets.only(top: 12.h),
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  SizedBox(height: 20.h),

                  // 图标
                  Container(
                    width: 64.w,
                    height: 64.w,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5252).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.cancel_outlined,
                      size: 32.sp,
                      color: const Color(0xFFFF5252),
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // 标题
                  Text(
                    '拒绝预约',
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: 8.h),

                  // 订单编号
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      '订单编号：$orderId',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[700],
                        fontFamily: 'monospace',
                      ),
                    ),
                  ),
                  SizedBox(height: 24.h),

                  // 内容区域
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 拒绝理由输入框（只读，点击选择）
                        Text(
                          '拒绝理由',
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        SizedBox(height: 12.h),
                        GestureDetector(
                          onTap: () async {
                            final reason = await _showReasonPicker();
                            if (reason != null) {
                              setState(() {
                                selectedReason = reason;
                              });
                            }
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 16.w,
                              vertical: 14.h,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(10.r),
                              border: Border.all(
                                color: selectedReason != null
                                    ? const Color(0xFFFF5252)
                                    : Colors.grey[300]!,
                                width: selectedReason != null ? 2 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: Text(
                                    selectedReason ?? '请选择拒绝理由',
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      color: selectedReason != null
                                          ? Colors.black87
                                          : Colors.grey[400],
                                    ),
                                  ),
                                ),
                                Icon(
                                  Icons.arrow_forward_ios,
                                  size: 16.sp,
                                  color: Colors.grey[400],
                                ),
                              ],
                            ),
                          ),
                        ),

                        SizedBox(height: 16.h),

                        // 备注输入框
                        Text(
                          '备注（可选）',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                        SizedBox(height: 8.h),
                        TextField(
                          controller: reasonController,
                          maxLines: 3,
                          decoration: InputDecoration(
                            hintText: '补充说明...',
                            hintStyle: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14.sp,
                            ),
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 16.w,
                              vertical: 12.h,
                            ),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10.r),
                              borderSide: BorderSide(color: Colors.grey[300]!),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(10.r),
                              borderSide: const BorderSide(
                                color: Color(0xFFFF5252),
                                width: 2,
                              ),
                            ),
                          ),
                        ),

                        SizedBox(height: 16.h),

                        // 退款提示
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.orange[50],
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.info_outline,
                                size: 16.sp,
                                color: Colors.orange[700],
                              ),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: Text(
                                  '自动退款：若用户已付定金/预付款，平台会在1-3分钟内全额原路退回',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.orange[900],
                                    height: 1.4,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: 24.h),

                        // 按钮组
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => Navigator.pop(context),
                                style: OutlinedButton.styleFrom(
                                  padding: EdgeInsets.symmetric(vertical: 16.h),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  side: BorderSide(color: Colors.grey[300]!),
                                ),
                                child: Text(
                                  '取消',
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    color: Colors.grey[700],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(width: 12.w),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () async {
                                  if (selectedReason == null) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: const Text('请选择拒绝理由'),
                                        backgroundColor: Colors.red,
                                        behavior: SnackBarBehavior.floating,
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8.r),
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  // 组合理由：预设理由 + 备注
                                  String finalReason = selectedReason!;
                                  if (reasonController.text.trim().isNotEmpty) {
                                    finalReason +=
                                        '（${reasonController.text.trim()}）';
                                  }

                                  Navigator.pop(context);
                                  await _updateOrderStatus(
                                    reservationId,
                                    'reject',
                                    reason: finalReason,
                                  );
                                },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFF5252),
                                  padding: EdgeInsets.symmetric(vertical: 16.h),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  elevation: 0,
                                ),
                                child: Text(
                                  '确认拒绝',
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    color: Colors.white,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 16.h),
                      ],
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

  /// 显示核销完成弹窗
  void _showVerificationCompleteDialog(Map<String, dynamic> data) {
    final paidAmount = data['paid_amount'] ?? 0.0;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Container(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 成功图标
                Container(
                  width: 80.w,
                  height: 80.w,
                  decoration: BoxDecoration(
                    color: Colors.green.shade50,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.check_circle,
                    size: 60.sp,
                    color: Colors.green,
                  ),
                ),
                SizedBox(height: 20.h),

                // 标题
                Text(
                  '支付完成',
                  style: TextStyle(
                    fontSize: 24.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 8.h),

                Text(
                  '核销成功1',
                  style: TextStyle(
                    fontSize: 18.sp,
                    color: Colors.green,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(height: 16.h),

                // 订单信息
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '支付金额',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          Text(
                            '¥${paidAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.green,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 24.h),

                // 确认按钮
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.green,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      '确认',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 显示用户已全支付弹窗
  void _showFullPaymentDialog(Map<String, dynamic> data) {
    if (!mounted) return;

    final customerName = data['customer_name'] ?? '顾客';
    final orderId = data['order_id'] ?? '';
    final finalAmount = (data['final_amount'] ?? 0.0) is num
        ? (data['final_amount'] as num).toDouble()
        : 0.0;
    final paidAmount = (data['paid_amount'] ?? 0.0) is num
        ? (data['paid_amount'] as num).toDouble()
        : 0.0;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24.r),
          ),
          child: Container(
            padding: EdgeInsets.all(28.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部图标
                Container(
                  width: 88.w,
                  height: 88.w,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF43A047), Color(0xFF2E7D32)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF43A047).withOpacity(0.35),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.payments_outlined,
                    size: 48.sp,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 20.h),

                // 主标题
                Text(
                  '用户已全支付',
                  style: TextStyle(
                    fontSize: 26.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF2E7D32),
                    letterSpacing: 1,
                  ),
                ),
                SizedBox(height: 6.h),

                // 副标题
                Text(
                  '$customerName 已完成全额付款',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 20.h),

                // 金额信息卡
                Container(
                  width: double.infinity,
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF1F8E9),
                    borderRadius: BorderRadius.circular(14.r),
                    border:
                        Border.all(color: const Color(0xFFA5D6A7), width: 1),
                  ),
                  child: Column(
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '订单编号',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                          Text(
                            orderId.toString().length > 12
                                ? '...${orderId.toString().substring(orderId.toString().length - 12)}'
                                : orderId.toString(),
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.black87,
                              fontFamily: 'monospace',
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 10.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '实收金额',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                          Text(
                            '¥${paidAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFF2E7D32),
                            ),
                          ),
                        ],
                      ),
                      if (finalAmount > 0 &&
                          (finalAmount - paidAmount).abs() > 0.01) ...[
                        SizedBox(height: 6.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '应付金额',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                            Text(
                              '¥${finalAmount.toStringAsFixed(2)}',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.grey[700],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                ),
                SizedBox(height: 24.h),

                // 确认按钮
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF43A047),
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                      elevation: 0,
                    ),
                    child: Text(
                      '知道了',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 显示新订单通知
  void _showNewOrderNotification() {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            const Icon(
              Icons.notifications_active,
              color: Colors.white,
            ),
            const SizedBox(width: 12),
            const Expanded(
              child: Text(
                '您有新的订单！',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
        backgroundColor: const Color(0xFFFF6B35),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        duration: const Duration(seconds: 3),
        action: SnackBarAction(
          label: '查看',
          textColor: Colors.white,
          onPressed: () {
            // 切换到待确认 tab
            _tabController.animateTo(1);
          },
        ),
      ),
    );
  }

  /// 更新订单状态
  Future<void> _updateOrderStatus(int reservationId, String action,
      {String? reason, String? tableName, String? verificationCode}) async {
    try {
      final data = {
        'reservation_id': reservationId,
        'action': action,
      };

      if (reason != null) {
        data['reason'] = reason;
      }

      if (tableName != null) {
        data['table_name'] = tableName;
      }

      if (verificationCode != null) {
        data['verification_code'] = verificationCode;
      }

      final response = await _apiService.post(
        ApiConfig.merchantReservationsUpdate,
        data: data,
      );

      if (response.data['success'] == true) {
        // ✅ 订单已处理（确认或拒绝），停止提示音
        if (action == 'confirm' || action == 'reject') {
          _wsService.markOrderAsHandled(reservationId);
          print(
              '🔕 [订单处理] 订单 $reservationId 已${action == 'confirm' ? '确认' : '拒绝'}，停止提示音');
        }

        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'])),
        );
        // 刷新订单列表
        await _loadOrders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] ?? '操作失败')),
        );
      }
    } catch (e) {
      print('更新订单状态失败: $e');

      String errorMessage = '操作失败';

      // 处理 DioException 以提取具体的错误信息
      if (e.runtimeType.toString().contains('DioException')) {
        try {
          // 尝试从 DioException 的 response 中提取错误信息
          dynamic dioError = e;
          if (dioError.response != null && dioError.response.data != null) {
            // 从 API 响应中获取具体错误信息
            final responseData = dioError.response.data;
            if (responseData is Map && responseData.containsKey('message')) {
              errorMessage = responseData['message'] ?? '操作失败';
            } else if (dioError.response.statusCode == 400) {
              // 400 错误的特殊处理
              if (action == 'arrived' && verificationCode != null) {
                errorMessage = '验证码错误，请检查后重试';
              } else {
                errorMessage = '请求参数错误';
              }
            }
          } else {
            // 根据状态码提供通用错误信息
            if (dioError.response?.statusCode == 400) {
              if (action == 'arrived' && verificationCode != null) {
                errorMessage = '验证码错误，请检查后重试';
              } else {
                errorMessage = '请求参数错误';
              }
            } else if (dioError.response?.statusCode == 404) {
              errorMessage = '操作资源不存在';
            } else if (dioError.response?.statusCode == 500) {
              errorMessage = '服务器内部错误';
            } else {
              errorMessage = '网络连接失败，请重试';
            }
          }
        } catch (_) {
          // 如果解析失败，提供默认错误信息
          if (e.toString().contains('400') &&
              action == 'arrived' &&
              verificationCode != null) {
            errorMessage = '验证码错误，请检查后重试';
          } else {
            errorMessage = '网络连接失败，请重试';
          }
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              Icon(
                Icons.error_outline,
                color: Colors.white,
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  errorMessage,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          backgroundColor: Colors.red[600],
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.r),
          ),
          duration: const Duration(seconds: 3),
          margin: EdgeInsets.all(16.w),
        ),
      );
    }
  }

  /// 完成订单
  Future<void> _completeOrder(
      int reservationId, String orderId, Map<String, dynamic> order) async {
    try {
      final bookingDate = (order['booking_date'] ?? '').toString();
      final bookingTime = (order['booking_time'] ?? '').toString();
      final guestCount = order['guest_count'] ?? 0;
      final dishes = (order['dishes'] as List?) ?? [];
      final dishNames = dishes
          .map((d) => (d['dish_name'] ?? '').toString())
          .where((name) => name.isNotEmpty)
          .toList();
      final previewDishNames = dishNames.take(2).join('、');
      final dishSummary = dishNames.isEmpty
          ? '暂无菜品信息'
          : dishNames.length <= 2
              ? previewDishNames
              : '$previewDishNames 等${dishNames.length}道';

      showDialog(
        context: context,
        builder: (context) => Dialog(
          insetPadding: EdgeInsets.symmetric(horizontal: 28.w),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Container(
            padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56.w,
                  height: 56.w,
                  decoration: const BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFF66BB6A), Color(0xFF43A047)],
                    ),
                  ),
                  child: Icon(
                    Icons.task_alt,
                    color: Colors.white,
                    size: 30.sp,
                  ),
                ),
                SizedBox(height: 14.h),
                Text(
                  '完成订单',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 8.h),
                Container(
                  width: double.infinity,
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Text(
                    '订单号：$orderId',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                SizedBox(height: 12.h),
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(10.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF7F8FA),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(Icons.schedule,
                              size: 14.sp, color: Colors.grey[600]),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              '$bookingDate $bookingTime',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[700],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 6.h),
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.restaurant_menu,
                              size: 14.sp, color: Colors.grey[600]),
                          SizedBox(width: 6.w),
                          Expanded(
                            child: Text(
                              '$guestCount人 ｜ $dishSummary',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[700],
                                height: 1.35,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '确认完成此订单？完成后将不可回退',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[500],
                  ),
                ),
                SizedBox(height: 18.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.of(context).pop(),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          side: BorderSide(color: Colors.grey[300]!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.of(context).pop();

                          // 显示加载提示
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Row(
                                children: [
                                  SizedBox(
                                    width: 20,
                                    height: 20,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      valueColor: AlwaysStoppedAnimation<Color>(
                                        Colors.white,
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  const Text('正在完成订单...'),
                                ],
                              ),
                              duration: const Duration(seconds: 2),
                            ),
                          );

                          // 调用API完成订单 - 将订单状态改为completed
                          await _updateOrderStatus(reservationId, 'complete');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4CAF50),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          '确定完成',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      );
    } catch (e) {
      print('完成订单失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('完成订单失败: $e')),
      );
    }
  }

  /// 发送账单
  Future<void> _sendBill(int reservationId, String orderId) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
          title: Text(
            '发送账单',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '确认向用户发送账单？',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                '发送后订单将转为待支付状态，用户将收到支付提醒',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.orange[700],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                '取消',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);

                // 显示加载提示
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Row(
                      children: [
                        SizedBox(
                          width: 20.w,
                          height: 20.h,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            valueColor:
                                AlwaysStoppedAnimation<Color>(Colors.white),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        const Text('正在发送账单...'),
                      ],
                    ),
                    duration: const Duration(seconds: 2),
                  ),
                );

                // 调用API发送账单 - 将订单状态改为verifying
                await _updateOrderStatus(reservationId, 'send_bill');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text(
                '确认发送',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.white,
                ),
              ),
            ),
          ],
        ),
      );
    } catch (e) {
      print('发送账单失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('发送账单失败: $e')),
      );
    }
  }

  /// 构建财务信息显示
  Widget _buildFinancialInfo(Map<String, dynamic> order) {
    final finalAmount = (order['final_amount'] ?? 0.0).toDouble();
    final paidAmount = (order['paid_amount'] ?? 0.0).toDouble();
    final balance = finalAmount - paidAmount;
    final isPaidFull = balance <= 0.01; // 考虑浮点数精度

    String status;
    Color statusColor;
    if (isPaidFull) {
      status = '已结清';
      statusColor = Colors.green;
    } else {
      status = '未结清';
      statusColor = Colors.orange;
    }

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey[200]!, width: 1),
      ),
      child: Row(
        children: [
          Icon(
            Icons.account_balance_wallet_outlined,
            size: 16.sp,
            color: Colors.grey[600],
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Row(
              children: [
                Text(
                  '应收 ',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
                Text(
                  '¥${finalAmount.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.black87,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                SizedBox(width: 12.w),
                Text(
                  '已收 ',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
                Text(
                  '¥${paidAmount.toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.green[700],
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
          ),
          Container(
            width: 1.w,
            height: 12.h,
            color: Colors.grey[300],
          ),
          SizedBox(width: 8.w),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: statusColor.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12.r),
              border:
                  Border.all(color: statusColor.withOpacity(0.3), width: 0.5),
            ),
            child: Text(
              status,
              style: TextStyle(
                fontSize: 11.sp,
                color: statusColor,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  List<Map<String, dynamic>> _groupDishes(List<dynamic> dishesInfo) {
    List<Map<String, dynamic>> grouped = [];
    Map<String, dynamic>? currentCombo;

    for (var raw in dishesInfo) {
      if (raw == null) continue;
      final dish = Map<String, dynamic>.from(raw as Map);
      final String remarks = (dish['remarks'] ?? '').toString();

      if (remarks.contains('套餐内菜品') || remarks.contains('套餐内默认菜品')) {
        if (currentCombo != null) {
          if (currentCombo['sub_dishes'] == null) {
            currentCombo['sub_dishes'] = [];
          }
          (currentCombo['sub_dishes'] as List).add(dish);
        } else {
          grouped.add(dish);
        }
      } else {
        dish['sub_dishes'] = [];
        grouped.add(dish);
        final String dishRemarks = (dish['remarks'] ?? '').toString();
        final bool isMealSet =
            dishRemarks.contains('套餐:') || dish['is_meal_set'] == true;
        if (isMealSet) {
          currentCombo = dish;
        } else {
          currentCombo = null;
        }
      }
    }
    return grouped;
  }

  /// 构建紧凑菜品列表（文本形式 + 展开/折叠）
  Widget _buildCompactDishList(Map<String, dynamic> order) {
    final rawDishes = order['dishes'] as List? ?? [];
    final groupedDishes = _groupDishes(rawDishes);
    final orderId = order['id'] as int;
    final isExpanded = _expandedDishOrders.contains(orderId);
    final totalCount = groupedDishes.length;
    const int previewCount = 3;
    final showExpand = totalCount > previewCount;
    final displayDishes =
        isExpanded ? groupedDishes : groupedDishes.take(previewCount).toList();

    // 计算菜品总数量
    int totalQuantity = 0;
    for (var dish in rawDishes) {
      totalQuantity += (dish['quantity'] as int? ?? 1);
    }

    return Container(
      padding: EdgeInsets.all(10.w),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 菜品标题行：图标 + 总数概览
          Row(
            children: [
              Icon(Icons.restaurant_menu, size: 14.sp, color: Colors.grey[600]),
              SizedBox(width: 6.w),
              Text(
                '菜品 $totalCount 种 · 共 $totalQuantity 份',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          SizedBox(height: 6.h),
          // 菜品行列表
          ...displayDishes.asMap().entries.map((entry) {
            final index = entry.key;
            final dish = entry.value;
            final subDishes = dish['sub_dishes'] as List<dynamic>? ?? [];
            final bool isMealSet = subDishes.isNotEmpty;
            final String uniqueKey = "${orderId}_$index";
            final bool isComboExpanded = _expandedCombos.contains(uniqueKey);

            final name =
                "${dish['dish_name'] ?? '未知菜品'}${isMealSet ? '（已替换）' : ''}";
            final qty = dish['quantity'] ?? 1;
            final price = (dish['unit_price'] ?? 0).toDouble();
            final specs = (dish['specifications'] ?? '').toString();
            final remarks = (dish['remarks'] ?? '').toString();
            final subInfo = [
              if (specs.isNotEmpty) specs,
              if (remarks.isNotEmpty) remarks,
            ].join(' · ');

            return Padding(
              padding: EdgeInsets.only(bottom: 6.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 小圆点装饰
                      Padding(
                        padding: EdgeInsets.only(top: 5.h, right: 6.w),
                        child: Container(
                          width: 5.w,
                          height: 5.w,
                          decoration: const BoxDecoration(
                            color: Color(0xFFFF6B35),
                            shape: BoxShape.circle,
                          ),
                        ),
                      ),
                      // 菜品名（左对齐，自动截断）
                      Expanded(
                        flex: 5,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              name,
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.black87,
                                fontWeight: isMealSet
                                    ? FontWeight.bold
                                    : FontWeight.normal,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            if (subInfo.isNotEmpty)
                              Text(
                                subInfo,
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.grey[500],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                          ],
                        ),
                      ),
                      // 数量（居中）
                      SizedBox(
                        width: 40.w,
                        child: Text(
                          '×$qty',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.center,
                        ),
                      ),
                      // 单价（右对齐）
                      SizedBox(
                        width: 60.w,
                        child: Text(
                          '¥${price.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: const Color(0xFFFF6B35),
                            fontWeight: FontWeight.w500,
                          ),
                          textAlign: TextAlign.right,
                        ),
                      ),
                    ],
                  ),

                  // 折叠展开套餐详情
                  if (isMealSet) ...[
                    SizedBox(height: 4.h),
                    Padding(
                      padding: EdgeInsets.only(left: 11.w),
                      child: Row(
                        children: [
                          Text(
                            '已替换（${subDishes.length}项）',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () {
                              setState(() {
                                if (isComboExpanded) {
                                  _expandedCombos.remove(uniqueKey);
                                } else {
                                  _expandedCombos.add(uniqueKey);
                                }
                              });
                            },
                            child: Row(
                              children: [
                                Text(
                                  isComboExpanded ? '收起详情' : '▼ 查看替换详情',
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: const Color(0xFF2196F3),
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                Icon(
                                  isComboExpanded
                                      ? Icons.keyboard_arrow_up
                                      : Icons.keyboard_arrow_down,
                                  size: 14.sp,
                                  color: const Color(0xFF2196F3),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (isComboExpanded) ...[
                      SizedBox(height: 6.h),
                      Container(
                        width: double.infinity,
                        margin: EdgeInsets.only(left: 11.w),
                        padding: EdgeInsets.all(8.w),
                        decoration: BoxDecoration(
                          color: Colors.grey[100],
                          borderRadius: BorderRadius.circular(6.r),
                          border: Border.all(color: Colors.grey[200]!),
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '原套餐',
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              dish['dish_name'] ?? '未知套餐',
                              style: TextStyle(
                                fontSize: 12.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              '替换后',
                              style: TextStyle(
                                fontSize: 11.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.black54,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            ...subDishes.map((sub) {
                              return Padding(
                                padding: EdgeInsets.symmetric(vertical: 2.h),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 4.w,
                                      height: 4.w,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFFF6B35),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    SizedBox(width: 6.w),
                                    Expanded(
                                      child: Text(
                                        "${sub['dish_name'] ?? '未知菜品'}${sub['specifications'] != null && sub['specifications'].toString().isNotEmpty ? ' (${sub['specifications']})' : ''} x${sub['quantity'] ?? 1}",
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: Colors.grey[800],
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ],
                        ),
                      ),
                    ],
                  ],
                ],
              ),
            );
          }).toList(),
          // 展开/折叠按钮
          if (showExpand)
            GestureDetector(
              onTap: () {
                setState(() {
                  if (isExpanded) {
                    _expandedDishOrders.remove(orderId);
                  } else {
                    _expandedDishOrders.add(orderId);
                  }
                });
              },
              child: Padding(
                padding: EdgeInsets.only(top: 4.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      isExpanded ? '收起' : '展开全部 $totalCount 个菜品',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: const Color(0xFF2196F3),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    Icon(
                      isExpanded
                          ? Icons.keyboard_arrow_up
                          : Icons.keyboard_arrow_down,
                      size: 16.sp,
                      color: const Color(0xFF2196F3),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 重新发送账单通知
  Future<void> _resendBillNotification(Map<String, dynamic> order) async {
    try {
      // 显示加载提示
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 20.w,
                height: 20.h,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              SizedBox(width: 12.w),
              const Text('正在发送账单通知...'),
            ],
          ),
          duration: const Duration(seconds: 2),
        ),
      );

      final response = await _apiService.post(
        ApiConfig.resendBillNotification,
        data: {
          'reservation_id': order['id'],
        },
      );

      if (response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20.sp),
                SizedBox(width: 12.w),
                const Text('账单已发送给用户'),
              ],
            ),
            backgroundColor: Colors.green,
            duration: const Duration(seconds: 2),
          ),
        );
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.data['message'] ?? '发送失败'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      print('发送账单通知失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('发送失败: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  Widget _buildQuickDiscountButton(String text, VoidCallback onPressed) {
    return SizedBox(
      height: 36.h,
      child: OutlinedButton(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          padding: EdgeInsets.zero,
          side: const BorderSide(color: Color(0xFFFFECE6)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.r),
          ),
          backgroundColor: const Color(0xFFFFFBF9),
        ),
        child: Text(
          text,
          style: TextStyle(
            fontSize: 13.sp,
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
      ),
    );
  }

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 4.0;
        final dashHeight = 1.0;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.grey[200]),
              ),
            );
          }),
        );
      },
    );
  }

  /// 修改账单（调整订单金额）
  Future<void> _adjustBillAmount(Map<String, dynamic> order) async {
    final BuildContext outerContext = context;

    // 安全解析数值类型，防止后台返回 String/int/double 等类型不一致导致 casting 异常而无法弹出对话框
    double parseDouble(dynamic value) {
      if (value == null) return 0.0;
      if (value is num) return value.toDouble();
      if (value is String) return double.tryParse(value) ?? 0.0;
      return 0.0;
    }

    final double totalAmount = parseDouble(order['total_amount']);
    final double currentFinalAmount = parseDouble(order['final_amount']);
    final double paidAmount = parseDouble(order['paid_amount']);
    final String orderId = order['order_id'] ?? '';

    final TextEditingController finalAmountController =
        TextEditingController(text: currentFinalAmount.toStringAsFixed(2));
    final TextEditingController discountController = TextEditingController();
    final TextEditingController reasonController = TextEditingController();

    String adjustmentType = 'manual'; // manual, discount, rounding
    bool isSubmitting = false;

    await showDialog(
      context: context,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            void updateFinalAmountByDiscount(String value) {
              final rate = double.tryParse(value);
              if (rate != null && rate > 0 && rate <= 10) {
                final calculated = totalAmount * (rate / 10.0);
                finalAmountController.text = calculated.toStringAsFixed(2);
                adjustmentType = 'discount';
              }
            }

            void applyQuickDiscount(double rate) {
              setDialogState(() {
                discountController.text = rate.toStringAsFixed(1);
                updateFinalAmountByDiscount(rate.toStringAsFixed(1));
              });
            }

            Widget buildSectionHeader(String text) {
              return Row(
                children: [
                  Container(
                    width: 3.w,
                    height: 14.h,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35),
                      borderRadius: BorderRadius.circular(1.5.r),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    text,
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ],
              );
            }

            return Dialog(
              backgroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20.r),
              ),
              insetPadding:
                  EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
              child: SingleChildScrollView(
                child: Padding(
                  padding: EdgeInsets.all(20.w),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // Header: Icon + Title + Close Button
                      Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(6.w),
                            decoration: const BoxDecoration(
                              color: Color(0xFFFF6B35), // 实心橙色背景，对应图2
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.edit_note,
                              color: Colors.white, // 白色铅笔图标，对应图2
                              size: 22.sp,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          Text(
                            '修改账单金额',
                            style: TextStyle(
                              fontSize: 17.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          const Spacer(),
                          GestureDetector(
                            onTap: () => Navigator.pop(context),
                            child: Container(
                              padding: EdgeInsets.all(4.w),
                              decoration: BoxDecoration(
                                color: Colors.grey[100],
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.close,
                                color: Colors.grey[600],
                                size: 16.sp,
                              ),
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 16.h),

                      // Bill Info Summary Card: 原价合计 & 已收金额
                      Container(
                        padding: EdgeInsets.all(12.w),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFBF9), // 浅蜜桃粉背景，对应图2
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: const Color(0xFFFFECE6),
                            width: 1.0,
                          ),
                        ),
                        child: Column(
                          children: [
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Row(
                                  children: [
                                    Text(
                                      '原价合计',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                    SizedBox(width: 4.w),
                                    Icon(
                                      Icons.info_outline,
                                      size: 14.sp,
                                      color: Colors.grey[400],
                                    ),
                                  ],
                                ),
                                Text(
                                  '¥${totalAmount.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.black87,
                                  ),
                                ),
                              ],
                            ),
                            Padding(
                              padding: EdgeInsets.symmetric(vertical: 10.h),
                              child: _buildDashedLine(),
                            ),
                            Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(
                                  '已收金额',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                Text(
                                  '¥${paidAmount.toStringAsFixed(2)}',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(
                                        0xFF2E7D32), // 绿色字体，对应图2已收金额
                                  ),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // Manual amount input: 最终应收金额
                      buildSectionHeader('最终应收金额 (元)'),
                      SizedBox(height: 8.h),
                      TextField(
                        controller: finalAmountController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (value) {
                          if (discountController.text.isNotEmpty) {
                            setDialogState(() {
                              discountController.clear();
                              adjustmentType = 'manual';
                            });
                          }
                        },
                        decoration: InputDecoration(
                          prefixText: '¥ ',
                          prefixStyle: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFF6B35),
                          ),
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 16.w, vertical: 12.h),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: const BorderSide(
                                color: Color(0xFFFFECE6), width: 1.5),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: const BorderSide(
                                color: Color(0xFFFFECE6), width: 1.5),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: const BorderSide(
                                color: Color(0xFFFF6B35), width: 1.5),
                          ),
                        ),
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                      SizedBox(height: 16.h),

                      // Discount rate input: 快捷打折
                      buildSectionHeader('快捷打折 (折，例如9折输入9, 8.5折输入8.5)'),
                      SizedBox(height: 8.h),
                      TextField(
                        controller: discountController,
                        keyboardType: const TextInputType.numberWithOptions(
                            decimal: true),
                        onChanged: (value) {
                          setDialogState(() {
                            updateFinalAmountByDiscount(value);
                          });
                        },
                        decoration: InputDecoration(
                          hintText: '不打折留空',
                          hintStyle: TextStyle(
                              fontSize: 13.sp, color: Colors.grey[400]),
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 16.w, vertical: 12.h),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide(
                                color: Colors.grey[200]!, width: 1.5),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide(
                                color: Colors.grey[200]!, width: 1.5),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: const BorderSide(
                                color: Color(0xFFFF6B35), width: 1.5),
                          ),
                        ),
                        style:
                            TextStyle(fontSize: 14.sp, color: Colors.black87),
                      ),
                      SizedBox(height: 12.h),

                      // Quick Discount Buttons Row with Expanded to prevent overflow
                      Row(
                        children: [
                          Expanded(
                            child: _buildQuickDiscountButton(
                                '9.5折', () => applyQuickDiscount(9.5)),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: _buildQuickDiscountButton(
                                '9.0折', () => applyQuickDiscount(9.0)),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: _buildQuickDiscountButton(
                                '8.5折', () => applyQuickDiscount(8.5)),
                          ),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: _buildQuickDiscountButton(
                                '8.0折', () => applyQuickDiscount(8.0)),
                          ),
                        ],
                      ),
                      SizedBox(height: 16.h),

                      // Reason input: 修改原因（支持多行，对应图2效果）
                      buildSectionHeader('修改原因'),
                      SizedBox(height: 8.h),
                      TextField(
                        controller: reasonController,
                        maxLength: 50,
                        maxLines: 3,
                        minLines: 3,
                        decoration: InputDecoration(
                          hintText: '如：抹零、商家活动优惠等',
                          hintStyle: TextStyle(
                              fontSize: 13.sp, color: Colors.grey[400]),
                          contentPadding: EdgeInsets.symmetric(
                              horizontal: 16.w, vertical: 12.h),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide(
                                color: Colors.grey[200]!, width: 1.5),
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: BorderSide(
                                color: Colors.grey[200]!, width: 1.5),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12.r),
                            borderSide: const BorderSide(
                                color: Color(0xFFFF6B35), width: 1.5),
                          ),
                          counterStyle: TextStyle(
                            fontSize: 11.sp,
                            color: Colors.grey[400],
                          ),
                        ),
                        style:
                            TextStyle(fontSize: 14.sp, color: Colors.black87),
                      ),
                      SizedBox(height: 20.h),

                      // Cancel and Confirm Action Buttons Row
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: SizedBox(
                              height: 44.h,
                              child: OutlinedButton(
                                onPressed: isSubmitting
                                    ? null
                                    : () => Navigator.pop(context),
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                      color: Colors.grey[300]!, width: 1.0),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                                child: Text(
                                  '取消',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    color: Colors.grey[600],
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          SizedBox(width: 16.w),
                          Expanded(
                            child: SizedBox(
                              height: 44.h,
                              child: ElevatedButton(
                                onPressed: isSubmitting
                                    ? null
                                    : () async {
                                        final double? newFinalAmount =
                                            double.tryParse(
                                                finalAmountController.text);
                                        if (newFinalAmount == null) {
                                          ScaffoldMessenger.of(outerContext)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text('请输入有效的最终金额')),
                                          );
                                          return;
                                        }

                                        if (newFinalAmount < 0) {
                                          ScaffoldMessenger.of(outerContext)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text('最终金额不能小于0')),
                                          );
                                          return;
                                        }

                                        if (newFinalAmount > totalAmount) {
                                          ScaffoldMessenger.of(outerContext)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text('最终金额不能高于订单原价')),
                                          );
                                          return;
                                        }

                                        if (newFinalAmount < paidAmount) {
                                          ScaffoldMessenger.of(outerContext)
                                              .showSnackBar(
                                            const SnackBar(
                                                content: Text('最终金额不能小于已收金额')),
                                          );
                                          return;
                                        }

                                        setDialogState(() {
                                          isSubmitting = true;
                                        });

                                        try {
                                          final response =
                                              await _apiService.post(
                                            ApiConfig
                                                .merchantReservationsAdjustAmount,
                                            data: {
                                              'order_id': orderId,
                                              'final_amount': newFinalAmount,
                                              'adjustment_type': adjustmentType,
                                              'reason': reasonController.text
                                                      .trim()
                                                      .isNotEmpty
                                                  ? reasonController.text.trim()
                                                  : '商家手动调整',
                                            },
                                          );

                                          if (response.data['success'] ==
                                              true) {
                                            ScaffoldMessenger.of(outerContext)
                                                .showSnackBar(
                                              const SnackBar(
                                                  content: Text('订单账单修改成功')),
                                            );
                                            Navigator.pop(context);
                                            // 刷新列表
                                            await _loadOrders();
                                          } else {
                                            ScaffoldMessenger.of(outerContext)
                                                .showSnackBar(
                                              SnackBar(
                                                  content: Text(response
                                                          .data['message'] ??
                                                      '修改账单失败')),
                                            );
                                          }
                                        } catch (e) {
                                          print('修改账单失败: $e');
                                          String errMsg = '修改账单失败';
                                          if (e.runtimeType
                                              .toString()
                                              .contains('DioException')) {
                                            try {
                                              dynamic dioError = e;
                                              if (dioError.response != null &&
                                                  dioError.response.data !=
                                                      null &&
                                                  dioError.response
                                                          .data['message'] !=
                                                      null) {
                                                errMsg = dioError
                                                    .response.data['message'];
                                              }
                                            } catch (_) {}
                                          }
                                          ScaffoldMessenger.of(outerContext)
                                              .showSnackBar(
                                            SnackBar(content: Text(errMsg)),
                                          );
                                        } finally {
                                          setDialogState(() {
                                            isSubmitting = false;
                                          });
                                        }
                                      },
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFFFF6B35),
                                  foregroundColor: Colors.white,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  elevation: 0,
                                ),
                                child: isSubmitting
                                    ? SizedBox(
                                        width: 18.w,
                                        height: 18.w,
                                        child: const CircularProgressIndicator(
                                          strokeWidth: 2,
                                          color: Colors.white,
                                        ),
                                      )
                                    : Text(
                                        '确定',
                                        style: TextStyle(
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// 确认到店（分步骤流程）
  Future<void> _arriveOrder(
      int reservationId, String orderId, Map<String, dynamic> order) async {
    // 第一步：验证码验证（如果是预约订单）
    if (order['order_type'] == 'reservation') {
      final String? verificationCode =
          await VerificationDialogs.showVerificationCodeDialog(context);
      if (verificationCode == null || verificationCode.isEmpty) {
        return; // 验证失败或用户取消
      }

      // 验证成功后获取订单详情
      Map<String, dynamic>? orderDetails;
      try {
        final response = await ApiService().post(
          '/api/v1/merchant/reservations/verify-arrival/',
          data: {
            'verification_code': verificationCode,
            'auto_confirm': false, // 仅验证，不自动确认
          },
        );

        if (response.statusCode == 200 && response.data['success'] == true) {
          orderDetails = response.data['data']['order_details'];
          print('✅ [到店确认] 获取到订单详情：$orderDetails');
        }
      } catch (e) {
        print('⚠️ [到店确认] 获取订单详情失败：$e');
      }

      // 第二步：桌号选择和最终确认
      final tableResult = await TableSelectionDialog.showTableSelectionDialog(
        context: context,
        restaurantType: _restaurantType,
        restaurantId: _restaurantId,
        confirmButtonText: '确认到店',
        orderDetails: orderDetails, // 传递订单详情
      );

      if (tableResult != null && tableResult.confirmed) {
        await _updateOrderStatus(
          reservationId,
          'arrived',
          tableName: tableResult.selectedTable,
          verificationCode: verificationCode,
        );
      }

      return;
    }

    // 为立即就餐订单构建基本订单详情
    Map<String, dynamic>? orderDetails = {
      'order_number': order['order_id'] ?? orderId,
      'guest_count': order['guest_count'] ?? 1,
      'total_amount': order['total_amount'] ?? 0.0,
      'order_note': order['note'] ?? '',
      'dishes': [], // 立即就餐订单暂时没有菜品详情
    };

    // 第二步：桌号选择和最终确认
    final tableResult = await TableSelectionDialog.showTableSelectionDialog(
      context: context,
      restaurantType: _restaurantType,
      restaurantId: _restaurantId,
      confirmButtonText: '确认到店',
      orderDetails: orderDetails, // 传递订单详情
    );

    if (tableResult != null && tableResult.confirmed) {
      await _updateOrderStatus(
        reservationId,
        'arrived',
        tableName: tableResult.selectedTable,
      );
    }
  }

  // ✅ 已提取到 VerificationDialogs.showVerificationCodeDialog
  // 原 _showVerificationDialog 方法已移动到公用组件中

  /// 显示撤销到店确认的二次确认对话框
  Future<void> _showCancelArrivalDialog(Map<String, dynamic> order) async {
    final reasons = [
      {'value': 'wrong_scan', 'label': '误扫二维码'},
      {'value': 'wrong_click', 'label': '误点到店'},
      {'value': 'customer_not_arrived', 'label': '顾客未实际到店'},
      {'value': 'other', 'label': '其他'},
    ];

    String? selectedReason = reasons[0]['value'];
    final customReasonController = TextEditingController();

    final confirmed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.warning_amber_outlined,
                  color: Colors.orange,
                  size: 24.sp,
                ),
                SizedBox(width: 8.w),
                Text(
                  '确认撤销到店状态？',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 警告提示
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: Colors.orange[200]!, width: 1),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.orange[700],
                          size: 16.sp,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            '撤销后订单将回到「已确认」状态',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.orange[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox(height: 16.h),

                  // 原因选择标题
                  Text(
                    '撤销原因 *',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: 12.h),

                  // 原因选择列表
                  Column(
                    children: reasons.map((reason) {
                      return Container(
                        margin: EdgeInsets.only(bottom: 8.h),
                        child: InkWell(
                          onTap: () {
                            setState(() {
                              selectedReason = reason['value'];
                            });
                          },
                          borderRadius: BorderRadius.circular(8.r),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 10.h,
                            ),
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: selectedReason == reason['value']
                                    ? Colors.blue
                                    : Colors.grey[300]!,
                                width: 1.5,
                              ),
                              borderRadius: BorderRadius.circular(8.r),
                              color: selectedReason == reason['value']
                                  ? Colors.blue[50]
                                  : Colors.transparent,
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  selectedReason == reason['value']
                                      ? Icons.radio_button_checked
                                      : Icons.radio_button_unchecked,
                                  color: selectedReason == reason['value']
                                      ? Colors.blue
                                      : Colors.grey[400],
                                  size: 20.sp,
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Text(
                                    reason['label']!,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      color: selectedReason == reason['value']
                                          ? Colors.blue[700]
                                          : Colors.black87,
                                      fontWeight:
                                          selectedReason == reason['value']
                                              ? FontWeight.w500
                                              : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),

                  // 其他原因输入框
                  if (selectedReason == 'other') ...[
                    SizedBox(height: 12.h),
                    TextField(
                      controller: customReasonController,
                      maxLines: 2,
                      decoration: InputDecoration(
                        hintText: '请输入具体原因...',
                        hintStyle: TextStyle(
                          color: Colors.grey[400],
                          fontSize: 14.sp,
                        ),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        focusedBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r),
                          borderSide: BorderSide(color: Colors.blue, width: 2),
                        ),
                        contentPadding: EdgeInsets.all(12.w),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: Text(
                  '取消',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ),
              ElevatedButton(
                onPressed: () {
                  if (selectedReason == 'other' &&
                      customReasonController.text.trim().isEmpty) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text('请输入撤销原因'),
                        backgroundColor: Colors.orange,
                      ),
                    );
                    return;
                  }
                  Navigator.pop(context, true);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.orange,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                ),
                child: Text(
                  '确认撤销',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );

    if (confirmed == true) {
      await _performCancelArrival(
          order, selectedReason!, customReasonController.text.trim());
    }
  }

  /// 执行撤销到店确认的API调用
  Future<void> _performCancelArrival(Map<String, dynamic> order,
      String reasonCategory, String customReason) async {
    try {
      // 显示加载提示
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Row(
            children: [
              SizedBox(
                width: 20.w,
                height: 20.w,
                child: CircularProgressIndicator(
                  strokeWidth: 2,
                  valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
                ),
              ),
              SizedBox(width: 12.w),
              Text('正在撤销到店确认...'),
            ],
          ),
          duration: Duration(seconds: 30),
          backgroundColor: Colors.blue,
        ),
      );

      // 准备API请求数据
      final reasonLabels = {
        'wrong_scan': '误扫二维码',
        'wrong_click': '误点到店',
        'customer_not_arrived': '顾客未实际到店',
        'other': '其他',
      };

      final response = await _apiService.post(
        '/merchant/reservations/cancel-arrival/',
        data: {
          'reservation_id': order['id'],
          'reason_category': reasonLabels[reasonCategory] ?? '其他',
          'reason': reasonCategory == 'other' ? customReason : '',
        },
      );

      // 隐藏加载提示
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (response.data['success'] == true) {
        // 撤销成功
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.white, size: 20.sp),
                SizedBox(width: 12.w),
                Expanded(
                  child: Text('撤销到店确认成功，订单已回退到已确认状态'),
                ),
              ],
            ),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 2),
          ),
        );

        // 刷新订单列表
        refreshOrders();
      } else {
        // 撤销失败
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.data['message'] ?? '撤销失败，请重试'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      // 隐藏加载提示
      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      print('撤销到店确认失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('网络错误，请重试'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// 为扫码订单显示桌号选择对话框（跳过验证码验证步骤）
  Future<void> _showTableSelectionDialogForScannedOrder(
      int reservationId,
      String orderId,
      Map<String, dynamic> order,
      String verificationCode) async {
    // 调试信息：检查传入参数
    print('📝 [桌号选择] 方法开始 - 验证码: "$verificationCode"');
    print('📝 [桌号选择] 预约ID: $reservationId');
    print('📝 [桌号选择] 订单ID: $orderId');

    // 获取座位配置 - 保存完整的分区数据
    List<Map<String, dynamic>> seatAreas = [];

    try {
      print('开始加载座位配置...');
      print('餐厅类型: $_restaurantType, 餐厅ID: $_restaurantId');

      if (_restaurantType != null && _restaurantId != null) {
        // 调用API获取餐厅预约配置
        final response = await _apiService.get(
          ApiConfig.restaurantBookingConfig,
          params: {
            'restaurant_type': _restaurantType,
            'restaurant_id': _restaurantId.toString(),
          },
        );

        if (response.data['success'] == true && response.data['data'] != null) {
          final bookingConfig = response.data['data']['booking_config'];

          if (bookingConfig != null && bookingConfig['seats'] != null) {
            dynamic seatsData = bookingConfig['seats'];

            // 判断是字符串还是已经解析过的对象
            if (seatsData is String) {
              seatsData = json.decode(seatsData);
            }

            if (seatsData is List) {
              for (var area in seatsData) {
                String areaName = area['name']?.toString() ?? '未命名区域';
                List<String> tables = [];
                if (area['tables'] != null && area['tables'] is List) {
                  for (var table in area['tables']) {
                    if (table['name'] != null) {
                      tables.add(table['name'].toString());
                    }
                  }
                }
                if (tables.isNotEmpty) {
                  seatAreas.add({
                    'name': areaName,
                    'tables': tables,
                  });
                }
              }
            }
          }
        }
      }
    } catch (e) {
      print('加载座位配置失败: $e');
    }

    String? selectedTable;
    int selectedAreaIndex = 0;
    final manualInputController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          // 获取当前分区的桌号列表
          List<String> currentTables = seatAreas.isNotEmpty
              ? List<String>.from(seatAreas[selectedAreaIndex]['tables'])
              : [];

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Container(
              padding: EdgeInsets.all(24.w),
              constraints: BoxConstraints(maxHeight: 650.h),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 顶部图标
                    Container(
                      width: 64.w,
                      height: 64.w,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2196F3).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.person_pin_circle,
                        size: 36.sp,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // 标题
                    Text(
                      '选择桌号',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 8.h),

                    // 副标题
                    Text(
                      '扫码验证成功！请为顾客选择桌号',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.green[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 24.h),

                    // 手动输入桌号
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(color: Colors.blue[200]!, width: 1),
                      ),
                      child: TextField(
                        controller: manualInputController,
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w600,
                        ),
                        decoration: InputDecoration(
                          hintText: '输入桌号（可留空）',
                          hintStyle: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14.sp,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16.w),
                        ),
                        onChanged: (value) {
                          setState(() {
                            selectedTable =
                                value.trim().isNotEmpty ? value.trim() : null;
                          });
                        },
                      ),
                    ),
                    SizedBox(height: 24.h),

                    // 按钮行
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: TextStyle(
                                fontSize: 16.sp,
                                color: Colors.grey[700],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () async {
                              try {
                                // 调试信息：检查验证码
                                print('📝 [确认到店] 验证码: $verificationCode');
                                print('📝 [确认到店] 预约ID: $reservationId');
                                print('📝 [确认到店] 桌号: $selectedTable');

                                if (verificationCode.isEmpty) {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('验证码为空，无法确认到店'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                  return;
                                }

                                // 调用API确认到店
                                final response = await _apiService.post(
                                  ApiConfig.merchantReservationsUpdate,
                                  data: {
                                    'reservation_id': reservationId,
                                    'action': 'arrived',
                                    'verification_code': verificationCode,
                                    if (selectedTable != null)
                                      'table_name': selectedTable,
                                  },
                                );

                                print('📝 [确认到店] API返回: ${response.data}');

                                if (response.data['success'] == true) {
                                  Navigator.pop(context);

                                  String successMessage = '顶客已确认到店';
                                  if (selectedTable != null) {
                                    successMessage += '，桌号：$selectedTable';
                                  }

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(successMessage),
                                      backgroundColor: Colors.green,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );

                                  // 刷新订单列表
                                  refreshOrders();
                                } else {
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(response.data['message'] ??
                                          '确认失败，请重试'),
                                      backgroundColor: Colors.red,
                                    ),
                                  );
                                }
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('网络错误，请重试'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2196F3),
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                            ),
                            child: Text(
                              '确认到店',
                              style: TextStyle(
                                fontSize: 16.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  /// 打开二维码扫描功能
  Future<String?> _openQRScanner() async {
    try {
      final GlobalKey qrKey = GlobalKey(debugLabel: 'QR');
      QRViewController? controller;
      bool isScanning = true;
      String? scannedCode;

      await showDialog(
        context: context,
        barrierDismissible: true,
        builder: (context) => Dialog(
          backgroundColor: Colors.black,
          child: Container(
            width: 300.w,
            height: 400.h,
            child: Column(
              children: [
                // 顶部标题栏
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(12.r),
                      topRight: Radius.circular(12.r),
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.qr_code_scanner,
                        color: Colors.white,
                        size: 20.sp,
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '扫描验证码',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      Spacer(),
                      IconButton(
                        onPressed: () => Navigator.pop(context),
                        icon: Icon(
                          Icons.close,
                          color: Colors.white,
                          size: 20.sp,
                        ),
                      ),
                    ],
                  ),
                ),
                // 扫码区域
                Expanded(
                  child: StatefulBuilder(
                    builder: (context, setState) {
                      return QRView(
                        key: qrKey,
                        onQRViewCreated: (QRViewController qrController) {
                          controller = qrController;
                          controller!.scannedDataStream.listen((scanData) {
                            if (isScanning && scanData.code != null) {
                              isScanning = false;
                              scannedCode = scanData.code;
                              controller?.dispose();
                              Navigator.pop(context);
                            }
                          });
                        },
                        overlay: QrScannerOverlayShape(
                          borderColor: Colors.orange,
                          borderRadius: 10,
                          borderLength: 30,
                          borderWidth: 10,
                          cutOutSize: 200.w,
                        ),
                      );
                    },
                  ),
                ),
                // 底部提示
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.black87,
                    borderRadius: BorderRadius.only(
                      bottomLeft: Radius.circular(12.r),
                      bottomRight: Radius.circular(12.r),
                    ),
                  ),
                  child: Text(
                    '请将相机对准用户的二维码',
                    style: TextStyle(
                      color: Colors.white70,
                      fontSize: 14.sp,
                    ),
                    textAlign: TextAlign.center,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      controller?.dispose();
      return scannedCode;
    } catch (e) {
      print('扫码错误: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('扫码失败，请重试'),
          backgroundColor: Colors.red,
        ),
      );
      return null;
    }
  }

  // ✅ 已提取到 TableSelectionDialog.showTableSelectionDialog
  // 原 _showTableSelectionDialog 方法已移动到公用组件中

  /// 堂食未核销：到店验证（与首页快捷功能「到店验证」流程完全一致）
  Future<void> _handleDineInVerify() async {
    final result =
        await VerificationDialogs.showVerificationAndTableFlow(context);
    if (result == null || !result.verified) return;

    try {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('正在确认到店...'),
          duration: Duration(seconds: 30),
        ),
      );

      final response = await _apiService.post(
        ApiConfig.confirmArrival,
        data: {
          'verification_code': result.verificationCode,
          'table_name': result.selectedTable,
          'confirmed_by': 'merchant',
        },
      );

      ScaffoldMessenger.of(context).hideCurrentSnackBar();

      if (response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(result.selectedTable != null
                ? '到店确认成功！桌号：${result.selectedTable}'
                : '到店确认成功！'),
            backgroundColor: const Color(0xFF4CAF50),
          ),
        );
        await _loadOrders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.data['message'] ?? '到店确认失败'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      ScaffoldMessenger.of(context).hideCurrentSnackBar();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('网络错误，请重试'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// 加菜功能：跳转到菜品选择页面
  Future<void> _addDishes(int reservationId, String orderId) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => OrderAddDishPage(
          reservationId: reservationId,
          orderId: orderId,
        ),
      ),
    );

    if (result == true) {
      _loadOrders();
    }
  }

  /// 显示菜品选择底部弹窗
  void _showDishSelectionBottomSheet(
    int reservationId,
    String orderId,
    List<dynamic> dishes,
  ) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.7,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        builder: (context, scrollController) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: Column(
            children: [
              // 顶部指示条
              Container(
                margin: EdgeInsets.only(top: 12.h, bottom: 8.h),
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),

              // 头部
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
                child: Row(
                  children: [
                    Icon(
                      Icons.restaurant_menu,
                      size: 28.sp,
                      color: const Color(0xFF2196F3),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '选择加菜1',
                            style: TextStyle(
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          Text(
                            '订单：$orderId',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                      color: Colors.grey[600],
                    ),
                  ],
                ),
              ),

              Divider(height: 1.h),

              // 菜品列表
              Expanded(
                child: ListView.separated(
                  controller: scrollController,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  itemCount: dishes.length,
                  separatorBuilder: (context, index) => Divider(
                    height: 1.h,
                    indent: 20.w,
                    endIndent: 20.w,
                  ),
                  itemBuilder: (context, index) {
                    final dish = dishes[index];
                    return _buildDishItem(dish, reservationId, orderId);
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建菜品项
  Widget _buildDishItem(
      Map<String, dynamic> dish, int reservationId, String orderId) {
    final bool isAvailable = dish['sale_status'] == 'on_sale';

    return InkWell(
      onTap: isAvailable
          ? () => _confirmAddDish(dish, reservationId, orderId)
          : null,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 16.h),
        color: isAvailable ? Colors.white : Colors.grey[100],
        child: Row(
          children: [
            // 菜品图片
            Builder(builder: (context) {
              final imageUrl = _parseImageUrl(dish['image_url']);
              return Container(
                width: 80.w,
                height: 80.w,
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(8.r),
                  image: imageUrl != null
                      ? DecorationImage(
                          image: NetworkImage(imageUrl),
                          fit: BoxFit.cover,
                          onError: (_, __) {},
                        )
                      : null,
                ),
                child: imageUrl == null
                    ? Icon(
                        Icons.restaurant,
                        size: 32.sp,
                        color: Colors.grey[400],
                      )
                    : null,
              );
            }),
            SizedBox(width: 16.w),

            // 菜品信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    dish['name'] ?? '未知菜品',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: isAvailable ? Colors.black87 : Colors.grey,
                    ),
                  ),
                  if (dish['description'] != null) ...[
                    SizedBox(height: 4.h),
                    Text(
                      dish['description'],
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Text(
                        '¥${dish['price'] ?? '0'}',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      if (!isAvailable)
                        Container(
                          padding: EdgeInsets.symmetric(
                            horizontal: 8.w,
                            vertical: 2.h,
                          ),
                          decoration: BoxDecoration(
                            color: Colors.grey[300],
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Text(
                            '已售罄',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),

            // 添加按钮
            if (isAvailable)
              Icon(
                Icons.add_circle_outline,
                size: 28.sp,
                color: const Color(0xFF2196F3),
              ),
          ],
        ),
      ),
    );
  }

  /// 确认添加菜品
  void _confirmAddDish(
      Map<String, dynamic> dish, int reservationId, String orderId) {
    Navigator.pop(context); // 先关闭菜品列表

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2196F3).withOpacity(0.3),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.add_circle_outline,
                  size: 36.sp,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 20.h),

              // 标题
              Text(
                '添加菜品',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 16.h),

              // 菜品信息卡片
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      Colors.blue[50]!,
                      Colors.blue[100]!.withOpacity(0.5),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: Colors.blue[200]!),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dish['name'] ?? '未知菜品',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.blue[900],
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      '价格：¥${dish['price']}',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.blue[700],
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20.h),

              // 提示文字
              Text(
                '确认添加这个菜品到订单中吗？',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[700],
                ),
              ),
              SizedBox(height: 24.h),

              // 按钮组
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        // 重新打开菜品列表
                        _addDishes(reservationId, orderId);
                      },
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        side: BorderSide(
                          color: Colors.grey[300]!,
                          width: 1.5,
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await _performAddDish(dish, reservationId, orderId);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2196F3),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        '确认添加',
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 执行添加菜品操作
  Future<void> _performAddDish(
    Map<String, dynamic> dish,
    int reservationId,
    String orderId,
  ) async {
    try {
      // TODO: 调用添加菜品API
      // 这里需要后端提供对应的API
      final response = await _apiService.post(
        ApiConfig.merchantAddDishes,
        data: {
          'reservation_id': reservationId,
          'dish_id': dish['id'],
          'quantity': 1,
        },
      );

      if (response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已添加 ${dish['name']}'),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
          ),
        );

        // 刷新订单列表
        _loadOrders();
      }
    } catch (e) {
      print('添加菜品失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('添加失败: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// 拨打电话
  void _makePhoneCall(String phoneNumber) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部指示条
              Container(
                margin: EdgeInsets.only(top: 12.h),
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(height: 24.h),

              // 电话图标
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.phone_in_talk,
                  size: 32.sp,
                  color: const Color(0xFF4CAF50),
                ),
              ),
              SizedBox(height: 20.h),

              // 标题
              Text(
                '呼叫用户电话',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 12.h),

              // 电话号码
              Container(
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50).withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  phoneNumber,
                  style: TextStyle(
                    fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF4CAF50),
                    letterSpacing: 1.5,
                  ),
                ),
              ),
              SizedBox(height: 32.h),

              // 按钮组
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          side: BorderSide(color: Colors.grey[300]!),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(context);
                          final uri = Uri.parse('tel:$phoneNumber');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri);
                          } else {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('无法拨打电话'),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4CAF50),
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.phone,
                              size: 20.sp,
                              color: Colors.white,
                            ),
                            SizedBox(width: 6.w),
                            Text(
                              '呼叫',
                              style: TextStyle(
                                fontSize: 16.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24.h),
            ],
          ),
        ),
      ),
    );
  }

  /// 退款联系用户：弹出底部弹窗，点击"拨打电话"直接发起通话，并解锁拒绝退款按钮
  void _makeRefundPhoneCall(int orderId, String phoneNumber) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (sheetCtx) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                margin: EdgeInsets.only(top: 12.h),
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(height: 24.h),
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.12),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.phone_in_talk,
                  size: 32.sp,
                  color: Colors.orange[700],
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                '联系用户确认退款',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 6.h),
              Text(
                '联系用户后方可拒绝退款申请',
                style: TextStyle(fontSize: 13.sp, color: Colors.orange[700]),
              ),
              SizedBox(height: 16.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Text(
                  phoneNumber,
                  style: TextStyle(
                    fontSize: 22.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[800],
                    letterSpacing: 2,
                  ),
                ),
              ),
              SizedBox(height: 32.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(sheetCtx),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          side: BorderSide(color: Colors.grey[300]!),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(sheetCtx);
                          final uri = Uri.parse('tel:$phoneNumber');
                          if (await canLaunchUrl(uri)) {
                            await launchUrl(uri);
                          } else {
                            if (mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('无法拨打电话'),
                                  backgroundColor: Colors.red,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                ),
                              );
                            }
                          }
                          if (mounted) {
                            setState(() => _calledRefundOrders.add(orderId));
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.orange[700],
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 0,
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.phone, size: 20.sp, color: Colors.white),
                            SizedBox(width: 6.w),
                            Text(
                              '拨打电话',
                              style: TextStyle(
                                fontSize: 16.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24.h),
            ],
          ),
        ),
      ),
    );
  }

  /// 查看订单详情
  void _viewOrderDetail(Map<String, dynamic> order) {
    final statusInfo = _getStatusInfo(order['status'] ?? 'pending');
    final status = (order['status'] ?? 'pending').toString();
    final dishes = order['dishes'] is List ? order['dishes'] as List : const [];

    String getStatusMessage() {
      switch (status) {
        case 'dine_in_pending':
          return '请提醒顾客到店后前往收银台核销';
        case 'pending':
          return '请尽快确认订单并安排顾客到店用餐';
        case 'confirmed':
          return '订单已确认，请按预约时间做好接待准备';
        case 'verifying':
          return '顾客已到店，请提醒顾客完成账单支付';
        case 'paid':
          return '顾客已完成支付，确认用餐无误后可完成订单';
        case 'completed':
          return '订单已完成，本次交易已处理完毕';
        case 'cancelled_by_user':
        case 'cancelled_by_merchant':
        case 'cancelled_by_system':
          return '该订单已取消，请关注取消原因及后续处理';
        default:
          return '请核对订单详情并按当前状态进行处理';
      }
    }

    Widget buildInfoRow({
      required IconData icon,
      required String label,
      required String value,
      GestureTapCallback? onTap,
      Color? valueColor,
      FontWeight valueWeight = FontWeight.w500,
      TextDecoration? decoration,
    }) {
      final valueWidget = Text(
        value,
        textAlign: TextAlign.right,
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 14.sp,
          height: 1.35,
          color: valueColor ?? const Color(0xFF2F2F33),
          fontWeight: valueWeight,
          decoration: decoration,
        ),
      );

      return Padding(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(
              width: 18.w,
              child: Icon(
                icon,
                size: 17.sp,
                color: const Color(0xFF8C8C92),
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: const Color(0xFF3A3A40),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Flexible(
              flex: 2,
              child: onTap == null
                  ? valueWidget
                  : GestureDetector(onTap: onTap, child: valueWidget),
            ),
          ],
        ),
      );
    }

    Widget buildAmountRow({
      required String label,
      required String value,
      Color? labelColor,
      Color? valueColor,
      FontWeight valueWeight = FontWeight.w500,
      double top = 0,
      double bottom = 8,
      bool showInfoIcon = false,
      double valueFontSize = 14,
    }) {
      return Padding(
        padding: EdgeInsets.only(top: top.h, bottom: bottom.h),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              child: Row(
                children: [
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: labelColor ?? const Color(0xFF3A3A40),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                  if (showInfoIcon) ...[
                    SizedBox(width: 6.w),
                    Icon(
                      Icons.info_outline,
                      size: 15.sp,
                      color: const Color(0xFF9B9BA1),
                    ),
                  ],
                ],
              ),
            ),
            SizedBox(width: 12.w),
            Text(
              value,
              style: TextStyle(
                fontSize: valueFontSize.sp,
                color: valueColor ?? const Color(0xFF2F2F33),
                fontWeight: valueWeight,
              ),
            ),
          ],
        ),
      );
    }

    Widget buildDishItem(Map<String, dynamic> dish, {required bool isLast}) {
      final imageUrl = _parseImageUrl(dish['image_url']);
      final dishAmount = dish['total_price'] ??
          dish['subtotal'] ??
          dish['amount'] ??
          dish['unit_price'] ??
          0;
      final amountText =
          dishAmount is num ? '¥${dishAmount.toStringAsFixed(2)}' : '¥0.00';

      return Container(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          border: isLast
              ? null
              : Border(
                  bottom: BorderSide(
                    color: const Color(0xFFF0F0F3),
                    width: 1,
                  ),
                ),
        ),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            Expanded(
              flex: 7,
              child: Row(
                children: [
                  Container(
                    width: 42.w,
                    height: 42.w,
                    decoration: BoxDecoration(
                      color: const Color(0xFFF1F1F3),
                      borderRadius: BorderRadius.circular(8.r),
                      image: imageUrl != null
                          ? DecorationImage(
                              image: NetworkImage(imageUrl),
                              fit: BoxFit.cover,
                              onError: (_, __) {},
                            )
                          : null,
                    ),
                    child: imageUrl == null
                        ? Icon(
                            Icons.restaurant,
                            size: 20.sp,
                            color: const Color(0xFFB0B0B6),
                          )
                        : null,
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          dish['dish_name'] ?? '未知菜品',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 14.sp,
                            height: 1.25,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF2F2F33),
                          ),
                        ),
                        if ((dish['specifications'] ?? '')
                                .toString()
                                .isNotEmpty ||
                            (dish['remarks'] ?? '').toString().isNotEmpty) ...[
                          SizedBox(height: 3.h),
                          Text(
                            [
                              if ((dish['specifications'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                dish['specifications'],
                              if ((dish['remarks'] ?? '').toString().isNotEmpty)
                                dish['remarks'],
                            ].join(' · '),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: const Color(0xFF9B9BA1),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            SizedBox(
              width: 40.w,
              child: Text(
                '× ${(dish['quantity'] ?? 1).toString()}',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: const Color(0xFF5A5A61),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            SizedBox(width: 8.w),
            SizedBox(
              width: 74.w,
              child: Text(
                amountText,
                textAlign: TextAlign.right,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: const Color(0xFF2F2F33),
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        ),
      );
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        return Container(
          constraints: BoxConstraints(
            maxHeight: mediaQuery.size.height * 0.88,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFDFDFD),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 24,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: Column(
            children: [
              Container(
                margin: EdgeInsets.only(top: 10.h),
                width: 38.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: const Color(0xFFE3E3E7),
                  borderRadius: BorderRadius.circular(999.r),
                ),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 14.h, 10.w, 12.h),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '订单详情',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1F1F24),
                        ),
                      ),
                    ),
                    IconButton(
                      splashRadius: 18.r,
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close,
                        size: 22.sp,
                        color: const Color(0xFF2F2F33),
                      ),
                    ),
                  ],
                ),
              ),
              Expanded(
                child: SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: double.infinity,
                        padding: EdgeInsets.fromLTRB(14.w, 14.h, 14.w, 14.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFFFAF6),
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(
                            color: const Color(0xFFF2E6DA),
                            width: 1,
                          ),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Container(
                              width: 26.w,
                              height: 26.w,
                              decoration: BoxDecoration(
                                color: (statusInfo['color'] as Color)
                                    .withOpacity(0.12),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                _getStatusIcon(status),
                                size: 15.sp,
                                color: statusInfo['color'],
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    statusInfo['text'],
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                      color: const Color(0xFF2F2F33),
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    getStatusMessage(),
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      height: 1.35,
                                      color: const Color(0xFF8C8C92),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            SizedBox(width: 10.w),
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 10.w,
                                vertical: 6.h,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(999.r),
                                border: Border.all(
                                  color: const Color(0xFFE8DED2),
                                  width: 1,
                                ),
                              ),
                              child: Text(
                                statusInfo['text'],
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: const Color(0xFF3A3A40),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 14.h),
                      Container(
                        width: double.infinity,
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14.r),
                          border: Border.all(
                            color: const Color(0xFFF0F0F3),
                            width: 1,
                          ),
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: EdgeInsets.fromLTRB(
                                14.w,
                                10.h,
                                14.w,
                                8.h,
                              ),
                              child: Column(
                                children: [
                                  buildInfoRow(
                                    icon: Icons.receipt_long_outlined,
                                    label: '订单编号',
                                    value: '${order['order_id'] ?? ''}',
                                  ),
                                  buildInfoRow(
                                    icon: Icons.person_outline,
                                    label: '顾客姓名',
                                    value:
                                        '${order['customer_name'] ?? '匿名用户'}',
                                  ),
                                  buildInfoRow(
                                    icon: Icons.phone_outlined,
                                    label: '联系电话',
                                    value: '${order['customer_phone'] ?? ''}',
                                    onTap: () => _makePhoneCall(
                                      order['customer_phone'] ?? '',
                                    ),
                                  ),
                                  buildInfoRow(
                                    icon: Icons.alarm_outlined,
                                    label: '预约时间',
                                    value:
                                        '${order['booking_date'] ?? ''} ${order['booking_time'] ?? ''}'
                                            .trim(),
                                  ),
                                  buildInfoRow(
                                    icon: Icons.group_outlined,
                                    label: '用餐人数',
                                    value: '${order['guest_count'] ?? 0}人',
                                  ),
                                  buildInfoRow(
                                    icon: Icons.access_time_outlined,
                                    label: '下单时间',
                                    value: '${order['create_time'] ?? ''}',
                                  ),
                                ],
                              ),
                            ),
                            if (dishes.isNotEmpty) ...[
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: const Color(0xFFF0F0F3),
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  14.w,
                                  12.h,
                                  14.w,
                                  6.h,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      flex: 7,
                                      child: Text(
                                        '菜品信息',
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          color: const Color(0xFF8C8C92),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    SizedBox(
                                      width: 40.w,
                                      child: Text(
                                        '数量',
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          color: const Color(0xFF8C8C92),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                    SizedBox(width: 8.w),
                                    SizedBox(
                                      width: 74.w,
                                      child: Text(
                                        '小计',
                                        textAlign: TextAlign.right,
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          color: const Color(0xFF8C8C92),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              Padding(
                                padding: EdgeInsets.symmetric(horizontal: 14.w),
                                child: Column(
                                  children:
                                      List.generate(dishes.length, (index) {
                                    return buildDishItem(
                                      (dishes[index] as Map)
                                          .cast<String, dynamic>(),
                                      isLast: index == dishes.length - 1,
                                    );
                                  }),
                                ),
                              ),
                              Divider(
                                height: 1,
                                thickness: 1,
                                color: const Color(0xFFF0F0F3),
                              ),
                              Padding(
                                padding: EdgeInsets.fromLTRB(
                                  14.w,
                                  12.h,
                                  14.w,
                                  12.h,
                                ),
                                child: Column(
                                  children: [
                                    // 1. 第一组：菜品金额相关
                                    buildAmountRow(
                                      label: '菜品总额',
                                      value:
                                          '¥${order['total_amount']?.toStringAsFixed(2) ?? '0.00'}',
                                      labelColor: const Color(0xFF3A3A40),
                                      valueColor: const Color(0xFF2F2F33),
                                    ),
                                    if (_hasDiscount(order))
                                      GestureDetector(
                                        onTap: () =>
                                            _showDiscountDetailDialog(order),
                                        child: buildAmountRow(
                                          label: '优惠总额',
                                          value:
                                              '- ¥${_getTotalSavings(order).toStringAsFixed(2)}',
                                          labelColor: const Color(0xFF3A3A40),
                                          valueColor: const Color(0xFF2F2F33),
                                          showInfoIcon: true,
                                        ),
                                      ),
                                    if (_hasDiscount(order) &&
                                        order['final_amount'] != null)
                                      buildAmountRow(
                                        label: '应实付合计',
                                        value:
                                            '¥${(order['final_amount'] ?? 0).toDouble().toStringAsFixed(2)}',
                                        labelColor: const Color(0xFF3A3A40),
                                        valueColor: const Color(0xFF2F2F33),
                                      ),

                                    // 分割线
                                    if (order['final_amount'] != null &&
                                        order['final_amount'] > 0)
                                      Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 8.h),
                                        child: Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: const Color(0xFFF0F0F3),
                                        ),
                                      ),

                                    // 2. 第二组：佣金与费率
                                    if (order['final_amount'] != null &&
                                        order['final_amount'] > 0)
                                      buildAmountRow(
                                        label: '平台佣金',
                                        value:
                                            '- ¥${_calculateCommission(order).toStringAsFixed(2)}',
                                        labelColor: const Color(0xFF3A3A40),
                                        valueColor: const Color(0xFF2F2F33),
                                      ),
                                    if (order['final_amount'] != null &&
                                        order['final_amount'] > 0)
                                      buildAmountRow(
                                        label: '代理费 (0.3%)',
                                        value:
                                            '- ¥${_calculateAgentCommission(order).toStringAsFixed(2)}',
                                        labelColor: const Color(0xFF3A3A40),
                                        valueColor: const Color(0xFF2F2F33),
                                      ),
                                    if (order['paid_amount'] != null &&
                                        order['paid_amount'] > 0)
                                      buildAmountRow(
                                        label: '支付平台 (0.6%)',
                                        value:
                                            '- ¥${_calculatePaymentPlatformFee(order).toStringAsFixed(2)}',
                                        labelColor: const Color(0xFF3A3A40),
                                        valueColor: const Color(0xFF2F2F33),
                                      ),

                                    // 分割线
                                    Padding(
                                      padding:
                                          EdgeInsets.symmetric(vertical: 8.h),
                                      child: Divider(
                                        height: 1,
                                        thickness: 1,
                                        color: const Color(0xFFF0F0F3),
                                      ),
                                    ),

                                    // 3. 第三组：支付状态
                                    if (order['paid_amount'] != null &&
                                        order['paid_amount'] > 0)
                                      buildAmountRow(
                                        label: '已支付',
                                        value:
                                            '- ¥${order['paid_amount']?.toStringAsFixed(2) ?? '0.00'}',
                                        labelColor: const Color(0xFF3A3A40),
                                        valueWeight: FontWeight.w600,
                                        valueColor: const Color(0xFF2F2F33),
                                      ),
                                    Builder(builder: (context) {
                                      final totalAmount =
                                          (order['total_amount'] ?? 0)
                                              .toDouble();
                                      final totalSavings =
                                          _getTotalSavings(order);
                                      final paidAmount =
                                          (order['paid_amount'] ?? 0)
                                              .toDouble();
                                      final unpaidAmount = totalAmount -
                                          totalSavings -
                                          paidAmount;
                                      if (unpaidAmount > 0) {
                                        return buildAmountRow(
                                          label: '未支付',
                                          value:
                                              '¥${unpaidAmount.toStringAsFixed(2)}',
                                          labelColor: const Color(0xFF3A3A40),
                                          valueWeight: FontWeight.w600,
                                          valueColor: const Color(0xFF2F2F33),
                                        );
                                      }
                                      return const SizedBox.shrink();
                                    }),

                                    // 分割线
                                    if (order['final_amount'] != null &&
                                        order['final_amount'] > 0) ...[
                                      Padding(
                                        padding:
                                            EdgeInsets.symmetric(vertical: 8.h),
                                        child: Divider(
                                          height: 1,
                                          thickness: 1,
                                          color: const Color(0xFFF0F0F3),
                                        ),
                                      ),
                                      // 4. 第四组：预计收入
                                      buildAmountRow(
                                        label: '预计收入',
                                        value:
                                            '¥${_calculateExpectedIncome(order).toStringAsFixed(2)}',
                                        showInfoIcon: true,
                                        labelColor: const Color(0xFF3A3A40),
                                        valueColor: const Color(0xFF2F2F33),
                                        valueWeight: FontWeight.w700,
                                        valueFontSize: 16,
                                        bottom: 0,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                      if ((order['note'] ?? '').toString().isNotEmpty ||
                          (order['user_remark'] ?? '').toString().isNotEmpty ||
                          (order['merchant_remark'] ?? '')
                              .toString()
                              .isNotEmpty) ...[
                        SizedBox(height: 12.h),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 10.h),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: const Color(0xFFF0F0F3),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            children: [
                              if ((order['note'] ?? '').toString().isNotEmpty)
                                buildInfoRow(
                                  icon: Icons.sticky_note_2_outlined,
                                  label: '备注信息',
                                  value: '${order['note'] ?? ''}',
                                ),
                              if ((order['user_remark'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                buildInfoRow(
                                  icon: Icons.edit_note_outlined,
                                  label: '用户备注',
                                  value: '${order['user_remark'] ?? ''}',
                                ),
                              if ((order['merchant_remark'] ?? '')
                                  .toString()
                                  .isNotEmpty)
                                buildInfoRow(
                                  icon: Icons.storefront_outlined,
                                  label: '商家备注',
                                  value: '${order['merchant_remark'] ?? ''}',
                                ),
                            ],
                          ),
                        ),
                      ],
                      if (order['pending_refund'] != null) ...[
                        SizedBox(height: 12.h),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(14.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFFAF5),
                            borderRadius: BorderRadius.circular(14.r),
                            border: Border.all(
                              color: const Color(0xFFF3DFC9),
                              width: 1,
                            ),
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Icon(
                                    Icons.warning_amber_rounded,
                                    color: const Color(0xFFCC7A1A),
                                    size: 18.sp,
                                  ),
                                  SizedBox(width: 6.w),
                                  Text(
                                    '退款申请',
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: FontWeight.w700,
                                      color: const Color(0xFF8B5A18),
                                    ),
                                  ),
                                ],
                              ),
                              SizedBox(height: 10.h),
                              _buildRefundDetailRow(
                                '退款金额',
                                '¥${order['pending_refund']['refund_amount']?.toStringAsFixed(2) ?? '0.00'}',
                              ),
                              _buildRefundDetailRow(
                                '申请时间',
                                order['pending_refund']['created_at'] ?? '',
                              ),
                              if ((order['pending_refund']['apply_reason'] ??
                                      '')
                                  .toString()
                                  .isNotEmpty)
                                _buildRefundDetailRow(
                                  '退款原因',
                                  order['pending_refund']['apply_reason'] ?? '',
                                ),
                              if (order['pending_refund']['refund_dishes'] !=
                                      null &&
                                  (order['pending_refund']['refund_dishes']
                                          as List)
                                      .isNotEmpty)
                                _buildRefundDishesBlock(
                                  order['pending_refund']['refund_dishes'],
                                ),
                            ],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),
              if (order['status'] == 'verifying')
                Container(
                  padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 16.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    border: Border(
                      top: BorderSide(
                        color: const Color(0xFFF0F0F3),
                        width: 1,
                      ),
                    ),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.04),
                        blurRadius: 14,
                        offset: const Offset(0, -4),
                      ),
                    ],
                  ),
                  child: SafeArea(
                    top: false,
                    child: ElevatedButton.icon(
                      onPressed: () {
                        Navigator.pop(context);
                        _resendBillNotification(order);
                      },
                      icon: Icon(Icons.send, size: 18.sp, color: Colors.white),
                      label: Text(
                        '发送账单',
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        minimumSize: Size(double.infinity, 48.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }

  /// 获取状态图标
  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'pending':
        return Icons.schedule;
      case 'confirmed':
        return Icons.check_circle_outline;
      case 'verifying':
        return Icons.payment;
      case 'completed':
        return Icons.done_all;
      case 'cancelled_by_user':
      case 'cancelled_by_merchant':
      case 'cancelled_by_system':
        return Icons.cancel_outlined;
      default:
        return Icons.info_outline;
    }
  }

  /// 检查订单是否有优惠
  bool _hasDiscount(Map<String, dynamic> order) {
    final discountDetail = order['discount_detail'];
    if (discountDetail == null) return false;
    if (discountDetail is! Map) return false;

    // 检查has_discount字段
    if (discountDetail['has_discount'] == true) return true;

    // 检查total_savings（所有优惠的总和）
    final totalSavings = discountDetail['total_savings'];
    if (totalSavings != null && totalSavings is num && totalSavings > 0)
      return true;

    // 检查discount_steps（详细计算步骤）
    final discountSteps = discountDetail['discount_steps'];
    if (discountSteps != null &&
        discountSteps is List &&
        discountSteps.isNotEmpty) return true;

    // 检查payment_full_discount（全额付款优惠）
    final paymentDiscount = discountDetail['payment_full_discount'];
    if (paymentDiscount != null &&
        paymentDiscount is num &&
        paymentDiscount > 0) return true;

    // 检查member_discount_amount（会员折扣金额）
    final memberDiscount = discountDetail['member_discount_amount'];
    if (memberDiscount != null && memberDiscount is num && memberDiscount > 0)
      return true;

    // 检查full_reduction_amount（满减金额）
    final fullReduction = discountDetail['full_reduction_amount'];
    if (fullReduction != null && fullReduction is num && fullReduction > 0)
      return true;

    // 检查applied_rules
    final appliedRules = discountDetail['applied_rules'];
    if (appliedRules != null && appliedRules is List && appliedRules.isNotEmpty)
      return true;

    return false;
  }

  /// 获取总节省金额
  double _getTotalSavings(Map<String, dynamic> order) {
    final discountDetail = order['discount_detail'];
    if (discountDetail == null || discountDetail is! Map) return 0.0;

    // 优先使用total_savings字段（所有优惠的总和）
    final totalSavings = discountDetail['total_savings'];
    if (totalSavings != null && totalSavings is num && totalSavings > 0) {
      return totalSavings.toDouble();
    }

    // 计算discount_steps中的总优惠
    final discountSteps = discountDetail['discount_steps'];
    if (discountSteps != null &&
        discountSteps is List &&
        discountSteps.isNotEmpty) {
      double total = 0.0;
      for (var step in discountSteps) {
        if (step is Map) {
          final saving = step['savings_amount'] ?? 0;
          if (saving is num) total += saving.toDouble();
        }
      }
      if (total > 0) return total;
    }

    // 后备方案：累加各类优惠金额
    double total = 0.0;

    // 全额付款优惠
    final paymentDiscount = discountDetail['payment_full_discount'];
    if (paymentDiscount != null && paymentDiscount is num) {
      total += paymentDiscount.toDouble();
    }

    // 会员折扣金额
    final memberDiscount = discountDetail['member_discount_amount'];
    if (memberDiscount != null && memberDiscount is num) {
      total += memberDiscount.toDouble();
    }

    // 满减金额
    final fullReduction = discountDetail['full_reduction_amount'];
    if (fullReduction != null && fullReduction is num) {
      total += fullReduction.toDouble();
    }

    // 活动优惠
    final activityDiscount = discountDetail['activity_discount'];
    if (activityDiscount != null && activityDiscount is num) {
      total += activityDiscount.toDouble();
    }

    return total;
  }

  /// 计算平台佣金（3%）
  double _calculateCommission(Map<String, dynamic> order) {
    // 优先使用后端返回的佣金值
    final backendCommission = order['commission'] ?? order['commission_amount'];
    if (backendCommission != null && backendCommission is num) {
      return backendCommission.toDouble();
    }

    // 后备方案：前端计算
    final finalAmount = order['final_amount'];
    if (finalAmount == null || finalAmount is! num || finalAmount <= 0) {
      return 0.0;
    }
    // 平台佣金 3%
    const double commissionRate = 0.03;
    return finalAmount.toDouble() * commissionRate;
  }

  /// 计算代理费（0.3%）
  double _calculateAgentCommission(Map<String, dynamic> order) {
    // 优先使用后端返回的代理费值
    final backendAgentCommission =
        order['agent_commission'] ?? order['agent_commission_amount'];
    if (backendAgentCommission != null && backendAgentCommission is num) {
      return backendAgentCommission.toDouble();
    }

    // 后备方案：前端计算
    final finalAmount = order['final_amount'];
    if (finalAmount == null || finalAmount is! num || finalAmount <= 0) {
      return 0.0;
    }
    // 代理费 0.3%
    const double agentCommissionRate = 0.003;
    return finalAmount.toDouble() * agentCommissionRate;
  }

  /// 计算支付平台费用（0.6%，基于已支付金额）
  double _calculatePaymentPlatformFee(Map<String, dynamic> order) {
    final backendFee = order['payment_platform_fee'];
    if (backendFee != null && backendFee is num) {
      return backendFee.toDouble();
    }
    final paidAmount = order['paid_amount'];
    if (paidAmount == null || paidAmount is! num || paidAmount <= 0) {
      return 0.0;
    }
    const double feeRate = 0.006;
    return paidAmount.toDouble() * feeRate;
  }

  /// 计算预计收入（扣除平台佣金和代理费后）
  double _calculateExpectedIncome(Map<String, dynamic> order) {
    // 优先使用后端返回的预计收入值
    final backendExpectedIncome = order['expected_income'];
    if (backendExpectedIncome != null && backendExpectedIncome is num) {
      return backendExpectedIncome.toDouble();
    }

    // 后备方案：前端计算
    final finalAmount = order['final_amount'];
    if (finalAmount == null || finalAmount is! num || finalAmount <= 0) {
      return 0.0;
    }
    final commission = _calculateCommission(order);
    final agentCommission = _calculateAgentCommission(order);
    return finalAmount.toDouble() - commission - agentCommission;
  }

  /// 显示优惠明细弹窗
  void _showDiscountDetailDialog(Map<String, dynamic> order) {
    final discountDetail = order['discount_detail'];
    if (discountDetail == null || discountDetail is! Map) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        final mediaQuery = MediaQuery.of(context);
        return Container(
          constraints: BoxConstraints(
            maxHeight: mediaQuery.size.height * 0.7,
          ),
          decoration: BoxDecoration(
            color: const Color(0xFFFDFDFD),
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.08),
                blurRadius: 24,
                offset: const Offset(0, -8),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部拖动条
              Container(
                margin: EdgeInsets.only(top: 10.h),
                width: 38.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: const Color(0xFFE3E3E7),
                  borderRadius: BorderRadius.circular(999.r),
                ),
              ),
              // 标题
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 14.h, 10.w, 12.h),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        '优惠明细',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w700,
                          color: const Color(0xFF1F1F24),
                        ),
                      ),
                    ),
                    IconButton(
                      splashRadius: 18.r,
                      onPressed: () => Navigator.pop(context),
                      icon: Icon(
                        Icons.close,
                        size: 22.sp,
                        color: const Color(0xFF2F2F33),
                      ),
                    ),
                  ],
                ),
              ),
              Divider(
                height: 1,
                thickness: 1,
                color: const Color(0xFFF0F0F3),
              ),
              // 优惠内容
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.all(20.w),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 优惠规则列表
                      ..._buildDiscountRulesList(discountDetail),

                      // 分隔线
                      Padding(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        child: Divider(
                          height: 1,
                          thickness: 1,
                          color: const Color(0xFFF0F0F3),
                        ),
                      ),

                      // 优惠汇总
                      _buildDiscountSummary(order, discountDetail),
                    ],
                  ),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  /// 构建优惠规则列表
  List<Widget> _buildDiscountRulesList(Map<dynamic, dynamic> discountDetail) {
    final List<Widget> widgets = [];

    // 优先使用 discount_steps（详细计算步骤）
    final discountSteps = discountDetail['discount_steps'];
    if (discountSteps != null &&
        discountSteps is List &&
        discountSteps.isNotEmpty) {
      for (int i = 0; i < discountSteps.length; i++) {
        final step = discountSteps[i];
        if (step is Map) {
          widgets.add(_buildDiscountStepItem(step));
          if (i < discountSteps.length - 1) {
            widgets.add(SizedBox(height: 12.h));
          }
        }
      }
    } else {
      // 后备方案：使用分类金额字段
      // 用餐前结账优惠
      final paymentDiscount = discountDetail['payment_full_discount'];
      if (paymentDiscount != null &&
          paymentDiscount is num &&
          paymentDiscount > 0) {
        widgets.add(_buildSimpleDiscountItem(
          '用餐前结账优惠',
          '用餐前结账98折',
          paymentDiscount.toDouble(),
        ));
      }

      // 会员折扣
      final memberAmount = discountDetail['member_discount_amount'];
      if (memberAmount != null && memberAmount is num && memberAmount > 0) {
        if (widgets.isNotEmpty) widgets.add(SizedBox(height: 12.h));
        widgets.add(_buildSimpleDiscountItem(
          '会员折扣',
          '会员专享优惠',
          memberAmount.toDouble(),
        ));
      }

      // 满减优惠
      final fullReduction = discountDetail['full_reduction_amount'];
      if (fullReduction != null && fullReduction is num && fullReduction > 0) {
        if (widgets.isNotEmpty) widgets.add(SizedBox(height: 12.h));
        widgets.add(_buildSimpleDiscountItem(
          '满减优惠',
          '满减活动',
          fullReduction.toDouble(),
        ));
      }

      // 活动优惠
      final activityDiscount = discountDetail['activity_discount'];
      if (activityDiscount != null &&
          activityDiscount is num &&
          activityDiscount > 0) {
        if (widgets.isNotEmpty) widgets.add(SizedBox(height: 12.h));
        widgets.add(_buildSimpleDiscountItem(
          '活动优惠',
          '促销活动',
          activityDiscount.toDouble(),
        ));
      }
    }

    // 会员额外权益（消费即赠）
    final gifts = discountDetail['gifts'];
    if (gifts != null && gifts is List && gifts.isNotEmpty) {
      if (widgets.isNotEmpty) widgets.add(SizedBox(height: 12.h));
      widgets.add(_buildMemberGiftsItem(gifts));
    }

    if (widgets.isEmpty) {
      widgets.add(
        Center(
          child: Text(
            '暂无优惠明细',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[500],
            ),
          ),
        ),
      );
    }

    return widgets;
  }

  /// 构建单个优惠步骤项（使用 discount_steps 数据）
  Widget _buildDiscountStepItem(Map<dynamic, dynamic> step) {
    final stepNum = step['step'] ?? 1;
    final ruleName = step['rule_name'] ?? '优惠规则';
    final description = step['description'] ?? '';
    final savingsAmount = step['savings_amount'] ?? 0;

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F0),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: const Color(0xFFFFE0D0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28.w,
            height: 28.w,
            decoration: const BoxDecoration(
              color: Color(0xFFFF6B35),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$stepNum',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ruleName.toString(),
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                if (description.toString().isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    description.toString(),
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (savingsAmount is num && savingsAmount > 0)
            Text(
              '-¥${savingsAmount.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFF6B35),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建单个优惠规则项
  Widget _buildDiscountRuleItem(Map<dynamic, dynamic> rule, int index) {
    final ruleName = rule['rule_name'] ?? rule['name'] ?? '优惠规则$index';
    final ruleType = rule['rule_type'] ?? '';
    final savingsAmount =
        rule['savings_amount'] ?? rule['discount_amount'] ?? 0;
    final description =
        rule['description'] ?? _getRuleTypeDescription(ruleType);

    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F0),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: const Color(0xFFFFE0D0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: 28.w,
            height: 28.w,
            decoration: const BoxDecoration(
              color: Color(0xFFFF6B35),
              shape: BoxShape.circle,
            ),
            child: Center(
              child: Text(
                '$index',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 12.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  ruleName.toString(),
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                if (description.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    description.toString(),
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (savingsAmount is num && savingsAmount > 0)
            Text(
              '-¥${savingsAmount.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFF6B35),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建简单的优惠项（用于非applied_rules格式）
  Widget _buildSimpleDiscountItem(
      String title, String description, double savings) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF5F0),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: const Color(0xFFFFE0D0)),
      ),
      child: Row(
        children: [
          Icon(
            Icons.local_offer,
            color: const Color(0xFFFF6B35),
            size: 20.sp,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 2.h),
                Text(
                  description,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          if (savings > 0)
            Text(
              '-¥${savings.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFF6B35),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建会员额外权益项（消费即赠）
  Widget _buildMemberGiftsItem(List<dynamic> gifts) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF0E8),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: const Color(0xFFFFD4C0)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(6.w),
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35).withOpacity(0.15),
              borderRadius: BorderRadius.circular(6.r),
            ),
            child: Icon(
              Icons.card_giftcard,
              color: const Color(0xFFFF6B35),
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '会员额外权益',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 6.h),
                Wrap(
                  spacing: 8.w,
                  runSpacing: 6.h,
                  children: gifts.map((gift) {
                    return Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: const Color(0xFFFF6B35).withOpacity(0.3),
                        ),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.redeem,
                            size: 14.sp,
                            color: const Color(0xFFFF6B35),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            gift.toString(),
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: const Color(0xFFFF6B35),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 获取规则类型描述
  String _getRuleTypeDescription(String ruleType) {
    switch (ruleType) {
      case 'percentage':
        return '百分比折扣';
      case 'fixed_amount':
        return '固定金额优惠';
      case 'full_reduction':
        return '满减优惠';
      case 'buy_get':
        return '买赠活动';
      case 'free_gift':
        return '免费赠品';
      default:
        return '';
    }
  }

  /// 构建优惠汇总
  Widget _buildDiscountSummary(
      Map<String, dynamic> order, Map<dynamic, dynamic> discountDetail) {
    final originalAmount =
        discountDetail['original_amount'] ?? order['total_amount'] ?? 0;
    final finalAmount = order['final_amount'] ??
        discountDetail['final_amount'] ??
        order['total_amount'] ??
        0;
    final totalSavings = _getTotalSavings(order);

    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '商品原价',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
            Text(
              '¥${(originalAmount is num ? originalAmount : 0).toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '优惠总额',
              style: TextStyle(
                fontSize: 14.sp,
                color: const Color(0xFFFF6B35),
              ),
            ),
            Text(
              '-¥${totalSavings.toStringAsFixed(2)}',
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFF6B35),
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Container(
          padding: EdgeInsets.symmetric(vertical: 12.h),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Padding(
                padding: EdgeInsets.only(left: 12.w),
                child: Text(
                  '应付金额',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              Padding(
                padding: EdgeInsets.only(right: 12.w),
                child: Text(
                  '¥${(finalAmount is num ? finalAmount : 0).toStringAsFixed(2)}',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF6B35),
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 格式化退款菜品显示（带数量限制）
  String _formatRefundDishes(List<dynamic> dishes, {int maxDisplay = 2}) {
    if (dishes.isEmpty) return '';
    final totalCount = dishes.length;
    final displayDishes = dishes.take(maxDisplay).map((dish) {
      final name = dish['dish_name'] ?? dish['name'] ?? '未知菜品';
      final quantity = dish['quantity'] ?? 1;
      return '$name x$quantity';
    }).join('、');

    if (totalCount > maxDisplay) {
      return '$displayDishes 等${totalCount}件';
    }
    return displayDishes;
  }

  /// 构建退款菜品两行显示块
  Widget _buildRefundDishesBlock(List<dynamic> dishes) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '退款菜品',
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.orange[700],
            ),
          ),
          SizedBox(height: 4.h),
          Text(
            _formatRefundDishes(dishes),
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.orange[900],
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// 解析图片URL（处理可能是JSON数组格式的情况）
  String? _parseImageUrl(dynamic imageUrl) {
    if (imageUrl == null) return null;
    if (imageUrl is String) {
      // 检查是否是JSON数组格式 ["url"]
      if (imageUrl.startsWith('[') && imageUrl.endsWith(']')) {
        try {
          final parsed = imageUrl.substring(1, imageUrl.length - 1);
          // 移除引号
          return parsed.replaceAll('"', '').trim();
        } catch (e) {
          return null;
        }
      }
      return imageUrl.isNotEmpty ? imageUrl : null;
    }
    if (imageUrl is List && imageUrl.isNotEmpty) {
      return imageUrl.first?.toString();
    }
    return null;
  }

  /// 构建退款详情行（用于退款信息卡片内）
  Widget _buildRefundDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 70.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 13.sp,
                color: Colors.orange[700],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 13.sp,
                color: Colors.orange[900],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 获取指定标签的徽标数量
  int _getBadgeCountForTab(int index) {
    switch (index) {
      case 0: // 全部：显示当前时间范围内的待处理总数
        return (_statistics['pending'] ?? 0) +
            (_statistics['dine_in_pending'] ?? 0) +
            (_statistics['verifying'] ?? 0) +
            (_statistics['paid'] ?? 0) +
            (_statistics['refund'] ?? 0);
      case 1:
        return _statistics['dine_in_pending'] ?? 0; // 堂食未核销
      case 2:
        return _statistics['pending'] ?? 0; // 待确认
      case 4:
        return _statistics['verifying'] ?? 0; // 未支付（需发账单）
      case 5:
        return _statistics['paid'] ?? 0; // 已支付（需完成）
      case 8:
        return _statistics['refund'] ?? 0; // 退款
      case 9:
        return _statistics['merchant_created'] ?? 0; // 商家创建
      default:
        return 0;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        centerTitle: false,
        title: Text(
          '订单管理',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        actions: [
          // 待处理徽标按钮（全局跨时间统计，点击跳转待处理页面）
          Center(
            child: GestureDetector(
              onTap: () => Get.toNamed(AppRoutes.pendingOrders)
                  ?.then((_) => _loadOrders()),
              child: Container(
                margin: const EdgeInsets.symmetric(horizontal: 4),
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _globalPendingCount > 0
                      ? const Color(0xFFFF3B30).withOpacity(0.1)
                      : const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(14),
                  border: Border.all(
                    color: _globalPendingCount > 0
                        ? const Color(0xFFFF3B30).withOpacity(0.5)
                        : Colors.grey.shade300,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (_globalPendingCount > 0) ...[
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(right: 4),
                        decoration: const BoxDecoration(
                          color: Color(0xFFFF3B30),
                          shape: BoxShape.circle,
                        ),
                      ),
                    ],
                    Text(
                      _globalPendingCount > 0
                          ? '待处理（$_globalPendingCount）'
                          : '待处理',
                      style: TextStyle(
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w500,
                        color: _globalPendingCount > 0
                            ? const Color(0xFFFF3B30)
                            : Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
          // 扫码按钮
          Padding(
            padding: const EdgeInsets.only(right: 12),
            child: Center(
              child: InkWell(
                onTap: () => Get.toNamed(AppRoutes.qrScanner)
                    ?.then((_) => _loadOrders()),
                borderRadius: BorderRadius.circular(8.r),
                child: Container(
                  padding: const EdgeInsets.all(7),
                  decoration: BoxDecoration(
                    color: const Color(0xFF2196F3).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(
                      color: const Color(0xFF2196F3).withOpacity(0.3),
                      width: 1,
                    ),
                  ),
                  child: Icon(
                    Icons.qr_code_scanner,
                    color: const Color(0xFF2196F3),
                    size: 20.sp,
                  ),
                ),
              ),
            ),
          ),
        ],
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(96), // 增加高度以容纳时间筛选UI
          child: Column(
            children: [
              // 时间筛选UI
              _buildDateFilterBar(),
              // 订单状态TabBar
              Align(
                alignment: Alignment.centerLeft,
                child: TabBar(
                  controller: _tabController,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  padding: EdgeInsets.zero,
                  labelPadding: EdgeInsets.symmetric(horizontal: 16.w),
                  labelColor: const Color(0xFFFF6B6B),
                  unselectedLabelColor: Colors.grey[600],
                  labelStyle: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  unselectedLabelStyle: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.normal,
                  ),
                  indicatorColor: const Color(0xFFFF6B6B),
                  indicatorWeight: 3,
                  tabs: _tabLabels.asMap().entries.map((entry) {
                    final index = entry.key;
                    final label = entry.value;
                    final badgeCount = _getBadgeCountForTab(index);
                    if (badgeCount > 0) {
                      return Tab(
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(
                                  right: badgeCount > 9 ? 22.w : 16.w),
                              child: Text(label),
                            ),
                            Positioned(
                              right: 0,
                              top: -2,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 4.w, vertical: 1.h),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                constraints: BoxConstraints(
                                  minWidth: 16.w,
                                  minHeight: 16.w,
                                ),
                                child: Text(
                                  badgeCount > 99 ? '99+' : '$badgeCount',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ],
                        ),
                      );
                    }
                    return Tab(text: label);
                  }).toList(),
                ),
              ),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: List.generate(
          _tabLabels.length,
          (index) => _buildOrderList(index),
        ),
      ),
    );
  }

  /// 构建时间筛选栏
  Widget _buildDateFilterBar() {
    return Container(
      height: 48.h,
      color: Colors.white,
      child: Row(
        children: [
          // 时间维度选择按钮
          ..._dateFilterOptions.map((option) {
            final isSelected = _selectedDateFilter == option['key'];
            return Padding(
              padding: EdgeInsets.only(left: 16.w),
              child: GestureDetector(
                onTap: () => _selectDateFilter(option['key']!),
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFF6B6B).withOpacity(0.1)
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFFF6B6B)
                          : Colors.grey[300]!,
                      width: 1,
                    ),
                  ),
                  child: option['key'] == 'pending_refunds' &&
                          (_statistics['refund'] ?? 0) > 0
                      ? Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              option['label']!,
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w500,
                                color: isSelected
                                    ? const Color(0xFFFF6B6B)
                                    : Colors.grey[700],
                              ),
                            ),
                            SizedBox(width: 4.w),
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 4.w, vertical: 1.h),
                              decoration: BoxDecoration(
                                color: Colors.red,
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              constraints: BoxConstraints(
                                minWidth: 16.w,
                                minHeight: 16.w,
                              ),
                              child: Text(
                                (_statistics['refund'] ?? 0) > 99
                                    ? '99+'
                                    : '${_statistics['refund'] ?? 0}',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                                textAlign: TextAlign.center,
                              ),
                            ),
                          ],
                        )
                      : Text(
                          option['label']!,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w500,
                            color: isSelected
                                ? const Color(0xFFFF6B6B)
                                : Colors.grey[700],
                          ),
                        ),
                ),
              ),
            );
          }).toList(),

          const Spacer(),

          // 日历按钮
          Padding(
            padding: EdgeInsets.only(right: 16.w),
            child: GestureDetector(
              onTap: _showDatePicker,
              child: Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: (_selectedDateFilter == 'custom')
                      ? const Color(0xFFFF6B6B).withOpacity(0.1)
                      : Colors.grey[100],
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(
                    color: (_selectedDateFilter == 'custom')
                        ? const Color(0xFFFF6B6B)
                        : Colors.grey[300]!,
                    width: 1,
                  ),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.calendar_today_outlined,
                      size: 16.sp,
                      color: (_selectedDateFilter == 'custom')
                          ? const Color(0xFFFF6B6B)
                          : Colors.grey[600],
                    ),
                    if (_selectedDateFilter == 'custom' &&
                        _selectedDate != null) ...[
                      SizedBox(width: 4.w),
                      Text(
                        DateFormat('MM/dd').format(_selectedDate!),
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w500,
                          color: const Color(0xFFFF6B6B),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 选择日期筛选
  void _selectDateFilter(String filterKey) {
    setState(() {
      _selectedDateFilter = filterKey;
      // 清除自定义日期
      _selectedDate = null;
    });
    _loadOrders(); // 重新加载订单
  }

  /// 显示日期选择器底部弹窗
  Future<void> _showDatePicker() async {
    DateTime tempSelectedDate = _selectedDate ?? DateTime.now();

    await showModalBottomSheet<DateTime>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter bottomSheetSetState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.6,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              ),
              child: Column(
                children: [
                  // 顶部标题栏
                  Container(
                    height: 60.h,
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    decoration: BoxDecoration(
                      border: Border(
                        bottom: BorderSide(color: Colors.grey[200]!, width: 1),
                      ),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: Text(
                            '取消',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                        ),
                        Text(
                          '选择日期',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const SizedBox(width: 48), // 占位保持居中
                      ],
                    ),
                  ),

                  // 日历主体
                  Expanded(
                    child: Theme(
                      data: Theme.of(context).copyWith(
                        colorScheme: const ColorScheme.light(
                          primary: Color(0xFFFF6B6B),
                          onPrimary: Colors.white,
                          surface: Colors.white,
                          onSurface: Colors.black,
                        ),
                      ),
                      child: CalendarDatePicker(
                        initialDate: tempSelectedDate,
                        firstDate:
                            DateTime.now().subtract(const Duration(days: 365)),
                        lastDate: DateTime.now(),
                        onDateChanged: (DateTime date) {
                          bottomSheetSetState(() {
                            tempSelectedDate = date;
                          });
                        },
                      ),
                    ),
                  ),

                  // 底部确认按钮
                  Container(
                    width: double.infinity,
                    padding: EdgeInsets.all(16.w),
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        setState(() {
                          _selectedDateFilter = 'custom';
                          _selectedDate = tempSelectedDate;
                        });
                        _loadOrders(); // 重新加载订单
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF1976D2),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                      ),
                      child: Text(
                        '确定',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  Widget _buildOrderList(int tabIndex) {
    // 显示加载状态
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final orders = _getOrdersByStatus(tabIndex);

    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 64.sp,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16.h),
            Text(
              '暂无订单',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(12.w),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index];
        return _buildOrderCard(order);
      },
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final orderStatus = order['status'] ?? 'pending';
    final _finalAmt = (order['final_amount'] ?? 0.0).toDouble();
    final _paidAmt = (order['paid_amount'] ?? 0.0).toDouble();
    final _isPaidFull = orderStatus == 'verifying' &&
        _finalAmt > 0 &&
        (_finalAmt - _paidAmt) <= 0.01;
    final statusInfo = _isPaidFull
        ? {'text': '已支付', 'color': const Color(0xFF4CAF50)}
        : _getStatusInfo(orderStatus);
    if (order['is_merchant_created'] == true && orderStatus == 'paid') {
      statusInfo['text'] = '用户已支付';
      statusInfo['color'] = const Color(0xFF4CAF50);
    }

    return GestureDetector(
      onTap: () => _viewOrderDetail(order),
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 顶部：订单编号和状态
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Row(
                      children: [
                        Flexible(
                          child: Text(
                            order['order_id'] ?? '未知订单',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                            overflow: TextOverflow.ellipsis,
                            maxLines: 1,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        // 订单类型标签
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: (order['order_type'] == 'immediate'
                                    ? const Color(0xFF4CAF50)
                                    : const Color(0xFFFF9800))
                                .withOpacity(0.15),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Text(
                            order['order_type_display'] ??
                                (order['order_type'] == 'immediate'
                                    ? '立即就餐'
                                    : '预约'),
                            // '立即就餐',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: order['order_type'] == 'immediate'
                                  ? const Color(0xFF4CAF50)
                                  : const Color(0xFFFF9800),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 退款标记
                      if (order['has_pending_refund'] == true) ...[
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFE91E63).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.currency_exchange,
                                size: 12.sp,
                                color: const Color(0xFFE91E63),
                              ),
                              SizedBox(width: 4.w),
                              Text(
                                '退款申请',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: const Color(0xFFE91E63),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 6.w),
                      ],
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: statusInfo['color'].withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Text(
                          statusInfo['text'],
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: statusInfo['color'],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      // 在已确认状态旁边显示更多按钮
                      // if (order['status'] == 'confirmed' ||
                      //     order['status'] == 'arrived') ...[
                      SizedBox(width: 6.w),
                      GestureDetector(
                        onTap: () => _showMoreOptionsBottomSheet(order),
                        child: Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.more_horiz,
                            size: 16.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                      // ],
                    ],
                  ),
                ],
              ),
            ),

            // 订单信息
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 顾客信息（姓名+尾号+电话图标）
                  Row(
                    children: [
                      Icon(Icons.person_outline,
                          size: 20.sp, color: Colors.grey[600]),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          // '${order['customer_name'] ?? '匿名用户'} (尾号 ${(order['customer_phone'] ?? '').length >= 4 ? (order['customer_phone'] ?? '').substring((order['customer_phone'] ?? '').length - 4) : '****'})',
                          '${order['customer_name'] ?? '匿名用户'}',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      GestureDetector(
                        onTap: () =>
                            _makePhoneCall(order['customer_phone'] ?? ''),
                        child: Container(
                          padding: EdgeInsets.all(6.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4CAF50).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.phone_outlined,
                            size: 20.sp,
                            color: const Color(0xFF4CAF50),
                          ),
                        ),
                      ),
                    ],
                  ),

                  SizedBox(height: 8.h),

                  // 时间 + 用餐人数（合并为一行）
                  Row(
                    children: [
                      Icon(Icons.access_time,
                          size: 16.sp, color: Colors.grey[500]),
                      SizedBox(width: 4.w),
                      Text(
                        '${order['booking_date'] ?? ''} ${order['booking_time'] ?? ''}',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                      Container(
                        margin: EdgeInsets.symmetric(horizontal: 8.w),
                        width: 1,
                        height: 12.h,
                        color: Colors.grey[300],
                      ),
                      Icon(Icons.people_outline,
                          size: 16.sp, color: Colors.grey[500]),
                      SizedBox(width: 4.w),
                      Text(
                        '${order['guest_count'] ?? 0}人',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),

                  // 退款菜品提示（有退款申请时显示）
                  if (order['has_pending_refund'] == true &&
                      order['pending_refund'] != null) ...[
                    if (order['pending_refund']['refund_dishes'] != null &&
                        (order['pending_refund']['refund_dishes'] as List)
                            .isNotEmpty) ...[
                      SizedBox(height: 6.h),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 8.w, vertical: 4.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFE91E63).withOpacity(0.06),
                          borderRadius: BorderRadius.circular(6.r),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(Icons.currency_exchange,
                                size: 14.sp, color: const Color(0xFFE91E63)),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Text(
                                '退款：${_formatRefundDishes(order['pending_refund']['refund_dishes'])}',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: const Color(0xFFE91E63),
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ],

                  // 菜品预览（紧凑文本列表 + 展开/折叠）
                  if (order['dishes'] != null &&
                      (order['dishes'] as List).isNotEmpty) ...[
                    SizedBox(height: 10.h),
                    _buildCompactDishList(order),
                  ],

                  // 财务信息显示（待支付和已支付状态显示）
                  if (order['status'] == 'verifying' ||
                      order['status'] == 'paid') ...[
                    SizedBox(height: 12.h),
                    _buildFinancialInfo(order),
                  ],

                  // 备注（如果有）
                  if ((order['note'] ?? '').toString().isNotEmpty) ...[
                    SizedBox(height: 12.h),
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(Icons.note_outlined,
                              size: 16.sp, color: Colors.orange[700]),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Text(
                              order['note'] ?? '',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.orange[900],
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],

                  // 备注指示器（如果有）
                  if ((order['user_remark'] ?? '').toString().isNotEmpty ||
                      (order['merchant_remark'] ?? '')
                          .toString()
                          .isNotEmpty) ...[
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        if ((order['user_remark'] ?? '').toString().isNotEmpty)
                          GestureDetector(
                            onTap: () => _viewOrderDetailWithUserRemark(order),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.w, vertical: 4.h),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(
                                    color: Colors.red[200]!, width: 0.5),
                              ),
                              child: Text(
                                '有用户备注!',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.red[700],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                        if ((order['user_remark'] ?? '')
                                .toString()
                                .isNotEmpty &&
                            (order['merchant_remark'] ?? '')
                                .toString()
                                .isNotEmpty)
                          SizedBox(width: 8.w),
                        if ((order['merchant_remark'] ?? '')
                            .toString()
                            .isNotEmpty)
                          GestureDetector(
                            onTap: () => _showMerchantRemarkBottomSheet(order),
                            child: Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.w, vertical: 4.h),
                              decoration: BoxDecoration(
                                color: Colors.red[50],
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(
                                    color: Colors.red[200]!, width: 0.5),
                              ),
                              child: Text(
                                '有商家备注!',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.red[700],
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ],
              ),
            ),

            // 分割线
            Divider(height: 1, thickness: 0.5, color: Colors.grey[200]),

            // 操作按钮
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
              child: Wrap(
                alignment: WrapAlignment.end,
                spacing: 8.w,
                runSpacing: 8.h,
                children: [
                  if (order['is_merchant_created'] == true &&
                      order['status'] == 'paid' &&
                      PermissionHelper.canConfirmOrder()) ...[
                    StatefulBuilder(
                      builder: (context, setState) {
                        return _buildActionButton(order);
                      },
                    ),
                  ],

                  // 已确认状态显示加菜和到店按钮（需要订单管理权限）
                  if (order['is_merchant_created'] != true &&
                      order['status'] == 'confirmed' &&
                      PermissionHelper.canConfirmOrder()) ...[
                    OutlinedButton.icon(
                      onPressed: () =>
                          _addDishes(order['id'], order['order_id']),
                      label: Text(
                        '加菜',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFF2196F3),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF2196F3)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () async => await _arriveOrder(
                        order['id'],
                        order['order_id'],
                        order,
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2196F3),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.w, vertical: 8.h),
                        elevation: 0,
                      ),
                      child: Text(
                        '到店',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],

                  // 已支付状态显示加菜和完成按钮（需要订单管理权限）
                  if (order['is_merchant_created'] != true &&
                      order['status'] == 'paid' &&
                      PermissionHelper.canConfirmOrder()) ...[
                    OutlinedButton.icon(
                      onPressed: () =>
                          _addDishes(order['id'], order['order_id']),
                      // icon: Icon(
                      //   Icons.add_circle_outline,
                      //   size: 18.sp,
                      //   color: const Color(0xFF2196F3),
                      // ),
                      label: Text(
                        '加菜',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFF2196F3),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF2196F3)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                      ),
                    ),
                    // 智能显示按钮：优先检查是否已结清 - 强制状态更新
                    StatefulBuilder(
                      builder: (context, setState) {
                        return _buildActionButton(order);
                      },
                    ),
                  ],

                  // 堂食未核销状态显示核销按钮（需要订单管理权限）
                  if (order['status'] == 'dine_in_pending' &&
                      PermissionHelper.canConfirmOrder()) ...[
                    ElevatedButton.icon(
                      onPressed: () => _handleDineInVerify(),
                      icon: Icon(
                        Icons.how_to_reg,
                        size: 18.sp,
                        color: Colors.white,
                      ),
                      label: Text(
                        '核销',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF43A047),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.w, vertical: 8.h),
                        elevation: 0,
                      ),
                    ),
                  ],

                  // 待支付状态（verifying）：显示加菜和发送账单按钮
                  if (order['is_merchant_created'] != true &&
                      order['status'] == 'verifying' &&
                      PermissionHelper.canConfirmOrder()) ...[
                    OutlinedButton.icon(
                      onPressed: () =>
                          _addDishes(order['id'], order['order_id']),
                      // icon: Icon(
                      //   Icons.add_circle_outline,
                      //   size: 18.sp,
                      //   color: const Color(0xFF2196F3),
                      // ),
                      label: Text(
                        '加菜',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFF2196F3),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFF2196F3)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                      ),
                    ),
                    OutlinedButton(
                      onPressed: () => _adjustBillAmount(order),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFFF6B35)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                      ),
                      child: Text(
                        '修改账单',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                    ),
                    ElevatedButton.icon(
                      onPressed: () => _resendBillNotification(order),
                      // icon: const Icon(Icons.send, size: 18),
                      label: Text(
                        '发送账单',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                        ),
                      ),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                        elevation: 0,
                      ),
                    ),
                  ],

                  // 待确认状态显示操作按钮（需要订单管理权限）
                  if (order['status'] == 'pending' &&
                      PermissionHelper.canConfirmOrder()) ...[
                    OutlinedButton(
                      onPressed: () =>
                          _rejectOrder(order['id'], order['order_id']),
                      style: OutlinedButton.styleFrom(
                        side: const BorderSide(color: Color(0xFFFF5252)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.w, vertical: 8.h),
                      ),
                      child: Text(
                        '拒绝',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF5252),
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () =>
                          _confirmOrder(order['id'], order['order_id']),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4CAF50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.w, vertical: 8.h),
                        elevation: 0,
                      ),
                      child: Text(
                        '确认',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],

                  // 退款审核按钮（有退款申请时显示）
                  if (order['has_pending_refund'] == true &&
                      PermissionHelper.canConfirmOrder()) ...[
                    // 联系用户按钮
                    GestureDetector(
                      onTap: () => _makeRefundPhoneCall(
                        order['id'] as int,
                        order['customer_phone'] ?? '',
                      ),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                        decoration: BoxDecoration(
                          color:
                              _calledRefundOrders.contains(order['id'] as int)
                                  ? const Color(0xFF4CAF50).withOpacity(0.1)
                                  : Colors.orange[50],
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(
                            color:
                                _calledRefundOrders.contains(order['id'] as int)
                                    ? const Color(0xFF4CAF50)
                                    : Colors.orange[400]!,
                            width: 1,
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              _calledRefundOrders.contains(order['id'] as int)
                                  ? Icons.phone_in_talk
                                  : Icons.phone_outlined,
                              size: 16.sp,
                              color: _calledRefundOrders
                                      .contains(order['id'] as int)
                                  ? const Color(0xFF4CAF50)
                                  : Colors.orange[700],
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              _calledRefundOrders.contains(order['id'] as int)
                                  ? '已联系'
                                  : '联系用户',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: _calledRefundOrders
                                        .contains(order['id'] as int)
                                    ? const Color(0xFF4CAF50)
                                    : Colors.orange[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    // 拒绝退款（拨打电话后才可点击）
                    Tooltip(
                      message: _calledRefundOrders.contains(order['id'] as int)
                          ? ''
                          : '请先联系用户确认后再拒绝',
                      child: OutlinedButton(
                        onPressed:
                            _calledRefundOrders.contains(order['id'] as int)
                                ? () => _rejectRefund(order)
                                : null,
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(
                            color:
                                _calledRefundOrders.contains(order['id'] as int)
                                    ? const Color(0xFFFF5252)
                                    : Colors.grey[300]!,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          padding: EdgeInsets.symmetric(
                              horizontal: 12.w, vertical: 8.h),
                          backgroundColor:
                              _calledRefundOrders.contains(order['id'] as int)
                                  ? null
                                  : Colors.grey[100],
                        ),
                        child: Text(
                          '拒绝退款',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color:
                                _calledRefundOrders.contains(order['id'] as int)
                                    ? const Color(0xFFFF5252)
                                    : Colors.grey[400],
                          ),
                        ),
                      ),
                    ),
                    ElevatedButton(
                      onPressed: () => _approveRefund(order),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4CAF50),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                        elevation: 0,
                      ),
                      child: Text(
                        '同意退款',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ],

                  // 无订单管理权限提示（只有在订单需要操作时显示）
                  if (!PermissionHelper.canConfirmOrder() &&
                      ['pending', 'confirmed', 'verifying', 'paid']
                          .contains(order['status'])) ...[
                    SizedBox(width: 8.w),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(8.r),
                        border:
                            Border.all(color: Colors.orange[200]!, width: 1),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.info_outline,
                            size: 16.sp,
                            color: Colors.orange[700],
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            '无操作权限',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.orange[700],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建订单操作按钮（就餐中状态）
  Widget _buildActionButton(Map<String, dynamic> order) {
    // 计算是否已结清
    final finalAmount = (order['final_amount'] ?? 0.0).toDouble();
    final paidAmount = (order['paid_amount'] ?? 0.0).toDouble();
    final balance = finalAmount - paidAmount;
    final isPaidFull = balance <= 0.01; // 考虑浮点数精度

    // 调试输出
    print('🔍 [订单按钮] ${order['order_id']} - 金额计算:');
    print('   final_amount: ${order['final_amount']} -> $finalAmount');
    print('   paid_amount: ${order['paid_amount']} -> $paidAmount');
    print('   balance: $balance');
    print('   isPaidFull: $isPaidFull');
    print('   action_button: ${order['action_button']}');
    print('   status: ${order['status']}');

    // 如果已结清，显示完成按钮
    if (isPaidFull) {
      print('✅ [订单按钮] 显示完成按钮 - 订单已结清');
      return ElevatedButton(
        key: ValueKey(
            'complete_${order['order_id']}_${order['final_amount']}_${order['paid_amount']}'),
        onPressed: () => _completeOrder(order['id'], order['order_id'], order),
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF4CAF50), // 绿色表示完成
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(8.r),
          ),
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
          elevation: 0,
        ),
        child: Text(
          '完成',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.white,
          ),
        ),
      );
    }

    // 未结清，根据后端action_button或默认显示发送账单
    final actionButton = order['action_button'];
    final isComplete =
        actionButton != null && actionButton['type'] == 'complete';

    print('❌ [订单按钮] 显示发送账单按钮 - 订单未结清');
    return ElevatedButton(
      key: ValueKey(
          'action_${order['order_id']}_${order['final_amount']}_${order['paid_amount']}_${actionButton?.toString()}'),
      onPressed: () {
        if (isComplete) {
          _completeOrder(order['id'], order['order_id'], order);
        } else {
          _sendBill(order['id'], order['order_id']);
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor: isComplete
            ? const Color(0xFF4CAF50) // 完成：绿色
            : const Color(0xFFFF6B35), // 发送账单：橙色
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(8.r),
        ),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        elevation: 0,
      ),
      child: Text(
        // 动态显示按钮文字
        actionButton != null && actionButton['text'] != null
            ? actionButton['text']
            : '发送账单',
        style: TextStyle(
          fontSize: 14.sp,
          color: Colors.white,
        ),
      ),
    );
  }

  /// 修改桌号
  void _modifyTableNumber(Map<String, dynamic> order) {
    final TextEditingController controller = TextEditingController(
      text: order['table_number']?.toString() ?? '',
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24.r),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Color(0xFFFAFAFA)],
            ),
            borderRadius: BorderRadius.circular(24.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部图标和标题
              Container(
                width: 80.w,
                height: 80.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF2196F3).withOpacity(0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.table_restaurant_rounded,
                  size: 36.sp,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 24.h),

              Text(
                '修改桌号',
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                  letterSpacing: 0.5,
                ),
              ),
              SizedBox(height: 8.h),

              // 订单信息卡片
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.blue[50]!,
                      Colors.blue[100]!.withOpacity(0.3),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: Colors.blue[200]!, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.receipt_long_rounded,
                      size: 18.sp,
                      color: Colors.blue[700],
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '订单：${order['order_id'] ?? ''}',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.blue[800],
                        fontWeight: FontWeight.w600,
                        fontFamily: 'monospace',
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 28.h),

              // 输入框
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: Colors.grey[200]!, width: 1),
                ),
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  decoration: InputDecoration(
                    labelText: '桌号',
                    labelStyle: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                    ),
                    hintText: '请输入新的桌号',
                    hintStyle: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 16.sp,
                    ),
                    prefixIcon: Container(
                      margin: EdgeInsets.all(12.w),
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: Colors.blue[100],
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Icon(
                        Icons.table_restaurant_outlined,
                        size: 20.sp,
                        color: Colors.blue[700],
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide(
                        color: const Color(0xFF2196F3),
                        width: 2,
                      ),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 20.w,
                      vertical: 16.h,
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
              ),
              SizedBox(height: 32.h),

              // 按钮组
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 50.h,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.r),
                        border:
                            Border.all(color: Colors.grey[300]!, width: 1.5),
                      ),
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Container(
                      height: 50.h,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                        ),
                        borderRadius: BorderRadius.circular(16.r),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2196F3).withOpacity(0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () async {
                          final newTableNumber = controller.text.trim();
                          if (newTableNumber.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('请输入桌号'),
                                backgroundColor: Colors.orange,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                            );
                            return;
                          }

                          Navigator.pop(context);

                          // 调用修改桌号API
                          try {
                            final success = await _updateOrderInfo(
                                order['id'],
                                'table_number',
                                {'table_number': newTableNumber});

                            if (success) {
                              setState(() {
                                order['table_number'] = newTableNumber;
                                order['seat_name'] = newTableNumber;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('桌号已修改为：$newTableNumber'),
                                  backgroundColor: Colors.green,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('修改失败：$e'),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                        ),
                        child: Text(
                          '确定修改',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 修改就餐人数
  void _modifyGuestCount(Map<String, dynamic> order) {
    final TextEditingController controller = TextEditingController(
      text: order['guest_count']?.toString() ?? '',
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24.r),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Color(0xFFFAFAFA)],
            ),
            borderRadius: BorderRadius.circular(24.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部图标和标题
              Container(
                width: 80.w,
                height: 80.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF4CAF50), Color(0xFF388E3C)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF4CAF50).withOpacity(0.3),
                      blurRadius: 15,
                      offset: const Offset(0, 5),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.group_rounded,
                  size: 36.sp,
                  color: Colors.white,
                ),
              ),
              SizedBox(height: 24.h),

              Text(
                '修改就餐人数',
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.w700,
                  color: Colors.black87,
                  letterSpacing: 0.5,
                ),
              ),
              SizedBox(height: 8.h),

              // 订单信息卡片
              Container(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.green[50]!,
                      Colors.green[100]!.withOpacity(0.3),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: Colors.green[200]!, width: 1),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.receipt_long_rounded,
                      size: 18.sp,
                      color: Colors.green[700],
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '订单：${order['order_id'] ?? ''}',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.green[800],
                        fontWeight: FontWeight.w600,
                        fontFamily: 'monospace',
                        letterSpacing: 0.5,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 28.h),

              // 输入框
              Container(
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(16.r),
                  border: Border.all(color: Colors.grey[200]!, width: 1),
                ),
                child: TextField(
                  controller: controller,
                  keyboardType: TextInputType.number,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  decoration: InputDecoration(
                    labelText: '就餐人数',
                    labelStyle: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w500,
                    ),
                    hintText: '请输入就餐人数',
                    hintStyle: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 16.sp,
                    ),
                    prefixIcon: Container(
                      margin: EdgeInsets.all(12.w),
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: Colors.green[100],
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Icon(
                        Icons.group_outlined,
                        size: 20.sp,
                        color: Colors.green[700],
                      ),
                    ),
                    suffixIcon: Padding(
                      padding: EdgeInsets.only(right: 16.w),
                      child: Center(
                        widthFactor: 1,
                        child: Text(
                          '人',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.green[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide.none,
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      borderSide: BorderSide(
                        color: const Color(0xFF4CAF50),
                        width: 2,
                      ),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 20.w,
                      vertical: 16.h,
                    ),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                ),
              ),
              SizedBox(height: 32.h),

              // 按钮组
              Row(
                children: [
                  Expanded(
                    child: Container(
                      height: 50.h,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.r),
                        border:
                            Border.all(color: Colors.grey[300]!, width: 1.5),
                      ),
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: Container(
                      height: 50.h,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFF4CAF50), Color(0xFF388E3C)],
                        ),
                        borderRadius: BorderRadius.circular(16.r),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF4CAF50).withOpacity(0.4),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () async {
                          final newPartySize = controller.text.trim();
                          if (newPartySize.isEmpty) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('请输入就餐人数'),
                                backgroundColor: Colors.orange,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                            );
                            return;
                          }

                          final partySizeInt = int.tryParse(newPartySize);
                          if (partySizeInt == null || partySizeInt <= 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: const Text('请输入有效的人数'),
                                backgroundColor: Colors.orange,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                            );
                            return;
                          }

                          Navigator.pop(context);

                          // 调用修改就餐人数API
                          try {
                            final success = await _updateOrderInfo(order['id'],
                                'party_size', {'party_size': partySizeInt});

                            if (success) {
                              setState(() {
                                order['party_size'] = partySizeInt;
                                order['guest_count'] = partySizeInt;
                              });
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('就餐人数已修改为：${partySizeInt}人'),
                                  backgroundColor: Colors.green,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                              );
                            }
                          } catch (e) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('修改失败：$e'),
                                backgroundColor: Colors.red,
                                behavior: SnackBarBehavior.floating,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                            );
                          }
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          elevation: 0,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                        ),
                        child: Text(
                          '确定修改',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 修改菜品（进入编辑模式）
  Future<void> _modifyDishes(Map<String, dynamic> order) async {
    final dishes = (order['dishes'] as List?)?.map((dish) {
          return {
            'dish_id': dish['dish_id'],
            'dish_name': dish['dish_name'],
            'price': dish['price'],
            'quantity': dish['quantity'],
            'image_url': dish['image_url'],
          };
        }).toList() ??
        [];

    if (dishes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('订单没有菜品信息'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
        ),
      );
      return;
    }

    // 确保 order 包含 restaurant_id
    final orderWithRestaurantId = Map<String, dynamic>.from(order);
    orderWithRestaurantId['restaurant_id'] = _restaurantId;

    final result = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => OrderEditDishesPage(
          order: orderWithRestaurantId,
          dishes: dishes,
        ),
      ),
    );

    if (result != null && mounted) {
      final replacements = result['replacements'] as List<Map<String, dynamic>>;
      final reason = result['reason'] as String;

      try {
        final success = await _updateOrderDishes(
          order['id'],
          replacements,
          reason,
        );

        if (success) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: const Text('换菜成功'),
              backgroundColor: Colors.green,
              behavior: SnackBarBehavior.floating,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12.r),
              ),
            ),
          );
          await _loadOrders();
        }
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('换菜失败: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
          ),
        );
      }
    }
  }

  /// 更新订单菜品API调用（换菜）
  Future<bool> _updateOrderDishes(
    int reservationId,
    List<Map<String, dynamic>> replacements,
    String reason,
  ) async {
    try {
      print('📤 换菜请求: replacements=$replacements, reason=$reason');

      final response = await _apiService.post(
        '/merchant/reservations/update-dishes/',
        data: {
          'reservation_id': reservationId,
          'replacements': replacements,
          'reason': reason,
        },
      );

      print('📥 换菜响应: ${response.data}');

      if (response.data['success'] == true) {
        print('✅ 换菜成功');
        return true;
      } else {
        final message = response.data['message'] ?? '换菜失败';
        throw Exception(message);
      }
    } catch (e) {
      print('❌ 换菜失败: $e');
      throw Exception('网络请求失败: $e');
    }
  }

  Widget _buildFeatureItem(IconData icon, String text, Color color) {
    return Padding(
      padding: EdgeInsets.symmetric(vertical: 4.h),
      child: Row(
        children: [
          Icon(icon, size: 16.sp, color: color),
          SizedBox(width: 8.w),
          Text(
            text,
            style: TextStyle(
              fontSize: 14.sp,
              color: color,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  /// 取消订单
  void _cancelOrder(Map<String, dynamic> order) {
    final status = (order['status'] ?? '').toString();
    if (status != 'pending' && status != 'confirmed') {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('该状态暂不允许取消'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
        ),
      );
      return;
    }

    String? selectedReason;
    String? selectedCategory;
    final customReasonController = TextEditingController();

    // 取消原因分类及选项
    final Map<String, List<String>> cancelReasons = {
      '商家原因': [
        '菜品售罄',
        '后厨异常，无法制作',
        '店铺临时停业',
        '接单能力不足',
        '商家操作失误',
      ],
      '用户原因': [
        '用户要求取消',
        '用户信息填写错误',
        '无法联系用户',
      ],
      '不可抗力': [
        '设备或系统异常',
        '停电 / 断网',
        '天气或政策原因',
      ],
      '其他': [
        '其他原因（需填写说明）',
      ],
    };

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部指示条
                Container(
                  margin: EdgeInsets.only(top: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(height: 20.h),

                // 顶部图标和标题
                Container(
                  width: 64.w,
                  height: 64.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF5252).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.cancel_outlined,
                    size: 32.sp,
                    color: const Color(0xFFFF5252),
                  ),
                ),
                SizedBox(height: 16.h),

                Text(
                  '取消订单',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 8.h),

                // 订单编号
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(6.r),
                  ),
                  child: Text(
                    '订单：${order['order_id'] ?? ''}',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[700],
                      fontFamily: 'monospace',
                    ),
                  ),
                ),
                SizedBox(height: 20.h),

                // 可滚动的取消原因列表
                Flexible(
                  child: SingleChildScrollView(
                    child: Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '请选择取消原因（必选）',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 16.h),

                          // 遍历每个分类
                          ...cancelReasons.entries.map((categoryEntry) {
                            final category = categoryEntry.key;
                            final reasons = categoryEntry.value;

                            return Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                // 分类标题
                                Container(
                                  margin: EdgeInsets.only(bottom: 10.h),
                                  child: Text(
                                    '【$category】',
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w700,
                                      color: Colors.grey[800],
                                    ),
                                  ),
                                ),

                                // 该分类下的原因选项
                                ...reasons.map((reason) {
                                  return Container(
                                    margin: EdgeInsets.only(bottom: 10.h),
                                    child: InkWell(
                                      onTap: () {
                                        setState(() {
                                          selectedReason = reason;
                                          selectedCategory = category;
                                        });
                                      },
                                      borderRadius: BorderRadius.circular(10.r),
                                      child: Container(
                                        padding: EdgeInsets.symmetric(
                                          horizontal: 16.w,
                                          vertical: 14.h,
                                        ),
                                        decoration: BoxDecoration(
                                          color: selectedReason == reason
                                              ? const Color(0xFFFF5252)
                                                  .withOpacity(0.1)
                                              : Colors.grey[50],
                                          borderRadius:
                                              BorderRadius.circular(10.r),
                                          border: Border.all(
                                            color: selectedReason == reason
                                                ? const Color(0xFFFF5252)
                                                : Colors.grey[200]!,
                                            width: selectedReason == reason
                                                ? 2
                                                : 1,
                                          ),
                                        ),
                                        child: Row(
                                          children: [
                                            Icon(
                                              selectedReason == reason
                                                  ? Icons.radio_button_checked
                                                  : Icons
                                                      .radio_button_unchecked,
                                              size: 20.sp,
                                              color: selectedReason == reason
                                                  ? const Color(0xFFFF5252)
                                                  : Colors.grey[400],
                                            ),
                                            SizedBox(width: 12.w),
                                            Expanded(
                                              child: Text(
                                                reason,
                                                style: TextStyle(
                                                  fontSize: 15.sp,
                                                  color: selectedReason ==
                                                          reason
                                                      ? const Color(0xFFFF5252)
                                                      : Colors.black87,
                                                  fontWeight:
                                                      selectedReason == reason
                                                          ? FontWeight.w600
                                                          : FontWeight.normal,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                      ),
                                    ),
                                  );
                                }).toList(),

                                SizedBox(height: 16.h),
                              ],
                            );
                          }).toList(),

                          // 如果选择"其他原因"，显示输入框
                          if (selectedReason == '其他原因（需填写说明）') ...[
                            SizedBox(height: 8.h),
                            TextField(
                              controller: customReasonController,
                              autofocus: true,
                              maxLines: 3,
                              decoration: InputDecoration(
                                hintText: '请详细说明其他原因...',
                                hintStyle: TextStyle(
                                  color: Colors.grey[400],
                                  fontSize: 14.sp,
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 12.h,
                                ),
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10.r),
                                  borderSide:
                                      BorderSide(color: Colors.grey[300]!),
                                ),
                                focusedBorder: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10.r),
                                  borderSide: const BorderSide(
                                    color: Color(0xFFFF5252),
                                    width: 2,
                                  ),
                                ),
                              ),
                            ),
                            SizedBox(height: 20.h),
                          ],

                          // 危险警告提示
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Icon(
                                  Icons.warning_outlined,
                                  size: 16.sp,
                                  color: Colors.orange[700],
                                ),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    '确定要取消此订单吗？\n此操作不可撤销！',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.orange[900],
                                      height: 1.4,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: 20.h),
                        ],
                      ),
                    ),
                  ),
                ),

                // 底部按钮（固定在底部）
                Container(
                  padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 16.h),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 16.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            side: BorderSide(color: Colors.grey[300]!),
                          ),
                          child: Text(
                            '保留订单',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            if (selectedReason == null) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: const Text('请选择取消原因'),
                                  backgroundColor: Colors.red,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                ),
                              );
                              return;
                            }

                            // 如果选择"其他原因"，需要检查自定义理由
                            if (selectedReason == '其他原因（需填写说明）') {
                              if (customReasonController.text.trim().isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text('请填写其他原因说明'),
                                    backgroundColor: Colors.red,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                  ),
                                );
                                return;
                              }
                            }

                            // 组合最终的取消原因
                            String finalReason;
                            if (selectedReason == '其他原因（需填写说明）') {
                              finalReason =
                                  '【其他】${customReasonController.text.trim()}';
                            } else {
                              finalReason =
                                  '【$selectedCategory】$selectedReason';
                            }

                            Navigator.pop(context);
                            await _updateOrderStatus(
                              order['id'],
                              'reject',
                              reason: finalReason,
                            );
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFFFF5252),
                            padding: EdgeInsets.symmetric(vertical: 16.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            '确认取消',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 编辑订单备注
  void _editOrderNote(Map<String, dynamic> order) {
    final TextEditingController controller = TextEditingController(
      text: order['merchant_remark']?.toString() ?? '',
    );

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(24.r),
        ),
        elevation: 0,
        backgroundColor: Colors.transparent,
        child: Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.8,
          ),
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Color(0xFFFAFAFA)],
            ),
            borderRadius: BorderRadius.circular(24.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部图标
                Container(
                  width: 80.w,
                  height: 80.w,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFF44336), Color(0xFFD32F2F)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFF44336).withOpacity(0.3),
                        blurRadius: 15,
                        offset: const Offset(0, 5),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.edit_note_rounded,
                    size: 36.sp,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 24.h),

                Text(
                  '订单备注',
                  style: TextStyle(
                    fontSize: 24.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: 8.h),

                // 订单信息卡片
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        Colors.red[50]!,
                        Colors.red[100]!.withOpacity(0.3),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: Colors.red[200]!, width: 1),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.receipt_long_rounded,
                        size: 18.sp,
                        color: Colors.red[700],
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '订单：${order['order_id'] ?? ''}',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.red[800],
                          fontWeight: FontWeight.w600,
                          fontFamily: 'monospace',
                          letterSpacing: 0.5,
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 28.h),

                // 备注输入框
                Container(
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(16.r),
                    border: Border.all(color: Colors.grey[200]!, width: 1),
                  ),
                  child: TextField(
                    controller: controller,
                    maxLines: 5,
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: Colors.black87,
                      height: 1.4,
                    ),
                    decoration: InputDecoration(
                      labelText: '备注内容',
                      labelStyle: TextStyle(
                        color: Colors.grey[600],
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                      hintText: '请输入订单备注信息...',
                      hintStyle: TextStyle(
                        color: Colors.grey[400],
                        fontSize: 15.sp,
                      ),
                      prefixIcon: Container(
                        margin: EdgeInsets.all(12.w),
                        padding: EdgeInsets.all(8.w),
                        decoration: BoxDecoration(
                          color: Colors.red[100],
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: Icon(
                          Icons.note_add_outlined,
                          size: 20.sp,
                          color: Colors.red[700],
                        ),
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16.r),
                        borderSide: BorderSide.none,
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(16.r),
                        borderSide: BorderSide(
                          color: const Color(0xFFF44336),
                          width: 2,
                        ),
                      ),
                      contentPadding: EdgeInsets.symmetric(
                        horizontal: 20.w,
                        vertical: 16.h,
                      ),
                      filled: true,
                      fillColor: Colors.grey[50],
                      alignLabelWithHint: true,
                    ),
                  ),
                ),
                SizedBox(height: 32.h),

                // 按钮组
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 50.h,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16.r),
                          border:
                              Border.all(color: Colors.grey[300]!, width: 1.5),
                        ),
                        child: TextButton(
                          onPressed: () => Navigator.pop(context),
                          style: TextButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                          ),
                          child: Text(
                            '取消',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.grey[700],
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 16.w),
                    Expanded(
                      child: Container(
                        height: 50.h,
                        decoration: BoxDecoration(
                          gradient: const LinearGradient(
                            colors: [Color(0xFFF44336), Color(0xFFD32F2F)],
                          ),
                          borderRadius: BorderRadius.circular(16.r),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFF44336).withOpacity(0.4),
                              blurRadius: 8,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () async {
                            final newRemark = controller.text.trim();
                            Navigator.pop(context);

                            try {
                              final success = await _updateOrderInfo(
                                order['id'],
                                'merchant_remark',
                                {'merchant_remark': newRemark},
                              );

                              if (success) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: const Text('商家备注保存成功'),
                                    backgroundColor: Colors.green,
                                    behavior: SnackBarBehavior.floating,
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(12.r),
                                    ),
                                  ),
                                );
                                await _loadOrders();
                              }
                            } catch (e) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('保存失败: $e'),
                                  backgroundColor: Colors.red,
                                  behavior: SnackBarBehavior.floating,
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                              );
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            elevation: 0,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16.r),
                            ),
                          ),
                          child: Text(
                            '保存备注',
                            style: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.white,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 修改订单信息API调用
  Future<bool> _updateOrderInfo(int reservationId, String updateType,
      Map<String, dynamic> updateData) async {
    try {
      print('📤 修改订单信息请求: $updateData');

      final response = await _apiService.post(
        '/merchant/reservations/update-info/',
        data: {
          'reservation_id': reservationId,
          'update_type': updateType,
          ...updateData,
        },
      );

      print('📥 修改订单信息响应: ${response.data}');

      if (response.data['success'] == true) {
        print('✅ 订单信息修改成功');
        return true;
      } else {
        final message = response.data['message'] ?? '修改失败';
        throw Exception(message);
      }
    } catch (e) {
      print('❌ 修改订单信息失败: $e');
      throw Exception('网络请求失败: $e');
    }
  }

  /// 点击用户备注跳转到订单详情页
  void _viewOrderDetailWithUserRemark(Map<String, dynamic> order) {
    _viewOrderDetail(order);
  }

  /// 显示商家备注底部弹窗
  void _showMerchantRemarkBottomSheet(Map<String, dynamic> order) {
    final TextEditingController remarkController = TextEditingController();
    remarkController.text = order['merchant_remark'] ?? '';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: Column(
          children: [
            // 拖拽指示器
            Container(
              margin: EdgeInsets.only(top: 12.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),

            // 标题栏
            Container(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Text(
                    '商家备注',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(width: 8.w),
                  Flexible(
                    child: Text(
                      '订单号：${order['order_id'] ?? ''}',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                        fontFamily: 'monospace',
                      ),
                      overflow: TextOverflow.ellipsis,
                      maxLines: 1,
                    ),
                  ),
                ],
              ),
            ),

            Divider(height: 1, color: Colors.grey[200]),

            // 备注输入区域
            Expanded(
              child: Container(
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '备注内容',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Expanded(
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        child: TextField(
                          controller: remarkController,
                          maxLines: null,
                          expands: true,
                          textAlignVertical: TextAlignVertical.top,
                          decoration: InputDecoration(
                            hintText: '请输入商家备注...',
                            hintStyle: TextStyle(
                              color: Colors.grey[400],
                              fontSize: 14.sp,
                            ),
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.all(16.w),
                          ),
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.black87,
                            height: 1.5,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // 底部按钮
            Container(
              padding: EdgeInsets.all(16.w),
              child: Row(
                children: [
                  Expanded(
                    flex: 1,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey[300]!),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: () async {
                        try {
                          final success = await _updateOrderInfo(
                            order['id'],
                            'merchant_remark',
                            {'merchant_remark': remarkController.text.trim()},
                          );

                          if (success) {
                            Navigator.pop(context);
                            ScaffoldMessenger.of(context).showSnackBar(
                              SnackBar(
                                content: Text('商家备注更新成功'),
                                backgroundColor: Colors.green,
                                behavior: SnackBarBehavior.floating,
                              ),
                            );
                            // 刷新订单列表
                            _loadOrders();
                          }
                        } catch (e) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('保存失败: $e'),
                              backgroundColor: Colors.red,
                              behavior: SnackBarBehavior.floating,
                            ),
                          );
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.blue[600],
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        '保存备注',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示添加黑名单确认对话框
  void _showAddToBlacklistDialog(Map<String, dynamic> order) {
    // 检查user_id是否为空，如果为空则提示刷新订单列表
    if (order['user_id'] == null) {
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            title: Row(
              children: [
                Icon(Icons.refresh, color: Colors.orange[600]),
                SizedBox(width: 12.w),
                Text(
                  '需要刷新数据',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            content: Text(
              '订单数据需要更新才能使用黑名单功能。\n是否现在刷新订单列表？',
              style: TextStyle(fontSize: 14.sp),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text('取消'),
              ),
              ElevatedButton(
                onPressed: () async {
                  Navigator.pop(context);
                  // 刷新订单列表
                  await _loadOrders();
                  // 刷新后重新尝试打开黑名单对话框
                  Future.delayed(Duration(milliseconds: 500), () {
                    if (order['user_id'] != null) {
                      _showAddToBlacklistDialog(order);
                    } else {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text('订单数据仍然缺少用户信息，请联系技术支持'),
                          backgroundColor: Colors.red,
                        ),
                      );
                    }
                  });
                },
                child: Text('刷新'),
              ),
            ],
          );
        },
      );
      return;
    }
    String selectedReason = 'multiple_no_shows'; // 默认选择第一个选项
    String reasonDescription = '';
    String selectedDuration = '30_days'; // 默认选择30天
    bool isLoading = false;

    // 拉黑理由选项
    final Map<String, String> reasonOptions = {
      'multiple_no_shows': '多次爽约',
      'bad_attitude': '到店态度恶劣',
      'malicious_occupation': '恶意占座',
      'uncooperative_verification': '不配合核销',
      'other': '其他（必填说明）',
    };

    // 拉黑时长选项
    final Map<String, String> durationOptions = {
      '30_days': '30天',
      '60_days': '60天',
      '90_days': '90天',
      '180_days': '180天',
      '365_days': '365天',
      'permanent': '永久',
    };

    final TextEditingController descriptionController = TextEditingController();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      isDismissible: false,
      enableDrag: false,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(24.r),
                  topRight: Radius.circular(24.r),
                ),
              ),
              child: Column(
                children: [
                  // 顶部拖拽条
                  Container(
                    margin: EdgeInsets.only(top: 12.h),
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),

                  // 标题区域
                  Container(
                    padding: EdgeInsets.fromLTRB(20.w, 20.h, 20.w, 16.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            color: Colors.red[50],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.block,
                            color: Colors.red[600],
                            size: 28.sp,
                          ),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '设置黑名单',
                                style: TextStyle(
                                  fontSize: 22.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                '拉黑后用户将无法进行任何操作',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          onPressed: () => Navigator.pop(context),
                          icon: Icon(
                            Icons.close,
                            color: Colors.grey[400],
                            size: 24.sp,
                          ),
                        ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: Colors.grey[200]),

                  // 内容区域
                  Expanded(
                    child: SingleChildScrollView(
                      padding: EdgeInsets.all(20.w),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // 订单信息卡片
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.grey[50],
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(color: Colors.grey[200]!),
                            ),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  '订单信息',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600,
                                    color: Colors.grey[700],
                                  ),
                                ),
                                SizedBox(height: 6.h),
                                Text(
                                  '订单号：${order['order_id'] ?? ''}',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.black87,
                                  ),
                                  overflow: TextOverflow.ellipsis,
                                  maxLines: 1,
                                ),
                                if (order['user_phone'] != null)
                                  Text(
                                    '用户手机：${order['user_phone']}',
                                    style: TextStyle(
                                      fontSize: 13.sp,
                                      color: Colors.black87,
                                    ),
                                  ),
                              ],
                            ),
                          ),

                          SizedBox(height: 16.h),

                          // 警告提示
                          Container(
                            padding: EdgeInsets.all(12.w),
                            decoration: BoxDecoration(
                              color: Colors.orange[50],
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(color: Colors.orange[200]!),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.warning_amber_rounded,
                                  color: Colors.orange[600],
                                  size: 20.sp,
                                ),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: Text(
                                    '将用户加入黑名单后，该用户将无法在您的店铺进行任何操作',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.orange[800],
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),

                          SizedBox(height: 16.h),

                          // 拉黑理由选择
                          Text(
                            '请选择拉黑理由 *',
                            style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 8.h),

                          ...reasonOptions.entries.map((entry) {
                            return RadioListTile<String>(
                              value: entry.key,
                              groupValue: selectedReason,
                              onChanged: (String? value) {
                                setState(() {
                                  selectedReason = value!;
                                  if (value != 'other') {
                                    descriptionController.clear();
                                    reasonDescription = '';
                                  }
                                });
                              },
                              title: Text(
                                entry.value,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black87,
                                ),
                              ),
                              dense: true,
                              contentPadding: EdgeInsets.zero,
                              activeColor: Colors.red[600],
                            );
                          }).toList(),

                          // 详细说明输入框（选择"其他"时显示）
                          if (selectedReason == 'other') ...[
                            SizedBox(height: 12.h),
                            Text(
                              '详细说明 *',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Container(
                              decoration: BoxDecoration(
                                border: Border.all(color: Colors.grey[300]!),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: TextField(
                                controller: descriptionController,
                                maxLines: 3,
                                maxLength: 200,
                                onChanged: (value) {
                                  reasonDescription = value.trim();
                                },
                                decoration: InputDecoration(
                                  hintText: '请详细说明拉黑原因...',
                                  hintStyle: TextStyle(
                                    color: Colors.grey[400],
                                    fontSize: 13.sp,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.all(12.w),
                                ),
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ],

                          SizedBox(height: 16.h),

                          // 拉黑时长选择
                          Text(
                            '请选择拉黑时长 *',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 12.h),

                          // 下拉框样式的时长选择
                          Container(
                            width: double.infinity,
                            padding: EdgeInsets.symmetric(
                                horizontal: 16.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              border: Border.all(color: Colors.grey[300]!),
                              borderRadius: BorderRadius.circular(12.r),
                              color: Colors.grey[50],
                            ),
                            child: DropdownButtonHideUnderline(
                              child: DropdownButton<String>(
                                value: selectedDuration,
                                icon: Icon(
                                  Icons.keyboard_arrow_down,
                                  color: Colors.grey[600],
                                  size: 24.sp,
                                ),
                                isExpanded: true,
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: Colors.black87,
                                  fontWeight: FontWeight.w500,
                                ),
                                onChanged: (String? value) {
                                  setState(() {
                                    selectedDuration = value!;
                                  });
                                },
                                items: durationOptions.entries
                                    .map<DropdownMenuItem<String>>((entry) {
                                  return DropdownMenuItem<String>(
                                    value: entry.key,
                                    child: Row(
                                      children: [
                                        Icon(
                                          entry.key == 'permanent'
                                              ? Icons.all_inclusive
                                              : Icons.schedule,
                                          color: entry.key == 'permanent'
                                              ? Colors.red[600]
                                              : Colors.blue[600],
                                          size: 20.sp,
                                        ),
                                        SizedBox(width: 12.w),
                                        Text(
                                          entry.value,
                                          style: TextStyle(
                                            fontSize: 16.sp,
                                            color: Colors.black87,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                }).toList(),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  // 底部按钮区域
                  Container(
                    padding: EdgeInsets.all(20.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(color: Colors.grey[200]!, width: 1),
                      ),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: OutlinedButton(
                            onPressed:
                                isLoading ? null : () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.grey[300]!),
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: TextStyle(
                                fontSize: 16.sp,
                                color: Colors.grey[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: isLoading
                                ? null
                                : () async {
                                    // 验证必填字段
                                    if (selectedReason == 'other' &&
                                        reasonDescription.isEmpty) {
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text('请填写详细说明'),
                                          backgroundColor: Colors.red,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                      return;
                                    }

                                    setState(() {
                                      isLoading = true;
                                    });

                                    try {
                                      await _addToBlacklist(
                                          order,
                                          selectedReason,
                                          reasonDescription,
                                          selectedDuration);
                                      Navigator.pop(context);
                                      ScaffoldMessenger.of(context)
                                          .showSnackBar(
                                        SnackBar(
                                          content: Text('用户已成功加入黑名单'),
                                          backgroundColor: Colors.green,
                                          behavior: SnackBarBehavior.floating,
                                        ),
                                      );
                                    } catch (e) {
                                      setState(() {
                                        isLoading = false;
                                      });
                                      // 处理已拉黑异常
                                      if (e is AlreadyBlacklistedException) {
                                        _showAlreadyBlacklistedDialog(
                                            context, e);
                                      } else {
                                        ScaffoldMessenger.of(context)
                                            .showSnackBar(
                                          SnackBar(
                                            content: Text('操作失败: $e'),
                                            backgroundColor: Colors.red,
                                            behavior: SnackBarBehavior.floating,
                                          ),
                                        );
                                      }
                                    }
                                  },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.red[600],
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              elevation: 0,
                            ),
                            child: isLoading
                                ? SizedBox(
                                    width: 20.w,
                                    height: 20.h,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2.5,
                                      color: Colors.white,
                                    ),
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.block,
                                        color: Colors.white,
                                        size: 18.sp,
                                      ),
                                      SizedBox(width: 8.w),
                                      Text(
                                        '确认拉黑',
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          color: Colors.white,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// 调用API添加用户到黑名单
  Future<void> _addToBlacklist(
    Map<String, dynamic> order,
    String reason,
    String reasonDescription,
    String blacklistDuration,
  ) async {
    try {
      print('📤 添加黑名单请求详细信息:');
      print(
          '   - user_id: ${order['user_id']} (类型: ${order['user_id']?.runtimeType})');
      print('   - reservation_id: ${order['id']} (预约表ID)');
      print('   - order_id: ${order['order_id']} (订单业务号)');
      print('   - order_table_id: ${order['order_table_id']} (Order表ID)');
      print('   - reason: $reason (类型: ${reason.runtimeType})');
      print(
          '   - reasonDescription: $reasonDescription (类型: ${reasonDescription.runtimeType})');
      print(
          '   - blacklistDuration: $blacklistDuration (类型: ${blacklistDuration.runtimeType})');
      print('   - 使用API路径: ${ApiConfig.merchantBlacklist}');

      // 如果user_id仍然为空，输出完整订单信息以便调试
      if (order['user_id'] == null) {
        print('⚠️ 警告：user_id为空！订单完整信息：${order.toString()}');
      }

      final response = await _apiService.post(
        ApiConfig.merchantBlacklist,
        data: {
          'user_id': order['user_id'], // 现在订单API已返回user_id字段
          'order_id': order['order_id'], // 使用订单业务号 (MS218053455982189126)
          'reason': reason,
          'reason_description': reasonDescription,
          'blacklist_duration': blacklistDuration, // 添加拉黑时长参数
        },
      );

      print('📥 添加黑名单响应: ${response.data}');

      if (response.statusCode == 200 && response.data['success'] == true) {
        print('✅ 用户已成功加入黑名单');
      } else if (response.statusCode == 409 &&
          response.data['error_type'] == 'already_blacklisted') {
        // 处理重复拉黑情况
        final data = response.data['data'];
        final String reason = data['existing_reason'] ?? '未知原因';
        final String duration = data['duration'] ?? '未知时长';
        final String createdAt = data['created_at'] ?? '未知时间';
        final String expireInfo = data['expire_info'] ?? '';

        throw AlreadyBlacklistedException(
          message: '该用户已在黑名单中',
          reason: reason,
          duration: duration,
          createdAt: createdAt,
          expireInfo: expireInfo,
        );
      } else {
        throw Exception(response.data['message'] ?? '添加黑名单失败');
      }
    } catch (e) {
      print('❌ 添加黑名单失败: $e');
      throw e;
    }
  }

  /// 显示用户已在黑名单中的提示对话框
  void _showAlreadyBlacklistedDialog(
      BuildContext context, AlreadyBlacklistedException exception) {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: Colors.orange[100],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.info_outline,
                  color: Colors.orange[600],
                  size: 24.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Text(
                  '用户已在黑名单中',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.orange[700],
                  ),
                ),
              ),
            ],
          ),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 提示信息
                Container(
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: Colors.orange[200]!),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.warning_amber_rounded,
                        color: Colors.orange[600],
                        size: 20.sp,
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          '该用户已被拉黑，无法重复添加',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.orange[800],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 16.h),

                // 现有黑名单信息
                Text(
                  '现有黑名单信息',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),

                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: Colors.grey[200]!),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      _buildInfoRow(
                          '拉黑原因', exception.reason, Icons.report_problem),
                      SizedBox(height: 8.h),
                      _buildInfoRow('拉黑时长', exception.duration, Icons.schedule),
                      SizedBox(height: 8.h),
                      _buildInfoRow(
                          '拉黑时间', exception.createdAt, Icons.access_time),
                      if (exception.expireInfo.isNotEmpty) ...[
                        SizedBox(height: 8.h),
                        _buildInfoRow(
                            '到期信息', exception.expireInfo, Icons.event),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                '我知道了',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.blue[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          ],
        );
      },
    );
  }

  /// 构建信息行组件
  Widget _buildInfoRow(String label, String value, IconData icon) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(
          icon,
          color: Colors.grey[600],
          size: 18.sp,
        ),
        SizedBox(width: 8.w),
        Text(
          '$label: ',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[600],
            fontWeight: FontWeight.w500,
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  /// 同意退款
  void _approveRefund(Map<String, dynamic> order) {
    final refundInfo = order['pending_refund'];
    if (refundInfo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('退款信息不存在')),
      );
      return;
    }

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFF4CAF50), Color(0xFF45A049)],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.check_circle_outline,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                '确认同意退款？',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('退款单号:',
                            style: TextStyle(color: Colors.grey[600])),
                        Text(refundInfo['refund_no'] ?? '',
                            style:
                                const TextStyle(fontWeight: FontWeight.w500)),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('退款金额:',
                            style: TextStyle(color: Colors.grey[600])),
                        Text(
                          '¥${refundInfo['refund_amount'] ?? 0}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFE91E63),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('退款类型:',
                            style: TextStyle(color: Colors.grey[600])),
                        Text(refundInfo['refund_type_display'] ??
                            refundInfo['refund_type'] ??
                            ''),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('申请原因:',
                            style: TextStyle(color: Colors.grey[600])),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            refundInfo['apply_reason'] ?? '',
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: const Text('取消'),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        await _processRefund(refundInfo['id'], 'approve');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF4CAF50),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: const Text('确认同意',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 拒绝退款
  void _rejectRefund(Map<String, dynamic> order) {
    final refundInfo = order['pending_refund'];
    if (refundInfo == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('退款信息不存在')),
      );
      return;
    }

    final TextEditingController reasonController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Color(0xFFFF5252), Color(0xFFE53935)],
                  ),
                  shape: BoxShape.circle,
                ),
                child: const Icon(
                  Icons.cancel_outlined,
                  color: Colors.white,
                  size: 32,
                ),
              ),
              SizedBox(height: 16.h),
              Text(
                '拒绝退款申请',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text('退款金额:',
                            style: TextStyle(color: Colors.grey[600])),
                        Text(
                          '¥${refundInfo['refund_amount'] ?? 0}',
                          style: const TextStyle(
                            fontWeight: FontWeight.bold,
                            color: Color(0xFFE91E63),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('申请原因:',
                            style: TextStyle(color: Colors.grey[600])),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            refundInfo['apply_reason'] ?? '',
                            textAlign: TextAlign.right,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: reasonController,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: '请输入拒绝原因...',
                  filled: true,
                  fillColor: Colors.grey[100],
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r),
                    borderSide: BorderSide.none,
                  ),
                ),
              ),
              SizedBox(height: 24.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: const Text('取消'),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        final reason = reasonController.text.trim();
                        if (reason.isEmpty) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(content: Text('请输入拒绝原因')),
                          );
                          return;
                        }
                        Navigator.pop(context);
                        await _processRefund(refundInfo['id'], 'reject',
                            reason: reason);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5252),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: const Text('确认拒绝',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 处理退款（调用API）
  Future<void> _processRefund(int refundId, String action,
      {String? reason}) async {
    try {
      // 显示加载中
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      final response = await _apiService.post(
        '/merchant/refunds/approval/',
        data: {
          'refund_id': refundId,
          'action': action,
          if (action == 'reject' && reason != null) 'reason': reason,
        },
      );

      // 关闭加载弹窗
      if (mounted) Navigator.pop(context);

      if (response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(action == 'approve' ? '退款已批准' : '退款已拒绝'),
            backgroundColor: action == 'approve' ? Colors.green : Colors.red,
          ),
        );
        // 刷新订单列表
        await _loadOrders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.data['message'] ?? '操作失败'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('操作失败: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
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
import 'package:get/get.dart';
import '../../routes/app_routes.dart';
import 'package:qr_code_scanner/qr_code_scanner.dart';
import 'dart:io';
import '../qr_scanner/qr_scanner_page.dart';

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

  // 订单状态类型
  final List<String> _tabLabels = [
    '全部',
    '待确认',
    '已确认',
    '已到店',
    '就餐中',
    '待支付',
    '已完成',
    '已取消'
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
    'arrived': 0,
    'dining': 0,
    'verifying': 0,
    'completed': 0,
    'cancelled': 0,
  };

  // 时间筛选相关状态
  String _selectedDateFilter = 'today'; // 当前选择的时间维度，默认今天
  final List<Map<String, String>> _dateFilterOptions = [
    {'key': 'today', 'label': '今天'},
    {'key': 'yesterday', 'label': '昨天'},
    {'key': 'last_7_days', 'label': '近7天'},
  ];
  DateTime? _selectedDate;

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
      if (_selectedDateFilter.isNotEmpty) {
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

        // 更新徽标：显示需要处理的订单数量（待确认 + 已到店）
        final pendingCount = stats['pending'] ?? 0;
        final arrivedCount =
            orders.where((order) => order['status'] == 'arrived').length;
        final badgeCount = pendingCount + arrivedCount;

        if (widget.badgeController != null) {
          widget.badgeController!.setOrderBadgeCount(badgeCount);
          print(
              '✅ [订单页] 徽标已更新: $badgeCount (待确认: $pendingCount, 已到店: $arrivedCount)');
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
  }

  /// 根据tab索引过滤订单
  List<Map<String, dynamic>> _getOrdersByStatus(int tabIndex) {
    if (tabIndex == 0) {
      return _allOrders; // 全部
    } else if (tabIndex == 1) {
      return _allOrders
          .where((order) => order['status'] == 'pending')
          .toList(); // 待确认
    } else if (tabIndex == 2) {
      return _allOrders
          .where((order) => order['status'] == 'confirmed')
          .toList(); // 已确认
    } else if (tabIndex == 3) {
      return _allOrders
          .where((order) => order['status'] == 'arrived')
          .toList(); // 已到店
    } else if (tabIndex == 4) {
      return _allOrders
          .where((order) => order['status'] == 'dining')
          .toList(); // 就餐中
    } else if (tabIndex == 5) {
      return _allOrders
          .where((order) => order['status'] == 'verifying')
          .toList(); // 待支付
    } else if (tabIndex == 6) {
      return _allOrders
          .where((order) => order['status'] == 'completed')
          .toList(); // 已完成
    } else {
      // 已取消包含多种取消状态
      return _allOrders
          .where((order) =>
              order['status'] == 'cancelled_by_user' ||
              order['status'] == 'cancelled_by_merchant' ||
              order['status'] == 'cancelled_by_system')
          .toList();
    }
  }

  /// 获取订单状态文本和颜色
  Map<String, dynamic> _getStatusInfo(String status) {
    switch (status) {
      case 'pending':
        return {'text': '待确认', 'color': const Color(0xFFFF9800)};
      case 'confirmed':
        return {'text': '已确认', 'color': const Color(0xFF4CAF50)};
      case 'arrived':
        return {'text': '已到店', 'color': const Color(0xFF2196F3)};
      case 'dining':
        return {'text': '就餐中', 'color': const Color(0xFF9C27B0)};
      case 'verifying':
        return {'text': '待支付', 'color': const Color(0xFFFF6B35)};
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
                '更多',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 8.h),

              // 订单信息
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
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

              // 操作选项列表
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Column(
                  children: [
                    _buildOptionItem(
                      icon: Icons.table_restaurant_outlined,
                      title: '修改桌号',
                      subtitle: '更改预约桌号',
                      onTap: () {
                        Navigator.pop(context);
                        _modifyTableNumber(order);
                      },
                    ),
                    _buildOptionItem(
                      icon: Icons.group_outlined,
                      title: '修改就餐人数',
                      subtitle: '调整用餐人数',
                      onTap: () {
                        Navigator.pop(context);
                        _modifyGuestCount(order);
                      },
                    ),
                    _buildOptionItem(
                      icon: Icons.restaurant_menu_outlined,
                      title: '修改菜品',
                      subtitle: '进入编辑模式',
                      onTap: () {
                        Navigator.pop(context);
                        _modifyDishes(order);
                      },
                    ),
                    _buildOptionItem(
                      icon: Icons.cancel_outlined,
                      title: '取消订单',
                      subtitle: '取消此预约订单',
                      isDestructive: true,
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
                    // 撤销到店确认选项（仅对就餐中订单显示）
                    if (order['status'] == 'dining')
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
                      subtitle: '添加或修改备注',
                      onTap: () {
                        Navigator.pop(context);
                        _editOrderNote(order);
                      },
                    ),
                  ],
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
  }) {
    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12.r),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          decoration: BoxDecoration(
            color: isDestructive ? Colors.red[50] : Colors.grey[50],
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: isDestructive ? Colors.red[200]! : Colors.grey[200]!,
              width: 1,
            ),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: isDestructive ? Colors.red[100] : Colors.blue[100],
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  size: 20.sp,
                  color: isDestructive ? Colors.red[600] : Colors.blue[600],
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
                        color: isDestructive ? Colors.red[600] : Colors.black87,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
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
                  '核销成功',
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
  Future<void> _completeOrder(int reservationId, String orderId) async {
    try {
      showDialog(
        context: context,
        builder: (context) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
          title: Text(
            '完成订单',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '确认完成此订单？',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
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
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text(
                '确定',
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

  /// 确认到店（分步骤流程）
  Future<void> _arriveOrder(
      int reservationId, String orderId, Map<String, dynamic> order) async {
    // 第一步：验证码验证（如果是预约订单）
    if (order['order_type'] == 'reservation') {
      final String? verificationCode =
          await _showVerificationDialog(orderId, order);
      if (verificationCode == null || verificationCode.isEmpty) {
        return; // 验证失败或用户取消
      }

      // 第二步：桌号选择和最终确认
      await _showTableSelectionDialog(
        reservationId,
        orderId,
        order,
        verificationCode: verificationCode,
      );

      return;
    }

    // 第二步：桌号选择和最终确认
    await _showTableSelectionDialog(reservationId, orderId, order);
  }

  /// 第一步：显示验证码验证对话框
  Future<String?> _showVerificationDialog(
      String orderId, Map<String, dynamic> order) async {
    final verificationCodeController = TextEditingController();
    String? result = await showDialog<String?>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Material(
        type: MaterialType.transparency,
        child: SafeArea(
          child: Center(
            child: Container(
              margin: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20.r),
              ),
              constraints: BoxConstraints(
                maxWidth: 400.w,
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              child: SingleChildScrollView(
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
                          colors: [Color(0xFFFF9800), Color(0xFFF57C00)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF9800).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.verified_user,
                        size: 32.sp,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // 标题
                    Text(
                      '验证码验证',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 8.h),

                    Text(
                      '请输入用户出示的6位验证码',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 24.h),

                    // 验证码输入框
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.orange[50],
                        borderRadius: BorderRadius.circular(12.r),
                        border:
                            Border.all(color: Colors.orange[200]!, width: 1),
                      ),
                      child: TextField(
                        controller: verificationCodeController,
                        autofocus: true,
                        textAlign: TextAlign.center,
                        keyboardType: TextInputType.text,
                        maxLength: 16, // 支持UUID格式
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w600,
                          letterSpacing: 2,
                        ),
                        decoration: InputDecoration(
                          hintText: '请输入验证码',
                          hintStyle: TextStyle(
                            color: Colors.grey[400],
                            fontSize: 14.sp,
                          ),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.all(16.w),
                          counterText: '',
                        ),
                      ),
                    ),
                    SizedBox(height: 12.h),

                    // 提示文本
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Colors.blue[50],
                        borderRadius: BorderRadius.circular(8.r),
                        border: Border.all(color: Colors.blue[200]!, width: 1),
                      ),
                      child: Column(
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.qr_code_scanner,
                                size: 16.sp,
                                color: Colors.blue[700],
                              ),
                              SizedBox(width: 8.w),
                              Expanded(
                                child: Text(
                                  '支持扫描二维码或手动输入数字验证码',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.blue[700],
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // 扫码按钮
                    Container(
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 16.h),
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          // 跳转到专门的扫码页面
                          final scannedCode = await Navigator.push<String>(
                            context,
                            MaterialPageRoute(
                              builder: (context) =>
                                  QRScannerPage(returnResult: true),
                            ),
                          );

                          if (scannedCode != null && scannedCode.isNotEmpty) {
                            Navigator.pop(context, scannedCode);
                          }
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          side: BorderSide(
                            color: Colors.blue[400]!,
                            width: 1.5,
                          ),
                        ),
                        icon: Icon(
                          Icons.qr_code_scanner,
                          color: Colors.blue[600],
                          size: 20.sp,
                        ),
                        label: Text(
                          '扫码输入',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.blue[600],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    // 按钮
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, null),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.grey[700],
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async {
                              String verificationCode =
                                  verificationCodeController.text.trim();
                              if (verificationCode.isEmpty) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('请输入验证码'),
                                    backgroundColor: Colors.orange,
                                  ),
                                );
                                return;
                              }

                              // 验证码验证逻辑
                              try {
                                // 这里可以调用后端API验证验证码
                                // 暂时模拟验证成功
                                Navigator.pop(context, verificationCode);

                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('验证码验证成功！'),
                                    backgroundColor: Colors.green,
                                    duration: Duration(seconds: 1),
                                  ),
                                );
                              } catch (e) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('验证码验证失败'),
                                    backgroundColor: Colors.red,
                                  ),
                                );
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: Colors.orange,
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                            ),
                            child: Text(
                              '验证',
                              style: TextStyle(
                                fontSize: 14.sp,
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
          ),
        ),
      ),
    );

    return result;
  }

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

  /// 第二步：显示桌号选择和确认对话框
  Future<void> _showTableSelectionDialog(
      int reservationId, String orderId, Map<String, dynamic> order,
      {String? verificationCode}) async {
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

        print('API响应: ${response.data}');

        if (response.data['success'] == true && response.data['data'] != null) {
          final bookingConfig = response.data['data']['booking_config'];
          print('获取到预约配置: $bookingConfig');

          if (bookingConfig != null && bookingConfig['seats'] != null) {
            dynamic seatsData = bookingConfig['seats'];
            print('seats数据类型: ${seatsData.runtimeType}');

            // 判断是字符串还是已经解析过的对象
            if (seatsData is String) {
              print('seats是字符串，需要解析');
              seatsData = json.decode(seatsData);
            }

            print('解析后的seatsData: $seatsData');

            if (seatsData is List) {
              print('seatsData是列表，长度: ${seatsData.length}');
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
                  print('添加区域: $areaName, 桌号数量: ${tables.length}');
                }
              }
            }

            print('最终获取到的分区数: ${seatAreas.length}');
          } else {
            print('booking_config 或 seats 为空');
          }
        } else {
          print('API返回失败: ${response.data['message']}');
        }
      } else {
        print('餐厅信息不完整: type=$_restaurantType, id=$_restaurantId');
      }
    } catch (e, stackTrace) {
      print('加载座位配置失败: $e');
      print('堆栈: $stackTrace');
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
                      '验证成功！请为顾客选择桌号',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.green[600],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 16.h),

                    // // 订单编号卡片
                    // Container(
                    //   width: double.infinity,
                    //   padding: EdgeInsets.symmetric(
                    //       horizontal: 16.w, vertical: 12.h),
                    //   decoration: BoxDecoration(
                    //     gradient: LinearGradient(
                    //       begin: Alignment.topLeft,
                    //       end: Alignment.bottomRight,
                    //       colors: [
                    //         Colors.blue[50]!,
                    //         Colors.blue[100]!.withOpacity(0.5),
                    //       ],
                    //     ),
                    //     borderRadius: BorderRadius.circular(12.r),
                    //     border: Border.all(
                    //       color: Colors.blue[200]!,
                    //       width: 1,
                    //     ),
                    //   ),
                    //   child: Row(
                    //     children: [
                    //       Icon(
                    //         Icons.receipt_long,
                    //         size: 20.sp,
                    //         color: Colors.blue[700],
                    //       ),
                    //       SizedBox(width: 12.w),
                    //       Expanded(
                    //         child: Column(
                    //           crossAxisAlignment: CrossAxisAlignment.start,
                    //           children: [
                    //             Text(
                    //               '订单编号',
                    //               style: TextStyle(
                    //                 fontSize: 12.sp,
                    //                 color: Colors.blue[700],
                    //                 fontWeight: FontWeight.w500,
                    //               ),
                    //             ),
                    //             SizedBox(height: 2.h),
                    //             Text(
                    //               orderId,
                    //               style: TextStyle(
                    //                 fontSize: 14.sp,
                    //                 color: Colors.blue[900],
                    //                 fontWeight: FontWeight.bold,
                    //                 fontFamily: 'monospace',
                    //                 letterSpacing: 1,
                    //               ),
                    //             ),
                    //           ],
                    //         ),
                    //       ),
                    //     ],
                    //   ),
                    // ),
                    // SizedBox(height: 20.h),

                    // 桌号选择（必填）
                    if (seatAreas.isNotEmpty) ...[
                      // 标题
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            Text(
                              '桌号',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[800],
                              ),
                            ),
                            Text(
                              '（选填）',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 12.h),

                      // 分区切换（如果有多个分区）
                      if (seatAreas.length > 1) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(seatAreas.length, (index) {
                              bool isAreaSelected = selectedAreaIndex == index;
                              return Padding(
                                padding: EdgeInsets.only(right: 8.w),
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      selectedAreaIndex = index;
                                      // 切换分区时不清空选择，让用户可以跨区比较
                                    });
                                  },
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16.w,
                                      vertical: 8.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isAreaSelected
                                          ? const Color(0xFF2196F3)
                                          : Colors.grey[100],
                                      borderRadius: BorderRadius.circular(20.r),
                                    ),
                                    child: Text(
                                      seatAreas[index]['name'],
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        fontWeight: isAreaSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isAreaSelected
                                            ? Colors.white
                                            : Colors.grey[700],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        SizedBox(height: 12.h),
                      ],

                      // 桌号横向滚动选择
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: currentTables.map((table) {
                            bool isSelected = selectedTable == table;
                            return Padding(
                              padding: EdgeInsets.only(right: 8.w),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    selectedTable = table;
                                    manualInputController.clear();
                                  });
                                },
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 16.w,
                                    vertical: 10.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF2196F3)
                                        : Colors.white,
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFF2196F3)
                                          : Colors.grey[300]!,
                                      width: 1.5,
                                    ),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Text(
                                    table,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.grey[700],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      SizedBox(height: 12.h),

                      // 手动输入按钮（单独一行）
                      GestureDetector(
                        onTap: () {
                          // 弹出手动输入对话框
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (dialogContext) => Dialog(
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
                                    // 顶部图标
                                    Container(
                                      width: 80.w,
                                      height: 80.w,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Color(0xFF2196F3),
                                            Color(0xFF1976D2)
                                          ],
                                        ),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFF2196F3)
                                                .withOpacity(0.3),
                                            blurRadius: 15,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        Icons.edit_location_alt_rounded,
                                        size: 36.sp,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: 24.h),

                                    Text(
                                      '手动输入桌号',
                                      style: TextStyle(
                                        fontSize: 24.sp,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.black87,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    SizedBox(height: 8.h),

                                    Text(
                                      '请输入准确的桌号',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    SizedBox(height: 28.h),

                                    // 输入框
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.grey[50],
                                        borderRadius:
                                            BorderRadius.circular(16.r),
                                        border: Border.all(
                                            color: Colors.grey[200]!, width: 1),
                                      ),
                                      child: TextField(
                                        controller: manualInputController,
                                        autofocus: true,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 24.sp,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black87,
                                          letterSpacing: 2,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: '桌号',
                                          hintStyle: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: 18.sp,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          prefixIcon: Container(
                                            margin: EdgeInsets.all(12.w),
                                            padding: EdgeInsets.all(8.w),
                                            decoration: BoxDecoration(
                                              color: Colors.blue[100],
                                              borderRadius:
                                                  BorderRadius.circular(12.r),
                                            ),
                                            child: Icon(
                                              Icons.table_restaurant_outlined,
                                              size: 20.sp,
                                              color: Colors.blue[700],
                                            ),
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(16.r),
                                            borderSide: BorderSide.none,
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(16.r),
                                            borderSide: BorderSide(
                                              color: const Color(0xFF2196F3),
                                              width: 2,
                                            ),
                                          ),
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 20.w,
                                            vertical: 20.h,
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
                                              borderRadius:
                                                  BorderRadius.circular(16.r),
                                              border: Border.all(
                                                  color: Colors.grey[300]!,
                                                  width: 1.5),
                                            ),
                                            child: TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dialogContext),
                                              style: TextButton.styleFrom(
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16.r),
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
                                                colors: [
                                                  Color(0xFF2196F3),
                                                  Color(0xFF1976D2)
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(16.r),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF2196F3)
                                                      .withOpacity(0.4),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: ElevatedButton(
                                              onPressed: () {
                                                if (manualInputController.text
                                                    .trim()
                                                    .isNotEmpty) {
                                                  setState(() {
                                                    selectedTable =
                                                        manualInputController
                                                            .text
                                                            .trim();
                                                  });
                                                  Navigator.pop(dialogContext);
                                                } else {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content:
                                                          const Text('请输入桌号'),
                                                      backgroundColor:
                                                          Colors.orange,
                                                      behavior: SnackBarBehavior
                                                          .floating,
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(12.r),
                                                      ),
                                                    ),
                                                  );
                                                }
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.transparent,
                                                elevation: 0,
                                                shadowColor: Colors.transparent,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16.r),
                                                ),
                                              ),
                                              child: Text(
                                                '确定',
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
                        },
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            border: Border.all(
                              color: Colors.grey[300]!,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add,
                                size: 18.sp,
                                color: Colors.grey[600],
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                '手动输入',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 显示已选桌号
                      if (selectedTable != null &&
                          selectedTable!.isNotEmpty) ...[
                        SizedBox(height: 12.h),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(color: Colors.green[200]!),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                size: 18.sp,
                                color: Colors.green[700],
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                '已选桌号：',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: Colors.green[700],
                                ),
                              ),
                              Text(
                                selectedTable!,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[800],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SizedBox(height: 16.h),
                    ],

                    // 验证码验证已在第一步完成

                    // 提示文字
                    Text(
                      '确认用户已到店？',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: Colors.grey[700],
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 16.h),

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
                              // 验证码已在第一步验证完成，直接确认到店

                              Navigator.pop(context);
                              await _updateOrderStatus(
                                reservationId,
                                'arrived',
                                tableName: selectedTable,
                                verificationCode: verificationCode,
                              );
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFF2196F3),
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              elevation: 0,
                              shadowColor:
                                  const Color(0xFF2196F3).withOpacity(0.3),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            child: Text(
                              '确认到店',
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
        },
      ),
    );
  }

  /// 核销订单（需要验证手机尾号）
  void _verifyOrder(int reservationId, String orderId, String phoneNumber) {
    final verifyCodeController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                width: 56.w,
                height: 56.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.verified_outlined,
                  size: 32.sp,
                  color: const Color(0xFFFF6B35),
                ),
              ),
              SizedBox(height: 16.h),

              // 标题
              Text(
                '核销结账',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 8.h),

              // 订单编号
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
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
              SizedBox(height: 20.h),

              // 提示文字
              Column(
                children: [
                  Text(
                    '请输入用户手机号后四位进行核销',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    '核销成功后用户将在APP内完成支付',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.orange[700],
                    ),
                  ),
                ],
              ),
              SizedBox(height: 16.h),

              // 输入框
              TextField(
                controller: verifyCodeController,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                  letterSpacing: 8.w,
                ),
                decoration: InputDecoration(
                  hintText: '****',
                  hintStyle: TextStyle(
                    color: Colors.grey[300],
                    letterSpacing: 8.w,
                  ),
                  counterText: '',
                  contentPadding: EdgeInsets.symmetric(
                    horizontal: 16.w,
                    vertical: 16.h,
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: BorderSide(color: Colors.grey[300]!),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                    borderSide: const BorderSide(
                      color: Color(0xFFFF6B35),
                      width: 2,
                    ),
                  ),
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
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        side: BorderSide(color: Colors.grey[300]!),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        final code = verifyCodeController.text.trim();
                        if (code.length != 4) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('请输入四位数字'),
                              backgroundColor: Colors.red,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                          );
                          return;
                        }

                        // 验证手机号后四位
                        final lastFour =
                            phoneNumber.substring(phoneNumber.length - 4);
                        if (code != lastFour) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: const Text('手机号后四位不正确'),
                              backgroundColor: Colors.red,
                              behavior: SnackBarBehavior.floating,
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                            ),
                          );
                          return;
                        }

                        Navigator.pop(context);
                        // 核销成功，完成订单
                        await _updateOrderStatus(reservationId, 'complete');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                      ),
                      child: Text(
                        '确认核销结账',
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
                            '选择加菜',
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
            Container(
              width: 80.w,
              height: 80.w,
              decoration: BoxDecoration(
                color: Colors.grey[200],
                borderRadius: BorderRadius.circular(8.r),
                image: dish['image_url'] != null
                    ? DecorationImage(
                        image: NetworkImage(dish['image_url']),
                        fit: BoxFit.cover,
                      )
                    : null,
              ),
              child: dish['image_url'] == null
                  ? Icon(
                      Icons.restaurant,
                      size: 32.sp,
                      color: Colors.grey[400],
                    )
                  : null,
            ),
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

  /// 查看订单详情
  void _viewOrderDetail(Map<String, dynamic> order) {
    final statusInfo = _getStatusInfo(order['status'] ?? 'pending');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.85,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        child: Column(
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

            // 顶部标题栏
            Container(
              padding: EdgeInsets.fromLTRB(20.w, 16.h, 12.w, 16.h),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.grey[200]!, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '订单详情',
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),

            // 详情内容
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(20.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 订单状态 - 醒目卡片
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.all(16.w),
                      decoration: BoxDecoration(
                        color: statusInfo['color'].withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12.r),
                        border: Border.all(
                          color: statusInfo['color'].withOpacity(0.3),
                          width: 1.5,
                        ),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: EdgeInsets.all(8.w),
                            decoration: BoxDecoration(
                              color: statusInfo['color'].withOpacity(0.2),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              _getStatusIcon(order['status'] ?? 'pending'),
                              color: statusInfo['color'],
                              size: 24.sp,
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '订单状态',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                statusInfo['text'],
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.bold,
                                  color: statusInfo['color'],
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    SizedBox(height: 20.h),

                    // 订单编号
                    _buildDetailRow('订单编号', order['order_id'] ?? ''),

                    // 顾客姓名（带尾号）
                    _buildDetailRow(
                      '顾客姓名',
                      '${order['customer_name'] ?? '匿名用户'} (尾号 ${(order['customer_phone'] ?? '').length >= 4 ? (order['customer_phone'] ?? '').substring((order['customer_phone'] ?? '').length - 4) : '****'})',
                    ),

                    // 联系电话（可点击）
                    _buildPhoneRow('联系电话', order['customer_phone'] ?? ''),

                    // 预约时间（合并日期和时间）
                    _buildDetailRow(
                      '预约时间',
                      '${order['booking_date'] ?? ''} ${order['booking_time'] ?? ''}',
                    ),

                    // 用餐人数
                    _buildDetailRow('用餐人数', '${order['guest_count'] ?? 0}人'),

                    // 菜品列表
                    if (order['dishes'] != null &&
                        (order['dishes'] as List).isNotEmpty) ...[
                      SizedBox(height: 12.h),
                      Text(
                        '预定菜品',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      ...((order['dishes'] as List)
                          .map((dish) => _buildDishItemSimple(dish))
                          .toList()),

                      // 总金额
                      Divider(height: 24.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '菜品总额',
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '¥${order['total_amount']?.toStringAsFixed(2) ?? '0.00'}',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                        ],
                      ),
                      if (order['paid_amount'] != null &&
                          order['paid_amount'] > 0) ...[
                        SizedBox(height: 8.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '已支付',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                            Text(
                              '¥${order['paid_amount']?.toStringAsFixed(2) ?? '0.00'}',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ],
                      SizedBox(height: 16.h),
                    ],

                    if ((order['note'] ?? '').toString().isNotEmpty)
                      _buildDetailRow('备注信息', order['note'] ?? ''),

                    if ((order['user_remark'] ?? '').toString().isNotEmpty)
                      _buildDetailRow('用户备注', order['user_remark'] ?? ''),

                    if ((order['merchant_remark'] ?? '').toString().isNotEmpty)
                      _buildDetailRow('商家备注', order['merchant_remark'] ?? ''),

                    _buildDetailRow('下单时间', order['create_time'] ?? ''),
                  ],
                ),
              ),
            ),

            // 底部操作按钮区域（仅 verifying 状态显示）
            if (order['status'] == 'verifying')
              Container(
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(
                    top: BorderSide(color: Colors.grey[200]!, width: 1),
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, -2),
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
                    icon: const Icon(Icons.send, color: Colors.white),
                    label: Text(
                      '发送账单',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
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
      ),
    );
  }

  /// 获取状态图标
  IconData _getStatusIcon(String status) {
    switch (status) {
      case 'pending':
        return Icons.schedule;
      case 'confirmed':
        return Icons.check_circle_outline;
      case 'arrived':
        return Icons.person_pin_circle;
      case 'dining':
        return Icons.restaurant;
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

  /// 构建电话行（可点击）
  Widget _buildPhoneRow(String label, String phoneNumber) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: GestureDetector(
              onTap: () => _makePhoneCall(phoneNumber),
              child: Row(
                children: [
                  Icon(
                    Icons.phone_outlined,
                    size: 18.sp,
                    color: const Color(0xFF4CAF50),
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    phoneNumber,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: const Color(0xFF4CAF50),
                      fontWeight: FontWeight.w500,
                      decoration: TextDecoration.underline,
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

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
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
      ),
    );
  }

  Widget _buildDishItemSimple(Map<String, dynamic> dish) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          // 菜品图片
          Container(
            width: 50.w,
            height: 50.w,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(6.r),
            ),
            child: Icon(
              Icons.restaurant,
              size: 24.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(width: 12.w),

          // 菜品信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dish['dish_name'] ?? '未知菜品',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if ((dish['specifications'] ?? '').toString().isNotEmpty ||
                    (dish['remarks'] ?? '').toString().isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  Text(
                    [
                      if ((dish['specifications'] ?? '').toString().isNotEmpty)
                        dish['specifications'],
                      if ((dish['remarks'] ?? '').toString().isNotEmpty)
                        dish['remarks'],
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),

          SizedBox(width: 12.w),

          // 数量和价格
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'x${dish['quantity'] ?? 1}',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                '¥${(dish['unit_price'] ?? 0).toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: const Color(0xFFFF6B35),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Text(
          '订单管理',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
        actions: [
          // 右上角扫码按钮
          Container(
            margin: EdgeInsets.only(right: 16.w),
            child: IconButton(
              onPressed: () {
                // 跳转到扫码到店页面
                Get.toNamed(AppRoutes.qrScanner);
              },
              icon: Container(
                padding: EdgeInsets.all(8.w),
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
              tooltip: '扫码到店',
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
                  tabs: _tabLabels.map((label) => Tab(text: label)).toList(),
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
                  child: Text(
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
    final statusInfo = _getStatusInfo(order['status'] ?? 'pending');

    return Container(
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
                      Text(
                        order['order_id'] ?? '未知订单',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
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
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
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
            padding: EdgeInsets.all(16.w),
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
                        '${order['customer_name'] ?? '匿名用户'} (尾号 ${(order['customer_phone'] ?? '').length >= 4 ? (order['customer_phone'] ?? '').substring((order['customer_phone'] ?? '').length - 4) : '****'})',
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

                SizedBox(height: 12.h),

                // 预约时间
                Row(
                  children: [
                    Icon(Icons.access_time,
                        size: 20.sp, color: Colors.grey[600]),
                    SizedBox(width: 8.w),
                    Text(
                      '${order['booking_date'] ?? ''} ${order['booking_time'] ?? ''}',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 12.h),

                // 用餐人数
                Row(
                  children: [
                    Icon(Icons.people_outline,
                        size: 20.sp, color: Colors.grey[600]),
                    SizedBox(width: 8.w),
                    Text(
                      '${order['guest_count'] ?? 0}人',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),

                // 菜品预览（如果有）
                if (order['dishes'] != null &&
                    (order['dishes'] as List).isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 菜品列表（最多显示3个）
                      ...(order['dishes'] as List).take(3).map((dish) {
                        return Container(
                          width: 60.w,
                          margin: EdgeInsets.only(right: 12.w),
                          child: Column(
                            children: [
                              // 菜品图标
                              Container(
                                width: 50.w,
                                height: 50.w,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Icon(
                                  Icons.restaurant,
                                  size: 24.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                              SizedBox(height: 4.h),
                              // 菜品名称
                              Text(
                                dish['dish_name'] ?? '',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.grey[800],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                              // 数量
                              Text(
                                '× ${dish['quantity'] ?? 1} 份',
                                style: TextStyle(
                                  fontSize: 10.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),

                      // 显示还有更多菜品
                      if ((order['dishes'] as List).length > 3)
                        Container(
                          width: 60.w,
                          child: Column(
                            children: [
                              Container(
                                width: 50.w,
                                height: 50.w,
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Center(
                                  child: Text(
                                    '+${(order['dishes'] as List).length - 3}',
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                '更多',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],

                // 财务信息显示（仅在就餐中和待支付状态显示）
                if (order['status'] == 'dining' ||
                    order['status'] == 'verifying') ...[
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
                    (order['merchant_remark'] ?? '').toString().isNotEmpty) ...[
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
                      if ((order['user_remark'] ?? '').toString().isNotEmpty &&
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

          // 操作按钮
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // 查看详情按钮
                OutlinedButton(
                  onPressed: () => _viewOrderDetail(order),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.grey[300]!),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  ),
                  child: Text(
                    '查看详情',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.black87,
                    ),
                  ),
                ),

                // 已确认状态显示加菜和到店按钮（需要订单管理权限）
                if (order['status'] == 'confirmed' &&
                    PermissionHelper.canConfirmOrder()) ...[
                  SizedBox(width: 8.w),
                  OutlinedButton.icon(
                    onPressed: () => _addDishes(order['id'], order['order_id']),
                    icon: Icon(
                      Icons.add_circle_outline,
                      size: 18.sp,
                      color: const Color(0xFF2196F3),
                    ),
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
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    ),
                  ),
                  SizedBox(width: 8.w),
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
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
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

                // 已到店状态显示加菜按钮（等待点菜）（需要订单管理权限）
                if (order['status'] == 'arrived' &&
                    PermissionHelper.canConfirmOrder()) ...[
                  SizedBox(width: 8.w),
                  ElevatedButton.icon(
                    onPressed: () => _addDishes(order['id'], order['order_id']),
                    icon: Icon(
                      Icons.restaurant_menu,
                      size: 18.sp,
                      color: Colors.white,
                    ),
                    label: Text(
                      '点菜',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.white,
                      ),
                    ),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      elevation: 0,
                    ),
                  ),
                ],

                // 就餐中状态显示加菜和核销按钮（需要订单管理权限）
                if (order['status'] == 'dining' &&
                    PermissionHelper.canConfirmOrder()) ...[
                  SizedBox(width: 8.w),
                  OutlinedButton.icon(
                    onPressed: () => _addDishes(order['id'], order['order_id']),
                    icon: Icon(
                      Icons.add_circle_outline,
                      size: 18.sp,
                      color: const Color(0xFF2196F3),
                    ),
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
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  // 根据后端返回的action_button字段动态显示按钮
                  ElevatedButton(
                    onPressed: () {
                      final actionButton = order['action_button'];
                      if (actionButton != null &&
                          actionButton['type'] == 'complete') {
                        // 完成订单
                        _completeOrder(order['id'], order['order_id']);
                      } else {
                        // 发送账单
                        _sendBill(order['id'], order['order_id']);
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      elevation: 0,
                    ),
                    child: Text(
                      // 动态显示按钮文字
                      order['action_button'] != null &&
                              order['action_button']['text'] != null
                          ? order['action_button']['text']
                          : '发送账单',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ],

                // 核销中状态显示发送账单按钮（需要订单管理权限）
                if (order['status'] == 'verifying' &&
                    PermissionHelper.canConfirmOrder()) ...[
                  SizedBox(width: 8.w),
                  ElevatedButton.icon(
                    onPressed: () => _resendBillNotification(order),
                    icon: const Icon(Icons.send, size: 18),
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
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                      elevation: 0,
                    ),
                  ),
                ],

                // 待确认状态显示操作按钮（需要订单管理权限）
                if (order['status'] == 'pending' &&
                    PermissionHelper.canConfirmOrder()) ...[
                  SizedBox(width: 8.w),
                  OutlinedButton(
                    onPressed: () =>
                        _rejectOrder(order['id'], order['order_id']),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFF5252)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    ),
                    child: Text(
                      '拒绝',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: const Color(0xFFFF5252),
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  ElevatedButton(
                    onPressed: () =>
                        _confirmOrder(order['id'], order['order_id']),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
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

                // 无订单管理权限提示（只有在订单需要操作时显示）
                if (!PermissionHelper.canConfirmOrder() &&
                    ['pending', 'confirmed', 'arrived', 'dining', 'verifying']
                        .contains(order['status'])) ...[
                  SizedBox(width: 8.w),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: Colors.orange[200]!, width: 1),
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
                  Spacer(),
                  Text(
                    '订单号：${order['order_id'] ?? ''}',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[600],
                      fontFamily: 'monospace',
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
}

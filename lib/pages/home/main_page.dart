import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'dart:convert';
import 'dart:async';
import 'home_tab_page.dart';
import '../order/order_list_page.dart';
import '../shop/store_tags_page.dart';
import '../settings/settings_page.dart';
import '../../controllers/notification_badge_controller.dart';
import '../../services/merchant_websocket_service.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../../utils/permission_helper.dart';
import 'package:vibration/vibration.dart';

class MainPage extends StatefulWidget {
  const MainPage({super.key});

  @override
  State<MainPage> createState() => _MainPageState();
}

class _MainPageState extends State<MainPage> {
  int _currentIndex = 0;

  // 订单页面的GlobalKey，用于调用刷新方法
  final GlobalKey<State<OrderListPage>> _orderPageKey =
      GlobalKey<State<OrderListPage>>();

  // 首页的GlobalKey，用于调用刷新方法
  final GlobalKey<State<HomeTabPage>> _homePageKey =
      GlobalKey<State<HomeTabPage>>();

  late final List<Widget> _pages;

  // 徽标控制器
  final NotificationBadgeController _badgeController =
      NotificationBadgeController();

  // 全局 WebSocket 服务（在 MainPage 层级管理）
  final MerchantWebSocketService _wsService = MerchantWebSocketService();
  StreamSubscription? _newOrderSubscription;
  StreamSubscription? _verificationCompleteSubscription;
  StreamSubscription? _fullPaymentCompleteSubscription;
  StreamSubscription? _complaintSubscription;
  StreamSubscription? _tagAuditSubscription;

  // API服务
  final ApiService _apiService = ApiService();

  // 通知设置
  bool _vibrationEnabled = false;
  bool _soundEnabled = false;
  bool _notificationEnabled = false;

  @override
  void initState() {
    super.initState();
    _pages = [
      HomeTabPage(
        key: _homePageKey,
        onSwitchToOrderTab: switchToOrderTab,
      ),
      OrderListPage(
        key: _orderPageKey,
        badgeController: _badgeController,
        wsService: _wsService, // 传递共享的 WebSocket 服务
      ),
      // const ShopInfoPage(),
      // const DataPage(),
      const SettingsPage(),
    ];

    // 初始化 WebSocket 连接
    _initWebSocket();

    // 加载通知设置
    _loadNotificationSettings();

    // 加载动态权限配置
    _loadDynamicPermissions();
  }

  /// 加载动态权限配置
  Future<void> _loadDynamicPermissions() async {
    try {
      await PermissionHelper.loadDynamicPermissions();
    } catch (e) {
      print('❌ [主页] 加载动态权限失败: $e');
    }
  }

  /// 初始化 WebSocket 连接
  Future<void> _initWebSocket() async {
    try {
      // 获取餐厅信息
      final prefs = await SharedPreferences.getInstance();
      final restaurantInfoStr = prefs.getString('selected_restaurant');

      if (restaurantInfoStr != null) {
        final restaurantInfo = jsonDecode(restaurantInfoStr);
        final restaurantId = restaurantInfo['id'] as int;

        print('🔌 [MainPage] 连接商家 WebSocket - 餐厅ID: $restaurantId');

        // 连接 WebSocket
        await _wsService.connect(restaurantId);

        // 监听新订单事件
        _newOrderSubscription = _wsService.newOrderStream.listen((data) {
          print('🆕 [MainPage] 收到新订单事件: $data');
          _handleNewOrder();
        });

        // 监听核销完成事件
        _verificationCompleteSubscription =
            _wsService.verificationCompleteStream.listen((data) {
          print('🔔 [MainPage] 收到核销完成事件: $data');
          _handleVerificationComplete();
        });

        // 监听用户全款支付完成事件
        _fullPaymentCompleteSubscription =
            _wsService.fullPaymentCompleteStream.listen((data) {
          print('💰 [MainPage] 收到用户全款支付完成事件: $data');
          _handleFullPaymentComplete(data);
        });

        // 监听用户投诉事件
        _complaintSubscription = _wsService.complaintStream.listen((data) {
          print('🚨 [MainPage] 收到用户投诉事件: $data');
          _handleComplaint(data);
        });

        // 监听标签审核通知事件
        _tagAuditSubscription =
            _wsService.tagAuditNotificationStream.listen((data) {
          print('🎉 [MainPage] 收到标签审核通知事件: $data');
          _showTagAuditPopup(
            data['title'] ?? '🎉 您有1条新的审核结果',
            data['content'] ?? '已审核通过',
          );
        });

        // 刚上线/打开主页时，调用接口检查离线标签是否通过并弹出
        _checkTagAuditStatusOnline();

        // 初始化徽标数量：延迟等待订单页面加载完成
        Future.delayed(const Duration(milliseconds: 1000), () {
          if (mounted) {
            _updateBadgeCount();
          }
        });
      }
    } catch (e) {
      print('❌ [MainPage] 初始化 WebSocket 失败: $e');
    }
  }

  /// 加载通知设置
  Future<void> _loadNotificationSettings() async {
    try {
      print('📱 [MainPage] 加载通知设置...');
      final response = await _apiService.get(ApiConfig.getNotificationSettings);

      if (response.data['success'] == true) {
        final data = response.data['data'];
        setState(() {
          _vibrationEnabled = data['vibrate_enabled'] ?? false;
          _soundEnabled = data['sound_enabled'] ?? false;
          _notificationEnabled = data['notification_enabled'] ?? false;
        });
        print(
            '✅ [MainPage] 通知设置加载成功 - 震动: $_vibrationEnabled, 铃声: $_soundEnabled, 通知: $_notificationEnabled');
      } else {
        print('❌ [MainPage] 加载通知设置失败: ${response.data['message']}');
      }
    } catch (e) {
      print('❌ [MainPage] 加载通知设置异常: $e');
    }
  }

  /// 触发震动
  Future<void> _triggerVibration() async {
    if (!_vibrationEnabled) {
      print('📳 [商家WS] 震动设置已关闭 (待处理订单: ${_badgeController.orderBadgeCount})');
      return;
    }

    try {
      print('📳 [商家WS] 触发震动提醒 (待处理订单: ${_badgeController.orderBadgeCount})');

      // 震动功能的实现代码
      // 检查设备是否支持震动
      bool? hasVibrator = await Vibration.hasVibrator();
      if (hasVibrator == true) {
        // 震动模式：短震-停顿-短震-停顿-长震
        await Vibration.vibrate(pattern: [0, 200, 100, 200, 100, 500]);
        print('📳 [商家WS] 震动已触发 - 模式: 短震-短震-长震');
      } else {
        print('⚠️ [商家WS] 设备不支持震动功能');
      }
    } catch (e) {
      print('❌ [商家WS] 震动执行失败: $e');
    }
  }

  /// 更新徽标数量
  void _updateBadgeCount() {
    final orderPageState = _orderPageKey.currentState;
    if (orderPageState != null && orderPageState.mounted) {
      print('📊 [MainPage] 从订单页面获取徽标数量');
      // 如果订单页面已加载，触发刷新（会自动更新徽标）
      (orderPageState as dynamic).refreshOrdersFromWebSocket();
    } else {
      print('⚠️ [MainPage] 订单页面未加载，徽标将在页面加载时更新');
    }
  }

  /// 处理新订单事件
  void _handleNewOrder() {
    print('📥 [MainPage] 处理新订单事件');

    // 通知订单页面刷新数据（无论是否已加载）
    final orderPageState = _orderPageKey.currentState;
    if (orderPageState != null && orderPageState.mounted) {
      print('📱 [MainPage] 订单页面已加载，通知刷新');
      (orderPageState as dynamic).refreshOrdersFromWebSocket();
    } else {
      print('📱 [MainPage] 订单页面未加载，直接增加徽标');
      // 订单页面未加载，直接增加徽标数量（新订单一定是待处理的）
      _badgeController.incrementOrderBadge();
      print('📊 [MainPage] 徽标已更新: ${_badgeController.orderBadgeCount}');
    }

    // 触发震动（如果开启了震动设置）
    _triggerVibration();

    // 显示全局通知
    _showGlobalNotification('您有新的订单！', Icons.notifications_active);
  }

  /// 处理用户全款支付完成事件
  void _handleFullPaymentComplete(Map<String, dynamic> data) {
    print('💰 [MainPage] 处理全款支付完成事件');

    // 通知订单页面刷新数据
    final orderPageState = _orderPageKey.currentState;
    if (orderPageState != null && orderPageState.mounted) {
      (orderPageState as dynamic).refreshOrdersFromWebSocket();
    }

    if (!mounted) return;

    final customerName = (data['customer_name'] ?? '顾客').toString();
    final orderId = (data['order_id'] ?? '').toString();
    final tableNumber = (data['table_number'] ?? '').toString();
    final paidAmount = (data['paid_amount'] ?? 0.0) is num
        ? (data['paid_amount'] as num).toDouble()
        : 0.0;
    final finalAmount = (data['final_amount'] ?? 0.0) is num
        ? (data['final_amount'] as num).toDouble()
        : 0.0;
    final remainingAmount = (data['remaining_amount'] ?? 0.0) is num
        ? (data['remaining_amount'] as num).toDouble()
        : 0.0;
    final newStatus = (data['new_status'] ?? 'paid').toString();
    final isFullyPaid = newStatus == 'paid' || remainingAmount <= 0.01;
    final rawItems = data['items'];
    final List<Map<String, dynamic>> items = (rawItems is List)
        ? rawItems.whereType<Map<String, dynamic>>().toList()
        : [];

    // 播放支付提示音
    _wsService.playPaymentSound();

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(ctx).size.height * 0.82,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // ── 顶部渐变标题栏 ──
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: isFullyPaid
                        ? const [Color(0xFF43A047), Color(0xFF1B5E20)]
                        : const [Color(0xFFFF7043), Color(0xFFE64A19)],
                  ),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(20)),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 48,
                      height: 48,
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        shape: BoxShape.circle,
                      ),
                      child: const Icon(Icons.payments_outlined,
                          color: Colors.white, size: 26),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            isFullyPaid ? '用户已全额付款' : '用户已支付部分款项',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            isFullyPaid
                                ? '$customerName 已完成全额结账'
                                : '$customerName 已付 ¥${paidAmount.toStringAsFixed(2)}，剩余 ¥${remainingAmount.toStringAsFixed(2)}',
                            style: TextStyle(
                              color: Colors.white.withOpacity(0.85),
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // ── 可滚动内容区 ──
              Flexible(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 订单概要行（订单号 + 桌号）
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          color: Colors.grey[50],
                          borderRadius: BorderRadius.circular(12),
                          border:
                              Border.all(color: Colors.grey[200]!, width: 1),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: _infoCell(
                                icon: Icons.receipt_long_outlined,
                                label: '订单编号',
                                value: orderId.length > 14
                                    ? '…${orderId.substring(orderId.length - 14)}'
                                    : orderId,
                              ),
                            ),
                            if (tableNumber.isNotEmpty) ...[
                              Container(
                                width: 1,
                                height: 36,
                                color: Colors.grey[300],
                                margin:
                                    const EdgeInsets.symmetric(horizontal: 12),
                              ),
                              Expanded(
                                child: _infoCell(
                                  icon: Icons.table_restaurant_outlined,
                                  label: '桌号',
                                  value: tableNumber,
                                  valueStyle: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.bold,
                                    color: Color(0xFF1565C0),
                                  ),
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),

                      if (items.isNotEmpty) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            const Icon(Icons.restaurant_menu,
                                size: 16, color: Color(0xFF43A047)),
                            const SizedBox(width: 6),
                            const Text(
                              '菜品明细',
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.bold,
                                color: Color(0xFF333333),
                              ),
                            ),
                            const Spacer(),
                            Text(
                              '共 ${items.length} 种',
                              style: TextStyle(
                                  fontSize: 12, color: Colors.grey[500]),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        Container(
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            border:
                                Border.all(color: Colors.grey[200]!, width: 1),
                          ),
                          child: Column(
                            children: List.generate(items.length, (i) {
                              final item = items[i];
                              final name = (item['dish_name'] ?? '').toString();
                              final qty = item['quantity'] ?? 0;
                              final price = (item['unit_price'] ?? 0.0) is num
                                  ? (item['unit_price'] as num).toDouble()
                                  : 0.0;
                              final sub = (item['subtotal'] ?? 0.0) is num
                                  ? (item['subtotal'] as num).toDouble()
                                  : 0.0;
                              final spec =
                                  (item['specifications'] ?? '').toString();
                              final isLast = i == items.length - 1;
                              return Column(
                                children: [
                                  Padding(
                                    padding: const EdgeInsets.symmetric(
                                        horizontal: 14, vertical: 10),
                                    child: Row(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Container(
                                          width: 22,
                                          height: 22,
                                          alignment: Alignment.center,
                                          decoration: BoxDecoration(
                                            color: const Color(0xFF43A047)
                                                .withOpacity(0.12),
                                            shape: BoxShape.circle,
                                          ),
                                          child: Text(
                                            '${i + 1}',
                                            style: const TextStyle(
                                              fontSize: 11,
                                              fontWeight: FontWeight.bold,
                                              color: Color(0xFF2E7D32),
                                            ),
                                          ),
                                        ),
                                        const SizedBox(width: 10),
                                        Expanded(
                                          child: Column(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              Text(
                                                name,
                                                style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w600,
                                                  color: Color(0xFF212121),
                                                ),
                                              ),
                                              if (spec.isNotEmpty)
                                                Padding(
                                                  padding:
                                                      const EdgeInsets.only(
                                                          top: 2),
                                                  child: Text(
                                                    spec,
                                                    style: TextStyle(
                                                      fontSize: 11,
                                                      color: Colors.grey[500],
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                        const SizedBox(width: 8),
                                        Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.end,
                                          children: [
                                            Text(
                                              '¥${sub.toStringAsFixed(2)}',
                                              style: const TextStyle(
                                                fontSize: 14,
                                                fontWeight: FontWeight.bold,
                                                color: Color(0xFF212121),
                                              ),
                                            ),
                                            Text(
                                              '×$qty @ ¥${price.toStringAsFixed(2)}',
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: Colors.grey[500],
                                              ),
                                            ),
                                          ],
                                        ),
                                      ],
                                    ),
                                  ),
                                  if (!isLast)
                                    Divider(
                                        height: 1,
                                        indent: 46,
                                        color: Colors.grey[100]),
                                ],
                              );
                            }),
                          ),
                        ),
                      ],

                      const SizedBox(height: 16),

                      // 金额汇总
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: isFullyPaid
                                ? const [Color(0xFFE8F5E9), Color(0xFFF1F8E9)]
                                : const [Color(0xFFFFF8E1), Color(0xFFFFF3E0)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                              color: isFullyPaid
                                  ? const Color(0xFFA5D6A7)
                                  : const Color(0xFFFFCC80),
                              width: 1),
                        ),
                        child: Column(
                          children: [
                            if (finalAmount > 0 &&
                                (finalAmount - paidAmount).abs() > 0.01) ...[
                              _amountRow(
                                label: '订单总额',
                                value: '¥${finalAmount.toStringAsFixed(2)}',
                                labelColor: Colors.grey[600]!,
                                valueColor: Colors.grey[700]!,
                                valueFontSize: 14,
                                bold: false,
                              ),
                              const SizedBox(height: 8),
                            ],
                            _amountRow(
                              label: isFullyPaid ? '实收金额' : '本次支付',
                              value: '¥${paidAmount.toStringAsFixed(2)}',
                              labelColor: Colors.grey[700]!,
                              valueColor: isFullyPaid
                                  ? const Color(0xFF2E7D32)
                                  : const Color(0xFFE65100),
                              valueFontSize: 22,
                              bold: true,
                            ),
                            if (!isFullyPaid && remainingAmount > 0.01) ...[
                              const SizedBox(height: 8),
                              _amountRow(
                                label: '剩余待付',
                                value: '¥${remainingAmount.toStringAsFixed(2)}',
                                labelColor: Colors.orange[700]!,
                                valueColor: Colors.orange[800]!,
                                valueFontSize: 16,
                                bold: true,
                              ),
                            ],
                          ],
                        ),
                      ),

                      const SizedBox(height: 20),
                    ],
                  ),
                ),
              ),

              // ── 底部按钮 ──
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 20),
                child: SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () => Navigator.of(ctx).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: isFullyPaid
                          ? const Color(0xFF43A047)
                          : const Color(0xFFE65100),
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                      elevation: 0,
                    ),
                    child: const Text(
                      '知道了',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 信息格子（图标 + 标签 + 值）
  Widget _infoCell({
    required IconData icon,
    required String label,
    required String value,
    TextStyle? valueStyle,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Icon(icon, size: 15, color: Colors.grey[500]),
        const SizedBox(width: 6),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: TextStyle(fontSize: 11, color: Colors.grey[500])),
              const SizedBox(height: 2),
              Text(
                value,
                style: valueStyle ??
                    const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFF212121)),
                overflow: TextOverflow.ellipsis,
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 金额行
  Widget _amountRow({
    required String label,
    required String value,
    required Color labelColor,
    required Color valueColor,
    required double valueFontSize,
    required bool bold,
  }) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(fontSize: 13, color: labelColor)),
        Text(
          value,
          style: TextStyle(
            fontSize: valueFontSize,
            fontWeight: bold ? FontWeight.bold : FontWeight.normal,
            color: valueColor,
          ),
        ),
      ],
    );
  }

  /// 处理用户投诉事件
  void _handleComplaint(Map<String, dynamic> data) {
    print('🚨 [MainPage] 处理投诉事件');
    // 通知首页增加投诉计数
    final homePageState = _homePageKey.currentState;
    if (homePageState != null && homePageState.mounted) {
      (homePageState as dynamic).onNewComplaint(data);
    }
  }

  /// 处理核销完成事件
  void _handleVerificationComplete() {
    print('✅ [MainPage] 处理核销完成事件');

    // 通知订单页面刷新数据
    final orderPageState = _orderPageKey.currentState;
    if (orderPageState != null && orderPageState.mounted) {
      print('📱 [MainPage] 通知订单页面刷新');
      (orderPageState as dynamic).refreshOrdersFromWebSocket();
    }

    // 显示全局通知
    _showGlobalNotification('订单支付完成！', Icons.check_circle);
  }

  /// 切换到订单页面并指定内部标签
  void switchToOrderTab({int? orderTabIndex}) {
    setState(() => _currentIndex = 1);

    // 等待界面更新后再切换订单页面内部标签
    if (orderTabIndex != null) {
      Future.delayed(const Duration(milliseconds: 100), () {
        final orderPageState = _orderPageKey.currentState;
        if (orderPageState != null && orderPageState.mounted) {
          (orderPageState as dynamic).switchToTab(orderTabIndex);
        }
      });
    }
  }

  /// 显示全局通知
  void _showGlobalNotification(String message, IconData icon) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(
          children: [
            Icon(icon, color: Colors.white),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                message,
                style: const TextStyle(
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
            // 切换到订单 Tab
            setState(() => _currentIndex = 1);
          },
        ),
      ),
    );
  }

  Future<void> _checkTagAuditStatusOnline() async {
    try {
      final response =
          await _apiService.get('${ApiConfig.storeTags}audit-status/');
      if (response.data['code'] == 200) {
        final data = response.data['data'];
        if (data != null && data['has_unread'] == true) {
          final list = List<dynamic>.from(data['notifications'] ?? []);
          for (var item in list) {
            _showTagAuditPopup(
              item['title'] ?? '🎉 您有1条新的审核结果',
              item['content'] ?? '已审核通过',
            );
          }
        }
      }
    } catch (e) {
      print('❌ [MainPage] 检查离线标签审核结果失败: $e');
    }
  }

  void _showTagAuditPopup(String title, String content) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          backgroundColor: Colors.transparent,
          elevation: 0,
          child: Container(
            width: 280.w,
            padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 24.h),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.15),
                  blurRadius: 15,
                  spreadRadius: 0,
                  offset: const Offset(0, 5),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 12.h),
                Text(
                  content,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: const Color(0xFF4CAF50), // 审核通过显示绿色，符合设计需求
                    fontWeight: FontWeight.w500,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 24.h),
                SizedBox(
                  width: double.infinity,
                  height: 40.h,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.of(context).pop();
                      // 跳转到标签页查看
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const StoreTagsPage(),
                        ),
                      );
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFFB21A),
                      foregroundColor: Colors.black,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                    ),
                    child: Text(
                      '查看',
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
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

  @override
  void dispose() {
    _newOrderSubscription?.cancel();
    _verificationCompleteSubscription?.cancel();
    _fullPaymentCompleteSubscription?.cancel();
    _complaintSubscription?.cancel();
    _tagAuditSubscription?.cancel();
    _wsService.dispose();
    _badgeController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(
        index: _currentIndex,
        children: _pages,
      ),
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) {
          setState(() => _currentIndex = index);

          // 如果点击首页tab，刷新首页数据
          if (index == 0) {
            final homePageState = _homePageKey.currentState;
            if (homePageState != null && homePageState.mounted) {
              (homePageState as dynamic).refreshAllData();
            }
          }
          // 如果点击订单tab，刷新订单数据
          if (index == 1) {
            final orderPageState = _orderPageKey.currentState;
            if (orderPageState != null && orderPageState.mounted) {
              // 使用dynamic类型来调用refreshOrders方法
              (orderPageState as dynamic).refreshOrders();
            }
          }
        },
        type: BottomNavigationBarType.fixed,
        selectedItemColor: const Color(0xFFFF6B35),
        unselectedItemColor: Colors.grey,
        selectedFontSize: 12,
        unselectedFontSize: 12,
        items: [
          const BottomNavigationBarItem(
            icon: Icon(Icons.home_outlined),
            activeIcon: Icon(Icons.home),
            label: '首页',
          ),
          BottomNavigationBarItem(
            icon: ListenableBuilder(
              listenable: _badgeController,
              builder: (context, child) {
                return Badge(
                  label: Text(_badgeController.orderBadgeCount.toString()),
                  isLabelVisible: _badgeController.orderBadgeCount > 0,
                  backgroundColor: Colors.red,
                  textColor: Colors.white,
                  child: const Icon(Icons.receipt_long_outlined),
                );
              },
            ),
            activeIcon: ListenableBuilder(
              listenable: _badgeController,
              builder: (context, child) {
                return Badge(
                  label: Text(_badgeController.orderBadgeCount.toString()),
                  isLabelVisible: _badgeController.orderBadgeCount > 0,
                  backgroundColor: Colors.red,
                  textColor: Colors.white,
                  child: const Icon(Icons.receipt_long),
                );
              },
            ),
            label: '订单',
          ),
          // const BottomNavigationBarItem(
          //   icon: Icon(Icons.store_outlined),
          //   activeIcon: Icon(Icons.store),
          //   label: '店铺',
          // ),
          // const BottomNavigationBarItem(
          //   icon: Icon(Icons.bar_chart_outlined),
          //   activeIcon: Icon(Icons.bar_chart),
          //   label: '数据',
          // ),
          const BottomNavigationBarItem(
            icon: Icon(Icons.person_outline),
            activeIcon: Icon(Icons.person),
            label: '我的',
          ),
        ],
      ),
    );
  }
}

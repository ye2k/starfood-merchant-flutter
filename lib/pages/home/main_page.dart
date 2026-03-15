import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import 'dart:async';
import 'home_tab_page.dart';
import '../order/order_list_page.dart';
import '../shop/shop_info_page.dart';
import '../data/data_page.dart';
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

  @override
  void dispose() {
    _newOrderSubscription?.cancel();
    _verificationCompleteSubscription?.cancel();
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

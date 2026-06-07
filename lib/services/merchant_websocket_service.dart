import 'dart:async';
import 'dart:convert';
import 'package:web_socket_channel/web_socket_channel.dart';
import 'package:web_socket_channel/status.dart' as status;
import 'package:audioplayers/audioplayers.dart';
import '../config/api_config.dart';

/// 商家端 WebSocket 服务
/// 用于接收订单核销完成通知
class MerchantWebSocketService {
  WebSocketChannel? _channel;
  Timer? _pollingTimer;
  bool _isConnected = false;
  bool _isPolling = false;
  int? _restaurantId;

  // 音频播放器
  final AudioPlayer _audioPlayer = AudioPlayer();

  // 新订单提示音定时器
  Timer? _soundReminderTimer;
  // 当前待处理的订单ID列表
  final Set<int> _pendingOrderIds = {};

  // ignore: unused_field
  static const Duration _pollingInterval =
      Duration(seconds: 5); // 每5秒轮询一次（保留给将来的轮询功能）

  // 核销完成事件流
  final StreamController<Map<String, dynamic>> _verificationCompleteController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get verificationCompleteStream =>
      _verificationCompleteController.stream;

  // 新订单事件流
  final StreamController<Map<String, dynamic>> _newOrderController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get newOrderStream => _newOrderController.stream;

  // 用户全款支付完成事件流
  final StreamController<Map<String, dynamic>> _fullPaymentCompleteController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get fullPaymentCompleteStream =>
      _fullPaymentCompleteController.stream;

  // 用户投诉事件流
  final StreamController<Map<String, dynamic>> _complaintController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get complaintStream =>
      _complaintController.stream;

  // 投诉5分钟截止警告流
  final StreamController<Map<String, dynamic>> _complaint5minWarningController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get complaint5minWarningStream =>
      _complaint5minWarningController.stream;

  // 标签审核结果事件流
  final StreamController<Map<String, dynamic>> _tagAuditNotificationController =
      StreamController<Map<String, dynamic>>.broadcast();

  Stream<Map<String, dynamic>> get tagAuditNotificationStream =>
      _tagAuditNotificationController.stream;

  /// 连接到商家 WebSocket
  /// [restaurantId] 餐厅 ID
  Future<void> connect(int restaurantId) async {
    if (_isConnected) {
      print('🔌 [商家WS] 已连接，跳过重复连接');
      return;
    }

    try {
      _restaurantId = restaurantId;
      print('🔌 [商家WS] 准备连接 - 餐厅ID: $restaurantId');

      // 构建 WebSocket URL
      final wsUrl = '${ApiConfig.websocketUrl}/merchant/$restaurantId/';
      print('🔌 [商家WS] WebSocket URL: $wsUrl');

      // 创建 WebSocket 连接
      _channel = WebSocketChannel.connect(Uri.parse(wsUrl));

      print('✅ [商家WS] WebSocket 连接成功');
      _isConnected = true;
      _stopPolling(); // 连接成功后停止轮询

      // 监听消息
      _channel!.stream.listen(
        _handleMessage,
        onError: (error) {
          print('❌ [商家WS] WebSocket 错误: $error');
          _isConnected = false;
          _startPolling(); // WebSocket 失败，启动短轮询
        },
        onDone: () {
          print('🔌 [商家WS] WebSocket 连接关闭');
          _isConnected = false;
          _startPolling(); // WebSocket 关闭，启动短轮询
        },
        cancelOnError: false,
      );
    } catch (e, stackTrace) {
      print('❌ [商家WS] 连接失败: $e');
      print('堆栈: $stackTrace');
      _isConnected = false;
      _startPolling(); // 连接失败，启动短轮询
    }
  }

  /// 启动短轮询（WebSocket 降级方案）
  void _startPolling() {
    // ⚠️ 临时禁用轮询 - 商家端主要依赖 WebSocket 推送
    // 如果需要启用轮询功能，请先实现 _pollOrderStatus() 的 API 调用逻辑
    print('⚠️ [商家Polling] 轮询功能已禁用，请确保 WebSocket 连接正常');
    return;
  }

  /// 停止短轮询
  void _stopPolling() {
    if (!_isPolling) return;

    print('⏹️ [商家Polling] 停止短轮询');
    _isPolling = false;
    _pollingTimer?.cancel();
    _pollingTimer = null;
  }

  /// 处理 WebSocket 消息
  void _handleMessage(dynamic message) {
    try {
      print('📩 [商家WS] 收到消息: $message');

      final data = jsonDecode(message);
      final eventType = data['type'] as String?;

      if (eventType == 'verification_complete_event') {
        print('🎉 [商家WS] 收到核销完成事件');
        _verificationCompleteController.add(data);
      } else if (eventType == 'new_reservation_event' ||
          eventType == 'new_order_event') {
        print('🆕 [商家WS] 收到新订单事件');
        final orderId = data['reservation_id'] as int?;
        if (orderId != null) {
          _pendingOrderIds.add(orderId);
          print(
              '📝 [商家WS] 添加待处理订单: $orderId, 当前待处理: ${_pendingOrderIds.length}');
        }
        _newOrderController.add(data);
        // 播放新订单提示音并启动重复提醒
        _startNewOrderSoundReminder();
      } else if (eventType == 'full_payment_complete_event') {
        print('💰 [商家WS] 收到用户全款支付完成事件');
        _fullPaymentCompleteController.add(data);
      } else if (eventType == 'complaint_event') {
        print('🚨 [商家WS] 收到用户投诉事件');
        _complaintController.add(data);
      } else if (eventType == 'complaint_5min_warning_event') {
        print('⚠️ [商家WS] 收到投诉5分钟截止警告');
        _complaint5minWarningController.add(data);
      } else if (eventType == 'tag_audit_notification') {
        print('🎉 [商家WS] 收到标签申请审核结果通知: $data');
        _tagAuditNotificationController.add(data);
      }
    } catch (e) {
      print('❌ [商家WS] 处理消息失败: $e');
    }
  }

  /// 启动新订单提示音重复播放
  void _startNewOrderSoundReminder() {
    // 如果已有待处理订单，不重复启动定时器
    if (_soundReminderTimer != null && _soundReminderTimer!.isActive) {
      print('🔔 [商家WS] 提示音定时器已运行');
      return;
    }

    // 立即播放一次
    _playNewOrderSound();

    // 启动定时器，每5秒播放一次
    _soundReminderTimer = Timer.periodic(const Duration(seconds: 5), (timer) {
      if (_pendingOrderIds.isEmpty) {
        print('✅ [商家WS] 没有待处理订单，停止提示音');
        _stopNewOrderSoundReminder();
      } else {
        print('🔔 [商家WS] 重复播放提示音 (待处理订单: ${_pendingOrderIds.length})');
        _playNewOrderSound();
      }
    });

    print('⏰ [商家WS] 启动提示音定时器 (每5秒)');
  }

  /// 播放新订单提示音
  Future<void> _playNewOrderSound() async {
    try {
      await _audioPlayer.play(AssetSource('audio/dingdan.wav'));
    } catch (e) {
      print('❌ [商家WS] 播放音频失败: $e');
    }
  }

  /// 播放支付完成提示音（公开方法，供 MainPage 调用）
  Future<void> playPaymentSound() async {
    try {
      await _audioPlayer.play(AssetSource('audio/dingdan.wav'));
    } catch (e) {
      print('❌ [商家WS] 播放支付提示音失败: $e');
    }
  }

  /// 停止新订单提示音重复播放
  void _stopNewOrderSoundReminder() {
    if (_soundReminderTimer != null) {
      _soundReminderTimer!.cancel();
      _soundReminderTimer = null;
      print('⏹️ [商家WS] 停止提示音定时器');
    }
  }

  /// 标记订单已处理（确认或拒绝）
  void markOrderAsHandled(int orderId) {
    if (_pendingOrderIds.remove(orderId)) {
      print('✅ [商家WS] 订单 $orderId 已处理，剩余待处理: ${_pendingOrderIds.length}');

      // 如果没有待处理订单了，停止提示音
      if (_pendingOrderIds.isEmpty) {
        _stopNewOrderSoundReminder();
      }
    }
  }

  /// 断开连接
  void disconnect() {
    if (_channel != null) {
      print('🔌 [商家WS] 断开连接');
      _channel?.sink.close(status.goingAway);
      _channel = null;
      _isConnected = false;
    }
    _stopPolling();
    _stopNewOrderSoundReminder();
  }

  /// 是否已连接
  bool get isConnected => _isConnected;

  /// 销毁资源
  void dispose() {
    disconnect();
    _stopPolling();
    _stopNewOrderSoundReminder();
    _pendingOrderIds.clear();
    _audioPlayer.dispose();
    _verificationCompleteController.close();
    _newOrderController.close();
    _fullPaymentCompleteController.close();
    _complaintController.close();
    _complaint5minWarningController.close();
    _tagAuditNotificationController.close();
  }
}

class ApiConfig {
  // 基础URL - 根据环境切换
  // static const String baseUrl = 'http://127.0.0.1:8000';
  static const baseUrl = 'http://192.168.1.101:8002/api/v1';
  // static const baseUrl = 'http://192.168.1.101:8002/api/v1';

  // WebSocket URL - 商家端订单通知
  // static const String websocketUrl = 'ws://192.168.1.101:8002/ws';
  static const String websocketUrl = 'ws://192.168.1.101:8002/ws';
  // 认证相关API - 复用用户端接口
  static const String merchantLogin = '/user/login/'; // 密码登录
  static const String merchantPhoneLogin = '/user/login/'; // 手机验证码登录（复用登录接口）
  static const String merchantRegister = '/user/register/'; // 商户注册
  static const String sendSmsCode = '/user/auth/sms/send/'; // 发送验证码
  static const String resetPassword = '/user/reset-password/'; // 重置密码
  static const String merchantInfo = '/user/info/'; // 商户信息

  // 商户申请相关
  static const String merchantApplications =
      '/platform/merchant-applications/'; // 申请列表基础路径
  static const String merchantApplication =
      '/platform/merchant-applications/'; // 创建申请
  static const String myApplications =
      '/platform/merchant-applications/my_applications/';
  static const String currentStatus =
      '/platform/merchant-applications/current_status/'; // 当前申请状态
  static const String uploadFile = '/upload/file/'; // 文件上传接口

  // 商家端相关
  static const String checkMerchantPhone =
      '/merchant/check-phone/'; // 检查手机号是否为商家
  static const String switchRole = '/user/roles/switch/'; // 切换角色获取商家信息
  static const String businessHours = '/merchant/business-hours/'; // 营业时间管理
  static const String businessStatus = '/merchant/business-status/'; // 营业状态管理
  static const String updateMerchantBasicInfo =
      '/merchant/update-basic-info/'; // 更新门店基础信息
  static const String dailyStats = '/merchant/daily-stats/'; // 今日统计数据
  static const String pendingOrders = '/merchant/pending-orders/'; // 待处理订单
  static const String autoAccept = '/merchant/auto-accept/'; // 预约自动确认设置
  static const String merchantNotifications =
      '/merchant/notifications/'; // 🆕 消息通知
  static const String getNotificationSettings =
      '/merchant/notification-settings/get/'; // 获取通知设置
  static const String updateNotificationSettings =
      '/merchant/notification-settings/update/'; // 更新通知设置
  static const String permissionSettings =
      '/merchant/permission-settings/'; // 权限设置
  static const String memberBenefit = '/merchant/member-benefit/'; // 会员优惠设置
  static const String violationRules = '/merchant/violation-rule/'; // 违约规则设置
  static const String violationRulesPreview =
      '/merchant/violation-rule/preview/'; // 违约规则预览
  static const String storeTags = '/merchant/store-tags/'; // 店铺搜索标签
  static const String applyStoreTags = '/merchant/store-tags/apply/'; // 申请新店铺标签

  // 投诉管理相关
  static const String merchantComplaints =
      '/report/merchant_complaints/'; // 商家投诉列表
  static const String updateComplaintStatus =
      '/report/update_complaint_status/'; // 更新投诉状态
  static const String replyComplaint = '/report/reply_complaint/'; // 商家回复投诉
  // 测试接口（开发调试用）
  static const String testTriggerPunishment =
      '/report/test/trigger_punishment/'; // 立即触发惩罚+通知用户
  static const String testComplaint5minWarning =
      '/report/test/5min_warning/'; // 立即推送5分钟警告给商家

  // 黑名单管理相关
  static const String merchantBlacklist = '/merchant/blacklist/'; // 商家黑名单管理
  static const String merchantBlacklistRemove =
      '/merchant/blacklist/remove/'; // 解除黑名单
  static const String merchantBlacklistCheck =
      '/merchant/blacklist/check/'; // 检查黑名单状态
  static const String merchantBlacklistHistory =
      '/merchant/blacklist/history/'; // 黑名单历史

  // 订单管理相关
  static const String merchantReservations =
      '/merchant/reservations/'; // 商家订单列表
  static const String merchantReservationsUpdate =
      '/merchant/reservations/update/'; // 更新订单状态
  static const String merchantReservationsAdjustAmount =
      '/merchant/reservations/adjust-amount/'; // 调整订单金额
  static const String merchantDishesMenu =
      '/restaurant/unified_menu/'; // 获取餐厅菜品列表
  static const String merchantAddDishes =
      '/merchant/reservations/add-dishes/'; // 添加菜品
  static const String resendBillNotification =
      '/merchant/reservations/resend-bill/'; // 重新发送账单通知
  static const String merchantCreateScanOrder =
      '/merchant/scan-orders/create/'; // 商家创建扫码支付订单
  static String merchantScanOrderStatus(String orderId) =>
      '/merchant/scan-orders/$orderId/status/'; // 商家扫码支付订单状态
  static String merchantMarkScanOrderPaid(String orderId) =>
      '/merchant/scan-orders/$orderId/mark-paid/'; // 测试标记扫码订单已支付
  static const String verifyArrivalCode =
      '/merchant/reservations/verify-arrival/'; // 验证到店码
  static const String confirmArrival =
      '/merchant/reservations/confirm-arrival/'; // 确认到店

  // 餐厅配置相关
  static const String restaurantBookingConfig =
      '/restaurant/api/restaurant-booking-config/'; // 获取餐厅预约配置

  // 业务相关API
  static const String orderList = '/platform_admin/orders/';
  static const String shopInfo = '/platform_admin/shop/';
  static const String statistics = '/platform_admin/statistics/';

  // 超时时间
  static const int connectTimeout = 15000;
  static const int receiveTimeout = 15000;

  // 验证码相关
  static const int smsCodeLength = 4; // 验证码长度
  static const int smsCodeExpireSeconds = 60; // 验证码过期时间（秒）

  // Token存储key
  static const String tokenKey = 'merchant_token';
  static const String merchantIdKey = 'merchant_id';
  static const String merchantInfoKey = 'merchant_info';
  static const String phoneKey = 'merchant_phone';
}

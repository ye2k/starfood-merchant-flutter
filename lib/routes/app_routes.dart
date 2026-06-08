import 'package:get/get.dart';
import '../pages/auth/splash_page.dart';
import '../pages/auth/login_page.dart';
import '../pages/auth/register_page.dart';
import '../pages/auth/forgot_password_page.dart';
import '../pages/auth/reset_password_page.dart';
import '../pages/auth/phone_appeal_page.dart';
import '../pages/auth/appeal_success_page.dart';
import '../pages/auth/verify_code_page.dart';
import '../pages/auth/merchant_register_page.dart';
import '../pages/auth/shop_info_form_page.dart';
import '../pages/home/main_page.dart';
import '../pages/order/order_list_page.dart';
import '../pages/shop/shop_info_page.dart';
import '../pages/shop/business_status_page.dart';
import '../pages/shop/business_hours_page.dart';
import '../pages/shop/store_tags_page.dart';
import '../pages/data/data_page.dart';
import '../pages/settings/settings_page.dart';
import '../pages/dish/dish_list_page.dart';
import '../pages/dish/dish_add_page.dart';
import '../pages/dish/meal_set_add_page.dart';
import '../pages/settings/order_settings_page.dart';
import '../pages/settings/auto_accept_settings_page.dart';
import '../pages/member/member_management_page.dart';
import '../pages/member/permission_settings_page.dart';
import '../pages/member/role_management_page.dart';
import '../pages/member/department_management_page.dart';
import '../pages/activities/merchant_activities_page.dart';
import '../pages/activities/merchant_activity_detail_page.dart';
import '../pages/member/member_benefit_page.dart';
import '../pages/qr_scanner/qr_scanner_page.dart';
import '../pages/settings/violation_rules_page.dart';
import '../pages/blacklist/blacklist_management_page.dart';
import '../pages/complaint/complaint_notifications_page.dart';
import '../pages/order/pending_orders_page.dart';
import '../pages/notifications/system_notifications_page.dart';
import '../pages/notifications/tag_application_detail_page.dart';

class AppRoutes {
  // 路由名称
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String resetPassword = '/reset-password';
  static const String phoneAppeal = '/phone-appeal';
  static const String appealSuccess = '/appeal-success';
  static const String verifyCode = '/verify-code';
  static const String merchantRegister = '/merchant-register';
  static const String shopInfoForm = '/shop-info-form';
  static const String main = '/main';
  static const String orderList = '/order/list';
  static const String shopInfo = '/shop/info';
  static const String businessStatus = '/shop/business-status';
  static const String businessHours = '/shop/business-hours';
  static const String data = '/data';
  static const String settings = '/settings';
  static const String dishList = '/dish/list';
  static const String dishAdd = '/dish/add';
  static const String mealSetAdd = '/dish/meal-set/add';
  static const String orderSettings = '/settings/order';
  static const String autoAcceptSettings = '/settings/order/auto-accept';
  static const String memberManagement = '/member-management';
  static const String permissionSettings = '/permissionSettings';
  static const String roleManagement = '/role-management';
  static const String departmentManagement = '/department-management';
  static const String merchantActivities = '/merchantActivities';
  static const String merchantActivityDetail = '/merchantActivityDetail';
  static const String memberBenefit = '/member-benefit';
  static const String qrScanner = '/qr-scanner';
  static const String violationRules = '/violation-rules';
  static const String blacklistManagement = '/blacklist-management';
  static const String complaintNotifications = '/complaint-notifications';
  static const String pendingOrders = '/pending-orders';
  static const String storeTags = '/store-tags';
  static const String systemNotifications = '/notifications/system';
  static const String tagApplicationDetail =
      '/notifications/tag-application-detail';

  // 路由页面
  static final routes = [
    GetPage(
      name: splash,
      page: () => const SplashPage(),
    ),
    GetPage(
      name: login,
      page: () => const LoginPage(),
    ),
    GetPage(
      name: register,
      page: () => const RegisterPage(),
    ),
    GetPage(
      name: forgotPassword,
      page: () => const ForgotPasswordPage(),
    ),
    GetPage(
      name: resetPassword,
      page: () => const ResetPasswordPage(),
    ),
    GetPage(
      name: phoneAppeal,
      page: () => const PhoneAppealPage(),
    ),
    GetPage(
      name: appealSuccess,
      page: () => const AppealSuccessPage(),
    ),
    GetPage(
      name: verifyCode,
      page: () => const VerifyCodePage(),
    ),
    GetPage(
      name: merchantRegister,
      page: () => const MerchantRegisterPage(),
    ),
    GetPage(
      name: shopInfoForm,
      page: () => const ShopInfoFormPage(),
    ),
    GetPage(
      name: main,
      page: () => const MainPage(),
    ),
    GetPage(
      name: orderList,
      page: () => const OrderListPage(),
    ),
    GetPage(
      name: shopInfo,
      page: () => const ShopInfoPage(),
    ),
    GetPage(
      name: businessStatus,
      page: () => const BusinessStatusPage(),
    ),
    GetPage(
      name: businessHours,
      page: () => const BusinessHoursPage(),
    ),
    GetPage(
      name: data,
      page: () => const DataPage(),
    ),
    GetPage(
      name: settings,
      page: () => const SettingsPage(),
    ),
    GetPage(
      name: dishList,
      page: () => const DishListPage(),
    ),
    GetPage(
      name: dishAdd,
      page: () => const DishAddPage(),
    ),
    GetPage(
      name: mealSetAdd,
      page: () => const MealSetAddPage(),
    ),
    GetPage(
      name: orderSettings,
      page: () => const OrderSettingsPage(),
    ),
    GetPage(
      name: autoAcceptSettings,
      page: () => const AutoAcceptSettingsPage(),
    ),
    GetPage(
      name: memberManagement,
      page: () => const MemberManagementPage(),
    ),
    GetPage(
      name: permissionSettings,
      page: () => const PermissionSettingsPage(),
    ),
    GetPage(
      name: roleManagement,
      page: () => const RoleManagementPage(),
    ),
    GetPage(
      name: departmentManagement,
      page: () => const DepartmentManagementPage(),
    ),
    GetPage(
      name: merchantActivities,
      page: () => const MerchantActivitiesPage(),
    ),
    GetPage(
      name: merchantActivityDetail,
      page: () => MerchantActivityDetailPage(activity: Get.arguments),
    ),
    GetPage(
      name: memberBenefit,
      page: () => MemberBenefitPage(
        restaurantId: Get.arguments['restaurantId'],
      ),
    ),
    GetPage(
      name: qrScanner,
      page: () => const QRScannerPage(),
    ),
    GetPage(
      name: violationRules,
      page: () => ViolationRulesPage(
        restaurantId: Get.arguments['restaurantId'],
        restaurantName: Get.arguments['restaurantName'],
      ),
    ),
    GetPage(
      name: blacklistManagement,
      page: () => const BlacklistManagementPage(),
    ),
    GetPage(
      name: complaintNotifications,
      page: () => ComplaintNotificationsPage(
        restaurantId: Get.arguments['restaurantId'],
      ),
    ),
    GetPage(
      name: pendingOrders,
      page: () => const PendingOrdersPage(),
    ),
    GetPage(
      name: storeTags,
      page: () => const StoreTagsPage(),
    ),
    GetPage(
      name: systemNotifications,
      page: () => const SystemNotificationsPage(),
    ),
    GetPage(
      name: tagApplicationDetail,
      page: () => const TagApplicationDetailPage(),
    ),
  ];
}

import 'package:get/get.dart';
import '../pages/auth/splash_page.dart';
import '../pages/auth/login_page.dart';
import '../pages/auth/register_page.dart';
import '../pages/auth/forgot_password_page.dart';
import '../pages/auth/verify_code_page.dart';
import '../pages/auth/merchant_register_page.dart';
import '../pages/auth/shop_info_form_page.dart';
import '../pages/home/main_page.dart';
import '../pages/order/order_list_page.dart';
import '../pages/shop/shop_info_page.dart';
import '../pages/data/data_page.dart';
import '../pages/settings/settings_page.dart';

class AppRoutes {
  // 路由名称
  static const String splash = '/splash';
  static const String login = '/login';
  static const String register = '/register';
  static const String forgotPassword = '/forgot-password';
  static const String verifyCode = '/verify-code';
  static const String merchantRegister = '/merchant-register';
  static const String shopInfoForm = '/shop-info-form';
  static const String main = '/main';
  static const String orderList = '/order/list';
  static const String shopInfo = '/shop/info';
  static const String data = '/data';
  static const String settings = '/settings';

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
      name: data,
      page: () => const DataPage(),
    ),
    GetPage(
      name: settings,
      page: () => const SettingsPage(),
    ),
  ];
}

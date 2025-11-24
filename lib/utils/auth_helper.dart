import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:starfood_merchant/services/auth_service.dart';
import 'package:fluttertoast/fluttertoast.dart';

/// 认证辅助工具类
class AuthHelper {
  static final AuthService _authService = AuthService();

  /// 检查登录状态，如果未登录则跳转到登录页
  static Future<bool> checkLoginStatus({
    bool showToast = true,
    bool autoRedirect = true,
  }) async {
    final isLoggedIn = await _authService.isLoggedIn();
    
    if (!isLoggedIn) {
      if (showToast) {
        Fluttertoast.showToast(
          msg: '请先登录',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
        );
      }
      
      if (autoRedirect) {
        // 跳转到登录页
        // Get.offAllNamed('/login');
        print('⚠️ 未登录，需要跳转到登录页');
      }
      
      return false;
    }
    
    // 获取Token并打印（用于调试）
    final token = await _authService.getToken();
    print('✅ 已登录，Token: ${token?.substring(0, 20)}...');
    
    return true;
  }

  /// 获取当前Token
  static Future<String?> getToken() async {
    return await _authService.getToken();
  }

  /// 处理401错误（Token过期）
  static Future<void> handle401Error() async {
    Fluttertoast.showToast(
      msg: '登录已过期，请重新登录',
      toastLength: Toast.LENGTH_LONG,
      gravity: ToastGravity.CENTER,
    );
    
    // 清除登录信息
    await _authService.logout();
    
    // 跳转到登录页
    // Get.offAllNamed('/login');
    print('🚫 Token已过期，需要重新登录');
  }

  /// 显示Token信息（调试用）
  static Future<void> showTokenInfo() async {
    final token = await _authService.getToken();
    final merchantId = await _authService.getMerchantId();
    final phone = await _authService.getPhone();
    
    print('=' * 50);
    print('📱 当前登录信息：');
    print('Token: ${token ?? "未登录"}');
    print('商户ID: ${merchantId ?? "无"}');
    print('手机号: ${phone ?? "无"}');
    print('=' * 50);
  }
}

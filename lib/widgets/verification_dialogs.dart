import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:dio/dio.dart';
import '../routes/app_routes.dart';
import '../pages/qr_scanner/qr_scanner_page.dart';
import 'table_selection_dialog.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../services/api_service.dart';
import '../config/api_config.dart';

/// 到店验证相关弹窗工具类
class VerificationDialogs {
  /// 显示完整的到店验证+桌号选择流程（用于首页快捷功能）
  static Future<VerificationAndTableResult?> showVerificationAndTableFlow(
      BuildContext context) async {
    // 获取餐厅信息
    final prefs = await SharedPreferences.getInstance();
    final restaurantInfoStr = prefs.getString('selected_restaurant');

    String? restaurantType;
    int? restaurantId;

    if (restaurantInfoStr != null) {
      try {
        final restaurantInfo = jsonDecode(restaurantInfoStr);
        restaurantType = restaurantInfo['type'];
        restaurantId = restaurantInfo['id'];
      } catch (e) {
        print('解析餐厅信息失败: $e');
      }
    }

    // 第一步：显示验证方式选择弹窗
    final verificationMethod =
        await _showVerificationMethodSelectionDialog(context);
    if (verificationMethod == null) {
      return null; // 用户取消
    }

    if (verificationMethod == 'qr_scan') {
      // 扫码验证
      Get.toNamed(AppRoutes.qrScanner);
      return null; // QR扫码由单独页面处理
    }

    // 验证码验证
    final verificationCode = await showVerificationCodeDialog(context);
    if (verificationCode == null || verificationCode.isEmpty) {
      return null; // 验证失败或用户取消
    }

    // 验证成功后获取订单详情
    Map<String, dynamic>? orderDetails;
    String? errorMessage;

    try {
      print('🔍 [前端验证] 开始调用verify-arrival接口');
      print('🔍 [前端验证] 验证码: $verificationCode');

      final apiService = ApiService();
      final response = await apiService.post(
        ApiConfig.verifyArrivalCode,
        data: {
          'verification_code': verificationCode,
          'auto_confirm': false, // 仅验证，不自动确认
        },
      );

      print('🔍 [前端验证] API响应状态码: ${response.statusCode}');
      print('🔍 [前端验证] API响应数据: ${response.data}');

      if (response.statusCode == 200 && response.data['success'] == true) {
        orderDetails = response.data['data']['order_details'];
        print('✅ [到店验证] 获取到订单详情：$orderDetails');
      } else {
        // 处理各种错误情况
        if (response.statusCode == 404) {
          errorMessage = '验证码不存在或已失效，请检查验证码是否正确';
        } else if (response.statusCode == 400) {
          errorMessage = response.data['message'] ?? '验证码已过期或无效';
        } else {
          errorMessage = response.data['message'] ?? '验证失败，请重试';
        }
        print('❌ [前端验证] API调用失败: $errorMessage');
      }
    } catch (e) {
      print('⚠️ [到店验证] 网络请求异常：$e');

      // 检查是否是DioException并获取状态码
      if (e is DioException && e.response != null) {
        final statusCode = e.response!.statusCode;
        print('❌ [到店验证] DioException状态码: $statusCode');

        if (statusCode == 404) {
          errorMessage = '验证码不存在或已失效，请检查验证码是否正确';
        } else if (statusCode == 400) {
          final responseData = e.response!.data;
          errorMessage = responseData['message'] ?? '验证码已过期或无效';
        } else {
          final responseData = e.response!.data;
          errorMessage = responseData['message'] ?? '验证失败，请重试';
        }
      } else {
        errorMessage = '网络连接异常，请检查网络后重试';
      }
    }

    // 如果验证失败，显示错误提示
    if (errorMessage != null) {
      await _showVerificationFailedDialog(context, errorMessage);
      return null;
    }

    // 第二步：显示订单确认弹窗
    if (orderDetails != null) {
      final confirmed = await TableSelectionDialog.showOrderConfirmDialog(
        context: context,
        orderDetails: orderDetails,
        confirmButtonText: '确认到店',
      );

      if (confirmed != true) {
        return null; // 用户取消订单确认
      }
    }

    // 第三步：桌号选择
    final tableResult = await TableSelectionDialog.showTableSelectionDialog(
      context: context,
      restaurantType: restaurantType,
      restaurantId: restaurantId,
      successMessage: '请为顾客选择桌号',
      showVerificationSuccess: false, // 不再显示验证成功提示
      confirmButtonText: '确认到店',
      showTableSelection: true, // 显示桌号选择
    );

    if (tableResult != null && tableResult.confirmed) {
      return VerificationAndTableResult(
        verificationCode: verificationCode,
        selectedTable: tableResult.selectedTable,
        verified: true,
      );
    }

    return null;
  }

  /// 内部方法：显示验证方式选择
  static Future<String?> _showVerificationMethodSelectionDialog(
      BuildContext context) async {
    return await showDialog<String>(
      context: context,
      barrierDismissible: true,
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
                maxWidth: 360.w,
              ),
              child: Padding(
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
                      '到店验证',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 8.h),

                    Text(
                      '请选择验证方式',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 24.h),

                    // 扫码到店按钮
                    Container(
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 12.h),
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context, 'qr_scan');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 2,
                        ),
                        icon: Icon(
                          Icons.qr_code_scanner,
                          color: Colors.white,
                          size: 20.sp,
                        ),
                        label: Text(
                          '扫码到店',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    // 输入验证码按钮
                    Container(
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 16.h),
                      child: OutlinedButton.icon(
                        onPressed: () {
                          Navigator.pop(context, 'verification_code');
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          side: BorderSide(
                            color: Colors.orange,
                            width: 1.5,
                          ),
                        ),
                        icon: Icon(
                          Icons.dialpad,
                          color: Colors.orange,
                          size: 20.sp,
                        ),
                        label: Text(
                          '输入验证码',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.orange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    // 取消按钮
                    Container(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context, null),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 显示到店验证方式选择弹窗（保留原有方法，用于简单场景）
  static Future<void> showVerificationMethodDialog(BuildContext context) async {
    await showDialog(
      context: context,
      barrierDismissible: true,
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
                maxWidth: 360.w,
              ),
              child: Padding(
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
                      '到店验证',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 8.h),

                    Text(
                      '请选择验证方式',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 24.h),

                    // 扫码到店按钮
                    Container(
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 12.h),
                      child: ElevatedButton.icon(
                        onPressed: () {
                          Navigator.pop(context);
                          // 跳转到扫码页面
                          Get.toNamed(AppRoutes.qrScanner);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 2,
                        ),
                        icon: Icon(
                          Icons.qr_code_scanner,
                          color: Colors.white,
                          size: 20.sp,
                        ),
                        label: Text(
                          '扫码到店',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    // 输入验证码按钮
                    Container(
                      width: double.infinity,
                      margin: EdgeInsets.only(bottom: 16.h),
                      child: OutlinedButton.icon(
                        onPressed: () async {
                          Navigator.pop(context);
                          // 显示验证码输入弹窗
                          await showVerificationCodeDialog(context);
                        },
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          side: BorderSide(
                            color: Colors.orange,
                            width: 1.5,
                          ),
                        ),
                        icon: Icon(
                          Icons.dialpad,
                          color: Colors.orange,
                          size: 20.sp,
                        ),
                        label: Text(
                          '输入验证码',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.orange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),

                    // 取消按钮
                    Container(
                      width: double.infinity,
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// 显示验证码输入弹窗
  static Future<String?> showVerificationCodeDialog(
      BuildContext context) async {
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
                        maxLength: 6, // 限制最多6位验证码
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

                              // 验证码验证逻辑 - 调用真实API
                              try {
                                // 显示加载状态
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Row(
                                      children: [
                                        SizedBox(
                                          width: 20,
                                          height: 20,
                                          child: CircularProgressIndicator(
                                            strokeWidth: 2,
                                            valueColor:
                                                AlwaysStoppedAnimation<Color>(
                                                    Colors.white),
                                          ),
                                        ),
                                        SizedBox(width: 12),
                                        Text('正在验证验证码...'),
                                      ],
                                    ),
                                    duration: Duration(seconds: 30),
                                  ),
                                );

                                // 调用验证码验证API
                                final apiService = ApiService();
                                final response = await apiService.post(
                                  ApiConfig.verifyArrivalCode,
                                  data: {
                                    'verification_code': verificationCode,
                                  },
                                );

                                // 隐藏加载提示
                                ScaffoldMessenger.of(context)
                                    .hideCurrentSnackBar();

                                if (response.statusCode == 200 &&
                                    response.data['success'] == true) {
                                  // 验证成功
                                  Navigator.pop(context, verificationCode);

                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text('验证码验证成功！'),
                                      backgroundColor: Colors.green,
                                      duration: Duration(seconds: 2),
                                    ),
                                  );
                                } else {
                                  // 验证失败 - 根据状态码显示不同错误
                                  String errorMsg;
                                  if (response.statusCode == 404) {
                                    errorMsg = '验证码不存在或已失效，请检查验证码是否正确';
                                  } else if (response.statusCode == 400) {
                                    errorMsg =
                                        response.data['message'] ?? '验证码已过期或无效';
                                  } else {
                                    errorMsg =
                                        response.data['message'] ?? '验证失败，请重试';
                                  }

                                  print(
                                      '❌ [验证码弹窗] 验证失败: ${response.statusCode} - $errorMsg');

                                  // 显示错误提示弹窗，替换SnackBar
                                  await showErrorDialog(
                                    context: context,
                                    title: '验证失败',
                                    message: errorMsg,
                                    buttonText: '重新验证',
                                  );
                                }
                              } catch (e) {
                                // 隐藏加载提示
                                ScaffoldMessenger.of(context)
                                    .hideCurrentSnackBar();

                                print('验证码验证API异常: $e');

                                String errorMsg = '网络连接异常，请检查网络后重试';

                                // 检查是否是DioException并获取状态码
                                if (e is DioException && e.response != null) {
                                  final statusCode = e.response!.statusCode;
                                  print(
                                      '❌ [验证码弹窗] DioException状态码: $statusCode');

                                  if (statusCode == 404) {
                                    errorMsg = '验证码不存在或已失效，请检查验证码是否正确';
                                  } else if (statusCode == 400) {
                                    final responseData = e.response!.data;
                                    errorMsg =
                                        responseData['message'] ?? '验证码已过期或无效';
                                  } else {
                                    final responseData = e.response!.data;
                                    errorMsg =
                                        responseData['message'] ?? '验证失败，请重试';
                                  }
                                }

                                // 显示错误提示弹窗，替换SnackBar
                                await showErrorDialog(
                                  context: context,
                                  title: '验证失败',
                                  message: errorMsg,
                                  buttonText: '重新验证',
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

  /// 通用错误提示弹窗 - 可在整个应用中复用
  static Future<void> showErrorDialog({
    required BuildContext context,
    required String title,
    required String message,
    String buttonText = '确定',
    VoidCallback? onPressed,
  }) async {
    return showDialog<void>(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black54, // 半透明背景遮罩
      builder: (context) => Center(
        // 确保弹窗在屏幕中央
        child: Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          elevation: 8,
          child: Container(
            width: 280.w,
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 错误图标 - 参考图2的橙红色感叹号设计
                Container(
                  width: 64.w,
                  height: 64.w,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [Color(0xFFFF5722), Color(0xFFFF7043)],
                    ),
                    shape: BoxShape.circle,
                    boxShadow: [
                      BoxShadow(
                        color: Color(0xFFFF5722).withOpacity(0.3),
                        blurRadius: 8,
                        offset: Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Icon(
                    Icons.priority_high,
                    size: 32.sp,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 20.h),

                // 标题
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Color(0xFF333333),
                    letterSpacing: 0.5,
                  ),
                ),
                SizedBox(height: 12.h),

                // 错误信息
                Text(
                  message,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Color(0xFF666666),
                    height: 1.4,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 28.h),

                // 按钮 - 参考图2的蓝色按钮设计
                SizedBox(
                  width: double.infinity,
                  height: 44.h,
                  child: ElevatedButton(
                    onPressed: onPressed ?? () => Navigator.of(context).pop(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Color(0xFF1890FF),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                    ),
                    child: Text(
                      buttonText,
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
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

  /// 显示验证失败弹窗
  static Future<void> _showVerificationFailedDialog(
      BuildContext context, String errorMessage) async {
    return showErrorDialog(
      context: context,
      title: '验证失败',
      message: errorMessage,
      buttonText: '重新验证',
    );
  }
}

/// 验证+桌号选择结果
class VerificationAndTableResult {
  final String? verificationCode;
  final String? selectedTable;
  final bool verified;

  VerificationAndTableResult({
    this.verificationCode,
    this.selectedTable,
    this.verified = false,
  });
}

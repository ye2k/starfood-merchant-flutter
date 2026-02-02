import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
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

    String? verificationCode;

    if (verificationMethod == 'qr_scan') {
      // 扫码验证
      Get.toNamed(AppRoutes.qrScanner);
      return null; // QR扫码由单独页面处理
    } else {
      // 验证码验证
      verificationCode = await showVerificationCodeDialog(context);
      if (verificationCode == null || verificationCode.isEmpty) {
        return null; // 验证失败或用户取消
      }
    }

    // 第二步：桌号选择
    final tableResult = await TableSelectionDialog.showTableSelectionDialog(
      context: context,
      restaurantType: restaurantType,
      restaurantId: restaurantId,
      confirmButtonText: '确认到店',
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

                                if (response.data['success'] == true) {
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
                                  // 验证失败
                                  ScaffoldMessenger.of(context).showSnackBar(
                                    SnackBar(
                                      content: Text(response.data['message'] ??
                                          '验证码验证失败'),
                                      backgroundColor: Colors.red,
                                      duration: Duration(seconds: 3),
                                    ),
                                  );
                                }
                              } catch (e) {
                                // 隐藏加载提示
                                ScaffoldMessenger.of(context)
                                    .hideCurrentSnackBar();

                                print('验证码验证API错误: $e');
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text('网络错误，请重试'),
                                    backgroundColor: Colors.red,
                                    duration: Duration(seconds: 3),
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
}

/// 验证+桌号选择结果
class VerificationAndTableResult {
  final String? verificationCode;
  final String? selectedTable;
  final bool verified;

  VerificationAndTableResult({
    this.verificationCode,
    this.selectedTable,
    required this.verified,
  });
}

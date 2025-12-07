import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';

import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../routes/app_routes.dart';
import '../../config/api_config.dart';

class MerchantRegisterPage extends StatefulWidget {
  const MerchantRegisterPage({Key? key}) : super(key: key);

  @override
  State<MerchantRegisterPage> createState() => _MerchantRegisterPageState();
}

class _MerchantRegisterPageState extends State<MerchantRegisterPage> {
  final AuthService _authService = AuthService();
  final ApiService _apiService = ApiService();
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _codeController = TextEditingController();

  bool _isLoading = false;
  bool _isSending = false;
  int _countdown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    // 添加手机号输入监听
    _phoneController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _codeController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  // 验证手机号格式
  bool _isValidPhone(String phone) {
    return RegExp(r'^1[3-9]\d{9}$').hasMatch(phone);
  }

  // 开始倒计时
  void _startCountdown() {
    _countdown = 60;
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        timer.cancel();
      }
    });
  }

  // 检查手机号是否已注册商家
  Future<bool> _checkMerchantPhone(String phone) async {
    try {
      final response = await _apiService.post(
        ApiConfig.checkMerchantPhone,
        data: {'phone': phone},
      );

      if (response.data['code'] == 200) {
        return response.data['data']['exists'] == true;
      }
      return false;
    } catch (e) {
      print('检查商家手机号失败: $e');
      return false;
    }
  }

  // 显示已注册商家提示对话框
  Future<void> _showAlreadyRegisteredDialog() async {
    await Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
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
                  Icons.info_outline,
                  color: const Color(0xFFFF6B35),
                  size: 32.sp,
                ),
              ),
              SizedBox(height: 20.h),

              // 标题
              Text(
                '该手机号已注册',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 12.h),

              // 内容
              Text(
                '该手机号已经注册过商家\n如需新开门店，请更换手机号重新注册',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              SizedBox(height: 24.h),

              // 按钮
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () {
                        Get.back();
                        // 清空手机号，让用户重新输入
                        _phoneController.clear();
                        _codeController.clear();
                      },
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey[300]!),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: Text(
                        '注册新账号',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Get.back();
                        // 返回登录页面
                        Get.back();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        elevation: 0,
                      ),
                      child: Text(
                        '进入商家中心',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.w500,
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
      barrierDismissible: false,
    );
  }

  // 发送验证码
  Future<void> _sendCode() async {
    final phone = _phoneController.text.trim();

    if (!_isValidPhone(phone)) {
      Fluttertoast.showToast(msg: '请输入正确的手机号');
      return;
    }

    setState(() => _isSending = true);

    try {
      final result = await _authService.sendSmsCode(phone, 'register');

      if (result['success']) {
        Fluttertoast.showToast(msg: '验证码已发送');
        _startCountdown();
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '发送失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '发送失败：$e');
    } finally {
      setState(() => _isSending = false);
    }
  }

  // 提交入驻
  void _submitRegister() async {
    final phone = _phoneController.text.trim();
    final code = _codeController.text.trim();

    if (!_isValidPhone(phone)) {
      Fluttertoast.showToast(msg: '请输入正确的手机号');
      return;
    }

    if (code.isEmpty) {
      Fluttertoast.showToast(msg: '请输入验证码');
      return;
    }

    setState(() => _isLoading = true);

    try {
      // 先检查手机号是否已注册商家
      final isMerchant = await _checkMerchantPhone(phone);
      if (isMerchant) {
        setState(() => _isLoading = false);
        // 已注册商家，显示提示对话框
        await _showAlreadyRegisteredDialog();
        return;
      }

      // 验证验证码（使用手机号登录接口验证）
      print('🚀 开始登录验证，手机号: $phone, 验证码: $code');
      final result = await _authService.phoneLogin(phone, code);

      print('📱 登录结果: $result');
      print('✅ Success: ${result['success']}');
      print('📝 Message: ${result['message']}');
      print('📦 Data: ${result['data']}');

      if (result['success'] == true) {
        Fluttertoast.showToast(msg: '验证通过，开始完善店铺信息');
        // 跳转到店铺信息完善页面
        Get.toNamed(AppRoutes.shopInfoForm);
      } else {
        String errorMsg = result['message'] ?? '验证失败，请重试';
        print('❌ 登录失败: $errorMsg');
        Fluttertoast.showToast(msg: errorMsg);
      }
    } catch (e, stackTrace) {
      print('💥 登录异常: $e');
      print('📚 堆栈跟踪: $stackTrace');
      Fluttertoast.showToast(msg: '验证失败：${e.toString()}');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '我要开店',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 32.w),
          child: Column(
            children: [
              SizedBox(height: 10.h),

              // 手机号输入框
              _buildInputSection(
                label: '手机号',
                child: Container(
                  height: 48.h,
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: TextField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: Colors.black87,
                    ),
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(11),
                    ],
                    decoration: InputDecoration(
                      hintText: '请输入您的手机号',
                      hintStyle: TextStyle(
                        fontSize: 16.sp,
                        color: Colors.grey[400],
                      ),
                      border: InputBorder.none,
                    ),
                  ),
                ),
              ),

              SizedBox(height: 24.h),

              // 验证码输入框
              _buildInputSection(
                label: '验证码',
                child: Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 48.h,
                        padding: EdgeInsets.symmetric(horizontal: 12.w),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey[300]!),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextField(
                          controller: _codeController,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.black87,
                          ),
                          decoration: InputDecoration(
                            hintText: '请输入验证码',
                            hintStyle: TextStyle(
                              fontSize: 16.sp,
                              color: Colors.grey[400],
                            ),
                            border: InputBorder.none,
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    GestureDetector(
                      onTap: (_countdown > 0 ||
                              _isSending ||
                              !_isValidPhone(_phoneController.text))
                          ? null
                          : _sendCode,
                      child: Container(
                        height: 48.h,
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                        decoration: BoxDecoration(
                          color: (_countdown > 0 ||
                                  _isSending ||
                                  !_isValidPhone(_phoneController.text))
                              ? Colors.grey[300]
                              : const Color(0xFFFF6B35),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Center(
                          child: Text(
                            _countdown > 0
                                ? '${_countdown}s'
                                : _isSending
                                    ? '发送中...'
                                    : '获取验证码',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.white,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 40.h),

              // 提交按钮
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: _isLoading
                      ? null
                      : (_isValidPhone(_phoneController.text) &&
                              _codeController.text.isNotEmpty)
                          ? _submitRegister
                          : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24),
                    ),
                    elevation: 0,
                    disabledBackgroundColor: Colors.grey[300],
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          '确认协议并提交入驻',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),

              SizedBox(height: 12.h),

              // 协议提示
              Text(
                '点击即代表同意《隐私政策协议》',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[500],
                ),
                textAlign: TextAlign.center,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 构建输入区域
  Widget _buildInputSection({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8.h),
        child,
      ],
    );
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/auth_service.dart';
import '../../routes/app_routes.dart';
import '../../config/api_config.dart';

class RegisterPage extends StatefulWidget {
  const RegisterPage({super.key});

  @override
  State<RegisterPage> createState() => _RegisterPageState();
}

class _RegisterPageState extends State<RegisterPage> {
  final AuthService _authService = AuthService();
  
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _smsCodeController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  final TextEditingController _confirmPasswordController = TextEditingController();
  final TextEditingController _restaurantNameController = TextEditingController();
  final TextEditingController _contactPersonController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _obscureConfirmPassword = true;
  bool _agreedToTerms = false;
  
  // 验证码倒计时
  int _countdown = 0;
  Timer? _timer;

  @override
  void dispose() {
    _phoneController.dispose();
    _smsCodeController.dispose();
    _passwordController.dispose();
    _confirmPasswordController.dispose();
    _restaurantNameController.dispose();
    _contactPersonController.dispose();
    _timer?.cancel();
    super.dispose();
  }
  
  // 发送验证码
  Future<void> _sendSmsCode() async {
    final phone = _phoneController.text.trim();
    
    if (phone.isEmpty) {
      Fluttertoast.showToast(msg: '请输入手机号');
      return;
    }
    
    if (!_isValidPhone(phone)) {
      Fluttertoast.showToast(msg: '请输入正确的手机号');
      return;
    }
    
    setState(() => _isLoading = true);
    
    final result = await _authService.sendSmsCode(phone, 'register');
    
    setState(() => _isLoading = false);
    
    if (result['success']) {
      Fluttertoast.showToast(msg: result['message']);
      _startCountdown();
    } else {
      Fluttertoast.showToast(msg: result['message']);
    }
  }
  
  // 开始倒计时
  void _startCountdown() {
    setState(() => _countdown = ApiConfig.smsCodeExpireSeconds);
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (_countdown > 0) {
        setState(() => _countdown--);
      } else {
        timer.cancel();
      }
    });
  }
  
  // 注册
  Future<void> _handleRegister() async {
    final phone = _phoneController.text.trim();
    final code = _smsCodeController.text.trim();
    final password = _passwordController.text.trim();
    final confirmPassword = _confirmPasswordController.text.trim();
    final restaurantName = _restaurantNameController.text.trim();
    final contactPerson = _contactPersonController.text.trim();

    if (phone.isEmpty) {
      Fluttertoast.showToast(msg: '请输入手机号');
      return;
    }
    
    if (!_isValidPhone(phone)) {
      Fluttertoast.showToast(msg: '请输入正确的手机号');
      return;
    }

    if (code.isEmpty) {
      Fluttertoast.showToast(msg: '请输入验证码');
      return;
    }
    
    if (restaurantName.isEmpty) {
      Fluttertoast.showToast(msg: '请输入餐厅名称');
      return;
    }
    
    if (password.isEmpty) {
      Fluttertoast.showToast(msg: '请输入密码');
      return;
    }
    
    if (password.length < 6) {
      Fluttertoast.showToast(msg: '密码长度不能少于6位');
      return;
    }
    
    if (password != confirmPassword) {
      Fluttertoast.showToast(msg: '两次密码输入不一致');
      return;
    }
    
    if (!_agreedToTerms) {
      Fluttertoast.showToast(msg: '请同意用户协议和隐私政策');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await _authService.register(
        phone: phone,
        code: code,
        password: password,
        restaurantName: restaurantName,
        contactPerson: contactPerson.isEmpty ? null : contactPerson,
      );
      
      if (result['success']) {
        Fluttertoast.showToast(msg: result['message'] ?? '注册成功，请登录');
        Get.offAllNamed(AppRoutes.login);
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '注册失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '注册失败: ${e.toString()}');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  
  // 验证手机号格式
  bool _isValidPhone(String phone) {
    return RegExp(r'^1[3-9]\d{9}$').hasMatch(phone);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('商户注册'),
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Get.back(),
        ),
      ),
      body: SafeArea(
        child: SingleChildScrollView(
          padding: EdgeInsets.all(24.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SizedBox(height: 16.h),
              
              Text(
                '创建您的商家账号',
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              
              SizedBox(height: 8.h),
              
              Text(
                '注册成为美食星球商家，开启线上经营',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey,
                ),
              ),
              
              SizedBox(height: 32.h),
              
              // 手机号输入
              TextField(
                controller: _phoneController,
                keyboardType: TextInputType.phone,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                  LengthLimitingTextInputFormatter(11),
                ],
                decoration: InputDecoration(
                  labelText: '手机号',
                  hintText: '请输入手机号',
                  prefixIcon: const Icon(Icons.phone_android),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
              
              SizedBox(height: 16.h),
              
              // 验证码输入
              Row(
                children: [
                  Expanded(
                    child: TextField(
                      controller: _smsCodeController,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(ApiConfig.smsCodeLength),
                      ],
                      decoration: InputDecoration(
                        labelText: '验证码',
                        hintText: '请输入验证码',
                        prefixIcon: const Icon(Icons.message),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        filled: true,
                        fillColor: Colors.grey[50],
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  SizedBox(
                    width: 100.w,
                    height: 56.h,
                    child: ElevatedButton(
                      onPressed: _countdown > 0 ? null : _sendSmsCode,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        _countdown > 0 ? '${_countdown}s' : '获取',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              
              SizedBox(height: 16.h),
              
              // 餐厅名称
              TextField(
                controller: _restaurantNameController,
                decoration: InputDecoration(
                  labelText: '餐厅名称',
                  hintText: '请输入餐厅名称',
                  prefixIcon: const Icon(Icons.restaurant_menu),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
              
              SizedBox(height: 16.h),
              
              // 联系人（选填）
              TextField(
                controller: _contactPersonController,
                decoration: InputDecoration(
                  labelText: '联系人（选填）',
                  hintText: '请输入联系人姓名',
                  prefixIcon: const Icon(Icons.person_outline),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
              
              SizedBox(height: 16.h),
              
              // 密码输入
              TextField(
                controller: _passwordController,
                obscureText: _obscurePassword,
                decoration: InputDecoration(
                  labelText: '密码',
                  hintText: '请输入密码（至少6位）',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscurePassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () {
                      setState(() => _obscurePassword = !_obscurePassword);
                    },
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
              
              SizedBox(height: 16.h),
              
              // 确认密码
              TextField(
                controller: _confirmPasswordController,
                obscureText: _obscureConfirmPassword,
                decoration: InputDecoration(
                  labelText: '确认密码',
                  hintText: '请再次输入密码',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(
                      _obscureConfirmPassword ? Icons.visibility_off : Icons.visibility,
                    ),
                    onPressed: () {
                      setState(() => _obscureConfirmPassword = !_obscureConfirmPassword);
                    },
                  ),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                  filled: true,
                  fillColor: Colors.grey[50],
                ),
              ),
              
              SizedBox(height: 16.h),
              
              // 协议勾选
              Row(
                children: [
                  Checkbox(
                    value: _agreedToTerms,
                    activeColor: const Color(0xFFFF6B35),
                    onChanged: (value) {
                      setState(() => _agreedToTerms = value ?? false);
                    },
                  ),
                  Expanded(
                    child: Wrap(
                      children: [
                        Text(
                          '我已阅读并同意',
                          style: TextStyle(fontSize: 14.sp),
                        ),
                        GestureDetector(
                          onTap: () {
                            // TODO: 查看用户协议
                          },
                          child: Text(
                            '《用户协议》',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                        ),
                        Text(
                          '和',
                          style: TextStyle(fontSize: 14.sp),
                        ),
                        GestureDetector(
                          onTap: () {
                            // TODO: 查看隐私政策
                          },
                          child: Text(
                            '《隐私政策》',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              
              SizedBox(height: 24.h),
              
              // 注册按钮
              SizedBox(
                height: 50.h,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _handleRegister,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: _isLoading
                      ? const SizedBox(
                          width: 24,
                          height: 24,
                          child: CircularProgressIndicator(
                            color: Colors.white,
                            strokeWidth: 2,
                          ),
                        )
                      : Text(
                          '注册',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
              
              SizedBox(height: 16.h),
              
              // 返回登录
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '已有账号？',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey,
                    ),
                  ),
                  TextButton(
                    onPressed: () {
                      Get.back();
                    },
                    child: Text(
                      '立即登录',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: const Color(0xFFFF6B35),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

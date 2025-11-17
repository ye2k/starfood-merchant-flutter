import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';

import '../../services/auth_service.dart';
import '../../routes/app_routes.dart';
import '../../config/api_config.dart';

class VerifyCodePage extends StatefulWidget {
  const VerifyCodePage({Key? key}) : super(key: key);

  @override
  State<VerifyCodePage> createState() => _VerifyCodePageState();
}

class _VerifyCodePageState extends State<VerifyCodePage> {
  final AuthService _authService = AuthService();
  final List<TextEditingController> _controllers = List.generate(
    4,
    (index) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(
    4,
    (index) => FocusNode(),
  );
  
  bool _isLoading = false;
  int _countdown = 60;
  Timer? _timer;
  
  String? _phoneNumber;

  @override
  void initState() {
    super.initState();
    // 从路由参数获取手机号
    _phoneNumber = Get.arguments as String?;
    _startCountdown();
  }

  @override
  void dispose() {
    for (var controller in _controllers) {
      controller.dispose();
    }
    for (var node in _focusNodes) {
      node.dispose();
    }
    _timer?.cancel();
    super.dispose();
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

  // 重新发送验证码
  Future<void> _resendCode() async {
    if (_phoneNumber == null || _phoneNumber!.isEmpty) {
      Fluttertoast.showToast(msg: '手机号错误');
      return;
    }

    try {
      final result = await _authService.sendSmsCode(_phoneNumber!, 'login');
      
      if (result['success']) {
        Fluttertoast.showToast(msg: '验证码已发送');
        _startCountdown();
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '发送失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '发送失败：$e');
    }
  }

  // 验证验证码
  Future<void> _verifyCode() async {
    final code = _controllers.map((c) => c.text).join();
    
    if (code.length < 4) {
      Fluttertoast.showToast(msg: '请输入完整的验证码');
      return;
    }

    if (_phoneNumber == null || _phoneNumber!.isEmpty) {
      Fluttertoast.showToast(msg: '手机号错误');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await _authService.phoneLogin(_phoneNumber!, code);
      
      if (result['success']) {
        Fluttertoast.showToast(msg: '登录成功');
        Get.offAllNamed(AppRoutes.main);
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '验证失败');
        // 清空验证码
        for (var controller in _controllers) {
          controller.clear();
        }
        _focusNodes[0].requestFocus();
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '验证失败：$e');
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
      ),
      body: SafeArea(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 20.h),
              
              // 标题
              Text(
                '输入验证码',
                style: TextStyle(
                  fontSize: 28.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              
              SizedBox(height: 12.h),
              
              // 提示文字
              Text(
                '验证码已发送至 ${_phoneNumber ?? ''}',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
              
              SizedBox(height: 40.h),
              
              // 验证码输入框
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: List.generate(4, (index) {
                  return _buildCodeInput(index);
                }),
              ),
              
              SizedBox(height: 24.h),
              
              // 重新发送
              Align(
                alignment: Alignment.centerRight,
                child: _countdown > 0
                    ? Text(
                        '${_countdown}s 后重新发送',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[500],
                        ),
                      )
                    : GestureDetector(
                        onTap: _resendCode,
                        child: Text(
                          '重新发送',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: const Color(0xFFFF6B35),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
              ),
              
              SizedBox(height: 40.h),
              
              // 确认按钮
              SizedBox(
                width: double.infinity,
                height: 50.h,
                child: ElevatedButton(
                  onPressed: _isLoading ? null : _verifyCode,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFF5B9FED),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                    elevation: 0,
                    disabledBackgroundColor: const Color(0xFF5B9FED).withOpacity(0.3),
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
                          '确认',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w500,
                            color: Colors.white,
                          ),
                        ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 构建单个验证码输入框
  Widget _buildCodeInput(int index) {
    return Container(
      width: 64.w,
      height: 64.w,
      decoration: BoxDecoration(
        color: const Color(0xFFF5F5F5),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
          color: _focusNodes[index].hasFocus
              ? const Color(0xFFFF6B35)
              : Colors.transparent,
          width: 2,
        ),
      ),
      child: TextField(
        controller: _controllers[index],
        focusNode: _focusNodes[index],
        keyboardType: TextInputType.number,
        textAlign: TextAlign.center,
        maxLength: 1,
        style: TextStyle(
          fontSize: 24.sp,
          fontWeight: FontWeight.bold,
          color: Colors.black87,
        ),
        inputFormatters: [
          FilteringTextInputFormatter.digitsOnly,
        ],
        decoration: const InputDecoration(
          border: InputBorder.none,
          counterText: '',
        ),
        onChanged: (value) {
          if (value.isNotEmpty) {
            // 自动跳转到下一个输入框
            if (index < 3) {
              _focusNodes[index + 1].requestFocus();
            } else {
              // 最后一个输入框，自动验证
              _focusNodes[index].unfocus();
              _verifyCode();
            }
          } else {
            // 删除时跳转到上一个输入框
            if (index > 0) {
              _focusNodes[index - 1].requestFocus();
            }
          }
        },
      ),
    );
  }
}

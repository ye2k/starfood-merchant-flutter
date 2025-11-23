import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/auth_service.dart';
import '../../routes/app_routes.dart';
import '../../config/api_config.dart';

class ForgotPasswordPage extends StatefulWidget {
  const ForgotPasswordPage({super.key});

  @override
  State<ForgotPasswordPage> createState() => _ForgotPasswordPageState();
}

class _ForgotPasswordPageState extends State<ForgotPasswordPage> with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();
  
  // Tab控制器
  late TabController _tabController;
  
  // Tab 1: 手机号验证码
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _smsCodeController = TextEditingController();
  
  // Tab 2: 身份证验证
  String _selectedIdType = '中国居民身份证';
  final TextEditingController _idNumberController = TextEditingController();
  final TextEditingController _nameController = TextEditingController();
  
  bool _isLoading = false;
  
  // 验证码倒计时
  int _countdown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    
    // 检查是否从参数中指定默认Tab
    final int? initialTab = Get.arguments as int?;
    if (initialTab != null && (initialTab == 0 || initialTab == 1)) {
      _tabController.index = initialTab;
    }
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneController.dispose();
    _smsCodeController.dispose();
    _idNumberController.dispose();
    _nameController.dispose();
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
    
    final result = await _authService.sendSmsCode(phone, 'reset_password');
    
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
  
  // Tab 1: 手机号验证下一步
  Future<void> _handlePhoneVerifyNext() async {
    final phone = _phoneController.text.trim();
    final code = _smsCodeController.text.trim();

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

    setState(() => _isLoading = true);

    try {
      // TODO: 调用后端接口验证手机号和验证码
      // 这里暂时模拟验证
      await Future.delayed(const Duration(seconds: 1));
      
      setState(() => _isLoading = false);
      
      // 验证成功，跳转到重置密码页面
      Fluttertoast.showToast(msg: '验证成功');
      Get.toNamed(
        AppRoutes.resetPassword,
        arguments: {
          'phone': phone,
          'verify_token': code, // 实际应该是后端返回的token
        },
      );
      
    } catch (e) {
      Fluttertoast.showToast(msg: '验证失败: ${e.toString()}');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  
  // Tab 2: 验证身份信息后跳转到申诉表单
  Future<void> _handleIdVerify() async {
    final idNumber = _idNumberController.text.trim();
    final name = _nameController.text.trim();

    if (idNumber.isEmpty) {
      Fluttertoast.showToast(msg: '请输入证件号码');
      return;
    }
    
    if (name.isEmpty) {
      Fluttertoast.showToast(msg: '请输入真实姓名');
      return;
    }
    
    // 简单的身份证号码格式验证
    if (!_isValidIdNumber(idNumber)) {
      Fluttertoast.showToast(msg: '请输入正确的身份证号码');
      return;
    }

    // 验证通过，跳转到申诉表单页面
    Get.toNamed(
      AppRoutes.phoneAppeal,
      arguments: {
        'id_type': _selectedIdType,
        'id_number': idNumber,
        'name': name,
      },
    );
  }
  

  
  // 验证手机号格式
  bool _isValidPhone(String phone) {
    return RegExp(r'^1[3-9]\d{9}$').hasMatch(phone);
  }
  
  // 验证身份证号格式
  bool _isValidIdNumber(String idNumber) {
    // 18位身份证号
    return RegExp(r'^[1-9]\d{5}(18|19|20)\d{2}((0[1-9])|(1[0-2]))(([0-2][1-9])|10|20|30|31)\d{3}[0-9Xx]$').hasMatch(idNumber);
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
        title: const Text(
          '找回密码',
          style: TextStyle(color: Colors.black87),
        ),
        centerTitle: true,
        actions: [
          IconButton(
            icon: const Icon(Icons.headset_mic_outlined, color: Colors.black87),
            onPressed: () {
              // TODO: 联系客服
              Fluttertoast.showToast(msg: '客服功能开发中');
            },
          ),
        ],
        bottom: TabBar(
          controller: _tabController,
          labelColor: const Color(0xFFFF6B35),
          unselectedLabelColor: Colors.grey[600],
          indicatorColor: const Color(0xFFFF6B35),
          indicatorWeight: 3,
          labelStyle: TextStyle(
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
          ),
          unselectedLabelStyle: TextStyle(
            fontSize: 15.sp,
            fontWeight: FontWeight.normal,
          ),
          tabs: const [
            Tab(text: '忘记账号和密码'),
            Tab(text: '手机号不可用'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [
          _buildPhoneVerifyTab(),
          _buildIdVerifyTab(),
        ],
      ),
    );
  }
  
  // Tab 1: 手机号验证码
  Widget _buildPhoneVerifyTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(24.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 20.h),
          
          // 手机号输入
          Container(
            decoration: BoxDecoration(
              color: const Color(0xFFF5F5F5),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [
                FilteringTextInputFormatter.digitsOnly,
                LengthLimitingTextInputFormatter(11),
              ],
              decoration: InputDecoration(
                hintText: '请输入已绑定的手机号',
                hintStyle: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[400],
                ),
                border: InputBorder.none,
                contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              ),
            ),
          ),
          
          SizedBox(height: 16.h),
          
          // 验证码输入
          Row(
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    color: const Color(0xFFF5F5F5),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: TextField(
                    controller: _smsCodeController,
                    keyboardType: TextInputType.number,
                    inputFormatters: [
                      FilteringTextInputFormatter.digitsOnly,
                      LengthLimitingTextInputFormatter(ApiConfig.smsCodeLength),
                    ],
                    decoration: InputDecoration(
                      hintText: '请输入验证码',
                      hintStyle: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[400],
                      ),
                      border: InputBorder.none,
                      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              SizedBox(
                width: 100.w,
                child: TextButton(
                  onPressed: _countdown > 0 ? null : _sendSmsCode,
                  style: TextButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                  ),
                  child: Text(
                    _countdown > 0 ? '${_countdown}s' : '获取验证码',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: _countdown > 0 ? Colors.grey[400] : const Color(0xFFFF6B35),
                    ),
                  ),
                ),
              ),
            ],
          ),
          
          SizedBox(height: 16.h),
          
         
          
          SizedBox(height: 40.h),
          
          // 下一步按钮
          SizedBox(
            height: 50.h,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handlePhoneVerifyNext,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A90E2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
                elevation: 0,
                disabledBackgroundColor: const Color(0xFF4A90E2).withOpacity(0.5),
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
                      '下一步',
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
    );
  }
  
  // Tab 2: 身份证验证
  Widget _buildIdVerifyTab() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(24.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(height: 20.h),
          
          // 证件类型
          _buildInputRow(
            label: '证件类型',
            child: GestureDetector(
              onTap: () {
                // TODO: 打开证件类型选择器
                Fluttertoast.showToast(msg: '暂时只支持中国居民身份证');
              },
              child: Container(
                decoration: BoxDecoration(
                  color: const Color(0xFFF5F5F5),
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      _selectedIdType,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.black87,
                      ),
                    ),
                    Icon(
                      Icons.arrow_forward_ios,
                      size: 16.sp,
                      color: Colors.grey[400],
                    ),
                  ],
                ),
              ),
            ),
          ),
          
          SizedBox(height: 16.h),
          
          // 证件号码
          _buildInputRow(
            label: '证件号码',
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _idNumberController,
                keyboardType: TextInputType.text,
                inputFormatters: [
                  LengthLimitingTextInputFormatter(18),
                ],
                decoration: InputDecoration(
                  hintText: '请准确输入整号',
                  hintStyle: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[400],
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                ),
              ),
            ),
          ),
          
          SizedBox(height: 16.h),
          
          // 姓名
          _buildInputRow(
            label: '姓名',
            child: Container(
              decoration: BoxDecoration(
                color: const Color(0xFFF5F5F5),
                borderRadius: BorderRadius.circular(8),
              ),
              child: TextField(
                controller: _nameController,
                keyboardType: TextInputType.name,
                decoration: InputDecoration(
                  hintText: '请输入真实姓名',
                  hintStyle: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[400],
                  ),
                  border: InputBorder.none,
                  contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
                ),
              ),
            ),
          ),
          
          SizedBox(height: 32.h),
          
          // 温馨提示
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '温馨提示',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange[800],
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '如果您的手机号已无法使用，可以通过提交身份证件申诉来找回账号。\n\n审核时间：1-3个工作日',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[700],
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  '所需材料：\n1）法人身份证正反面照片；\n2）营业执照照片；\n3）新的联系手机号；\n\n我们会在收到申诉后尽快人工审核，审核通过后将为您更换手机号并发送短信通知。',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[700],
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          
          SizedBox(height: 32.h),
          
          // 提交申诉按钮
          SizedBox(
            height: 50.h,
            child: ElevatedButton(
              onPressed: _isLoading ? null : _handleIdVerify,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4A90E2),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(25),
                ),
                elevation: 0,
                disabledBackgroundColor: const Color(0xFF4A90E2).withOpacity(0.5),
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
                      '提交申诉',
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
    );
  }
  
  // 辅助方法：构建输入行
  Widget _buildInputRow({required String label, required Widget child}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 8.h),
        child,
      ],
    );
  }
}

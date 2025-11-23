import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:starfood_merchant/services/api_service.dart';
import '../../services/auth_service.dart';
import '../../routes/app_routes.dart';
import '../../config/api_config.dart';
import './application_pending_page.dart';
import './application_rejected_page.dart';
import './shop_info_form_page.dart';

class LoginPage extends StatefulWidget {
  const LoginPage({super.key});

  @override
  State<LoginPage> createState() => _LoginPageState();
}

class _LoginPageState extends State<LoginPage> with SingleTickerProviderStateMixin {
  final AuthService _authService = AuthService();
  final ApiService _apiService = ApiService();
  
  // Tab控制器
  late TabController _tabController;
  
  // 手机验证码登录
  final TextEditingController _phoneController = TextEditingController();
  final TextEditingController _smsCodeController = TextEditingController();
  
  // 密码登录
  final TextEditingController _usernameController = TextEditingController();
  final TextEditingController _passwordController = TextEditingController();
  
  bool _isLoading = false;
  bool _obscurePassword = true;
  bool _agreedToTerms = false;
  
  // 验证码倒计时
  int _countdown = 0;
  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadLastPhone();
    
    // 监听手机号输入，实时验证
    _phoneController.addListener(() {
      setState(() {});
    });
    
    // 监听用户名输入
    _usernameController.addListener(() {
      setState(() {});
    });
    
    // 监听密码输入
    _passwordController.addListener(() {
      setState(() {});
    });
  }

  @override
  void dispose() {
    _tabController.dispose();
    _phoneController.dispose();
    _smsCodeController.dispose();
    _usernameController.dispose();
    _passwordController.dispose();
    _timer?.cancel();
    super.dispose();
  }
  
  // 加载上次登录的手机号
  Future<void> _loadLastPhone() async {
    final phone = await _authService.getPhone();
    if (phone != null) {
      _phoneController.text = phone;
    }
  }
  
  // 🆕 检查手机号是否为商家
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
  
  // 🆕 显示开店提示对话框
  Future<bool> _showOpenShopDialog() async {
    final result = await Get.dialog<bool>(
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
                  Icons.store,
                  color: const Color(0xFFFF6B35),
                  size: 32.sp,
                ),
              ),
              SizedBox(height: 20.h),
              
              // 标题
              Text(
                '该手机号未注册商家',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 12.h),
              
              // 内容
              Text(
                '检测到您的手机号还未注册商家信息\n\n是否立即申请开店？',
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
                      onPressed: () => Get.back(result: false),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.grey[300]!),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                      ),
                      child: Text(
                        '暂不开店',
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
                      onPressed: () => Get.back(result: true),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        elevation: 0,
                      ),
                      child: Text(
                        '立即申请',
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
      barrierDismissible: true,
    );
    return result ?? false;
  }
  
  // 显示协议确认对话框
  Future<bool> _showAgreementDialog() async {
    final agreed = await Get.dialog<bool>(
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
                  Icons.description_outlined,
                  size: 28.w,
                  color: const Color(0xFFFF6B35),
                ),
              ),
              
              SizedBox(height: 20.h),
              
              // 标题
              Text(
                '服务协议',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              
              SizedBox(height: 16.h),
              
              // 内容
              RichText(
                textAlign: TextAlign.center,
                text: TextSpan(
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[700],
                    height: 1.5,
                  ),
                  children: [
                    const TextSpan(text: '使用本服务前，请阅读并同意\n'),
                    TextSpan(
                      text: '《隐私政策》',
                      style: TextStyle(
                        color: const Color(0xFFFF6B35),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const TextSpan(text: ' 和 '),
                    TextSpan(
                      text: '《软件服务协议》',
                      style: TextStyle(
                        color: const Color(0xFFFF6B35),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              
              SizedBox(height: 24.h),
              
              // 按钮
              Row(
                children: [
                  Expanded(
                    child: SizedBox(
                      height: 44.h,
                      child: OutlinedButton(
                        onPressed: () => Get.back(result: false),
                        style: OutlinedButton.styleFrom(
                          side: BorderSide(color: Colors.grey[300]!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          '不同意',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: SizedBox(
                      height: 44.h,
                      child: ElevatedButton(
                        onPressed: () => Get.back(result: true),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF6B35),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: Text(
                          '同意',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                          ),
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
    
    return agreed ?? false;
  }
  
  // 带协议检查的手机登录（发送验证码并跳转）
  Future<void> _handlePhoneLoginWithAgreementCheck() async {
    final phone = _phoneController.text.trim();
    
    // 如果未勾选协议，弹窗询问
    if (!_agreedToTerms) {
      final agreed = await _showAgreementDialog();
      
      // 如果用户不同意，直接返回
      if (!agreed) {
        return;
      }
      
      // 用户同意，自动勾选协议
      setState(() {
        _agreedToTerms = true;
      });
    }
    
    // 🆕 先检查手机号是否为商家
    setState(() => _isLoading = true);
    
    try {
      final isMerchant = await _checkMerchantPhone(phone);
      
      if (!isMerchant) {
        setState(() => _isLoading = false);
        // 不是商家，显示开店提示
        final shouldOpenShop = await _showOpenShopDialog();
        if (shouldOpenShop) {
          // 跳转到开店申请页面
          Get.toNamed(AppRoutes.shopInfoForm);
        }
        return;
      }
      
      // 是商家，继续发送验证码
      final result = await _authService.sendSmsCode(phone, 'login');
      
      if (result['success']) {
        // 保存手机号
        await _authService.savePhone(phone);
        
        Fluttertoast.showToast(msg: '验证码已发送');
        
        // 跳转到验证码输入页面
        Get.toNamed(AppRoutes.verifyCode, arguments: phone);
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '发送失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '操作失败：$e');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  
  // 带协议检查的密码登录
  Future<void> _handlePasswordLoginWithAgreementCheck() async {
    // 如果已勾选协议，直接执行登录
    if (_agreedToTerms) {
      await _handlePasswordLogin();
      return;
    }
    
    // 如果未勾选协议，弹窗询问
    final agreed = await _showAgreementDialog();
    
    // 如果用户同意，自动勾选协议并执行登录
    if (agreed) {
      setState(() {
        _agreedToTerms = true;
      });
      await _handlePasswordLogin();
    }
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
    
    final result = await _authService.sendSmsCode(phone, 'login');
    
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
  
  // 手机验证码登录
  Future<void> _handlePhoneLogin() async {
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
      final result = await _authService.phoneLogin(phone, code);
      
      if (result['success']) {
        Fluttertoast.showToast(msg: '登录成功');
        // 登录成功后检查申请状态
        await _checkApplicationStatus();
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '登录失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '登录失败: ${e.toString()}');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  
  // 密码登录
  Future<void> _handlePasswordLogin() async {
    final username = _usernameController.text.trim();
    final password = _passwordController.text.trim();

    if (username.isEmpty) {
      Fluttertoast.showToast(msg: '请输入用户名/手机号');
      return;
    }

    if (password.isEmpty) {
      Fluttertoast.showToast(msg: '请输入密码');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await _authService.login(username, password);
      
      if (result['success']) {
        Fluttertoast.showToast(msg: '登录成功');
        // 登录成功后检查申请状态
        await _checkApplicationStatus();
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '登录失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '登录失败: ${e.toString()}');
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
      resizeToAvoidBottomInset: true,
      body: SafeArea(
        child: Column(
          children: [
            // 顶部固定区域
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  // 我要开店按钮
                  GestureDetector(
                    onTap: () {
                      Get.toNamed(AppRoutes.merchantRegister);
                    },
                    child: Text(
                      '我要开店',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            // 可滚动内容区域
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.symmetric(horizontal: 24.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(height: 10.h),
 Container(
                // color: Colors.green,
                alignment: Alignment.center,
                child: Image.asset(
                  "assets/images/logo.png",
                  fit: BoxFit.contain,
                  height: 80.h, // 控制图片高度，调小logo
                ),
              ),
                    // 欢迎文案
                    Text(
                      '你好，',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        height: 1.2,
                      ),
                    ),
                    Text(
                      '欢迎来到美食星球商家端',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        height: 1.2,
                      ),
                    ),
                    
                    SizedBox(height: 40.h),
                    
                    // 切换登录方式的内容
                    _tabController.index == 0
                        ? _buildPhoneLoginContent()
                        : _buildPasswordLoginContent(),
                    
                    SizedBox(height: 24.h),
                    
                    // 协议勾选
                    Row(
                      children: [
                        SizedBox(
                          width: 20.w,
                          height: 20.w,
                          child: Checkbox(
                            value: _agreedToTerms,
                            activeColor: const Color(0xFFFF6B35),
                            onChanged: (value) {
                              setState(() => _agreedToTerms = value ?? false);
                            },
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Wrap(
                            children: [
                              Text(
                                '已阅读并同意',
                                style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                              ),
                              GestureDetector(
                                onTap: () {
                                  // TODO: 查看隐私政策
                                },
                                child: Text(
                                  '《隐私政策》',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: const Color(0xFFFF6B35),
                                  ),
                                ),
                              ),
                              Text(
                                '《软件服务协议》',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: const Color(0xFFFF6B35),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    
                    SizedBox(height: 40.h),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  // 手机验证码登录内容
  Widget _buildPhoneLoginContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 手机号输入框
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
              hintText: '请输入管理员绑定的手机号',
              hintStyle: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[400],
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              suffixIcon: Icon(Icons.keyboard_arrow_down, color: Colors.grey[400]),
            ),
          ),
        ),
        
        SizedBox(height: 12.h),
        
        // 提示文字 - 右对齐
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              Get.toNamed(AppRoutes.forgotPassword, arguments: 1); // 直接打开Tab 2
            },
            style: TextButton.styleFrom(
              padding: EdgeInsets.zero,
              minimumSize: const Size(0, 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              '手机号不可用？',
              style: TextStyle(fontSize: 12.sp, color: const Color(0xFFFF6B35)),
            ),
          ),
        ),
        
        SizedBox(height: 24.h),
        
        // 获取验证码登录按钮
        SizedBox(
          height: 50.h,
          child: ElevatedButton(
            onPressed: (_isLoading || !_isValidPhone(_phoneController.text)) 
                ? null 
                : _handlePhoneLoginWithAgreementCheck,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
              elevation: 0,
              disabledBackgroundColor: const Color(0xFFFF6B35).withOpacity(0.3),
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
                    '获取验证码登录',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        
        SizedBox(height: 16.h),
        
        // 账号密码登录按钮
        SizedBox(
          height: 50.h,
          child: ElevatedButton(
            onPressed: () {
              _tabController.animateTo(1);
              setState(() {});
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF5F5F5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
              elevation: 0,
            ),
            child: Text(
              '账号密码登录',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ),
        ),
      ],
    );
  }
  
  // 密码登录内容
  Widget _buildPasswordLoginContent() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // 用户名输入框
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            controller: _usernameController,
            decoration: InputDecoration(
              hintText: '请输入用户名或手机号',
              hintStyle: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[400],
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            ),
          ),
        ),
        
        SizedBox(height: 12.h),
        
        // 密码输入框
        Container(
          decoration: BoxDecoration(
            color: const Color(0xFFF5F5F5),
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            controller: _passwordController,
            obscureText: _obscurePassword,
            decoration: InputDecoration(
              hintText: '请输入密码',
              hintStyle: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[400],
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              suffixIcon: IconButton(
                icon: Icon(
                  _obscurePassword ? Icons.visibility_off_outlined : Icons.visibility_outlined,
                  color: Colors.grey[400],
                  size: 20,
                ),
                onPressed: () {
                  setState(() => _obscurePassword = !_obscurePassword);
                },
              ),
            ),
          ),
        ),
        
        SizedBox(height: 8.h),
        
        // 忘记账号/密码
        Align(
          alignment: Alignment.centerRight,
          child: TextButton(
            onPressed: () {
              Get.toNamed(AppRoutes.forgotPassword, arguments: 0); // 打开Tab 1
            },
            style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 4.h),
              minimumSize: Size(0, 0),
              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
            ),
            child: Text(
              '忘记账号/密码？',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 13.sp,
              ),
            ),
          ),
        ),
        
        SizedBox(height: 16.h),
        
        // 密码登录按钮
        SizedBox(
          height: 50.h,
          child: ElevatedButton(
            onPressed: (_isLoading || 
                       _usernameController.text.trim().isEmpty ||
                       _passwordController.text.isEmpty) 
                ? null 
                : _handlePasswordLoginWithAgreementCheck,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
              elevation: 0,
              disabledBackgroundColor: const Color(0xFFFF6B35).withOpacity(0.3),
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
                    '密码登录',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
                    ),
                  ),
          ),
        ),
        
        SizedBox(height: 16.h),
        
        // 返回验证码登录按钮
        SizedBox(
          height: 50.h,
          child: ElevatedButton(
            onPressed: () {
              _tabController.animateTo(0);
              setState(() {});
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFF5F5F5),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25),
              ),
              elevation: 0,
            ),
            child: Text(
              '验证码登录',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
          ),
        ),
      ],
    );
  }
  
  /// 检查申请状态并跳转到对应页面
  Future<void> _checkApplicationStatus() async {
    try {
      final response = await _apiService.get(
        '${ApiConfig.merchantApplications}/current_status/',
      );

      if (response.data['code'] != 200) {
        // 如果查询失败，默认进入主页
        Get.offAllNamed(AppRoutes.main);
        return;
      }

      final data = response.data['data'];
      final nextAction = data['next_action'];

      // 根据 next_action 跳转到对应页面
      switch (nextAction) {
        case 'create_application':
          // 无申请记录，进入入驻申请表单
          Get.off(() => const ShopInfoFormPage());
          break;

        case 'show_pending':
          // 审核中，显示等待页面
          Get.off(() => ApplicationPendingPage(
                application: data['application'],
              ));
          break;

        case 'show_rejected':
          // 审核不通过，显示拒绝页面
          Get.off(() => ApplicationRejectedPage(
                application: data['application'],
                latestAudit: data['latest_audit'],
              ));
          break;

        case 'go_to_dashboard':
          // 审核通过，进入商家后台
          Get.offAllNamed(AppRoutes.main);
          break;

        default:
          // 未知状态，默认进入主页
          Get.offAllNamed(AppRoutes.main);
      }
    } catch (e) {
      print('检查申请状态失败: $e');
      // 出错时默认进入主页
      Get.offAllNamed(AppRoutes.main);
    }
  }
  
  // 保留原有的方法用于兼容（虽然不再使用）
  Widget _buildPhoneLoginTab() {
    return _buildPhoneLoginContent();
  }
  
  Widget _buildPasswordLoginTab() {
    return _buildPasswordLoginContent();
  }
}

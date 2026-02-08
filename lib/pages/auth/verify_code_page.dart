import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:async';

import 'package:starfood_merchant/services/api_service.dart';
import '../../services/auth_service.dart';
import '../../routes/app_routes.dart';
import '../../config/api_config.dart';
import './application_pending_page.dart';
import './application_rejected_page.dart';
import './shop_info_form_page.dart';
import '../../utils/permission_helper.dart';

class VerifyCodePage extends StatefulWidget {
  const VerifyCodePage({Key? key}) : super(key: key);

  @override
  State<VerifyCodePage> createState() => _VerifyCodePageState();
}

class _VerifyCodePageState extends State<VerifyCodePage> {
  final AuthService _authService = AuthService();
  final ApiService _apiService = ApiService();
  final List<TextEditingController> _controllers = List.generate(
    4,
    (index) => TextEditingController(),
  );
  final List<FocusNode> _focusNodes = List.generate(
    4,
    (index) => FocusNode(),
  );
  final List<String> _previousValues = List.generate(4, (index) => '');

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

    // 🔧 页面加载后自动聚焦到第一个输入框，弹出键盘
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _focusNodes[0].requestFocus();
    });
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
        // 登录成功后根据用户权限决定跳转
        await _handleLoginSuccess(result['data']);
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
                '输入验证码2',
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
                    backgroundColor: const Color(0xFFFF6B35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(25),
                    ),
                    elevation: 0,
                    disabledBackgroundColor:
                        const Color(0xFFFF6B35).withOpacity(0.3),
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
      child: RawKeyboardListener(
        focusNode: FocusNode(),
        onKey: (RawKeyEvent event) {
          // 监听删除键按下事件
          if (event is RawKeyDownEvent) {
            if (event.logicalKey == LogicalKeyboardKey.backspace) {
              // 如果当前框是空的且不是第一个框，删除上一个框
              if (_controllers[index].text.isEmpty && index > 0) {
                setState(() {
                  _controllers[index - 1].clear();
                  _previousValues[index - 1] = '';
                });
                // 移动焦点到上一个框
                _focusNodes[index - 1].requestFocus();
                // 设置光标位置到上一个框的末尾
                _controllers[index - 1].selection = TextSelection.fromPosition(
                  TextPosition(offset: _controllers[index - 1].text.length),
                );
              }
            }
          }
        },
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
              // 有输入内容
              setState(() {
                _previousValues[index] = value;
              });
              // 自动跳转到下一个输入框
              if (index < 3) {
                _focusNodes[index + 1].requestFocus();
              } else {
                // 最后一个输入框，自动验证
                _focusNodes[index].unfocus();
                _verifyCode();
              }
            } else {
              // 当前框变为空（删除操作）
              setState(() {
                if (_previousValues[index].isNotEmpty) {
                  // 当前框之前有内容，现在被删除了
                  _previousValues[index] = '';
                }
              });
            }
          },
          onTap: () {
            // 点击时确保光标位置正确
            setState(() {
              _controllers[index].selection = TextSelection.fromPosition(
                TextPosition(offset: _controllers[index].text.length),
              );
            });
          },
        ),
      ),
    );
  }

  /// 处理登录成功后的跳转逻辑
  Future<void> _handleLoginSuccess(Map<String, dynamic> loginData) async {
    print('🔍 [DEBUG] 处理登录成功，用户数据: $loginData');

    // 获取用户信息
    final user = loginData['user'];
    if (user == null) {
      print('⚠️ [WARN] 用户数据为空，默认进入主页');
      Get.offAllNamed(AppRoutes.main);
      return;
    }

    // 检查用户权限信息
    final isRestaurantAdmin = user['is_restaurant_admin'] ?? false;
    final isRestaurantStaff = user['is_restaurant_staff'] ?? false;
    final isWaiter = user['is_waiter'] ?? false;
    final restaurantRoles = user['restaurant_roles'] ?? [];

    print('🔍 [DEBUG] 权限检查结果:');
    print('  - 是否管理员: $isRestaurantAdmin');
    print('  - 是否员工: $isRestaurantStaff');
    print('  - 是否服务员: $isWaiter');
    print('  - 餐厅角色: $restaurantRoles');

    // 🔐 初始化权限控制系统
    final specificRole = (restaurantRoles as List).isNotEmpty
        ? restaurantRoles.first['role'] ?? ''
        : '';

    // 获取用户级别信息
    print('🔍 [DEBUG] 详细解析用户级别:');
    if ((restaurantRoles as List).isNotEmpty) {
      final firstRole = restaurantRoles.first;
      print('  - 第一个角色数据: $firstRole');
      print('  - 角色中的level字段: ${firstRole['level']}');
      print('  - level字段类型: ${firstRole['level'].runtimeType}');
    }

    final userLevel = (restaurantRoles as List).isNotEmpty
        ? restaurantRoles.first['level'] ?? 3 // 默认为员工级别
        : 3;

    print('🔍 [DEBUG] 最终用户级别: $userLevel (类型: ${userLevel.runtimeType})');

    await PermissionHelper.initializePermissions(
      isAdmin: isRestaurantAdmin,
      isStaff: isRestaurantStaff,
      isWaiter: isWaiter,
      specificRole: specificRole,
      userLevel: userLevel,
    );

    // 🔐 设置当前用户身份信息，用于成员自我管理限制
    final userId = user['id'] ?? user['public_id'] ?? 0;
    final userPhone = _phoneNumber ?? '';
    PermissionHelper.setCurrentUserInfo(
      phone: userPhone,
      userId: userId is int ? userId : int.tryParse(userId.toString()) ?? 0,
    );

    print('🔍 [登录成功] 设置当前用户身份信息: phone=$userPhone, userId=$userId');

    // 判断是否有任何餐厅相关权限
    final hasAnyRestaurantPermission = isRestaurantAdmin ||
        isRestaurantStaff ||
        isWaiter ||
        restaurantRoles.isNotEmpty;

    if (hasAnyRestaurantPermission) {
      // 用户已有餐厅权限（管理员、员工、服务员），直接进入商家主页
      print('✅ [INFO] 用户有餐厅权限，直接进入商家主页');
      Get.offAllNamed(AppRoutes.main);
    } else {
      // 用户没有餐厅权限，需要检查申请状态
      print('ℹ️ [INFO] 用户无餐厅权限，检查申请状态');
      await _checkApplicationStatus();
    }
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
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:starfood_merchant/config/api_config.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/utils/permission_helper.dart';
import 'package:starfood_merchant/utils/auth_helper.dart';

class MemberBenefitPage extends StatefulWidget {
  final int restaurantId;

  const MemberBenefitPage({
    Key? key,
    required this.restaurantId,
  }) : super(key: key);

  @override
  State<MemberBenefitPage> createState() => _MemberBenefitPageState();
}

class _MemberBenefitPageState extends State<MemberBenefitPage> {
  bool _isMemberEnabled = false;
  bool _isLoading = true;
  bool _isEditing = false; // 新增：编辑状态

  // 优惠类型选择
  bool _isDiscountEnabled = false;
  bool _isFullReductionEnabled = false;
  bool _isFreeGiftEnabled = false;

  // 会员折扣配置 - 改为可输入
  final TextEditingController _discountRateController =
      TextEditingController(text: '95');

  // 满减优惠配置
  final TextEditingController _fullReductionMinAmountController =
      TextEditingController(text: '100');
  final TextEditingController _fullReductionDiscountController =
      TextEditingController(text: '5');

  // 自选赠送配置 - 改为可输入
  final TextEditingController _freeGiftMinAmountController =
      TextEditingController(text: '100');
  final TextEditingController _freeGiftNameController =
      TextEditingController(text: '小礼品');

  final ApiService _apiService = ApiService();

  @override
  void initState() {
    super.initState();
    _checkAuthAndLoad();
    // 添加满减金额输入监听器
    _fullReductionMinAmountController.addListener(_updateFullReductionHint);
    // 添加满减金额输入监听器，用于动态计算减免金额
    _fullReductionMinAmountController.addListener(_autoCalculateDiscount);
  }

  /// 检查认证状态并加载数据
  Future<void> _checkAuthAndLoad() async {
    // 检查登录状态
    final isLoggedIn = await AuthHelper.checkLoginStatus();
    if (!isLoggedIn) {
      // 如果未登录，显示错误并返回
      setState(() => _isLoading = false);
      return;
    }

    // 显示Token信息（调试用）
    await AuthHelper.showTokenInfo();

    // 已登录，加载数据
    _loadMemberBenefitSettings();
  }

  @override
  void dispose() {
    _discountRateController.dispose();
    _fullReductionMinAmountController.removeListener(_updateFullReductionHint);
    _fullReductionMinAmountController.removeListener(_autoCalculateDiscount);
    _fullReductionMinAmountController.dispose();
    _fullReductionDiscountController.dispose();
    _freeGiftMinAmountController.dispose();
    _freeGiftNameController.dispose();
    super.dispose();
  }

  /// 加载会员优惠设置
  Future<void> _loadMemberBenefitSettings() async {
    try {
      setState(() => _isLoading = true);

      print('🔍 [会员优惠] 开始加载设置，餐厅ID: ${widget.restaurantId}');

      final response = await _apiService.get(
        '${ApiConfig.memberBenefit}?restaurant_id=${widget.restaurantId}',
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];

        setState(() {
          _isMemberEnabled = data['is_member_enabled'] ?? false;

          // 设置折扣率到控制器中
          _discountRateController.text =
              (data['discount_rate'] ?? 95).toString();

          // 解析优惠类型配置
          final benefitTypes = data['benefit_types'] as List<dynamic>? ?? [];
          _isDiscountEnabled = benefitTypes.contains('discount');
          _isFullReductionEnabled = benefitTypes.contains('full_reduction');
          _isFreeGiftEnabled = benefitTypes.contains('free_gift');

          // 解析满减配置
          if (data['full_reduction_config'] != null) {
            _fullReductionMinAmountController.text =
                data['full_reduction_config']['min_amount']?.toString() ??
                    '100';
            _fullReductionDiscountController.text =
                data['full_reduction_config']['discount_amount']?.toString() ??
                    '5';
          }

          // 解析赠送配置
          if (data['free_gift_config'] != null) {
            _freeGiftMinAmountController.text =
                data['free_gift_config']['min_amount']?.toString() ?? '100';
            _freeGiftNameController.text =
                data['free_gift_config']['gift_name'] ?? '小礼品';
          }

          // 如果会员优惠已开启，默认不进入编辑状态
          _isEditing = !_isMemberEnabled;
        });
      }
    } catch (e) {
      print('❌ 加载会员优惠设置失败: $e');

      // 检查是否是401错误
      if (e.toString().contains('401')) {
        await AuthHelper.handle401Error();
        return;
      }

      Fluttertoast.showToast(msg: '加载设置失败，请重试');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  /// 计算折扣率是否达到95折要求
  bool _validateDiscountRate(double finalPrice, double originalPrice) {
    final actualDiscountRate = finalPrice / originalPrice;
    return actualDiscountRate >= 0.95; // 至少95折
  }

  /// 动态更新满减提示
  void _updateFullReductionHint() {
    setState(() {}); // 触发UI重建以更新提示文案
  }

  /// 自动计算减免金额
  void _autoCalculateDiscount() {
    final minAmountText = _fullReductionMinAmountController.text;
    final minAmount = double.tryParse(minAmountText);

    if (minAmount != null && minAmount > 0) {
      // 计算建议的减免金额（5%，确保不低于95折）
      final suggestedDiscount = (minAmount * 0.05).toInt();

      // 只有当当前减免输入框为空或者值不合理时才自动填入
      final currentDiscountText = _fullReductionDiscountController.text;
      final currentDiscount = double.tryParse(currentDiscountText);

      if (currentDiscountText.isEmpty ||
          currentDiscount == null ||
          currentDiscount <= 0 ||
          currentDiscount > minAmount * 0.05) {
        _fullReductionDiscountController.text = suggestedDiscount.toString();
      }
    } else if (minAmountText.isEmpty) {
      // 如果满减金额输入框为空，清空减免金额输入框
      _fullReductionDiscountController.clear();
    }
  }

  /// 获取动态减免提示
  String _getDynamicDiscountHint() {
    final minAmount = double.tryParse(_fullReductionMinAmountController.text);
    if (minAmount == null || minAmount <= 0) {
      return '5'; // 默认提示
    }
    final suggestedDiscount = (minAmount * 0.05).toInt();
    return suggestedDiscount.toString();
  }

  /// 计算满减最大减免金额
  String _getFullReductionHint() {
    final minAmount = double.tryParse(_fullReductionMinAmountController.text);
    if (minAmount == null || minAmount <= 0) {
      return '系统审核：满减后最终价格不能低于原价的95%';
    }
    final maxDiscount = (minAmount * 0.05).toInt();
    return '系统审核：满${minAmount.toInt()}最多减${maxDiscount}元（不低于95折）';
  }

  /// 进入编辑模式
  void _enterEditMode() {
    setState(() {
      _isEditing = true;
    });
  }

  /// 检查编辑状态的包装方法
  void _handleBenefitToggle(String benefitType) {
    if (!_isEditing) {
      Fluttertoast.showToast(
        msg: '编辑模式才可以修改',
        backgroundColor: Colors.orange,
        textColor: Colors.white,
      );
      return;
    }
    _toggleBenefit(benefitType);
  }

  /// 取消参与会员优惠
  Future<void> _disableMemberBenefit() async {
    try {
      setState(() => _isLoading = true);

      final requestData = {
        'restaurant_id': widget.restaurantId,
        'is_member_enabled': false, // 禁用会员优惠
        'benefit_types': [], // 清空所有优惠类型
      };

      final response = await _apiService.post(
        ApiConfig.memberBenefit,
        data: requestData,
      );

      if (response.data['success'] == true) {
        setState(() {
          _isMemberEnabled = false;
          _isDiscountEnabled = false;
          _isFullReductionEnabled = false;
          _isFreeGiftEnabled = false;
          _isEditing = false;
        });

        Fluttertoast.showToast(
          msg: '已取消参与会员优惠',
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
      } else {
        throw Exception(response.data['message'] ?? '取消失败');
      }
    } catch (e) {
      print('❌ 取消会员优惠失败: $e');
      Fluttertoast.showToast(
        msg: '取消失败: $e',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  /// 显示不参与优惠确认弹窗
  void _showNoDiscountConfirmDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20),
          ),
          child: Container(
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(20),
              gradient: const LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  Color(0xFFFFF8E1),
                  Colors.white,
                ],
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 图标
                Container(
                  width: 80.w,
                  height: 80.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                  ),
                  child: Icon(
                    Icons.help_outline_rounded,
                    size: 40.sp,
                    color: const Color(0xFFFF6B35),
                  ),
                ),
                SizedBox(height: 20.h),

                // 标题
                Text(
                  '确认不参与优惠？',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),

                // 描述
                Text(
                  '您没有选择任何优惠类型，\n这意味着将不参与会员优惠活动',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                    height: 1.4,
                  ),
                ),
                SizedBox(height: 24.h),

                // 按钮
                Row(
                  children: [
                    // 取消按钮
                    Expanded(
                      child: Container(
                        height: 44.h,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          border: Border.all(
                            color: Colors.grey.withOpacity(0.3),
                            width: 1,
                          ),
                        ),
                        child: TextButton(
                          onPressed: () => Navigator.of(context).pop(),
                          style: TextButton.styleFrom(
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                          child: Text(
                            '取消',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),

                    // 确定按钮
                    Expanded(
                      child: Container(
                        height: 44.h,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(22),
                          gradient: const LinearGradient(
                            colors: [
                              Color(0xFFFF6B35),
                              Color(0xFFFF8A65),
                            ],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFFFF6B35).withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 6),
                            ),
                          ],
                        ),
                        child: TextButton(
                          onPressed: () {
                            Navigator.of(context).pop();
                            _disableMemberBenefit();
                          },
                          style: TextButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(22),
                            ),
                          ),
                          child: Text(
                            '确定',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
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
        );
      },
    );
  }

  /// 保存会员优惠设置
  Future<void> _saveMemberBenefitSettings() async {
    // 权限检查
    if (!PermissionHelper.canEditMemberBenefit()) {
      Fluttertoast.showToast(
        msg: '当前为员工账号，仅可查看',
        backgroundColor: Colors.orange,
        textColor: Colors.white,
      );
      return;
    }

    // 校验：如果一个优惠都不选择，询问是否不参与优惠
    if (_isMemberEnabled &&
        !_isDiscountEnabled &&
        !_isFullReductionEnabled &&
        !_isFreeGiftEnabled) {
      _showNoDiscountConfirmDialog();
      return;
    }

    // 校验会员折扣（最低95折）
    if (_isDiscountEnabled) {
      final discountRate = double.tryParse(_discountRateController.text);
      if (discountRate == null || discountRate < 95 || discountRate > 100) {
        Fluttertoast.showToast(
          msg: '折扣力度必须在95-100之间（最低95折）',
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
        return;
      }
    }

    // 校验满减配置（满减后需达到95折要求）
    if (_isFullReductionEnabled) {
      final minAmount = double.tryParse(_fullReductionMinAmountController.text);
      final discountAmount =
          double.tryParse(_fullReductionDiscountController.text);

      if (minAmount == null || minAmount <= 0) {
        Fluttertoast.showToast(msg: '请输入有效的满减最低消费金额');
        return;
      }

      if (discountAmount == null || discountAmount <= 0) {
        Fluttertoast.showToast(msg: '请输入有效的满减金额');
        return;
      }

      // 检查满减是否达到95折要求
      final finalPrice = minAmount - discountAmount;
      if (!_validateDiscountRate(finalPrice, minAmount)) {
        Fluttertoast.showToast(
          msg:
              '满减优惠不能超过5%（满${minAmount.toInt()}最多减${(minAmount * 0.05).toInt()}）',
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
        return;
      }
    }

    // 校验赠送配置
    if (_isFreeGiftEnabled) {
      final minAmount = double.tryParse(_freeGiftMinAmountController.text);
      final giftName = _freeGiftNameController.text.trim();

      if (minAmount == null || minAmount <= 0) {
        Fluttertoast.showToast(msg: '请输入有效的赠送最低消费金额');
        return;
      }

      if (giftName.isEmpty) {
        Fluttertoast.showToast(msg: '请填写赠送物品名称');
        return;
      }
    }

    try {
      setState(() => _isLoading = true);

      final benefitTypes = <String>[];
      if (_isDiscountEnabled) benefitTypes.add('discount');
      if (_isFullReductionEnabled) benefitTypes.add('full_reduction');
      if (_isFreeGiftEnabled) benefitTypes.add('free_gift');

      final requestData = {
        'restaurant_id': widget.restaurantId,
        'is_member_enabled': _isMemberEnabled,
        'benefit_types': benefitTypes,
        'discount_rate':
            _isDiscountEnabled ? int.parse(_discountRateController.text) : 95,
        'full_reduction_config': _isFullReductionEnabled
            ? {
                'min_amount':
                    double.parse(_fullReductionMinAmountController.text),
                'discount_amount':
                    double.parse(_fullReductionDiscountController.text),
              }
            : null,
        'free_gift_config': _isFreeGiftEnabled
            ? {
                'min_amount': double.parse(_freeGiftMinAmountController.text),
                'gift_name': _freeGiftNameController.text.trim(),
              }
            : null,
      };

      final response = await _apiService.post(
        ApiConfig.memberBenefit,
        data: requestData,
      );

      if (response.data['success'] == true) {
        setState(() {
          _isMemberEnabled = true;
          _isEditing = false; // 保存成功后退出编辑状态
        });

        Fluttertoast.showToast(
          msg: '会员优惠设置已保存',
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
        // 不再直接返回，而是停留在页面上
      } else {
        throw Exception(response.data['message'] ?? '保存失败');
      }
    } catch (e) {
      print('❌ 保存会员优惠设置失败: $e');
      Fluttertoast.showToast(
        msg: '保存失败: $e',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
          colors: [
            Color(0xFFFFF8E1), // 浅黄色
            Colors.white, // 白色
          ],
          stops: [0.0, 1],
        ),
      ),
      child: Scaffold(
        backgroundColor: Colors.transparent,
        appBar: AppBar(
          elevation: 0,
          backgroundColor: const Color(0xFFFFF8E1), // 浅黄色背景
          foregroundColor: Colors.black87,
          title: Text(
            '会员优惠',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          centerTitle: true,
        ),
        body: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : Column(
                children: [
                  // 主要内容区域
                  Expanded(
                    child: SingleChildScrollView(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          // _buildHeaderSection(),
                          _buildCoreAdvantages(),
                          if (_isMemberEnabled) ...[
                            _buildBenefitConfiguration(),
                          ] else ...[
                            _buildIntroductionSection(),
                          ],
                        ],
                      ),
                    ),
                  ),
                  // 固定在底部的保存按钮
                  _buildBottomActionButton(),
                ],
              ),
      ),
    );
  }

  /// 构建空规则警告提示
  Widget _buildEmptyRulesWarning() {
    // 检查是否有任何规则被启用
    bool hasActiveRules =
        _isDiscountEnabled || _isFullReductionEnabled || _isFreeGiftEnabled;

    if (hasActiveRules) {
      return const SizedBox.shrink(); // 如果有规则，不显示警告
    }

    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF8E1),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
            color: const Color(0xFFFFB74D).withOpacity(0.3), width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF8F00).withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: const Color(0xFFFF8F00),
            size: 24.sp,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '⚠️ 当前未配置任何会员优惠规则',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFE65100),
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '开启后需至少设置 1 种优惠类型，才会对用户生效',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: const Color(0xFFEF6C00),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建顶部标题区域
  Widget _buildHeaderSection() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24.w, 32.h, 24.w, 24.h),
      decoration: BoxDecoration(
        color: Colors.white,
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '会员优惠系统',
                  style: TextStyle(
                    fontSize: 24.sp,
                    fontWeight: FontWeight.w800,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '为会员用户提供专属优惠，提升客户粘性',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFFFC107), Color(0xFFFF9800)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(20),
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFFC107).withOpacity(0.3),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  Icons.star_rounded,
                  size: 16.sp,
                  color: Colors.white,
                ),
                SizedBox(width: 4.w),
                Text(
                  '优惠',
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建核心优势区域
  Widget _buildCoreAdvantages() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 24.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '核心优势',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 16.h),
          Row(
            children: [
              Expanded(
                child: Container(
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFFF6B35).withOpacity(0.1),
                        const Color(0xFFFF8A65).withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFFF6B35).withOpacity(0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '吸引进店',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '营造优惠专属的氛围',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[600],
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Container(
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      colors: [
                        const Color(0xFFFF6B35).withOpacity(0.1),
                        const Color(0xFFFF8A65).withOpacity(0.05),
                      ],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(
                      color: const Color(0xFFFF6B35).withOpacity(0.2),
                    ),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '提升客单',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '让用户下单买得更多',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[600],
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 24.h),
        ],
      ),
    );
  }

  /// 构建优惠配置区域
  Widget _buildBenefitConfiguration() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 24.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '优惠配置',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 16.h),
          _buildEmptyRulesWarning(),
          SizedBox(height: 16.h),
          _buildBenefitConfigCard(), // 新的整体卡片
          SizedBox(height: 32.h),
        ],
      ),
    );
  }

  /// 构建优惠配置整体卡片
  Widget _buildBenefitConfigCard() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 20,
            offset: const Offset(0, 4),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        children: [
          _buildBenefitItem(
            icon: Icons.percent_rounded,
            title: '会员折扣',
            subtitle: '为会员用户提供专属折扣',
            isEnabled: _isDiscountEnabled,
            onTap: () => _handleBenefitToggle('discount'),
            contentBuilder: () => _buildDiscountContent(),
          ),
          _buildDivider(),
          _buildBenefitItem(
            icon: Icons.money_off_rounded,
            title: '满减优惠',
            subtitle: '满足条件可减免相应金额',
            isEnabled: _isFullReductionEnabled,
            onTap: () => _handleBenefitToggle('fullReduction'),
            contentBuilder: () => _buildFullReductionContent(),
          ),
          _buildDivider(),
          _buildBenefitItem(
            icon: Icons.card_giftcard_rounded,
            title: '自选赠送',
            subtitle: '满足条件赠送指定礼品',
            isEnabled: _isFreeGiftEnabled,
            onTap: () => _handleBenefitToggle('freeGift'),
            contentBuilder: () => _buildFreeGiftContent(),
          ),
        ],
      ),
    );
  }

  /// 切换优惠项状态
  void _toggleBenefit(String type) {
    final canEdit = PermissionHelper.canEditMemberBenefit();
    if (!canEdit) return;

    setState(() {
      switch (type) {
        case 'discount':
          _isDiscountEnabled = !_isDiscountEnabled;
          break;
        case 'fullReduction':
          _isFullReductionEnabled = !_isFullReductionEnabled;
          break;
        case 'freeGift':
          _isFreeGiftEnabled = !_isFreeGiftEnabled;
          break;
      }
    });
  }

  /// 构建优惠项
  Widget _buildBenefitItem({
    required IconData icon,
    required String title,
    required String subtitle,
    required bool isEnabled,
    required VoidCallback onTap,
    required Widget Function() contentBuilder,
  }) {
    return Column(
      children: [
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Container(
            padding: EdgeInsets.all(20.w),
            child: Row(
              children: [
                Container(
                  width: 48.w,
                  height: 48.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: isEnabled
                        ? const LinearGradient(
                            colors: [Color(0xFFFF6B35), Color(0xFFFF8A65)],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          )
                        : LinearGradient(
                            colors: [
                              Colors.grey.withOpacity(0.3),
                              Colors.grey.withOpacity(0.2)
                            ],
                          ),
                    boxShadow: isEnabled
                        ? [
                            BoxShadow(
                              color: const Color(0xFFFF6B35).withOpacity(0.3),
                              blurRadius: 12,
                              offset: const Offset(0, 4),
                            ),
                          ]
                        : null,
                  ),
                  child: Icon(
                    icon,
                    size: 24.sp,
                    color: isEnabled ? Colors.white : Colors.grey[400],
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 明显的开关按钮
                    GestureDetector(
                      onTap: !_isEditing
                          ? () {
                              Fluttertoast.showToast(
                                msg: '编辑模式才可以修改',
                                backgroundColor: Colors.orange,
                                textColor: Colors.white,
                              );
                            }
                          : null,
                      child: Switch(
                        value: isEnabled,
                        onChanged: _isEditing ? (value) => onTap() : null,
                        activeColor: const Color(0xFFFF6B35),
                        inactiveThumbColor: Colors.grey[400],
                        activeTrackColor:
                            const Color(0xFFFF6B35).withOpacity(0.3),
                        inactiveTrackColor: Colors.grey.withOpacity(0.3),
                        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
                      ),
                    ),
                    SizedBox(width: 8.w),
                    AnimatedRotation(
                      duration: const Duration(milliseconds: 200),
                      turns: isEnabled ? 0.25 : 0,
                      child: Icon(
                        Icons.chevron_right,
                        color: Colors.grey[400],
                        size: 20.sp,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        AnimatedContainer(
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeInOut,
          height: isEnabled ? null : 0,
          child: AnimatedOpacity(
            duration: const Duration(milliseconds: 200),
            opacity: isEnabled ? 1.0 : 0.0,
            child: isEnabled
                ? Container(
                    padding: EdgeInsets.fromLTRB(20.w, 0, 20.w, 20.w),
                    child: contentBuilder(),
                  )
                : const SizedBox(),
          ),
        ),
      ],
    );
  }

  /// 构建分隔线
  Widget _buildDivider() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20.w),
      height: 1,
      color: Colors.grey.withOpacity(0.1),
    );
  }

  /// 构建折扣内容
  Widget _buildDiscountContent() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '折扣力度：',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(width: 12.w),
              Container(
                width: 80.w,
                height: 40.h,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: TextField(
                  controller: _discountRateController,
                  enabled: canEdit && _isEditing,
                  textAlign: TextAlign.center,
                  keyboardType: TextInputType.number,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFF6B35),
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    suffixText: '折',
                    suffixStyle: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[600],
                    ),
                    contentPadding: EdgeInsets.symmetric(horizontal: 8.w),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16.sp,
                  color: const Color(0xFFFF8A65),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    '系统审核：折扣力度最低95折，超过限制将审核不通过',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFFFF8A65),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建满减内容
  Widget _buildFullReductionContent() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 添加计算提示
          Container(
            padding: EdgeInsets.symmetric(vertical: 8.h, horizontal: 12.w),
            decoration: BoxDecoration(
              color: const Color(0xFFF0F8FF),
              borderRadius: BorderRadius.circular(8),
              border:
                  Border.all(color: const Color(0xFFFF6B35).withOpacity(0.2)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Text(
                  '输入满减金额，自动计算建议减免额度',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: const Color(0xFFFF6B35),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '满',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                width: 70.w,
                height: 40.h,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: TextField(
                  controller: _fullReductionMinAmountController,
                  enabled: canEdit && _isEditing,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFF6B35),
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: '100',
                    hintStyle: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[400],
                    ),
                    contentPadding: EdgeInsets.symmetric(horizontal: 4.w),
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                '减',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                width: 70.w,
                height: 40.h,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: TextField(
                  controller: _fullReductionDiscountController,
                  enabled: canEdit && _isEditing,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFF6B35),
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: _getDynamicDiscountHint(),
                    hintStyle: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[400],
                    ),
                    contentPadding: EdgeInsets.symmetric(horizontal: 4.w),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16.sp,
                  color: const Color(0xFFFF8A65),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    _getFullReductionHint(),
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFFFF8A65),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建自选赠送内容
  Widget _buildFreeGiftContent() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFAFAFA),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                '满',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                width: 70.w,
                height: 40.h,
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: TextField(
                  controller: _freeGiftMinAmountController,
                  enabled: canEdit && _isEditing,
                  keyboardType: TextInputType.number,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFFFF6B35),
                  ),
                  decoration: InputDecoration(
                    border: InputBorder.none,
                    hintText: '100',
                    hintStyle: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[400],
                    ),
                    contentPadding: EdgeInsets.symmetric(horizontal: 4.w),
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                '赠送',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Text(
            '赠送物品名称：',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 8.h),
          Container(
            width: double.infinity,
            height: 40.h,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey.withOpacity(0.3)),
              borderRadius: BorderRadius.circular(8),
            ),
            child: TextField(
              controller: _freeGiftNameController,
              enabled: canEdit && _isEditing,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
              decoration: InputDecoration(
                border: InputBorder.none,
                hintText: '如：小礼品、饮料、甜品等',
                hintStyle: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[400],
                ),
                contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
              ),
            ),
          ),
          SizedBox(height: 12.h),
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: const Color(0xFFFFF3E0),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  size: 16.sp,
                  color: const Color(0xFFFF8A65),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    '商家自由填写赠送物品，系统仅做内容审核',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFFFF8A65),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建介绍区域
  Widget _buildIntroductionSection() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 24.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '优惠介绍',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w700,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 16.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(
                color: Colors.white,
              ),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '会员优惠系统可以让您的店铺更具吸引力，提高用户的购买频率和客单价。通过设置多种优惠类型，满足不同用户的需求。',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[700],
                    height: 1.6,
                  ),
                ),
                SizedBox(height: 16.h),
                Text(
                  '支持的优惠类型：',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '第一类：会员折扣，直接享受打折优惠，适用于普通会员。\n\n第二类：满减优惠，购买满一定金额可以减免相应费用，适合提升客单价。\n\n第三类：自选赠送，购买满一定金额可以获得指定礼品，增加用户体验。',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 32.h),
        ],
      ),
    );
  }

  /// 构建会员优惠开关卡片（旧版本，不再使用）
  Widget _buildMemberToggleCard() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: Colors.grey.withOpacity(0.08),
          width: 1,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 20,
            offset: const Offset(0, 8),
            spreadRadius: 0,
          ),
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 6,
            offset: const Offset(0, 2),
            spreadRadius: 0,
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (!canEdit) ...[
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: Colors.grey.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.grey[600],
                    size: 16.sp,
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    '当前为员工账号，仅可查看',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 16.h),
          ],
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '是否开启会员优惠',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
              Switch(
                value: _isMemberEnabled,
                onChanged: canEdit
                    ? (value) {
                        setState(() {
                          _isMemberEnabled = value;
                        });
                      }
                    : null,
                activeColor: const Color(0xFFFF6B35),
                inactiveThumbColor: canEdit ? null : Colors.grey,
                inactiveTrackColor:
                    canEdit ? null : Colors.grey.withOpacity(0.3),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 构建优惠类型选择卡片（旧版本，不再使用）
  Widget _buildBenefitTypesCard() {
    return Container();
  }

  /// 构建会员折扣卡片
  Widget _buildDiscountCard() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        gradient: _isDiscountEnabled
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFFF6B35).withOpacity(0.12),
                  const Color(0xFFFF6B35).withOpacity(0.06),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFF8F9FA),
                  const Color(0xFFF2F3F5),
                ],
              ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _isDiscountEnabled
              ? const Color(0xFFFF6B35).withOpacity(0.3)
              : Colors.grey.withOpacity(0.15),
          width: _isDiscountEnabled ? 2 : 1,
        ),
        boxShadow: _isDiscountEnabled
            ? [
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.15),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                  spreadRadius: 0,
                ),
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _isDiscountEnabled
                      ? const LinearGradient(
                          colors: [Color(0xFFFF6B35), Color(0xFFFF8A65)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            Colors.grey.withOpacity(0.3),
                            Colors.grey.withOpacity(0.2)
                          ],
                        ),
                  boxShadow: _isDiscountEnabled
                      ? [
                          BoxShadow(
                            color: const Color(0xFFFF6B35).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  _isDiscountEnabled
                      ? Icons.percent_rounded
                      : Icons.percent_outlined,
                  size: 24.sp,
                  color: _isDiscountEnabled ? Colors.white : Colors.grey[400],
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '会员折扣',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '为会员用户提供专属折扣',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isDiscountEnabled,
                onChanged: canEdit
                    ? (value) {
                        setState(() {
                          _isDiscountEnabled = value;
                        });
                      }
                    : null,
                activeColor: const Color(0xFFFF6B35),
                inactiveThumbColor: canEdit ? null : Colors.grey,
                inactiveTrackColor:
                    canEdit ? null : Colors.grey.withOpacity(0.3),
              ),
            ],
          ),
          if (_isDiscountEnabled) ...[
            SizedBox(height: 20.h),
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '折扣力度：',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Container(
                        width: 80.w,
                        height: 40.h,
                        decoration: BoxDecoration(
                          border:
                              Border.all(color: Colors.grey.withOpacity(0.3)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextField(
                          controller: _discountRateController,
                          enabled: canEdit && _isEditing,
                          textAlign: TextAlign.center,
                          keyboardType: TextInputType.number,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFF6B35),
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            suffixText: '折',
                            suffixStyle: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[600],
                            ),
                            contentPadding:
                                EdgeInsets.symmetric(horizontal: 8.w),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16.sp,
                          color: const Color(0xFFFF8A65),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            '系统审核：折扣力度最低95折，超过限制将审核不通过',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFFFF8A65),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建满减优惠卡片
  Widget _buildFullReductionCard() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        gradient: _isFullReductionEnabled
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFFF6B35).withOpacity(0.12),
                  const Color(0xFFFF6B35).withOpacity(0.06),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFF8F9FA),
                  const Color(0xFFF2F3F5),
                ],
              ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _isFullReductionEnabled
              ? const Color(0xFFFF6B35).withOpacity(0.3)
              : Colors.grey.withOpacity(0.15),
          width: _isFullReductionEnabled ? 2 : 1,
        ),
        boxShadow: _isFullReductionEnabled
            ? [
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.15),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                  spreadRadius: 0,
                ),
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _isFullReductionEnabled
                      ? const LinearGradient(
                          colors: [Color(0xFFFF6B35), Color(0xFFFF8A65)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            Colors.grey.withOpacity(0.3),
                            Colors.grey.withOpacity(0.2)
                          ],
                        ),
                  boxShadow: _isFullReductionEnabled
                      ? [
                          BoxShadow(
                            color: const Color(0xFFFF6B35).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  _isFullReductionEnabled
                      ? Icons.money_off_rounded
                      : Icons.money_off_outlined,
                  size: 24.sp,
                  color:
                      _isFullReductionEnabled ? Colors.white : Colors.grey[400],
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '满减优惠',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '满足条件可减免相应金额',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isFullReductionEnabled,
                onChanged: canEdit
                    ? (value) {
                        setState(() {
                          _isFullReductionEnabled = value;
                        });
                      }
                    : null,
                activeColor: const Color(0xFFFF6B35),
                inactiveThumbColor: canEdit ? null : Colors.grey,
                inactiveTrackColor:
                    canEdit ? null : Colors.grey.withOpacity(0.3),
              ),
            ],
          ),
          if (_isFullReductionEnabled) ...[
            SizedBox(height: 20.h),
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '满',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        width: 70.w,
                        height: 40.h,
                        decoration: BoxDecoration(
                          border:
                              Border.all(color: Colors.grey.withOpacity(0.3)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextField(
                          controller: _fullReductionMinAmountController,
                          enabled: canEdit && _isEditing,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFF6B35),
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: '100',
                            hintStyle: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[400],
                            ),
                            contentPadding:
                                EdgeInsets.symmetric(horizontal: 4.w),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '减',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        width: 70.w,
                        height: 40.h,
                        decoration: BoxDecoration(
                          border:
                              Border.all(color: Colors.grey.withOpacity(0.3)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextField(
                          controller: _fullReductionDiscountController,
                          enabled: canEdit && _isEditing,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFF6B35),
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: '5',
                            hintStyle: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[400],
                            ),
                            contentPadding:
                                EdgeInsets.symmetric(horizontal: 4.w),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12.h),
                  Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16.sp,
                          color: const Color(0xFFFF8A65),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            _getFullReductionHint(),
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFFFF8A65),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建自选赠送卡片
  Widget _buildFreeGiftCard() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        gradient: _isFreeGiftEnabled
            ? LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFFF6B35).withOpacity(0.12),
                  const Color(0xFFFF6B35).withOpacity(0.06),
                ],
              )
            : LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [
                  const Color(0xFFF8F9FA),
                  const Color(0xFFF2F3F5),
                ],
              ),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(
          color: _isFreeGiftEnabled
              ? const Color(0xFFFF6B35).withOpacity(0.3)
              : Colors.grey.withOpacity(0.15),
          width: _isFreeGiftEnabled ? 2 : 1,
        ),
        boxShadow: _isFreeGiftEnabled
            ? [
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.15),
                  blurRadius: 16,
                  offset: const Offset(0, 4),
                  spreadRadius: 0,
                ),
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.08),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ]
            : [
                BoxShadow(
                  color: Colors.black.withOpacity(0.03),
                  blurRadius: 12,
                  offset: const Offset(0, 3),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: _isFreeGiftEnabled
                      ? const LinearGradient(
                          colors: [Color(0xFFFF6B35), Color(0xFFFF8A65)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : LinearGradient(
                          colors: [
                            Colors.grey.withOpacity(0.3),
                            Colors.grey.withOpacity(0.2)
                          ],
                        ),
                  boxShadow: _isFreeGiftEnabled
                      ? [
                          BoxShadow(
                            color: const Color(0xFFFF6B35).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ]
                      : null,
                ),
                child: Icon(
                  _isFreeGiftEnabled
                      ? Icons.card_giftcard_rounded
                      : Icons.card_giftcard_outlined,
                  size: 24.sp,
                  color: _isFreeGiftEnabled ? Colors.white : Colors.grey[400],
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '自选赠送',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w700,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '满足条件赠送指定礼品',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),
              ),
              Switch(
                value: _isFreeGiftEnabled,
                onChanged: canEdit
                    ? (value) {
                        setState(() {
                          _isFreeGiftEnabled = value;
                        });
                      }
                    : null,
                activeColor: const Color(0xFFFF6B35),
                inactiveThumbColor: canEdit ? null : Colors.grey,
                inactiveTrackColor:
                    canEdit ? null : Colors.grey.withOpacity(0.3),
              ),
            ],
          ),
          if (_isFreeGiftEnabled) ...[
            SizedBox(height: 20.h),
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey.withOpacity(0.1)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Text(
                        '满',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        width: 70.w,
                        height: 40.h,
                        decoration: BoxDecoration(
                          border:
                              Border.all(color: Colors.grey.withOpacity(0.3)),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: TextField(
                          controller: _freeGiftMinAmountController,
                          enabled: canEdit && _isEditing,
                          keyboardType: TextInputType.number,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFFFF6B35),
                          ),
                          decoration: InputDecoration(
                            border: InputBorder.none,
                            hintText: '100',
                            hintStyle: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[400],
                            ),
                            contentPadding:
                                EdgeInsets.symmetric(horizontal: 4.w),
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '赠送',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    '赠送物品名称：',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Container(
                    width: double.infinity,
                    height: 40.h,
                    decoration: BoxDecoration(
                      border: Border.all(color: Colors.grey.withOpacity(0.3)),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: TextField(
                      controller: _freeGiftNameController,
                      enabled: canEdit && _isEditing,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                      decoration: InputDecoration(
                        border: InputBorder.none,
                        hintText: '如：小礼品、饮料、甜品等',
                        hintStyle: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[400],
                        ),
                        contentPadding: EdgeInsets.symmetric(horizontal: 12.w),
                      ),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFFF3E0),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16.sp,
                          color: const Color(0xFFFF8A65),
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            '商家自由填写赠送物品，系统仅做内容审核',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFFFF8A65),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建底部操作按钮
  Widget _buildBottomActionButton() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    // 根据会员优惠状态和编辑状态显示不同的按钮文字和操作
    String buttonText;
    VoidCallback buttonAction;

    if (!_isMemberEnabled) {
      // 未开启会员优惠
      buttonText = '开启会员优惠';
      buttonAction = _enableMemberBenefit;
    } else if (_isEditing) {
      // 已开启且正在编辑
      buttonText = '保存设置';
      buttonAction = _saveMemberBenefitSettings;
    } else {
      // 已开启但未在编辑
      buttonText = '编辑优惠';
      buttonAction = _enterEditMode;
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.fromLTRB(24.w, 20.h, 24.w, 24.h),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
            spreadRadius: 0,
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: Container(
          width: double.infinity,
          height: 56.h,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(28),
            gradient: canEdit && !_isLoading
                ? const LinearGradient(
                    begin: Alignment.centerLeft,
                    end: Alignment.centerRight,
                    colors: [
                      Color(0xFFFF6B35),
                      Color(0xFFFF8A65),
                    ],
                  )
                : null,
            color: canEdit && !_isLoading ? null : Colors.grey.withOpacity(0.3),
            boxShadow: canEdit && !_isLoading
                ? [
                    BoxShadow(
                      color: const Color(0xFFFF6B35).withOpacity(0.4),
                      blurRadius: 16,
                      offset: const Offset(0, 8),
                      spreadRadius: 0,
                    ),
                  ]
                : null,
          ),
          child: ElevatedButton(
            onPressed: canEdit && !_isLoading ? buttonAction : null,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              elevation: 0,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(28),
              ),
            ),
            child: _isLoading
                ? SizedBox(
                    width: 24.w,
                    height: 24.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 3,
                      color: Colors.white,
                    ),
                  )
                : Text(
                    buttonText,
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w700,
                      letterSpacing: 0.5,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// 开启会员优惠
  void _enableMemberBenefit() {
    setState(() {
      _isMemberEnabled = true;
    });
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:starfood_merchant/config/api_config.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/utils/permission_helper.dart';
import 'package:starfood_merchant/utils/auth_helper.dart';

// 赠送规则类型枚举
enum GiftRuleType {
  consume, // 消费即赠送xxx
  fullAmount, // 消费满xx元，赠送xx
  custom, // 自定义
}

/// 单个物品类
class GiftItem {
  final String id;
  String name;
  final TextEditingController controller;

  GiftItem({
    required this.id,
    this.name = '',
  }) : controller = TextEditingController(text: name);

  void dispose() {
    controller.dispose();
  }

  // 更新名称并同步到控制器
  void updateName(String newName) {
    name = newName;
    if (controller.text != newName) {
      controller.text = newName;
    }
  }
}

/// 折扣阶梯模型类
class DiscountTier {
  final String id;
  double minAmount;
  int discountRate;
  final TextEditingController minAmountController;
  final TextEditingController discountRateController;

  DiscountTier({
    required this.id,
    this.minAmount = 0,
    this.discountRate = 95,
  })  : minAmountController = TextEditingController(text: minAmount.toString()),
        discountRateController =
            TextEditingController(text: discountRate.toString());

  void dispose() {
    minAmountController.dispose();
    discountRateController.dispose();
  }

  Map<String, dynamic> toJson() {
    return {
      'min_amount': double.tryParse(minAmountController.text) ?? minAmount,
      'discount_rate':
          int.tryParse(discountRateController.text) ?? discountRate,
    };
  }
}

/// 满减阶梯模型类
class FullReductionTier {
  final String id;
  double minAmount;
  double discountAmount;
  final TextEditingController minAmountController;
  final TextEditingController discountAmountController;

  FullReductionTier({
    required this.id,
    this.minAmount = 100,
    this.discountAmount = 5,
  })  : minAmountController = TextEditingController(text: minAmount.toString()),
        discountAmountController =
            TextEditingController(text: discountAmount.toString());

  void dispose() {
    minAmountController.dispose();
    discountAmountController.dispose();
  }

  Map<String, dynamic> toJson() {
    return {
      'min_amount': double.tryParse(minAmountController.text) ?? minAmount,
      'discount_amount':
          double.tryParse(discountAmountController.text) ?? discountAmount,
    };
  }
}

/// 赠送规则模型类
class GiftRule {
  final String id;
  GiftRuleType type;
  double? minAmount;
  String customDescription;
  final List<GiftItem> giftItems;
  final TextEditingController minAmountController;
  final TextEditingController customDescriptionController;
  bool isDropdownExpanded;

  GiftRule({
    required this.id,
    required this.type,
    this.minAmount,
    this.customDescription = '',
    List<GiftItem>? giftItems,
  })  : minAmountController =
            TextEditingController(text: minAmount?.toString() ?? ''),
        customDescriptionController =
            TextEditingController(text: customDescription),
        giftItems = giftItems ??
            [GiftItem(id: DateTime.now().millisecondsSinceEpoch.toString())],
        isDropdownExpanded = false;

  void dispose() {
    minAmountController.dispose();
    customDescriptionController.dispose();
    for (final item in giftItems) {
      item.dispose();
    }
  }

  // 添加新物品
  void addGiftItem() {
    giftItems
        .add(GiftItem(id: DateTime.now().millisecondsSinceEpoch.toString()));
  }

  // 删除物品
  void removeGiftItem(String itemId) {
    final itemIndex = giftItems.indexWhere((item) => item.id == itemId);
    if (itemIndex != -1 && giftItems.length > 1) {
      giftItems[itemIndex].dispose();
      giftItems.removeAt(itemIndex);
    }
  }

  // 获取所有物品名称列表
  List<String> getGiftNames() {
    return giftItems
        .map((item) => item.controller.text.trim())
        .where((name) => name.isNotEmpty)
        .toList();
  }
}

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
  bool _isEditing = true; // 纯编辑模式，默认开启编辑

  // 优惠类型选择
  bool _isDiscountEnabled = false;
  bool _isFullReductionEnabled = false;
  bool _isFreeGiftEnabled = false;

  // 会员折扣配置 - 改为可输入
  final TextEditingController _discountRateController =
      TextEditingController(text: '95');

  // 阶梯折扣配置
  List<DiscountTier> _discountTiers = [];

  // 满减优惠配置
  final TextEditingController _fullReductionMinAmountController =
      TextEditingController(text: '100');
  final TextEditingController _fullReductionDiscountController =
      TextEditingController(text: '5');

  // 阶梯满减配置
  List<FullReductionTier> _fullReductionTiers = [];

  // 自选赠送配置 - 动态规则列表
  List<GiftRule> _giftRules = [];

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
      // 保存成功后返回到显示页面
      Navigator.pop(context, true);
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

    // 清理阶梯折扣控制器
    for (var tier in _discountTiers) {
      tier.dispose();
    }
    _discountTiers.clear();

    // 清理阶梯满减控制器
    for (var tier in _fullReductionTiers) {
      tier.dispose();
    }
    _fullReductionTiers.clear();

    // 清理动态赠送规则控制器
    for (var rule in _giftRules) {
      rule.dispose();
    }
    _giftRules.clear();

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

          // 解析折扣阶梯配置
          if (data['discount_tiers'] != null &&
              data['discount_tiers'] is List &&
              data['discount_tiers'].isNotEmpty) {
            _discountTiers.clear();
            for (var tierData in data['discount_tiers']) {
              final tier = DiscountTier(
                id: DateTime.now().millisecondsSinceEpoch.toString() +
                    _discountTiers.length.toString(),
                minAmount: (tierData['min_amount'] ?? 0).toDouble(),
                discountRate: tierData['discount_rate'] ?? 95,
              );
              _discountTiers.add(tier);
            }
          } else if (_isDiscountEnabled && _discountTiers.isEmpty) {
            // 如果启用了折扣但没有阶梯配置，创建默认阶梯
            _discountTiers.add(DiscountTier(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              minAmount: 0,
              discountRate: int.tryParse(_discountRateController.text) ?? 95,
            ));
          }

          // 解析满减配置
          if (data['full_reduction_config'] != null) {
            _fullReductionMinAmountController.text =
                data['full_reduction_config']['min_amount']?.toString() ??
                    '100';
            _fullReductionDiscountController.text =
                data['full_reduction_config']['discount_amount']?.toString() ??
                    '5';
          }

          // 解析满减阶梯配置
          if (data['full_reduction_tiers'] != null &&
              data['full_reduction_tiers'] is List &&
              data['full_reduction_tiers'].isNotEmpty) {
            _fullReductionTiers.clear();
            for (var tierData in data['full_reduction_tiers']) {
              final tier = FullReductionTier(
                id: DateTime.now().millisecondsSinceEpoch.toString() +
                    _fullReductionTiers.length.toString(),
                minAmount: (tierData['min_amount'] ?? 100).toDouble(),
                discountAmount: (tierData['discount_amount'] ?? 5).toDouble(),
              );
              _fullReductionTiers.add(tier);
            }
          } else if (_isFullReductionEnabled && _fullReductionTiers.isEmpty) {
            // 如果启用了满减但没有阶梯配置，创建默认阶梯
            _fullReductionTiers.add(FullReductionTier(
              id: DateTime.now().millisecondsSinceEpoch.toString(),
              minAmount:
                  double.tryParse(_fullReductionMinAmountController.text) ??
                      100,
              discountAmount:
                  double.tryParse(_fullReductionDiscountController.text) ?? 5,
            ));
          }

          // 解析赠送配置
          if (data['free_gift_config'] != null) {
            _loadGiftRulesFromConfig(data['free_gift_config']);
          }

          // 确保至少有一个赠送规则
          if (_giftRules.isEmpty) {
            _giftRules.add(_createDefaultGiftRule());
          }
        });
      } else {
        Fluttertoast.showToast(msg: '加载设置失败，请重试');
      }
    } catch (e) {
      print('❌ [会员优惠] 加载失败: $e');
      Fluttertoast.showToast(msg: '加载设置失败，请重试');
    } finally {
      setState(() => _isLoading = false);
    }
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
    } else {
      // 编辑模式下直接保存
      buttonText = '保存设置';
      buttonAction = _saveMemberBenefitSettings;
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

  /// 从配置中加载礼品规则
  void _loadGiftRulesFromConfig(dynamic config) {
    _giftRules.clear();

    // 如果是新格式（多规则配置）
    if (config is List) {
      for (var ruleConfig in config) {
        final rule = _createGiftRuleFromConfig(ruleConfig);
        if (rule != null) _giftRules.add(rule);
      }
    } else {
      // 兼容旧格式（单规则配置）
      final rule = _createGiftRuleFromConfig(config);
      if (rule != null) _giftRules.add(rule);
    }

    // 确保至少有一个规则
    if (_giftRules.isEmpty) {
      _giftRules.add(_createDefaultGiftRule());
    }
  }

  /// 从配置创建单个礼品规则
  GiftRule? _createGiftRuleFromConfig(dynamic config) {
    if (config == null) return null;

    final minAmount = config['min_amount']?.toDouble();
    final typeString = config['type']?.toString() ?? 'fullAmount';
    final giftNamesConfig = config['gift_names'];

    // 解析规则类型
    GiftRuleType type;
    switch (typeString) {
      case 'consume':
        type = GiftRuleType.consume;
        break;
      case 'custom':
        type = GiftRuleType.custom;
        break;
      default:
        type = GiftRuleType.fullAmount;
    }

    // 解析物品列表
    List<GiftItem> giftItems = [];
    if (giftNamesConfig is List) {
      for (var nameConfig in giftNamesConfig) {
        final name = nameConfig.toString().trim();
        if (name.isNotEmpty) {
          giftItems.add(GiftItem(
            id: DateTime.now().millisecondsSinceEpoch.toString() +
                giftItems.length.toString(),
            name: name,
          ));
        }
      }
    } else if (giftNamesConfig != null) {
      // 兼容旧格式的单个gift_name
      final name = giftNamesConfig.toString().trim();
      if (name.isNotEmpty) {
        giftItems.add(GiftItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: name,
        ));
      }
    } else {
      // 如果是旧格式，尝试从gift_name字段读取
      final giftName = config['gift_name']?.toString().trim() ?? '';
      if (giftName.isNotEmpty) {
        giftItems.add(GiftItem(
          id: DateTime.now().millisecondsSinceEpoch.toString(),
          name: giftName,
        ));
      }
    }

    // 如果没有物品，添加一个空物品
    if (giftItems.isEmpty) {
      giftItems
          .add(GiftItem(id: DateTime.now().millisecondsSinceEpoch.toString()));
    }

    // 自定义类型需要保存描述
    String? description;
    if (type == GiftRuleType.custom) {
      description = config['description']?.toString().trim();
    }

    return GiftRule(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: type,
      minAmount: minAmount,
      giftItems: giftItems,
      customDescription: description ?? '',
    );
  }

  /// 创建默认的礼品规则
  GiftRule _createDefaultGiftRule() {
    return GiftRule(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      type: GiftRuleType.fullAmount,
      minAmount: 100.0,
      giftItems: [
        GiftItem(id: DateTime.now().millisecondsSinceEpoch.toString())
      ],
    );
  }

  /// 添加新的礼品规则
  void _addNewGiftRule() {
    if (!_isEditing) {
      Fluttertoast.showToast(msg: '请先进入编辑模式');
      return;
    }

    setState(() {
      _giftRules.add(_createDefaultGiftRule());
    });
  }

  /// 为指定规则添加新物品
  void _addGiftItem(String ruleId) {
    if (!_isEditing) {
      Fluttertoast.showToast(msg: '请先进入编辑模式');
      return;
    }

    setState(() {
      final rule = _giftRules.firstWhere((rule) => rule.id == ruleId);
      rule.addGiftItem();
    });
  }

  /// 删除指定规则的物品
  void _removeGiftItem(String ruleId, String itemId) {
    if (!_isEditing) {
      Fluttertoast.showToast(msg: '请先进入编辑模式');
      return;
    }

    setState(() {
      final rule = _giftRules.firstWhere((rule) => rule.id == ruleId);
      rule.removeGiftItem(itemId);
    });
  }

  /// 构建保存用的礼品配置
  dynamic _buildGiftConfigForSave() {
    if (_giftRules.isEmpty) return null;

    // 新格式：保存所有规则
    List<Map<String, dynamic>> rulesConfig = [];

    for (final rule in _giftRules) {
      final giftNames = rule.getGiftNames();
      if (giftNames.isEmpty) continue; // 跳过没有物品的规则

      String typeString;
      switch (rule.type) {
        case GiftRuleType.consume:
          typeString = 'consume';
          break;
        case GiftRuleType.custom:
          typeString = 'custom';
          break;
        default:
          typeString = 'fullAmount';
      }

      final ruleConfig = {
        'type': typeString,
        'gift_names': giftNames,
      };

      // 只有满金额类型才需要保存最低金额
      if (rule.type == GiftRuleType.fullAmount) {
        final minAmount =
            double.tryParse(rule.minAmountController.text) ?? 100.0;
        ruleConfig['min_amount'] = minAmount;
      }

      // 自定义类型需要保存描述
      if (rule.type == GiftRuleType.custom) {
        final description = rule.customDescriptionController.text.trim();
        if (description.isNotEmpty) {
          ruleConfig['description'] = description;
        }
      }

      rulesConfig.add(ruleConfig);
    }

    if (rulesConfig.isEmpty) return null;

    // 为保持向后兼容，如果只有一个满金额规则且只有一个物品，使用旧格式
    if (rulesConfig.length == 1) {
      final rule = rulesConfig.first;
      if (rule['type'] == 'fullAmount' && rule['gift_names'].length == 1) {
        return {
          'min_amount': rule['min_amount'],
          'gift_name': rule['gift_names'][0],
        };
      }
    }

    // 否则使用新格式
    return rulesConfig;
  }

  /// 删除礼品规则
  void _removeGiftRule(String ruleId) {
    if (!_isEditing) {
      Fluttertoast.showToast(
        msg: '编辑模式才可以删除',
        backgroundColor: Colors.orange,
        textColor: Colors.white,
      );
      return;
    }

    setState(() {
      final ruleIndex = _giftRules.indexWhere((rule) => rule.id == ruleId);
      if (ruleIndex != -1) {
        _giftRules[ruleIndex].dispose();
        _giftRules.removeAt(ruleIndex);
      }
    });
  }

  /// 更新礼品规则类型
  void _updateGiftRuleType(String ruleId, GiftRuleType newType) {
    if (!_isEditing) return;

    setState(() {
      final rule = _giftRules.firstWhere((rule) => rule.id == ruleId);
      rule.type = newType;
      rule.isDropdownExpanded = false; // 选择后收起下拉

      // 根据类型重置相关数据
      if (newType == GiftRuleType.consume) {
        rule.minAmount = null;
        rule.minAmountController.clear();
      }
    });
  }

  /// 切换下拉展开状态
  void _toggleDropdown(String ruleId) {
    if (!_isEditing) return;

    setState(() {
      final rule = _giftRules.firstWhere((rule) => rule.id == ruleId);
      // 先关闭所有其他下拉
      for (var otherRule in _giftRules) {
        if (otherRule.id != ruleId) {
          otherRule.isDropdownExpanded = false;
        }
      }
      // 切换当前下拉状态
      rule.isDropdownExpanded = !rule.isDropdownExpanded;
    });
  }

  /// 添加折扣阶梯
  void _addDiscountTier() {
    if (!_isEditing) {
      Fluttertoast.showToast(msg: '请先进入编辑模式');
      return;
    }

    setState(() {
      _discountTiers.add(DiscountTier(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        minAmount:
            _discountTiers.isEmpty ? 0 : (_discountTiers.last.minAmount + 100),
        discountRate: _discountTiers.isEmpty
            ? 95
            : (_discountTiers.last.discountRate - 5),
      ));
    });
  }

  /// 删除折扣阶梯
  void _removeDiscountTier(String tierId) {
    if (!_isEditing) {
      Fluttertoast.showToast(msg: '请先进入编辑模式');
      return;
    }

    setState(() {
      final tierIndex = _discountTiers.indexWhere((tier) => tier.id == tierId);
      if (tierIndex != -1 && _discountTiers.length > 1) {
        _discountTiers[tierIndex].dispose();
        _discountTiers.removeAt(tierIndex);
      }
    });
  }

  /// 添加满减阶梯
  void _addFullReductionTier() {
    if (!_isEditing) {
      Fluttertoast.showToast(msg: '请先进入编辑模式');
      return;
    }

    setState(() {
      _fullReductionTiers.add(FullReductionTier(
        id: DateTime.now().millisecondsSinceEpoch.toString(),
        minAmount: _fullReductionTiers.isEmpty
            ? 100
            : (_fullReductionTiers.last.minAmount + 100),
        discountAmount: _fullReductionTiers.isEmpty
            ? 5
            : (_fullReductionTiers.last.discountAmount + 5),
      ));
    });
  }

  /// 删除满减阶梯
  void _removeFullReductionTier(String tierId) {
    if (!_isEditing) {
      Fluttertoast.showToast(msg: '请先进入编辑模式');
      return;
    }

    setState(() {
      final tierIndex =
          _fullReductionTiers.indexWhere((tier) => tier.id == tierId);
      if (tierIndex != -1 && _fullReductionTiers.length > 1) {
        _fullReductionTiers[tierIndex].dispose();
        _fullReductionTiers.removeAt(tierIndex);
      }
    });
  }

  /// 验证折扣阶梯配置
  String? _validateDiscountTiers() {
    if (_discountTiers.isEmpty) {
      return null;
    }

    // 按满额度排序
    _discountTiers.sort((a, b) {
      final aAmount = double.tryParse(a.minAmountController.text) ?? 0;
      final bAmount = double.tryParse(b.minAmountController.text) ?? 0;
      return aAmount.compareTo(bAmount);
    });

    for (int i = 0; i < _discountTiers.length; i++) {
      final tier = _discountTiers[i];
      final minAmount = double.tryParse(tier.minAmountController.text) ?? 0;
      final discountRate =
          int.tryParse(tier.discountRateController.text) ?? 100;

      // 验证折扣率范围
      if (discountRate <= 0 || discountRate >= 100) {
        return '阶梯${i + 1}的折扣率必须在 1-99 之间';
      }

      // 验证金额递增
      if (i > 0) {
        final prevAmount =
            double.tryParse(_discountTiers[i - 1].minAmountController.text) ??
                0;
        if (minAmount <= prevAmount) {
          return '阶梯${i + 1}的满额度必须大于阶梯$i';
        }
      }

      // 验证折扣率递减（可选验证）
      if (i > 0) {
        final prevRate =
            int.tryParse(_discountTiers[i - 1].discountRateController.text) ??
                100;
        if (discountRate >= prevRate) {
          return '阶梯${i + 1}的折扣率应该低于阶梯$i的折扣率';
        }
      }
    }

    return null;
  }

  /// 验证满减阶梯配置
  String? _validateFullReductionTiers() {
    if (_fullReductionTiers.isEmpty) {
      return null;
    }

    // 按满金额排序
    _fullReductionTiers.sort((a, b) {
      final aAmount = double.tryParse(a.minAmountController.text) ?? 0;
      final bAmount = double.tryParse(b.minAmountController.text) ?? 0;
      return aAmount.compareTo(bAmount);
    });

    for (int i = 0; i < _fullReductionTiers.length; i++) {
      final tier = _fullReductionTiers[i];
      final minAmount = double.tryParse(tier.minAmountController.text) ?? 0;
      final discountAmount =
          double.tryParse(tier.discountAmountController.text) ?? 0;

      // 验证基本数值
      if (minAmount <= 0) {
        return '阶梯${i + 1}的满金额必须大于 0';
      }
      if (discountAmount <= 0) {
        return '阶梯${i + 1}的减免金额必须大于 0';
      }

      // 验证减免金额不能超过满金额
      if (discountAmount >= minAmount) {
        return '阶梯${i + 1}的减免金额不能大于或等于满金额';
      }

      // 验证金额递增
      if (i > 0) {
        final prevAmount = double.tryParse(
                _fullReductionTiers[i - 1].minAmountController.text) ??
            0;
        if (minAmount <= prevAmount) {
          return '阶梯${i + 1}的满金额必须大于阶梯$i';
        }
      }
    }

    return null;
  }

  /// 自动排序折扣阶梯
  void _sortDiscountTiers() {
    setState(() {
      _discountTiers.sort((a, b) {
        final aAmount = double.tryParse(a.minAmountController.text) ?? 0;
        final bAmount = double.tryParse(b.minAmountController.text) ?? 0;
        return aAmount.compareTo(bAmount);
      });
    });
    Fluttertoast.showToast(msg: '折扣阶梯已按满额度排序');
  }

  /// 自动排序满减阶梯
  void _sortFullReductionTiers() {
    setState(() {
      _fullReductionTiers.sort((a, b) {
        final aAmount = double.tryParse(a.minAmountController.text) ?? 0;
        final bAmount = double.tryParse(b.minAmountController.text) ?? 0;
        return aAmount.compareTo(bAmount);
      });
    });
    Fluttertoast.showToast(msg: '满减阶梯已按满金额排序');
  }

  /// 更新满减提示
  void _updateFullReductionHint() {
    // 可以在这里添加动态提示逻辑
  }

  /// 自动计算折扣金额
  void _autoCalculateDiscount() {
    final minAmount =
        double.tryParse(_fullReductionMinAmountController.text) ?? 0;
    if (minAmount > 0) {
      // 自动设置为最低金额的5%作为减免金额
      final discount = (minAmount * 0.05).round();
      if (_fullReductionDiscountController.text.isEmpty) {
        _fullReductionDiscountController.text = discount.toString();
      }
    }
  }

  /// 保存会员优惠设置
  Future<void> _saveMemberBenefitSettings() async {
    try {
      setState(() => _isLoading = true);

      // 验证阶梯配置
      if (_isDiscountEnabled) {
        final discountError = _validateDiscountTiers();
        if (discountError != null) {
          Fluttertoast.showToast(
            msg: '折扣阶梯配置错误：$discountError',
            backgroundColor: Colors.red,
            textColor: Colors.white,
          );
          setState(() => _isLoading = false);
          return;
        }
      }

      if (_isFullReductionEnabled) {
        final fullReductionError = _validateFullReductionTiers();
        if (fullReductionError != null) {
          Fluttertoast.showToast(
            msg: '满减阶梯配置错误：$fullReductionError',
            backgroundColor: Colors.red,
            textColor: Colors.white,
          );
          setState(() => _isLoading = false);
          return;
        }
      }

      // 构建优惠类型列表
      List<String> benefitTypes = [];
      if (_isDiscountEnabled) benefitTypes.add('discount');
      if (_isFullReductionEnabled) benefitTypes.add('full_reduction');
      if (_isFreeGiftEnabled) benefitTypes.add('free_gift');

      // 构建请求数据
      final requestData = {
        'restaurant_id': widget.restaurantId,
        'is_member_enabled': _isMemberEnabled,
        'benefit_types': benefitTypes,
        'discount_rate': double.tryParse(_discountRateController.text) ?? 95,
      };

      // 添加折扣阶梯配置
      if (_isDiscountEnabled && _discountTiers.isNotEmpty) {
        requestData['discount_tiers'] =
            _discountTiers.map((tier) => tier.toJson()).toList();
      }

      // 添加满减配置
      if (_isFullReductionEnabled) {
        // 如果有阶梯配置，使用阶梯数据
        if (_fullReductionTiers.isNotEmpty) {
          requestData['full_reduction_tiers'] =
              _fullReductionTiers.map((tier) => tier.toJson()).toList();
        } else {
          // 兼容旧版单一配置
          requestData['full_reduction_config'] = {
            'min_amount':
                double.tryParse(_fullReductionMinAmountController.text) ?? 100,
            'discount_amount':
                double.tryParse(_fullReductionDiscountController.text) ?? 5,
          };
        }
      }

      // 添加赠送配置
      if (_isFreeGiftEnabled) {
        final giftConfig = _buildGiftConfigForSave();
        if (giftConfig != null) {
          requestData['free_gift_config'] = giftConfig;
        }
      }

      final response = await _apiService.post(
        ApiConfig.memberBenefit,
        data: requestData,
      );

      if (response.data['success'] == true) {
        Fluttertoast.showToast(msg: '保存成功');
        Navigator.pop(context, true);
      } else {
        Fluttertoast.showToast(msg: response.data['message'] ?? '保存失败');
      }
    } catch (e) {
      print('❌ [会员优惠] 保存失败: $e');
      Fluttertoast.showToast(msg: '保存失败，请重试');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('会员优惠设置'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6B35)))
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 会员优惠开关卡片
                        _buildMemberEnableCard(),
                        SizedBox(height: 16.h),

                        // 优惠类型选择
                        if (_isMemberEnabled) ...[
                          _buildBenefitTypeCard(),
                          SizedBox(height: 16.h),
                        ],

                        // 会员折扣设置
                        if (_isMemberEnabled && _isDiscountEnabled) ...[
                          _buildDiscountCard(),
                          SizedBox(height: 16.h),
                        ],

                        // 满减优惠设置
                        if (_isMemberEnabled && _isFullReductionEnabled) ...[
                          _buildFullReductionCard(),
                          SizedBox(height: 16.h),
                        ],

                        // 自选赠送设置
                        if (_isMemberEnabled && _isFreeGiftEnabled) ...[
                          _buildFreeGiftCard(),
                          SizedBox(height: 16.h),
                        ],

                        SizedBox(height: 100.h), // 底部按钮空间
                      ],
                    ),
                  ),
                ),
              ],
            ),
      bottomNavigationBar: _buildBottomActionButton(),
    );
  }

  /// 构建会员开启状态卡片
  Widget _buildMemberEnableCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Icon(
            Icons.card_membership,
            color: _isMemberEnabled ? const Color(0xFFFF6B35) : Colors.grey,
            size: 24.sp,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '会员优惠功能',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  _isMemberEnabled ? '已开启会员优惠功能' : '关闭中，会员无法享受优惠',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
          Switch(
            value: _isMemberEnabled,
            onChanged: (value) {
              setState(() {
                _isMemberEnabled = value;
                if (!value) {
                  // 关闭会员优惠时，同时关闭所有优惠类型
                  _isDiscountEnabled = false;
                  _isFullReductionEnabled = false;
                  _isFreeGiftEnabled = false;
                }
              });
            },
            activeColor: const Color(0xFFFF6B35),
          ),
        ],
      ),
    );
  }

  /// 构建优惠类型选择卡片
  Widget _buildBenefitTypeCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '选择优惠类型',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 16.h),
          _buildBenefitTypeOption(
            '会员折扣',
            '为会员提供商品折扣优惠',
            Icons.percent,
            _isDiscountEnabled,
            (value) {
              setState(() {
                _isDiscountEnabled = value;
                if (value && _discountTiers.isEmpty) {
                  // 启用折扣时创建默认阶梯
                  _discountTiers.add(DiscountTier(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    minAmount: 0,
                    discountRate:
                        int.tryParse(_discountRateController.text) ?? 95,
                  ));
                } else if (!value) {
                  // 禁用折扣时清空阶梯
                  for (var tier in _discountTiers) {
                    tier.dispose();
                  }
                  _discountTiers.clear();
                }
              });
            },
          ),
          SizedBox(height: 12.h),
          _buildBenefitTypeOption(
            '满减优惠',
            '消费满指定金额可享受减免',
            Icons.local_offer,
            _isFullReductionEnabled,
            (value) {
              setState(() {
                _isFullReductionEnabled = value;
                if (value && _fullReductionTiers.isEmpty) {
                  // 启用满减时创建默认阶梯
                  _fullReductionTiers.add(FullReductionTier(
                    id: DateTime.now().millisecondsSinceEpoch.toString(),
                    minAmount: double.tryParse(
                            _fullReductionMinAmountController.text) ??
                        100,
                    discountAmount: double.tryParse(
                            _fullReductionDiscountController.text) ??
                        5,
                  ));
                } else if (!value) {
                  // 禁用满减时清空阶梯
                  for (var tier in _fullReductionTiers) {
                    tier.dispose();
                  }
                  _fullReductionTiers.clear();
                }
              });
            },
          ),
          SizedBox(height: 12.h),
          _buildBenefitTypeOption(
            '自选赠送',
            '根据消费情况赠送指定商品',
            Icons.card_giftcard,
            _isFreeGiftEnabled,
            (value) => setState(() => _isFreeGiftEnabled = value),
          ),
        ],
      ),
    );
  }

  /// 构建优惠类型选项
  Widget _buildBenefitTypeOption(
    String title,
    String subtitle,
    IconData icon,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color:
            value ? const Color(0xFFFF6B35).withOpacity(0.05) : Colors.grey[50],
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(
          color: value
              ? const Color(0xFFFF6B35).withOpacity(0.3)
              : Colors.grey.withOpacity(0.3),
        ),
      ),
      child: Row(
        children: [
          Icon(
            icon,
            color: value ? const Color(0xFFFF6B35) : Colors.grey,
            size: 20.sp,
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: value ? const Color(0xFFFF6B35) : Colors.black87,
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
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: const Color(0xFFFF6B35),
          ),
        ],
      ),
    );
  }

  /// 构建会员折扣卡片 - 支持阶梯配置
  Widget _buildDiscountCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.percent, color: const Color(0xFFFF6B35), size: 20.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '会员折扣设置',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              Container(
                height: 32.h,
                child: ElevatedButton.icon(
                  onPressed: _addDiscountTier,
                  icon: Icon(Icons.add, size: 16.sp),
                  label: Text(
                    '添加阶梯',
                    style:
                        TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w500),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35).withOpacity(0.1),
                    foregroundColor: const Color(0xFFFF6B35),
                    elevation: 0,
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      side: BorderSide(
                        color: const Color(0xFFFF6B35).withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),

          // 阶梯配置列表
          if (_discountTiers.isNotEmpty) ...[
            Row(
              children: [
                Text(
                  '消费金额阶梯折扣配置',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                if (_discountTiers.length > 1)
                  TextButton.icon(
                    onPressed: _sortDiscountTiers,
                    icon: Icon(
                      Icons.sort,
                      size: 14.sp,
                      color: Colors.grey[600],
                    ),
                    label: Text(
                      '排序',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding:
                          EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            SizedBox(height: 12.h),
            ...List.generate(_discountTiers.length, (index) {
              final tier = _discountTiers[index];
              return Container(
                margin: EdgeInsets.only(bottom: 12.h),
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    // 标题行
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(
                            '阶梯 ${index + 1}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFFFF6B35),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (_discountTiers.length > 1)
                          InkWell(
                            onTap: () => _removeDiscountTier(tier.id),
                            child: Container(
                              padding: EdgeInsets.all(4.w),
                              child: Icon(
                                Icons.close,
                                color: Colors.red.withOpacity(0.7),
                                size: 18.sp,
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    // 输入行
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('满额度（元）',
                                  style: TextStyle(
                                      fontSize: 11.sp,
                                      color: Colors.grey[600])),
                              SizedBox(height: 4.h),
                              TextFormField(
                                controller: tier.minAmountController,
                                keyboardType: TextInputType.number,
                                style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500),
                                decoration: InputDecoration(
                                  hintText: '如：100',
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8.w, vertical: 8.h),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide:
                                        BorderSide(color: Colors.grey[300]!),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFFF6B35)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('折扣率',
                                  style: TextStyle(
                                      fontSize: 11.sp,
                                      color: Colors.grey[600])),
                              SizedBox(height: 4.h),
                              TextFormField(
                                controller: tier.discountRateController,
                                keyboardType: TextInputType.number,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFF6B35),
                                ),
                                decoration: InputDecoration(
                                  hintText: '95',
                                  suffixText: '折',
                                  suffixStyle: TextStyle(
                                    fontSize: 12.sp,
                                    color: const Color(0xFFFF6B35),
                                    fontWeight: FontWeight.w500,
                                  ),
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8.w, vertical: 8.h),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide:
                                        BorderSide(color: Colors.grey[300]!),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFFF6B35)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ] else ...[
            // 显示提示信息
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35).withOpacity(0.05),
                borderRadius: BorderRadius.circular(12.r),
                border:
                    Border.all(color: const Color(0xFFFF6B35).withOpacity(0.2)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline,
                          color: const Color(0xFFFF6B35), size: 20.sp),
                      SizedBox(width: 8.w),
                      Text(
                        '阶梯折扣配置说明',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    '点击“添加阶梯”按消费金额设置不同折扣率。\n例如：满0元 95折、满100元 9折、满200元 85折',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[700],
                      height: 1.4,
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

  /// 构建满减优惠卡片 - 支持阶梯配置
  Widget _buildFullReductionCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_offer,
                  color: const Color(0xFFFF6B35), size: 20.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '满减优惠设置',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              Container(
                height: 32.h,
                child: ElevatedButton.icon(
                  onPressed: _addFullReductionTier,
                  icon: Icon(Icons.add, size: 16.sp),
                  label: Text(
                    '添加阶梯',
                    style:
                        TextStyle(fontSize: 12.sp, fontWeight: FontWeight.w500),
                  ),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35).withOpacity(0.1),
                    foregroundColor: const Color(0xFFFF6B35),
                    elevation: 0,
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(16.r),
                      side: BorderSide(
                        color: const Color(0xFFFF6B35).withOpacity(0.3),
                        width: 1,
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),

          // 阶梯配置列表
          if (_fullReductionTiers.isNotEmpty) ...[
            Row(
              children: [
                Text(
                  '消费金额阶梯满减配置',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const Spacer(),
                if (_fullReductionTiers.length > 1)
                  TextButton.icon(
                    onPressed: _sortFullReductionTiers,
                    icon: Icon(
                      Icons.sort,
                      size: 14.sp,
                      color: Colors.grey[600],
                    ),
                    label: Text(
                      '排序',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                    style: TextButton.styleFrom(
                      padding:
                          EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                      minimumSize: Size.zero,
                      tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                    ),
                  ),
              ],
            ),
            SizedBox(height: 12.h),
            ...List.generate(_fullReductionTiers.length, (index) {
              final tier = _fullReductionTiers[index];
              return Container(
                margin: EdgeInsets.only(bottom: 12.h),
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: Colors.grey.withOpacity(0.3)),
                ),
                child: Column(
                  children: [
                    // 标题行
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(
                            '阶梯 ${index + 1}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFFFF6B35),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (_fullReductionTiers.length > 1)
                          InkWell(
                            onTap: () => _removeFullReductionTier(tier.id),
                            child: Container(
                              padding: EdgeInsets.all(4.w),
                              child: Icon(
                                Icons.close,
                                color: Colors.red.withOpacity(0.7),
                                size: 18.sp,
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    // 输入行
                    Row(
                      children: [
                        Expanded(
                          flex: 3,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('满金额（元）',
                                  style: TextStyle(
                                      fontSize: 11.sp,
                                      color: Colors.grey[600])),
                              SizedBox(height: 4.h),
                              TextFormField(
                                controller: tier.minAmountController,
                                keyboardType: TextInputType.number,
                                style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w500),
                                decoration: InputDecoration(
                                  hintText: '如：100',
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8.w, vertical: 8.h),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide:
                                        BorderSide(color: Colors.grey[300]!),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFFF6B35)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          flex: 2,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text('减免金额',
                                  style: TextStyle(
                                      fontSize: 11.sp,
                                      color: Colors.grey[600])),
                              SizedBox(height: 4.h),
                              TextFormField(
                                controller: tier.discountAmountController,
                                keyboardType: TextInputType.number,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.w600,
                                  color: const Color(0xFFFF6B35),
                                ),
                                decoration: InputDecoration(
                                  hintText: '5',
                                  prefixText: '¥',
                                  prefixStyle: TextStyle(
                                    fontSize: 12.sp,
                                    color: const Color(0xFFFF6B35),
                                    fontWeight: FontWeight.w500,
                                  ),
                                  contentPadding: EdgeInsets.symmetric(
                                      horizontal: 8.w, vertical: 8.h),
                                  border: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide:
                                        BorderSide(color: Colors.grey[300]!),
                                  ),
                                  focusedBorder: OutlineInputBorder(
                                    borderRadius: BorderRadius.circular(6.r),
                                    borderSide: const BorderSide(
                                        color: Color(0xFFFF6B35)),
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }),
          ] else ...[
            // 显示提示信息
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35).withOpacity(0.05),
                borderRadius: BorderRadius.circular(12.r),
                border:
                    Border.all(color: const Color(0xFFFF6B35).withOpacity(0.2)),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Icon(Icons.lightbulb_outline,
                          color: const Color(0xFFFF6B35), size: 20.sp),
                      SizedBox(width: 8.w),
                      Text(
                        '阶梯满减配置说明',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    '点击“添加阶梯”按消费金额设置不同减免额度。\n例如：满100元减5元、满200元减15元、满300元减30元',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[700],
                      height: 1.4,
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
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.card_giftcard,
                  color: const Color(0xFFFF6B35), size: 20.sp),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '自选赠送设置',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              // ElevatedButton.icon(
              //   onPressed: _addNewGiftRule,
              //   icon: const Icon(Icons.add, size: 16),
              //   label: const Text('添加规则'),
              //   style: ElevatedButton.styleFrom(
              //     backgroundColor: const Color(0xFFFF6B35),
              //     foregroundColor: Colors.white,
              //     padding:
              //         EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
              //     textStyle: TextStyle(fontSize: 12.sp),
              //   ),
              // ),
            ],
          ),
          SizedBox(height: 16.h),
          if (_giftRules.isEmpty)
            Center(
              child: Column(
                children: [
                  Icon(Icons.card_giftcard_outlined,
                      size: 48.sp, color: Colors.grey[300]),
                  SizedBox(height: 8.h),
                  Text(
                    '暂无赠送规则',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
                  ),
                  SizedBox(height: 8.h),
                  TextButton(
                    onPressed: _addNewGiftRule,
                    child: const Text('添加第一个规则'),
                  ),
                ],
              ),
            )
          else
            ...(_giftRules.map((rule) => _buildGiftRuleCard(rule)).toList()),
        ],
      ),
    );
  }

  /// 构建单个礼品规则卡片
  Widget _buildGiftRuleCard(GiftRule rule) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '赠送规则 ${_giftRules.indexOf(rule) + 1}',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ),
              if (_giftRules.length > 1)
                IconButton(
                  onPressed: () => _removeGiftRule(rule.id),
                  icon: Icon(Icons.delete_outline,
                      size: 18.sp, color: Colors.red),
                  constraints: BoxConstraints.tight(Size(24.w, 24.w)),
                  padding: EdgeInsets.zero,
                ),
            ],
          ),
          SizedBox(height: 12.h),
          // 规则类型选择
          _buildGiftRuleTypeDropdown(rule),
          SizedBox(height: 12.h),
          // 根据规则类型显示不同的配置
          if (rule.type == GiftRuleType.fullAmount) _buildMinAmountInput(rule),
          if (rule.type == GiftRuleType.custom)
            _buildCustomDescriptionInput(rule),
          SizedBox(height: 12.h),
          // 赠品列表
          _buildGiftItemsList(rule),
        ],
      ),
    );
  }

  /// 构建礼品规则类型下拉选择
  Widget _buildGiftRuleTypeDropdown(GiftRule rule) {
    final typeLabels = {
      GiftRuleType.consume: '消费即赠送',
      GiftRuleType.fullAmount: '消费满金额赠送',
      GiftRuleType.custom: '自定义规则',
    };

    return InkWell(
      onTap: () => _toggleDropdown(rule.id),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey.withOpacity(0.3)),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          children: [
            Expanded(
              child: Text(
                typeLabels[rule.type] ?? '未知规则',
                style: TextStyle(fontSize: 14.sp),
              ),
            ),
            Icon(
              rule.isDropdownExpanded
                  ? Icons.keyboard_arrow_up
                  : Icons.keyboard_arrow_down,
              size: 20.sp,
              color: Colors.grey,
            ),
          ],
        ),
      ),
    );
  }

  /// 构建最低金额输入
  Widget _buildMinAmountInput(GiftRule rule) {
    return Row(
      children: [
        Text('消费满', style: TextStyle(fontSize: 14.sp, color: Colors.grey[700])),
        SizedBox(width: 8.w),
        SizedBox(
          width: 100.w,
          child: TextFormField(
            controller: rule.minAmountController,
            keyboardType: TextInputType.number,
            decoration: InputDecoration(
              prefixText: '¥',
              border:
                  OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
            ),
          ),
        ),
        SizedBox(width: 8.w),
        Text('元', style: TextStyle(fontSize: 14.sp, color: Colors.grey[700])),
      ],
    );
  }

  /// 构建自定义描述输入
  Widget _buildCustomDescriptionInput(GiftRule rule) {
    return TextFormField(
      controller: rule.customDescriptionController,
      maxLines: 2,
      decoration: InputDecoration(
        labelText: '自定义规则描述',
        hintText: '请描述赠送规则...',
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
        contentPadding: EdgeInsets.all(12.w),
      ),
    );
  }

  /// 构建赠品列表
  Widget _buildGiftItemsList(GiftRule rule) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text('赠送物品',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[700])),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _addGiftItem(rule.id),
              icon: const Icon(Icons.add, size: 16),
              label: const Text('添加物品'),
              style: TextButton.styleFrom(
                foregroundColor: const Color(0xFFFF6B35),
                textStyle: TextStyle(fontSize: 12.sp),
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        ...rule.giftItems
            .map((item) => _buildGiftItemInput(rule, item))
            .toList(),
      ],
    );
  }

  /// 构建单个赠品输入
  Widget _buildGiftItemInput(GiftRule rule, GiftItem item) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      child: Row(
        children: [
          Expanded(
            child: TextFormField(
              controller: item.controller,
              decoration: InputDecoration(
                hintText: '输入赠品名称...',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              ),
              onChanged: (value) => item.updateName(value),
            ),
          ),
          if (rule.giftItems.length > 1) ...[
            SizedBox(width: 8.w),
            IconButton(
              onPressed: () => _removeGiftItem(rule.id, item.id),
              icon: Icon(Icons.remove_circle_outline,
                  size: 20.sp, color: Colors.red),
              constraints: BoxConstraints.tight(Size(32.w, 32.w)),
              padding: EdgeInsets.zero,
            ),
          ],
        ],
      ),
    );
  }
}

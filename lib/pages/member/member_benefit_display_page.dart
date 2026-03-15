import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../services/api_service.dart';
import '../../utils/permission_helper.dart';
import 'member_benefit_page.dart';

/// 会员优惠配置展示页面（只读模式）
/// 用于展示已配置的会员优惠信息，提供编辑入口
class MemberBenefitDisplayPage extends StatefulWidget {
  final int restaurantId;

  const MemberBenefitDisplayPage({
    super.key,
    required this.restaurantId,
  });

  @override
  State<MemberBenefitDisplayPage> createState() =>
      _MemberBenefitDisplayPageState();
}

class _MemberBenefitDisplayPageState extends State<MemberBenefitDisplayPage> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  Map<String, dynamic>? _benefitData;

  @override
  void initState() {
    super.initState();
    _loadMemberBenefitConfig();
  }

  /// 加载会员优惠配置
  Future<void> _loadMemberBenefitConfig() async {
    setState(() => _isLoading = true);
    try {
      final response = await _apiService.get(
        '/merchant/member-benefit/?restaurant_id=${widget.restaurantId}',
      );

      if (response.data['success'] == true) {
        setState(() {
          _benefitData = response.data['data'];
          _isLoading = false;
        });
      } else {
        throw Exception(response.data['message'] ?? '获取配置失败');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _benefitData = null;
      });
      print('加载会员优惠配置失败: $e');
    }
  }

  /// 进入编辑页面
  void _goToEditPage() async {
    final result = await Get.to(() => MemberBenefitPage(
          restaurantId: widget.restaurantId,
        ));

    // 从编辑页返回后刷新数据
    if (result == true) {
      _loadMemberBenefitConfig();
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('会员优惠'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6B35)))
          : _benefitData == null
              ? _buildEmptyState()
              : _buildBenefitDisplay(),
      bottomNavigationBar: _benefitData != null ? _buildBottomButton() : null,
    );
  }

  /// 构建空状态（无配置）
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.card_membership_outlined,
            size: 80.sp,
            color: Colors.grey[300],
          ),
          SizedBox(height: 16.h),
          Text(
            '您尚未开启会员优惠',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '配置会员优惠后，可为会员提供专享福利',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[500],
            ),
          ),
          SizedBox(height: 32.h),
          ElevatedButton.icon(
            onPressed: _goToEditPage,
            icon: const Icon(Icons.add),
            label: const Text('立即配置'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 14.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建会员优惠信息展示
  Widget _buildBenefitDisplay() {
    final isEnabled = _benefitData!['is_member_enabled'] ?? false;

    return RefreshIndicator(
      onRefresh: _loadMemberBenefitConfig,
      color: const Color(0xFFFF6B35),
      child: ListView(
        padding: EdgeInsets.all(16.w),
        children: [
          // 状态概览卡片（始终显示）
          _buildStatusCard(),
          SizedBox(height: 12.h),

          // 以下内容仅在开启状态时显示
          if (isEnabled) ...[
            // 优惠类型卡片
            _buildBenefitTypesCard(),
            SizedBox(height: 12.h),

            // 折扣卡片
            if (_benefitData!['benefit_types']?.contains('discount') ==
                true) ...[
              _buildDiscountCard(),
              SizedBox(height: 12.h),
            ],

            // 满减卡片
            if (_benefitData!['benefit_types']?.contains('full_reduction') ==
                true) ...[
              _buildFullReductionCard(),
              SizedBox(height: 12.h),
            ],

            // 自选赠送卡片
            if (_benefitData!['benefit_types']?.contains('free_gift') ==
                true) ...[
              _buildFreeGiftCard(),
              SizedBox(height: 12.h),
            ],
          ],

          SizedBox(height: 60.h), // 底部按钮空间
        ],
      ),
    );
  }

  /// 构建状态概览卡片
  Widget _buildStatusCard() {
    final isEnabled = _benefitData!['is_member_enabled'] ?? false;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isEnabled
              ? [const Color(0xFFFF6B35), const Color(0xFFFF8F5E)]
              : [Colors.grey[400]!, Colors.grey[500]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: (isEnabled ? const Color(0xFFFF6B35) : Colors.grey)
                .withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Icon(
              isEnabled
                  ? Icons.card_membership
                  : Icons.card_membership_outlined,
              color: Colors.white,
              size: 28.sp,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isEnabled ? '会员优惠已开启' : '会员优惠已关闭',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  isEnabled ? '会员可享受专属优惠' : '会员无法享受优惠',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text(
              isEnabled ? '运行中' : '已停用',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建优惠类型卡片
  Widget _buildBenefitTypesCard() {
    final benefitTypes =
        List<String>.from(_benefitData!['benefit_types'] ?? []);

    return _buildDisplayCard(
      title: '已启用的优惠类型',
      icon: Icons.local_offer,
      children: [
        if (benefitTypes.isEmpty)
          Center(
            child: Text(
              '暂无启用的优惠类型',
              style: TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
            ),
          )
        else
          Wrap(
            spacing: 8.w,
            runSpacing: 8.h,
            children: benefitTypes.map((type) {
              IconData icon;
              String label;
              Color color;

              switch (type) {
                case 'discount':
                  icon = Icons.percent;
                  label = '会员折扣';
                  color = const Color(0xFF4CAF50);
                  break;
                case 'full_reduction':
                  icon = Icons.local_offer;
                  label = '满减优惠';
                  color = const Color(0xFFFF5722);
                  break;
                case 'free_gift':
                  icon = Icons.card_giftcard;
                  label = '自选赠送';
                  color = const Color(0xFFE91E63);
                  break;
                default:
                  icon = Icons.star;
                  label = type;
                  color = Colors.grey;
              }

              return Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(color: color.withOpacity(0.3)),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(icon, size: 16.sp, color: color),
                    SizedBox(width: 4.w),
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: color,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
      ],
    );
  }

  /// 构建折扣卡片 - 支持阶梯显示
  Widget _buildDiscountCard() {
    final discountTiers =
        _benefitData!['discount_tiers'] as List<dynamic>? ?? [];
    final discountRate = _benefitData!['discount_rate'] ?? 95;

    return _buildDisplayCard(
      title: '会员折扣',
      icon: Icons.percent,
      children: [
        if (discountTiers.isNotEmpty) ...[
          // 显示阶梯配置
          Row(
            children: [
              Text(
                '阶梯折扣配置',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: const Color(0xFF4CAF50).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  '共 ${discountTiers.length} 个阶梯',
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: const Color(0xFF4CAF50),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          ...discountTiers.asMap().entries.map((entry) {
            final index = entry.key;
            final tier = entry.value;
            final minAmount = tier['min_amount']?.toDouble() ?? 0;
            final rate = tier['discount_rate'] ?? 95;

            return Container(
              margin: EdgeInsets.only(bottom: 8.h),
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: const Color(0xFF4CAF50).withOpacity(0.05),
                borderRadius: BorderRadius.circular(8.r),
                border:
                    Border.all(color: const Color(0xFF4CAF50).withOpacity(0.2)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFF4CAF50).withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFF4CAF50).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(
                      '阶梯 ${index + 1}',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: const Color(0xFF4CAF50),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      minAmount > 0
                          ? '满 ¥${minAmount.toStringAsFixed(0)}'
                          : '任意消费',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),
                  Text(
                    '$rate 折',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF4CAF50),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ] else ...[
          // 兼容旧版单一折扣显示
          _buildDisplayItem(
            icon: Icons.percent,
            label: '折扣力度',
            value: '$discountRate 折',
            valueColor: const Color(0xFF4CAF50),
          ),
        ],
      ],
    );
  }

  /// 构建满减卡片 - 支持阶梯显示
  Widget _buildFullReductionCard() {
    final fullReductionTiers =
        _benefitData!['full_reduction_tiers'] as List<dynamic>? ?? [];
    final config = _benefitData!['full_reduction_config'];

    // 如果既没有阶梯配置也没有旧配置，不显示
    if (fullReductionTiers.isEmpty && config == null) return const SizedBox();

    return _buildDisplayCard(
      title: '满减优惠',
      icon: Icons.local_offer,
      children: [
        if (fullReductionTiers.isNotEmpty) ...[
          // 显示阶梯配置
          Row(
            children: [
              Text(
                '阶梯满减配置',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5722).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text(
                  '共 ${fullReductionTiers.length} 个阶梯',
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: const Color(0xFFFF5722),
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          ...fullReductionTiers.asMap().entries.map((entry) {
            final index = entry.key;
            final tier = entry.value;
            final minAmount = tier['min_amount']?.toDouble() ?? 0;
            final discountAmount = tier['discount_amount']?.toDouble() ?? 0;

            return Container(
              margin: EdgeInsets.only(bottom: 8.h),
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFF5722).withOpacity(0.05),
                borderRadius: BorderRadius.circular(8.r),
                border:
                    Border.all(color: const Color(0xFFFF5722).withOpacity(0.2)),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF5722).withOpacity(0.1),
                    blurRadius: 4,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5722).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(
                      '阶梯 ${index + 1}',
                      style: TextStyle(
                        fontSize: 11.sp,
                        color: const Color(0xFFFF5722),
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      '满 ¥${minAmount.toStringAsFixed(0)}',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),
                  Text(
                    '减 ¥${discountAmount.toStringAsFixed(0)}',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFF5722),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ] else if (config != null) ...[
          // 兼容旧版单一满减显示
          _buildDisplayItem(
            icon: Icons.payments,
            label: '消费满',
            value: '¥${config['min_amount']?.toStringAsFixed(0) ?? '0'}',
            valueColor: const Color(0xFFFF5722),
          ),
          Divider(height: 20.h, color: Colors.grey[200]),
          _buildDisplayItem(
            icon: Icons.money_off,
            label: '可减免',
            value: '¥${config['discount_amount']?.toStringAsFixed(0) ?? '0'}',
            valueColor: const Color(0xFFFF5722),
          ),
        ],
      ],
    );
  }

  /// 构建自选赠送卡片
  Widget _buildFreeGiftCard() {
    final config = _benefitData!['free_gift_config'];
    if (config == null) return const SizedBox();

    return _buildDisplayCard(
      title: '自选赠送',
      icon: Icons.card_giftcard,
      children: [
        if (config is List)
          // 新格式：多规则
          ...config.map<Widget>((rule) => _buildGiftRuleDisplay(rule)).toList()
        else
          // 旧格式：单规则
          _buildGiftRuleDisplay(config),
      ],
    );
  }

  /// 构建单个礼品规则显示
  Widget _buildGiftRuleDisplay(Map<String, dynamic> rule) {
    final type = rule['type'] ?? 'fullAmount';
    final giftNames = List<String>.from(rule['gift_names'] ?? []);
    final minAmount = rule['min_amount'];
    final description = rule['description'];

    String ruleTitle;
    IconData ruleIcon;
    Color ruleColor;

    switch (type) {
      case 'consume':
        ruleTitle = '消费即赠送';
        ruleIcon = Icons.card_giftcard;
        ruleColor = const Color(0xFFE91E63);
        break;
      case 'custom':
        ruleTitle = '自定义赠送';
        ruleIcon = Icons.edit;
        ruleColor = const Color(0xFF9C27B0);
        break;
      default:
        ruleTitle = '满金额赠送';
        ruleIcon = Icons.payments;
        ruleColor = const Color(0xFFFF5722);
    }

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: ruleColor.withOpacity(0.05),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: ruleColor.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 规则标题
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(6.w),
                decoration: BoxDecoration(
                  color: ruleColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(6.r),
                ),
                child: Icon(ruleIcon, size: 16.sp, color: ruleColor),
              ),
              SizedBox(width: 8.w),
              Text(
                ruleTitle,
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                  color: ruleColor,
                ),
              ),
              if (type == 'fullAmount' && minAmount != null) ...[
                const Spacer(),
                Text(
                  '满 ¥${minAmount.toStringAsFixed(0)}',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ],
          ),

          // 自定义描述
          if (type == 'custom' &&
              description != null &&
              description.isNotEmpty) ...[
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(6.r),
              ),
              child: Text(
                description,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[700],
                ),
              ),
            ),
          ],

          // 赠品列表
          if (giftNames.isNotEmpty) ...[
            SizedBox(height: 8.h),
            Wrap(
              spacing: 6.w,
              runSpacing: 4.h,
              children: giftNames.map((giftName) {
                return Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: ruleColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: ruleColor.withOpacity(0.3)),
                  ),
                  child: Text(
                    giftName,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: ruleColor,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }).toList(),
            ),
          ],
        ],
      ),
    );
  }

  /// 通用展示卡片
  Widget _buildDisplayCard({
    required String title,
    required IconData icon,
    required List<Widget> children,
  }) {
    return Container(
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
          // 卡片头部
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20.sp, color: const Color(0xFFFF6B35)),
                SizedBox(width: 8.w),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          // 卡片内容
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  /// 通用展示项
  Widget _buildDisplayItem({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      children: [
        Container(
          width: 36.w,
          height: 36.w,
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(icon, size: 18.sp, color: const Color(0xFFFF6B35)),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[600],
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
            color: valueColor ?? Colors.black87,
          ),
        ),
      ],
    );
  }

  /// 构建底部编辑按钮
  Widget _buildBottomButton() {
    final canEdit = PermissionHelper.canEditMemberBenefit();

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: ElevatedButton.icon(
          onPressed: canEdit ? _goToEditPage : null,
          icon: const Icon(Icons.edit),
          label: const Text('编辑优惠'),
          style: ElevatedButton.styleFrom(
            backgroundColor:
                canEdit ? const Color(0xFFFF6B35) : Colors.grey[400],
            foregroundColor: Colors.white,
            minimumSize: Size(double.infinity, 48.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
          ),
        ),
      ),
    );
  }
}

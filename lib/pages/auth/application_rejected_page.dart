import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:starfood_merchant/pages/auth/shop_info_form_page.dart';
import 'package:starfood_merchant/config/api_config.dart';
import 'package:http/http.dart' as http;
import 'package:fluttertoast/fluttertoast.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 审核不通过页面
/// 显示拒绝原因，并提供修改入口
class ApplicationRejectedPage extends StatefulWidget {
  final Map<String, dynamic> application;
  final Map<String, dynamic>? latestAudit;

  const ApplicationRejectedPage({
    Key? key,
    required this.application,
    this.latestAudit,
  }) : super(key: key);

  @override
  State<ApplicationRejectedPage> createState() =>
      _ApplicationRejectedPageState();
}

class _ApplicationRejectedPageState extends State<ApplicationRejectedPage> {
  // 拒绝原因映射表
  static const Map<String, String> _rejectionReasonMap = {
    // 营业执照问题
    'license_expired': '营业执照过期',
    'license_unclear': '营业执照图片不清晰',
    'license_mismatch': '营业执照信息与申请信息不符',
    'license_format_error': '营业执照号码格式错误',
    'license_missing': '营业执照缺失',

    // 食品经营许可证问题
    'food_license_expired': '食品经营许可证过期',
    'food_license_unclear': '许可证图片不清晰',
    'food_license_mismatch': '许可证信息与申请信息不符',
    'food_license_format_error': '许可证号码格式错误',
    'food_license_missing': '食品经营许可证缺失',

    // 主体信息不一致问题
    'legal_person_mismatch': '法人信息不一致',
    'company_name_mismatch': '企业名称不一致',
    'address_mismatch': '注册地址不一致',

    // 个体户证件问题
    'id_card_expired': '身份证过期',
    'id_card_unclear': '身份证图片不清晰',
    'id_card_mismatch': '身份证信息不符',
    'id_card_missing': '身份证缺失',
    'id_card_hand_missing': '手持身份证照片缺失',
    'authorization_letter_missing': '授权委托书缺失',
    'authorization_letter_invalid': '授权委托书无效',

    // 预制菜证明问题
    'non_prefab_video_missing': '非预制菜证明视频缺失',
    'non_prefab_video_unclear': '非预制菜证明视频不清晰',
    'non_prefab_video_invalid': '非预制菜证明视频内容不符合要求',
    'non_prefab_video_format_error': '非预制菜证明视频格式错误',
    'non_prefab_video_too_long': '非预制菜证明视频超时（超过30秒）',
    'non_prefab_video_too_large': '非预制菜证明视频文件过大（超过50MB）',

    // 店铺信息类问题
    'storefront_unclear': '门头照片不清晰',
    'storefront_incomplete': '门头照片数量不足',
    'interior_nonconformant': '店内环境不符合要求',
    'interior_incomplete': '店铺环境媒体数量不足',
    'interior_video_unclear': '店铺环境视频不清晰',
    'interior_video_invalid': '店铺环境视频内容不合规',
    'surrounding_unclear': '周边环境照片不清晰',
    'surrounding_incomplete': '周边环境媒体数量不足',
    'surrounding_video_unclear': '周边环境视频不清晰',
    'surrounding_video_invalid': '周边环境视频内容不合规',
    'description_inappropriate': '餐厅简介不当',
    'business_hours_error': '营业时间设置错误',
    'store_address_error': '店铺地址信息错误',
    'contact_invalid': '联系方式无效',
    'shop_phone_invalid': '店铺电话无效',

    // 当地老字号美食专属问题
    'operating_years_invalid': '经营年限信息无效',
    'name_change_desc_insufficient': '更换店名简述不充分',
    'relocation_desc_insufficient': '搬迁位置简述不充分',
    'historical_trace_missing': '历史痕迹照片缺失',
    'historical_trace_unclear': '历史痕迹照片不清晰',
    'historical_trace_insufficient': '历史痕迹证明不充分',

    // 银行账户问题
    'bank_account_error': '银行账户信息错误',
    'bank_info_incomplete': '开户行信息不完整',
    'bank_verification_failed': '银行账户验证失败',

    // 电子合同问题
    'contract_not_signed': '电子合同未签署',
    'contract_signature_invalid': '电子合同签名无效',
    'contract_terms_not_accepted': '未同意合同条款',
  };

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('审核不通过'),
        centerTitle: true,
        elevation: 0,
        actions: [
          // 🆕 根据是否使用过重置提交显示不同按钮
          Padding(
            padding: const EdgeInsets.only(right: 8),
            child: _canUseResetSubmit()
                ? TextButton.icon(
                    onPressed: _showResetSubmitDialog,
                    icon: const Icon(Icons.refresh,
                        color: Colors.white, size: 20),
                    label: const Text(
                      '重置提交',
                      style: TextStyle(
                          color: Colors.black,
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                  )
                : TextButton.icon(
                    onPressed: _contactCustomerService,
                    icon: const Icon(Icons.support_agent,
                        color: Colors.white, size: 20),
                    label: const Text(
                      '联系客服',
                      style: TextStyle(
                          color: Colors.black,
                          fontSize: 14,
                          fontWeight: FontWeight.w500),
                    ),
                    style: TextButton.styleFrom(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                    ),
                  ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            const SizedBox(height: 40),

            // 失败图标
            _buildFailIcon(),

            const SizedBox(height: 24),

            // 提示文字
            _buildStatusText(),

            const SizedBox(height: 32),

            // 申请信息卡片
            _buildInfoCard(),

            const SizedBox(height: 24),

            // 拒绝原因
            if (_hasRejectionReasons()) _buildRejectionReasons(),

            const SizedBox(height: 24),

            // 审核备注
            if (_hasAuditNotes()) _buildAuditNotes(),

            const SizedBox(height: 32),

            // 操作按钮
            _buildActionButtons(),

            const SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  /// 失败图标
  Widget _buildFailIcon() {
    return Container(
      width: 120,
      height: 120,
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        shape: BoxShape.circle,
      ),
      child: Icon(
        Icons.cancel_outlined,
        size: 80,
        color: Colors.red.shade400,
      ),
    );
  }

  /// 状态文字
  Widget _buildStatusText() {
    return Column(
      children: [
        Text(
          '审核不通过',
          style: TextStyle(
            fontSize: 24,
            fontWeight: FontWeight.bold,
            color: Colors.grey[800],
          ),
        ),
        const SizedBox(height: 8),
        Text(
          '请根据以下原因修改后重新提交',
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  /// 申请信息卡片
  Widget _buildInfoCard() {
    final audit = widget.latestAudit;
    final auditTime = audit?['created_time'];
    final timeStr = auditTime != null
        ? DateFormat('yyyy-MM-dd HH:mm')
            .format(DateTime.fromMillisecondsSinceEpoch(auditTime * 1000))
        : '-';

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
            '申请信息',
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
          const SizedBox(height: 16),
          _buildInfoRow(
            icon: Icons.store,
            label: '餐厅名称',
            value: widget.application['restaurant_name'] ?? '-',
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            icon: Icons.access_time,
            label: '审核时间',
            value: timeStr,
          ),
          const SizedBox(height: 12),
          _buildInfoRow(
            icon: Icons.person,
            label: '审核人员',
            value: audit?['auditor_name'] ?? '-',
          ),
        ],
      ),
    );
  }

  /// 信息行
  Widget _buildInfoRow({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      children: [
        Icon(icon, size: 20, color: Colors.grey[600]),
        const SizedBox(width: 12),
        Text(
          label,
          style: TextStyle(
            fontSize: 14,
            color: Colors.grey[600],
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w500,
              color: Colors.grey[800],
            ),
            textAlign: TextAlign.right,
          ),
        ),
      ],
    );
  }

  /// 是否有拒绝原因
  bool _hasRejectionReasons() {
    final categories = widget.latestAudit?['rejection_categories'];
    return categories != null && categories.toString().isNotEmpty;
  }

  /// 拒绝原因卡片
  Widget _buildRejectionReasons() {
    final categories = widget.latestAudit?['rejection_categories'];
    if (categories == null) return const SizedBox.shrink();

    List<String> reasonCodes = [];
    try {
      if (categories is String) {
        reasonCodes = List<String>.from(json.decode(categories));
      } else if (categories is List) {
        reasonCodes = List<String>.from(categories);
      }
    } catch (e) {
      print('解析拒绝原因失败: $e');
    }

    if (reasonCodes.isEmpty) return const SizedBox.shrink();

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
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
              Icon(Icons.error_outline, color: Colors.red.shade600, size: 24),
              const SizedBox(width: 8),
              Text(
                '拒绝原因',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...reasonCodes.map((code) => _buildReasonItem(code)),
        ],
      ),
    );
  }

  /// 拒绝原因项
  Widget _buildReasonItem(String code) {
    final reason = _rejectionReasonMap[code] ?? code;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            margin: const EdgeInsets.only(top: 4),
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: Colors.red.shade400,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Text(
              reason,
              style: TextStyle(
                fontSize: 15,
                color: Colors.grey[700],
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 是否有审核备注
  bool _hasAuditNotes() {
    final notes = widget.latestAudit?['audit_notes'];
    return notes != null && notes.toString().isNotEmpty;
  }

  /// 审核备注
  Widget _buildAuditNotes() {
    final notes = widget.latestAudit?['audit_notes'];
    if (notes == null || notes.toString().isEmpty) {
      return const SizedBox.shrink();
    }

    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 16),
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.orange.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.note_alt_outlined, color: Colors.orange.shade700),
              const SizedBox(width: 8),
              Text(
                '审核备注',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.grey[800],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Text(
            notes.toString(),
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[700],
              height: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  /// 操作按钮
  Widget _buildActionButtons() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16),
      child: Row(
        children: [
          Expanded(
            child: OutlinedButton(
              onPressed: _contactCustomerService,
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 18),
                side: BorderSide(color: Colors.red.shade300, width: 1.5),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.support_agent,
                      color: Colors.red.shade600, size: 20),
                  const SizedBox(width: 8),
                  Text(
                    '联系客服',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                      color: Colors.red.shade600,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Container(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [Colors.red.shade400, Colors.red.shade600],
                ),
                borderRadius: BorderRadius.circular(12),
                boxShadow: [
                  BoxShadow(
                    color: Colors.red.shade300.withOpacity(0.4),
                    blurRadius: 8,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: _editApplication,
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 18),
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: const [
                    Icon(Icons.edit, color: Colors.white, size: 20),
                    SizedBox(width: 8),
                    Text(
                      '修改申请',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Colors.white,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 修改申请
  void _editApplication() {
    Navigator.pushReplacement(
      context,
      MaterialPageRoute(
        builder: (_) => ShopInfoFormPage(
          isEdit: true,
          applicationId: widget.application['id'],
          initialData: widget.application,
        ),
      ),
    );
  }

  /// 检查是否可以使用重置提交
  /// 整个申请周期只能使用一次，不管第几次驳回
  bool _canUseResetSubmit() {
    final resetCount = widget.application['reset_submit_count'] ?? 0;
    print(
        '🔍 [DEBUG] reset_submit_count: $resetCount, 可以使用: ${resetCount < 1}');
    return resetCount < 1;
  }

  /// 显示重置提交确认对话框
  void _showResetSubmitDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Colors.white, Colors.red.shade50.withOpacity(0.3)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.red.shade400, Colors.red.shade600],
                  ),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.shade300.withOpacity(0.5),
                      blurRadius: 20,
                      offset: const Offset(0, 10),
                    ),
                  ],
                ),
                child: const Icon(
                  Icons.rocket_launch_rounded,
                  color: Colors.white,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),

              // 标题
              const Text(
                '一键重置提交',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3142),
                ),
              ),
              const SizedBox(height: 8),

              // 副标题
              Text(
                '保留信息，重新编辑',
                style: TextStyle(
                  fontSize: 14,
                  color: Colors.grey.shade600,
                ),
              ),
              const SizedBox(height: 24),

              // 特权说明
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade100, width: 1.5),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.red.shade100.withOpacity(0.3),
                      blurRadius: 10,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    _buildFeatureItem(
                      Icons.flash_on_rounded,
                      '快速重置',
                      '保留所有已填信息',
                      Colors.red.shade600,
                    ),
                    const SizedBox(height: 12),
                    _buildFeatureItem(
                      Icons.edit_rounded,
                      '全部可编辑',
                      '所有字段都可以修改',
                      Colors.blue.shade600,
                    ),
                    const SizedBox(height: 12),
                    _buildFeatureItem(
                      Icons.send_rounded,
                      '修改后提交',
                      '修改完成后再提交审核',
                      Colors.green.shade600,
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 警告提示
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.red.shade50,
                      Colors.red.shade100.withOpacity(0.5)
                    ],
                  ),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.red.shade300, width: 1),
                ),
                child: Row(
                  children: [
                    Icon(Icons.info_outline_rounded,
                        color: Colors.red.shade700, size: 22),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Text(
                        '此功能仅限使用一次\n使用后进入编辑页面，可修改所有信息',
                        style: TextStyle(
                          fontSize: 13,
                          height: 1.5,
                          color: Colors.red.shade800,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),

              // 按钮
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        side:
                            BorderSide(color: Colors.red.shade300, width: 1.5),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                        ),
                      ),
                      child: Text(
                        '我再想想',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.red.shade600,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.red.shade400, Colors.red.shade600],
                        ),
                        borderRadius: BorderRadius.circular(12),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.shade400.withOpacity(0.4),
                            blurRadius: 12,
                            offset: const Offset(0, 6),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.of(context).pop();
                          _resetSubmit();
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        child: const Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            // Icon(Icons.check_circle_rounded, size: 20),
                            // SizedBox(width: 8),
                            Text(
                              '立即使用',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 15,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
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
    );
  }

  /// 特性列表项
  Widget _buildFeatureItem(
      IconData icon, String title, String subtitle, Color color) {
    return Row(
      children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, color: color, size: 20),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: const TextStyle(
                  fontSize: 14,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3142),
                ),
              ),
              const SizedBox(height: 2),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey.shade600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 联系客服
  void _contactCustomerService() {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topCenter,
              end: Alignment.bottomCenter,
              colors: [Colors.white, Colors.blue.shade50.withOpacity(0.3)],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 客服图标
              Container(
                width: 80,
                height: 80,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [Colors.blue.shade400, Colors.blue.shade600],
                  ),
                ),
                child: const Icon(
                  Icons.support_agent,
                  color: Colors.white,
                  size: 40,
                ),
              ),
              const SizedBox(height: 20),

              // 标题
              const Text(
                '联系客服',
                style: TextStyle(
                  fontSize: 20,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3142),
                ),
              ),
              const SizedBox(height: 12),

              // 提示信息
              Text(
                '您已使用过重置提交功能\n如需帮助，请联系客服',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14,
                  height: 1.6,
                  color: Colors.grey.shade700,
                ),
              ),
              const SizedBox(height: 20),

              // 客服信息卡片
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.blue.shade200),
                ),
                child: Column(
                  children: [
                    Row(
                      children: [
                        Icon(Icons.phone,
                            color: Colors.blue.shade700, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          '客服电话：400-123-4567',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.blue.shade800,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Icon(Icons.access_time,
                            color: Colors.blue.shade700, size: 20),
                        const SizedBox(width: 8),
                        Text(
                          '服务时间：9:00 - 18:00',
                          style: TextStyle(
                            fontSize: 13,
                            color: Colors.blue.shade800,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 20),

              // 按钮
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Navigator.of(context).pop(),
                      style: TextButton.styleFrom(
                        padding: const EdgeInsets.symmetric(vertical: 14),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                      child: Text(
                        '关闭',
                        style: TextStyle(
                          fontSize: 15,
                          color: Colors.grey.shade700,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.blue.shade400, Colors.blue.shade600],
                        ),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: ElevatedButton(
                        onPressed: () {
                          // TODO: 实现拨打客服电话或跳转到客服页面
                          Navigator.of(context).pop();
                          Fluttertoast.showToast(msg: '即将为您接通客服');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          padding: const EdgeInsets.symmetric(vertical: 14),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10),
                          ),
                        ),
                        child: const Text(
                          '联系客服',
                          style: TextStyle(
                            fontSize: 15,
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
    );
  }

  /// 执行重置提交
  Future<void> _resetSubmit() async {
    try {
      // 显示加载提示
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // 获取token
      final prefs = await SharedPreferences.getInstance();
      final token = prefs.getString(ApiConfig.tokenKey) ?? '';

      if (token.isEmpty) {
        Navigator.of(context).pop(); // 关闭加载
        Fluttertoast.showToast(msg: '请先登录');
        return;
      }

      print('🔍 [DEBUG] Token获取成功，长度: ${token.length}');

      final applicationId = widget.application['id'];
      final url = Uri.parse(
          '${ApiConfig.baseUrl}/platform/merchant-applications/$applicationId/reset_submit/');

      final response = await http.post(
        url,
        headers: {
          'Authorization': 'Bearer $token',
          'Content-Type': 'application/json',
        },
      );

      Navigator.of(context).pop(); // 关闭加载

      if (response.statusCode == 200) {
        final data = jsonDecode(utf8.decode(response.bodyBytes));

        if (data['code'] == 200) {
          // 重置成功，直接进入编辑页面
          Fluttertoast.showToast(
            msg: '重置成功！现在可以修改信息了',
            toastLength: Toast.LENGTH_LONG,
          );

          // 跳转到编辑页面，所有字段都可以编辑
          Navigator.pushReplacement(
            context,
            MaterialPageRoute(
              builder: (_) => ShopInfoFormPage(
                isEdit: true,
                applicationId: widget.application['id'],
                initialData: widget.application,
                editableFields: null, // null 表示全部字段都可以编辑
              ),
            ),
          );
        } else {
          Fluttertoast.showToast(msg: data['message'] ?? '提交失败');
        }
      } else {
        Fluttertoast.showToast(msg: '网络请求失败');
      }
    } catch (e) {
      Navigator.of(context).pop(); // 确保关闭加载
      Fluttertoast.showToast(msg: '提交失败：${e.toString()}');
    }
  }
}

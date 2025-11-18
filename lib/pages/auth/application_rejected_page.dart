import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:starfood_merchant/pages/auth/shop_info_form_page.dart';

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

    // 当地传承美食专属问题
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
                padding: const EdgeInsets.symmetric(vertical: 16),
                side: BorderSide(color: Colors.blue.shade300),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: Text(
                '联系客服',
                style: TextStyle(
                  fontSize: 16,
                  color: Colors.blue.shade700,
                ),
              ),
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: ElevatedButton(
              onPressed: _editApplication,
              style: ElevatedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 16),
                backgroundColor: Colors.blue,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
              ),
              child: const Text(
                '修改申请',
                style: TextStyle(fontSize: 16),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 联系客服
  void _contactCustomerService() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('联系客服'),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('客服电话：400-123-4567'),
            SizedBox(height: 8),
            Text('工作时间：9:00-18:00'),
            SizedBox(height: 8),
            Text('如有疑问，请拨打客服电话咨询'),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('确定'),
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
}

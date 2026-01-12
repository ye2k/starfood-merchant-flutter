import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class PrivacyPolicyPage extends StatelessWidget {
  const PrivacyPolicyPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text(
          '隐私政策',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '最后更新时间：2024年1月',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.grey[500],
              ),
            ),
            SizedBox(height: 20.h),
            _buildSectionTitle('1. 信息收集'),
            _buildSectionContent('我们可能收集以下类型的信息：\n\n'
                '• 账户信息：包括您的手机号、邮箱地址、用户名等基本注册信息\n'
                '• 商家信息：餐厅名称、地址、营业执照、联系方式等经营相关信息\n'
                '• 使用数据：您在使用应用过程中产生的操作记录、日志信息、设备信息\n'
                '• 位置信息：用于确认餐厅位置和提供相关服务\n'
                '• 媒体文件：您上传的菜品图片、门店照片等内容'),
            _buildSectionTitle('2. 信息使用'),
            _buildSectionContent('我们收集的信息将用于：\n\n'
                '• 提供商家管理服务，包括订单管理、菜品管理、营业数据统计等\n'
                '• 改善用户体验，优化应用功能和性能\n'
                '• 确保账户安全，防范欺诈和滥用行为\n'
                '• 提供技术支持和客户服务\n'
                '• 遵守法律法规要求，配合监管机构工作\n'
                '• 发送重要通知和服务更新信息'),
            _buildSectionTitle('3. 信息保护'),
            _buildSectionContent('我们采用行业标准的安全措施保护您的信息：\n\n'
                '• 数据传输加密：使用HTTPS协议确保数据传输安全\n'
                '• 数据存储加密：敏感信息在数据库中进行加密存储\n'
                '• 访问权限控制：实施严格的员工访问控制和权限管理\n'
                '• 定期安全审计：定期进行系统安全检测和漏洞修复\n'
                '• 备份与恢复：建立完善的数据备份和灾难恢复机制'),
            _buildSectionTitle('4. 信息共享'),
            _buildSectionContent('我们不会出售、出租或以其他方式披露您的个人信息，除非：\n\n'
                '• 获得您的明确同意\n'
                '• 为提供您所需的服务而必须共享\n'
                '• 遵守法律法规、法院命令或政府要求\n'
                '• 保护我们或他人的合法权益\n'
                '• 与可信赖的第三方服务提供商合作（如支付服务、云存储等）'),
            _buildSectionTitle('5. 第三方服务'),
            _buildSectionContent('我们可能使用以下第三方服务：\n\n'
                '• 支付服务：用于处理交易和资金结算\n'
                '• 地图服务：用于位置定位和导航功能\n'
                '• 云存储服务：用于数据备份和文件存储\n'
                '• 统计分析服务：用于改进产品和服务\n'
                '• 推送服务：用于发送通知和消息\n\n'
                '这些第三方服务提供商均经过严格筛选，并要求其遵守相应的隐私保护标准。'),
            _buildSectionTitle('6. 数据保留'),
            _buildSectionContent('我们会根据以下原则保留您的数据：\n\n'
                '• 账户信息：在您的账户有效期内保留\n'
                '• 交易记录：根据法律要求保留相应期限\n'
                '• 日志信息：通常保留不超过12个月\n'
                '• 当您删除账户时，我们会在合理期限内删除您的个人信息'),
            _buildSectionTitle('7. 您的权利'),
            _buildSectionContent('您对个人信息享有以下权利：\n\n'
                '• 查阅权：查看我们收集的关于您的个人信息\n'
                '• 更正权：更正不准确或不完整的个人信息\n'
                '• 删除权：要求删除您的个人信息\n'
                '• 限制处理权：限制我们处理您的个人信息\n'
                '• 数据可携带权：要求我们以结构化、通用格式提供您的数据\n\n'
                '如需行使这些权利，请通过应用内客服或官方邮箱联系我们。'),
            _buildSectionTitle('8. 政策更新'),
            _buildSectionContent('我们可能会不时更新本隐私政策。重要更改将通过以下方式通知您：\n\n'
                '• 应用内通知\n'
                '• 邮件通知\n'
                '• 官网公告\n\n'
                '建议您定期查看本政策，以了解最新变化。'),
            _buildSectionTitle('9. 联系我们'),
            _buildSectionContent('如果您对本隐私政策有任何疑问或建议，请通过以下方式联系我们：\n\n'
                '• 客服电话：400-123-4567\n'
                '• 客服邮箱：privacy@starfood.com\n'
                '• 在线客服：应用内客服系统\n'
                '• 办公地址：北京市朝阳区XXX大厦XXX室\n\n'
                '我们将在收到您的反馈后尽快回复。'),
            SizedBox(height: 40.h),
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.grey[100],
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Text(
                '本隐私政策的解释权归星食所有。如有争议，以最新版本为准。',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
                textAlign: TextAlign.center,
              ),
            ),
            SizedBox(height: 20.h),
          ],
        ),
      ),
    );
  }

  Widget _buildSectionTitle(String title) {
    return Padding(
      padding: EdgeInsets.only(top: 20.h, bottom: 12.h),
      child: Text(
        title,
        style: TextStyle(
          fontSize: 16.sp,
          fontWeight: FontWeight.w600,
          color: Colors.black87,
        ),
      ),
    );
  }

  Widget _buildSectionContent(String content) {
    return Text(
      content,
      style: TextStyle(
        fontSize: 14.sp,
        color: Colors.black87,
        height: 1.6,
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import './privacy_policy_page.dart';
import './system_permissions_page.dart';

class AboutUsPage extends StatelessWidget {
  const AboutUsPage({super.key});

  // 应用版本号
  static const String _version = 'v1.2.0';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text(
          '关于我们',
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
        child: Column(
          children: [
            // App Logo 和信息部分
            Container(
              width: double.infinity,
              color: Colors.white,
              padding: EdgeInsets.symmetric(vertical: 60.h),
              child: Column(
                children: [
                  // App Logo - 无阴影
                  Container(
                    width: 80.w,
                    height: 80.w,
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(20.r),
                      child: Image.asset(
                        'assets/images/logo.png',
                        width: 80.w,
                        height: 80.w,
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),

                  SizedBox(height: 20.h),

                  // 应用名称
                  Text(
                    '星食商家版',
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),

                  SizedBox(height: 8.h),

                  // 版本号
                  Text(
                    '当前版本 $_version',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 12.h),

            // 功能列表 - 合并卡片
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12.r),
                ),
                child: Column(
                  children: [
                    _buildMergedListItem(
                      icon: Icons.privacy_tip_outlined,
                      title: '隐私政策',
                      onTap: () {
                        Get.to(() => const PrivacyPolicyPage());
                      },
                    ),
                    Divider(
                      height: 1,
                      color: Colors.grey[200],
                      indent: 52.w,
                      endIndent: 16.w,
                    ),
                    _buildMergedListItem(
                      icon: Icons.security_outlined,
                      title: '系统权限',
                      onTap: () {
                        Get.to(() => const SystemPermissionsPage());
                      },
                    ),
                  ],
                ),
              ),
            ),

            // 扩大底部间距，将ICP备案号放到更底部
            SizedBox(height: Get.height * 0.3), // 使用屏幕高度的30%作为间距

            // ICP备案号
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 30.h),
              child: Center(
                child: GestureDetector(
                  onTap: () {
                    _showICPInfo();
                  },
                  child: Text(
                    'ICP备案号：京ICP备10211739号-12A',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建合并列表项
  Widget _buildMergedListItem({
    required IconData icon,
    required String title,
    required VoidCallback onTap,
  }) {
    return ListTile(
      leading: Icon(
        icon,
        size: 24.sp,
        color: Colors.grey[600],
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16.sp,
          color: Colors.black87,
        ),
      ),
      trailing: Icon(
        Icons.chevron_right,
        size: 20.sp,
        color: Colors.grey[400],
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 4.h),
      onTap: onTap,
    );
  }

  /// 显示ICP信息
  void _showICPInfo() {
    Get.dialog(
      AlertDialog(
        title: const Text('备案信息'),
        content: const Text('京ICP备10211739号-12A\n\n本应用已按照相关法规完成备案登记。'),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }
}

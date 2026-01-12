import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class SystemPermissionsPage extends StatelessWidget {
  const SystemPermissionsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text(
          '系统权限管理',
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
      body: ListView(
        children: [
          // 权限说明 - 也参与滚动
          Container(
            margin: EdgeInsets.all(16.w),
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '系统权限管理',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 8.h),
                Text(
                  '为了为您提供更好的服务体验，星食商家版需要获取以下系统权限。',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[700],
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
          // 权限列表 - 直接在ListView中
          Container(
            color: Colors.white,
            child: Column(
              children: [
                _buildPermissionItem(
                  title: '允许访问IDFA跟踪权限',
                  subtitle: '允许App获取IDFA信息，以保障用户账号安全，提供更优质的个性化服务',
                  status: '已允许',
                  statusColor: Colors.grey[600]!,
                ),
                _buildPermissionItem(
                  title: '允许访问定位权限',
                  subtitle: '允许App使用定位功能，以获取店铺位置',
                  status: '已允许',
                  statusColor: Colors.grey[600]!,
                ),
                _buildPermissionItem(
                  title: '允许访问相机权限',
                  subtitle: '允许App使用相机，用于扫码出餐、拍摄商品图片、修改店铺头像关店功能',
                  status: '已允许',
                  statusColor: Colors.grey[600]!,
                ),
                _buildPermissionItem(
                  title: '允许访问相册权限',
                  subtitle: '允许App访问相册，用于修改商品图片、店铺头像、店铺背景等功能',
                  status: '已允许',
                  statusColor: Colors.grey[600]!,
                ),
                _buildPermissionItem(
                  title: '允许访问蓝牙权限',
                  subtitle: '允许App访问蓝牙权限，以连接打印机',
                  status: '已允许',
                  statusColor: Colors.grey[600]!,
                ),
                _buildPermissionItem(
                  title: '允许访问麦克风权限',
                  subtitle: '允许App使用麦克风，以发送语音',
                  status: '已允许',
                  statusColor: Colors.grey[600]!,
                ),
                _buildPermissionItem(
                  title: '允许访问日历权限',
                  subtitle: '允许App访问日历权限，以添加提醒事项，不错过关键时刻',
                  status: '权限设置',
                  statusColor: const Color(0xFFFF8800),
                ),
                _buildPermissionItem(
                  title: '允许访问提醒事项权限',
                  subtitle: '允许App访问的提醒事项',
                  status: '权限设置',
                  statusColor: const Color(0xFFFF8800),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPermissionItem({
    required String title,
    required String subtitle,
    required String status,
    required Color statusColor,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      decoration: BoxDecoration(
        border: Border(
          bottom: BorderSide(
            color: Colors.grey[200]!,
            width: 1,
          ),
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                    height: 1.4,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(width: 16.w),
          Row(
            children: [
              Text(
                status,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: statusColor,
                ),
              ),
              SizedBox(width: 8.w),
              Icon(
                Icons.chevron_right,
                size: 20.sp,
                color: Colors.grey[400],
              ),
            ],
          ),
        ],
      ),
    );
  }
}

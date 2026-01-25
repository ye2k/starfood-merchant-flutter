import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

/// 权限设置页面
/// 管理各功能模块的权限配置
class PermissionSettingsPage extends StatefulWidget {
  const PermissionSettingsPage({Key? key}) : super(key: key);

  @override
  State<PermissionSettingsPage> createState() => _PermissionSettingsPageState();
}

enum _PermissionRole {
  staff,
  admin,
}

class _PermissionSettingsPageState extends State<PermissionSettingsPage> {
  // 静态权限数据（基于图2的数据结构）
  _PermissionRole _selectedRole = _PermissionRole.staff;

  final List<Map<String, dynamic>> _staffPermissions = [
    {
      'id': 'booking_config',
      'name': '预约配置（开关/时段/规则）',
      'recommendPath': '店铺管理 > 营业设置 > 预约配置',
      'isFirstLevel': false,
      'level': '二级',
      'enabled': false,
    },
    {
      'id': 'staff_permissions',
      'name': '员工权限管理',
      'recommendPath': '店铺管理 > 员工与权限',
      'isFirstLevel': false,
      'level': '二级（仅店长可见）',
      'enabled': false,
    },
    {
      'id': 'revenue_reports',
      'name': '营业额/报表',
      'recommendPath': '一级菜单（但按权限动态显示）',
      'isFirstLevel': true,
      'level': '一级（条件性）',
      'enabled': false,
    },
    {
      'id': 'order_dish_category',
      'name': '订单、菜品、分类',
      'recommendPath': '一级菜单',
      'isFirstLevel': true,
      'level': '一级',
      'enabled': true,
    },
    {
      'id': 'homepage_only',
      'name': '首页仅来盘',
      'recommendPath': '一级菜单',
      'isFirstLevel': true,
      'level': '一级',
      'enabled': true,
    },
  ];

  final List<Map<String, dynamic>> _adminPermissions = [
    {
      'id': 'booking_config',
      'name': '预约配置（开关/时段/规则）',
      'recommendPath': '店铺管理 > 营业设置 > 预约配置',
      'isFirstLevel': false,
      'level': '二级',
      'enabled': true,
    },
    {
      'id': 'staff_permissions',
      'name': '员工权限管理',
      'recommendPath': '店铺管理 > 员工与权限',
      'isFirstLevel': false,
      'level': '二级（仅店长可见）',
      'enabled': true,
    },
    {
      'id': 'revenue_reports',
      'name': '营业额/报表',
      'recommendPath': '一级菜单（但按权限动态显示）',
      'isFirstLevel': true,
      'level': '一级（条件性）',
      'enabled': true,
    },
    {
      'id': 'order_dish_category',
      'name': '订单、菜品、分类',
      'recommendPath': '一级菜单',
      'isFirstLevel': true,
      'level': '一级',
      'enabled': true,
    },
    {
      'id': 'homepage_only',
      'name': '首页仅来盘',
      'recommendPath': '一级菜单',
      'isFirstLevel': true,
      'level': '一级',
      'enabled': true,
    },
  ];

  List<Map<String, dynamic>> get _currentPermissions =>
      _selectedRole == _PermissionRole.staff
          ? _staffPermissions
          : _adminPermissions;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey.shade50,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20.w),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '权限设置',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Container(
            height: 92.h,
            margin: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 0),
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                _buildRoleCard(
                  role: _PermissionRole.staff,
                  title: '员工',
                  subtitle: '基础权限',
                  icon: Icons.badge_outlined,
                ),
                SizedBox(width: 12.w),
                _buildRoleCard(
                  role: _PermissionRole.admin,
                  title: '管理员',
                  subtitle: '全部权限',
                  icon: Icons.admin_panel_settings_outlined,
                ),
              ],
            ),
          ),

          // 顶部说明卡片
          Container(
            margin: EdgeInsets.fromLTRB(16.w, 12.w, 16.w, 16.w),
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.blue.shade50,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: Colors.blue.shade200, width: 1),
            ),
            child: Row(
              children: [
                Container(
                  width: 40.w,
                  height: 40.w,
                  decoration: BoxDecoration(
                    color: Colors.blue.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.info_outline,
                    color: Colors.blue.shade700,
                    size: 20.w,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '权限管理说明',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.blue.shade800,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '配置不同角色对各功能模块的访问权限，确保系统安全性',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.blue.shade700,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 权限列表
          Expanded(
            child: ListView.builder(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              itemCount: _currentPermissions.length,
              itemBuilder: (context, index) {
                final permission = _currentPermissions[index];
                return _buildPermissionCard(
                    _currentPermissions, permission, index);
              },
            ),
          ),

          // 底部保存按钮
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: ElevatedButton(
                onPressed: _savePermissions,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(Icons.save_outlined, size: 18.w),
                    SizedBox(width: 8.w),
                    Text(
                      '保存设置',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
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

  /// 构建权限卡片
  Widget _buildPermissionCard(List<Map<String, dynamic>> permissions,
      Map<String, dynamic> permission, int index) {
    final bool isEnabled = permission['enabled'] as bool;
    final bool isFirstLevel = permission['isFirstLevel'] as bool;

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        children: [
          // 主要内容区域
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题行
                Row(
                  children: [
                    // 功能图标
                    Container(
                      width: 40.w,
                      height: 40.w,
                      decoration: BoxDecoration(
                        color: _getPermissionColor(permission['id'])
                            .withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Icon(
                        _getPermissionIcon(permission['id']),
                        color: _getPermissionColor(permission['id']),
                        size: 20.w,
                      ),
                    ),
                    SizedBox(width: 12.w),

                    // 功能名称和级别
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            permission['name'],
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Row(
                            children: [
                              // 级别标签
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 2.h,
                                ),
                                decoration: BoxDecoration(
                                  color: isFirstLevel
                                      ? Colors.green.shade100
                                      : Colors.orange.shade100,
                                  borderRadius: BorderRadius.circular(4.r),
                                ),
                                child: Text(
                                  permission['level'],
                                  style: TextStyle(
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.w500,
                                    color: isFirstLevel
                                        ? Colors.green.shade700
                                        : Colors.orange.shade700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),

                    // 开关
                    Switch(
                      value: isEnabled,
                      onChanged: (value) {
                        setState(() {
                          permissions[index]['enabled'] = value;
                        });
                      },
                      activeColor: const Color(0xFFFF6B35),
                      inactiveThumbColor: Colors.grey.shade400,
                      inactiveTrackColor: Colors.grey.shade200,
                    ),
                  ],
                ),

                SizedBox(height: 12.h),

                // 推荐位置
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(12.w),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(8.r),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Icon(
                            Icons.location_on_outlined,
                            size: 14.w,
                            color: Colors.grey.shade600,
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            '推荐位置',
                            style: TextStyle(
                              fontSize: 12.sp,
                              fontWeight: FontWeight.w500,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        permission['recommendPath'],
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.black87,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRoleCard({
    required _PermissionRole role,
    required String title,
    required String subtitle,
    required IconData icon,
  }) {
    final bool isSelected = _selectedRole == role;
    final Color selectedColor = const Color(0xFFFF6B35);

    return GestureDetector(
      onTap: () {
        if (_selectedRole == role) return;
        setState(() {
          _selectedRole = role;
        });
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        curve: Curves.easeOut,
        width: 160.w,
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: isSelected ? selectedColor.withOpacity(0.10) : Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: isSelected ? selectedColor : Colors.grey.shade200,
            width: 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(isSelected ? 0.06 : 0.04),
              blurRadius: 10,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color: isSelected
                    ? selectedColor.withOpacity(0.14)
                    : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                icon,
                size: 20.w,
                color: isSelected ? selectedColor : Colors.grey.shade700,
              ),
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                      color: isSelected ? selectedColor : Colors.black87,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w500,
                      color: isSelected
                          ? selectedColor.withOpacity(0.9)
                          : Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 22.w,
                height: 22.w,
                decoration: BoxDecoration(
                  color: selectedColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check,
                  size: 14.w,
                  color: Colors.white,
                ),
              ),
          ],
        ),
      ),
    );
  }

  /// 获取权限图标
  IconData _getPermissionIcon(String permissionId) {
    switch (permissionId) {
      case 'booking_config':
        return Icons.schedule;
      case 'staff_permissions':
        return Icons.people_outline;
      case 'revenue_reports':
        return Icons.analytics_outlined;
      case 'order_dish_category':
        return Icons.restaurant_menu;
      case 'homepage_only':
        return Icons.home_outlined;
      default:
        return Icons.settings_outlined;
    }
  }

  /// 获取权限颜色
  Color _getPermissionColor(String permissionId) {
    switch (permissionId) {
      case 'booking_config':
        return Colors.blue;
      case 'staff_permissions':
        return const Color(0xFFFF6B35);
      case 'revenue_reports':
        return Colors.green;
      case 'order_dish_category':
        return Colors.purple;
      case 'homepage_only':
        return Colors.teal;
      default:
        return Colors.grey;
    }
  }

  /// 保存权限设置
  void _savePermissions() {
    // TODO: 实现权限保存逻辑
    // 这里可以调用API保存权限设置

    // 显示保存成功提示
    Get.snackbar(
      '保存成功',
      '权限设置已更新',
      backgroundColor: Colors.green.shade100,
      colorText: Colors.green.shade800,
      icon: Icon(Icons.check_circle_outline, color: Colors.green.shade600),
      snackPosition: SnackPosition.TOP,
      margin: EdgeInsets.all(16.w),
      borderRadius: 8.r,
      duration: Duration(seconds: 2),
    );
  }
}

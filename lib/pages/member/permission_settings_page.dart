import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/config/api_config.dart';

/// 权限设置页面
/// 管理各功能模块的权限配置
class PermissionSettingsPage extends StatefulWidget {
  const PermissionSettingsPage({Key? key}) : super(key: key);

  @override
  State<PermissionSettingsPage> createState() => _PermissionSettingsPageState();
}

class _PermissionSettingsPageState extends State<PermissionSettingsPage> {
  final ApiService _apiService = ApiService();

  // 页面状态
  bool _isLoading = true;
  bool _canManage = false; // 是否可以管理权限
  String _userRole = 'staff'; // 当前用户角色
  String _selectedRole = 'staff'; // 当前选中的角色
  Map<String, dynamic> _permissions = {}; // 当前显示的权限设置数据
  Map<String, dynamic> _allRolesPermissions = {}; // 所有角色的权限配置
  List<Map<String, dynamic>> _availableRoles = []; // 可用的角色列表
  int? _restaurantId; // 当前餐厅ID

  // 权限显示配置 - 图标和颜色
  final Map<String, Map<String, dynamic>> _permissionDisplay = {
    'business_hours': {
      'icon': Icons.access_time,
      'color': Colors.indigo,
      // 'recommendPath': '店铺管理 > 营业设置 > 营业时间',
    },
    'merchant_activities': {
      'icon': Icons.add_box,
      'color': Colors.deepPurple,
      // 'recommendPath': '首页 > 快捷功能 > 参与活动',
    },
    'staff_management': {
      'icon': Icons.people_outline,
      'color': const Color(0xFFFF6B35),
      // 'recommendPath': '店铺管理 > 员工与权限',
    },
    'revenue_reports': {
      'icon': Icons.analytics_outlined,
      'color': Colors.green,
      // 'recommendPath': '一级菜单（按权限动态显示）',
    },
    'order_management': {
      'icon': Icons.receipt_long,
      'color': Colors.purple,
      // 'recommendPath': '一级菜单',
    },
    'dish_management': {
      'icon': Icons.restaurant_menu,
      'color': Colors.orange,
      // 'recommendPath': '一级菜单',
    },
    'member_benefits': {
      'icon': Icons.card_membership,
      'color': Colors.purple,
      // 'recommendPath': '首页 > 快捷功能 > 会员优惠',
    },
    'reservation_config': {
      'icon': Icons.event_available,
      'color': Colors.teal,
      // 'recommendPath': '首页 > 快捷功能 > 设置预约',
    },
    'scan_checkin': {
      'icon': Icons.verified_user,
      'color': Colors.blue,
      // 'recommendPath': '首页 > 快捷功能 > 到店验证',
    },
    'violation_rules': {
      'icon': Icons.rule,
      'color': Colors.redAccent,
      // 'recommendPath': '首页 > 快捷功能 > 预订限制',
    },
    'blacklist_management': {
      'icon': Icons.block,
      'color': Colors.blueGrey,
      // 'recommendPath': '首页 > 快捷功能 > 黑名单管理',
    },
  };

  @override
  void initState() {
    super.initState();
    // 检查是否传递了角色参数
    final selectedRole = Get.parameters['selectedRole'];
    if (selectedRole != null && selectedRole.isNotEmpty) {
      _selectedRole = selectedRole;
    }
    _loadRestaurantId();
  }

  /// 获取当前餐厅ID并加载角色列表
  Future<void> _loadRestaurantId() async {
    try {
      // 通过权限设置API获取餐厅ID
      final response = await _apiService.get(ApiConfig.permissionSettings);

      if (response.data['success'] == true) {
        final data = response.data['data'];
        setState(() {
          _restaurantId = data['restaurant_id'];
        });

        // 获取角色列表和权限设置
        await _loadAvailableRoles();

        // 检查是否有传递的角色参数，如果有则加载该角色的权限
        final paramSelectedRole = Get.parameters['selectedRole'];
        if (paramSelectedRole != null && paramSelectedRole.isNotEmpty) {
          _selectedRole = paramSelectedRole;
          await _loadPermissionsByRole(paramSelectedRole);
        } else {
          await _loadPermissionSettings();
        }
      } else {
        throw Exception(response.data['message'] ?? '获取餐厅信息失败');
      }
    } catch (e) {
      print('❌ 获取餐厅ID失败: $e');
      setState(() => _isLoading = false);
    }
  }

  /// 加载可用角色列表
  Future<void> _loadAvailableRoles() async {
    if (_restaurantId == null) return;

    try {
      final response = await _apiService.get(
        '${ApiConfig.baseUrl}/user/restaurant-roles/?restaurant_id=$_restaurantId',
      );

      if (response.data['code'] == 200) {
        setState(() {
          _availableRoles =
              List<Map<String, dynamic>>.from(response.data['data'] ?? []);
        });
        print('✅ 角色列表加载成功，共 ${_availableRoles.length} 个角色');
      }
    } catch (e) {
      print('❌ 加载角色列表失败: $e');
    }
  }

  /// 加载权限设置
  Future<void> _loadPermissionSettings() async {
    try {
      print('📡 [权限设置] 开始加载权限设置...');
      final response = await _apiService.get(ApiConfig.permissionSettings);

      if (response.data['success']) {
        final data = response.data['data'];
        setState(() {
          _canManage = data['can_manage'] ?? false;
          _userRole = data['user_role'] ?? 'staff';
          _allRolesPermissions =
              Map<String, dynamic>.from(data['roles_permissions'] ?? {});
          // 店长默认显示员工权限
          _selectedRole =
              _canManage ? 'staff' : (_userRole == 'own' ? 'owner' : _userRole);
          // 加载当前选中角色的权限
          _permissions = Map<String, dynamic>.from(
              _allRolesPermissions[_selectedRole] ?? {});
          _isLoading = false;
        });
        print(
            '✅ [权限设置] 加载成功，用户角色: $_userRole，选中角色: $_selectedRole，权限数: ${_permissions.length}');
      } else {
        throw Exception(response.data['message'] ?? '获取权限设置失败');
      }
    } catch (e) {
      print('❌ [权限设置] 加载失败: $e');
      setState(() {
        _isLoading = false;
      });
      _showErrorSnackbar('加载权限设置失败: $e');
    }
  }

  /// 保存权限设置
  Future<void> _savePermissions() async {
    try {
      print('💾 [权限设置] 开始保存 $_selectedRole 角色的权限设置...');
      final response = await _apiService.post(
        ApiConfig.permissionSettings,
        data: {
          'target_role': _selectedRole, // 告诉后端要更新哪个角色的权限
          'permissions': _permissions,
        },
      );

      if (response.data['success']) {
        _showSuccessSnackbar('权限设置保存成功');
      } else {
        throw Exception(response.data['message'] ?? '保存权限设置失败');
      }
    } catch (e) {
      print('保存权限设置失败: $e');
      _showErrorSnackbar('保存权限设置失败: $e');
    }
  }

  /// 显示成功提示
  void _showSuccessSnackbar(String message) {
    Get.snackbar(
      '保存成功',
      message,
      backgroundColor: Colors.green.shade100,
      colorText: Colors.green.shade800,
      icon: Icon(Icons.check_circle_outline, color: Colors.green.shade600),
      snackPosition: SnackPosition.TOP,
      margin: EdgeInsets.all(16.w),
      borderRadius: 8.r,
      duration: Duration(seconds: 2),
    );
  }

  /// 显示错误提示
  void _showErrorSnackbar(String message) {
    Get.snackbar(
      '错误',
      message,
      backgroundColor: Colors.red.shade100,
      colorText: Colors.red.shade800,
      icon: Icon(Icons.error_outline, color: Colors.red.shade600),
      snackPosition: SnackPosition.TOP,
      margin: EdgeInsets.all(16.w),
      borderRadius: 8.r,
      duration: Duration(seconds: 3),
    );
  }

  /// 切换角色
  void _switchRole(String role) {
    setState(() {
      _selectedRole = role;
      // 从所有角色权限中加载选中角色的权限
      _permissions =
          Map<String, dynamic>.from(_allRolesPermissions[role] ?? {});
    });
    print('🔄 [权限设置] 切换到 $role 角色，权限数: ${_permissions.length}');
  }

  /// 构建角色Tab按钮
  Widget _buildRoleTab(String label, String role) {
    final isSelected = _selectedRole == role;
    return GestureDetector(
      onTap: () => _switchRole(role),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 12.h),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFF6B35) : Colors.white,
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              role == 'staff' ? Icons.person : Icons.admin_panel_settings,
              size: 18.w,
              color: isSelected ? Colors.white : Colors.grey.shade600,
            ),
            SizedBox(width: 6.w),
            Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? Colors.white : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 显示角色选择对话框
  void _showRoleSelectionDialog() {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(20.r),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.7,
            ),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(20.r),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 20,
                  offset: const Offset(0, 10),
                ),
              ],
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 弹窗标题
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(24.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.05),
                    borderRadius: BorderRadius.vertical(
                      top: Radius.circular(20.r),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 32.w,
                        height: 32.w,
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Icon(
                          Icons.admin_panel_settings,
                          color: Colors.white,
                          size: 18.sp,
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '选择身份',
                              style: TextStyle(
                                fontSize: 18.sp,
                                fontWeight: FontWeight.w700,
                                color: Colors.black87,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              '选择要配置权限的身份角色',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: EdgeInsets.all(4.w),
                          child: Icon(
                            Icons.close,
                            color: Colors.grey[600],
                            size: 20.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 角色列表
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    child: Column(
                      children: _buildGroupedRoles(),
                    ),
                  ),
                ),

                // 底部按钮
                Container(
                  padding: EdgeInsets.all(20.w),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.vertical(
                      bottom: Radius.circular(20.r),
                    ),
                  ),
                  child: SizedBox(
                    width: double.infinity,
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        side: BorderSide(color: Colors.grey[300]!),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 显示角色选择底部弹窗（保留原方法）
  void _showRoleSelectionBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          constraints: BoxConstraints(
            maxHeight: MediaQuery.of(context).size.height * 0.85,
          ),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(24.r),
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部拖动条
              Container(
                margin: EdgeInsets.only(top: 16.h, bottom: 8.h),
                width: 48.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),

              // 标题区域
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(24.w),
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.05),
                  borderRadius: BorderRadius.vertical(
                    top: Radius.circular(24.r),
                  ),
                ),
                child: Row(
                  children: [
                    Container(
                      width: 32.w,
                      height: 32.w,
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Icon(
                        Icons.admin_panel_settings,
                        color: Colors.white,
                        size: 18.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '选择身份',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            '选择要配置权限的身份角色',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              // 角色列表
              Flexible(
                child: SingleChildScrollView(
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  child: Column(
                    children: _buildGroupedRoles(),
                  ),
                ),
              ),

              // 底部安全区域
              SizedBox(height: MediaQuery.of(context).padding.bottom + 16.h),
            ],
          ),
        );
      },
    );
  }

  /// 构建分组的角色列表
  List<Widget> _buildGroupedRoles() {
    // 过滤掉店长角色，分组角色：管理层和员工
    final filteredRoles = _availableRoles.where((role) {
      final level = role['level'] as int? ?? 3;
      final code = role['code'] as String? ?? '';
      return level != 1 && code != 'owner'; // 过滤掉店长
    }).toList();

    final managerRoles = filteredRoles.where((role) {
      final level = role['level'] as int? ?? 3;
      return level == 2; // level 2: 管理层
    }).toList();

    final staffRoles = filteredRoles.where((role) {
      final level = role['level'] as int? ?? 3;
      return level == 3; // level 3: 员工
    }).toList();

    List<Widget> widgets = [];

    // 管理层分组
    if (managerRoles.isNotEmpty) {
      widgets.add(_buildRoleGroupHeader(
          '管理层', Icons.admin_panel_settings, Colors.purple));
      widgets.addAll(
          managerRoles.map((role) => _buildRoleItem(role, isManager: true)));
      widgets.add(SizedBox(height: 16.h));
    }

    // 员工分组
    if (staffRoles.isNotEmpty) {
      widgets.add(_buildRoleGroupHeader('员工', Icons.person, Colors.blue));
      widgets.addAll(
          staffRoles.map((role) => _buildRoleItem(role, isManager: false)));
    }

    return widgets;
  }

  /// 构建角色分组标题
  Widget _buildRoleGroupHeader(String title, IconData icon, Color color) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 28.w,
            height: 28.w,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(
              icon,
              color: color,
              size: 16.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Text(
            title,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建单个角色项
  Widget _buildRoleItem(Map<String, dynamic> role, {required bool isManager}) {
    final roleCode = role['code'] as String;
    final roleName = role['name'] as String;
    final roleType = role['role_type'] as String? ?? 'custom';
    final isSelected = _selectedRole == roleCode;

    return Container(
      margin: EdgeInsets.symmetric(horizontal: 20.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: isSelected
            ? const Color(0xFFFF6B35).withOpacity(0.05)
            : Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[200]!,
          width: isSelected ? 2 : 1,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () {
            Navigator.pop(context);
            if (roleCode != _selectedRole) {
              _switchRole(roleCode);
              _loadPermissionsByRole(roleCode);
            }
          },
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Row(
              children: [
                // 选择状态指示
                Container(
                  width: 24.w,
                  height: 24.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isSelected
                        ? const Color(0xFFFF6B35)
                        : Colors.transparent,
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFFF6B35)
                          : Colors.grey[300]!,
                      width: 2,
                    ),
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          color: Colors.white,
                          size: 14.sp,
                        )
                      : null,
                ),

                SizedBox(width: 16.w),

                // 角色图标
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    color: isManager
                        ? Colors.purple.withOpacity(0.1)
                        : Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    isManager ? Icons.admin_panel_settings : Icons.person,
                    color: isManager ? Colors.purple : Colors.blue,
                    size: 20.sp,
                  ),
                ),

                SizedBox(width: 16.w),

                // 角色信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        roleName,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.w500,
                          color: isSelected
                              ? const Color(0xFFFF6B35)
                              : Colors.black87,
                        ),
                      ),
                      SizedBox(height: 6.h),
                      Row(
                        children: [
                          // 层级标签
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 3.h,
                            ),
                            decoration: BoxDecoration(
                              color: isManager
                                  ? Colors.purple.withOpacity(0.1)
                                  : Colors.blue.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            child: Text(
                              isManager ? '管理层' : '员工',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: isManager ? Colors.purple : Colors.blue,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),

                          SizedBox(width: 8.w),

                          // 系统/自定义标签
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 3.h,
                            ),
                            decoration: BoxDecoration(
                              color: roleType == 'system'
                                  ? Colors.green.withOpacity(0.1)
                                  : Colors.orange.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            child: Text(
                              roleType == 'system' ? '系统' : '自定义',
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: roleType == 'system'
                                    ? Colors.green[700]
                                    : Colors.orange[700],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建角色选择按钮
  Widget _buildRoleSelector() {
    // 查找当前选中角色的信息
    final currentRole = _availableRoles.firstWhere(
      (role) => role['code'] == _selectedRole,
      orElse: () => {'name': '未知身份', 'role_type': 'unknown'},
    );
    final roleName = currentRole['name'] as String;
    final roleType = currentRole['role_type'] as String? ?? 'custom';

    return GestureDetector(
      onTap: _showRoleSelectionBottomSheet,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: Colors.grey[200]!),
          color: Colors.grey[50],
        ),
        child: Row(
          children: [
            // 角色图标
            Container(
              width: 36.w,
              height: 36.w,
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35).withOpacity(0.1),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Icon(
                Icons.admin_panel_settings_outlined,
                color: const Color(0xFFFF6B35),
                size: 18.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    roleName,
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: 3.h),
                  Row(
                    children: [
                      // 角色类型标签
                      Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 6.w,
                          vertical: 2.h,
                        ),
                        decoration: BoxDecoration(
                          color: roleType == 'system'
                              ? Colors.blue.withOpacity(0.1)
                              : Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                        child: Text(
                          roleType == 'system' ? '系统' : '自定义',
                          style: TextStyle(
                            fontSize: 10.sp,
                            color: roleType == 'system'
                                ? Colors.blue[600]
                                : Colors.orange[600],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            Icon(
              Icons.keyboard_arrow_right,
              color: Colors.grey[400],
              size: 20.sp,
            ),
          ],
        ),
      ),
    );
  }

  /// 根据角色加载权限设置
  Future<void> _loadPermissionsByRole(String roleCode) async {
    try {
      print('📡 [权限设置] 加载角色 $roleCode 的权限设置...');
      final response = await _apiService.get(
        '${ApiConfig.permissionSettings}?target_role=$roleCode',
      );

      if (response.data['success']) {
        final data = response.data['data'];
        setState(() {
          _permissions = Map<String, dynamic>.from(
            data['current_permissions'] ?? {},
          );
          _isLoading = false; // 设置加载完成状态
        });
        print('✅ [权限设置] 角色 $roleCode 权限加载成功，共 ${_permissions.length} 项');
      } else {
        throw Exception(response.data['message'] ?? '加载权限失败');
      }
    } catch (e) {
      print('❌ 加载角色权限失败: $e');
      setState(() => _isLoading = false);
      _showErrorSnackbar('加载权限失败: $e');
    }
  }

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
        actions: [
          // 身份管理按钮 - 仅店长可见
          if (_canManage)
            IconButton(
              icon: Icon(
                Icons.admin_panel_settings,
                color: const Color(0xFFFF6B35),
                size: 22.w,
              ),
              onPressed: () {
                Get.toNamed('/role-management');
              },
              tooltip: '身份管理',
            ),
          SizedBox(width: 8.w),
        ],
      ),
      body: _isLoading
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(
                    color: const Color(0xFFFF6B35),
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    '加载权限设置中...',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            )
          : Column(
              children: [
                // 权限提示条
                if (!_canManage)
                  Container(
                    width: double.infinity,
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      border: Border(
                        bottom: BorderSide(
                          color: Colors.orange.shade200,
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.orange.shade700,
                          size: 16.w,
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          '当前为员工账号，仅可查看',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.orange.shade800,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                // 顶部说明卡片
                // Container(
                //   margin: EdgeInsets.all(16.w),
                //   padding: EdgeInsets.all(16.w),
                //   decoration: BoxDecoration(
                //     color: Colors.blue.shade50,
                //     borderRadius: BorderRadius.circular(12.r),
                //     border: Border.all(color: Colors.blue.shade200, width: 1),
                //   ),
                //   child: Row(
                //     children: [
                //       Container(
                //         width: 40.w,
                //         height: 40.w,
                //         decoration: BoxDecoration(
                //           color: Colors.blue.shade100,
                //           shape: BoxShape.circle,
                //         ),
                //         child: Icon(
                //           Icons.info_outline,
                //           color: Colors.blue.shade700,
                //           size: 20.w,
                //         ),
                //       ),
                //       // SizedBox(width: 12.w),
                //       // Expanded(
                //       //   child: Column(
                //       //     crossAxisAlignment: CrossAxisAlignment.start,
                //       //     children: [
                //       //       Text(
                //       //         _canManage
                //       //             ? '正在配置：${_selectedRole == 'staff' ? '员工' : '管理员'}权限'
                //       //             : '权限管理说明',
                //       //         style: TextStyle(
                //       //           fontSize: 14.sp,
                //       //           fontWeight: FontWeight.w600,
                //       //           color: Colors.blue.shade800,
                //       //         ),
                //       //       ),
                //       //       SizedBox(height: 4.h),
                //       //       Text(
                //       //         _canManage
                //       //             ? '您正在配置${_selectedRole == 'staff' ? '员工' : '管理员'}可以访问的功能模块'
                //       //             : '配置不同功能模块的开关状态，确保系统安全性',
                //       //         style: TextStyle(
                //       //           fontSize: 12.sp,
                //       //           color: Colors.blue.shade700,
                //       //         ),
                //       //       ),
                //       //     ],
                //       //   ),
                //       // ),

                //     ],
                //   ),
                // ),

                // 角色选择下拉框（仅店长可见）
                if (_canManage)
                  Container(
                    margin:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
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
                    child: Row(
                      children: [
                        Icon(
                          Icons.person_outline,
                          color: const Color(0xFFFF6B35),
                          size: 20.sp,
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          '选择身份3：',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: _buildRoleSelector(),
                        ),
                      ],
                    ),
                  ),

                // 权限列表
                Expanded(
                  child: _permissions.isEmpty
                      ? Center(
                          child: Text(
                            '暂无权限配置',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.symmetric(horizontal: 16.w),
                          itemCount: _permissions.keys.length,
                          itemBuilder: (context, index) {
                            final permissionKey =
                                _permissions.keys.elementAt(index);
                            final permissionData = _permissions[permissionKey];
                            return _buildPermissionCard(
                                permissionKey, permissionData);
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
                      onPressed: _canManage ? _savePermissions : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _canManage
                            ? const Color(0xFFFF6B35)
                            : Colors.grey.shade400,
                        foregroundColor: Colors.white,
                        minimumSize: Size(double.infinity, 48.h),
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
  Widget _buildPermissionCard(
      String permissionKey, Map<String, dynamic> permissionData) {
    // 从后端返回的数据中获取权限状态
    final isEnabled = permissionData['enabled'] ?? true;
    final hasAccess = permissionData['has_access'] ?? false;
    final permissionName = permissionData['name'] ?? permissionKey;

    // 获取显示配置
    final display = _permissionDisplay[permissionKey] ??
        {
          'icon': Icons.settings,
          'color': Colors.grey,
          'recommendPath': '未配置',
        };

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(12.r),
          onTap: _canManage
              ? () {
                  setState(() {
                    _permissions[permissionKey]['enabled'] = !isEnabled;
                  });
                }
              : null,
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                // 功能图标
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    color: (display['color'] as Color).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    display['icon'] as IconData,
                    color: display['color'] as Color,
                    size: 20.w,
                  ),
                ),
                SizedBox(width: 12.w),

                // 功能名称和详细信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            permissionName,
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          // if (!hasAccess) ...[
                          //   SizedBox(width: 6.w),
                          //   Container(
                          //     padding: EdgeInsets.symmetric(
                          //       horizontal: 6.w,
                          //       vertical: 2.h,
                          //     ),
                          //     decoration: BoxDecoration(
                          //       color: Colors.red.shade100,
                          //       borderRadius: BorderRadius.circular(4.r),
                          //     ),
                          //     child: Text(
                          //       '无权限',
                          //       style: TextStyle(
                          //         fontSize: 10.sp,
                          //         color: Colors.red.shade700,
                          //         fontWeight: FontWeight.w500,
                          //       ),
                          //     ),
                          //   ),
                          // ],
                        ],
                      ),
                      // SizedBox(height: 4.h),
                      // Text(
                      //   display['recommendPath'] as String,
                      //   style: TextStyle(
                      //     fontSize: 11.sp,
                      //     color: Colors.grey.shade600,
                      //   ),
                      // ),
                    ],
                  ),
                ),

                // 权限开关
                Transform.scale(
                  scale: 0.8,
                  child: Switch(
                    value: isEnabled,
                    onChanged: _canManage
                        ? (value) {
                            setState(() {
                              _permissions[permissionKey]['enabled'] = value;
                            });
                          }
                        : null,
                    activeColor: const Color(0xFFFF6B35),
                    inactiveThumbColor: _canManage
                        ? Colors.grey.shade400
                        : Colors.grey.shade300,
                    inactiveTrackColor: _canManage
                        ? Colors.grey.shade300
                        : Colors.grey.shade200,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

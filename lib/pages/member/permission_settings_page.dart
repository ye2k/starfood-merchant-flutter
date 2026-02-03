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
  };

  @override
  void initState() {
    super.initState();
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
        await Future.wait([
          _loadAvailableRoles(),
          _loadPermissionSettings(),
        ]);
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

  /// 构建角色下拉选择器
  Widget _buildRoleDropdown() {
    return DropdownButtonFormField<String>(
      value: _selectedRole,
      decoration: InputDecoration(
        border: InputBorder.none,
        contentPadding: EdgeInsets.zero,
      ),
      style: TextStyle(
        fontSize: 14.sp,
        color: Colors.black87,
        fontWeight: FontWeight.w500,
      ),
      icon: Icon(
        Icons.keyboard_arrow_down,
        color: const Color(0xFFFF6B35),
        size: 20.sp,
      ),
      items: _availableRoles.map<DropdownMenuItem<String>>((role) {
        final roleCode = role['code'] as String;
        final roleName = role['name'] as String;
        final roleType = role['role_type'] as String? ?? 'custom';

        return DropdownMenuItem<String>(
          value: roleCode,
          child: Row(
            children: [
              Icon(
                roleType == 'system' ? Icons.verified : Icons.star_outline,
                size: 16.sp,
                color: roleType == 'system' ? Colors.blue : Colors.orange,
              ),
              SizedBox(width: 8.w),
              Flexible(
                child: Text(
                  roleName,
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
        );
      }).toList(),
      onChanged: (String? newValue) {
        if (newValue != null) {
          _switchRole(newValue);
          _loadPermissionsByRole(newValue);
        }
      },
      selectedItemBuilder: (BuildContext context) {
        return _availableRoles.map<Widget>((role) {
          final roleName = role['name'] as String;
          return Text(
            roleName,
            style: TextStyle(
              fontSize: 14.sp,
              color: const Color(0xFFFF6B35),
              fontWeight: FontWeight.w600,
            ),
            overflow: TextOverflow.ellipsis,
          );
        }).toList();
      },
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
        });
        print('✅ [权限设置] 角色 $roleCode 权限加载成功，共 ${_permissions.length} 项');
      } else {
        throw Exception(response.data['message'] ?? '加载权限失败');
      }
    } catch (e) {
      print('❌ 加载角色权限失败: $e');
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
                          '选择身份：',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w500,
                            color: Colors.grey.shade700,
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: _buildRoleDropdown(),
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

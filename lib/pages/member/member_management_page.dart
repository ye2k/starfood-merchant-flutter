import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../utils/permission_helper.dart';
import '../../services/member_service.dart';
import '../../services/role_service.dart';
import '../../services/department_service.dart';

/// 成员管理页面
/// 根据用户角色显示不同的管理功能
class MemberManagementPage extends StatefulWidget {
  const MemberManagementPage({Key? key}) : super(key: key);

  @override
  State<MemberManagementPage> createState() => _MemberManagementPageState();
}

class _MemberManagementPageState extends State<MemberManagementPage> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _members = [];
  List<Map<String, dynamic>> _availableRoles = [];

  @override
  void initState() {
    super.initState();
    _loadMembers();
    _loadRoles();
  }

  /// 加载成员列表
  Future<void> _loadMembers() async {
    setState(() {
      _isLoading = true;
    });

    try {
      print('🔍 [成员管理页面] 开始加载成员列表');
      final result = await MemberService.getMembers();

      if (result['success'] == true) {
        final data = result['data'];
        final memberList = data['members'] as List;

        setState(() {
          _members = memberList
              .map((member) => {
                    'id': member['id'],
                    'user_id': member['user_id'],
                    'name': member['name'] ?? '未知',
                    'phone': member['phone'] ?? '',
                    'role': member['role'] ?? 'staff',
                    'role_display': member['role_display'] ?? '员工',
                    'avatar': member['avatar'],
                    'created_at': member['assigned_at'] ?? '',
                    'level': member['level'] ?? 3,
                    'is_active': member['is_active'] ?? true,
                    'department_name': member['department_name'],
                    'department_id': member['department_id'],
                    'manageable_departments':
                        member['manageable_departments'] ?? [],
                    'manageable_department_ids':
                        member['manageable_department_ids'] ?? [],
                  })
              .toList();
        });

        // 添加调试信息
        print('🔍 [成员数据] 已加载成员:');
        for (var member in _members) {
          print(
              '  - ${member['name']}: role=${member['role']}, level=${member['level']}');
        }

        print('✅ [成员管理页面] 成功加载 ${_members.length} 个成员');
      } else {
        print('❌ [成员管理页面] 加载失败: ${result['message']}');
        Fluttertoast.showToast(msg: result['message'] ?? '加载成员失败');

        // 如果是权限问题，显示空列表
        if (result['code'] == 403) {
          setState(() {
            _members = [];
          });
        }
      }
    } catch (e) {
      print('❌ [成员管理页面] 加载成员异常: $e');
      Fluttertoast.showToast(msg: '网络错误，请重试');
      setState(() {
        _members = [];
      });
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 加载角色列表
  Future<void> _loadRoles() async {
    try {
      print('🔍 [成员管理页面] 开始加载角色列表');
      final result = await RoleService.getRoles();

      if (result['success'] == true) {
        final roles = result['data'] as List<Map<String, dynamic>>;

        setState(() {
          _availableRoles = roles
              .map((role) => {
                    'value': role['code'] as String,
                    'label': role['name'] as String,
                    'description': (role['description'] as String?) ?? '',
                    'role_type': role['role_type'] as String,
                    'level': role['level'] as int? ?? 3, // 添加level字段
                  })
              .toList();
        });

        print('✅ [成员管理页面] 成功加载 ${_availableRoles.length} 个角色');
        // 添加调试信息
        print('🔍 [角色数据] 已加载角色:');
        for (var role in _availableRoles) {
          print(
              '  - ${role['label']}: code=${role['value']}, level=${role['level']}');
        }
      } else {
        print('❌ [成员管理页面] 加载角色失败: ${result['message']}');
        // 使用默认角色作为后备
        setState(() {
          _availableRoles = [
            {
              'value': 'staff',
              'label': '员工',
              'description': '普通员工',
              'role_type': 'system',
              'level': 3,
            }
          ];
        });
      }
    } catch (e) {
      print('❌ [成员管理页面] 加载角色异常: $e');
      setState(() {
        _availableRoles = [
          {
            'value': 'staff',
            'label': '员工',
            'description': '基础操作',
            'role_type': 'system',
            'level': 3,
          },
        ];
      });
    }
  }

  /// 打开权限设置页面
  void _openPermissionSettings() {
    if (!PermissionHelper.isOwner()) {
      Fluttertoast.showToast(msg: '只有店长可以访问权限设置');
      return;
    }
    Get.toNamed('/permissionSettings');
  }

  /// 打开身份管理页面
  void _openRoleManagement() {
    if (!PermissionHelper.isOwner() && !PermissionHelper.canAddStaff()) {
      Fluttertoast.showToast(msg: '您没有权限访问身份管理');
      return;
    }
    Get.toNamed('/role-management');
  }

  /// 显示添加成员底部弹窗
  void _showAddMemberBottomSheet() {
    final capabilities = PermissionHelper.getMemberManagementCapabilities();
    if (!PermissionHelper.isOwner() && capabilities['can_add_staff'] != true) {
      Fluttertoast.showToast(msg: '您没有添加成员的权限');
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.75,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(20.r),
            ),
          ),
          child: _AddMemberFormWidget(
            onAddMember: _handleAddMember,
            availableRoles: _availableRoles,
          ),
        );
      },
    );
  }

  /// 处理添加成员
  void _handleAddMember(String name, String phone, String role) async {
    print('🔍 添加成员: 姓名=$name, 手机号=$phone, 角色=$role');

    try {
      // 使用统一的添加成员API
      final result = await MemberService.addMember(
        name: name,
        phone: phone,
        role: role,
      );
      if (result['success'] == true) {
        Fluttertoast.showToast(msg: '添加成员成功');
        _loadMembers(); // 重新加载列表
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '添加失败');
      }
    } catch (e) {
      print('❌ 添加成员异常: $e');
      Fluttertoast.showToast(msg: '网络错误，请重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('成员管理1'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          Column(
            children: [
              // 顶部管理按钮区域
              _buildTopButtons(),

              // 成员列表
              Expanded(
                child: Padding(
                  padding: EdgeInsets.only(bottom: 80.h), // 留出底部按钮空间
                  child: _isLoading
                      ? const Center(child: CircularProgressIndicator())
                      : _buildMemberList(),
                ),
              ),
            ],
          ),

          // 底部添加成员按钮
          _buildBottomAddButton(),
        ],
      ),
    );
  }

  /// 打开部门管理页面
  void _openDepartmentManagement() {
    if (!PermissionHelper.isOwner()) {
      Fluttertoast.showToast(msg: '只有店长可以访问部门管理');
      return;
    }
    Get.toNamed('/department-management');
  }

  /// 构建顶部管理按钮区域
  Widget _buildTopButtons() {
    final capabilities = PermissionHelper.getMemberManagementCapabilities();

    // 如果没有任何权限，不显示顶部按钮
    if (!PermissionHelper.isOwner() && capabilities['can_add_staff'] != true) {
      return SizedBox.shrink();
    }

    return Container(
      margin: EdgeInsets.all(16.w),
      child: Column(
        children: [
          // 第一行按钮
          Row(
            children: [
              // 身份管理按钮（只有level 1店长才显示）
              if (PermissionHelper.getUserLevel() == 1)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _openRoleManagement,
                    icon: const Icon(Icons.admin_panel_settings, size: 18),
                    label: const Text('身份管理'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),

              SizedBox(width: 12.w),

              // 权限设置按钮（仅店长可见）
              if (PermissionHelper.isOwner())
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _openPermissionSettings,
                    icon: const Icon(Icons.settings_outlined, size: 18),
                    label: const Text('权限设置'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 14.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      elevation: 0,
                    ),
                  ),
                ),
            ],
          ),

          // 第二行按钮 - 部门管理（仅店长可见）
          if (PermissionHelper.isOwner()) ...[
            SizedBox(height: 12.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _openDepartmentManagement,
                icon: const Icon(Icons.group_work_outlined, size: 18),
                label: const Text('部门管理'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  elevation: 0,
                ),
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建底部添加成员按钮
  Widget _buildBottomAddButton() {
    print('🔍 [成员管理页面] 检查添加成员按钮显示权限');
    print('🔍 [成员管理页面] 当前用户权限状态:');
    print('  - PermissionHelper.isOwner(): ${PermissionHelper.isOwner()}');
    print(
        '  - PermissionHelper.getCurrentRole(): ${PermissionHelper.getCurrentRole()}');
    print(
        '  - PermissionHelper.getSpecificRole(): ${PermissionHelper.getSpecificRole()}');
    print(
        '  - PermissionHelper.getUserLevel(): ${PermissionHelper.getUserLevel()}');

    final capabilities = PermissionHelper.getMemberManagementCapabilities();
    print('🔍 [成员管理页面] 成员管理权限能力:');
    capabilities.forEach((key, value) {
      print('  - $key: $value');
    });

    // 检查添加权限
    final canShow =
        PermissionHelper.isOwner() || capabilities['can_add_staff'] == true;
    print('🔍 [成员管理页面] 最终按钮显示决策: $canShow');

    if (!canShow) {
      print('🔍 [成员管理页面] 添加成员按钮不显示，返回空组件');
      return SizedBox.shrink();
    }

    return Positioned(
      left: 16.w,
      right: 16.w,
      bottom: 20.h + MediaQuery.of(context).padding.bottom,
      child: Container(
        decoration: BoxDecoration(
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF6B35).withOpacity(0.3),
              blurRadius: 12,
              offset: const Offset(0, 4),
            ),
          ],
        ),
        child: ElevatedButton.icon(
          onPressed: _showAddMemberBottomSheet,
          icon: const Icon(Icons.add, size: 20),
          label: Text(
            '添加成员',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF6B35),
            foregroundColor: Colors.white,
            padding: EdgeInsets.symmetric(
              vertical: 16.h,
              horizontal: 24.w,
            ),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(25.r),
            ),
            elevation: 0,
            minimumSize: Size(double.infinity, 50.h),
          ),
        ),
      ),
    );
  }

  /// 构建成员列表
  Widget _buildMemberList() {
    if (_members.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.group_off,
              size: 64.sp,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16.h),
            Text(
              '暂无成员',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      itemCount: _members.length,
      itemBuilder: (context, index) {
        return _buildMemberItem(_members[index]);
      },
    );
  }

  /// 构建成员项
  Widget _buildMemberItem(Map<String, dynamic> member) {
    final memberRole = member['role'] as String? ?? 'staff';
    final isActive = member['is_active'] as bool? ?? true;

    return Opacity(
      opacity: isActive ? 1.0 : 0.6,
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        decoration: BoxDecoration(
          color: isActive ? Colors.white : Colors.grey[100],
          borderRadius: BorderRadius.circular(12),
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.1),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: ListTile(
          contentPadding: EdgeInsets.all(16.w),
          leading: Stack(
            children: [
              CircleAvatar(
                backgroundColor:
                    isActive ? _getRoleColor(memberRole) : Colors.grey,
                child: Text(
                  member['name']?.substring(0, 1) ?? '?',
                  style: const TextStyle(color: Colors.white),
                ),
              ),
              if (!isActive)
                Positioned(
                  right: 0,
                  bottom: 0,
                  child: Container(
                    padding: EdgeInsets.all(2.r),
                    decoration: BoxDecoration(
                      color: Colors.red,
                      shape: BoxShape.circle,
                      border: Border.all(color: Colors.white, width: 1.5),
                    ),
                    child: Icon(Icons.block, color: Colors.white, size: 10.sp),
                  ),
                ),
            ],
          ),
          title: Row(
            children: [
              Flexible(
                child: Text(
                  member['name'] ?? '未知',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                    color: isActive ? Colors.black87 : Colors.grey[600],
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              if (!isActive) ...[
                SizedBox(width: 6.w),
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  child: Text(
                    '已停用',
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: Colors.red,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ],
          ),
          subtitle: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(height: 4.h),
              Text(member['phone'] ?? ''),
              SizedBox(height: 6.h),
              Wrap(
                spacing: 6.w,
                runSpacing: 4.h,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  // 角色名称
                  Text(
                    member['role_display'] ?? '',
                    style: TextStyle(
                      color: _getRoleColor(memberRole),
                      fontWeight: FontWeight.w500,
                      fontSize: 13.sp,
                    ),
                  ),
                  // 管理层/员工标签（店长不显示标签）
                  if (_shouldShowLabel(memberRole))
                    Container(
                      padding: EdgeInsets.symmetric(
                        horizontal: 6.w,
                        vertical: 2.h,
                      ),
                      decoration: BoxDecoration(
                        color: _isManagerRole(memberRole)
                            ? Colors.purple.withOpacity(0.1)
                            : Colors.blue.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      child: Text(
                        _isManagerRole(memberRole) ? '管理层' : '员工',
                        style: TextStyle(
                          fontSize: 10.sp,
                          color: _isManagerRole(memberRole)
                              ? Colors.purple[600]
                              : Colors.blue[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  // 部门标签（内联显示）
                  ..._buildInlineDepartmentTags(member),
                ],
              ),
            ],
          ),
          trailing: IconButton(
            onPressed: () => _showMemberActionSheet(member),
            icon: Icon(
              Icons.more_horiz,
              color: Colors.grey[600],
              size: 20.sp,
            ),
          ),
        ),
      ),
    );
  }

  /// 构建部门标签
  Widget _buildDepartmentTags(Map<String, dynamic> member) {
    final level = member['level'] as int? ?? 3;
    final memberRole = member['role'] as String? ?? 'staff';

    // 店长不显示部门标签
    if (memberRole == 'owner' || memberRole == 'own' || level == 1) {
      return const SizedBox.shrink();
    }

    List<Widget> tags = [];

    if (level == 2) {
      // 管理员：显示可管理部门
      final manageableDepts =
          member['manageable_departments'] as List<dynamic>? ?? [];
      if (manageableDepts.isNotEmpty) {
        tags.add(
          Text(
            '管理: ',
            style: TextStyle(fontSize: 11.sp, color: Colors.grey[600]),
          ),
        );
        for (var dept in manageableDepts) {
          tags.add(
            Container(
              margin: EdgeInsets.only(right: 4.w),
              padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(4.r),
                border: Border.all(
                    color: Colors.green.withOpacity(0.3), width: 0.5),
              ),
              child: Text(
                dept['name'] ?? '',
                style: TextStyle(
                  fontSize: 10.sp,
                  color: Colors.green[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
          );
        }
      }
    } else {
      // 员工：显示归属部门
      final deptName = member['department_name'] as String?;
      if (deptName != null && deptName.isNotEmpty) {
        tags.add(
          Text(
            '部门: ',
            style: TextStyle(fontSize: 11.sp, color: Colors.grey[600]),
          ),
        );
        tags.add(
          Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(4.r),
              border:
                  Border.all(color: Colors.orange.withOpacity(0.3), width: 0.5),
            ),
            child: Text(
              deptName,
              style: TextStyle(
                fontSize: 10.sp,
                color: Colors.orange[700],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      }
    }

    if (tags.isEmpty) {
      return const SizedBox.shrink();
    }

    return Padding(
      padding: EdgeInsets.only(top: 6.h),
      child: Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        children: tags,
      ),
    );
  }

  /// 构建内联部门标签（返回列表用于展开到Wrap中）
  List<Widget> _buildInlineDepartmentTags(Map<String, dynamic> member) {
    final level = member['level'] as int? ?? 3;
    final memberRole = member['role'] as String? ?? 'staff';
    final memberName = member['name'] ?? 'unknown';

    print('🏷️ [部门标签] 成员: $memberName, level: $level, role: $memberRole');
    print(
        '🏷️ [部门标签] manageable_departments: ${member['manageable_departments']}');
    print('🏷️ [部门标签] department_name: ${member['department_name']}');

    // 店长不显示部门标签
    if (memberRole == 'owner' || memberRole == 'own' || level == 1) {
      print('🏷️ [部门标签] 店长不显示标签');
      return [];
    }

    List<Widget> tags = [];

    if (level == 2) {
      // 管理员：显示可管理部门
      final manageableDepts =
          member['manageable_departments'] as List<dynamic>? ?? [];
      print('🏷️ [部门标签] 管理员可管理部门数量: ${manageableDepts.length}');
      for (var dept in manageableDepts) {
        tags.add(
          Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: Colors.green.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              dept['name'] ?? '',
              style: TextStyle(
                fontSize: 10.sp,
                color: Colors.green[700],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      }
    } else {
      // 员工：显示归属部门
      final deptName = member['department_name'] as String?;
      print('🏷️ [部门标签] 员工归属部门: $deptName');
      if (deptName != null && deptName.isNotEmpty) {
        tags.add(
          Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: Colors.orange.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              deptName,
              style: TextStyle(
                fontSize: 10.sp,
                color: Colors.orange[700],
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        );
      }
    }

    print('🏷️ [部门标签] 生成标签数量: ${tags.length}');
    return tags;
  }

  /// 检查是否可以管理指定成员
  bool _canManageMember(Map<String, dynamic> member) {
    final currentUserLevel = PermissionHelper.getUserLevel();
    final isCurrentUser = PermissionHelper.isCurrentUser(member);

    // 可以管理自己
    if (isCurrentUser) {
      return true;
    }

    // 获取目标成员的级别
    Map<String, dynamic>? memberRoleData;
    try {
      memberRoleData = _availableRoles.firstWhere(
        (role) => role['value'] == (member['role'] ?? 'staff'),
      );
    } catch (e) {
      // 如果找不到角色，默认为员工级别
      memberRoleData = {'level': 3};
    }
    final targetLevel = memberRoleData['level'] as int? ?? 3;

    print('🔍 [权限检查] 当前用户级别: $currentUserLevel, 目标成员级别: $targetLevel');

    // 只能管理比自己级别低的成员
    // Level 1 (店长) > Level 2 (管理员) > Level 3 (员工)
    return currentUserLevel < targetLevel;
  }

  /// 获取成员的角色级别
  int _getMemberLevel(Map<String, dynamic> member) {
    // 优先使用返回的level字段
    if (member['level'] != null) {
      return member['level'] as int;
    }
    // 否则从角色列表中查找
    try {
      final roleData = _availableRoles.firstWhere(
        (role) => role['value'] == (member['role'] ?? 'staff'),
      );
      return roleData['level'] as int? ?? 3;
    } catch (e) {
      return 3; // 默认员工级别
    }
  }

  /// 显示部门设置对话框
  void _showDepartmentSettingsDialog(Map<String, dynamic> member) async {
    final memberLevel = _getMemberLevel(member);
    final isManager = memberLevel == 2; // 管理员

    // 获取部门列表
    final response = await DepartmentService.getDepartments();
    if (response['success'] != true) {
      Fluttertoast.showToast(msg: response['message'] ?? '获取部门列表失败');
      return;
    }

    final departmentsData = response['data']?['departments'] as List<dynamic>?;
    if (departmentsData == null || departmentsData.isEmpty) {
      Fluttertoast.showToast(msg: '暂无部门，请先在部门管理中创建部门');
      return;
    }

    final departments =
        departmentsData.map((e) => e as Map<String, dynamic>).toList();

    if (isManager) {
      // 管理员：多选可管理的部门
      _showManageableDepartmentsDialog(member, departments);
    } else {
      // 员工：单选归属部门
      _showBelongDepartmentDialog(member, departments);
    }
  }

  /// 显示管理员可管理部门设置对话框（多选）
  void _showManageableDepartmentsDialog(
    Map<String, dynamic> member,
    List<Map<String, dynamic>> departments,
  ) {
    // 获取当前已选的可管理部门ID列表
    List<int> selectedDeptIds = [];
    if (member['manageable_department_ids'] != null) {
      selectedDeptIds = List<int>.from(member['manageable_department_ids']);
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.7,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 顶部拖动条
                  Container(
                    margin: EdgeInsets.only(top: 12.h, bottom: 8.h),
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  // 标题区域
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(10.r),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Icon(Icons.admin_panel_settings_rounded,
                              color: Colors.green[700], size: 24.sp),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '管理部门设置1',
                                style: TextStyle(
                                    fontSize: 18.sp,
                                    fontWeight: FontWeight.w700),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                '为 ${member['name']} 分配可管理的部门',
                                style: TextStyle(
                                    fontSize: 13.sp, color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),
                        // 已选数量
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 10.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Text(
                            '已选 ${selectedDeptIds.length}',
                            style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.green[700],
                                fontWeight: FontWeight.w600),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.grey[200]),
                  // 部门列表
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      itemCount: departments.length,
                      separatorBuilder: (_, __) => Divider(
                          height: 1, indent: 56.w, color: Colors.grey[100]),
                      itemBuilder: (context, index) {
                        final dept = departments[index];
                        final deptId = dept['id'] as int;
                        final isSelected = selectedDeptIds.contains(deptId);

                        return InkWell(
                          onTap: () {
                            setDialogState(() {
                              if (isSelected) {
                                selectedDeptIds.remove(deptId);
                              } else {
                                selectedDeptIds.add(deptId);
                              }
                            });
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 20.w, vertical: 14.h),
                            color: isSelected
                                ? Colors.green.withOpacity(0.05)
                                : null,
                            child: Row(
                              children: [
                                Container(
                                  width: 36.w,
                                  height: 36.h,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.green.withOpacity(0.15)
                                        : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(10.r),
                                  ),
                                  child: Icon(
                                    Icons.business_rounded,
                                    color: isSelected
                                        ? Colors.green[700]
                                        : Colors.grey[500],
                                    size: 18.sp,
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        dept['name'] ?? '',
                                        style: TextStyle(
                                          fontSize: 15.sp,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: Colors.black87,
                                        ),
                                      ),
                                      SizedBox(height: 2.h),
                                      Text(
                                        '${dept['member_count'] ?? 0} 名成员',
                                        style: TextStyle(
                                            fontSize: 12.sp,
                                            color: Colors.grey[500]),
                                      ),
                                    ],
                                  ),
                                ),
                                // 复选框
                                Container(
                                  width: 24.w,
                                  height: 24.h,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? Colors.green
                                        : Colors.transparent,
                                    borderRadius: BorderRadius.circular(6.r),
                                    border: Border.all(
                                      color: isSelected
                                          ? Colors.green
                                          : Colors.grey[400]!,
                                      width: 2,
                                    ),
                                  ),
                                  child: isSelected
                                      ? Icon(Icons.check,
                                          color: Colors.white, size: 16.sp)
                                      : null,
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // 底部按钮
                  Container(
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
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                side: BorderSide(color: Colors.grey[300]!),
                              ),
                              child: Text('取消',
                                  style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 15.sp)),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () async {
                                Navigator.pop(context);
                                await _updateManageableDepartments(
                                    member, selectedDeptIds);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.green,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              child: Text('确认设置',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// 显示员工归属部门设置对话框（单选）
  void _showBelongDepartmentDialog(
    Map<String, dynamic> member,
    List<Map<String, dynamic>> departments,
  ) {
    int? currentDeptId = member['department_id'] as int?;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return Container(
              constraints: BoxConstraints(
                maxHeight: MediaQuery.of(context).size.height * 0.6,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 顶部拖动条
                  Container(
                    margin: EdgeInsets.only(top: 12.h, bottom: 8.h),
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),
                  // 标题
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(10.r),
                          decoration: BoxDecoration(
                            color: Colors.orange.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Icon(Icons.apartment_rounded,
                              color: Colors.orange[700], size: 24.sp),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '归属部门设置',
                                style: TextStyle(
                                    fontSize: 18.sp,
                                    fontWeight: FontWeight.w700),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                '为 ${member['name']} 设置所属部门',
                                style: TextStyle(
                                    fontSize: 13.sp, color: Colors.grey[600]),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.grey[200]),
                  // 部门列表
                  Flexible(
                    child: ListView.separated(
                      shrinkWrap: true,
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      itemCount: departments.length + 1,
                      separatorBuilder: (_, __) => Divider(
                          height: 1, indent: 56.w, color: Colors.grey[100]),
                      itemBuilder: (context, index) {
                        final isNoDept = index == 0;
                        final dept = isNoDept ? null : departments[index - 1];
                        final deptId = isNoDept ? null : dept!['id'] as int;
                        final isSelected = currentDeptId == deptId;

                        return InkWell(
                          onTap: () {
                            setDialogState(() => currentDeptId = deptId);
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 20.w, vertical: 14.h),
                            color: isSelected
                                ? Colors.orange.withOpacity(0.05)
                                : null,
                            child: Row(
                              children: [
                                Container(
                                  width: 36.w,
                                  height: 36.h,
                                  decoration: BoxDecoration(
                                    color: isNoDept
                                        ? Colors.grey[200]
                                        : Colors.orange.withOpacity(0.15),
                                    borderRadius: BorderRadius.circular(10.r),
                                  ),
                                  child: Icon(
                                    isNoDept
                                        ? Icons.block
                                        : Icons.business_rounded,
                                    color: isNoDept
                                        ? Colors.grey[500]
                                        : Colors.orange[700],
                                    size: 18.sp,
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        isNoDept
                                            ? '暂不设置部门'
                                            : (dept!['name'] ?? ''),
                                        style: TextStyle(
                                          fontSize: 15.sp,
                                          fontWeight: isSelected
                                              ? FontWeight.w600
                                              : FontWeight.w500,
                                          color: isNoDept
                                              ? Colors.grey[600]
                                              : Colors.black87,
                                        ),
                                      ),
                                      if (!isNoDept) ...[
                                        SizedBox(height: 2.h),
                                        Text(
                                          '${dept!['member_count'] ?? 0} 名成员',
                                          style: TextStyle(
                                              fontSize: 12.sp,
                                              color: Colors.grey[500]),
                                        ),
                                      ],
                                    ],
                                  ),
                                ),
                                if (isSelected)
                                  Container(
                                    padding: EdgeInsets.all(4.r),
                                    decoration: BoxDecoration(
                                      color: Colors.orange,
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(Icons.check,
                                        color: Colors.white, size: 14.sp),
                                  ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                  // 底部按钮
                  Container(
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
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                side: BorderSide(color: Colors.grey[300]!),
                              ),
                              child: Text('取消',
                                  style: TextStyle(
                                      color: Colors.grey[600],
                                      fontSize: 15.sp)),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            flex: 2,
                            child: ElevatedButton(
                              onPressed: () async {
                                Navigator.pop(context);
                                await _updateMemberDepartment(
                                    member, currentDeptId);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: Colors.orange,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                elevation: 0,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              child: Text('确认设置',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontSize: 15.sp,
                                      fontWeight: FontWeight.w600)),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    );
  }

  /// 更新管理员可管理的部门
  Future<void> _updateManageableDepartments(
    Map<String, dynamic> member,
    List<int> departmentIds,
  ) async {
    final memberId = member['id'] as int?;
    if (memberId == null) {
      Fluttertoast.showToast(msg: '成员ID无效');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await MemberService.updateMemberDepartment(
        memberId: memberId,
        departmentIds: departmentIds,
      );

      if (result['success'] == true) {
        Fluttertoast.showToast(msg: '可管理部门设置成功');
        _loadMembers(); // 刷新列表
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '设置失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '网络错误: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  /// 更新员工归属部门
  Future<void> _updateMemberDepartment(
    Map<String, dynamic> member,
    int? departmentId,
  ) async {
    final memberId = member['id'] as int?;
    if (memberId == null) {
      Fluttertoast.showToast(msg: '成员ID无效');
      return;
    }

    setState(() => _isLoading = true);

    try {
      final result = await MemberService.updateMemberDepartment(
        memberId: memberId,
        departmentId: departmentId,
      );

      if (result['success'] == true) {
        Fluttertoast.showToast(msg: '归属部门设置成功');
        _loadMembers(); // 刷新列表
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '设置失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '网络错误: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  /// 显示成员操作底部弹窗
  void _showMemberActionSheet(Map<String, dynamic> member) {
    final memberRole = member['role'] as String? ?? 'staff';
    final isOwner = memberRole == 'owner' || memberRole == 'own';
    final isCurrentUser = PermissionHelper.isCurrentUser(member);
    final canManage = _canManageMember(member);

    print(
        '🔍 [成员操作] 成员: ${member['name']}, 是否当前用户: $isCurrentUser, 是否可管理: $canManage');

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (BuildContext context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.8,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.1),
                blurRadius: 20,
                offset: const Offset(0, -5),
              ),
            ],
          ),
          child: SafeArea(
            child: SingleChildScrollView(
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

                  // 成员信息头部
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
                    child: Row(
                      children: [
                        CircleAvatar(
                          backgroundColor: _getRoleColor(memberRole),
                          radius: 24.r,
                          child: Text(
                            (member['name'] as String?)?.substring(0, 1) ?? '?',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                member['name'] ?? '未知',
                                style: TextStyle(
                                  fontSize: 18.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                member['role_display'] ?? '',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: _getRoleColor(memberRole),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 分隔线
                  Container(
                    height: 1,
                    color: Colors.grey[100],
                    margin: EdgeInsets.symmetric(horizontal: 24.w),
                  ),

                  SizedBox(height: 8.h),

                  if (isOwner) ...[
                    // 店长选项
                    _buildModernActionItem(
                      icon: Icons.lock_rounded,
                      iconColor: Colors.amber[600]!,
                      iconBgColor: Colors.amber[50]!,
                      title: '店长身份',
                      subtitle: '不可修改',
                      onTap: null,
                      isDisabled: true,
                    ),
                    _buildModernActionItem(
                      icon: Icons.visibility_outlined,
                      iconColor: Colors.blue[600]!,
                      iconBgColor: Colors.blue[50]!,
                      title: '查看成员信息',
                      subtitle: '查看详细信息',
                      onTap: () {
                        Navigator.pop(context);
                        _showMemberInfoDialog(member, isReadOnly: true);
                      },
                    ),
                  ] else ...[
                    // 编辑选项 - 根据权限显示
                    if (canManage || isCurrentUser)
                      _buildModernActionItem(
                        icon: Icons.edit_outlined,
                        iconColor: const Color(0xFFFF6B35),
                        iconBgColor: const Color(0xFFFF6B35).withOpacity(0.1),
                        title: isCurrentUser ? '编辑我的信息' : '编辑成员',
                        subtitle: isCurrentUser ? '修改我的姓名' : '修改身份、姓名、手机号',
                        onTap: () {
                          Navigator.pop(context);
                          _showEditMemberDialog(member,
                              isCurrentUser: isCurrentUser);
                        },
                      )
                    else
                      _buildModernActionItem(
                        icon: Icons.block,
                        iconColor: Colors.grey[400]!,
                        iconBgColor: Colors.grey[100]!,
                        title: '无法编辑该成员',
                        subtitle: '没有编辑同级成员的权限',
                        onTap: null,
                        isDisabled: true,
                      ),

                    // 部门设置选项 - 仅店长可操作
                    if (canManage && PermissionHelper.isOwner()) ...[
                      _buildModernActionItem(
                        icon: Icons.group_work_outlined,
                        iconColor: Colors.green[600]!,
                        iconBgColor: Colors.green[50]!,
                        title:
                            _getMemberLevel(member) == 2 ? '管理部门设置2' : '归属部门设置',
                        subtitle: _getMemberLevel(member) == 2
                            ? '设置该管理员可管理的部门'
                            : '设置该员工所属的部门',
                        onTap: () {
                          Navigator.pop(context);
                          _showDepartmentSettingsDialog(member);
                        },
                      ),
                    ],

                    // 停用/启用选项 - 管理员和店长都可以操作（对下级）
                    if (!isCurrentUser && canManage) ...[
                      _buildModernActionItem(
                        icon: (member['is_active'] == true)
                            ? Icons.pause_circle_outline
                            : Icons.play_circle_outline,
                        iconColor: (member['is_active'] == true)
                            ? Colors.orange[600]!
                            : Colors.green[600]!,
                        iconBgColor: (member['is_active'] == true)
                            ? Colors.orange[50]!
                            : Colors.green[50]!,
                        title: (member['is_active'] == true) ? '停用成员' : '启用成员',
                        subtitle: (member['is_active'] == true)
                            ? '暂停该成员的访问权限'
                            : '恢复该成员的访问权限',
                        onTap: () {
                          Navigator.pop(context);
                          _showToggleStatusConfirm(member);
                        },
                      ),
                    ],

                    // 移除选项 - 仅店长可以移除
                    if (!isCurrentUser &&
                        canManage &&
                        PermissionHelper.isOwner())
                      _buildModernActionItem(
                        icon: Icons.delete_outline,
                        iconColor: Colors.red[600]!,
                        iconBgColor: Colors.red[50]!,
                        title: '移除成员',
                        subtitle: '永久从店铺中移除该成员',
                        onTap: () {
                          Navigator.pop(context);
                          _showRemoveMemberConfirm(member);
                        },
                      )
                    else if (isCurrentUser)
                      _buildModernActionItem(
                        icon: Icons.block,
                        iconColor: Colors.grey[400]!,
                        iconBgColor: Colors.grey[100]!,
                        title: '无法操作自己',
                        subtitle: '不能停用或删除自己的账号',
                        onTap: null,
                        isDisabled: true,
                      )
                    else if (!canManage)
                      _buildModernActionItem(
                        icon: Icons.block,
                        iconColor: Colors.grey[400]!,
                        iconBgColor: Colors.grey[100]!,
                        title: '无法操作该成员',
                        subtitle: '没有操作同级成员的权限',
                        onTap: null,
                        isDisabled: true,
                      ),
                  ],

                  SizedBox(height: 16.h),

                  // 取消按钮
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
                    child: Container(
                      width: double.infinity,
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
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
                  SizedBox(height: 8.h),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// 构建现代化操作项
  Widget _buildModernActionItem({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String subtitle,
    VoidCallback? onTap,
    bool isDisabled = false,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 24.w, vertical: 4.h),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isDisabled ? null : onTap,
          borderRadius: BorderRadius.circular(16.r),
          child: Container(
            padding: EdgeInsets.all(20.w),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(16.r),
              color: isDisabled ? Colors.grey[50] : Colors.white,
            ),
            child: Row(
              children: [
                Container(
                  width: 44.w,
                  height: 44.w,
                  decoration: BoxDecoration(
                    color: isDisabled ? Colors.grey[200] : iconBgColor,
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    icon,
                    color: isDisabled ? Colors.grey[400] : iconColor,
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        title,
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: isDisabled ? Colors.grey[400] : Colors.black87,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color:
                              isDisabled ? Colors.grey[400] : Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                if (!isDisabled)
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey[400],
                    size: 20.sp,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建操作项
  Widget _buildActionItem({
    required IconData icon,
    required String title,
    String? subtitle,
    VoidCallback? onTap,
    Color? titleColor,
    bool isDisabled = false,
  }) {
    return ListTile(
      enabled: !isDisabled,
      leading: Icon(
        icon,
        color: isDisabled ? Colors.grey[400] : (titleColor ?? Colors.grey[700]),
        size: 24.sp,
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16.sp,
          fontWeight: FontWeight.w500,
          color: isDisabled ? Colors.grey[400] : (titleColor ?? Colors.black87),
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.grey[500],
              ),
            )
          : null,
      onTap: onTap,
    );
  }

  /// 显示编辑成员对话框（合并身份和信息修改）
  void _showEditMemberDialog(Map<String, dynamic> member,
      {bool isCurrentUser = false}) {
    // 检查权限
    final canManage = _canManageMember(member);
    if (!canManage && !isCurrentUser) {
      Fluttertoast.showToast(msg: '没有编辑该成员的权限');
      return;
    }
    final nameController = TextEditingController(text: member['name'] ?? '');
    final phoneController = TextEditingController(text: member['phone'] ?? '');
    final currentRole = member['role'] as String? ?? 'staff';
    String selectedRole = currentRole;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.85,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 20,
                    offset: const Offset(0, -5),
                  ),
                ],
              ),
              child: SingleChildScrollView(
                padding: EdgeInsets.all(24.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // 顶部拖动条
                    Center(
                      child: Container(
                        width: 48.w,
                        height: 4.h,
                        decoration: BoxDecoration(
                          color: Colors.grey[300],
                          borderRadius: BorderRadius.circular(2.r),
                        ),
                      ),
                    ),

                    SizedBox(height: 24.h),

                    // 标题区域
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          child: Icon(
                            Icons.edit_outlined,
                            color: const Color(0xFFFF6B35),
                            size: 24.sp,
                          ),
                        ),
                        SizedBox(width: 16.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                isCurrentUser ? '编辑我的信息' : '编辑成员',
                                style: TextStyle(
                                  fontSize: 20.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                isCurrentUser ? '修改我的姓名信息' : '修改成员的身份、姓名和手机号',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),

                    SizedBox(height: 32.h),

                    // 身份选择区域
                    _buildSectionTitle(
                        '选择身份', Icons.admin_panel_settings_outlined),
                    SizedBox(height: 16.h),

                    // 身份选择输入框
                    GestureDetector(
                      onTap: isCurrentUser
                          ? null // 当前用户编辑自己时不可点击
                          : () =>
                              _showRoleSelectionDialog(selectedRole, (role) {
                                setState(() {
                                  selectedRole = role;
                                });
                              }),
                      child: Container(
                        width: double.infinity,
                        padding: EdgeInsets.all(20.w),
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(16.r),
                          border: Border.all(
                            color: isCurrentUser
                                ? Colors.grey[300]! // 不可编辑时使用灰色边框
                                : Colors.grey[200]!,
                          ),
                          color: isCurrentUser
                              ? Colors.grey[100] // 不可编辑时使用灰色背景
                              : Colors.grey[50],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44.w,
                              height: 44.w,
                              decoration: BoxDecoration(
                                color: isCurrentUser
                                    ? Colors.grey.withOpacity(0.3) // 不可编辑时使用灰色
                                    : const Color(0xFFFF6B35).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Icon(
                                Icons.admin_panel_settings_outlined,
                                color: isCurrentUser
                                    ? Colors.grey[500] // 不可编辑时使用灰色图标
                                    : const Color(0xFFFF6B35),
                                size: 20.sp,
                              ),
                            ),
                            SizedBox(width: 16.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          _getRoleLabel(selectedRole),
                                          style: TextStyle(
                                            fontSize: 16.sp,
                                            fontWeight: FontWeight.w600,
                                            color: isCurrentUser
                                                ? Colors
                                                    .grey[600] // 不可编辑时使用灰色文字
                                                : Colors.black87,
                                          ),
                                        ),
                                      ),
                                      if (isCurrentUser) // 当前用户编辑自己时显示锁定图标
                                        Icon(
                                          Icons.lock_outline,
                                          color: Colors.grey[500],
                                          size: 16.sp,
                                        ),
                                    ],
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    isCurrentUser
                                        ? '身份不可修改' // 当前用户编辑自己时显示提示
                                        : _getRoleDescription(selectedRole),
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              isCurrentUser
                                  ? Icons.lock_outline // 不可编辑时显示锁定图标
                                  : Icons.keyboard_arrow_right,
                              color: Colors.grey[400],
                              size: 24.sp,
                            ),
                          ],
                        ),
                      ),
                    ),

                    SizedBox(height: 32.h),

                    // 基本信息区域
                    _buildSectionTitle('基本信息', Icons.person_outline),
                    SizedBox(height: 16.h),

                    // 姓名输入
                    _buildInputField(
                      label: '姓名',
                      controller: nameController,
                      icon: Icons.person_outline,
                      hintText: '请输入成员姓名',
                    ),

                    // 手机号输入
                    SizedBox(height: 20.h),
                    _buildInputField(
                      label: '手机号',
                      controller: phoneController,
                      icon: Icons.phone_outlined,
                      hintText: '请输入手机号码',
                      keyboardType: TextInputType.phone,
                      isReadOnly: isCurrentUser, // 当前用户编辑自己时设为只读
                    ),

                    SizedBox(height: 40.h),

                    // 按钮区域
                    Row(
                      children: [
                        Expanded(
                          flex: 1,
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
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
                        SizedBox(width: 16.w),
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: _hasChanges(member, selectedRole,
                                    nameController.text, phoneController.text)
                                ? () {
                                    Navigator.pop(context);
                                    _updateMemberComplete(
                                        member,
                                        selectedRole,
                                        nameController.text,
                                        phoneController.text,
                                        isCurrentUser: isCurrentUser);
                                  }
                                : null,
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6B35),
                              foregroundColor: Colors.white,
                              padding: EdgeInsets.symmetric(vertical: 16.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(16.r),
                              ),
                              elevation: 0,
                            ),
                            child: Text(
                              '保存修改',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),

                    SizedBox(
                        height: 24.h + MediaQuery.of(context).padding.bottom),
                  ],
                ),
              ),
            );
          },
        );
      },
    ).then((_) {
      nameController.dispose();
      phoneController.dispose();
    });
  }

  /// 构建章节标题
  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(
          icon,
          size: 18.sp,
          color: Colors.grey[700],
        ),
        SizedBox(width: 8.w),
        Text(
          title,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  /// 构建输入框
  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required IconData icon,
    required String hintText,
    TextInputType? keyboardType,
    bool isReadOnly = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8.h),
        Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16.r),
            border: Border.all(
              color: isReadOnly ? Colors.grey[300]! : Colors.grey[200]!,
            ),
            color: isReadOnly ? Colors.grey[100] : Colors.grey[50],
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            readOnly: isReadOnly,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w500,
              color: isReadOnly ? Colors.grey[600] : Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: isReadOnly ? '不可修改' : hintText,
              hintStyle: TextStyle(
                color: Colors.grey[400],
                fontSize: 16.sp,
              ),
              prefixIcon: Icon(
                icon,
                color: isReadOnly ? Colors.grey[500] : const Color(0xFFFF6B35),
                size: 20.sp,
              ),
              suffixIcon: isReadOnly
                  ? Icon(
                      Icons.lock_outline,
                      color: Colors.grey[500],
                      size: 16.sp,
                    )
                  : null,
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 20.w, vertical: 18.h),
            ),
          ),
        ),
      ],
    );
  }

  /// 检查是否有变更
  bool _hasChanges(Map<String, dynamic> member, String newRole, String newName,
      String newPhone) {
    final currentRole = member['role'] as String? ?? 'staff';
    final currentName = member['name'] as String? ?? '';
    final currentPhone = member['phone'] as String? ?? '';

    return newRole != currentRole ||
        newName.trim() != currentName.trim() ||
        newPhone.trim() != currentPhone.trim();
  }

  /// 获取角色标签
  String _getRoleLabel(String roleValue) {
    if (_availableRoles.isEmpty || roleValue.isEmpty) {
      return '请选择身份';
    }
    try {
      final role = _availableRoles.firstWhere(
        (role) => role['value'] == roleValue,
      );
      return role['label'] as String? ?? '未知身份';
    } catch (e) {
      return '未知身份';
    }
  }

  /// 获取角色描述
  String _getRoleDescription(String roleValue) {
    if (_availableRoles.isEmpty || roleValue.isEmpty) {
      return '暂无数据';
    }
    try {
      final role = _availableRoles.firstWhere(
        (role) => role['value'] == roleValue,
      );
      return role['description'] as String? ?? '暂无描述';
    } catch (e) {
      return '暂无描述';
    }
  }

  /// 显示身份选择弹窗
  void _showRoleSelectionDialog(
      String currentRole, Function(String) onRoleSelected) {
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
                        child: Text(
                          '选择身份',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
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

                // 身份列表
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    child: Column(
                      children: _availableRoles.where((role) {
                        // 过滤掉店长角色 (level=1 或 owner)
                        final level = role['level'] as int? ?? 3;
                        final code = role['value'] as String? ?? '';
                        return level != 1 && code != 'owner';
                      }).map((role) {
                        final isSelected = currentRole == role['value'];
                        final level = role['level'] as int? ?? 3;
                        final isManager = level == 2;
                        return Container(
                          margin: EdgeInsets.symmetric(
                            horizontal: 20.w,
                            vertical: 4.h,
                          ),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFFFF6B35).withOpacity(0.05)
                                : Colors.white,
                            borderRadius: BorderRadius.circular(16.r),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFFFF6B35)
                                  : Colors.grey[200]!,
                              width: isSelected ? 2 : 1,
                            ),
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: () {
                                Navigator.pop(context);
                                onRoleSelected(role['value'] as String);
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
                                    // 身份信息
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  role['label'] as String,
                                                  style: TextStyle(
                                                    fontSize: 16.sp,
                                                    fontWeight: isSelected
                                                        ? FontWeight.w600
                                                        : FontWeight.w500,
                                                    color: isSelected
                                                        ? const Color(
                                                            0xFFFF6B35)
                                                        : Colors.black87,
                                                  ),
                                                ),
                                              ),
                                              // 管理层/员工标签
                                              Container(
                                                padding: EdgeInsets.symmetric(
                                                  horizontal: 8.w,
                                                  vertical: 3.h,
                                                ),
                                                decoration: BoxDecoration(
                                                  color: isManager
                                                      ? Colors.purple
                                                          .withOpacity(0.1)
                                                      : Colors.blue
                                                          .withOpacity(0.1),
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          12.r),
                                                ),
                                                child: Text(
                                                  isManager ? '管理层' : '员工',
                                                  style: TextStyle(
                                                    fontSize: 11.sp,
                                                    color: isManager
                                                        ? Colors.purple[600]
                                                        : Colors.blue[600],
                                                    fontWeight: FontWeight.w500,
                                                  ),
                                                ),
                                              ),
                                            ],
                                          ),
                                          if ((role['description'] as String)
                                              .isNotEmpty) ...[
                                            SizedBox(height: 4.h),
                                            Text(
                                              role['description'] as String,
                                              style: TextStyle(
                                                fontSize: 12.sp,
                                                color: Colors.grey[600],
                                              ),
                                            ),
                                          ],
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        );
                      }).toList(),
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

  /// 更新成员完整信息
  Future<void> _updateMemberComplete(Map<String, dynamic> member,
      String newRole, String newName, String newPhone,
      {bool isCurrentUser = false}) async {
    if (newName.trim().isEmpty) {
      Fluttertoast.showToast(msg: '姓名不能为空');
      return;
    }

    // 如果是当前用户编辑自己，只允许修改姓名
    if (isCurrentUser) {
      if (newName.trim() == (member['name'] as String? ?? '').trim()) {
        Fluttertoast.showToast(msg: '姓名没有变化');
        return;
      }

      try {
        print('🔍 [更新当前用户姓名] ID: ${member['id']}, 姓名: $newName');

        // 只更新姓名，保持原有角色和手机号
        final result = await MemberService.updateMemberComplete(
          memberId: member['id'],
          name: newName,
          phone: member['phone'] as String? ?? '',
          role: member['role'] as String? ?? 'staff',
        );

        if (result['success'] == true) {
          Fluttertoast.showToast(msg: '姓名修改成功');
          _loadMembers(); // 重新加载成员列表
        } else {
          Fluttertoast.showToast(msg: result['message'] ?? '姓名修改失败');
        }
      } catch (e) {
        print('❌ [更新当前用户姓名] 失败: $e');
        Fluttertoast.showToast(msg: '姓名修改失败，请重试');
      }
      return;
    }

    // 非当前用户的完整更新逻辑
    if (newPhone.trim().isEmpty) {
      Fluttertoast.showToast(msg: '手机号不能为空');
      return;
    }

    try {
      print(
          '🔍 [更新成员完整信息] ID: ${member['id']}, 角色: $newRole, 姓名: $newName, 手机号: $newPhone');

      // 调用API更新成员完整信息
      final result = await MemberService.updateMemberComplete(
        memberId: member['id'],
        name: newName,
        phone: newPhone,
        role: newRole,
      );

      if (result['success'] == true) {
        Fluttertoast.showToast(msg: '成员信息修改成功');
        _loadMembers(); // 重新加载成员列表
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '信息修改失败');
      }
    } catch (e) {
      print('❌ [更新成员完整信息] 失败: $e');
      Fluttertoast.showToast(msg: '信息修改失败，请重试');
    }
  }

  /// 显示角色修改弹窗（保留原方法）
  void _showRoleChangeDialog(Map<String, dynamic> member) {
    final currentRole = member['role'] as String? ?? 'staff';
    String selectedRole = currentRole;

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              ),
              child: SafeArea(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 顶部拖动条
                    Container(
                      margin: EdgeInsets.only(top: 12.h, bottom: 16.h),
                      width: 40.w,
                      height: 4.h,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2.r),
                      ),
                    ),

                    // 标题
                    Padding(
                      padding: EdgeInsets.symmetric(horizontal: 20.w),
                      child: Text(
                        '修改身份',
                        style: TextStyle(
                          fontSize: 18.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),

                    SizedBox(height: 20.h),

                    // 角色列表
                    ..._availableRoles.map((role) {
                      final isSelected = selectedRole == role['value'];
                      return ListTile(
                        leading: Radio<String>(
                          value: role['value'] as String,
                          groupValue: selectedRole,
                          onChanged: (value) {
                            setState(() {
                              selectedRole = value!;
                            });
                          },
                          activeColor: const Color(0xFFFF6B35),
                        ),
                        title: Text(
                          role['label'] as String,
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                          ),
                        ),
                        subtitle: Text(
                          role['description'] as String,
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                        onTap: () {
                          setState(() {
                            selectedRole = role['value'] as String;
                          });
                        },
                      );
                    }).toList(),

                    // 按钮区域
                    Padding(
                      padding: EdgeInsets.all(20.w),
                      child: Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              child: Text('取消'),
                            ),
                          ),
                          SizedBox(width: 12.w),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: selectedRole != currentRole
                                  ? () {
                                      Navigator.pop(context);
                                      _updateMemberRole(member, selectedRole);
                                    }
                                  : null,
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF6B35),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              child: Text('确认'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
            );
          },
        );
      },
    );
  }

  /// 显示成员信息弹窗
  void _showMemberInfoDialog(Map<String, dynamic> member,
      {required bool isReadOnly}) {
    final nameController = TextEditingController(text: member['name'] ?? '');
    final phoneController = TextEditingController(text: member['phone'] ?? '');

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Text(
            isReadOnly ? '成员信息' : '编辑成员信息',
            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w600),
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                enabled: !isReadOnly,
                decoration: InputDecoration(
                  labelText: '姓名',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: phoneController,
                enabled: !isReadOnly,
                keyboardType: TextInputType.phone,
                decoration: InputDecoration(
                  labelText: '手机号',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('取消'),
            ),
            if (!isReadOnly)
              ElevatedButton(
                onPressed: () {
                  Navigator.pop(context);
                  _updateMemberInfo(
                      member, nameController.text, phoneController.text);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                ),
                child: Text('保存'),
              ),
          ],
        );
      },
    ).then((_) {
      nameController.dispose();
      phoneController.dispose();
    });
  }

  /// 显示停用/启用成员确认弹窗
  void _showToggleStatusConfirm(Map<String, dynamic> member) {
    final isActive = member['is_active'] as bool? ?? true;
    final actionText = isActive ? '停用' : '启用';
    final iconColor = isActive ? Colors.orange : Colors.green;

    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24.r),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24.r),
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
                Container(
                  width: 72.w,
                  height: 72.w,
                  decoration: BoxDecoration(
                    color: iconColor.withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    isActive
                        ? Icons.pause_circle_outline
                        : Icons.play_circle_outline,
                    color: iconColor,
                    size: 36.sp,
                  ),
                ),
                SizedBox(height: 24.h),
                Text(
                  '确认$actionText成员？',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  isActive
                      ? '${member['name']} 将无法访问店铺系统，但可以随时启用'
                      : '${member['name']} 将恢复访问店铺系统的权限',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 32.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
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
                    SizedBox(width: 16.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _toggleMemberStatus(member);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: iconColor,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          '确认$actionText',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 执行停用/启用成员操作
  Future<void> _toggleMemberStatus(Map<String, dynamic> member) async {
    try {
      final memberId = member['id'] as int;
      final result = await MemberService.toggleMemberStatus(memberId: memberId);

      if (result['success'] == true) {
        Fluttertoast.showToast(msg: result['message'] ?? '操作成功');
        _loadMembers();
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '操作失败');
      }
    } catch (e) {
      print('❌ [停用/启用成员] 失败: $e');
      Fluttertoast.showToast(msg: '操作失败，请重试');
    }
  }

  /// 显示移除成员确认弹窗
  void _showRemoveMemberConfirm(Map<String, dynamic> member) {
    // 检查权限
    final canManage = _canManageMember(member);
    final isCurrentUser = PermissionHelper.isCurrentUser(member);

    if (isCurrentUser) {
      Fluttertoast.showToast(msg: '不能删除自己的账号');
      return;
    }

    if (!canManage) {
      Fluttertoast.showToast(msg: '没有删除该成员的权限');
      return;
    }
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24.r),
          ),
          elevation: 0,
          backgroundColor: Colors.transparent,
          child: Container(
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(24.r),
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
                // 警告图标
                Container(
                  width: 72.w,
                  height: 72.w,
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.warning_rounded,
                    color: Colors.red[600],
                    size: 36.sp,
                  ),
                ),

                SizedBox(height: 24.h),

                // 标题
                Text(
                  '移除成员确认',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),

                SizedBox(height: 12.h),

                // 成员信息
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor:
                            _getRoleColor(member['role'] ?? 'staff'),
                        radius: 20.r,
                        child: Text(
                          (member['name'] as String?)?.substring(0, 1) ?? '?',
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      SizedBox(width: 16.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              member['name'] ?? '未知',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              member['phone'] ?? '',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              member['role_display'] ?? '',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: _getRoleColor(member['role'] ?? 'staff'),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 20.h),

                // 警告信息
                Container(
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.red[50],
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: Colors.red[100]!),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.red[600],
                        size: 20.sp,
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Text(
                          '移除后该成员将无法再操作此店铺，此操作不可撤销',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.red[700],
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 32.h),

                // 按钮区域
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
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
                    SizedBox(width: 16.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _removeMember(member);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red[600],
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          '确认移除',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 更新成员角色
  Future<void> _updateMemberRole(
      Map<String, dynamic> member, String newRole) async {
    try {
      print('🔍 [更新成员角色] ID: ${member['id']}, 新角色: $newRole');

      // TODO: 调用API更新成员角色
      // final result = await MemberService.updateMemberRole(member['id'], newRole);

      // 模拟API调用成功
      Fluttertoast.showToast(msg: '角色修改成功');
      _loadMembers(); // 重新加载成员列表
    } catch (e) {
      print('❌ [更新成员角色] 失败: $e');
      Fluttertoast.showToast(msg: '角色修改失败，请重试');
    }
  }

  /// 更新成员信息
  Future<void> _updateMemberInfo(
      Map<String, dynamic> member, String name, String phone) async {
    if (name.trim().isEmpty) {
      Fluttertoast.showToast(msg: '姓名不能为空');
      return;
    }

    if (phone.trim().isEmpty) {
      Fluttertoast.showToast(msg: '手机号不能为空');
      return;
    }

    try {
      print('🔍 [更新成员信息] ID: ${member['id']}, 姓名: $name, 手机号: $phone');

      // TODO: 调用API更新成员信息
      // final result = await MemberService.updateMemberInfo(member['id'], name, phone);

      // 模拟API调用成功
      Fluttertoast.showToast(msg: '成员信息修改成功');
      _loadMembers(); // 重新加载成员列表
    } catch (e) {
      print('❌ [更新成员信息] 失败: $e');
      Fluttertoast.showToast(msg: '信息修改失败，请重试');
    }
  }

  /// 移除成员
  Future<void> _removeMember(Map<String, dynamic> member) async {
    try {
      print('🔍 [移除成员] ID: ${member['id']}');

      // 调用API移除成员（设置is_active为false）
      final result = await MemberService.removeMember(member['id']);

      if (result['success'] == true) {
        Fluttertoast.showToast(msg: '成员移除成功');
        _loadMembers(); // 重新加载成员列表
      } else {
        Fluttertoast.showToast(msg: result['message'] ?? '成员移除失败');
      }
    } catch (e) {
      print('❌ [移除成员] 失败: $e');
      Fluttertoast.showToast(msg: '成员移除失败，请重试');
    }
  }

  /// 根据角色获取颜色
  Color _getRoleColor(String role) {
    switch (role) {
      case 'own':
      case 'owner':
        return Colors.purple;
      case 'manager':
        return const Color(0xFFFF6B35);
      case 'staff':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }

  /// 判断是否为管理层角色
  bool _isManagerRole(String role) {
    // 检查成员数据中的level字段（直接从成员数据获取）
    if (_members.isNotEmpty) {
      for (var member in _members) {
        if (member['role'] == role) {
          final level = member['level'] as int? ?? 3;
          return level == 2; // level 2: 管理层
        }
      }
    }

    // 备用：从角色列表中查找
    if (_availableRoles.isNotEmpty) {
      try {
        final roleInfo = _availableRoles.firstWhere(
          (r) => r['value'] == role,
        );
        final level = roleInfo['level'] as int? ?? 3;
        return level == 2;
      } catch (e) {
        print('❌ 查找角色信息失败: role=$role, error=$e');
      }
    }

    // 最终备用逻辑
    return role == 'manager' || role.contains('admin');
  }

  /// 判断是否显示标签（店长不显示标签）
  bool _shouldShowLabel(String role) {
    // 检查成员数据中的level字段
    if (_members.isNotEmpty) {
      for (var member in _members) {
        if (member['role'] == role) {
          final level = member['level'] as int? ?? 3;
          // level 1: 店长不显示标签, owner 也不显示标签
          return level != 1 && role != 'owner';
        }
      }
    }

    // 备用：从角色列表中查找
    if (_availableRoles.isNotEmpty) {
      try {
        final roleInfo = _availableRoles.firstWhere(
          (r) => r['value'] == role,
        );
        final level = roleInfo['level'] as int? ?? 3;
        return level != 1 && role != 'owner';
      } catch (e) {
        // 找不到信息时，owner 不显示标签
        return role != 'owner';
      }
    }

    // 最终备用：owner 不显示标签
    return role != 'owner';
  }
}

/// 独立的添加成员表单组件
class _AddMemberFormWidget extends StatefulWidget {
  final Function(String name, String phone, String role) onAddMember;
  final List<Map<String, dynamic>> availableRoles;

  const _AddMemberFormWidget({
    required this.onAddMember,
    required this.availableRoles,
  });

  @override
  _AddMemberFormWidgetState createState() => _AddMemberFormWidgetState();
}

class _AddMemberFormWidgetState extends State<_AddMemberFormWidget> {
  final TextEditingController nameController = TextEditingController();
  final TextEditingController phoneController = TextEditingController();
  String selectedRole = '';

  @override
  void initState() {
    super.initState();
    _initializeDefaultRole();
  }

  /// 根据用户级别智能选择默认角色
  void _initializeDefaultRole() {
    if (widget.availableRoles.isEmpty) {
      selectedRole = '';
      return;
    }

    // 获取当前用户级别
    final currentUserLevel = PermissionHelper.getUserLevel();
    print('🔍 [默认角色选择] 当前用户级别: $currentUserLevel');

    // 根据用户级别筛选可添加的角色
    final availableRoles = widget.availableRoles.where((role) {
      final roleLevel = role['level'] as int? ?? 3;

      // 店长(level=1)可以添加管理员(level=2)和员工(level=3)
      if (currentUserLevel == 1) {
        return roleLevel >= 2;
      }

      // 管理员(level=2)只能添加员工(level=3)
      if (currentUserLevel == 2) {
        return roleLevel >= 3;
      }

      return false;
    }).toList();

    if (availableRoles.isEmpty) {
      selectedRole = '';
      print('⚠️ [默认角色选择] 没有可用的角色');
      return;
    }

    String defaultRoleCode = '';

    // Level 2 管理员默认选择系统员工角色
    if (currentUserLevel == 2) {
      // 查找 role_type='system' 且 level=3 的角色（系统员工角色）
      Map<String, dynamic>? systemStaffRole;
      try {
        systemStaffRole = availableRoles.firstWhere(
          (role) {
            final roleType = role['role_type'] as String? ?? '';
            final roleLevel = role['level'] as int? ?? 3;
            final roleCode = role['value'] as String? ?? '';
            final isSystemStaff = roleType == 'system' && roleLevel == 3;

            print(
                '🔍 [系统员工角色检查] ${role['label']}: role_type=$roleType, level=$roleLevel, code=$roleCode, isSystemStaff=$isSystemStaff');

            return isSystemStaff;
          },
        );
      } catch (e) {
        print('⚠️ [系统员工角色检查] 未找到符合条件的系统员工角色');
        systemStaffRole = null;
      }

      if (systemStaffRole != null && systemStaffRole['value'] != null) {
        defaultRoleCode = systemStaffRole['value'] as String;
        print(
            '✅ [默认角色选择] Level 2 管理员默认选择系统员工角色: ${systemStaffRole['label']} (${defaultRoleCode})');
      } else {
        // 如果找不到系统员工角色，选择第一个可用的 level 3 角色
        Map<String, dynamic>? firstLevel3Role;
        try {
          firstLevel3Role = availableRoles.firstWhere(
            (role) => (role['level'] as int? ?? 3) == 3,
          );
        } catch (e) {
          firstLevel3Role =
              availableRoles.isNotEmpty ? availableRoles.first : null;
        }

        if (firstLevel3Role != null) {
          defaultRoleCode = firstLevel3Role['value'] as String? ?? '';
          print(
              '⚠️ [默认角色选择] 未找到系统员工角色，选择第一个Level 3角色: ${firstLevel3Role['label']} (${defaultRoleCode})');
        }
      }
    } else {
      // 其他情况选择第一个可用角色
      defaultRoleCode = availableRoles.first['value'] as String? ?? '';
      print(
          '✅ [默认角色选择] 选择第一个可用角色: ${availableRoles.first['label']} (${defaultRoleCode})');
    }

    selectedRole = defaultRoleCode;
    print('🎯 [默认角色选择] 最终选择的默认角色: $selectedRole');
  }

  // 获取角色选项（从动态数据转换为适合UI使用的格式）
  List<Map<String, String>> get roleOptions {
    return widget.availableRoles
        .map((role) => <String, String>{
              'value': role['value'] as String? ?? '',
              'label': role['label'] as String? ?? '',
              'description': role['description'] as String? ?? '',
            })
        .toList();
  }

  // 获取选中角色的标签
  String _getSelectedRoleLabel() {
    if (roleOptions.isEmpty || selectedRole.isEmpty) {
      return '请选择角色';
    }
    try {
      final role = roleOptions.firstWhere(
        (role) => role['value'] == selectedRole,
      );
      return role['label'] ?? '未知角色';
    } catch (e) {
      return '未知角色';
    }
  }

  // 获取选中角色的描述
  String _getSelectedRoleDescription() {
    if (roleOptions.isEmpty || selectedRole.isEmpty) {
      return '暂无角色数据';
    }
    try {
      final role = roleOptions.firstWhere(
        (role) => role['value'] == selectedRole,
      );
      return role['description'] ?? '暂无描述';
    } catch (e) {
      return '暂无描述';
    }
  }

  /// 显示添加成员的身份选择弹窗（带级别筛选）
  void _showAddMemberRoleSelectionDialog(Function(String) onRoleSelected) {
    // 获取当前用户级别
    final currentUserLevel = PermissionHelper.getUserLevel();
    print('🔍 [添加成员角色选择] 当前用户级别: $currentUserLevel');

    // 根据用户级别筛选可添加的角色
    final filteredRoles = widget.availableRoles.where((role) {
      final roleLevel = role['level'] as int? ?? 3;
      final roleCode = role['value'] as String? ?? '';

      print(
          '🔍 [角色筛选] 检查角色: ${role['label']} (code: $roleCode, level: $roleLevel)');

      // 店长(level=1)可以添加管理员(level=2)和员工(level=3)
      if (currentUserLevel == 1) {
        final canAdd = roleLevel >= 2;
        print('🔍 [角色筛选] 店长可以添加: $canAdd');
        return canAdd;
      }

      // 管理员(level=2)只能添加员工(level=3)
      if (currentUserLevel == 2) {
        final canAdd = roleLevel >= 3;
        print('🔍 [角色筛选] 管理员可以添加: $canAdd');
        return canAdd;
      }

      // 其他情况不能添加任何角色
      print('🔍 [角色筛选] 其他情况不能添加');
      return false;
    }).toList();

    print('🔍 [添加成员角色选择] 筛选后可用角色数量: ${filteredRoles.length}');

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
                          Icons.person_add,
                          color: Colors.white,
                          size: 18.sp,
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Text(
                          '选择身份',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87,
                          ),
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

                // 身份列表
                Flexible(
                  child: filteredRoles.isEmpty
                      ? Padding(
                          padding: EdgeInsets.all(40.w),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.info_outline,
                                color: Colors.grey[400],
                                size: 48.sp,
                              ),
                              SizedBox(height: 16.h),
                              Text(
                                '暂无可添加的身份',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        )
                      : SingleChildScrollView(
                          padding: EdgeInsets.symmetric(vertical: 16.h),
                          child: Column(
                            children: filteredRoles.map((role) {
                              final level = role['level'] as int? ?? 3;
                              final isManager = level == 2;
                              final roleCode = role['value'] as String? ?? '';
                              final isSelected = selectedRole == roleCode;

                              return Container(
                                margin: EdgeInsets.symmetric(
                                  horizontal: 20.w,
                                  vertical: 4.h,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFFFF6B35)
                                          .withOpacity(0.05)
                                      : Colors.white,
                                  borderRadius: BorderRadius.circular(16.r),
                                  border: Border.all(
                                    color: isSelected
                                        ? const Color(0xFFFF6B35)
                                        : Colors.grey[200]!,
                                    width: isSelected ? 2 : 1,
                                  ),
                                ),
                                child: Material(
                                  color: Colors.transparent,
                                  child: InkWell(
                                    onTap: () {
                                      Navigator.pop(context);
                                      onRoleSelected(roleCode);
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

                                          // 身份信息
                                          Expanded(
                                            child: Column(
                                              crossAxisAlignment:
                                                  CrossAxisAlignment.start,
                                              children: [
                                                Row(
                                                  children: [
                                                    Text(
                                                      role['label'] as String,
                                                      style: TextStyle(
                                                        fontSize: 16.sp,
                                                        fontWeight:
                                                            FontWeight.w600,
                                                        color: Colors.black87,
                                                      ),
                                                    ),
                                                    SizedBox(width: 8.w),
                                                    Container(
                                                      padding:
                                                          EdgeInsets.symmetric(
                                                        horizontal: 8.w,
                                                        vertical: 2.h,
                                                      ),
                                                      decoration: BoxDecoration(
                                                        color: isManager
                                                            ? Colors
                                                                .orange.shade100
                                                            : Colors
                                                                .blue.shade100,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(12.r),
                                                      ),
                                                      child: Text(
                                                        isManager
                                                            ? '管理层'
                                                            : '员工',
                                                        style: TextStyle(
                                                          fontSize: 10.sp,
                                                          color: isManager
                                                              ? Colors.orange
                                                                  .shade700
                                                              : Colors.blue
                                                                  .shade700,
                                                          fontWeight:
                                                              FontWeight.w500,
                                                        ),
                                                      ),
                                                    ),
                                                  ],
                                                ),
                                                SizedBox(height: 4.h),
                                                Text(
                                                  role['description']
                                                          as String? ??
                                                      '',
                                                  style: TextStyle(
                                                    fontSize: 12.sp,
                                                    color: Colors.grey[600],
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),

                                          // 箭头指示
                                          Icon(
                                            Icons.arrow_forward_ios,
                                            color: Colors.grey[400],
                                            size: 16.sp,
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                ),

                // 底部取消按钮
                Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(20.w),
                  child: TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: Text(
                      '取消',
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: Colors.grey[600],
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

  @override
  void dispose() {
    nameController.dispose();
    phoneController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: EdgeInsets.all(20.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部拖动条
          Center(
            child: Container(
              margin: EdgeInsets.only(bottom: 20.h),
              width: 40.w,
              height: 4.h,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2.r),
              ),
            ),
          ),

          // 标题
          Text(
            '添加成员',
            style: TextStyle(
              fontSize: 20.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),

          SizedBox(height: 24.h),

          // 身份选择区域
          Text(
            '选择身份2',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),

          SizedBox(height: 12.h),

          // 身份选择器
          GestureDetector(
            onTap: () {
              print('🔍 点击身份选择器，打开弹窗选择');
              _showAddMemberRoleSelectionDialog((String roleCode) {
                print('🔍 选择了角色: $roleCode');
                setState(() {
                  selectedRole = roleCode;
                  // 找到对应的角色信息更新显示
                  Map<String, dynamic>? selectedRoleInfo;
                  try {
                    selectedRoleInfo = widget.availableRoles.firstWhere(
                      (role) => role['value'] == roleCode,
                    );
                  } catch (e) {
                    selectedRoleInfo = <String, dynamic>{
                      'label': '未知角色',
                      'description': ''
                    };
                  }
                  print('🔍 更新显示的角色信息: ${selectedRoleInfo['label']}');
                });
              });
            },
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: Colors.grey.shade50,
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Row(
                children: [
                  // 当前选中的身份图标
                  Container(
                    width: 24.w,
                    height: 24.w,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.radio_button_checked,
                      color: Colors.white,
                      size: 16.w,
                    ),
                  ),

                  SizedBox(width: 12.w),

                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _getSelectedRoleLabel(),
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          _getSelectedRoleDescription(),
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 下拉箭头
                  Icon(
                    Icons.keyboard_arrow_down,
                    color: Colors.grey.shade600,
                    size: 20.w,
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: 24.h),

          // 姓名输入
          Text(
            '姓名',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 8.h),
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: TextField(
              controller: nameController,
              style: TextStyle(fontSize: 16.sp),
              decoration: InputDecoration(
                hintText: '请输入姓名',
                hintStyle: TextStyle(color: Colors.grey.shade400),
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16.w),
                prefixIcon: Container(
                  margin: EdgeInsets.only(right: 12.w),
                  child: Icon(
                    Icons.person_outline,
                    color: const Color(0xFFFF6B35),
                    size: 20.sp,
                  ),
                ),
                prefixIconConstraints: BoxConstraints(
                  minWidth: 48.w,
                ),
              ),
            ),
          ),

          SizedBox(height: 20.h),

          // 手机号输入
          Text(
            '手机号',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 8.h),
          Container(
            decoration: BoxDecoration(
              color: Colors.grey.shade50,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: Colors.grey.shade200),
            ),
            child: TextField(
              controller: phoneController,
              style: TextStyle(fontSize: 16.sp),
              keyboardType: TextInputType.phone,
              decoration: InputDecoration(
                hintText: '请输入手机号',
                hintStyle: TextStyle(color: Colors.grey.shade400),
                border: InputBorder.none,
                contentPadding: EdgeInsets.all(16.w),
                prefixIcon: Container(
                  margin: EdgeInsets.only(right: 12.w),
                  child: Icon(
                    Icons.phone_outlined,
                    color: const Color(0xFFFF6B35),
                    size: 20.sp,
                  ),
                ),
                prefixIconConstraints: BoxConstraints(
                  minWidth: 48.w,
                ),
              ),
            ),
          ),

          SizedBox(height: 32.h),

          // 按钮区域
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => Navigator.pop(context),
                  style: OutlinedButton.styleFrom(
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                  child: Text(
                    '取消',
                    style: TextStyle(
                      color: Colors.grey[600],
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: ElevatedButton(
                  onPressed: () {
                    final name = nameController.text.trim();
                    final phone = phoneController.text.trim();

                    if (name.isEmpty) {
                      Fluttertoast.showToast(msg: '请输入姓名');
                      return;
                    }

                    if (phone.isEmpty) {
                      Fluttertoast.showToast(msg: '请输入手机号');
                      return;
                    }

                    Navigator.pop(context);
                    widget.onAddMember(name, phone, selectedRole);
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    foregroundColor: Colors.white,
                    padding: EdgeInsets.symmetric(vertical: 16.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    '确认添加',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom + 20.h),
        ],
      ),
    );
  }
}

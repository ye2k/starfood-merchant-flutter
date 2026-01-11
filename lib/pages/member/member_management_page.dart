import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../utils/permission_helper.dart';
import '../../services/member_service.dart';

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

  @override
  void initState() {
    super.initState();
    _loadMembers();
  }

  /// 加载成员列表
  Future<void> _loadMembers() async {
    setState(() {
      _isLoading = true;
    });

    try {
      print(' [成员管理页面] 开始加载成员列表');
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
                  })
              .toList();
        });

        print(' [成员管理页面] 成功加载 ${_members.length} 个成员');
      } else {
        print(' [成员管理页面] 加载失败: ${result['message']}');
        Fluttertoast.showToast(msg: result['message'] ?? '加载成员失败');

        // 如果是权限问题，显示空列表
        if (result['code'] == 403) {
          setState(() {
            _members = [];
          });
        }
      }
    } catch (e) {
      print(' [成员管理页面] 加载成员异常: $e');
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

  /// 添加管理员
  void _addManager() {
    if (!PermissionHelper.canAddManager()) {
      Fluttertoast.showToast(
          msg: PermissionHelper.getPermissionDeniedMessage());
      return;
    }

    // TODO: 实现添加管理员功能
    _showAddMemberDialog('manager');
  }

  /// 添加员工
  void _addStaff() {
    if (!PermissionHelper.canAddStaff()) {
      Fluttertoast.showToast(
          msg: PermissionHelper.getPermissionDeniedMessage());
      return;
    }

    // TODO: 实现添加员工功能
    _showAddMemberDialog('staff');
  }

  /// 显示添加成员对话框
  void _showAddMemberDialog(String roleType) {
    final TextEditingController phoneController = TextEditingController();
    final TextEditingController nameController = TextEditingController();

    Get.dialog(
      AlertDialog(
        title: Text('添加${roleType == 'manager' ? '管理员' : '员工'}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameController,
              decoration: const InputDecoration(
                labelText: '姓名',
                hintText: '请输入姓名',
              ),
            ),
            SizedBox(height: 16.h),
            TextField(
              controller: phoneController,
              decoration: const InputDecoration(
                labelText: '手机号',
                hintText: '请输入手机号',
              ),
              keyboardType: TextInputType.phone,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              final name = nameController.text.trim();
              final phone = phoneController.text.trim();

              if (name.isEmpty || phone.isEmpty) {
                Fluttertoast.showToast(msg: '请填写完整信息');
                return;
              }

              Get.back();
              _handleAddMember(name, phone, roleType);
            },
            child: const Text('确认'),
          ),
        ],
      ),
    );
  }

  /// 处理添加成员
  void _handleAddMember(String name, String phone, String roleType) async {
    try {
      print(' [成员管理页面] 开始添加成员: $name, $phone, $roleType');

      final result = await MemberService.addMember(
        name: name,
        phone: phone,
        role: roleType,
      );

      if (result['success'] == true) {
        print(' [成员管理页面] 成功添加成员: $name');
        Fluttertoast.showToast(msg: result['message'] ?? '添加成功');
        _loadMembers(); // 重新加载列表
      } else {
        print(' [成员管理页面] 添加失败: ${result['message']}');
        Fluttertoast.showToast(msg: result['message'] ?? '添加失败');
      }
    } catch (e) {
      print(' [成员管理页面] 添加成员异常: $e');
      Fluttertoast.showToast(msg: '网络错误，请重试');
    }
  }

  /// 调整成员角色
  void _adjustMemberRole(Map<String, dynamic> member) {
    final currentRole = member['role'] as String;

    // 检查权限
    if (currentRole == 'manager' && !PermissionHelper.canEditManagerRole()) {
      Fluttertoast.showToast(
          msg: PermissionHelper.getPermissionDeniedMessage());
      return;
    }
    if (currentRole == 'staff' && !PermissionHelper.canEditStaffRole()) {
      Fluttertoast.showToast(
          msg: PermissionHelper.getPermissionDeniedMessage());
      return;
    }

    _showRoleAdjustDialog(member);
  }

  /// 显示角色调整对话框
  void _showRoleAdjustDialog(Map<String, dynamic> member) {
    final currentRole = member['role'] as String? ?? 'staff';
    String selectedRole = currentRole;

    Get.dialog(
      StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text('调整 ${member['name'] ?? '成员'} 的角色'),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 只有店长可以设置管理员角色
                if (PermissionHelper.canAddManager()) ...[
                  RadioListTile<String>(
                    title: const Text('管理员'),
                    value: 'manager',
                    groupValue: selectedRole,
                    onChanged: (value) {
                      setState(() {
                        selectedRole = value ?? 'staff';
                      });
                    },
                  ),
                ],
                RadioListTile<String>(
                  title: const Text('员工'),
                  value: 'staff',
                  groupValue: selectedRole,
                  onChanged: (value) {
                    setState(() {
                      selectedRole = value ?? 'staff';
                    });
                  },
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: () => Get.back(),
                child: const Text('取消'),
              ),
              ElevatedButton(
                onPressed: () {
                  Get.back();
                  _handleRoleAdjust(member, selectedRole);
                },
                child: const Text('确认'),
              ),
            ],
          );
        },
      ),
    );
  }

  /// 处理角色调整
  void _handleRoleAdjust(Map<String, dynamic> member, String newRole) async {
    try {
      final memberId = member['id'] as int;
      final memberName = member['name'] ?? '成员';

      print('🔍 [成员管理页面] 开始调整成员角色: $memberName, 新角色: $newRole');

      final result = await MemberService.updateMemberRole(
        memberId: memberId,
        newRole: newRole,
      );

      if (result['success'] == true) {
        print('✅ [成员管理页面] 成功调整成员角色: $memberName');
        Fluttertoast.showToast(msg: result['message'] ?? '角色调整成功');
        _loadMembers(); // 重新加载列表
      } else {
        print('❌ [成员管理页面] 角色调整失败: ${result['message']}');
        Fluttertoast.showToast(msg: result['message'] ?? '调整失败');
      }
    } catch (e) {
      print('❌ [成员管理页面] 调整角色异常: $e');
      Fluttertoast.showToast(msg: '网络错误，请重试');
    }
  }

  /// 移除成员
  void _removeMember(Map<String, dynamic> member) {
    final memberRole = member['role'] as String? ?? 'staff';

    // 检查权限
    if (memberRole == 'manager' && !PermissionHelper.canRemoveManager()) {
      Fluttertoast.showToast(
          msg: PermissionHelper.getPermissionDeniedMessage());
      return;
    }
    if (memberRole == 'staff' && !PermissionHelper.canRemoveStaff()) {
      Fluttertoast.showToast(
          msg: PermissionHelper.getPermissionDeniedMessage());
      return;
    }

    Get.dialog(
      AlertDialog(
        title: const Text('确认移除'),
        content: Text('确定要移除成员 ${member['name'] ?? '该成员'} 吗？'),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              _handleRemoveMember(member);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.red,
              foregroundColor: Colors.white,
            ),
            child: const Text('确认移除'),
          ),
        ],
      ),
    );
  }

  /// 处理移除成员
  void _handleRemoveMember(Map<String, dynamic> member) async {
    try {
      final memberId = member['id'] as int;
      final memberName = member['name'] ?? '成员';

      print('🔍 [成员管理页面] 开始移除成员: $memberName');

      final result = await MemberService.removeMember(memberId);

      if (result['success'] == true) {
        print('✅ [成员管理页面] 成功移除成员: $memberName');
        Fluttertoast.showToast(msg: result['message'] ?? '移除成功');
        _loadMembers(); // 重新加载列表
      } else {
        print('❌ [成员管理页面] 移除失败: ${result['message']}');
        Fluttertoast.showToast(msg: result['message'] ?? '移除失败');
      }
    } catch (e) {
      print('❌ [成员管理页面] 移除成员异常: $e');
      Fluttertoast.showToast(msg: '网络错误，请重试');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('成员管理'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 添加按钮区域
          _buildAddButtons(),

          // 成员列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _buildMemberList(),
          ),
        ],
      ),
    );
  }

  /// 构建添加按钮区域
  Widget _buildAddButtons() {
    final capabilities = PermissionHelper.getMemberManagementCapabilities();

    return Container(
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '添加成员',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              // 添加管理员按钮（仅店长可见）
              if (capabilities['can_add_manager'] == true) ...[
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _addManager,
                    icon: const Icon(Icons.admin_panel_settings),
                    label: const Text('添加管理员'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
                SizedBox(width: 12.w),
              ],

              // 添加员工按钮
              if (capabilities['can_add_staff'] == true)
                Expanded(
                  child: ElevatedButton.icon(
                    onPressed: _addStaff,
                    icon: const Icon(Icons.person_add),
                    label: const Text('添加员工'),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue,
                      foregroundColor: Colors.white,
                    ),
                  ),
                ),
            ],
          ),
        ],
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
    final capabilities = PermissionHelper.getMemberManagementCapabilities();

    // 判断是否可以编辑此成员
    final canEdit = (memberRole == 'manager' &&
            (capabilities['can_edit_manager'] ?? false)) ||
        (memberRole == 'staff' && (capabilities['can_edit_staff'] ?? false));

    // 判断是否可以移除此成员
    final canRemove = (memberRole == 'manager' &&
            (capabilities['can_remove_manager'] ?? false)) ||
        (memberRole == 'staff' && (capabilities['can_remove_staff'] ?? false));

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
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
        leading: CircleAvatar(
          backgroundColor: _getRoleColor(memberRole),
          child: Text(
            member['name']?.substring(0, 1) ?? '?',
            style: const TextStyle(color: Colors.white),
          ),
        ),
        title: Text(
          member['name'] ?? '未知',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w500,
          ),
        ),
        subtitle: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(height: 4.h),
            Text(member['phone'] ?? ''),
            SizedBox(height: 2.h),
            Text(
              member['role_display'] ?? '',
              style: TextStyle(
                color: _getRoleColor(memberRole),
                fontWeight: FontWeight.w500,
              ),
            ),
          ],
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 调整角色按钮（如果可编辑）
            if (canEdit)
              IconButton(
                onPressed: () => _adjustMemberRole(member),
                icon: const Icon(Icons.edit),
                tooltip: '调整角色',
              ),

            // 移除按钮（如果可移除）
            if (canRemove)
              IconButton(
                onPressed: () => _removeMember(member),
                icon: const Icon(Icons.remove_circle),
                color: Colors.red,
                tooltip: '移除成员',
              ),

            // 只读标识（如果不可编辑也不可移除）
            if (!canEdit && !canRemove)
              Icon(
                Icons.visibility,
                color: Colors.grey[400],
              ),
          ],
        ),
      ),
    );
  }

  /// 根据角色获取颜色
  Color _getRoleColor(String role) {
    switch (role) {
      case 'own':
        return Colors.purple;
      case 'manager':
        return const Color(0xFFFF6B35);
      case 'staff':
        return Colors.blue;
      default:
        return Colors.grey;
    }
  }
}

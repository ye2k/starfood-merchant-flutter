import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../utils/permission_helper.dart';
import '../../services/member_service.dart';
import '../../services/role_service.dart';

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
                    'level': member['level'] ?? 3, // 添加level字段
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
        title: const Text('成员管理'),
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

  /// 构建顶部管理按钮区域
  Widget _buildTopButtons() {
    final capabilities = PermissionHelper.getMemberManagementCapabilities();

    // 如果没有任何权限，不显示顶部按钮
    if (!PermissionHelper.isOwner() && capabilities['can_add_staff'] != true) {
      return SizedBox.shrink();
    }

    return Container(
      margin: EdgeInsets.all(16.w),
      child: Row(
        children: [
          // 身份管理按钮
          if (PermissionHelper.isOwner() ||
              capabilities['can_add_staff'] == true)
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
    );
  }

  /// 构建底部添加成员按钮
  Widget _buildBottomAddButton() {
    final capabilities = PermissionHelper.getMemberManagementCapabilities();

    // 检查添加权限
    if (!PermissionHelper.isOwner() && capabilities['can_add_staff'] != true) {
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
            SizedBox(height: 6.h),
            Row(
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
                SizedBox(width: 8.w),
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
    );
  }

  /// 显示成员操作底部弹窗
  void _showMemberActionSheet(Map<String, dynamic> member) {
    final memberRole = member['role'] as String? ?? 'staff';
    final isOwner = memberRole == 'owner' || memberRole == 'own';

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
      ),
      builder: (BuildContext context) {
        return Container(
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
                  // 普通成员选项
                  _buildModernActionItem(
                    icon: Icons.edit_outlined,
                    iconColor: const Color(0xFFFF6B35),
                    iconBgColor: const Color(0xFFFF6B35).withOpacity(0.1),
                    title: '编辑成员',
                    subtitle: '修改身份、姓名、手机号',
                    onTap: () {
                      Navigator.pop(context);
                      _showEditMemberDialog(member);
                    },
                  ),
                  _buildModernActionItem(
                    icon: Icons.remove_circle_outline,
                    iconColor: Colors.red[600]!,
                    iconBgColor: Colors.red[50]!,
                    title: '移除成员',
                    subtitle: '从店铺中移除该成员',
                    onTap: () {
                      Navigator.pop(context);
                      _showRemoveMemberConfirm(member);
                    },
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
  void _showEditMemberDialog(Map<String, dynamic> member) {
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
                                '编辑成员',
                                style: TextStyle(
                                  fontSize: 20.sp,
                                  fontWeight: FontWeight.w700,
                                  color: Colors.black87,
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                '修改成员的身份、姓名和手机号',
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
                      onTap: () =>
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
                          border: Border.all(color: Colors.grey[200]!),
                          color: Colors.grey[50],
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 44.w,
                              height: 44.w,
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B35).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              child: Icon(
                                Icons.admin_panel_settings_outlined,
                                color: const Color(0xFFFF6B35),
                                size: 20.sp,
                              ),
                            ),
                            SizedBox(width: 16.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    _getRoleLabel(selectedRole),
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    _getRoleDescription(selectedRole),
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey[600],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.keyboard_arrow_right,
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

                    SizedBox(height: 20.h),

                    // 手机号输入
                    _buildInputField(
                      label: '手机号',
                      controller: phoneController,
                      icon: Icons.phone_outlined,
                      hintText: '请输入手机号码',
                      keyboardType: TextInputType.phone,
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
                                        phoneController.text);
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
            border: Border.all(color: Colors.grey[200]!),
            color: Colors.grey[50],
          ),
          child: TextField(
            controller: controller,
            keyboardType: keyboardType,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w500,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                color: Colors.grey[400],
                fontSize: 16.sp,
              ),
              prefixIcon: Icon(
                icon,
                color: const Color(0xFFFF6B35),
                size: 20.sp,
              ),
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
      String newRole, String newName, String newPhone) async {
    if (newName.trim().isEmpty) {
      Fluttertoast.showToast(msg: '姓名不能为空');
      return;
    }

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

  /// 显示移除成员确认弹窗
  void _showRemoveMemberConfirm(Map<String, dynamic> member) {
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
  bool isRoleExpanded = false;
  String selectedRole = '';

  @override
  void initState() {
    super.initState();
    // 初始化选中的角色为第一个可用角色
    if (widget.availableRoles.isNotEmpty) {
      selectedRole = widget.availableRoles.first['value'] ?? '';
    }
  }

  // 获取角色选项（从动态数据转换为适合UI使用的格式）
  List<Map<String, String>> get roleOptions {
    return widget.availableRoles
        .map((role) => {
              'value': role['value'] as String,
              'label': role['label'] as String,
              'description': role['description'] as String,
            })
        .toList();
  }

  // 获取选中角色的标签
  String _getSelectedRoleLabel() {
    if (roleOptions.isEmpty || selectedRole.isEmpty) {
      return '请选择角色';
    }
    final role = roleOptions.firstWhere(
      (role) => role['value'] == selectedRole,
      orElse: () => <String, String>{'label': '未知角色'},
    );
    return role['label'] ?? '未知角色';
  }

  // 获取选中角色的描述
  String _getSelectedRoleDescription() {
    if (roleOptions.isEmpty || selectedRole.isEmpty) {
      return '暂无角色数据';
    }
    final role = roleOptions.firstWhere(
      (role) => role['value'] == selectedRole,
      orElse: () => <String, String>{'description': '暂无描述'},
    );
    return role['description'] ?? '暂无描述';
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
            '选择身份',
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
              print('🔍 点击身份选择器，当前状态: $isRoleExpanded');
              setState(() {
                isRoleExpanded = !isRoleExpanded;
              });
              print('🔍 点击后状态: $isRoleExpanded');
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
                    isRoleExpanded
                        ? Icons.keyboard_arrow_up
                        : Icons.keyboard_arrow_down,
                    color: Colors.grey.shade600,
                    size: 20.w,
                  ),
                ],
              ),
            ),
          ),

          // 展开的身份列表
          if (isRoleExpanded)
            ...roleOptions.map((role) {
              final isSelected = selectedRole == role['value'];
              return GestureDetector(
                onTap: () {
                  print('🔍 选择身份: ${role['label']}');
                  setState(() {
                    selectedRole = role['value']!;
                    isRoleExpanded = false;
                  });
                },
                child: Container(
                  width: double.infinity,
                  padding: EdgeInsets.all(16.w),
                  margin: EdgeInsets.only(top: 8.h),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFF6B35).withOpacity(0.1)
                        : Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFFF6B35)
                          : Colors.grey.shade200,
                    ),
                  ),
                  child: Row(
                    children: [
                      // 单选按钮
                      Container(
                        width: 24.w,
                        height: 24.w,
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFFF6B35)
                              : Colors.transparent,
                          shape: BoxShape.circle,
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFFFF6B35)
                                : Colors.grey.shade400,
                            width: 2,
                          ),
                        ),
                        child: isSelected
                            ? Icon(
                                Icons.radio_button_checked,
                                color: Colors.white,
                                size: 16.w,
                              )
                            : null,
                      ),

                      SizedBox(width: 12.w),

                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              role['label']!,
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                                color: isSelected
                                    ? const Color(0xFFFF6B35)
                                    : Colors.black87,
                              ),
                            ),
                            Text(
                              role['description']!,
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),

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

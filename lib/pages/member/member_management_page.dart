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
      Fluttertoast.showToast(msg: '只有店长可以添加管理员');
      return;
    }

    // TODO: 实现添加管理员功能
    _showAddMemberDialog('manager');
  }

  /// 添加员工
  void _addStaff() {
    if (!PermissionHelper.canAddStaff()) {
      Fluttertoast.showToast(msg: '您没有添加员工的权限，请联系店长');
      return;
    }

    // TODO: 实现添加员工功能
    _showAddMemberDialog('staff');
  }

  /// 打开权限设置页面
  void _openPermissionSettings() {
    // 检查权限 - 只有店长可以访问权限设置
    if (!PermissionHelper.isOwner()) {
      Fluttertoast.showToast(msg: '只有店长可以访问权限设置');
      return;
    }

    // 导航到权限设置页面
    Get.toNamed('/permissionSettings');
  }

  /// 显示添加成员对话框
  void _showAddMemberDialog(String roleType) {
    final TextEditingController phoneController = TextEditingController();
    final TextEditingController nameController = TextEditingController();
    final String title = roleType == 'manager' ? '添加管理员' : '添加员工';
    final Color themeColor =
        roleType == 'manager' ? const Color(0xFFFF6B35) : Colors.blue;

    // 验证状态
    final ValueNotifier<bool> isPhoneValid = ValueNotifier<bool>(true);
    final ValueNotifier<String> phoneError = ValueNotifier<String>('');

    // 手机号验证函数
    bool validatePhone(String phone) {
      if (phone.isEmpty) {
        phoneError.value = '请输入手机号';
        return false;
      }

      // 检查是否为纯数字
      if (!RegExp(r'^[0-9]+$').hasMatch(phone)) {
        phoneError.value = '手机号只能包含数字';
        return false;
      }

      // 检查长度（中国手机号11位）
      if (phone.length != 11) {
        phoneError.value = '手机号应为11位数字';
        return false;
      }

      // 检查是否以1开头
      if (!phone.startsWith('1')) {
        phoneError.value = '手机号应以1开头';
        return false;
      }

      phoneError.value = '';
      return true;
    }

    // 监听手机号输入变化
    phoneController.addListener(() {
      final phone = phoneController.text.trim();
      isPhoneValid.value = validatePhone(phone);
    });

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部图标
              Container(
                width: 60.w,
                height: 60.w,
                decoration: BoxDecoration(
                  color: themeColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  roleType == 'manager'
                      ? Icons.admin_panel_settings
                      : Icons.person_add,
                  color: themeColor,
                  size: 32.w,
                ),
              ),

              SizedBox(height: 20.h),

              // 标题
              Text(
                title,
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),

              SizedBox(height: 24.h),

              // 输入框区域
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 姓名输入框
                  Row(
                    children: [
                      Icon(Icons.person_outline,
                          size: 16.w, color: Colors.grey.shade600),
                      SizedBox(width: 8.w),
                      Text(
                        '姓名',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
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
                      ),
                    ),
                  ),

                  SizedBox(height: 20.h),

                  // 手机号输入框
                  Row(
                    children: [
                      Icon(Icons.phone_outlined,
                          size: 16.w, color: Colors.grey.shade600),
                      SizedBox(width: 8.w),
                      Text(
                        '手机号',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade700,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8.h),
                  ValueListenableBuilder<bool>(
                    valueListenable: isPhoneValid,
                    builder: (context, isValid, child) {
                      return Container(
                        decoration: BoxDecoration(
                          color: Colors.grey.shade50,
                          borderRadius: BorderRadius.circular(12.r),
                          border: Border.all(
                            color: phoneController.text.isEmpty
                                ? Colors.grey.shade200
                                : (isValid ? Colors.green : Colors.red),
                            width:
                                isValid || phoneController.text.isEmpty ? 1 : 2,
                          ),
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
                          ),
                        ),
                      );
                    },
                  ),
                  // 错误提示
                  ValueListenableBuilder<String>(
                    valueListenable: phoneError,
                    builder: (context, error, child) {
                      if (error.isEmpty) return SizedBox.shrink();
                      return Padding(
                        padding: EdgeInsets.only(top: 4.h, left: 4.w),
                        child: Text(
                          error,
                          style: TextStyle(
                            color: Colors.red,
                            fontSize: 12.sp,
                          ),
                        ),
                      );
                    },
                  ),
                ],
              ),

              SizedBox(height: 24.h),

              // 按钮区域
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Get.back(),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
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
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        final name = nameController.text.trim();
                        final phone = phoneController.text.trim();

                        // 检查姓名
                        if (name.isEmpty) {
                          Fluttertoast.showToast(msg: '请输入姓名');
                          return;
                        }

                        // 检查手机号
                        if (phone.isEmpty) {
                          Fluttertoast.showToast(msg: '请输入手机号');
                          return;
                        }

                        // 验证手机号格式
                        if (!validatePhone(phone)) {
                          Fluttertoast.showToast(msg: phoneError.value);
                          return;
                        }

                        Get.back();
                        _handleAddMember(name, phone, roleType);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: themeColor,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        '确认',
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

    // 店长拥有所有权限，直接通过
    if (PermissionHelper.isOwner()) {
      _showRoleAdjustDialog(member);
      return;
    }

    // 管理员/员工权限检查
    if (currentRole == 'manager' && !PermissionHelper.canEditManagerRole()) {
      Fluttertoast.showToast(msg: '只有店长可以编辑管理员，如需修改请联系店长');
      return;
    }
    if (currentRole == 'staff' && !PermissionHelper.canEditStaffRole()) {
      Fluttertoast.showToast(msg: '您没有编辑员工的权限，请联系店长');
      return;
    }

    _showRoleAdjustDialog(member);
  }

  /// 显示角色调整对话框
  void _showRoleAdjustDialog(Map<String, dynamic> member) {
    final currentRole = member['role'] as String? ?? 'staff';
    String selectedRole = currentRole;
    final memberName = member['name'] ?? '成员';

    Get.dialog(
      StatefulBuilder(
        builder: (context, setDialogState) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Container(
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 顶部图标和用户信息
                  Container(
                    width: 60.w,
                    height: 60.w,
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.person_outline,
                      color: Colors.blue,
                      size: 32.w,
                    ),
                  ),

                  SizedBox(height: 16.h),

                  // 标题
                  Text(
                    '调整角色',
                    style: TextStyle(
                      fontSize: 20.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),

                  SizedBox(height: 8.h),

                  // 成员信息
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Row(
                      children: [
                        CircleAvatar(
                          radius: 16.w,
                          backgroundColor: Colors.blue,
                          child: Text(
                            memberName.isNotEmpty ? memberName[0] : '?',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                memberName,
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                              Text(
                                member['phone'] ?? '',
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

                  SizedBox(height: 20.h),

                  // 角色选择
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '选择新角色',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.grey.shade700,
                        ),
                      ),
                      SizedBox(height: 12.h),

                      // 只有店长可以设置管理员角色
                      if (PermissionHelper.canAddManager()) ...[
                        _buildRoleOption(
                          value: 'manager',
                          title: '管理员',
                          subtitle: '可以管理员工和部分设置',
                          icon: Icons.admin_panel_settings,
                          color: const Color(0xFFFF6B35),
                          isSelected: selectedRole == 'manager',
                          onTap: () {
                            setDialogState(() {
                              selectedRole = 'manager';
                            });
                          },
                        ),
                        SizedBox(height: 12.h),
                      ],

                      _buildRoleOption(
                        value: 'staff',
                        title: '员工',
                        subtitle: '可以处理日常业务操作',
                        icon: Icons.person,
                        color: Colors.blue,
                        isSelected: selectedRole == 'staff',
                        onTap: () {
                          setDialogState(() {
                            selectedRole = 'staff';
                          });
                        },
                      ),
                    ],
                  ),

                  SizedBox(height: 24.h),

                  // 按钮区域
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Get.back(),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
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
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: selectedRole != currentRole
                              ? () {
                                  Get.back();
                                  _handleRoleAdjust(member, selectedRole);
                                }
                              : null,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.blue,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12.r),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            '确认调整',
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
      ),
    );
  }

  /// 构建角色选择选项
  Widget _buildRoleOption({
    required String value,
    required String title,
    required String subtitle,
    required IconData icon,
    required Color color,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: isSelected ? color.withOpacity(0.1) : Colors.grey.shade50,
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: isSelected ? color : Colors.grey.shade200,
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 40.w,
              height: 40.w,
              decoration: BoxDecoration(
                color:
                    isSelected ? color.withOpacity(0.2) : Colors.grey.shade100,
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Icon(
                icon,
                color: isSelected ? color : Colors.grey.shade600,
                size: 20.w,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: isSelected ? color : Colors.black87,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey.shade600,
                    ),
                  ),
                ],
              ),
            ),
            if (isSelected)
              Container(
                width: 20.w,
                height: 20.w,
                decoration: BoxDecoration(
                  color: color,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check,
                  color: Colors.white,
                  size: 12.w,
                ),
              ),
          ],
        ),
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

    // 店长拥有所有权限，直接通过
    if (!PermissionHelper.isOwner()) {
      // 管理员/员工权限检查
      if (memberRole == 'manager' && !PermissionHelper.canRemoveManager()) {
        Fluttertoast.showToast(msg: '只有店长可以移除管理员，如需操作请联系店长');
        return;
      }
      if (memberRole == 'staff' && !PermissionHelper.canRemoveStaff()) {
        Fluttertoast.showToast(msg: '您没有移除员工的权限，请联系店长');
        return;
      }
    }

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 警告图标
              Container(
                width: 60.w,
                height: 60.w,
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.warning_rounded,
                  color: Colors.red,
                  size: 32.w,
                ),
              ),

              SizedBox(height: 20.h),

              // 标题
              Text(
                '确认移除',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),

              SizedBox(height: 16.h),

              // 成员信息卡片
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: Colors.red.withOpacity(0.2)),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 20.w,
                      backgroundColor: Colors.red,
                      child: Text(
                        (member['name']?.isNotEmpty == true)
                            ? member['name'][0]
                            : '?',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            member['name'] ?? '未知成员',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Text(
                            member['phone'] ?? '',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.grey.shade600,
                            ),
                          ),
                          SizedBox(height: 2.h),
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 8.w,
                              vertical: 2.h,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(6.r),
                            ),
                            child: Text(
                              member['role_display'] ?? '员工',
                              style: TextStyle(
                                fontSize: 10.sp,
                                color: Colors.grey.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 16.h),

              // 警告提示
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.orange.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(color: Colors.orange.withOpacity(0.3)),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.orange.shade700,
                      size: 16.w,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        '移除后，该成员将失去访问权限，此操作不可撤销',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.orange.shade700,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 24.h),

              // 按钮区域
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Get.back(),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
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
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Get.back();
                        _handleRemoveMember(member);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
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
          // 员工权限提示（仅员工可见）
          if (PermissionHelper.getCurrentRole() == 'staff') ...[
            Container(
              width: double.infinity,
              margin: EdgeInsets.only(bottom: 16.h),
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: Colors.orange.shade200, width: 1),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange.shade600,
                    size: 20.w,
                  ),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      '当前为员工账号，仅可查看成员信息',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.orange.shade700,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 权限设置按钮（仅店长可见）
          if (PermissionHelper.isOwner()) ...[
            Container(
              width: double.infinity,
              margin: EdgeInsets.only(bottom: 16.h),
              child: ElevatedButton.icon(
                onPressed: _openPermissionSettings,
                icon: Icon(Icons.settings_outlined, size: 18.w),
                label: Text('权限设置1'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.grey.shade100,
                  foregroundColor: Colors.grey.shade700,
                  elevation: 0,
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                ),
              ),
            ),
          ],

          // 添加成员部分（只有有添加权限的角色才能看到）
          if (PermissionHelper.isOwner() ||
              capabilities['can_add_staff'] == true) ...[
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
                if (PermissionHelper.isOwner()) ...[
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

                // 添加员工按钮（店长和管理员可见）
                if (PermissionHelper.isOwner() ||
                    capabilities['can_add_staff'] == true)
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

    // 店长拥有所有权限
    final isOwner = PermissionHelper.isOwner();
    final currentUserRole = PermissionHelper.getCurrentRole();

    // 员工角色绝对不能编辑或删除任何成员
    bool canEdit = false;
    bool canRemove = false;

    if (currentUserRole != 'staff') {
      // 只有非员工角色才能进行成员管理操作
      // 判断是否可以编辑此成员
      canEdit = isOwner ||
          (memberRole == 'manager' &&
              (capabilities['can_edit_manager'] ?? false)) ||
          (memberRole == 'staff' && (capabilities['can_edit_staff'] ?? false));

      // 判断是否可以移除此成员
      canRemove = isOwner ||
          (memberRole == 'manager' &&
              (capabilities['can_remove_manager'] ?? false)) ||
          (memberRole == 'staff' &&
              (capabilities['can_remove_staff'] ?? false));
    }

    // 店长角色固定不可修改或删除
    if (memberRole == 'own' || memberRole == 'owner') {
      canEdit = false;
      canRemove = false;
    }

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

            // 店长自己的账号显示锁定图标
            if (!canEdit &&
                !canRemove &&
                (memberRole == 'own' || memberRole == 'owner'))
              Tooltip(
                message: '店长账号不可修改',
                child: Icon(
                  Icons.lock,
                  color: Colors.orange[400],
                  size: 20.w,
                ),
              ),

            // 员工角色看到的只读标识
            if (currentUserRole == 'staff')
              Tooltip(
                message: '当前为员工身份，仅可查看',
                child: Icon(
                  Icons.visibility,
                  color: Colors.grey[400],
                  size: 20.w,
                ),
              )
            // 其他只读标识（如果不可编辑也不可移除且不是店长）
            else if (!canEdit &&
                !canRemove &&
                memberRole != 'own' &&
                memberRole != 'owner')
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

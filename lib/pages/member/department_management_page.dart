import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../utils/permission_helper.dart';
import '../../services/department_service.dart';

/// 部门管理页面
/// 仅店长可以创建/编辑/删除部门
class DepartmentManagementPage extends StatefulWidget {
  const DepartmentManagementPage({Key? key}) : super(key: key);

  @override
  State<DepartmentManagementPage> createState() =>
      _DepartmentManagementPageState();
}

class _DepartmentManagementPageState extends State<DepartmentManagementPage> {
  bool _isLoading = false;
  List<Map<String, dynamic>> _departments = [];

  @override
  void initState() {
    super.initState();
    _loadDepartments();
  }

  /// 加载部门列表
  Future<void> _loadDepartments() async {
    setState(() {
      _isLoading = true;
    });

    try {
      print('🔍 [部门管理页面] 开始加载部门列表');
      final result = await DepartmentService.getDepartments();

      if (result['success'] == true) {
        final data = result['data'];
        final departmentList = data['departments'] as List;

        setState(() {
          _departments = departmentList
              .map((dept) => {
                    'id': dept['id'],
                    'name': dept['name'] ?? '',
                    'code': dept['code'] ?? '',
                    'description': dept['description'] ?? '',
                    'sort_order': dept['sort_order'] ?? 0,
                    'member_count': dept['member_count'] ?? 0,
                    'created_at': dept['created_at'] ?? '',
                  })
              .toList();
        });

        print('✅ [部门管理页面] 成功加载 ${_departments.length} 个部门');
      } else {
        print('❌ [部门管理页面] 加载失败: ${result['message']}');
        Fluttertoast.showToast(msg: result['message'] ?? '加载部门失败');
      }
    } catch (e) {
      print('❌ [部门管理页面] 加载部门异常: $e');
      Fluttertoast.showToast(msg: '网络错误，请重试');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 显示创建部门对话框
  void _showCreateDepartmentDialog() {
    if (PermissionHelper.getUserLevel() != 1) {
      Fluttertoast.showToast(msg: '只有店长可以创建部门');
      return;
    }

    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          child: Padding(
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
                SizedBox(height: 20.h),

                // 标题
                Text(
                  '创建部门',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 24.h),

                // 部门名称输入
                Text(
                  '部门名称 *',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[700],
                  ),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    hintText: '请输入部门名称',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                  ),
                ),
                SizedBox(height: 20.h),

                // 部门描述输入
                Text(
                  '部门描述',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[700],
                  ),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: '请输入部门描述（可选）',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                  ),
                ),

                const Spacer(),

                // 创建按钮
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      final name = nameController.text.trim();
                      if (name.isEmpty) {
                        Fluttertoast.showToast(msg: '请输入部门名称');
                        return;
                      }

                      final result = await DepartmentService.createDepartment(
                        name: name,
                        description: descriptionController.text.trim(),
                      );

                      if (result['success'] == true) {
                        Fluttertoast.showToast(msg: '创建成功');
                        Navigator.pop(context);
                        _loadDepartments();
                      } else {
                        Fluttertoast.showToast(
                            msg: result['message'] ?? '创建失败');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 16.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      '创建部门',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
                SizedBox(height: MediaQuery.of(context).padding.bottom),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 显示编辑部门对话框
  void _showEditDepartmentDialog(Map<String, dynamic> department) {
    if (PermissionHelper.getUserLevel() != 1) {
      Fluttertoast.showToast(msg: '只有店长可以编辑部门');
      return;
    }

    final nameController = TextEditingController(text: department['name']);
    final descriptionController =
        TextEditingController(text: department['description']);

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (BuildContext context) {
        return Container(
          height: MediaQuery.of(context).size.height * 0.6,
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24.r)),
          ),
          child: Padding(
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
                SizedBox(height: 20.h),

                // 标题
                Text(
                  '编辑部门',
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 24.h),

                // 部门名称输入
                Text(
                  '部门名称 *',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[700],
                  ),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: nameController,
                  decoration: InputDecoration(
                    hintText: '请输入部门名称',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                  ),
                ),
                SizedBox(height: 20.h),

                // 部门描述输入
                Text(
                  '部门描述',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.grey[700],
                  ),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: descriptionController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: '请输入部门描述（可选）',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                  ),
                ),

                const Spacer(),

                // 保存按钮
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () async {
                      final name = nameController.text.trim();
                      if (name.isEmpty) {
                        Fluttertoast.showToast(msg: '请输入部门名称');
                        return;
                      }

                      final result = await DepartmentService.updateDepartment(
                        departmentId: department['id'],
                        name: name,
                        description: descriptionController.text.trim(),
                      );

                      if (result['success'] == true) {
                        Fluttertoast.showToast(msg: '更新成功');
                        Navigator.pop(context);
                        _loadDepartments();
                      } else {
                        Fluttertoast.showToast(
                            msg: result['message'] ?? '更新失败');
                      }
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 16.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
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
                SizedBox(height: MediaQuery.of(context).padding.bottom),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 显示更多操作底部弹窗
  void _showMoreOptionsBottomSheet(Map<String, dynamic> department) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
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
              // 顶部指示条
              Container(
                margin: EdgeInsets.only(top: 12.h),
                width: 48.w,
                height: 5.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(3.r),
                ),
              ),
              SizedBox(height: 20.h),

              // 标题区域
              Container(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF6B35), Color(0xFFFF8A50)],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(14.r),
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFFFF6B35).withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.folder_outlined,
                        size: 24.sp,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(width: 16.w),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            department['name'] ?? '部门',
                            style: TextStyle(
                              fontSize: 20.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          Text(
                            '${department['member_count'] ?? 0} 名成员',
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
              ),
              SizedBox(height: 24.h),

              // 分隔线
              Container(
                margin: EdgeInsets.symmetric(horizontal: 20.w),
                height: 1,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [
                      Colors.grey[200]!.withOpacity(0),
                      Colors.grey[300]!,
                      Colors.grey[200]!.withOpacity(0),
                    ],
                  ),
                ),
              ),
              SizedBox(height: 16.h),

              // 操作选项
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Column(
                  children: [
                    // 编辑按钮
                    _buildBottomSheetOption(
                      icon: Icons.edit_outlined,
                      title: '编辑部门',
                      subtitle: '修改部门名称和信息',
                      iconColor: const Color(0xFF2196F3),
                      iconBgColor: const Color(0xFF2196F3).withOpacity(0.1),
                      onTap: () {
                        Navigator.pop(context);
                        _showEditDepartmentDialog(department);
                      },
                    ),
                    SizedBox(height: 12.h),
                    // 删除按钮
                    _buildBottomSheetOption(
                      icon: Icons.delete_outline,
                      title: '删除部门',
                      subtitle: '永久删除此部门',
                      iconColor: Colors.red,
                      iconBgColor: Colors.red.withOpacity(0.1),
                      isDestructive: true,
                      onTap: () {
                        Navigator.pop(context);
                        _showDeleteConfirmDialog(department);
                      },
                    ),
                  ],
                ),
              ),
              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建底部弹窗选项
  Widget _buildBottomSheetOption({
    required IconData icon,
    required String title,
    required String subtitle,
    required Color iconColor,
    required Color iconBgColor,
    required VoidCallback onTap,
    bool isDestructive = false,
  }) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(16.r),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: isDestructive ? Colors.red.withOpacity(0.05) : Colors.grey[50],
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color:
                isDestructive ? Colors.red.withOpacity(0.2) : Colors.grey[200]!,
            width: 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(10.w),
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(icon, size: 22.sp, color: iconColor),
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
                      color: isDestructive ? Colors.red : Colors.black87,
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            Icon(
              Icons.arrow_forward_ios,
              size: 16.sp,
              color: Colors.grey[400],
            ),
          ],
        ),
      ),
    );
  }

  /// 显示删除确认对话框
  void _showDeleteConfirmDialog(Map<String, dynamic> department) {
    if (PermissionHelper.getUserLevel() != 1) {
      Fluttertoast.showToast(msg: '只有店长可以删除部门');
      return;
    }

    final memberCount = department['member_count'] ?? 0;
    final hasMember = memberCount > 0;

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: 320.w,
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24.r),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.15),
                blurRadius: 30,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: hasMember
                      ? Colors.orange.withOpacity(0.1)
                      : Colors.red.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  hasMember
                      ? Icons.warning_amber_rounded
                      : Icons.delete_forever_rounded,
                  size: 48.sp,
                  color: hasMember ? Colors.orange : Colors.red,
                ),
              ),
              SizedBox(height: 20.h),

              // 标题
              Text(
                hasMember ? '无法删除' : '确认删除',
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 12.h),

              // 内容
              Text(
                hasMember
                    ? '该部门还有 $memberCount 名成员\n请先将成员移出部门后再删除'
                    : '确定要删除「${department['name']}」部门吗？\n此操作不可恢复',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15.sp,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              SizedBox(height: 28.h),

              // 按钮
              if (hasMember)
                // 只有一个知道了按钮
                SizedBox(
                  width: double.infinity,
                  height: 50.h,
                  child: ElevatedButton(
                    onPressed: () => Navigator.pop(context),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14.r),
                      ),
                    ),
                    child: Text(
                      '知道了',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                )
              else
                // 取消和删除按钮
                Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 50.h,
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.grey[700],
                            side: BorderSide(color: Colors.grey[300]!),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                          ),
                          child: Text(
                            '取消',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: SizedBox(
                        height: 50.h,
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(context);
                            final result =
                                await DepartmentService.deleteDepartment(
                                    department['id']);
                            if (result['success'] == true) {
                              Fluttertoast.showToast(msg: '删除成功');
                              _loadDepartments();
                            } else {
                              Fluttertoast.showToast(
                                  msg: result['message'] ?? '删除失败');
                            }
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            elevation: 0,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14.r),
                            ),
                          ),
                          child: Text(
                            '删除',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                            ),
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

  @override
  Widget build(BuildContext context) {
    final isOwner = PermissionHelper.getUserLevel() == 1;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('部门管理1'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: true,
      ),
      body: Stack(
        children: [
          // 部门列表
          _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _departments.isEmpty
                  ? _buildEmptyState()
                  : _buildDepartmentList(),

          // 底部添加按钮（仅店长可见）
          if (isOwner) _buildBottomAddButton(),
        ],
      ),
    );
  }

  /// 构建空状态
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.folder_off_outlined,
            size: 64.sp,
            color: Colors.grey[400],
          ),
          SizedBox(height: 16.h),
          Text(
            '暂无部门',
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '点击下方按钮创建第一个部门',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[400],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建部门列表
  Widget _buildDepartmentList() {
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 100.h),
      itemCount: _departments.length,
      itemBuilder: (context, index) {
        return _buildDepartmentItem(_departments[index]);
      },
    );
  }

  /// 构建部门项
  Widget _buildDepartmentItem(Map<String, dynamic> department) {
    final isOwner = PermissionHelper.getUserLevel() == 1;
    final memberCount = department['member_count'] ?? 0;

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: isOwner ? () => _showEditDepartmentDialog(department) : null,
          borderRadius: BorderRadius.circular(16.r),
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Row(
              children: [
                // 部门图标
                Container(
                  width: 48.w,
                  height: 48.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Icon(
                    Icons.group_work_outlined,
                    color: const Color(0xFFFF6B35),
                    size: 24.sp,
                  ),
                ),
                SizedBox(width: 16.w),

                // 部门信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        department['name'] ?? '',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Row(
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 14.sp,
                            color: Colors.grey[500],
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            '$memberCount 人',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.grey[500],
                            ),
                          ),
                          if (department['description']?.isNotEmpty ==
                              true) ...[
                            SizedBox(width: 12.w),
                            Expanded(
                              child: Text(
                                department['description'],
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: Colors.grey[400],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),

                // 操作按钮（仅店长可见）
                if (isOwner)
                  GestureDetector(
                    onTap: () => _showMoreOptionsBottomSheet(department),
                    child: Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Icon(
                        Icons.more_horiz,
                        color: Colors.grey[600],
                        size: 22.sp,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 构建底部添加按钮
  Widget _buildBottomAddButton() {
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
          onPressed: _showCreateDepartmentDialog,
          icon: const Icon(Icons.add, size: 20),
          label: Text(
            '创建部门',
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
}

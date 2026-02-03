import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/config/api_config.dart';

/// 身份管理页面
/// 管理餐厅自定义角色
class RoleManagementPage extends StatefulWidget {
  const RoleManagementPage({Key? key}) : super(key: key);

  @override
  State<RoleManagementPage> createState() => _RoleManagementPageState();
}

class _RoleManagementPageState extends State<RoleManagementPage> {
  final ApiService _apiService = ApiService();

  // 页面状态
  bool _isLoading = true;
  List<Map<String, dynamic>> _roles = [];
  int? _restaurantId; // 当前餐厅ID

  @override
  void initState() {
    super.initState();
    _loadRestaurantId();
  }

  /// 获取当前餐厅ID
  Future<void> _loadRestaurantId() async {
    try {
      // 通过调用商家信息API获取当前用户管理的餐厅ID
      final response = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/permission-settings/');

      if (response.data['success'] == true) {
        final data = response.data['data'];
        final restaurantId = data['restaurant_id'];

        if (restaurantId != null) {
          setState(() {
            _restaurantId = restaurantId;
          });
          print('✅ 获取餐厅ID成功: $_restaurantId');
          _loadRoles();
        } else {
          _showErrorSnackbar('未找到管理的餐厅');
        }
      } else {
        throw Exception(response.data['message'] ?? '获取餐厅信息失败');
      }
    } catch (e) {
      print('❌ 获取餐厅ID失败: $e');
      _showErrorSnackbar('获取餐厅信息失败: $e');
    }
  }

  /// 加载角色列表
  Future<void> _loadRoles() async {
    if (_restaurantId == null) return;

    try {
      setState(() => _isLoading = true);

      final response = await _apiService.get(
        '${ApiConfig.baseUrl}/user/restaurant-roles/?restaurant_id=$_restaurantId',
      );

      if (response.data['code'] == 200) {
        setState(() {
          _roles = List<Map<String, dynamic>>.from(response.data['data'] ?? []);
          _isLoading = false;
        });
        print('✅ 角色加载成功，共 ${_roles.length} 个角色');
      } else {
        throw Exception(response.data['message'] ?? '获取角色列表失败');
      }
    } catch (e) {
      print('❌ 加载角色失败: $e');
      setState(() => _isLoading = false);
      _showErrorSnackbar('加载角色失败: $e');
    }
  }

  /// 显示添加角色对话框
  Future<void> _showAddRoleDialog() async {
    final nameController = TextEditingController();
    final descriptionController = TextEditingController();

    return showDialog(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Row(
            children: [
              Icon(Icons.add_circle_outline, color: const Color(0xFFFF6B35)),
              SizedBox(width: 8.w),
              Text(
                '添加新身份',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: '身份名称',
                  hintText: '如：前厅管理员、后厨管理员',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  prefixIcon: Icon(Icons.label_outline),
                ),
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: descriptionController,
                maxLines: 3,
                decoration: InputDecoration(
                  labelText: '身份描述（可选）',
                  hintText: '描述该身份的职责和权限范围',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  prefixIcon: Icon(Icons.description_outlined),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                '取消',
                style: TextStyle(color: Colors.grey.shade600),
              ),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                final description = descriptionController.text.trim();

                if (name.isEmpty) {
                  _showErrorSnackbar('请填写身份名称');
                  return;
                }

                Navigator.pop(context);
                await _addRole(name, description);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text('添加'),
            ),
          ],
        );
      },
    );
  }

  /// 自动生成角色代码
  String _generateRoleCode(String name) {
    // 基于角色名称生成代码：转换为拼音首字母或简化标识
    // 移除空格并转换为小写，添加时间戳确保唯一性
    final timestamp =
        DateTime.now().millisecondsSinceEpoch.toString().substring(7);
    final simplifiedName =
        name.replaceAll(RegExp(r'[^\w\u4e00-\u9fa5]'), '').toLowerCase();

    // 如果是中文，取前几个字符；如果是英文，保持原样
    String baseCode;
    if (simplifiedName.length <= 10) {
      baseCode = simplifiedName;
    } else {
      baseCode = simplifiedName.substring(0, 10);
    }

    return '${baseCode}_$timestamp';
  }

  /// 添加角色
  Future<void> _addRole(String name, String description) async {
    try {
      // 自动生成角色代码：基于名称生成唯一标识
      final code = _generateRoleCode(name);

      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/user/restaurant-roles/',
        data: {
          'unified_restaurant': _restaurantId,
          'name': name,
          'code': code,
          'description': description,
          'role_type': 'custom',
        },
      );

      if (response.data['code'] == 200) {
        _showSuccessSnackbar('身份添加成功');
        await _loadRoles(); // 重新加载列表
      } else {
        throw Exception(response.data['message'] ?? '添加身份失败');
      }
    } catch (e) {
      print('❌ 添加角色失败: $e');
      _showErrorSnackbar('添加身份失败: $e');
    }
  }

  /// 删除角色
  Future<void> _deleteRole(int roleId, String roleName) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Row(
            children: [
              Icon(Icons.warning, color: Colors.orange),
              SizedBox(width: 8.w),
              Text('确认删除'),
            ],
          ),
          content: Text('确定要删除身份"$roleName"吗？\n\n注意：已分配给员工的身份无法删除。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: Text('取消'),
            ),
            ElevatedButton(
              onPressed: () => Navigator.pop(context, true),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: Text('删除'),
            ),
          ],
        );
      },
    );

    if (confirmed == true) {
      try {
        final response = await _apiService.delete(
          '${ApiConfig.baseUrl}/user/restaurant-roles/$roleId/',
        );

        if (response.data['code'] == 200) {
          _showSuccessSnackbar('身份删除成功');
          await _loadRoles(); // 重新加载列表
        } else {
          throw Exception(response.data['message'] ?? '删除身份失败');
        }
      } catch (e) {
        print('❌ 删除角色失败: $e');
        _showErrorSnackbar('删除身份失败: $e');
      }
    }
  }

  /// 显示成功提示
  void _showSuccessSnackbar(String message) {
    Get.snackbar(
      '操作成功',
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
      '操作失败',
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

  /// 构建角色卡片
  Widget _buildRoleCard(Map<String, dynamic> role) {
    final roleName = role['name'] ?? '';
    final roleCode = role['code'] ?? '';
    final roleDescription = role['description'] ?? '';
    final roleType = role['role_type'] ?? 'custom';
    final userCount = role['user_count'] ?? 0;
    final isSystemRole = roleType == 'system';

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
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题行
            Row(
              children: [
                // 角色图标
                Container(
                  width: 40.w,
                  height: 40.w,
                  decoration: BoxDecoration(
                    color: isSystemRole
                        ? Colors.blue.shade100
                        : const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Icon(
                    isSystemRole
                        ? Icons.admin_panel_settings
                        : Icons.person_outline,
                    color: isSystemRole
                        ? Colors.blue.shade600
                        : const Color(0xFFFF6B35),
                    size: 20.w,
                  ),
                ),
                SizedBox(width: 12.w),

                // 角色信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            roleName,
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(width: 8.w),
                          // 系统角色标识
                          if (isSystemRole)
                            Container(
                              padding: EdgeInsets.symmetric(
                                horizontal: 6.w,
                                vertical: 2.h,
                              ),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade100,
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                              child: Text(
                                '系统',
                                style: TextStyle(
                                  fontSize: 10.sp,
                                  color: Colors.blue.shade700,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                        ],
                      ),
                      // SizedBox(height: 4.h),
                      // Text(
                      //   '标识: $roleCode',
                      //   style: TextStyle(
                      //     fontSize: 12.sp,
                      //     color: Colors.grey.shade600,
                      //   ),
                      // ),
                    ],
                  ),
                ),

                // 删除按钮（仅自定义角色显示）
                if (!isSystemRole)
                  IconButton(
                    onPressed: () => _deleteRole(role['id'], roleName),
                    icon: Icon(
                      Icons.delete_outline,
                      color: Colors.red.shade400,
                      size: 20.w,
                    ),
                    tooltip: '删除身份',
                  ),
              ],
            ),

            // 描述
            if (roleDescription.isNotEmpty) ...[
              SizedBox(height: 12.h),
              Text(
                roleDescription,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey.shade700,
                  height: 1.4,
                ),
              ),
            ],

            // 使用统计
            SizedBox(height: 12.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.people_outline,
                    color: Colors.grey.shade600,
                    size: 16.w,
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    '$userCount 人使用',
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
          '身份管理',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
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
                    '加载身份列表中...',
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
                // 说明卡片
                Container(
                  margin: EdgeInsets.all(16.w),
                  padding: EdgeInsets.all(16.w),
                  decoration: BoxDecoration(
                    color: Colors.blue.shade50,
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: Colors.blue.shade200, width: 1),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.info_outline,
                        color: Colors.blue.shade700,
                        size: 20.w,
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Text(
                          '您可以为餐厅创建自定义身份，如前厅管理员、后厨管理员等，然后在权限设置中为每个身份配置不同的功能权限。',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.blue.shade800,
                            height: 1.4,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                // 角色列表
                Expanded(
                  child: _roles.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.admin_panel_settings_outlined,
                                size: 80.w,
                                color: Colors.grey.shade400,
                              ),
                              SizedBox(height: 16.h),
                              Text(
                                '暂无自定义身份',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: Colors.grey.shade600,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                              SizedBox(height: 8.h),
                              Text(
                                '点击右下角按钮添加新身份',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.grey.shade500,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: EdgeInsets.symmetric(horizontal: 16.w),
                          itemCount: _roles.length,
                          itemBuilder: (context, index) {
                            return _buildRoleCard(_roles[index]);
                          },
                        ),
                ),
              ],
            ),

      // 添加身份按钮
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _showAddRoleDialog,
        backgroundColor: const Color(0xFFFF6B35),
        icon: Icon(Icons.add, color: Colors.white),
        label: Text(
          '添加身份',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
    );
  }
}

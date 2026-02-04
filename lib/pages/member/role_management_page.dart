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

  /// 显示添加角色对话框（重新设计的版本）
  Future<void> _showAddRoleDialog() async {
    final nameController = TextEditingController();
    int selectedLevel = 2; // 默认选择管理层

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
              ),
              elevation: 0,
              backgroundColor: Colors.transparent,
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 简化的顶部标题区域
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(24.w, 24.w, 24.w, 16.w),
                      child: Column(
                        children: [
                          // 小型图标
                          Container(
                            width: 48.w,
                            height: 48.w,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B35).withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.person_add,
                              size: 24.sp,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          // 标题
                          Text(
                            '添加新身份',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          // 简化副标题
                          Text(
                            '创建自定义角色',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 主要内容区域
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(horizontal: 24.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 身份名称输入
                            Text(
                              '身份名称',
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
                                border: Border.all(
                                  color: Colors.grey.shade200,
                                  width: 1,
                                ),
                              ),
                              child: TextField(
                                controller: nameController,
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: Colors.black87,
                                ),
                                decoration: InputDecoration(
                                  hintText: '后厨主管',
                                  hintStyle: TextStyle(
                                    color: Colors.grey.shade400,
                                    fontSize: 14.sp,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 16.w,
                                    vertical: 16.h,
                                  ),
                                  prefixIcon: Container(
                                    margin: EdgeInsets.only(right: 12.w),
                                    child: Icon(
                                      Icons.badge_outlined,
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

                            // 身份级别选择
                            Text(
                              '身份级别',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            SizedBox(height: 12.h),

                            // 管理层选项
                            Container(
                              margin: EdgeInsets.only(bottom: 12.h),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(
                                  color: selectedLevel == 2
                                      ? const Color(0xFFFF6B35)
                                      : Colors.grey.shade200,
                                  width: selectedLevel == 2 ? 2 : 1,
                                ),
                                color: selectedLevel == 2
                                    ? const Color(0xFFFF6B35).withOpacity(0.05)
                                    : Colors.white,
                              ),
                              child: RadioListTile<int>(
                                value: 2,
                                groupValue: selectedLevel,
                                onChanged: (value) {
                                  setState(() {
                                    selectedLevel = value!;
                                  });
                                },
                                activeColor: const Color(0xFFFF6B35),
                                title: Row(
                                  children: [
                                    Icon(
                                      Icons.supervisor_account,
                                      color: selectedLevel == 2
                                          ? const Color(0xFFFF6B35)
                                          : Colors.grey.shade600,
                                      size: 20.sp,
                                    ),
                                    SizedBox(width: 8.w),
                                    Text(
                                      '管理层（可管理员工）',
                                      style: TextStyle(
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.w600,
                                        color: selectedLevel == 2
                                            ? const Color(0xFFFF6B35)
                                            : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding:
                                      EdgeInsets.only(left: 28.w, top: 4.h),
                                  child: Text(
                                    '可以添加和管理员工，但无法管理其他管理层',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 8.h,
                                ),
                              ),
                            ),

                            // 员工选项
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(
                                  color: selectedLevel == 3
                                      ? const Color(0xFFFF6B35)
                                      : Colors.grey.shade200,
                                  width: selectedLevel == 3 ? 2 : 1,
                                ),
                                color: selectedLevel == 3
                                    ? const Color(0xFFFF6B35).withOpacity(0.05)
                                    : Colors.white,
                              ),
                              child: RadioListTile<int>(
                                value: 3,
                                groupValue: selectedLevel,
                                onChanged: (value) {
                                  setState(() {
                                    selectedLevel = value!;
                                  });
                                },
                                activeColor: const Color(0xFFFF6B35),
                                title: Row(
                                  children: [
                                    Icon(
                                      Icons.person,
                                      color: selectedLevel == 3
                                          ? const Color(0xFFFF6B35)
                                          : Colors.grey.shade600,
                                      size: 20.sp,
                                    ),
                                    SizedBox(width: 8.w),
                                    Text(
                                      '员工（仅业务操作）',
                                      style: TextStyle(
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.w600,
                                        color: selectedLevel == 3
                                            ? const Color(0xFFFF6B35)
                                            : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding:
                                      EdgeInsets.only(left: 28.w, top: 4.h),
                                  child: Text(
                                    '只能进行日常业务操作，无管理权限',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 8.h,
                                ),
                              ),
                            ),

                            SizedBox(height: 20.h),

                            // 精简的说明文字
                            Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                color: Colors.blue.shade50,
                                borderRadius: BorderRadius.circular(8.r),
                                border: Border.all(
                                  color: Colors.blue.shade100,
                                  width: 1,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Icon(
                                    Icons.info_outline,
                                    color: Colors.blue.shade600,
                                    size: 16.sp,
                                  ),
                                  SizedBox(width: 8.w),
                                  Expanded(
                                    child: Text(
                                      '管理层可添加和管理员工，但无法管理其他管理层',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: Colors.blue.shade600,
                                        height: 1.4,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            SizedBox(height: 20.h),
                          ],
                        ),
                      ),
                    ),

                    // 底部固定按钮区域
                    Container(
                      padding: EdgeInsets.fromLTRB(24.w, 16.w, 24.w, 24.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(16.r),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: Colors.grey.shade100,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          // 取消按钮
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                side: BorderSide(
                                  color: Colors.grey.shade300,
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              child: Text(
                                '取消',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ),

                          SizedBox(width: 16.w),

                          // 添加按钮
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                final name = nameController.text.trim();

                                if (name.isEmpty) {
                                  _showErrorSnackbar('请填写身份名称');
                                  return;
                                }

                                Navigator.pop(context);
                                await _createRoleWithLevel(name, selectedLevel);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF6B35),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                elevation: 0,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.add,
                                    size: 18.sp,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 6.w),
                                  Text(
                                    '添加身份',
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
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

  /// 添加带有级别的角色
  Future<void> _createRoleWithLevel(String name, int level) async {
    try {
      // 自动生成角色代码：基于名称生成唯一标识
      final code = _generateRoleCode(name);

      // 根据级别生成描述
      final description =
          level == 2 ? '可以添加和管理员工，但无法管理其他管理层' : '只能进行日常业务操作，无管理权限';

      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/user/restaurant-roles/',
        data: {
          'unified_restaurant': _restaurantId,
          'name': name,
          'code': code,
          'description': description,
          'level': level,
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

  /// 构建美化的角色卡片
  Widget _buildRoleCard(Map<String, dynamic> role) {
    final roleName = role['name'] ?? '';
    final roleDescription = role['description'] ?? '';
    final roleType = role['role_type'] ?? 'custom';
    final userCount = role['user_count'] ?? 0;
    final level = role['level'] ?? 3; // 默认为3级（员工）
    final isSystemRole = roleType == 'system';

    // 根据级别获取级别信息
    String levelName = '';
    Color levelColor = Colors.grey;
    IconData levelIcon = Icons.person;

    switch (level) {
      case 1:
        levelName = '店长';
        levelColor = Colors.purple;
        levelIcon = Icons.star;
        break;
      case 2:
        levelName = '管理层';
        levelColor = const Color(0xFFFF6B35);
        levelIcon = Icons.supervisor_account;
        break;
      case 3:
      default:
        levelName = '员工';
        levelColor = Colors.blue;
        levelIcon = Icons.person;
        break;
    }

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
          onTap: null, // 移除点击编辑功能，改为通过更多按钮操作
          child: Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题行
                Row(
                  children: [
                    // 角色图标（使用级别颜色和图标）
                    Container(
                      width: 40.w,
                      height: 40.w,
                      decoration: BoxDecoration(
                        color: isSystemRole
                            ? Colors.blue.shade100
                            : levelColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(10.r),
                      ),
                      child: Icon(
                        isSystemRole ? Icons.admin_panel_settings : levelIcon,
                        color: isSystemRole ? Colors.blue.shade600 : levelColor,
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
                              // 级别标识
                              Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 8.w,
                                  vertical: 3.h,
                                ),
                                decoration: BoxDecoration(
                                  color: levelColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(12.r),
                                  border: Border.all(
                                    color: levelColor.withOpacity(0.3),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      levelIcon,
                                      size: 12.sp,
                                      color: levelColor,
                                    ),
                                    SizedBox(width: 4.w),
                                    Text(
                                      levelName,
                                      style: TextStyle(
                                        fontSize: 11.sp,
                                        color: levelColor,
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ],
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
                        ],
                      ),
                    ),

                    // 更多按钮（仅自定义角色）
                    if (!isSystemRole)
                      GestureDetector(
                        onTap: () => _showRoleActionSheet(role),
                        child: Container(
                          width: 32.w,
                          height: 32.w,
                          decoration: BoxDecoration(
                            color: Colors.grey.shade100,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.more_horiz,
                            color: Colors.grey.shade600,
                            size: 16.sp,
                          ),
                        ),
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
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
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
        ),
      ),
    );
  }

  /// 显示编辑角色对话框
  Future<void> _showEditRoleDialog(Map<String, dynamic> role) async {
    final nameController = TextEditingController(text: role['name'] ?? '');
    int selectedLevel = role['level'] ?? 3; // 当前级别

    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setState) {
            return Dialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16.r),
              ),
              elevation: 0,
              backgroundColor: Colors.transparent,
              child: Container(
                width: double.infinity,
                constraints: BoxConstraints(
                  maxHeight: MediaQuery.of(context).size.height * 0.75,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.1),
                      blurRadius: 20,
                      offset: Offset(0, 10),
                    ),
                  ],
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 简化的顶部标题区域
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.fromLTRB(24.w, 24.w, 24.w, 16.w),
                      child: Column(
                        children: [
                          // 小型图标
                          Container(
                            width: 48.w,
                            height: 48.w,
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B35).withOpacity(0.1),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.edit,
                              size: 24.sp,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          // 标题
                          Text(
                            '编辑身份',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87,
                            ),
                          ),
                          SizedBox(height: 4.h),
                          // 简化副标题
                          Text(
                            '修改角色信息',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[600],
                            ),
                          ),
                        ],
                      ),
                    ),

                    // 主要内容区域
                    Flexible(
                      child: SingleChildScrollView(
                        padding: EdgeInsets.symmetric(horizontal: 24.w),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            // 身份名称输入
                            Text(
                              '身份名称',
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
                                border: Border.all(
                                  color: Colors.grey.shade200,
                                  width: 1,
                                ),
                              ),
                              child: TextField(
                                controller: nameController,
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  color: Colors.black87,
                                ),
                                decoration: InputDecoration(
                                  hintText: '角色名称',
                                  hintStyle: TextStyle(
                                    color: Colors.grey.shade400,
                                    fontSize: 14.sp,
                                  ),
                                  border: InputBorder.none,
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: 16.w,
                                    vertical: 16.h,
                                  ),
                                  prefixIcon: Container(
                                    margin: EdgeInsets.only(right: 12.w),
                                    child: Icon(
                                      Icons.badge_outlined,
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

                            // 身份级别选择
                            Text(
                              '身份级别',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.black87,
                              ),
                            ),
                            SizedBox(height: 12.h),

                            // 管理层选项
                            Container(
                              margin: EdgeInsets.only(bottom: 12.h),
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(
                                  color: selectedLevel == 2
                                      ? const Color(0xFFFF6B35)
                                      : Colors.grey.shade200,
                                  width: selectedLevel == 2 ? 2 : 1,
                                ),
                                color: selectedLevel == 2
                                    ? const Color(0xFFFF6B35).withOpacity(0.05)
                                    : Colors.white,
                              ),
                              child: RadioListTile<int>(
                                value: 2,
                                groupValue: selectedLevel,
                                onChanged: (value) {
                                  setState(() {
                                    selectedLevel = value!;
                                  });
                                },
                                activeColor: const Color(0xFFFF6B35),
                                title: Row(
                                  children: [
                                    Icon(
                                      Icons.supervisor_account,
                                      color: selectedLevel == 2
                                          ? const Color(0xFFFF6B35)
                                          : Colors.grey.shade600,
                                      size: 20.sp,
                                    ),
                                    SizedBox(width: 8.w),
                                    Text(
                                      '管理层（可管理员工）',
                                      style: TextStyle(
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.w600,
                                        color: selectedLevel == 2
                                            ? const Color(0xFFFF6B35)
                                            : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding:
                                      EdgeInsets.only(left: 28.w, top: 4.h),
                                  child: Text(
                                    '可以添加和管理员工，但无法管理其他管理层',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 8.h,
                                ),
                              ),
                            ),

                            // 员工选项
                            Container(
                              decoration: BoxDecoration(
                                borderRadius: BorderRadius.circular(12.r),
                                border: Border.all(
                                  color: selectedLevel == 3
                                      ? const Color(0xFFFF6B35)
                                      : Colors.grey.shade200,
                                  width: selectedLevel == 3 ? 2 : 1,
                                ),
                                color: selectedLevel == 3
                                    ? const Color(0xFFFF6B35).withOpacity(0.05)
                                    : Colors.white,
                              ),
                              child: RadioListTile<int>(
                                value: 3,
                                groupValue: selectedLevel,
                                onChanged: (value) {
                                  setState(() {
                                    selectedLevel = value!;
                                  });
                                },
                                activeColor: const Color(0xFFFF6B35),
                                title: Row(
                                  children: [
                                    Icon(
                                      Icons.person,
                                      color: selectedLevel == 3
                                          ? const Color(0xFFFF6B35)
                                          : Colors.grey.shade600,
                                      size: 20.sp,
                                    ),
                                    SizedBox(width: 8.w),
                                    Text(
                                      '员工（仅业务操作）',
                                      style: TextStyle(
                                        fontSize: 15.sp,
                                        fontWeight: FontWeight.w600,
                                        color: selectedLevel == 3
                                            ? const Color(0xFFFF6B35)
                                            : Colors.black87,
                                      ),
                                    ),
                                  ],
                                ),
                                subtitle: Padding(
                                  padding:
                                      EdgeInsets.only(left: 28.w, top: 4.h),
                                  child: Text(
                                    '只能进行日常业务操作，无管理权限',
                                    style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey.shade600,
                                    ),
                                  ),
                                ),
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 8.h,
                                ),
                              ),
                            ),

                            SizedBox(height: 20.h),
                          ],
                        ),
                      ),
                    ),

                    // 底部固定按钮区域
                    Container(
                      padding: EdgeInsets.fromLTRB(24.w, 16.w, 24.w, 24.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(16.r),
                        ),
                        border: Border(
                          top: BorderSide(
                            color: Colors.grey.shade100,
                            width: 1,
                          ),
                        ),
                      ),
                      child: Row(
                        children: [
                          // 取消按钮
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(context),
                              style: OutlinedButton.styleFrom(
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                side: BorderSide(
                                  color: Colors.grey.shade300,
                                  width: 1.5,
                                ),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                              ),
                              child: Text(
                                '取消',
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade600,
                                ),
                              ),
                            ),
                          ),

                          SizedBox(width: 16.w),

                          // 保存按钮
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                final name = nameController.text.trim();

                                if (name.isEmpty) {
                                  _showErrorSnackbar('请填写身份名称');
                                  return;
                                }

                                Navigator.pop(context);
                                await _updateRoleWithLevel(
                                    role['id'], name, selectedLevel);
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: const Color(0xFFFF6B35),
                                foregroundColor: Colors.white,
                                padding: EdgeInsets.symmetric(vertical: 14.h),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(12.r),
                                ),
                                elevation: 0,
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(
                                    Icons.save,
                                    size: 18.sp,
                                    color: Colors.white,
                                  ),
                                  SizedBox(width: 6.w),
                                  Text(
                                    '保存修改',
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ],
                              ),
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

  /// 显示角色操作底部弹窗
  void _showRoleActionSheet(Map<String, dynamic> role) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(
              top: Radius.circular(20.r),
            ),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部拖拽指示器
                Container(
                  margin: EdgeInsets.only(top: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey.shade300,
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),

                SizedBox(height: 24.h),

                // 标题
                Text(
                  role['name'] ?? '角色操作',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),

                SizedBox(height: 24.h),

                // 编辑身份选项
                _buildActionSheetItem(
                  icon: Icons.edit_outlined,
                  iconColor: const Color(0xFFFF6B35),
                  title: '编辑身份',
                  subtitle: '修改身份名称和权限级别',
                  onTap: () {
                    Navigator.pop(context);
                    _showEditRoleDialog(role);
                  },
                ),

                // 分割线
                Divider(
                  height: 1.h,
                  color: Colors.grey.shade200,
                  indent: 60.w,
                  endIndent: 24.w,
                ),

                // 删除身份选项
                _buildActionSheetItem(
                  icon: Icons.delete_outline,
                  iconColor: Colors.red,
                  title: '删除身份',
                  subtitle: '永久删除该身份，不可恢复',
                  onTap: () {
                    Navigator.pop(context);
                    _showDeleteConfirmDialog(role);
                  },
                ),

                SizedBox(height: 16.h),

                // 取消按钮
                Container(
                  margin: EdgeInsets.symmetric(horizontal: 24.w),
                  width: double.infinity,
                  height: 48.h,
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(context),
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(
                        color: Colors.grey.shade300,
                        width: 1.5,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: Text(
                      '取消',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 24.h),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 构建操作项
  Widget _buildActionSheetItem({
    required IconData icon,
    required Color iconColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 16.h),
          child: Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: iconColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  icon,
                  color: iconColor,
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
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      subtitle,
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey.shade600,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(
                Icons.arrow_forward_ios,
                color: Colors.grey.shade400,
                size: 16.sp,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 显示删除确认对话框
  Future<void> _showDeleteConfirmDialog(Map<String, dynamic> role) async {
    final roleName = role['name'] ?? '该身份';
    final userCount = role['user_count'] ?? 0;

    // 检查是否有用户使用该角色
    if (userCount > 0) {
      // 有用户使用，禁止删除
      showDialog(
        context: context,
        builder: (BuildContext context) {
          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Container(
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
              ),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  // 警告图标
                  Container(
                    width: 64.w,
                    height: 64.w,
                    decoration: BoxDecoration(
                      color: Colors.orange.shade100,
                      shape: BoxShape.circle,
                    ),
                    child: Icon(
                      Icons.warning_outlined,
                      color: Colors.orange.shade600,
                      size: 32.sp,
                    ),
                  ),

                  SizedBox(height: 20.h),

                  Text(
                    '无法删除身份',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w700,
                      color: Colors.black87,
                    ),
                  ),

                  SizedBox(height: 12.h),

                  Text(
                    '该身份下仍有 $userCount 名成员，请先转移成员后再删除',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey.shade700,
                      height: 1.4,
                    ),
                  ),

                  SizedBox(height: 24.h),

                  SizedBox(
                    width: double.infinity,
                    height: 48.h,
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        '我知道了',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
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
      return;
    }

    // 没有用户使用，可以删除，显示二次确认
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: Container(
            padding: EdgeInsets.all(24.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16.r),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 删除图标
                Container(
                  width: 64.w,
                  height: 64.w,
                  decoration: BoxDecoration(
                    color: Colors.red.shade100,
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.delete_forever_outlined,
                    color: Colors.red.shade600,
                    size: 32.sp,
                  ),
                ),

                SizedBox(height: 20.h),

                Text(
                  '确认删除身份？',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w700,
                    color: Colors.black87,
                  ),
                ),

                SizedBox(height: 12.h),

                RichText(
                  textAlign: TextAlign.center,
                  text: TextSpan(
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey.shade700,
                      height: 1.4,
                    ),
                    children: [
                      TextSpan(text: '即将删除身份「'),
                      TextSpan(
                        text: roleName,
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          color: Colors.red.shade600,
                        ),
                      ),
                      TextSpan(text: '」，删除后不可恢复'),
                    ],
                  ),
                ),

                SizedBox(height: 24.h),

                Row(
                  children: [
                    // 取消按钮
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          side: BorderSide(
                            color: Colors.grey.shade300,
                            width: 1.5,
                          ),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ),
                    ),

                    SizedBox(width: 16.w),

                    // 确认删除按钮
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _deleteRole(role['id'], roleName);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.red,
                          foregroundColor: Colors.white,
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          '确认删除',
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

  /// 删除角色
  Future<void> _deleteRole(int roleId, String roleName) async {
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

  /// 更新角色信息（包含级别）
  Future<void> _updateRoleWithLevel(int roleId, String name, int level) async {
    try {
      // 根据级别生成描述
      final description =
          level == 2 ? '可以添加和管理员工，但无法管理其他管理层' : '只能进行日常业务操作，无管理权限';

      final response = await _apiService.put(
        '${ApiConfig.baseUrl}/user/restaurant-roles/$roleId/',
        data: {
          'name': name,
          'description': description,
          'level': level,
        },
      );

      if (response.data['code'] == 200) {
        _showSuccessSnackbar('身份修改成功');
        await _loadRoles(); // 重新加载列表
      } else {
        throw Exception(response.data['message'] ?? '修改身份失败');
      }
    } catch (e) {
      print('❌ 修改角色失败: $e');
      _showErrorSnackbar('修改身份失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('身份管理'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 美化的头部提示
          Container(
            width: double.infinity,
            margin: EdgeInsets.all(16.w),
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [
                  const Color(0xFFFF6B35).withOpacity(0.1),
                  const Color(0xFFFF8A5B).withOpacity(0.05),
                ],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: const Color(0xFFFF6B35).withOpacity(0.2),
                width: 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 40.w,
                  height: 40.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.info_outline,
                    color: const Color(0xFFFF6B35),
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '角色分级权限',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '店长 > 管理层 > 员工，高级别可管理低级别',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey.shade700,
                          height: 1.3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          Expanded(
            child: _isLoading
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          valueColor: AlwaysStoppedAnimation<Color>(
                            const Color(0xFFFF6B35),
                          ),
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
                : _roles.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.group_outlined,
                              size: 64.sp,
                              color: Colors.grey.shade400,
                            ),
                            SizedBox(height: 16.h),
                            Text(
                              '暂无自定义身份',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w500,
                                color: Colors.grey.shade600,
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              '点击下方按钮创建第一个身份',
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

          // 添加身份按钮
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
            child: SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton(
                onPressed: _showAddRoleDialog,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  elevation: 0,
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      Icons.add,
                      size: 18.sp,
                      color: Colors.white,
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      '添加身份',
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
}

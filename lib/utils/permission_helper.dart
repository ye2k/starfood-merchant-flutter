import 'package:shared_preferences/shared_preferences.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/config/api_config.dart';

/// 商家端角色权限控制类
///
/// 用于管理不同角色（管理员/员工）在各个页面的权限控制
/// 包含首页、订单管理、设置页面等模块的细粒度权限控制
class PermissionHelper {
  // 当前用户角色信息
  static bool _isAdmin = false;
  static bool _isStaff = false;
  static bool _isWaiter = false;
  static String _userRole = 'staff'; // 默认为员工角色
  static String _specificRole = ''; // 具体角色：own, manager, staff
  static int _userLevel = 3; // 用户级别：1=店长, 2=管理层, 3=员工

  // 从后端加载的动态权限配置
  static Map<String, bool> _dynamicPermissions = {};

  /// 角色权限配置表
  /// 定义了各个角色在不同功能模块的权限
  static const Map<String, Map<String, bool>> ROLE_CAPABILITIES = {
    "admin": {
      // ===== 首页权限 =====
      "view_revenue": true, // 查看营收数据（今日营业额、客单价等）
      "edit_business_status": true, // 修改营业状态（营业中/休息中）
      "view_marketing": true, // 查看营销活动入口
      "edit_dish_price": true, // 修改菜品价格
      "edit_dish_status": true, // 上下架菜品

      // ===== 订单管理权限 =====
      "view_all_orders": true, // 查看所有订单
      "confirm_order": true, // 确认订单
      "reject_order": true, // 拒绝订单
      "cancel_order": true, // 取消订单（所有状态）
      "adjust_order_price": true, // 修改订单价格
      "modify_order_content": true, // 修改订单内容（菜品数量/金额）
      "contact_customer": true, // 联系客户

      // ===== 设置页面权限 =====
      "view_account_info": true, // 查看账号信息
      "edit_business_hours": true, // 编辑营业时间
      "edit_order_settings": true, // 编辑订单设置
      "edit_notification_settings": true, // 编辑消息通知设置
      "change_password": true, // 修改密码
      "access_help": true, // 访问帮助与反馈

      // ===== 成员管理权限 =====
      "access_member_management": true, // 访问成员管理
      "add_manager": true, // 添加管理员 (仅店长)
      "add_staff": true, // 添加员工
      "edit_manager_role": true, // 编辑管理员角色 (仅店长)
      "edit_staff_role": true, // 编辑员工角色
      "remove_manager": true, // 移除管理员 (仅店长)
      "remove_staff": true, // 移除员工

      // ===== 会员优惠权限 =====
      "edit_member_benefit": true, // 编辑会员优惠配置
    },
    "staff": {
      // ===== 首页权限 =====
      "view_revenue": false, // ❌ 不可查看营收数据（今日营业额显示 ---）
      "edit_business_status": false, // ❌ 不可修改营业状态
      "view_marketing": false, // ❌ 不展示营销活动入口
      "edit_dish_price": false, // ❌ 不可修改菜品价格
      "edit_dish_status": false, // ❌ 不可上下架菜品

      // ===== 订单管理权限 =====
      "view_all_orders": true, // ✅ 查看所有订单
      "confirm_order": true, // ✅ 确认订单
      "reject_order": true, // ✅ 拒绝订单（仅预设理由）
      "cancel_order": true, // ✅ 取消订单（仅待确认状态）
      "adjust_order_price": false, // ❌ 不可修改订单价格
      "modify_order_content": false, // ❌ 不可直接修改订单内容
      "contact_customer": true, // ✅ 联系客户

      // ===== 设置页面权限 =====
      "view_account_info": true, // ✅ 查看账号信息（只读）
      "edit_business_hours": false, // ❌ 不可编辑营业时间（点击提示需管理员权限）
      "edit_order_settings": false, // ❌ 不可编辑订单设置
      "edit_notification_settings": false, // ❌ 不可编辑消息通知设置
      "change_password": true, // ✅ 可修改自己的密码
      "access_help": true, // ✅ 访问帮助与反馈

      // ===== 成员管理权限 =====
      "access_member_management": false, // ❌ 不可访问成员管理
      "add_manager": false, // ❌ 不可添加管理员
      "add_staff": false, // ❌ 不可添加员工
      "edit_manager_role": false, // ❌ 不可编辑管理员角色
      "edit_staff_role": false, // ❌ 不可编辑员工角色
      "remove_manager": false, // ❌ 不可移除管理员
      "remove_staff": false, // ❌ 不可移除员工

      // ===== 会员优惠权限 =====
      "edit_member_benefit": false, // ❌ 不可编辑会员优惠配置
    }
  };

  /// 初始化用户权限
  /// @param isAdmin 是否为管理员
  /// @param isStaff 是否为员工
  /// @param isWaiter 是否为服务员
  /// @param specificRole 具体角色：own, manager, staff
  /// @param userLevel 用户级别：1=店长, 2=管理层, 3=员工
  static Future<void> initializePermissions({
    bool isAdmin = false,
    bool isStaff = false,
    bool isWaiter = false,
    String specificRole = '',
    int userLevel = 3,
  }) async {
    _isAdmin = isAdmin;
    _isStaff = isStaff;
    _isWaiter = isWaiter;
    _specificRole = specificRole;
    _userLevel = userLevel;

    // 确定主要角色和级别
    // 店长(own/owner)应该被视为管理员
    if (specificRole == 'own' || specificRole == 'owner') {
      _userRole = 'admin';
      _isAdmin = true; // 确保店长被标记为管理员
      _userLevel = 1; // 店长级别为1
    } else if (isAdmin || specificRole == 'manager') {
      _userRole = 'admin';
      _userLevel = userLevel <= 2 ? userLevel : 2; // 管理层级别为2，但可以根据传入的级别调整
    } else if (isStaff || isWaiter) {
      _userRole = 'staff';
      _userLevel = userLevel >= 3 ? userLevel : 3; // 员工级别至少为3
    }

    // 持久化保存权限状态
    await _savePermissionsToStorage();

    print(
        '🔐 [权限初始化] 用户角色: $_userRole, 具体角色: $_specificRole, 级别: $_userLevel (管理员: $_isAdmin, 员工: $isStaff, 服务员: $isWaiter)');
  }

  /// 从存储中恢复权限状态
  static Future<void> restorePermissionsFromStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      _isAdmin = prefs.getBool('permission_is_admin') ?? false;
      _isStaff = prefs.getBool('permission_is_staff') ?? false;
      _isWaiter = prefs.getBool('permission_is_waiter') ?? false;
      _specificRole = prefs.getString('permission_specific_role') ?? '';
      _userRole = prefs.getString('permission_user_role') ?? 'staff';
      _userLevel = prefs.getInt('permission_user_level') ?? 3;

      print(
          '🔄 [权限恢复] 从存储恢复权限: 角色=$_userRole, 具体角色=$_specificRole, 级别=$_userLevel, 管理员=$_isAdmin, 员工=$_isStaff, 服务员=$_isWaiter');
    } catch (e) {
      print('❌ [权限恢复] 恢复权限失败: $e');
      // 恢复失败时使用默认权限
      _isAdmin = false;
      _isStaff = true;
      _isWaiter = false;
      _specificRole = '';
      _userRole = 'staff';
      _userLevel = 3;
    }
  }

  /// 保存权限状态到存储
  static Future<void> _savePermissionsToStorage() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.setBool('permission_is_admin', _isAdmin);
      await prefs.setBool('permission_is_staff', _isStaff);
      await prefs.setBool('permission_is_waiter', _isWaiter);
      await prefs.setString('permission_specific_role', _specificRole);
      await prefs.setString('permission_user_role', _userRole);
      await prefs.setInt('permission_user_level', _userLevel);

      print('💾 [权限保存] 权限状态已保存到本地存储');
    } catch (e) {
      print('❌ [权限保存] 保存权限失败: $e');
    }
  }

  /// 清除权限状态（登出时调用）
  static Future<void> clearPermissions() async {
    try {
      final prefs = await SharedPreferences.getInstance();

      await prefs.remove('permission_is_admin');
      await prefs.remove('permission_is_staff');
      await prefs.remove('permission_is_waiter');
      await prefs.remove('permission_specific_role');
      await prefs.remove('permission_user_role');
      await prefs.remove('permission_user_level');
      await prefs.remove('dynamic_permissions'); // 清除动态权限

      // 重置内存中的权限状态
      _isAdmin = false;
      _isStaff = false;
      _isWaiter = false;
      _specificRole = '';
      _userRole = 'staff';
      _userLevel = 3;
      _dynamicPermissions = {}; // 清空动态权限

      print('🧹 [权限清除] 权限状态已清除');
    } catch (e) {
      print('❌ [权限清除] 清除权限失败: $e');
    }
  }

  /// 从后端加载动态权限配置
  /// 在用户登录后或进入主页时调用
  static Future<void> loadDynamicPermissions() async {
    try {
      print('📡 [动态权限] 开始从后端加载权限配置...');

      final apiService = ApiService();
      final response = await apiService.get(ApiConfig.permissionSettings);

      if (response.data['success']) {
        final data = response.data['data'];
        final currentPermissions =
            data['current_permissions'] as Map<String, dynamic>?;

        if (currentPermissions != null) {
          // 建立后端权限key到前端权限的映射
          _dynamicPermissions = _buildPermissionMapping(currentPermissions);

          // 保存到本地
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString(
              'dynamic_permissions', _dynamicPermissions.toString());

          print('✅ [动态权限] 权限加载成功，共 ${_dynamicPermissions.length} 项');
          print('📋 [动态权限] 权限详情: $_dynamicPermissions');
        }
      } else {
        print('⚠️ [动态权限] 加载失败: ${response.data['message']}');
      }
    } catch (e) {
      print('❌ [动态权限] 加载权限失败: $e');
      // 失败时使用默认权限
      _dynamicPermissions = {};
    }
  }

  /// 建立后端权限到前端权限的映射关系
  static Map<String, bool> _buildPermissionMapping(
      Map<String, dynamic> backendPerms) {
    final Map<String, bool> mapping = {};

    // 营业时间 -> edit_business_status (修改营业状态/营业时间的权限)
    if (backendPerms.containsKey('business_hours')) {
      final enabled = backendPerms['business_hours']['enabled'] ?? false;
      mapping['edit_business_status'] = enabled; // 用于首页营业卡片点击权限
      mapping['edit_business_hours'] = enabled; // 用于设置页面的营业时间编辑
    }

    // 预约配置
    if (backendPerms.containsKey('reservation_config')) {
      final enabled = backendPerms['reservation_config']['enabled'] ?? false;
      mapping['edit_reservation_config'] = enabled;
    }

    // 参与活动 -> view_marketing
    if (backendPerms.containsKey('merchant_activities')) {
      final enabled = backendPerms['merchant_activities']['enabled'] ?? false;
      mapping['view_marketing'] = enabled; // 用于首页快捷功能的参与活动
    }

    // 员工权限管理 -> 根据用户角色决定权限，而不是仅基于模块开关
    if (backendPerms.containsKey('staff_management')) {
      final enabled = backendPerms['staff_management']['enabled'] ?? false;

      // 根据角色和功能开关决定权限
      if (_userRole == 'staff') {
        // 员工角色：如果开启了功能，只能查看，不能编辑/添加/删除
        mapping['access_member_management'] = enabled; // 根据开关决定是否能访问
        mapping['add_manager'] = false; // 员工不能添加管理员
        mapping['add_staff'] = false; // 员工不能添加员工
        mapping['edit_manager_role'] = false; // 员工不能编辑管理员
        mapping['edit_staff_role'] = false; // 员工不能编辑员工
        mapping['remove_manager'] = false; // 员工不能删除管理员
        mapping['remove_staff'] = false; // 员工不能删除员工
      } else if (_userRole == 'admin' && enabled) {
        // 管理员角色：根据功能开关决定
        mapping['access_member_management'] = true;
        // 只有店长可以管理其他管理员
        mapping['add_manager'] = isOwner();
        mapping['add_staff'] = true;
        mapping['edit_manager_role'] = isOwner();
        mapping['edit_staff_role'] = true;
        mapping['remove_manager'] = isOwner();
        mapping['remove_staff'] = true;
      } else {
        // 其他情况或功能未开启：无权限
        mapping['access_member_management'] = false;
        mapping['add_manager'] = false;
        mapping['add_staff'] = false;
        mapping['edit_manager_role'] = false;
        mapping['edit_staff_role'] = false;
        mapping['remove_manager'] = false;
        mapping['remove_staff'] = false;
      }
    }

    // 营业额/报表 -> view_revenue
    if (backendPerms.containsKey('revenue_reports')) {
      final enabled = backendPerms['revenue_reports']['enabled'] ?? false;
      mapping['view_revenue'] = enabled;
    }

    // 订单管理 -> 订单相关所有权限
    if (backendPerms.containsKey('order_management')) {
      final enabled = backendPerms['order_management']['enabled'] ?? false;
      mapping['view_all_orders'] = enabled;
      mapping['confirm_order'] = enabled;
      mapping['reject_order'] = enabled;
      mapping['cancel_order'] = enabled;
      mapping['adjust_order_price'] = enabled;
      mapping['modify_order_content'] = enabled;
      mapping['contact_customer'] = enabled;
    }

    // 菜品管理 -> 菜品相关权限
    if (backendPerms.containsKey('dish_management')) {
      final enabled = backendPerms['dish_management']['enabled'] ?? false;
      mapping['edit_dish_price'] = enabled;
      mapping['edit_dish_status'] = enabled;
    }

    // 分类管理
    if (backendPerms.containsKey('category_management')) {
      final enabled = backendPerms['category_management']['enabled'] ?? false;
      mapping['edit_category'] = enabled;
    }

    // 会员优惠 -> edit_member_benefit
    if (backendPerms.containsKey('member_benefits')) {
      final enabled = backendPerms['member_benefits']['enabled'] ?? false;
      mapping['edit_member_benefit'] = enabled;
    }

    // 到店验证 -> scan_checkin
    if (backendPerms.containsKey('scan_checkin')) {
      final enabled = backendPerms['scan_checkin']['enabled'] ?? false;
      mapping['scan_checkin'] = enabled;
    }

    // 预订限制 -> edit_violation_rules
    if (backendPerms.containsKey('violation_rules')) {
      final enabled = backendPerms['violation_rules']['enabled'] ?? false;
      mapping['edit_violation_rules'] = enabled;
    }

    // 黑名单管理 -> manage_blacklist
    if (backendPerms.containsKey('blacklist_management')) {
      final enabled = backendPerms['blacklist_management']['enabled'] ?? false;
      mapping['manage_blacklist'] = enabled;
    }

    return mapping;
  }

  /// 检查用户是否有指定权限
  /// @param permission 权限标识符
  /// @return 是否拥有该权限
  static bool hasPermission(String permission) {
    // 0. 店长拥有所有权限，直接返回true
    if (isOwner()) {
      print('🔍 [权限检查] 店长拥有所有权限: $permission = true');
      return true;
    }

    // 1. 优先使用从后端加载的动态权限
    if (_dynamicPermissions.isNotEmpty &&
        _dynamicPermissions.containsKey(permission)) {
      final hasPermission = _dynamicPermissions[permission] ?? false;
      print('🔍 [动态权限检查] 角色: $_userRole, 权限: $permission, 结果: $hasPermission');
      return hasPermission;
    }

    // 2. 如果动态权限中没有，使用本地默认权限配置
    final roleCapabilities = ROLE_CAPABILITIES[_userRole];
    if (roleCapabilities == null) {
      print('⚠️ [权限检查] 未知角色: $_userRole');
      return false;
    }

    final hasPermission = roleCapabilities[permission] ?? false;
    print('🔍 [本地权限检查] 角色: $_userRole, 权限: $permission, 结果: $hasPermission');
    return hasPermission;
  }

  // ===== 首页权限检查方法 =====

  /// 是否可以查看营收数据（今日营业额、客单价等）
  static bool canViewRevenue() => hasPermission('view_revenue');

  /// 是否可以修改营业状态
  static bool canEditBusinessStatus() => hasPermission('edit_business_status');

  /// 是否显示营销活动入口
  static bool canViewMarketing() => hasPermission('view_marketing');

  /// 是否可以编辑菜品价格
  static bool canEditDishPrice() => hasPermission('edit_dish_price');

  /// 是否可以上下架菜品
  static bool canEditDishStatus() => hasPermission('edit_dish_status');

  // ===== 订单管理权限检查方法 =====

  /// 是否可以查看所有订单
  static bool canViewAllOrders() => hasPermission('view_all_orders');

  /// 是否可以确认订单
  static bool canConfirmOrder() => hasPermission('confirm_order');

  /// 是否可以拒绝订单
  static bool canRejectOrder() => hasPermission('reject_order');

  /// 是否可以取消订单
  /// @param orderStatus 订单状态
  static bool canCancelOrder(String orderStatus) {
    final hasBasicPermission = hasPermission('cancel_order');

    // 员工只能取消待确认状态的订单
    if (_userRole == 'staff') {
      return hasBasicPermission && orderStatus == 'pending';
    }

    // 管理员可以取消任何状态的订单
    return hasBasicPermission;
  }

  /// 是否可以修改订单价格
  static bool canAdjustOrderPrice() => hasPermission('adjust_order_price');

  /// 是否可以修改订单内容（菜品数量/金额）
  static bool canModifyOrderContent() => hasPermission('modify_order_content');

  /// 是否可以联系客户
  static bool canContactCustomer() => hasPermission('contact_customer');

  // ===== 设置页面权限检查方法 =====

  /// 是否可以查看账号信息
  static bool canViewAccountInfo() => hasPermission('view_account_info');

  /// 是否可以编辑营业时间
  static bool canEditBusinessHours() => hasPermission('edit_business_hours');

  /// 是否可以编辑订单设置
  static bool canEditOrderSettings() => hasPermission('edit_order_settings');

  /// 是否可以编辑消息通知设置
  static bool canEditNotificationSettings() =>
      hasPermission('edit_notification_settings');

  /// 是否可以修改密码
  static bool canChangePassword() => hasPermission('change_password');

  /// 是否可以访问帮助与反馈
  static bool canAccessHelp() => hasPermission('access_help');

  // ===== 成员管理权限检查方法 =====

  /// 是否可以访问成员管理
  static bool canAccessMemberManagement() =>
      hasPermission('access_member_management');

  /// 是否可以添加管理员 (仅店长)
  static bool canAddManager() {
    // 店长直接返回true
    if (isOwner()) return true;
    return hasPermission('add_manager');
  }

  /// 是否可以添加员工
  /// 支持基于级别的权限控制：高级别用户可以添加低级别员工
  static bool canAddStaff() {
    print('🔍 [canAddStaff权限检查] 开始检查添加员工权限');
    print('🔍 [canAddStaff权限检查] 当前用户状态:');
    print('  - _userRole: $_userRole');
    print('  - _specificRole: $_specificRole');
    print('  - _userLevel: $_userLevel');
    print('  - _isAdmin: $_isAdmin');
    print('  - _isStaff: $_isStaff');
    print('  - isOwner(): ${isOwner()}');

    // 店长拥有所有权限
    if (isOwner()) {
      print('🔍 [canAddStaff权限检查] 店长身份，拥有所有权限');
      return true;
    }

    // 基于级别的权限控制：level 2 可以添加 level 3 的员工
    if (_userLevel <= 2) {
      print('🔍 [canAddStaff权限检查] 级别 $_userLevel 的用户可以添加员工');
      return true;
    }

    // 其他情况使用动态权限
    final dynamicResult = hasPermission('add_staff');
    print('🔍 [canAddStaff权限检查] 动态权限检查结果: $dynamicResult');
    return dynamicResult;
  }

  /// 是否可以编辑管理员角色 (仅店长)
  static bool canEditManagerRole() {
    // 店长直接返回true
    if (isOwner()) return true;
    return hasPermission('edit_manager_role');
  }

  /// 是否可以编辑员工角色
  static bool canEditStaffRole() => hasPermission('edit_staff_role');

  /// 是否可以移除管理员 (仅店长)
  static bool canRemoveManager() {
    // 店长直接返回true
    if (isOwner()) return true;
    return hasPermission('remove_manager');
  }

  /// 是否可以移除员工
  static bool canRemoveStaff() => hasPermission('remove_staff');

  /// 根据用户角色获取可执行的成员管理操作
  static Map<String, bool> getMemberManagementCapabilities() {
    return {
      'can_add_manager': canAddManager(),
      'can_add_staff': canAddStaff(),
      'can_edit_manager': canEditManagerRole(),
      'can_edit_staff': canEditStaffRole(),
      'can_remove_manager': canRemoveManager(),
      'can_remove_staff': canRemoveStaff(),
    };
  }

  // ===== 工具方法 =====

  /// 获取当前用户角色
  static String getCurrentRole() => _userRole;

  /// 获取具体角色
  static String getSpecificRole() => _specificRole;

  /// 是否为店长
  static bool isOwner() => _specificRole == 'own' || _specificRole == 'owner';

  /// 是否为管理员
  static bool get isAdmin => _isAdmin;

  /// 是否为员工
  static bool get isStaff => _isStaff;

  /// 是否为服务员
  static bool get isWaiter => _isWaiter;

  /// 获取当前用户级别
  /// @return 用户级别：1=店长, 2=管理层, 3=员工
  static int getUserLevel() => _userLevel;

  // ===== 会员优惠权限检查方法 =====

  /// 是否可以编辑会员优惠配置
  static bool canEditMemberBenefit() => hasPermission('edit_member_benefit');

  /// 获取权限提示文本
  /// 当员工尝试访问受限功能时显示的提示信息
  static String getPermissionDeniedMessage() {
    return '此功能需要管理员权限，请联系店长操作';
  }

  /// 显示营收数据的占位符
  /// 当员工无权查看营收时显示的占位文本
  static String getRevenueHiddenPlaceholder() {
    return '---';
  }

  // 当前用户身份信息
  static String _currentUserPhone = '';
  static int _currentUserId = 0;

  /// 设置当前用户信息
  static void setCurrentUserInfo({
    required String phone,
    required int userId,
  }) {
    _currentUserPhone = phone;
    _currentUserId = userId;
    print('🔍 [PermissionHelper] 设置当前用户信息: phone=$phone, userId=$userId');
  }

  /// 获取当前用户手机号
  static String getCurrentUserPhone() => _currentUserPhone;

  /// 获取当前用户ID
  static int getCurrentUserId() => _currentUserId;

  /// 检查是否为当前用户自己
  static bool isCurrentUser(Map<String, dynamic> member) {
    final memberPhone = member['phone'] as String? ?? '';
    final memberUserId = member['user_id'] as int? ?? 0;

    // 优先使用user_id进行匹配
    if (_currentUserId > 0 && memberUserId > 0) {
      return _currentUserId == memberUserId;
    }

    // 备用：使用手机号匹配
    if (_currentUserPhone.isNotEmpty && memberPhone.isNotEmpty) {
      return _currentUserPhone == memberPhone;
    }

    return false;
  }
}

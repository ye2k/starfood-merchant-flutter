import 'package:shared_preferences/shared_preferences.dart';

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
    }
  };

  /// 初始化用户权限
  /// @param isAdmin 是否为管理员
  /// @param isStaff 是否为员工
  /// @param isWaiter 是否为服务员
  /// @param specificRole 具体角色：own, manager, staff
  static Future<void> initializePermissions({
    bool isAdmin = false,
    bool isStaff = false,
    bool isWaiter = false,
    String specificRole = '',
  }) async {
    _isAdmin = isAdmin;
    _isStaff = isStaff;
    _isWaiter = isWaiter;
    _specificRole = specificRole;

    // 确定主要角色
    if (isAdmin) {
      _userRole = 'admin';
    } else if (isStaff || isWaiter) {
      _userRole = 'staff';
    }

    // 持久化保存权限状态
    await _savePermissionsToStorage();

    print(
        '🔐 [权限初始化] 用户角色: $_userRole, 具体角色: $_specificRole (管理员: $isAdmin, 员工: $isStaff, 服务员: $isWaiter)');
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

      print(
          '🔄 [权限恢复] 从存储恢复权限: 角色=$_userRole, 具体角色=$_specificRole, 管理员=$_isAdmin, 员工=$_isStaff, 服务员=$_isWaiter');
    } catch (e) {
      print('❌ [权限恢复] 恢复权限失败: $e');
      // 恢复失败时使用默认权限
      _isAdmin = false;
      _isStaff = true;
      _isWaiter = false;
      _specificRole = '';
      _userRole = 'staff';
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

      // 重置内存中的权限状态
      _isAdmin = false;
      _isStaff = false;
      _isWaiter = false;
      _specificRole = '';
      _userRole = 'staff';

      print('🧹 [权限清除] 权限状态已清除');
    } catch (e) {
      print('❌ [权限清除] 清除权限失败: $e');
    }
  }

  /// 检查用户是否有指定权限
  /// @param permission 权限标识符
  /// @return 是否拥有该权限
  static bool hasPermission(String permission) {
    final roleCapabilities = ROLE_CAPABILITIES[_userRole];
    if (roleCapabilities == null) {
      print('⚠️ [权限检查] 未知角色: $_userRole');
      return false;
    }

    final hasPermission = roleCapabilities[permission] ?? false;
    print('🔍 [权限检查] 角色: $_userRole, 权限: $permission, 结果: $hasPermission');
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
    return hasPermission('add_manager') && _specificRole == 'own';
  }

  /// 是否可以添加员工
  static bool canAddStaff() => hasPermission('add_staff');

  /// 是否可以编辑管理员角色 (仅店长)
  static bool canEditManagerRole() {
    return hasPermission('edit_manager_role') && _specificRole == 'own';
  }

  /// 是否可以编辑员工角色
  static bool canEditStaffRole() => hasPermission('edit_staff_role');

  /// 是否可以移除管理员 (仅店长)
  static bool canRemoveManager() {
    return hasPermission('remove_manager') && _specificRole == 'own';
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

  /// 是否为管理员
  static bool get isAdmin => _isAdmin;

  /// 是否为员工
  static bool get isStaff => _isStaff;

  /// 是否为服务员
  static bool get isWaiter => _isWaiter;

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
}

import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/config/api_config.dart';

/// 角色管理服务
/// 提供角色相关的API调用
class RoleService {
  static final ApiService _apiService = ApiService();

  /// 获取餐厅角色列表
  /// 返回格式:
  /// {
  ///   'success': true,
  ///   'data': [
  ///     {
  ///       'id': 1,
  ///       'code': 'manager',
  ///       'name': '管理员',
  ///       'description': '可管理成员和运营',
  ///       'role_type': 'system',
  ///       'is_active': true
  ///     }
  ///   ]
  /// }
  static Future<Map<String, dynamic>> getRoles() async {
    try {
      print('🔍 [角色服务] 开始获取角色列表');

      // 首先获取餐厅ID
      final restaurantResponse = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/permission-settings/');

      if (restaurantResponse.data['success'] != true) {
        throw Exception('获取餐厅信息失败');
      }

      final restaurantId = restaurantResponse.data['data']['restaurant_id'];
      if (restaurantId == null) {
        throw Exception('未找到管理的餐厅');
      }

      print('✅ [角色服务] 获取餐厅ID: $restaurantId');

      // 获取角色列表
      final rolesResponse = await _apiService.get(
        '${ApiConfig.baseUrl}/user/restaurant-roles/?restaurant_id=$restaurantId',
      );

      if (rolesResponse.data['code'] == 200) {
        final roles =
            List<Map<String, dynamic>>.from(rolesResponse.data['data'] ?? []);

        // 过滤出活跃的角色，并转换为适合选择器的格式
        final activeRoles = roles
            .where((role) => role['is_active'] == true)
            .map((role) => {
                  'id': role['id'],
                  'code': role['code'],
                  'name': role['name'],
                  'description': role['description'] ?? '',
                  'role_type': role['role_type'],
                  'is_active': role['is_active'],
                  'level': role['level'] ?? 3, // 添加level字段，默认为3
                })
            .toList();

        print('✅ [角色服务] 成功获取 ${activeRoles.length} 个活跃角色');

        return {
          'success': true,
          'data': activeRoles,
          'restaurant_id': restaurantId,
        };
      } else {
        throw Exception(rolesResponse.data['message'] ?? '获取角色列表失败');
      }
    } catch (e) {
      print('❌ [角色服务] 获取角色失败: $e');
      return {
        'success': false,
        'message': e.toString(),
        'data': [],
      };
    }
  }

  /// 创建新角色
  /// [name] 角色名称
  /// [description] 角色描述
  static Future<Map<String, dynamic>> createRole({
    required String name,
    required String description,
  }) async {
    try {
      print('🔍 [角色服务] 创建角色: $name');

      // 首先获取餐厅ID
      final restaurantResponse = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/permission-settings/');

      if (restaurantResponse.data['success'] != true) {
        throw Exception('获取餐厅信息失败');
      }

      final restaurantId = restaurantResponse.data['data']['restaurant_id'];

      // 创建角色
      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/user/restaurant-roles/',
        data: {
          'unified_restaurant': restaurantId,
          'name': name,
          'code': _generateRoleCode(name), // 根据名称生成code
          'description': description,
          'role_type': 'custom',
        },
      );

      if (response.data['code'] == 200) {
        print('✅ [角色服务] 角色创建成功: $name');
        return {
          'success': true,
          'data': response.data['data'],
        };
      } else {
        throw Exception(response.data['message'] ?? '创建角色失败');
      }
    } catch (e) {
      print('❌ [角色服务] 创建角色失败: $e');
      return {
        'success': false,
        'message': e.toString(),
      };
    }
  }

  /// 根据名称生成角色代码
  static String _generateRoleCode(String name) {
    // 简单的代码生成逻辑，可以根据实际需求调整
    final timestamp =
        DateTime.now().millisecondsSinceEpoch.toString().substring(8);
    final sanitizedName =
        name.replaceAll(RegExp(r'[^a-zA-Z0-9\u4e00-\u9fa5]'), '');
    return '${sanitizedName}_$timestamp';
  }
}

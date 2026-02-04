import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';

/// 成员管理服务类
class MemberService {
  static const String baseUrl = '${ApiConfig.baseUrl}/merchant/members';
  static final AuthService _authService = AuthService();

  /// 获取成员列表
  static Future<Map<String, dynamic>> getMembers() async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final response = await http.get(
        Uri.parse('$baseUrl/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      print('🔍 [成员服务] 获取成员列表 - 状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [成员服务] 成功获取成员列表');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '获取成功',
        };
      } else if (response.statusCode == 403) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '权限不足',
          'code': 403,
        };
      } else {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '获取失败',
          'code': response.statusCode,
        };
      }
    } catch (e) {
      print('❌ [成员服务] 获取成员列表异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }

  /// 添加成员
  static Future<Map<String, dynamic>> addMember({
    required String name,
    required String phone,
    required String role, // 'manager' 或 'staff'
  }) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final requestData = {
        'name': name.trim(), // 后端API期望name字段
        'phone': phone.trim(),
        'role': role.trim(),
      };

      final response = await http.post(
        Uri.parse('$baseUrl/create/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestData),
      );

      print('🔍 [成员服务] 添加成员 - 状态码: ${response.statusCode}');
      print('📤 [成员服务] 请求数据: $requestData');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [成员服务] 成功添加成员: ${requestData['name']}');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '添加成功',
        };
      } else if (response.statusCode == 400) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '请求参数错误',
          'code': 400,
        };
      } else if (response.statusCode == 403) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '权限不足',
          'code': 403,
        };
      } else {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '添加失败',
          'code': response.statusCode,
        };
      }
    } catch (e) {
      print('❌ [成员服务] 添加成员异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }

  /// 更新成员角色
  static Future<Map<String, dynamic>> updateMemberRole({
    required int memberId,
    required String newRole, // 'manager' 或 'staff'
  }) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final requestData = {
        'role': newRole.trim(),
      };

      final response = await http.put(
        Uri.parse('$baseUrl/$memberId/update/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestData),
      );

      print('🔍 [成员服务] 更新成员角色 - 成员ID: $memberId, 新角色: $newRole');
      print('🔍 [成员服务] 状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [成员服务] 成功更新成员角色');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '更新成功',
        };
      } else if (response.statusCode == 400) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '请求参数错误',
          'code': 400,
        };
      } else if (response.statusCode == 403) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '权限不足',
          'code': 403,
        };
      } else if (response.statusCode == 404) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '成员不存在',
          'code': 404,
        };
      } else {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '更新失败',
          'code': response.statusCode,
        };
      }
    } catch (e) {
      print('❌ [成员服务] 更新成员角色异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }

  /// 更新成员完整信息（身份+姓名+手机号）
  static Future<Map<String, dynamic>> updateMemberComplete({
    required int memberId,
    required String name,
    required String phone,
    required String role,
  }) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final requestData = {
        'name': name.trim(),
        'phone': phone.trim(),
        'role': role.trim(),
      };

      final response = await http.put(
        Uri.parse('$baseUrl/$memberId/complete-update/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestData),
      );

      print('🔍 [成员服务] 更新成员完整信息 - 成员ID: $memberId');
      print('📤 [成员服务] 请求数据: $requestData');
      print('🔍 [成员服务] 状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [成员服务] 成功更新成员完整信息');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '更新成功',
        };
      } else if (response.statusCode == 400) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '请求参数错误',
          'code': 400,
        };
      } else if (response.statusCode == 403) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '权限不足',
          'code': 403,
        };
      } else if (response.statusCode == 404) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '成员不存在或角色不存在',
          'code': 404,
        };
      } else {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '更新失败',
          'code': response.statusCode,
        };
      }
    } catch (e) {
      print('❌ [成员服务] 更新成员完整信息异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }

  /// 移除成员
  static Future<Map<String, dynamic>> removeMember(int memberId) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final response = await http.delete(
        Uri.parse('$baseUrl/$memberId/delete/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      print('🔍 [成员服务] 移除成员 - 成员ID: $memberId');
      print('🔍 [成员服务] 状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [成员服务] 成功移除成员');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '移除成功',
        };
      } else if (response.statusCode == 403) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '权限不足',
          'code': 403,
        };
      } else if (response.statusCode == 404) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '成员不存在',
          'code': 404,
        };
      } else {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '移除失败',
          'code': response.statusCode,
        };
      }
    } catch (e) {
      print('❌ [成员服务] 移除成员异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }
}

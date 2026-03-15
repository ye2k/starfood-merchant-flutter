import 'dart:convert';
import 'package:http/http.dart' as http;
import '../config/api_config.dart';
import 'auth_service.dart';

/// 部门管理服务类
class DepartmentService {
  static const String baseUrl = '${ApiConfig.baseUrl}/merchant/departments';
  static final AuthService _authService = AuthService();

  /// 获取部门列表
  static Future<Map<String, dynamic>> getDepartments() async {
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

      print('🔍 [部门服务] 获取部门列表 - 状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [部门服务] 成功获取部门列表');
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
      print('❌ [部门服务] 获取部门列表异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }

  /// 创建部门
  static Future<Map<String, dynamic>> createDepartment({
    required String name,
    String? code,
    String? description,
    int sortOrder = 0,
  }) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final requestData = {
        'name': name.trim(),
        if (code != null && code.isNotEmpty) 'code': code.trim(),
        if (description != null) 'description': description.trim(),
        'sort_order': sortOrder,
      };

      final response = await http.post(
        Uri.parse('$baseUrl/create/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestData),
      );

      print('🔍 [部门服务] 创建部门 - 状态码: ${response.statusCode}');
      print('📤 [部门服务] 请求数据: $requestData');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [部门服务] 成功创建部门: ${requestData['name']}');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '创建成功',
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
          'message': responseData['message'] ?? '创建失败',
          'code': response.statusCode,
        };
      }
    } catch (e) {
      print('❌ [部门服务] 创建部门异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }

  /// 更新部门
  static Future<Map<String, dynamic>> updateDepartment({
    required int departmentId,
    String? name,
    String? description,
    int? sortOrder,
  }) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final requestData = <String, dynamic>{};
      if (name != null && name.isNotEmpty) requestData['name'] = name.trim();
      if (description != null) requestData['description'] = description.trim();
      if (sortOrder != null) requestData['sort_order'] = sortOrder;

      final response = await http.put(
        Uri.parse('$baseUrl/$departmentId/update/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
        body: json.encode(requestData),
      );

      print('🔍 [部门服务] 更新部门 - 部门ID: $departmentId');
      print('📤 [部门服务] 请求数据: $requestData');
      print('🔍 [部门服务] 状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [部门服务] 成功更新部门');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '更新成功',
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
          'message': responseData['message'] ?? '部门不存在',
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
      print('❌ [部门服务] 更新部门异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }

  /// 删除部门
  static Future<Map<String, dynamic>> deleteDepartment(int departmentId) async {
    try {
      final token = await _authService.getToken();
      if (token == null) {
        throw Exception('未找到认证令牌');
      }

      final response = await http.delete(
        Uri.parse('$baseUrl/$departmentId/delete/'),
        headers: {
          'Content-Type': 'application/json',
          'Authorization': 'Bearer $token',
        },
      );

      print('🔍 [部门服务] 删除部门 - 部门ID: $departmentId');
      print('🔍 [部门服务] 状态码: ${response.statusCode}');

      if (response.statusCode == 200) {
        final responseData = json.decode(response.body);
        print('✅ [部门服务] 成功删除部门');
        return {
          'success': true,
          'data': responseData['data'],
          'message': responseData['message'] ?? '删除成功',
        };
      } else if (response.statusCode == 400) {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '部门还有成员，无法删除',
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
          'message': responseData['message'] ?? '部门不存在',
          'code': 404,
        };
      } else {
        final responseData = json.decode(response.body);
        return {
          'success': false,
          'message': responseData['message'] ?? '删除失败',
          'code': response.statusCode,
        };
      }
    } catch (e) {
      print('❌ [部门服务] 删除部门异常: $e');
      return {
        'success': false,
        'message': '网络请求失败: $e',
        'code': -1,
      };
    }
  }
}

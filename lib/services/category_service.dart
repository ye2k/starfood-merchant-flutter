import 'package:dio/dio.dart';
import 'package:starfood_merchant/services/api_service.dart';

/// 菜单分类服务
class CategoryService {
  final ApiService _apiService = ApiService();

  /// 获取分类列表
  /// 返回包含详细信息的分类列表
  Future<List<Map<String, dynamic>>> getCategories() async {
    try {
      final response = await _apiService.get('/merchant/menu-categories/');
      
      if (response.data['code'] == 200) {
        return List<Map<String, dynamic>>.from(response.data['data']);
      } else {
        throw Exception(response.data['message'] ?? '获取分类列表失败');
      }
    } on DioException catch (e) {
      if (e.response != null) {
        throw Exception(e.response!.data['message'] ?? '网络请求失败');
      } else {
        throw Exception('网络连接失败，请检查网络设置');
      }
    }
  }

  /// 获取单个分类详情
  /// [id] 分类ID
  Future<Map<String, dynamic>> getCategoryDetail(int id) async {
    try {
      final response = await _apiService.get(
        '/merchant/menu-categories/',
        params: {'id': id},
      );
      
      if (response.data['code'] == 200) {
        return Map<String, dynamic>.from(response.data['data']);
      } else {
        throw Exception(response.data['message'] ?? '获取分类详情失败');
      }
    } on DioException catch (e) {
      if (e.response != null) {
        throw Exception(e.response!.data['message'] ?? '网络请求失败');
      } else {
        throw Exception('网络连接失败，请检查网络设置');
      }
    }
  }

  /// 创建新分类
  /// [name] 分类名称（必填，最多10个字）
  /// [description] 分类描述（可选）
  /// [icon] 图标名称（可选，默认 'restaurant'）
  Future<Map<String, dynamic>> createCategory({
    required String name,
    String? description,
    String? icon,
  }) async {
    try {
      print('📤 [创建分类] 准备发送请求...');
      print('📤 [创建分类] 分类名称: $name');
      
      final response = await _apiService.post(
        '/merchant/menu-categories/',
        data: {
          'name': name,
          'description': description ?? '',
          'icon': icon ?? 'restaurant',
        },
      );
      
      print('📥 [创建分类] 响应状态: ${response.statusCode}');
      print('📥 [创建分类] 响应数据: ${response.data}');
      
      if (response.data['code'] == 200) {
        return Map<String, dynamic>.from(response.data['data']);
      } else {
        throw Exception(response.data['message'] ?? '创建分类失败');
      }
    } on DioException catch (e) {
      print('❌ [创建分类] 请求失败: ${e.message}');
      print('❌ [创建分类] 状态码: ${e.response?.statusCode}');
      
      if (e.response?.statusCode == 401) {
        print('🚫 [401错误] Token无效或已过期，需要重新登录');
        throw Exception('登录已过期，请重新登录');
      } else if (e.response != null) {
        throw Exception(e.response!.data['message'] ?? '网络请求失败');
      } else {
        throw Exception('网络连接失败，请检查网络设置');
      }
    }
  }

  /// 更新分类
  /// [id] 分类ID
  /// [name] 分类名称（必填，最多10个字）
  /// [description] 分类描述（可选）
  /// [icon] 图标名称（可选）
  Future<Map<String, dynamic>> updateCategory({
    required int id,
    required String name,
    String? description,
    String? icon,
  }) async {
    try {
      print('📤 [更新分类] 准备发送请求...');
      print('📤 [更新分类] ID: $id, 名称: $name');
      
      final response = await _apiService.put(
        '/merchant/menu-categories/?id=$id',
        data: {
          'name': name,
          'description': description ?? '',
          'icon': icon ?? 'restaurant',
        },
      );
      
      print('📥 [更新分类] 响应状态: ${response.statusCode}');
      
      if (response.data['code'] == 200) {
        return Map<String, dynamic>.from(response.data['data']);
      } else {
        throw Exception(response.data['message'] ?? '更新分类失败');
      }
    } on DioException catch (e) {
      print('❌ [更新分类] 请求失败: ${e.message}');
      print('❌ [更新分类] 状态码: ${e.response?.statusCode}');
      
      if (e.response?.statusCode == 401) {
        print('🚫 [401错误] Token无效或已过期，需要重新登录');
        throw Exception('登录已过期，请重新登录');
      } else if (e.response != null) {
        throw Exception(e.response!.data['message'] ?? '网络请求失败');
      } else {
        throw Exception('网络连接失败，请检查网络设置');
      }
    }
  }

  /// 删除分类
  /// [id] 分类ID
  /// 注意：删除分类不会删除菜品，菜品会被移至"未分类"
  Future<void> deleteCategory(int id) async {
    try {
      print('📤 [删除分类] 准备发送请求...');
      print('📤 [删除分类] ID: $id');
      
      final response = await _apiService.delete(
        '/merchant/menu-categories/?id=$id',
      );
      
      print('📥 [删除分类] 响应状态: ${response.statusCode}');
      
      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '删除分类失败');
      }
    } on DioException catch (e) {
      print('❌ [删除分类] 请求失败: ${e.message}');
      print('❌ [删除分类] 状态码: ${e.response?.statusCode}');
      
      if (e.response?.statusCode == 401) {
        print('🚫 [401错误] Token无效或已过期，需要重新登录');
        throw Exception('登录已过期，请重新登录');
      } else if (e.response != null) {
        throw Exception(e.response!.data['message'] ?? '网络请求失败');
      } else {
        throw Exception('网络连接失败，请检查网络设置');
      }
    }
  }

  /// 更新分类排序
  /// [orderData] Map<categoryId, displayOrder>
  Future<void> updateCategoryOrder(Map<int, int> orderData) async {
    try {
      print('📤 [更新分类排序] 准备发送请求...');
      print('📤 [更新分类排序] 排序数据: $orderData');
      
      // 转换为列表格式
      final List<Map<String, int>> orders = orderData.entries
          .map((e) => {'id': e.key, 'display_order': e.value})
          .toList();
      
      final response = await _apiService.post(
        '/merchant/menu-categories/reorder/',
        data: {'orders': orders},
      );
      
      print('📥 [更新分类排序] 响应状态: ${response.statusCode}');
      
      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '更新排序失败');
      }
    } on DioException catch (e) {
      print('❌ [更新分类排序] 请求失败: ${e.message}');
      print('❌ [更新分类排序] 状态码: ${e.response?.statusCode}');
      
      if (e.response?.statusCode == 401) {
        print('🚫 [401错误] Token无效或已过期，需要重新登录');
        throw Exception('登录已过期，请重新登录');
      } else if (e.response != null) {
        throw Exception(e.response!.data['message'] ?? '网络请求失败');
      } else {
        throw Exception('网络连接失败，请检查网络设置');
      }
    }
  }
}

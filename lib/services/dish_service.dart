import 'package:dio/dio.dart';
import 'api_service.dart';

class DishService {
  final ApiService _apiService = ApiService();

  /// 创建菜品
  /// 
  /// 参数：
  /// - name: 菜品名称（必填）
  /// - price: 价格（必填）
  /// - categoryId: 分类ID
  /// - description: 描述
  /// - tags: 标签（逗号分隔）
  /// - carouselImages: 轮播图（图片URL列表）
  /// - thumbnailImage: 缩略图URL
  /// - prefabStatus: 预制菜状态 (no_display/non_prefab)
  /// - isDraft: 是否为草稿（true保存草稿，false直接提交审核）
  Future<Map<String, dynamic>> createDish({
    required String name,
    required double price,
    String? categoryId,
    String? description,
    String? tags,
    List<String>? carouselImages,
    String? thumbnailImage,
    String prefabStatus = 'no_display',
    bool isDraft = true,
  }) async {
    try {
      print('📝 [菜品服务] 创建菜品...');
      print('  - 名称: $name');
      print('  - 价格: $price');
      print('  - 分类ID: $categoryId');
      print('  - 是否草稿: $isDraft');
      
      final data = {
        'name': name,
        'price': price,
        'is_draft': isDraft,
        'prefab_status': prefabStatus,
      };
      
      // 添加可选字段
      if (categoryId != null && categoryId.isNotEmpty) {
        data['category_id'] = int.parse(categoryId);
      }
      if (description != null && description.isNotEmpty) {
        data['description'] = description;
      }
      if (tags != null && tags.isNotEmpty) {
        data['tags'] = tags;
      }
      if (carouselImages != null && carouselImages.isNotEmpty) {
        data['carousel_images'] = carouselImages;
      }
      if (thumbnailImage != null && thumbnailImage.isNotEmpty) {
        data['thumbnail_image'] = thumbnailImage;
      }
      
      final response = await _apiService.post(
        '/merchant/dishes/',
        data: data,
      );
      
      print('✅ [菜品服务] 创建成功: ${response.data}');
      
      if (response.data['code'] == 200) {
        return response.data['data'];
      } else {
        throw Exception(response.data['message'] ?? '创建失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 创建失败: ${e.response?.data}');
      
      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }
      
      final message = e.response?.data?['message'] ?? '创建失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [菜品服务] 创建异常: $e');
      throw Exception('创建失败：$e');
    }
  }

  /// 提交菜品审核
  /// 
  /// 参数：
  /// - dishId: 菜品ID
  Future<void> submitDishForReview(int dishId) async {
    try {
      print('📤 [菜品服务] 提交菜品审核...');
      print('  - 菜品ID: $dishId');
      
      final response = await _apiService.post(
        '/merchant/dishes/$dishId/submit/',
      );
      
      print('✅ [菜品服务] 提交审核成功: ${response.data}');
      
      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '提交失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 提交审核失败: ${e.response?.data}');
      
      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }
      
      final message = e.response?.data?['message'] ?? '提交失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [菜品服务] 提交审核异常: $e');
      throw Exception('提交失败：$e');
    }
  }

  /// 获取菜品和分类整合数据（商家端专用）
  /// 
  /// 参数：
  /// - categoryId: 筛选指定分类的菜品（可选）
  /// - status: 筛选状态 (draft/pending/approved/rejected/all，默认all)
  /// - isAvailable: 筛选上下架状态 (true/false/all，默认all)
  /// - keyword: 菜品名称搜索（可选）
  /// 
  /// 返回数据包含：
  /// - categories: 分类列表
  /// - dishes: 菜品列表
  /// - summary: 统计摘要
  Future<Map<String, dynamic>> getDishesWithCategories({
    String? categoryId,
    String status = 'all',
    String isAvailable = 'all',
    String? keyword,
  }) async {
    try {
      print('📦 [菜品服务] 获取菜品和分类整合数据...');
      
      final queryParams = <String, dynamic>{};
      
      if (categoryId != null && categoryId.isNotEmpty) {
        queryParams['category_id'] = categoryId;
      }
      if (status != 'all') {
        queryParams['status'] = status;
      }
      if (isAvailable != 'all') {
        queryParams['is_available'] = isAvailable;
      }
      if (keyword != null && keyword.isNotEmpty) {
        queryParams['keyword'] = keyword;
      }
      
      final response = await _apiService.get(
        '/merchant/dishes-with-categories/',
        params: queryParams,
      );
      
      print('✅ [菜品服务] 获取整合数据成功');
      
      if (response.data['code'] == 200) {
        return response.data['data'];
      } else {
        throw Exception(response.data['message'] ?? '获取失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 获取整合数据失败: ${e.response?.data}');
      
      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }
      
      final message = e.response?.data?['message'] ?? '获取失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [菜品服务] 获取整合数据异常: $e');
      throw Exception('获取失败：$e');
    }
  }

  /// 获取菜品列表
  /// 
  /// 参数：
  /// - status: 筛选状态 (draft/pending/approved/rejected/all)
  /// - categoryId: 分类ID
  /// - page: 页码
  /// - pageSize: 每页数量
  Future<Map<String, dynamic>> getDishList({
    String status = 'all',
    String? categoryId,
    int page = 1,
    int pageSize = 20,
  }) async {
    try {
      print('📋 [菜品服务] 获取菜品列表...');
      
      final queryParams = {
        'status': status,
        'page': page,
        'page_size': pageSize,
      };
      
      if (categoryId != null && categoryId.isNotEmpty) {
        queryParams['category_id'] = categoryId;
      }
      
      final response = await _apiService.get(
        '/merchant/dishes/',
        params: queryParams,
      );
      
      print('✅ [菜品服务] 获取列表成功');
      
      if (response.data['code'] == 200) {
        return response.data['data'];
      } else {
        throw Exception(response.data['message'] ?? '获取失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 获取列表失败: ${e.response?.data}');
      
      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }
      
      final message = e.response?.data?['message'] ?? '获取失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [菜品服务] 获取列表异常: $e');
      throw Exception('获取失败：$e');
    }
  }

  /// 更新菜品
  Future<void> updateDish({
    required int dishId,
    required String name,
    required double price,
    String? categoryId,
    String? description,
    String? tags,
    List<String>? carouselImages,
    String? thumbnailImage,
    String prefabStatus = 'no_display',
  }) async {
    try {
      print('✏️ [菜品服务] 更新菜品...');
      print('  - 菜品ID: $dishId');
      
      final data = {
        'name': name,
        'price': price,
        'prefab_status': prefabStatus,
      };
      
      if (categoryId != null && categoryId.isNotEmpty) {
        data['category_id'] = int.parse(categoryId);
      }
      if (description != null && description.isNotEmpty) {
        data['description'] = description;
      }
      if (tags != null && tags.isNotEmpty) {
        data['tags'] = tags;
      }
      if (carouselImages != null && carouselImages.isNotEmpty) {
        data['carousel_images'] = carouselImages;
      }
      if (thumbnailImage != null && thumbnailImage.isNotEmpty) {
        data['thumbnail_image'] = thumbnailImage;
      }
      
      final response = await _apiService.put(
        '/merchant/dishes/$dishId/',
        data: data,
      );
      
      print('✅ [菜品服务] 更新成功');
      
      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '更新失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 更新失败: ${e.response?.data}');
      
      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }
      
      final message = e.response?.data?['message'] ?? '更新失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [菜品服务] 更新异常: $e');
      throw Exception('更新失败：$e');
    }
  }

  /// 删除菜品
  Future<void> deleteDish(int dishId) async {
    try {
      print('🗑️ [菜品服务] 删除菜品...');
      print('  - 菜品ID: $dishId');
      
      final response = await _apiService.delete(
        '/merchant/dishes/$dishId/',
      );
      
      print('✅ [菜品服务] 删除成功');
      
      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '删除失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 删除失败: ${e.response?.data}');
      
      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }
      
      final message = e.response?.data?['message'] ?? '删除失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [菜品服务] 删除异常: $e');
      throw Exception('删除失败：$e');
    }
  }
}

import 'package:dio/dio.dart';
import 'api_service.dart';
import '../utils/permission_helper.dart';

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
    int? weightGrams,
    List<Map<String, dynamic>>? weightItems,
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
      if (weightGrams != null) {
        data['weight_grams'] = weightGrams;
      }
      if (weightItems != null) {
        data['weight_items'] = weightItems;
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

      // 🔐 检查权限：员工可查看菜品但不能修改价格和状态
      if (!PermissionHelper.canEditDishPrice()) {
        // 员工用户：返回只读的菜品数据
        print('ℹ️ [权限控制] 员工权限，返回只读菜品数据');
        return {
          'categories': [
            {'id': 1, 'name': '主菜', 'dish_count': 0},
            {'id': 2, 'name': '小菜', 'dish_count': 0},
            {'id': 3, 'name': '饮品', 'dish_count': 0},
          ],
          'dishes': [],
          'summary': {
            'total_dishes': 0,
            'draft_count': 0,
            'pending_count': 0,
            'approved_count': 0,
            'rejected_count': 0,
          },
          'can_edit': false, // 标记不可编辑
          'permission_message': '员工权限只能查看菜品，如需修改请联系管理员',
        };
      }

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
        final data = response.data['data'];
        data['can_edit'] = true; // 管理员可编辑
        return data;
      } else {
        throw Exception(response.data['message'] ?? '获取失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 获取整合数据失败: ${e.response?.data}');

      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }

      // 🔐 如果是权限错误(403)，返回员工友好提示
      if (e.response?.statusCode == 403) {
        throw Exception('员工权限不足，请联系管理员');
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
    int? weightGrams,
    List<Map<String, dynamic>>? weightItems,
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
      if (weightGrams != null) {
        data['weight_grams'] = weightGrams;
      }
      if (weightItems != null) {
        data['weight_items'] = weightItems;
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

  /// 切换菜品上下架状态
  ///
  /// 参数：
  /// - dishId: 菜品ID
  /// - saleStatus: 目标状态 (on_sale/off_shelf)，不传则自动切换
  ///
  /// 返回：
  /// - sale_status: 更新后的状态
  Future<String> toggleAvailability(int dishId, {String? saleStatus}) async {
    try {
      print('🔄 [菜品服务] 切换菜品状态...');
      print('  - 菜品ID: $dishId');
      print('  - 目标状态: ${saleStatus ?? "自动切换"}');

      final data = <String, dynamic>{};
      if (saleStatus != null) {
        data['sale_status'] = saleStatus;
      }

      final response = await _apiService.post(
        '/merchant/dishes/$dishId/toggle-availability/',
        data: data,
      );

      print('✅ [菜品服务] 状态切换成功: ${response.data}');

      if (response.data['code'] == 200) {
        return response.data['data']['sale_status'] ?? 'off_shelf';
      } else {
        throw Exception(response.data['message'] ?? '操作失败');
      }
    } on DioException catch (e) {
      print('❌ [菜品服务] 状态切换失败: ${e.response?.data}');

      if (e.response?.statusCode == 401) {
        throw Exception('登录已过期，请重新登录');
      }

      final message = e.response?.data?['message'] ?? '操作失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [菜品服务] 状态切换异常: $e');
      throw Exception('操作失败：$e');
    }
  }

  // ==================== 套餐管理 ====================

  /// 获取套餐列表
  Future<List<Map<String, dynamic>>> getMealSets({String? status}) async {
    try {
      print('📋 [套餐服务] 获取套餐列表...');

      String url = '/merchant/meal-sets/';
      if (status != null && status != 'all') {
        url += '?status=$status';
      }

      final response = await _apiService.get(url);

      if (response.data['code'] == 200) {
        return List<Map<String, dynamic>>.from(response.data['data'] ?? []);
      } else {
        throw Exception(response.data['message'] ?? '获取失败');
      }
    } catch (e) {
      print('❌ [套餐服务] 获取列表失败: $e');
      throw Exception('获取套餐列表失败：$e');
    }
  }

  /// 创建套餐
  Future<Map<String, dynamic>> createMealSet({
    required String name,
    required double setPrice,
    required List<Map<String, dynamic>> dishes,
    String? description,
    int servesCount = 2,
    double? originalPrice,
    String? coverImage,
    String? tags,
    bool isRecommended = false,
    bool isQuickOrder = true,
    int? dailyLimit,
    bool isDraft = false,
  }) async {
    try {
      print('📝 [套餐服务] 创建套餐...');
      print('  - 名称: $name');
      print('  - 套餐价: $setPrice');
      print('  - 菜品数量: ${dishes.length}');
      print('  - 是否草稿: $isDraft');

      final data = {
        'name': name,
        'set_price': setPrice,
        'dishes': dishes,
        'serves_count': servesCount,
        'is_recommended': isRecommended,
        'is_quick_order': isQuickOrder,
        'is_draft': isDraft,
      };

      if (description != null && description.isNotEmpty) {
        data['description'] = description;
      }
      if (originalPrice != null) {
        data['original_price'] = originalPrice;
      }
      if (coverImage != null && coverImage.isNotEmpty) {
        data['cover_image'] = coverImage;
      }
      if (tags != null && tags.isNotEmpty) {
        data['tags'] = tags;
      }
      if (dailyLimit != null) {
        data['daily_limit'] = dailyLimit;
      }

      final response = await _apiService.post(
        '/merchant/meal-sets/',
        data: data,
      );

      print('✅ [套餐服务] 创建结果: ${response.data}');

      if (response.data['code'] == 200) {
        return response.data['data'];
      } else {
        throw Exception(response.data['message'] ?? '创建失败');
      }
    } on DioException catch (e) {
      print('❌ [套餐服务] 创建失败: ${e.response?.data}');
      final message = e.response?.data?['message'] ?? '创建失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [套餐服务] 创建异常: $e');
      throw Exception('创建失败：$e');
    }
  }

  /// 获取套餐详情
  Future<Map<String, dynamic>> getMealSetDetail(int mealSetId) async {
    try {
      final response = await _apiService.get('/merchant/meal-sets/$mealSetId/');

      if (response.data['code'] == 200) {
        return response.data['data'];
      } else {
        throw Exception(response.data['message'] ?? '获取失败');
      }
    } catch (e) {
      print('❌ [套餐服务] 获取详情失败: $e');
      throw Exception('获取套餐详情失败：$e');
    }
  }

  /// 删除套餐
  Future<void> deleteMealSet(int mealSetId) async {
    try {
      final response =
          await _apiService.delete('/merchant/meal-sets/$mealSetId/');

      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '删除失败');
      }
    } catch (e) {
      print('❌ [套餐服务] 删除失败: $e');
      throw Exception('删除套餐失败：$e');
    }
  }

  /// 提交套餐审核
  Future<void> submitMealSet(int mealSetId) async {
    try {
      final response =
          await _apiService.post('/merchant/meal-sets/$mealSetId/submit/');

      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '提交失败');
      }
    } catch (e) {
      print('❌ [套餐服务] 提交审核失败: $e');
      throw Exception('提交审核失败：$e');
    }
  }

  /// 切换套餐上下架状态
  /// 返回新的 is_active 状态
  Future<bool> toggleMealSetActive(int mealSetId) async {
    try {
      print('🔄 [套餐服务] 切换套餐上下架状态...');
      print('  - 套餐ID: $mealSetId');

      final response = await _apiService.post(
        '/merchant/meal-sets/$mealSetId/toggle-active/',
      );

      print('✅ [套餐服务] 状态切换成功: ${response.data}');

      if (response.data['code'] == 200) {
        return response.data['data']['is_active'] ?? false;
      } else {
        throw Exception(response.data['message'] ?? '操作失败');
      }
    } catch (e) {
      print('❌ [套餐服务] 切换状态失败: $e');
      throw Exception('操作失败：$e');
    }
  }

  /// 更新套餐
  Future<Map<String, dynamic>> updateMealSet({
    required int mealSetId,
    required String name,
    required double setPrice,
    required List<Map<String, dynamic>> dishes,
    String? description,
    int servesCount = 2,
    double? originalPrice,
    String? coverImage,
    String? tags,
    bool isRecommended = false,
    bool isQuickOrder = true,
    int? dailyLimit,
  }) async {
    try {
      print('📝 [套餐服务] 更新套餐...');
      print('  - ID: $mealSetId');
      print('  - 名称: $name');
      print('  - 套餐价: $setPrice');

      final data = {
        'name': name,
        'set_price': setPrice,
        'dishes': dishes,
        'serves_count': servesCount,
        'is_recommended': isRecommended,
        'is_quick_order': isQuickOrder,
      };

      if (description != null && description.isNotEmpty) {
        data['description'] = description;
      }
      if (originalPrice != null) {
        data['original_price'] = originalPrice;
      }
      if (coverImage != null && coverImage.isNotEmpty) {
        data['cover_image'] = coverImage;
      }
      if (tags != null && tags.isNotEmpty) {
        data['tags'] = tags;
      }
      if (dailyLimit != null) {
        data['daily_limit'] = dailyLimit;
      }

      final response = await _apiService.put(
        '/merchant/meal-sets/$mealSetId/',
        data: data,
      );

      print('✅ [套餐服务] 更新结果: ${response.data}');

      if (response.data['code'] == 200) {
        return response.data['data'];
      } else {
        throw Exception(response.data['message'] ?? '更新失败');
      }
    } on DioException catch (e) {
      print('❌ [套餐服务] 更新失败: ${e.response?.data}');
      final message = e.response?.data?['message'] ?? '更新失败';
      throw Exception(message);
    } catch (e) {
      print('❌ [套餐服务] 更新异常: $e');
      throw Exception('更新失败：$e');
    }
  }

  /// 获取套餐类型及商家的启用配置列表
  Future<List<Map<String, dynamic>>> getMealSetTypeConfigs() async {
    try {
      print('📋 [套餐服务] 获取套餐类型及启用配置...');
      final response =
          await _apiService.get('/merchant/meal-sets/type-config/');
      if (response.data['code'] == 200) {
        final List list = response.data['data'] ?? [];
        return List<Map<String, dynamic>>.from(list);
      } else {
        throw Exception(response.data['message'] ?? '获取配置失败');
      }
    } on DioException catch (e) {
      print('❌ [套餐服务] 获取配置失败: ${e.response?.data}');
      throw Exception(e.response?.data?['message'] ?? '获取配置失败');
    } catch (e) {
      print('❌ [套餐服务] 获取配置异常: $e');
      throw Exception('获取配置异常：$e');
    }
  }

  /// 批量保存商家的套餐类别启用配置
  Future<List<Map<String, dynamic>>> saveMealSetTypeConfigs(
      List<Map<String, dynamic>> configs) async {
    try {
      print('📋 [套餐服务] 保存套餐类型启用配置: $configs');
      final response = await _apiService.post(
        '/merchant/meal-sets/type-config/',
        data: {'configs': configs},
      );
      if (response.data['code'] == 200) {
        final List list = response.data['data'] ?? [];
        return List<Map<String, dynamic>>.from(list);
      } else {
        throw Exception(response.data['message'] ?? '保存配置失败');
      }
    } on DioException catch (e) {
      print('❌ [套餐服务] 保存配置失败: ${e.response?.data}');
      throw Exception(e.response?.data?['message'] ?? '保存配置失败');
    } catch (e) {
      print('❌ [套餐服务] 保存配置异常: $e');
      throw Exception('保存配置异常：$e');
    }
  }

  /// 添加自定义套餐类别
  Future<Map<String, dynamic>> addMealSetType(String name) async {
    try {
      print('📋 [套餐服务] 添加自定义套餐分类: $name');
      final response = await _apiService.post(
        '/merchant/meal-sets/types/',
        data: {'name': name},
      );
      if (response.data['code'] == 200) {
        return Map<String, dynamic>.from(response.data['data']);
      } else {
        throw Exception(response.data['message'] ?? '创建失败');
      }
    } on DioException catch (e) {
      print('❌ [套餐服务] 创建失败: ${e.response?.data}');
      throw Exception(e.response?.data?['message'] ?? '创建失败');
    } catch (e) {
      print('❌ [套餐服务] 创建异常: $e');
      throw Exception('创建异常：$e');
    }
  }

  /// 删除自定义套餐类别
  Future<void> deleteMealSetType(int typeId) async {
    try {
      print('📋 [套餐服务] 删除套餐分类 ID: $typeId');
      final response =
          await _apiService.delete('/merchant/meal-sets/types/$typeId/');
      if (response.data['code'] != 200) {
        throw Exception(response.data['message'] ?? '删除失败');
      }
    } on DioException catch (e) {
      print('❌ [套餐服务] 删除失败: ${e.response?.data}');
      throw Exception(e.response?.data?['message'] ?? '删除失败');
    } catch (e) {
      print('❌ [套餐服务] 删除异常: $e');
      throw Exception('删除异常：$e');
    }
  }
}

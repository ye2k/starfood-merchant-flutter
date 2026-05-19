import 'package:dio/dio.dart';
import 'api_service.dart';
import '../config/api_config.dart';

class ActivityService {
  final ApiService _apiService = ApiService();

  /// 获取商家活动列表
  Future<Response> getActivities() async {
    try {
      print('🔍 [ActivityService] 获取商家活动列表');
      final response =
          await _apiService.get('${ApiConfig.baseUrl}/merchant/activities/');
      print('✅ [ActivityService] 活动列表获取成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 活动列表获取失败: $e');
      rethrow;
    }
  }

  /// 参与活动
  Future<Response> joinActivity(int activityId,
      {Map<String, dynamic>? timeData}) async {
    try {
      print('🔍 [ActivityService] 参与活动: $activityId, timeData: $timeData');

      // 构建请求数据
      Map<String, dynamic> requestData = {
        'activity_id': activityId,
        'action': 'join',
      };

      // 添加时间数据（如果提供）
      if (timeData != null && timeData.isNotEmpty) {
        requestData.addAll(timeData);
      }

      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/merchant/activities/participation/',
        data: requestData,
      );
      print('✅ [ActivityService] 活动参与成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 活动参与失败: $e');
      rethrow;
    }
  }

  /// 退出活动
  Future<Response> leaveActivity(int activityId) async {
    try {
      print('🔍 [ActivityService] 退出活动: $activityId');
      final response = await _apiService.delete(
        '${ApiConfig.baseUrl}/merchant/activities/participation/',
        data: {'activity_id': activityId},
      );
      print('✅ [ActivityService] 活动退出成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 活动退出失败: $e');
      rethrow;
    }
  }

  /// 获取活动菜品列表
  Future<Response> getFreeBillDishes() async {
    try {
      print('🍽️ [ActivityService] 获取活动菜品列表');
      final response = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/activities/free-bill-dishes/');
      print('✅ [ActivityService] 活动菜品获取成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 活动菜品获取失败: $e');
      rethrow;
    }
  }

  /// 批量设置活动菜品（覆盖式）
  Future<Response> saveFreeBillDishes(List<Map<String, dynamic>> dishes) async {
    try {
      print('🍽️ [ActivityService] 保存活动菜品: ${dishes.length} 道');
      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/merchant/activities/free-bill-dishes/',
        data: {'dishes': dishes},
      );
      print('✅ [ActivityService] 活动菜品保存成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 活动菜品保存失败: $e');
      rethrow;
    }
  }

  /// 获取限量信息和变更日志
  Future<Response> getQuotaInfo() async {
    try {
      print('📊 [ActivityService] 获取限量信息');
      final response = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/activities/quota-modify/');
      print('✅ [ActivityService] 限量信息获取成功');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 限量信息获取失败: $e');
      rethrow;
    }
  }

  /// 修改限量数量
  Future<Response> modifyQuota(int newQuota, {String? remark}) async {
    try {
      print('📊 [ActivityService] 修改限量: $newQuota');
      final data = <String, dynamic>{'new_quota': newQuota};
      if (remark != null && remark.isNotEmpty) {
        data['remark'] = remark;
      }
      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/merchant/activities/quota-modify/',
        data: data,
      );
      print('✅ [ActivityService] 限量修改成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 限量修改失败: $e');
      rethrow;
    }
  }

  /// 创建/参与幸运的100活动
  Future<Response> joinLucky100Activity({
    required List<Map<String, dynamic>> packages,
    required String drawDate,
  }) async {
    try {
      print(
          '🎰 [ActivityService] 创建幸运的100活动, 套餐数: ${packages.length}, 开奖日期: $drawDate');
      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/merchant/activities/participation/',
        data: {
          'activity_type': 'lucky_100',
          'action': 'join',
          'packages': packages,
          'draw_date': drawDate,
        },
      );
      print('✅ [ActivityService] 幸运的100活动创建成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 幸运的100活动创建失败: $e');
      rethrow;
    }
  }

  /// 退出幸运的100活动
  Future<Response> leaveLucky100Activity() async {
    try {
      print('🎰 [ActivityService] 退出幸运的100活动');
      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/merchant/activities/participation/',
        data: {
          'activity_type': 'lucky_100',
          'action': 'withdraw',
        },
      );
      print('✅ [ActivityService] 退出幸运的100活动成功');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 退出幸运的100活动失败: $e');
      rethrow;
    }
  }

  /// 【测试用】手动触发幸运的100开奖（忽略开奖时间）
  Future<Response> triggerTestDraw() async {
    try {
      print('🎰 [ActivityService] 触发测试开奖');
      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/super/lucky100/test-draw/',
        data: {},
      );
      print('✅ [ActivityService] 测试开奖结果: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 测试开奖失败: $e');
      rethrow;
    }
  }

  /// 获取活动详情
  Future<Response> getActivityDetail(String activityType) async {
    try {
      print('🔍 [ActivityService] 获取活动详情: $activityType');
      final response = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/activities/$activityType/');
      print('✅ [ActivityService] 活动详情获取成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 活动详情获取失败: $e');
      rethrow;
    }
  }

  /// 切换连续参加状态（黑月八号等周期性活动）
  Future<Response> toggleAutoRenew(String activityType, bool autoRenew) async {
    try {
      print('🔄 [ActivityService] 切换连续参加: $activityType -> $autoRenew');
      final response = await _apiService.patch(
        '${ApiConfig.baseUrl}/merchant/activities/participation/',
        data: {'activity_type': activityType, 'auto_renew': autoRenew},
      );
      print('✅ [ActivityService] 连续参加切换成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 连续参加切换失败: $e');
      rethrow;
    }
  }

  // ==================== 昙花一现活动 ====================

  /// 获取本餐厅所有昙花一现活动列表
  Future<Response> getEphemeralDishActivities() async {
    try {
      print('🌸 [ActivityService] 获取昙花一现活动列表');
      final response = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/activities/ephemeral-dish/');
      print('✅ [ActivityService] 昙花一现列表获取成功');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 昙花一现列表获取失败: $e');
      rethrow;
    }
  }

  /// 创建昙花一现活动（stock和endTime必填，限时限量同时生效）
  Future<Response> createEphemeralDishActivity({
    required int dishId,
    required int startTime,
    int? endTime,
    int? stock,
    int perCustomerLimit = 1,
  }) async {
    try {
      print(
          '🌸 [ActivityService] 创建昙花一现活动: dishId=$dishId, stock=$stock, endTime=$endTime, perCustomerLimit=$perCustomerLimit');
      final Map<String, dynamic> data = {
        'dish_id': dishId,
        'start_time': startTime,
        'per_customer_limit': perCustomerLimit,
      };
      if (endTime != null) data['end_time'] = endTime;
      if (stock != null) data['stock'] = stock;

      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/merchant/activities/ephemeral-dish/',
        data: data,
      );
      print('✅ [ActivityService] 昙花一现活动创建成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 昙花一现活动创建失败: $e');
      rethrow;
    }
  }

  /// 获取可参与昙花一现活动的菜品列表
  Future<Response> getEligibleDishesForEphemeral() async {
    try {
      print('🌸 [ActivityService] 获取可选菜品列表');
      final response = await _apiService.get(
          '${ApiConfig.baseUrl}/merchant/activities/ephemeral-dish/eligible-dishes/');
      print('✅ [ActivityService] 可选菜品获取成功');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 可选菜品获取失败: $e');
      rethrow;
    }
  }
}

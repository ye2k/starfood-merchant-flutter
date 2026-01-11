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
  Future<Response> joinActivity(int activityId) async {
    try {
      print('🔍 [ActivityService] 参与活动: $activityId');
      final response = await _apiService.post(
        '${ApiConfig.baseUrl}/merchant/activities/participation/',
        data: {'activity_id': activityId},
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

  /// 获取活动详情
  Future<Response> getActivityDetail(int activityId) async {
    try {
      print('🔍 [ActivityService] 获取活动详情: $activityId');
      final response = await _apiService
          .get('${ApiConfig.baseUrl}/merchant/activities/$activityId/');
      print('✅ [ActivityService] 活动详情获取成功: ${response.data}');
      return response;
    } catch (e) {
      print('❌ [ActivityService] 活动详情获取失败: $e');
      rethrow;
    }
  }
}

import 'package:get/get.dart';
import '../services/activity_service.dart';
import 'package:fluttertoast/fluttertoast.dart';

class ActivityController extends GetxController {
  final ActivityService _activityService = ActivityService();

  // 可观察状态
  final RxList<Map<String, dynamic>> activities = <Map<String, dynamic>>[].obs;
  final RxBool isLoading = false.obs;
  final RxBool isRefreshing = false.obs;
  final RxString errorMessage = ''.obs;
  final RxMap<String, int> stats = <String, int>{}.obs;

  // 投诉限制状态
  final RxBool complaintRestricted = false.obs;
  final RxString restrictUntil = ''.obs;

  @override
  void onInit() {
    super.onInit();
    loadActivities();
  }

  /// 加载活动列表
  Future<void> loadActivities() async {
    if (isRefreshing.value) return; // 防止重复加载

    try {
      isLoading.value = true;
      errorMessage.value = '';

      final response = await _activityService.getActivities();

      if (response.data['code'] == 200) {
        final data = response.data['data'];
        activities.value =
            List<Map<String, dynamic>>.from(data['activities'] ?? []);
        stats.value = Map<String, int>.from(data['stats'] ?? {});
        complaintRestricted.value = data['complaint_restricted'] == true;
        restrictUntil.value = data['restrict_until'] ?? '';

        print('✅ [ActivityController] 活动列表加载成功: ${activities.length} 个活动');
      } else {
        errorMessage.value = response.data['message'] ?? '获取活动列表失败';
        Fluttertoast.showToast(msg: errorMessage.value);
      }
    } catch (e) {
      errorMessage.value = '网络错误，请检查网络连接';
      Fluttertoast.showToast(msg: errorMessage.value);
      print('❌ [ActivityController] 加载活动列表失败: $e');
    } finally {
      isLoading.value = false;
    }
  }

  /// 刷新活动列表
  Future<void> refreshActivities() async {
    if (isLoading.value) return; // 防止在加载时刷新

    try {
      isRefreshing.value = true;
      errorMessage.value = '';

      final response = await _activityService.getActivities();

      if (response.data['code'] == 200) {
        final data = response.data['data'];
        activities.value =
            List<Map<String, dynamic>>.from(data['activities'] ?? []);
        stats.value = Map<String, int>.from(data['stats'] ?? {});
        complaintRestricted.value = data['complaint_restricted'] == true;
        restrictUntil.value = data['restrict_until'] ?? '';

        Fluttertoast.showToast(msg: '刷新成功');
        print('✅ [ActivityController] 活动列表刷新成功');
      } else {
        errorMessage.value = response.data['message'] ?? '刷新活动列表失败';
        Fluttertoast.showToast(msg: errorMessage.value);
      }
    } catch (e) {
      errorMessage.value = '网络错误，请检查网络连接';
      Fluttertoast.showToast(msg: errorMessage.value);
      print('❌ [ActivityController] 刷新活动列表失败: $e');
    } finally {
      isRefreshing.value = false;
    }
  }

  /// 参与活动
  Future<bool> joinActivity(int activityId,
      {Map<String, dynamic>? timeData}) async {
    try {
      // 先检查当前是否已经参与
      final activity = getActivityById(activityId);
      if (activity != null && activity['isParticipating'] == true) {
        Fluttertoast.showToast(msg: '已经参与该活动');
        return true;
      }

      final response =
          await _activityService.joinActivity(activityId, timeData: timeData);

      if (response.data['code'] == 200) {
        // 更新本地状态
        _updateActivityParticipation(activityId, true);
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '参与活动成功',
          toastLength: Toast.LENGTH_LONG,
        );
        return true;
      } else {
        // 特殊处理重复参与的情况
        String errorMsg = response.data['message'] ?? '参与活动失败';
        if (errorMsg.contains('已参与') ||
            errorMsg.contains('重复') ||
            errorMsg.contains('Duplicate')) {
          // 如果后端返回重复参与错误，更新本地状态为已参与
          _updateActivityParticipation(activityId, true);
          Fluttertoast.showToast(msg: '您已参与该活动');
          return true;
        }

        Fluttertoast.showToast(msg: errorMsg);
        return false;
      }
    } catch (e) {
      String errorStr = e.toString();

      // 检查是否是重复参与的数据库错误
      if (errorStr.contains('Duplicate') || errorStr.contains('1062')) {
        // 更新本地状态为已参与
        _updateActivityParticipation(activityId, true);
        Fluttertoast.showToast(msg: '您已参与该活动');
        return true;
      }

      Fluttertoast.showToast(msg: '网络错误，请检查网络连接');
      print('❌ [ActivityController] 参与活动失败: $e');
      return false;
    }
  }

  /// 退出活动
  Future<bool> leaveActivity(int activityId) async {
    try {
      final response = await _activityService.leaveActivity(activityId);

      if (response.data['code'] == 200) {
        // 更新本地状态
        _updateActivityParticipation(activityId, false);
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '退出活动成功',
          toastLength: Toast.LENGTH_LONG,
        );
        return true;
      } else {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '退出活动失败',
        );
        return false;
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '网络错误，请检查网络连接');
      print('❌ [ActivityController] 退出活动失败: $e');
      return false;
    }
  }

  /// 更新活动参与状态
  void _updateActivityParticipation(int activityId, bool isParticipating) {
    final index = activities
        .indexWhere((activity) => activity['activity_id'] == activityId);
    if (index != -1) {
      activities[index]['isParticipating'] = isParticipating;
      activities.refresh();

      // 更新统计数据
      _updateStats();
    }
  }

  /// 更新统计数据
  void _updateStats() {
    final participating =
        activities.where((a) => a['isParticipating'] == true).length;
    final available =
        activities.where((a) => a['isParticipating'] == false).length;
    final total = activities.length;

    stats.value = {
      'participating': participating,
      'available': available,
      'total': total,
    };
  }

  /// 获取参与状态统计
  Map<String, int> getStats() {
    return Map<String, int>.from(stats);
  }

  /// 检查是否有错误
  bool hasError() {
    return errorMessage.value.isNotEmpty;
  }

  /// 清除错误
  void clearError() {
    errorMessage.value = '';
  }

  /// 根据ID获取活动
  Map<String, dynamic>? getActivityById(int activityId) {
    try {
      return activities
          .firstWhere((activity) => activity['activity_id'] == activityId);
    } catch (e) {
      return null;
    }
  }

  /// 根据类型ID获取活动
  Map<String, dynamic>? getActivityByTypeId(String typeId) {
    try {
      return activities.firstWhere((activity) => activity['id'] == typeId);
    } catch (e) {
      return null;
    }
  }

  /// 强制同步活动状态（在状态不一致时使用）
  Future<void> syncActivityStatus() async {
    print('🔄 [ActivityController] 强制同步活动状态...');
    await refreshActivities();
  }
}

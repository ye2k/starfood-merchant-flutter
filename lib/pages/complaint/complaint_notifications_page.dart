import 'dart:async';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../config/api_config.dart';
import '../../services/api_service.dart';
import '../../services/merchant_websocket_service.dart';
import 'merchant_complaint_detail_page.dart';

class ComplaintNotificationsPage extends StatefulWidget {
  final int restaurantId;

  const ComplaintNotificationsPage({super.key, required this.restaurantId});

  @override
  State<ComplaintNotificationsPage> createState() =>
      _ComplaintNotificationsPageState();
}

class _ComplaintNotificationsPageState
    extends State<ComplaintNotificationsPage> {
  final ApiService _apiService = ApiService();

  bool _isLoading = true;
  List<Map<String, dynamic>> _complaints = [];
  int _totalComplaintCount = 0;
  Timer? _countdownTimer;
  StreamSubscription? _warningSubscription;

  static const Map<String, Color> _reasonColors = {
    'false_info': Color(0xFF26A69A),
    'quality': Color(0xFF66BB6A),
    'hygiene': Color(0xFFEF5350),
    'price': Color(0xFFFFB300),
    'service': Color(0xFF42A5F5),
    'closed': Color(0xFFE53935),
    'photo_mismatch': Color(0xFF9C27B0),
    'other': Color(0xFF8D6E63),
  };

  static const Map<String, Color> _statusColors = {
    'pending': Color(0xFFFF6B35),
    'processing': Color(0xFF1565C0),
    'resolved': Color(0xFF2E7D32),
    'punished': Color(0xFFE53935),
    'rejected': Color(0xFF757575),
    'platform_intervene': Color(0xFF1565C0),
  };

  static const Map<String, String> _statusLabels = {
    'pending': '待处理',
    'processing': '处理中',
    'resolved': '已解决',
    'punished': '已被处理',
    'rejected': '已驳回',
    'platform_intervene': '平台介入中',
  };

  @override
  void initState() {
    super.initState();
    _loadComplaints();
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
    _subscribeWarning();
  }

  void _subscribeWarning() {
    try {
      final ws = Get.find<MerchantWebSocketService>();
      _warningSubscription = ws.complaint5minWarningStream.listen((data) {
        if (!mounted) return;
        final msg = data['message'] as String? ?? '投诉处理时间仅剩5分钟，请尽快处理！';
        final reportId = data['report_id'];
        _showUrgentWarning(msg, reportId);
        _loadComplaints();
      });
    } catch (_) {}
  }

  void _showUrgentWarning(String message, dynamic reportId) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.warning_amber_rounded,
                    size: 28.sp, color: const Color(0xFFFF6B35)),
              ),
              SizedBox(height: 12.h),
              Text(
                '投诉紧急提醒',
                style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF6B35)),
              ),
              SizedBox(height: 10.h),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: 120.h),
                child: SingleChildScrollView(
                  child: Text(
                    message,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                        fontSize: 12.sp, color: Colors.black87, height: 1.5),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(ctx),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: Colors.grey[600],
                        side: BorderSide(color: Colors.grey[300]!),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r)),
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                      ),
                      child: Text('知道了', style: TextStyle(fontSize: 13.sp)),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(ctx);
                        final complaint = _complaints.firstWhereOrNull(
                            (c) => c['report_id'] == reportId);
                        if (complaint != null) _openDetail(complaint);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        foregroundColor: Colors.white,
                        elevation: 0,
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10.r)),
                        padding: EdgeInsets.symmetric(vertical: 10.h),
                      ),
                      child: Text('立即处理',
                          style: TextStyle(
                              fontSize: 13.sp, fontWeight: FontWeight.w600)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    _warningSubscription?.cancel();
    super.dispose();
  }

  Future<void> _loadComplaints() async {
    try {
      setState(() => _isLoading = true);
      final response = await _apiService.get(
        ApiConfig.merchantComplaints,
        params: {'restaurant_id': widget.restaurantId.toString()},
      );
      if (response.data['status'] == 'success') {
        final list = List<Map<String, dynamic>>.from(
          (response.data['data'] as List)
              .map((e) => Map<String, dynamic>.from(e as Map)),
        );
        setState(() {
          _complaints = list;
          _totalComplaintCount =
              (response.data['total_complaint_count'] as num? ?? 0).toInt();
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
      }
    } catch (e) {
      print(' [投诉页] 加载投诉失败: $e');
      setState(() => _isLoading = false);
    }
  }

  void _openDetail(Map<String, dynamic> complaint) {
    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => MerchantComplaintDetailPage(
          complaint: complaint,
          onComplaintUpdated: (updated) {
            setState(() {
              final idx = _complaints
                  .indexWhere((c) => c['report_id'] == updated['report_id']);
              if (idx != -1) _complaints[idx] = updated;
            });
          },
        ),
      ),
    );
  }

  void _showTestPicker(String type) {
    final List<Map<String, dynamic>> candidates;
    final String title;
    final String emptyMsg;
    if (type == 'punishment') {
      candidates = _complaints
          .where((c) => c['status'] == 'platform_intervene')
          .toList();
      title = '选择要立即触发惩罚的投诉';
      emptyMsg = '当前没有【平台介入中】状态的投诉';
    } else {
      candidates = _complaints.where((c) => c['status'] == 'pending').toList();
      title = '选择要推送5分钟警告的投诉';
      emptyMsg = '当前没有【待处理】状态的投诉';
    }

    if (candidates.isEmpty) {
      _showSnack(emptyMsg);
      return;
    }

    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r))),
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(height: 12.h),
            Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2))),
            SizedBox(height: 12.h),
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              child: Text(title,
                  style:
                      TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
            ),
            SizedBox(height: 8.h),
            ...candidates.map((c) {
              final reason =
                  (c['reason_display'] ?? c['reason'] ?? '未知').toString();
              final reportId = c['report_id'];
              final time = (c['created_time'] ?? '').toString();
              return ListTile(
                leading: CircleAvatar(
                  radius: 16.r,
                  backgroundColor: const Color(0xFFFF6B35).withOpacity(0.12),
                  child: Icon(Icons.receipt_long_outlined,
                      size: 16.sp, color: const Color(0xFFFF6B35)),
                ),
                title: Text('$reason  #$reportId',
                    style: TextStyle(
                        fontSize: 13.sp, fontWeight: FontWeight.w500)),
                subtitle: Text(time,
                    style: TextStyle(fontSize: 11.sp, color: Colors.grey)),
                onTap: () {
                  Navigator.pop(ctx);
                  if (type == 'punishment') {
                    _testTriggerPunishment(reportId);
                  } else {
                    _test5minWarning(reportId);
                  }
                },
              );
            }),
            SizedBox(height: 8.h),
          ],
        ),
      ),
    );
  }

  Future<void> _testTriggerPunishment(dynamic reportId) async {
    try {
      final res = await _apiService.post(
        ApiConfig.testTriggerPunishment,
        data: {'report_id': reportId},
      );
      final msg = (res.data['message'] ?? '操作完成').toString();
      final logs = (res.data['logs'] as List?)?.cast<String>() ?? [];
      final detail = logs.isNotEmpty ? logs.join('\n') : msg;
      _showTestResultDialog(success: true, title: '惩罚测试完成', detail: detail);
      _loadComplaints();
    } on DioException catch (e) {
      final body = e.response?.data;
      final errMsg = (body is Map ? body['message'] : null)?.toString() ??
          e.message ??
          '未知错误';
      final tb = (body is Map ? body['traceback'] : null)?.toString() ?? '';
      _showTestResultDialog(
          success: false,
          title: '惩罚测试失败',
          detail: errMsg + (tb.isNotEmpty ? '\n\n$tb' : ''));
    } catch (e) {
      _showTestResultDialog(
          success: false, title: '惩罚测试失败', detail: e.toString());
    }
  }

  Future<void> _test5minWarning(dynamic reportId) async {
    try {
      final res = await _apiService.post(
        ApiConfig.testComplaint5minWarning,
        data: {'report_id': reportId},
      );
      final remaining = (res.data['remaining_seconds'] as num?)?.toInt() ?? 0;
      final complaint =
          _complaints.firstWhereOrNull((c) => c['report_id'] == reportId);
      final reason =
          (complaint?['reason_display'] ?? complaint?['reason'] ?? '未知')
              .toString();
      final mins = remaining ~/ 60;
      final secs = remaining % 60;
      final warnMsg = remaining > 0
          ? '投诉【$reason】处理时间仅剩 $mins 分 $secs 秒，请立即处理！'
          : '投诉【$reason】处理时间已到，请立即处理！';
      _showUrgentWarning(warnMsg, reportId);
    } on DioException catch (e) {
      final body = e.response?.data;
      final errMsg = (body is Map ? body['message'] : null)?.toString() ??
          e.message ??
          '未知错误';
      _showTestResultDialog(success: false, title: '5分钟警告推送失败', detail: errMsg);
    } catch (e) {
      _showTestResultDialog(
          success: false, title: '5分钟警告推送失败', detail: e.toString());
    }
  }

  void _showTestResultDialog(
      {required bool success, required String title, required String detail}) {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        child: Padding(
          padding: EdgeInsets.fromLTRB(20.w, 24.h, 20.w, 16.h),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 48.w,
                height: 48.w,
                decoration: BoxDecoration(
                  color: (success
                          ? const Color(0xFF2E7D32)
                          : const Color(0xFFE53935))
                      .withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  success ? Icons.check_circle_outline : Icons.error_outline,
                  size: 28.sp,
                  color: success
                      ? const Color(0xFF2E7D32)
                      : const Color(0xFFE53935),
                ),
              ),
              SizedBox(height: 12.h),
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: success
                      ? const Color(0xFF2E7D32)
                      : const Color(0xFFE53935),
                ),
              ),
              SizedBox(height: 10.h),
              ConstrainedBox(
                constraints: BoxConstraints(maxHeight: 200.h),
                child: SingleChildScrollView(
                  child: Text(
                    detail,
                    style: TextStyle(
                        fontSize: 12.sp, color: Colors.black87, height: 1.5),
                  ),
                ),
              ),
              SizedBox(height: 16.h),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(ctx),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: success
                        ? const Color(0xFF2E7D32)
                        : const Color(0xFFE53935),
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10.r)),
                    padding: EdgeInsets.symmetric(vertical: 10.h),
                  ),
                  child: Text('知道了',
                      style: TextStyle(
                          fontSize: 14.sp, fontWeight: FontWeight.w600)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  void _showSnack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        behavior: SnackBarBehavior.floating,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
        backgroundColor: const Color(0xFF2E7D32),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  int _remainingSeconds(int deadlineTs) {
    final now = DateTime.now().millisecondsSinceEpoch ~/ 1000;
    return (deadlineTs - now).clamp(0, 9999);
  }

  String _formatCountdown(int seconds) {
    if (seconds <= 0) return '已超时';
    final m = seconds ~/ 60;
    final s = seconds % 60;
    return '${m.toString().padLeft(2, '0')}:${s.toString().padLeft(2, '0')}';
  }

  Color _countdownColor(int seconds) {
    if (seconds <= 0) return Colors.grey;
    if (seconds <= 600) return const Color(0xFFE53935);
    if (seconds <= 1200) return const Color(0xFFFF6B35);
    return const Color(0xFF2E7D32);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: _buildAppBar(),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(
                valueColor: AlwaysStoppedAnimation<Color>(Color(0xFFFF6B35)),
              ),
            )
          : RefreshIndicator(
              color: const Color(0xFFFF6B35),
              onRefresh: _loadComplaints,
              child: _complaints.isEmpty
                  ? Column(
                      children: [
                        _buildStatsHeader(),
                        Expanded(child: _buildEmptyState()),
                      ],
                    )
                  : ListView.builder(
                      padding: EdgeInsets.symmetric(
                          horizontal: 16.w, vertical: 16.h),
                      itemCount: _complaints.length + 1,
                      itemBuilder: (_, i) {
                        if (i == 0) return _buildStatsHeader();
                        return Padding(
                          padding: EdgeInsets.only(top: 12.h),
                          child: _buildCard(_complaints[i - 1]),
                        );
                      },
                    ),
            ),
    );
  }

  AppBar _buildAppBar() {
    final pendingCount = _complaints
        .where((c) => c['status'] == 'pending' || c['status'] == 'processing')
        .length;
    return AppBar(
      elevation: 0,
      backgroundColor: Colors.white,
      leading: IconButton(
        icon:
            Icon(Icons.arrow_back_ios_new, color: Colors.black87, size: 20.sp),
        onPressed: () => Navigator.of(context).pop(),
      ),
      title: Row(
        children: [
          Text(
            '待处理通知',
            style: TextStyle(
              color: Colors.black87,
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
            ),
          ),
          if (pendingCount > 0) ...[
            SizedBox(width: 8.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                '$pendingCount',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.bold),
              ),
            ),
          ],
        ],
      ),
      actions: [
        PopupMenuButton<String>(
          icon: Icon(Icons.science_outlined,
              color: Colors.grey[600], size: 22.sp),
          tooltip: '测试工具',
          onSelected: (value) {
            if (value == 'punishment') _showTestPicker('punishment');
            if (value == 'warning') _showTestPicker('warning');
          },
          itemBuilder: (_) => [
            PopupMenuItem(
              value: 'punishment',
              child: Row(
                children: [
                  Icon(Icons.gavel,
                      color: const Color(0xFFE53935), size: 18.sp),
                  SizedBox(width: 8.w),
                  Text('测试：立即触发惩罚', style: TextStyle(fontSize: 13.sp)),
                ],
              ),
            ),
            PopupMenuItem(
              value: 'warning',
              child: Row(
                children: [
                  Icon(Icons.warning_amber_rounded,
                      color: const Color(0xFFFF6B35), size: 18.sp),
                  SizedBox(width: 8.w),
                  Text('测试：5分钟警告推送', style: TextStyle(fontSize: 13.sp)),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _buildStatsHeader() {
    final pendingCount =
        _complaints.where((c) => c['status'] == 'pending').length;
    final processingCount =
        _complaints.where((c) => c['status'] == 'processing').length;
    final resolvedCount = _complaints
        .where((c) => c['status'] == 'resolved' || c['status'] == 'punished')
        .length;
    return Container(
      margin: EdgeInsets.only(bottom: 4.h),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF6B35), Color(0xFFFF8C42)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6B35).withOpacity(0.25),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.bar_chart_rounded, color: Colors.white, size: 18.sp),
              SizedBox(width: 6.w),
              Text(
                '投诉统计',
                style: TextStyle(
                  color: Colors.white,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
              const Spacer(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '累计被投诉 $_totalComplaintCount 次',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Row(
            children: [
              _statChip(
                  '待处理', pendingCount, Colors.white, const Color(0xFFFF6B35)),
              SizedBox(width: 10.w),
              _statChip('处理中', processingCount, Colors.white,
                  const Color(0xFF1565C0)),
              SizedBox(width: 10.w),
              _statChip(
                  '已解决', resolvedCount, Colors.white, const Color(0xFF2E7D32)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _statChip(String label, int count, Color bg, Color textColor) {
    return Expanded(
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        decoration: BoxDecoration(
          color: bg.withOpacity(0.18),
          borderRadius: BorderRadius.circular(10),
        ),
        child: Column(
          children: [
            Text(
              '$count',
              style: TextStyle(
                color: Colors.white,
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
            SizedBox(height: 2.h),
            Text(
              label,
              style: TextStyle(
                color: Colors.white.withOpacity(0.85),
                fontSize: 11.sp,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: 88.w,
            height: 88.w,
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35).withOpacity(0.08),
              shape: BoxShape.circle,
            ),
            child: Icon(
              Icons.check_circle_outline_rounded,
              size: 48.sp,
              color: const Color(0xFFFF6B35),
            ),
          ),
          SizedBox(height: 16.h),
          Text(
            '暂无待处理通知',
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black54,
            ),
          ),
          SizedBox(height: 6.h),
          Text(
            '目前没有用户投诉，继续保持！',
            style: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  //  紧凑摘要卡片
  Widget _buildCard(Map<String, dynamic> complaint) {
    final reason = (complaint['reason'] ?? 'other').toString();
    final reasonDisplay = (complaint['reason_display'] ?? '未知').toString();
    final description = (complaint['description'] ?? '').toString();
    final status = (complaint['status'] ?? 'pending').toString();
    final deadlineTs = (complaint['deadline_ts'] ?? 0) as num;
    final createdTime = (complaint['created_time'] ?? '').toString();
    final userName = (complaint['user_name'] ?? '匿名用户').toString();
    final userPhoneMasked = (complaint['user_phone_masked'] ?? '').toString();
    final followUpCount = (complaint['follow_up_count'] as int?) ?? 0;
    final mrList = (complaint['merchant_replies'] as List?)?.cast<Map>() ?? [];
    final followUps = (complaint['follow_ups'] as List?)?.cast<Map>() ?? [];

    final reasonColor = _reasonColors[reason] ?? const Color(0xFF8D6E63);
    final statusColor = _statusColors[status] ?? Colors.grey;
    final statusLabel = _statusLabels[status] ?? status;

    final remaining = _remainingSeconds(deadlineTs.toInt());
    final isDone =
        status == 'resolved' || status == 'rejected' || status == 'punished';
    final isPlatformIntervene = status == 'platform_intervene';
    final isMerchantCaughtUp =
        status == 'processing' && mrList.length > followUpCount;
    final isStopped = isDone || isMerchantCaughtUp || isPlatformIntervene;
    final isUrgent = !isStopped && remaining <= 600 && remaining > 0;
    final cdColor = isStopped ? Colors.grey : _countdownColor(remaining);

    // 最新一条消息摘要
    final List<Map<String, dynamic>> thread = [];
    for (final mr in mrList) {
      thread.add({
        'label': '商家回复',
        'time': (mr['created_time'] ?? '').toString(),
        'ts': (mr['timestamp'] as num?)?.toInt() ?? 0,
        'color': const Color(0xFF2E7D32),
      });
    }
    for (final fu in followUps) {
      thread.add({
        'label': '顾客追诉',
        'time': (fu['created_time'] ?? '').toString(),
        'ts': (fu['timestamp'] as num?)?.toInt() ?? 0,
        'color': const Color(0xFFF57C00),
      });
    }
    thread.sort((a, b) => (b['ts'] as int).compareTo(a['ts'] as int));
    final latestItem = thread.isNotEmpty ? thread.first : null;

    return GestureDetector(
      onTap: () => _openDetail(complaint),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: isUrgent
              ? Border.all(
                  color: const Color(0xFFE53935).withOpacity(0.6), width: 1.5)
              : null,
          boxShadow: [
            BoxShadow(
              color: Colors.grey.withOpacity(0.09),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            //  头部：原因标签 + 紧急 + 状态
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                color: reasonColor.withOpacity(0.07),
                borderRadius:
                    const BorderRadius.vertical(top: Radius.circular(14)),
              ),
              child: Row(
                children: [
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: reasonColor,
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      reasonDisplay,
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 12.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  if (isUrgent) ...[
                    SizedBox(width: 6.w),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 7.w, vertical: 3.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFE53935),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.warning_rounded,
                              color: Colors.white, size: 10.sp),
                          SizedBox(width: 3.w),
                          Text('即将超时',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold)),
                        ],
                      ),
                    ),
                  ],
                  const Spacer(),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 9.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: statusColor.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(
                          color: statusColor.withOpacity(0.4), width: 1),
                    ),
                    child: Text(
                      statusLabel,
                      style: TextStyle(
                        color: statusColor,
                        fontSize: 11.sp,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            //  正文区
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 用户信息行
                  Row(children: [
                    Icon(Icons.person_outline,
                        size: 13.sp, color: Colors.grey[400]),
                    SizedBox(width: 4.w),
                    Text(userName,
                        style: TextStyle(
                            fontSize: 12.sp, color: Colors.grey[500])),
                    if (userPhoneMasked.isNotEmpty) ...[
                      SizedBox(width: 10.w),
                      Icon(Icons.phone_outlined,
                          size: 13.sp, color: Colors.grey[400]),
                      SizedBox(width: 3.w),
                      Text(userPhoneMasked,
                          style: TextStyle(
                              fontSize: 12.sp, color: Colors.grey[500])),
                    ],
                    SizedBox(width: 6.w),
                    Icon(Icons.access_time,
                        size: 12.sp, color: Colors.grey[350]),
                    SizedBox(width: 3.w),
                    Text(createdTime,
                        style: TextStyle(
                            fontSize: 11.sp, color: Colors.grey[400])),
                  ]),

                  // 投诉简述
                  if (description.isNotEmpty) ...[
                    SizedBox(height: 6.h),
                    Text(
                      description,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13.sp, color: Colors.black87, height: 1.4),
                    ),
                  ],

                  // 最新活动摘要
                  if (latestItem != null) ...[
                    SizedBox(height: 6.h),
                    Row(children: [
                      Container(
                        width: 3.w,
                        height: 12.h,
                        decoration: BoxDecoration(
                          color: latestItem['color'] as Color,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        '最新：${latestItem['label']}',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: latestItem['color'] as Color,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if ((latestItem['time'] as String).isNotEmpty) ...[
                        SizedBox(width: 4.w),
                        Text(
                          latestItem['time'] as String,
                          style: TextStyle(
                              fontSize: 10.sp, color: Colors.grey[400]),
                        ),
                      ],
                    ]),
                  ],
                ],
              ),
            ),

            //  底部：倒计时 + 箭头
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
              decoration: BoxDecoration(
                color: isStopped
                    ? Colors.grey.withOpacity(0.04)
                    : cdColor.withOpacity(0.06),
                borderRadius:
                    const BorderRadius.vertical(bottom: Radius.circular(14)),
                border: Border(
                  top: BorderSide(color: Colors.grey.withOpacity(0.1)),
                ),
              ),
              child: Row(children: [
                Icon(
                  isDone
                      ? Icons.check_circle_outline
                      : isMerchantCaughtUp
                          ? Icons.hourglass_disabled_outlined
                          : (remaining <= 0
                              ? Icons.timer_off_outlined
                              : Icons.timer_outlined),
                  size: 14.sp,
                  color: cdColor,
                ),
                SizedBox(width: 5.w),
                Text(
                  isDone
                      ? '已处理完毕'
                      : isPlatformIntervene
                          ? '顾客不满意，已上报平台'
                          : isMerchantCaughtUp
                              ? '已回复，等待顾客确认'
                              : (remaining <= 0
                                  ? '处理时间已超时'
                                  : '剩余 ${_formatCountdown(remaining)}'),
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: isStopped ? Colors.grey : cdColor,
                    fontWeight: isUrgent ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
                const Spacer(),
                Text(
                  '查看详情',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[400],
                  ),
                ),
                SizedBox(width: 2.w),
                Icon(Icons.chevron_right, size: 16.sp, color: Colors.grey[400]),
              ]),
            ),
          ],
        ),
      ),
    );
  }
}

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';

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

  // 投诉原因颜色映射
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

  // 状态颜色和文字映射
  static const Map<String, Color> _statusColors = {
    'pending': Color(0xFFFF6B35),
    'processing': Color(0xFF1565C0),
    'resolved': Color(0xFF2E7D32),
    'rejected': Color(0xFF757575),
  };

  static const Map<String, String> _statusLabels = {
    'pending': '待处理',
    'processing': '处理中',
    'resolved': '已解决',
    'rejected': '已驳回',
  };

  @override
  void initState() {
    super.initState();
    _loadComplaints();
    // 每秒刷新倒计时
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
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
      print('❌ [投诉页] 加载投诉失败: $e');
      setState(() => _isLoading = false);
    }
  }

  Future<void> _updateStatus(int reportId, String newStatus) async {
    try {
      final response = await _apiService.post(
        ApiConfig.updateComplaintStatus,
        data: {'report_id': reportId, 'status': newStatus},
      );
      if (response.data['status'] == 'success') {
        setState(() {
          final idx = _complaints.indexWhere((c) => c['report_id'] == reportId);
          if (idx != -1) {
            _complaints[idx] = Map<String, dynamic>.from(_complaints[idx]);
            _complaints[idx]['status'] = newStatus;
            _complaints[idx]['status_display'] =
                _statusLabels[newStatus] ?? newStatus;
          }
        });
        _showSnack(newStatus == 'resolved'
            ? '已标记为已解决 ✓'
            : newStatus == 'processing'
                ? '已标记为处理中 ✓'
                : '状态已更新');
      }
    } catch (e) {
      print('❌ [投诉页] 更新状态失败: $e');
      _showSnack('操作失败，请重试');
    }
  }

  Future<void> _replyComplaint(int reportId, String replyText) async {
    try {
      final response = await _apiService.post(
        ApiConfig.replyComplaint,
        data: {'report_id': reportId, 'reply': replyText},
      );
      if (response.data['status'] == 'success') {
        setState(() {
          final idx = _complaints.indexWhere((c) => c['report_id'] == reportId);
          if (idx != -1) {
            _complaints[idx] = Map<String, dynamic>.from(_complaints[idx]);
            _complaints[idx]['merchant_reply'] = replyText;
            // 将新回复追加到merchant_replies数组
            final now = DateTime.now();
            final nowStr =
                '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
            final List replies = List.from(
                (_complaints[idx]['merchant_replies'] as List?) ?? []);
            replies.add({
              'text': replyText,
              'timestamp': now.millisecondsSinceEpoch ~/ 1000,
              'created_time': nowStr
            });
            _complaints[idx]['merchant_replies'] = replies;
            if (_complaints[idx]['status'] == 'pending') {
              _complaints[idx]['status'] = 'processing';
              _complaints[idx]['status_display'] = '处理中';
            }
          }
        });
        _showSnack('回复已发送 ✓');
      } else {
        _showSnack('发送失败，请重试');
      }
    } catch (e) {
      print('❌ [投诉页] 发送回复失败: $e');
      _showSnack('发送失败，请重试');
    }
  }

  void _showReplyDialog(int reportId, String existingReply) {
    final controller = TextEditingController(text: existingReply);
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Row(
          children: [
            Icon(Icons.reply_rounded,
                color: const Color(0xFFFF6B35), size: 22.sp),
            SizedBox(width: 8.w),
            Text(
              '回复顾客',
              style: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
            ),
          ],
        ),
        content: TextField(
          controller: controller,
          maxLines: 4,
          maxLength: 200,
          decoration: InputDecoration(
            hintText: '请输入给顾客的回复说明，如已整改内容、致歉原因等…',
            hintStyle: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
            filled: true,
            fillColor: const Color(0xFFF8F9FA),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(10),
              borderSide: BorderSide.none,
            ),
            contentPadding:
                EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          ),
          style: TextStyle(fontSize: 14.sp),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('取消',
                style: TextStyle(color: Colors.grey[600], fontSize: 14.sp)),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10)),
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
            ),
            onPressed: () {
              final text = controller.text.trim();
              if (text.isEmpty) {
                _showSnack('回复内容不能为空');
                return;
              }
              Navigator.of(ctx).pop();
              _replyComplaint(reportId, text);
            },
            child: Text('发送',
                style: TextStyle(
                    color: Colors.white,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600)),
          ),
        ],
      ),
    );
  }

  Future<void> _callCustomer(String phone) async {
    if (phone.isEmpty) {
      _showSnack('暂无联系方式');
      return;
    }
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else {
      _showSnack('无法拨打电话');
    }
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

  // 计算剩余秒数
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
    if (seconds <= 600) return const Color(0xFFE53935); // < 10 min
    if (seconds <= 1200) return const Color(0xFFFF6B35); // < 20 min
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
    );
  }

  Widget _buildStatsHeader() {
    final pendingCount =
        _complaints.where((c) => c['status'] == 'pending').length;
    final processingCount =
        _complaints.where((c) => c['status'] == 'processing').length;
    final resolvedCount =
        _complaints.where((c) => c['status'] == 'resolved').length;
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
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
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
                    fontWeight: FontWeight.bold,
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

  Widget _buildCard(Map<String, dynamic> complaint) {
    final reportId = complaint['report_id'] as int? ?? 0;
    final reasonDisplay = (complaint['reason_display'] ?? '未知').toString();
    final reason = (complaint['reason'] ?? 'other').toString();
    final description = (complaint['description'] ?? '').toString();
    final status = (complaint['status'] ?? 'pending').toString();
    final deadlineTs = (complaint['deadline_ts'] ?? 0) as num;
    final createdTime = (complaint['created_time'] ?? '').toString();
    final followUps = (complaint['follow_ups'] as List?)?.cast<Map>() ?? [];
    final merchantRepliesCount =
        ((complaint['merchant_replies'] as List?) ?? []).length;
    final followUpCount = (complaint['follow_up_count'] as int?) ?? 0;
    // 商家已回复追上所有追诉时，倒计时停止
    final isMerchantCaughtUp =
        status == 'processing' && merchantRepliesCount > followUpCount;

    final reasonColor = _reasonColors[reason] ?? const Color(0xFF8D6E63);
    final statusColor = _statusColors[status] ?? Colors.grey;
    final statusLabel = _statusLabels[status] ?? status;
    final remaining = _remainingSeconds(deadlineTs.toInt());
    final isOverdue = remaining <= 0;
    final isDone = status == 'resolved' || status == 'rejected';
    final isStopped = isDone || isMerchantCaughtUp;
    final cdColor = isStopped ? Colors.grey : _countdownColor(remaining);
    final isUrgent = !isStopped && remaining <= 600 && remaining > 0;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: isUrgent
            ? Border.all(
                color: const Color(0xFFE53935).withOpacity(0.5), width: 1.5)
            : null,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // ── 标题栏 ──
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: reasonColor.withOpacity(0.08),
              borderRadius:
                  const BorderRadius.vertical(top: Radius.circular(16)),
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
                SizedBox(width: 8.w),
                // 紧急标签
                if (isUrgent)
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFE53935),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.warning_rounded,
                            color: Colors.white, size: 11.sp),
                        SizedBox(width: 3.w),
                        Text(
                          '即将超时',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.sp,
                              fontWeight: FontWeight.bold),
                        ),
                      ],
                    ),
                  ),
                const Spacer(),
                // 状态标签
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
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

          // ── 内容区 ──
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 用户联系信息行
                Builder(builder: (_) {
                  final userPhone = (complaint['user_phone'] ?? '').toString();
                  final userPhoneMasked =
                      (complaint['user_phone_masked'] ?? '').toString();
                  final userName =
                      (complaint['user_name'] ?? '匿名用户').toString();
                  return Row(
                    children: [
                      Icon(Icons.person_outline,
                          size: 13.sp, color: Colors.grey[400]),
                      SizedBox(width: 4.w),
                      Text(
                        userName,
                        style:
                            TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
                      ),
                      if (userPhoneMasked.isNotEmpty) ...[
                        SizedBox(width: 8.w),
                        Icon(Icons.phone_outlined,
                            size: 13.sp, color: Colors.grey[400]),
                        SizedBox(width: 3.w),
                        Text(
                          userPhoneMasked,
                          style: TextStyle(
                              fontSize: 12.sp, color: Colors.grey[500]),
                        ),
                        SizedBox(width: 6.w),
                        GestureDetector(
                          onTap: () => _callCustomer(userPhone),
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFF1976D2).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(8),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.call_rounded,
                                    size: 11.sp,
                                    color: const Color(0xFF1976D2)),
                                SizedBox(width: 3.w),
                                Text(
                                  '联系顾客',
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: const Color(0xFF1976D2),
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ],
                    ],
                  );
                }),
                SizedBox(height: 6.h),
                // 时间行
                Row(
                  children: [
                    Icon(Icons.access_time,
                        size: 13.sp, color: Colors.grey[400]),
                    SizedBox(width: 4.w),
                    Text(
                      createdTime,
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
                    ),
                  ],
                ),

                SizedBox(height: 10.h),

                // 倒计时行
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    color: isStopped
                        ? Colors.grey.withOpacity(0.06)
                        : cdColor.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isDone
                            ? Icons.check_circle_outline
                            : isMerchantCaughtUp
                                ? Icons.hourglass_disabled_outlined
                                : (isOverdue
                                    ? Icons.timer_off_outlined
                                    : Icons.timer_outlined),
                        size: 16.sp,
                        color: cdColor,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        isDone
                            ? '已处理完毕'
                            : isMerchantCaughtUp
                                ? '已回复，等待顾客确认'
                                : (isOverdue ? '处理时间已超时' : '剩余处理时间：'),
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: isStopped ? Colors.grey : cdColor,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      if (!isStopped && !isOverdue)
                        Text(
                          _formatCountdown(remaining),
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            color: cdColor,
                            fontFeatures: const [FontFeature.tabularFigures()],
                          ),
                        ),
                    ],
                  ),
                ),
                // 对话记录（按时间排序）
                Builder(builder: (_) {
                  // 构建统一时间线：初始投诉 + 商家回复 + 追诉，按时间排序
                  final createdTsVal =
                      (complaint['deadline_ts'] as num? ?? 0).toInt() - 30 * 60;
                  final List<Map<String, dynamic>> thread = [];

                  final evidenceImages =
                      (complaint['evidence_images'] as List?)?.cast<String>() ??
                          [];
                  // 初始投诉
                  if (description.isNotEmpty || evidenceImages.isNotEmpty) {
                    thread.add({
                      'type': 'complaint',
                      'label': '顾客投诉',
                      'text': description,
                      'time': createdTime,
                      'ts': createdTsVal,
                      'color': const Color(0xFF8D6E63),
                      'icon': Icons.person_outline,
                      'images': evidenceImages,
                    });
                  }

                  // 商家回复列表
                  final mrList =
                      (complaint['merchant_replies'] as List?)?.cast<Map>() ??
                          [];
                  if (mrList.isNotEmpty) {
                    for (final mr in mrList) {
                      thread.add({
                        'type': 'reply',
                        'label': '商家回复',
                        'text': (mr['text'] ?? '').toString(),
                        'time': (mr['created_time'] ?? '').toString(),
                        'ts': (mr['timestamp'] as num?)?.toInt() ??
                            (createdTsVal + 1),
                        'color': const Color(0xFF2E7D32),
                        'icon': Icons.store_outlined,
                      });
                    }
                  } else {
                    final reply =
                        (complaint['merchant_reply'] ?? '').toString();
                    if (reply.isNotEmpty) {
                      thread.add({
                        'type': 'reply',
                        'label': '商家回复',
                        'text': reply,
                        'time': '',
                        'ts': createdTsVal + 1,
                        'color': const Color(0xFF2E7D32),
                        'icon': Icons.store_outlined,
                      });
                    }
                  }

                  // 追诉列表
                  for (final fu in followUps) {
                    thread.add({
                      'type': 'followup',
                      'label': '顾客追诉',
                      'text': (fu['text'] ?? '').toString(),
                      'time': (fu['created_time'] ?? '').toString(),
                      'ts': (fu['timestamp'] as num?)?.toInt() ??
                          (createdTsVal + 2),
                      'color': const Color(0xFFF57C00),
                      'icon': Icons.reply_outlined,
                    });
                  }

                  // 按时间排序
                  thread.sort(
                      (a, b) => (a['ts'] as int).compareTo(b['ts'] as int));

                  if (thread.isEmpty) return const SizedBox.shrink();
                  return Column(
                    children: thread.map<Widget>((item) {
                      final itemColor = item['color'] as Color;
                      final itemIcon = item['icon'] as IconData;
                      final itemLabel = item['label'] as String;
                      final itemText = item['text'] as String;
                      final itemTime = item['time'] as String;
                      return Container(
                        margin: EdgeInsets.only(top: 10.h),
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                        decoration: BoxDecoration(
                          color: itemColor.withOpacity(0.06),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: itemColor.withOpacity(0.2)),
                        ),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Icon(itemIcon, size: 14.sp, color: itemColor),
                            SizedBox(width: 6.w),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Text(itemLabel,
                                          style: TextStyle(
                                              fontSize: 11.sp,
                                              color: itemColor,
                                              fontWeight: FontWeight.w600)),
                                      if (itemTime.isNotEmpty) ...[
                                        SizedBox(width: 6.w),
                                        Text(itemTime,
                                            style: TextStyle(
                                                fontSize: 10.sp,
                                                color: Colors.grey[400]))
                                      ],
                                    ],
                                  ),
                                  SizedBox(height: 3.h),
                                  if (itemText.isNotEmpty)
                                    Text(itemText,
                                        style: TextStyle(
                                            fontSize: 13.sp,
                                            color: Colors.black87,
                                            height: 1.4)),
                                  if ((item['images'] as List?)?.isNotEmpty ==
                                      true) ...[
                                    SizedBox(height: 8.h),
                                    Wrap(
                                      spacing: 6.w,
                                      runSpacing: 6.h,
                                      children: ((item['images'] as List)
                                              .cast<String>())
                                          .map((url) => GestureDetector(
                                                onTap: () =>
                                                    _showImageFullscreen(
                                                        context, url),
                                                child: ClipRRect(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          6.r),
                                                  child: Image.network(
                                                    url,
                                                    width: 72.w,
                                                    height: 72.w,
                                                    fit: BoxFit.cover,
                                                    errorBuilder:
                                                        (_, __, ___) =>
                                                            Container(
                                                      width: 72.w,
                                                      height: 72.w,
                                                      color: Colors.grey[200],
                                                      child: Icon(
                                                          Icons
                                                              .broken_image_outlined,
                                                          color: Colors.grey,
                                                          size: 24.sp),
                                                    ),
                                                  ),
                                                ),
                                              ))
                                          .toList(),
                                    ),
                                  ],
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                }),
              ],
            ),
          ),

          // ── 操作按钮 ──
          if (status == 'pending' ||
              (status == 'processing' && !isMerchantCaughtUp))
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 14.h),
              child: _actionButton(
                label: status == 'pending' ? '回复并标记已处理' : '回复追诉',
                color: const Color(0xFFFF6B35),
                icon: Icons.reply_rounded,
                onTap: () => _showReplyDialog(
                  reportId,
                  (complaint['merchant_reply'] ?? '').toString(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  void _showImageFullscreen(BuildContext ctx, String url) {
    Navigator.push(
      ctx,
      MaterialPageRoute(
        builder: (_) => Scaffold(
          backgroundColor: Colors.black,
          appBar: AppBar(
            backgroundColor: Colors.black,
            iconTheme: const IconThemeData(color: Colors.white),
          ),
          body: Center(
            child: InteractiveViewer(
              child: Image.network(
                url,
                fit: BoxFit.contain,
                errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.grey,
                  size: 64,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _actionButton({
    required String label,
    required Color color,
    required IconData icon,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 10.h),
        decoration: BoxDecoration(
          color: color.withOpacity(0.08),
          borderRadius: BorderRadius.circular(10),
          border: Border.all(color: color.withOpacity(0.3), width: 1),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(icon, size: 16.sp, color: color),
            SizedBox(width: 6.w),
            Text(
              label,
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w600,
                color: color,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

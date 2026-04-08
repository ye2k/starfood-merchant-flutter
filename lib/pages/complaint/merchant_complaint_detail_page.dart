import 'dart:async';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';

class MerchantComplaintDetailPage extends StatefulWidget {
  final Map<String, dynamic> complaint;
  final void Function(Map<String, dynamic> updated)? onComplaintUpdated;

  const MerchantComplaintDetailPage({
    super.key,
    required this.complaint,
    this.onComplaintUpdated,
  });

  @override
  State<MerchantComplaintDetailPage> createState() =>
      _MerchantComplaintDetailPageState();
}

class _MerchantComplaintDetailPageState
    extends State<MerchantComplaintDetailPage> {
  final ApiService _apiService = ApiService();
  late Map<String, dynamic> _complaint;
  Timer? _countdownTimer;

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
    _complaint = Map<String, dynamic>.from(widget.complaint);
    _countdownTimer = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _countdownTimer?.cancel();
    super.dispose();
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

  void _showSnack(String msg, {Color color = const Color(0xFF2E7D32)}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(msg),
      behavior: SnackBarBehavior.floating,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      backgroundColor: color,
      duration: const Duration(seconds: 2),
    ));
  }

  Future<void> _replyComplaint(int reportId, String replyText,
      {List<String> images = const [], bool markResolved = false}) async {
    try {
      final response = await _apiService.post(ApiConfig.replyComplaint, data: {
        'report_id': reportId,
        'reply': replyText,
        'images': images,
        'mark_resolved': markResolved,
      });
      if (response.data['status'] == 'success') {
        setState(() {
          if (replyText.isNotEmpty) {
            _complaint['merchant_reply'] = replyText;
          }
          final now = DateTime.now();
          final nowStr =
              '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')} ${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}:${now.second.toString().padLeft(2, '0')}';
          final List replies =
              List.from((_complaint['merchant_replies'] as List?) ?? []);
          replies.add({
            'text': replyText,
            'images': images,
            'timestamp': now.millisecondsSinceEpoch ~/ 1000,
            'created_time': nowStr,
          });
          _complaint['merchant_replies'] = replies;
          if (markResolved) {
            _complaint['status'] = 'resolved';
            _complaint['status_display'] = '已解决';
          } else if (_complaint['status'] == 'pending') {
            _complaint['status'] = 'processing';
            _complaint['status_display'] = '处理中';
          }
        });
        widget.onComplaintUpdated?.call(_complaint);
        _showSnack(markResolved ? '回复已发送，已标记为已解决 ✓' : '回复已发送 ✓');
      } else {
        _showSnack('发送失败，请重试', color: Colors.red);
      }
    } catch (e) {
      _showSnack('发送失败，请重试', color: Colors.red);
    }
  }

  Future<void> _pickImageForSheet(
      StateSetter setSheetState, List<XFile> images) async {
    final source = await showDialog<ImageSource>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('选择图片来源',
            style: TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600)),
        contentPadding: EdgeInsets.symmetric(vertical: 8.h),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.photo_library_outlined,
                  color: Color(0xFFFF6B35)),
              title: Text('从相册选择', style: TextStyle(fontSize: 14.sp)),
              onTap: () => Navigator.pop(ctx, ImageSource.gallery),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt_outlined,
                  color: Color(0xFFFF6B35)),
              title: Text('拍照', style: TextStyle(fontSize: 14.sp)),
              onTap: () => Navigator.pop(ctx, ImageSource.camera),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;
    try {
      final file = await ImagePicker()
          .pickImage(source: source, imageQuality: 80, maxWidth: 1280);
      if (file != null) setSheetState(() => images.add(file));
    } catch (_) {}
  }

  void _showReplySheet(int reportId, {required bool isPending}) {
    final controller = TextEditingController();
    final List<XFile> pickedImages = [];
    bool isSubmitting = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setSheetState) {
          final kb = MediaQuery.of(ctx).viewInsets.bottom;
          return Container(
            height: MediaQuery.of(ctx).size.height * 0.75,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
            ),
            child: Column(
              children: [
                Center(
                  child: Container(
                    margin: EdgeInsets.only(top: 12.h, bottom: 6.h),
                    width: 38.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35).withOpacity(0.1),
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.reply_rounded,
                            color: const Color(0xFFFF6B35), size: 18.sp),
                      ),
                      SizedBox(width: 10.w),
                      Text(
                        isPending ? '回复并标记已处理' : '回复追诉',
                        style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w700,
                            color: Colors.black87),
                      ),
                      const Spacer(),
                      GestureDetector(
                        onTap:
                            isSubmitting ? null : () => Navigator.of(ctx).pop(),
                        child: Icon(Icons.close_rounded,
                            size: 20.sp, color: Colors.grey[400]),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: Colors.grey[100]),
                Expanded(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(16.w, 14.h, 16.w, kb + 14.h),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            color: const Color(0xFFF8F9FA),
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: TextField(
                            controller: controller,
                            maxLines: 5,
                            maxLength: 300,
                            decoration: InputDecoration(
                              hintText: '输入给顾客的回复，如整改措施、致歉说明等…',
                              hintStyle: TextStyle(
                                  fontSize: 13.sp, color: Colors.grey[400]),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.all(12.w),
                              counterStyle: TextStyle(
                                  fontSize: 11.sp, color: Colors.grey[400]),
                            ),
                            style: TextStyle(fontSize: 14.sp, height: 1.5),
                          ),
                        ),
                        SizedBox(height: 14.h),
                        Text('附加图片（可选，最多4张）',
                            style: TextStyle(
                                fontSize: 13.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.black54)),
                        SizedBox(height: 8.h),
                        Wrap(
                          spacing: 8.w,
                          runSpacing: 8.h,
                          children: [
                            ...pickedImages.asMap().entries.map((entry) {
                              return Stack(children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8.r),
                                  child: Image.file(File(entry.value.path),
                                      width: 76.w,
                                      height: 76.w,
                                      fit: BoxFit.cover),
                                ),
                                Positioned(
                                  top: 2,
                                  right: 2,
                                  child: GestureDetector(
                                    onTap: () => setSheetState(
                                        () => pickedImages.removeAt(entry.key)),
                                    child: Container(
                                      padding: const EdgeInsets.all(2),
                                      decoration: const BoxDecoration(
                                          color: Colors.black54,
                                          shape: BoxShape.circle),
                                      child: Icon(Icons.close,
                                          color: Colors.white, size: 12.sp),
                                    ),
                                  ),
                                ),
                              ]);
                            }).toList(),
                            if (pickedImages.length < 4)
                              GestureDetector(
                                onTap: () async => await _pickImageForSheet(
                                    setSheetState, pickedImages),
                                child: Container(
                                  width: 76.w,
                                  height: 76.w,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF0F0F0),
                                    borderRadius: BorderRadius.circular(8.r),
                                    border:
                                        Border.all(color: Colors.grey[300]!),
                                  ),
                                  child: Icon(
                                      Icons.add_photo_alternate_outlined,
                                      size: 28.sp,
                                      color: Colors.grey[400]),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(
                      16.w, 6.h, 16.w, kb > 0 ? kb + 8.h : 20.h),
                  child: SizedBox(
                    width: double.infinity,
                    height: 46.h,
                    child: ElevatedButton(
                      onPressed: isSubmitting
                          ? null
                          : () async {
                              final text = controller.text.trim();
                              if (text.isEmpty && pickedImages.isEmpty) {
                                _showSnack('请填写回复内容或添加图片',
                                    color: Colors.orange);
                                return;
                              }
                              setSheetState(() => isSubmitting = true);
                              final List<String> imageUrls = [];
                              for (final img in pickedImages) {
                                try {
                                  final bytes = await img.readAsBytes();
                                  final filename = img.name.isNotEmpty
                                      ? img.name
                                      : 'image_${DateTime.now().millisecondsSinceEpoch}.jpg';
                                  final res = await _apiService.uploadFileBytes(
                                      ApiConfig.uploadFile, bytes, filename);
                                  final data = res.data['data'];
                                  final url = (data != null
                                          ? (data['url'] ?? '')
                                          : (res.data['url'] ??
                                              res.data['file_url'] ??
                                              ''))
                                      .toString();
                                  if (url.isNotEmpty) imageUrls.add(url);
                                } catch (_) {}
                              }
                              if (!ctx.mounted) return;
                              Navigator.of(ctx).pop();
                              await _replyComplaint(reportId, text,
                                  images: imageUrls, markResolved: false);
                            },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r)),
                        elevation: 0,
                        disabledBackgroundColor:
                            const Color(0xFFFF6B35).withOpacity(0.5),
                      ),
                      child: isSubmitting
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  color: Colors.white, strokeWidth: 2))
                          : Text(isPending ? '发送并标记已处理' : '发送回复',
                              style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w600)),
                    ),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  void _showImageFullscreen(String url) {
    Navigator.push(
        context,
        MaterialPageRoute(
            builder: (_) => Scaffold(
                  backgroundColor: Colors.black,
                  appBar: AppBar(
                      backgroundColor: Colors.black,
                      iconTheme: const IconThemeData(color: Colors.white)),
                  body: Center(
                    child: InteractiveViewer(
                      child: Image.network(url,
                          fit: BoxFit.contain,
                          errorBuilder: (_, __, ___) => const Icon(
                              Icons.broken_image_outlined,
                              color: Colors.grey,
                              size: 64)),
                    ),
                  ),
                )));
  }

  Future<void> _callCustomer(String phone) async {
    if (phone.isEmpty) return;
    final uri = Uri(scheme: 'tel', path: phone);
    if (await canLaunchUrl(uri)) await launchUrl(uri);
  }

  @override
  Widget build(BuildContext context) {
    final reportId = _complaint['report_id'] as int? ?? 0;
    final reasonDisplay = (_complaint['reason_display'] ?? '未知').toString();
    final reason = (_complaint['reason'] ?? 'other').toString();
    final description = (_complaint['description'] ?? '').toString();
    final status = (_complaint['status'] ?? 'pending').toString();
    final deadlineTs = (_complaint['deadline_ts'] ?? 0) as num;
    final createdTime = (_complaint['created_time'] ?? '').toString();
    final followUps = (_complaint['follow_ups'] as List?)?.cast<Map>() ?? [];
    final merchantRepliesCount =
        ((_complaint['merchant_replies'] as List?) ?? []).length;
    final followUpCount = (_complaint['follow_up_count'] as int?) ?? 0;
    final userPhone = (_complaint['user_phone'] ?? '').toString();
    final userPhoneMasked = (_complaint['user_phone_masked'] ?? '').toString();
    final userName = (_complaint['user_name'] ?? '匿名用户').toString();
    final evidenceImages =
        (_complaint['evidence_images'] as List?)?.cast<String>() ?? [];

    final isMerchantCaughtUp =
        status == 'processing' && merchantRepliesCount > followUpCount;
    final isPlatformIntervene = status == 'platform_intervene';
    final reasonColor = _reasonColors[reason] ?? const Color(0xFF8D6E63);
    final statusColor = _statusColors[status] ?? Colors.grey;
    final statusLabel = _statusLabels[status] ?? status;
    final remaining = _remainingSeconds(deadlineTs.toInt());
    final isOverdue = remaining <= 0;
    final isDone =
        status == 'resolved' || status == 'rejected' || status == 'punished';
    final isStopped = isDone || isMerchantCaughtUp || isPlatformIntervene;
    final cdColor = isStopped ? Colors.grey : _countdownColor(remaining);
    final isUrgent = !isStopped && remaining <= 600 && remaining > 0;

    // Build timeline items
    final int baseFallbackTs = (deadlineTs as num? ?? 0).toInt() - 30 * 60;
    final Map<String, dynamic>? complaintItem =
        (description.isNotEmpty || evidenceImages.isNotEmpty)
            ? {
                'label': '顾客投诉',
                'text': description,
                'time': createdTime,
                'color': const Color(0xFF8D6E63),
                'icon': Icons.person_outline,
                'images': evidenceImages,
              }
            : null;
    final List<Map<String, dynamic>> thread = [];
    final mrList = (_complaint['merchant_replies'] as List?)?.cast<Map>() ?? [];
    if (mrList.isNotEmpty) {
      for (final mr in mrList) {
        thread.add({
          'label': '商家回复',
          'text': (mr['text'] ?? '').toString(),
          'time': (mr['created_time'] ?? '').toString(),
          'ts': (mr['timestamp'] as num?)?.toInt() ?? (baseFallbackTs + 1),
          'color': const Color(0xFF2E7D32),
          'icon': Icons.store_outlined,
          'images': (mr['images'] as List?)?.cast<String>() ?? [],
        });
      }
    } else {
      final reply = (_complaint['merchant_reply'] ?? '').toString();
      if (reply.isNotEmpty) {
        thread.add({
          'label': '商家回复',
          'text': reply,
          'time': '',
          'ts': baseFallbackTs + 1,
          'color': const Color(0xFF2E7D32),
          'icon': Icons.store_outlined,
          'images': <String>[],
        });
      }
    }
    for (final fu in followUps) {
      thread.add({
        'label': '顾客追诉',
        'text': (fu['text'] ?? '').toString(),
        'time': (fu['created_time'] ?? '').toString(),
        'ts': (fu['timestamp'] as num?)?.toInt() ?? (baseFallbackTs + 2),
        'color': const Color(0xFFF57C00),
        'icon': Icons.reply_outlined,
        'images': (fu['images'] as List?)?.cast<String>() ?? [],
      });
    }
    thread.sort((a, b) => (a['ts'] as int).compareTo(b['ts'] as int));
    final allItems = [
      if (complaintItem != null) complaintItem,
      ...thread,
    ];

    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new,
              color: Colors.black87, size: 20.sp),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Row(
          children: [
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: reasonColor,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(reasonDisplay,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: 13.sp,
                      fontWeight: FontWeight.w600)),
            ),
            SizedBox(width: 8.w),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: statusColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(20),
                border:
                    Border.all(color: statusColor.withOpacity(0.4), width: 1),
              ),
              child: Text(statusLabel,
                  style: TextStyle(
                      color: statusColor,
                      fontSize: 12.sp,
                      fontWeight: FontWeight.w600)),
            ),
            if (isUrgent) ...[
              SizedBox(width: 6.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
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
                    Text('即将超时',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 11.sp,
                            fontWeight: FontWeight.bold)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      body: ListView(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
        children: [
          // ── 基本信息卡 ──
          _infoCard(
            userName: userName,
            userPhone: userPhone,
            userPhoneMasked: userPhoneMasked,
            createdTime: createdTime,
          ),
          SizedBox(height: 12.h),

          // ── 处理状态/倒计时卡 ──
          _statusCard(
            isDone: isDone,
            isStopped: isStopped,
            isPlatformIntervene: isPlatformIntervene,
            isMerchantCaughtUp: isMerchantCaughtUp,
            isOverdue: isOverdue,
            cdColor: cdColor,
            remaining: remaining,
          ),
          SizedBox(height: 12.h),

          // ── 关联订单卡 ──
          Builder(builder: (context) {
            final rawOrderInfo = _complaint['order_info'];
            if (rawOrderInfo == null) return const SizedBox.shrink();
            final orderInfo = rawOrderInfo is Map
                ? Map<String, dynamic>.from(rawOrderInfo)
                : null;
            if (orderInfo == null) return const SizedBox.shrink();
            final oStatus = orderInfo['status_display']?.toString() ?? '';
            final oAmount =
                (orderInfo['final_amount'] as num?)?.toDouble() ?? 0.0;
            final oCreated = orderInfo['created_at']?.toString() ?? '';
            final oDishes = (orderInfo['dishes'] as List?)?.cast<Map>() ?? [];
            return Column(children: [
              SizedBox(height: 12.h),
              Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                        color: Colors.grey.withOpacity(0.08),
                        blurRadius: 10,
                        offset: const Offset(0, 3))
                  ],
                ),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Icon(Icons.receipt_long_outlined,
                          size: 15.sp, color: const Color(0xFFFF6B35)),
                      SizedBox(width: 6.w),
                      Text('关联订单',
                          style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.w700,
                              color: Colors.black87)),
                      const Spacer(),
                      if (oStatus.isNotEmpty)
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 3.h),
                          decoration: BoxDecoration(
                              color: const Color(0xFF1565C0).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10)),
                          child: Text(oStatus,
                              style: TextStyle(
                                  fontSize: 11.sp,
                                  color: const Color(0xFF1565C0))),
                        ),
                    ]),
                    SizedBox(height: 10.h),
                    if (oDishes.isNotEmpty)
                      ...oDishes.map((d) => Padding(
                            padding: EdgeInsets.only(bottom: 4.h),
                            child: Row(children: [
                              Text('· ${d['dish_name'] ?? ''}',
                                  style: TextStyle(
                                      fontSize: 13.sp, color: Colors.black87)),
                              SizedBox(width: 6.w),
                              Text('x${d['quantity'] ?? 1}',
                                  style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey[500])),
                              const Spacer(),
                              Text(
                                  '¥${((d['unit_price'] as num?) ?? 0).toStringAsFixed(2)}',
                                  style: TextStyle(
                                      fontSize: 12.sp,
                                      color: Colors.grey[600])),
                            ]),
                          )),
                    Divider(height: 14.h, color: Colors.grey[100]),
                    Row(children: [
                      if (oCreated.isNotEmpty) ...[
                        Icon(Icons.access_time,
                            size: 12.sp, color: Colors.grey[400]),
                        SizedBox(width: 4.w),
                        Text(oCreated,
                            style: TextStyle(
                                fontSize: 12.sp, color: Colors.grey[500]))
                      ],
                      const Spacer(),
                      Text('实付：',
                          style: TextStyle(
                              fontSize: 12.sp, color: Colors.grey[500])),
                      Text('¥${oAmount.toStringAsFixed(2)}',
                          style: TextStyle(
                              fontSize: 14.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFF6B35))),
                    ]),
                  ],
                ),
              ),
            ]);
          }),
          SizedBox(height: 12.h),

          // ── 对话时间线卡 ──
          if (allItems.isNotEmpty)
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(14),
                boxShadow: [
                  BoxShadow(
                      color: Colors.grey.withOpacity(0.08),
                      blurRadius: 10,
                      offset: const Offset(0, 3)),
                ],
              ),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('投诉详情',
                      style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w700,
                          color: Colors.black87)),
                  SizedBox(height: 10.h),
                  ...allItems.map<Widget>((item) {
                    final itemColor = item['color'] as Color;
                    final itemIcon = item['icon'] as IconData;
                    final itemLabel = item['label'] as String;
                    final itemText = item['text'] as String;
                    final itemTime = item['time'] as String;
                    final itemImages =
                        (item['images'] as List?)?.cast<String>() ?? [];
                    return Container(
                      margin: EdgeInsets.only(top: 10.h),
                      padding: EdgeInsets.symmetric(
                          horizontal: 12.w, vertical: 10.h),
                      decoration: BoxDecoration(
                        color: itemColor.withOpacity(0.06),
                        borderRadius: BorderRadius.circular(10),
                        border: Border.all(color: itemColor.withOpacity(0.2)),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(itemIcon, size: 15.sp, color: itemColor),
                          SizedBox(width: 8.w),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(children: [
                                  Text(itemLabel,
                                      style: TextStyle(
                                          fontSize: 12.sp,
                                          color: itemColor,
                                          fontWeight: FontWeight.w600)),
                                  if (itemTime.isNotEmpty) ...[
                                    SizedBox(width: 6.w),
                                    Text(itemTime,
                                        style: TextStyle(
                                            fontSize: 10.sp,
                                            color: Colors.grey[400])),
                                  ],
                                ]),
                                if (itemText.isNotEmpty) ...[
                                  SizedBox(height: 4.h),
                                  Text(itemText,
                                      style: TextStyle(
                                          fontSize: 13.sp,
                                          color: Colors.black87,
                                          height: 1.45)),
                                ],
                                if (itemImages.isNotEmpty) ...[
                                  SizedBox(height: 8.h),
                                  Wrap(
                                    spacing: 6.w,
                                    runSpacing: 6.h,
                                    children: itemImages
                                        .map((url) => GestureDetector(
                                              onTap: () =>
                                                  _showImageFullscreen(url),
                                              child: ClipRRect(
                                                borderRadius:
                                                    BorderRadius.circular(6.r),
                                                child: Image.network(
                                                  url,
                                                  width: 72.w,
                                                  height: 72.w,
                                                  fit: BoxFit.cover,
                                                  errorBuilder: (_, __, ___) =>
                                                      Container(
                                                    width: 72.w,
                                                    height: 72.w,
                                                    color: Colors.grey[200],
                                                    child: const Icon(
                                                        Icons
                                                            .broken_image_outlined,
                                                        color: Colors.grey),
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
                ],
              ),
            ),
          SizedBox(height: 12.h),

          // ── 底部操作区 ──
          if (status == 'punished')
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: const Color(0xFFE53935).withOpacity(0.08),
                borderRadius: BorderRadius.circular(12),
                border:
                    Border.all(color: const Color(0xFFE53935).withOpacity(0.3)),
              ),
              child: Row(children: [
                const Icon(Icons.gavel_rounded,
                    size: 18, color: Color(0xFFE53935)),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text('顾客不满意，平台已对该投诉进行处理',
                      style: TextStyle(
                          fontSize: 13.sp,
                          color: const Color(0xFFE53935),
                          fontWeight: FontWeight.w500)),
                ),
              ]),
            )
          else if (isPlatformIntervene)
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              decoration: BoxDecoration(
                color: const Color(0xFF1565C0).withOpacity(0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                    color: const Color(0xFF1565C0).withOpacity(0.25)),
              ),
              child: Row(children: [
                const Icon(Icons.support_agent_outlined,
                    size: 18, color: Color(0xFF1565C0)),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text('顾客不满意已上报平台，等待平台处理结果',
                      style: TextStyle(
                          fontSize: 13.sp,
                          color: const Color(0xFF1565C0),
                          fontWeight: FontWeight.w500)),
                ),
              ]),
            )
          else if (status == 'pending' ||
              (status == 'processing' && !isMerchantCaughtUp))
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton.icon(
                onPressed: () =>
                    _showReplySheet(reportId, isPending: status == 'pending'),
                icon: Icon(Icons.reply_rounded, size: 18.sp),
                label: Text(
                  status == 'pending' ? '回复并标记已处理' : '回复追诉',
                  style:
                      TextStyle(fontSize: 15.sp, fontWeight: FontWeight.w600),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r)),
                  elevation: 0,
                ),
              ),
            ),
          SizedBox(height: 24.h),
        ],
      ),
    );
  }

  Widget _infoCard({
    required String userName,
    required String userPhone,
    required String userPhoneMasked,
    required String createdTime,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        boxShadow: [
          BoxShadow(
              color: Colors.grey.withOpacity(0.08),
              blurRadius: 10,
              offset: const Offset(0, 3)),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(children: [
            Icon(Icons.person_outline, size: 14.sp, color: Colors.grey[400]),
            SizedBox(width: 5.w),
            Text(userName,
                style: TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
            if (userPhoneMasked.isNotEmpty) ...[
              SizedBox(width: 12.w),
              Icon(Icons.phone_outlined, size: 14.sp, color: Colors.grey[400]),
              SizedBox(width: 5.w),
              GestureDetector(
                onTap: () => _callCustomer(userPhone),
                child: Text(userPhoneMasked,
                    style: TextStyle(
                        fontSize: 13.sp,
                        color: const Color(0xFF1976D2),
                        decoration: TextDecoration.underline)),
              ),
            ],
          ]),
          SizedBox(height: 6.h),
          Row(children: [
            Icon(Icons.access_time, size: 13.sp, color: Colors.grey[400]),
            SizedBox(width: 5.w),
            Text(createdTime,
                style: TextStyle(fontSize: 12.sp, color: Colors.grey[500])),
          ]),
        ],
      ),
    );
  }

  Widget _statusCard({
    required bool isDone,
    required bool isStopped,
    required bool isPlatformIntervene,
    required bool isMerchantCaughtUp,
    required bool isOverdue,
    required Color cdColor,
    required int remaining,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: isStopped
            ? Colors.grey.withOpacity(0.06)
            : cdColor.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: isStopped
                ? Colors.grey.withOpacity(0.2)
                : cdColor.withOpacity(0.3)),
      ),
      child: Row(children: [
        Icon(
          isDone
              ? Icons.check_circle_outline
              : isMerchantCaughtUp
                  ? Icons.hourglass_disabled_outlined
                  : (isOverdue
                      ? Icons.timer_off_outlined
                      : Icons.timer_outlined),
          size: 18.sp,
          color: cdColor,
        ),
        SizedBox(width: 8.w),
        Text(
          isDone
              ? '已处理完毕'
              : isPlatformIntervene
                  ? '顾客不满意，已上报平台'
                  : isMerchantCaughtUp
                      ? '已回复，等待顾客确认'
                      : (isOverdue ? '处理时间已超时' : '剩余处理时间：'),
          style: TextStyle(
              fontSize: 13.sp,
              color: isStopped ? Colors.grey : cdColor,
              fontWeight: FontWeight.w500),
        ),
        if (!isStopped && !isOverdue)
          Text(
            _formatCountdown(remaining),
            style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: cdColor,
                fontFeatures: const [FontFeature.tabularFigures()]),
          ),
      ]),
    );
  }
}

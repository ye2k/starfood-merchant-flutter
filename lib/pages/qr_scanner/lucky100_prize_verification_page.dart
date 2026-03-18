import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:dio/dio.dart';
import 'package:intl/intl.dart';
import '../../services/api_service.dart';

/// 商家端 - 幸运的100奖品核销页
class Lucky100PrizeVerificationPage extends StatefulWidget {
  final String verificationCode;

  const Lucky100PrizeVerificationPage({
    Key? key,
    required this.verificationCode,
  }) : super(key: key);

  @override
  State<Lucky100PrizeVerificationPage> createState() =>
      _Lucky100PrizeVerificationPageState();
}

class _Lucky100PrizeVerificationPageState
    extends State<Lucky100PrizeVerificationPage> {
  static const Color _primary = Color(0xFFE8A000);
  static const Color _orange = Color(0xFFFF6B35);

  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  bool _isConfirming = false;
  Map<String, dynamic>? _prizeData;
  String? _errorMsg;

  @override
  void initState() {
    super.initState();
    _fetchPrizeInfo();
  }

  Future<void> _fetchPrizeInfo() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final response = await _apiService.post(
        '/merchant/lucky100/verify-prize/',
        data: {
          'verification_code': widget.verificationCode,
          'confirm': false,
        },
      );
      if (response.statusCode == 200 && response.data['code'] == 200) {
        setState(() {
          _prizeData = Map<String, dynamic>.from(response.data['data']);
          _isLoading = false;
        });
      } else {
        setState(() {
          _errorMsg = response.data['message'] ?? '查询失败';
          _isLoading = false;
        });
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? '网络错误，请重试';
      setState(() {
        _errorMsg = msg;
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _errorMsg = '查询失败，请重试';
        _isLoading = false;
      });
    }
  }

  Future<void> _confirmVerify() async {
    setState(() => _isConfirming = true);
    try {
      final response = await _apiService.post(
        '/merchant/lucky100/verify-prize/',
        data: {
          'verification_code': widget.verificationCode,
          'confirm': true,
        },
      );
      if (response.statusCode == 200 && response.data['code'] == 200) {
        setState(() {
          _prizeData = Map<String, dynamic>.from(response.data['data']);
          _isConfirming = false;
        });
        _showSuccessDialog();
      } else {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '核销失败',
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
        setState(() => _isConfirming = false);
      }
    } on DioException catch (e) {
      final serverMsg = e.response?.data?['message'];
      Fluttertoast.showToast(
        msg: serverMsg ?? '核销失败，请重试',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      setState(() => _isConfirming = false);
    } catch (e) {
      Fluttertoast.showToast(
        msg: '核销失败，请重试',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
      setState(() => _isConfirming = false);
    }
  }

  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (_) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 64.sp),
            SizedBox(height: 12.h),
            Text(
              '核销成功！',
              style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.green),
            ),
            SizedBox(height: 8.h),
            Text(
              '${_prizeData?['username'] ?? '用户'} 的奖品已完成核销',
              style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            if ((_prizeData?['order_id'] ?? '').toString().isNotEmpty) ...[
              SizedBox(height: 10.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                decoration: BoxDecoration(
                  color: Colors.green.shade50,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Text(
                  '订单号：${_prizeData!['order_id']}',
                  style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.green.shade700,
                      fontFamily: 'monospace'),
                ),
              ),
            ],
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context); // close dialog
                Navigator.pop(context); // back to scanner
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: _orange,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10.r)),
              ),
              child: Text('完成', style: TextStyle(fontSize: 16.sp)),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTs(int? ts) {
    if (ts == null) return '-';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    return DateFormat('yyyy-MM-dd HH:mm').format(dt);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('奖品核销'),
        backgroundColor: _orange,
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      backgroundColor: const Color(0xFFF5F5F5),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
      );
    }

    if (_errorMsg != null) {
      return Center(
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, color: Colors.red, size: 56.sp),
              SizedBox(height: 16.h),
              Text(
                _errorMsg!,
                style: TextStyle(fontSize: 16.sp, color: Colors.red[700]),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),
              ElevatedButton(
                onPressed: () => Navigator.pop(context),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orange,
                  foregroundColor: Colors.white,
                  padding:
                      EdgeInsets.symmetric(horizontal: 32.w, vertical: 12.h),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r)),
                ),
                child: Text('返回重试', style: TextStyle(fontSize: 16.sp)),
              ),
            ],
          ),
        ),
      );
    }

    final data = _prizeData!;
    final isVerified = data['is_verified'] == true;
    final isExpired = data['is_expired'] == true;
    final pkg = data['prize_package'] as Map<String, dynamic>?;
    final dishes = data['dishes'] as List? ?? [];
    final expireTs = data['verification_expire_time'] as int?;
    final verifiedTs = data['verified_time'] as int?;

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Column(
        children: [
          // ── 状态横幅 ──────────────────────────────────────────
          _StatusBanner(
              isVerified: isVerified,
              isExpired: isExpired,
              username: data['username']?.toString() ?? ''),

          SizedBox(height: 16.h),

          // ── 奖品套餐信息 ───────────────────────────────────────
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionHeader(
                    icon: Icons.card_giftcard, title: '奖品套餐', color: _primary),
                SizedBox(height: 12.h),
                Text(
                  pkg?['name'] ?? '未知套餐',
                  style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFF1A1A1A)),
                ),
                if ((pkg?['description'] ?? '').toString().isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(pkg!['description'].toString(),
                      style:
                          TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
                ],
                if (dishes.isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  const Divider(height: 1),
                  SizedBox(height: 12.h),
                  Text('包含菜品',
                      style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.grey[700])),
                  SizedBox(height: 8.h),
                  ...dishes.map((d) {
                    final dish = d as Map;
                    return Padding(
                      padding: EdgeInsets.only(bottom: 8.h),
                      child: Row(
                        children: [
                          Container(
                            width: 6,
                            height: 6,
                            decoration: const BoxDecoration(
                              color: Color(0xFFE8A000),
                              shape: BoxShape.circle,
                            ),
                          ),
                          SizedBox(width: 10.w),
                          Expanded(
                            child: Text(
                              dish['name']?.toString() ?? '',
                              style: TextStyle(
                                  fontSize: 14.sp,
                                  color: const Color(0xFF333333)),
                            ),
                          ),
                          Text(
                            'x${dish['quantity'] ?? 1}',
                            style: TextStyle(
                                fontSize: 13.sp, color: Colors.grey[600]),
                          ),
                        ],
                      ),
                    );
                  }),
                ],
              ],
            ),
          ),

          SizedBox(height: 12.h),

          // ── 核销信息 ───────────────────────────────────────────
          _Card(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _SectionHeader(
                    icon: Icons.info_outline, title: '核销信息', color: _orange),
                SizedBox(height: 12.h),
                _InfoRow(label: '核销码', value: widget.verificationCode),
                _InfoRow(
                    label: '有效期',
                    value: _formatTs(expireTs),
                    valueColor: isExpired ? Colors.red : null),
                if (isVerified && verifiedTs != null)
                  _InfoRow(
                      label: '核销时间',
                      value: _formatTs(verifiedTs),
                      valueColor: Colors.green),
                _InfoRow(
                    label: '餐厅',
                    value: data['restaurant_name']?.toString() ?? '-'),
                _InfoRow(
                    label: '用户', value: data['username']?.toString() ?? '-'),
              ],
            ),
          ),

          SizedBox(height: 24.h),

          // ── 核销按钮 ───────────────────────────────────────────
          if (!isVerified && !isExpired)
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _isConfirming ? null : _showConfirmDialog,
                icon: _isConfirming
                    ? SizedBox(
                        width: 18.sp,
                        height: 18.sp,
                        child: const CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white),
                      )
                    : Icon(Icons.check_circle_outline, size: 20.sp),
                label: Text(
                  _isConfirming ? '正在核销...' : '确认核销',
                  style:
                      TextStyle(fontSize: 17.sp, fontWeight: FontWeight.bold),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: _orange,
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r)),
                ),
              ),
            )
          else
            SizedBox(
              width: double.infinity,
              child: OutlinedButton(
                onPressed: () => Navigator.pop(context),
                style: OutlinedButton.styleFrom(
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  side: const BorderSide(color: Color(0xFFFF6B35)),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r)),
                ),
                child: Text(
                  '返回',
                  style: TextStyle(
                      fontSize: 16.sp,
                      color: _orange,
                      fontWeight: FontWeight.w600),
                ),
              ),
            ),

          SizedBox(height: 16.h),
        ],
      ),
    );
  }

  void _showConfirmDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        title: Text('确认核销',
            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
        content: Text(
          '确定要核销该奖品吗？核销后用户将无法再次使用此奖品。',
          style: TextStyle(fontSize: 14.sp, color: Colors.grey[700]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text('取消',
                style: TextStyle(fontSize: 15.sp, color: Colors.grey)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _confirmVerify();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: _orange,
              foregroundColor: Colors.white,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r)),
            ),
            child: Text('确认核销', style: TextStyle(fontSize: 15.sp)),
          ),
        ],
      ),
    );
  }
}

// ── 辅助组件 ──────────────────────────────────────────────────────────────────

class _StatusBanner extends StatelessWidget {
  final bool isVerified;
  final bool isExpired;
  final String username;

  const _StatusBanner(
      {required this.isVerified,
      required this.isExpired,
      required this.username});

  @override
  Widget build(BuildContext context) {
    Color bg;
    Color fg;
    IconData icon;
    String title;
    String subtitle;

    if (isVerified) {
      bg = Colors.green.shade50;
      fg = Colors.green.shade700;
      icon = Icons.check_circle;
      title = '已核销';
      subtitle = '该奖品已完成核销';
    } else if (isExpired) {
      bg = Colors.red.shade50;
      fg = Colors.red.shade700;
      icon = Icons.cancel;
      title = '已过期';
      subtitle = '该奖品已过有效期，无法核销';
    } else {
      bg = const Color(0xFFFFF3E0);
      fg = const Color(0xFFE65100);
      icon = Icons.card_giftcard;
      title = '待核销';
      subtitle = '用户：$username';
    }

    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 20.w),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(14.r),
        border: Border.all(color: fg.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Icon(icon, color: fg, size: 36.sp),
          SizedBox(width: 14.w),
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: TextStyle(
                      fontSize: 17.sp, fontWeight: FontWeight.bold, color: fg)),
              SizedBox(height: 2.h),
              Text(subtitle,
                  style:
                      TextStyle(fontSize: 13.sp, color: fg.withOpacity(0.8))),
            ],
          ),
        ],
      ),
    );
  }
}

class _Card extends StatelessWidget {
  final Widget child;

  const _Card({required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          )
        ],
      ),
      child: child,
    );
  }
}

class _SectionHeader extends StatelessWidget {
  final IconData icon;
  final String title;
  final Color color;

  const _SectionHeader(
      {required this.icon, required this.title, required this.color});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: color, size: 18.sp),
        SizedBox(width: 6.w),
        Text(title,
            style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF1A1A1A))),
      ],
    );
  }
}

class _InfoRow extends StatelessWidget {
  final String label;
  final String value;
  final Color? valueColor;

  const _InfoRow({required this.label, required this.value, this.valueColor});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8.h),
      child: Row(
        children: [
          SizedBox(
            width: 64.w,
            child: Text(label,
                style: TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                  color: valueColor ?? const Color(0xFF1A1A1A)),
            ),
          ),
        ],
      ),
    );
  }
}

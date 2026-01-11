import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../controllers/activity_controller.dart';

class MerchantActivityDetailPage extends StatefulWidget {
  final Map<String, dynamic> activity;
  final ActivityController? controller;

  const MerchantActivityDetailPage(
      {super.key, required this.activity, this.controller});

  @override
  State<MerchantActivityDetailPage> createState() =>
      _MerchantActivityDetailPageState();
}

class _MerchantActivityDetailPageState
    extends State<MerchantActivityDetailPage> {
  late bool isParticipating;

  @override
  void initState() {
    super.initState();
    isParticipating = widget.activity['isParticipating'] ?? false;
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final Color themeColor = _parseColor(activity['color']);

    return Scaffold(
      backgroundColor: Color.fromARGB(255, 255, 255, 255),
      body: CustomScrollView(
        slivers: [
          // 自定义AppBar
          SliverAppBar(
            expandedHeight: 50.h,
            floating: false,
            pinned: true,
            backgroundColor: themeColor,
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios, color: Colors.black),
              onPressed: () => Get.back(),
            ),
            title: Text(
              activity['title'] ?? '活动详情',
              style: TextStyle(
                color: Colors.black,
                fontSize: 18.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
            centerTitle: true,
          ),

          // 内容区域
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 活动详情
                  _buildSection(
                    '活动详情',
                    Icons.description,
                    Colors.blue,
                    [
                      _buildDetailItem('活动名称', activity['title']),
                      _buildDetailItem('优惠力度', activity['discount']),
                      _buildDetailItem('活动周期', activity['duration']),
                      _buildDetailItem('活动规则', activity['rules']),
                    ],
                  ),

                  // 成本说明
                  _buildSection(
                    '成本说明',
                    Icons.account_balance_wallet,
                    Colors.orange,
                    [
                      _buildCostExplanation(),
                    ],
                  ),

                  // 风险提示
                  _buildRiskWarning(),

                  SizedBox(height: 100.h), // 为底部按钮留出空间
                ],
              ),
            ),
          ),
        ],
      ),

      // 底部操作按钮
      bottomNavigationBar: Container(
        padding: EdgeInsets.only(
          left: 16.w,
          right: 16.w,
          bottom: MediaQuery.of(context).padding.bottom + 16.h,
          top: 16.h,
        ),
        decoration: const BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black12,
              offset: Offset(0, -2),
              blurRadius: 8,
            ),
          ],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 48.h,
          child: ElevatedButton(
            onPressed: () => _showConfirmDialog(),
            style: ElevatedButton.styleFrom(
              backgroundColor: isParticipating ? Colors.red : themeColor,
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24.r),
              ),
            ),
            child: Text(
              isParticipating ? '退出活动' : '确认参与活动',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSection(
      String title, IconData icon, Color color, List<Widget> children) {
    return Container(
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: color.withOpacity(0.2)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, color: color, size: 20.w),
              SizedBox(width: 8.w),
              Text(
                title,
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: color,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          ...children,
        ],
      ),
    );
  }

  Widget _buildDetailItem(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCostExplanation() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          widget.activity['cost'],
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.black87,
            height: 1.5,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(color: Colors.orange.shade200),
          ),
          child: Row(
            children: [
              Icon(
                Icons.info_outline,
                color: Colors.orange.shade700,
                size: 16.w,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '优惠由商家承担，平台提供流量支持',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.orange.shade700,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildRiskWarning() {
    return Container(
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.red.shade300, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning,
                color: Colors.red.shade700,
                size: 20.w,
              ),
              SizedBox(width: 8.w),
              Text(
                '风险提示',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.red.shade700,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.red.shade100,
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              '⚠️ 开启后，活动当天将自动生效\n请确保可承受优惠成本',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.red.shade700,
                fontWeight: FontWeight.w500,
                height: 1.5,
              ),
              textAlign: TextAlign.center,
            ),
          ),
        ],
      ),
    );
  }

  void _showConfirmDialog() {
    final String action = isParticipating ? '退出' : '参与';
    final String actionTitle = isParticipating ? '确认退出活动？' : '确认参与活动？';
    final Color actionColor =
        isParticipating ? Colors.red : _parseColor(widget.activity['color']);

    Get.dialog(
      AlertDialog(
        title: Text(
          actionTitle,
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '活动名称：${widget.activity['title']}',
              style: TextStyle(fontSize: 14.sp),
            ),
            SizedBox(height: 8.h),
            Text(
              '优惠力度：${widget.activity['discount']}',
              style: TextStyle(fontSize: 14.sp),
            ),
            SizedBox(height: 16.h),
            if (!isParticipating) ...[
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: Colors.orange.shade200),
                ),
                child: Text(
                  '确认${action}此活动吗？${action}后将按活动规则自动执行。',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.orange.shade700,
                  ),
                ),
              ),
            ] else ...[
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  '确认退出此活动吗？退出后将停止享受活动权益。',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.red.shade700,
                  ),
                ),
              ),
            ],
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: Text(
              '取消',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14.sp,
              ),
            ),
          ),
          ElevatedButton(
            onPressed: () {
              Get.back();
              _handleActivityToggle();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: actionColor,
              foregroundColor: Colors.white,
            ),
            child: Text(
              '确认${action}',
              style: TextStyle(fontSize: 14.sp),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _handleActivityToggle() async {
    final controller = widget.controller;
    final activityId = widget.activity['activity_id'];

    if (controller != null && activityId != null) {
      bool success;

      if (isParticipating) {
        // 退出活动
        success = await controller.leaveActivity(activityId);
      } else {
        // 参与活动
        success = await controller.joinActivity(activityId);
      }

      if (success) {
        setState(() {
          isParticipating = !isParticipating;
          // 更新 activity 数据
          widget.activity['isParticipating'] = isParticipating;
        });
      }
    } else {
      // 降级处理：如果没有controller，使用本地状态
      setState(() {
        isParticipating = !isParticipating;
      });

      final String message = isParticipating
          ? '成功参与活动 ${widget.activity['title']}'
          : '已退出活动 ${widget.activity['title']}';

      Fluttertoast.showToast(
        msg: message,
        toastLength: Toast.LENGTH_SHORT,
        gravity: ToastGravity.CENTER,
      );
    }
  }

  Color _parseColor(String colorString) {
    try {
      return Color(int.parse(colorString.replaceFirst('#', '0xFF')));
    } catch (e) {
      return Colors.grey;
    }
  }

  IconData _parseIcon(String iconString) {
    switch (iconString) {
      case 'free_breakfast':
        return Icons.free_breakfast;
      case 'celebration':
        return Icons.celebration;
      case 'cake':
        return Icons.cake;
      case 'nightlight_round':
        return Icons.nightlight_round;
      default:
        return Icons.local_activity;
    }
  }
}

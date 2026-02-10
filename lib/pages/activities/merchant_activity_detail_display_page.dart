import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../controllers/activity_controller.dart';
import 'merchant_activity_detail_page.dart';

/// 商家活动详情展示页面（只读模式）
/// 用于展示已参与的活动信息，提供编辑入口
class MerchantActivityDetailDisplayPage extends StatefulWidget {
  final Map<String, dynamic> activity;
  final ActivityController? controller;

  const MerchantActivityDetailDisplayPage({
    super.key,
    required this.activity,
    this.controller,
  });

  @override
  State<MerchantActivityDetailDisplayPage> createState() =>
      _MerchantActivityDetailDisplayPageState();
}

class _MerchantActivityDetailDisplayPageState
    extends State<MerchantActivityDetailDisplayPage> {
  bool get isParticipating => widget.activity['isParticipating'] ?? true;

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final Color themeColor = _parseColor(activity['color']);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('活动详情'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          // 刷新活动数据
        },
        color: themeColor,
        child: ListView(
          padding: EdgeInsets.all(16.w),
          children: [
            // 状态概览卡片
            _buildStatusCard(themeColor),
            SizedBox(height: 12.h),

            // 活动详情卡片
            _buildActivityDetailsCard(activity),
            SizedBox(height: 12.h),

            // 成本说明卡片
            _buildCostExplanationCard(activity),
            SizedBox(height: 12.h),

            // 时间设置卡片
            if (_needsTimeSelection(activity['id']))
              _buildTimeSettingCard(activity, themeColor),

            SizedBox(height: 60.h), // 底部按钮空间
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomButton(themeColor),
    );
  }

  /// 构建状态概览卡片
  Widget _buildStatusCard(Color themeColor) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [themeColor, themeColor.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: themeColor.withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Icon(
              Icons.check_circle,
              color: Colors.white,
              size: 28.sp,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '已参与此活动',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text(
              '进行中',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建活动详情卡片
  Widget _buildActivityDetailsCard(Map<String, dynamic> activity) {
    return _buildDisplayCard(
      title: '活动详情',
      icon: Icons.description,
      color: Colors.blue,
      children: [
        _buildDisplayItem(
          icon: Icons.campaign,
          label: '活动名称',
          value: activity['title'] ?? '未知活动',
        ),
        Divider(height: 20.h, color: Colors.grey[200]),
        _buildDisplayItem(
          icon: Icons.local_offer,
          label: '优惠力度',
          value: activity['discount'] ?? '暂无',
        ),
        Divider(height: 20.h, color: Colors.grey[200]),
        _buildDisplayItem(
          icon: Icons.schedule,
          label: '活动周期',
          value: activity['duration'] ?? '暂无',
        ),
        if (activity['rules'] != null) ...[
          Divider(height: 20.h, color: Colors.grey[200]),
          _buildRulesDisplayItem(activity['rules']),
        ],
      ],
    );
  }

  /// 构建成本说明卡片
  Widget _buildCostExplanationCard(Map<String, dynamic> activity) {
    return _buildDisplayCard(
      title: '成本说明',
      icon: Icons.account_balance_wallet,
      color: Colors.orange,
      children: [
        Text(
          activity['cost'] ?? '优惠由商家承担，平台提供流量支持',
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

  /// 构建时间设置卡片
  Widget _buildTimeSettingCard(
      Map<String, dynamic> activity, Color themeColor) {
    final activityType = activity['id'];

    return _buildDisplayCard(
      title: '时间设置',
      icon: Icons.access_time,
      color: themeColor,
      children: [
        _buildTimeSettingDisplay(activityType, themeColor),
      ],
    );
  }

  /// 构建时间设置显示
  Widget _buildTimeSettingDisplay(String? activityType, Color themeColor) {
    if (activityType == 'tenth_anniversary' ||
        activityType?.contains('anniversary') == true) {
      return _buildAnniversaryTimeDisplay(themeColor);
    } else if (activityType == 'free_bill' ||
        activityType == 'today_nopay' ||
        activityType?.contains('free') == true ||
        activityType?.contains('nopay') == true) {
      return _buildFreeBillTimeDisplay(themeColor);
    } else if (activityType == 'surprise_dinner') {
      return _buildSurpriseDinnerTimeDisplay();
    } else if (activityType == 'black_fifth') {
      return _buildBlackFifthTimeDisplay();
    } else {
      return _buildGenericTimeDisplay(themeColor);
    }
  }

  /// 十周年庆典时间显示
  Widget _buildAnniversaryTimeDisplay(Color themeColor) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: themeColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: themeColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: themeColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(Icons.celebration, color: themeColor, size: 20.w),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '庆典活动时间',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '2026年2月10日 - 2026年2月12日',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: themeColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '共3天',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 今天不买单时间显示
  Widget _buildFreeBillTimeDisplay(Color themeColor) {
    return Column(
      children: [
        // 活动日期
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: themeColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: themeColor.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: themeColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child:
                    Icon(Icons.calendar_today, color: themeColor, size: 20.w),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '活动日期',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '2026年2月10日',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: themeColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),

        SizedBox(height: 12.h),

        // 限量设置
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.grey.shade50,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: Colors.grey.shade300),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: themeColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(Icons.inventory, color: themeColor, size: 20.w),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '限量设置',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '已启用，限量100份',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: Colors.green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Text(
                      '已启用',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.green,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 惊喜年夜饭时间显示
  Widget _buildSurpriseDinnerTimeDisplay() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.red.shade200),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: Colors.red.shade100,
              borderRadius: BorderRadius.circular(8.r),
            ),
            child:
                Icon(Icons.celebration, color: Colors.red.shade600, size: 20.w),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '惊喜年夜饭活动时间',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade700,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '春节期间（除夕至年初二）',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.red.shade600,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '自动生效，共3天',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.red.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 黑月五号时间显示
  Widget _buildBlackFifthTimeDisplay() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.grey.shade100,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.grey.shade400),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: Colors.grey.shade200,
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(Icons.nightlight_round,
                color: Colors.grey.shade700, size: 20.w),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '黑月五号活动时间',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey.shade700,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '每月5号',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey.shade700,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Text(
                  '自动循环生效',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 通用时间显示
  Widget _buildGenericTimeDisplay(Color themeColor) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: themeColor.withOpacity(0.1),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: themeColor.withOpacity(0.3)),
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: themeColor.withOpacity(0.2),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(Icons.schedule, color: themeColor, size: 20.w),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '活动时间',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '2026年2月10日 - 2026年2月15日',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: themeColor,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 通用展示卡片
  Widget _buildDisplayCard({
    required String title,
    required IconData icon,
    required Color color,
    required List<Widget> children,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 卡片头部
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
            ),
            child: Row(
              children: [
                Icon(icon, size: 20.sp, color: color),
                SizedBox(width: 8.w),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          // 卡片内容
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: children,
            ),
          ),
        ],
      ),
    );
  }

  /// 通用展示项
  Widget _buildDisplayItem({
    required IconData icon,
    required String label,
    required String value,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 36.w,
          height: 36.w,
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(icon, size: 18.sp, color: Colors.grey.shade600),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                value,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建规则显示项
  Widget _buildRulesDisplayItem(String rules) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36.w,
              height: 36.w,
              decoration: BoxDecoration(
                color: Colors.grey.shade100,
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Icon(Icons.rule, size: 18.sp, color: Colors.grey.shade600),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '活动规则',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Colors.grey.shade50,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: Colors.grey.shade200),
                    ),
                    child: Text(
                      rules,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.black87,
                        height: 1.4,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ],
    );
  }

  /// 构建底部按钮
  Widget _buildBottomButton(Color themeColor) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // 查看模式提示
          // Container(
          //   width: double.infinity,
          //   padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
          //   margin: EdgeInsets.only(bottom: 12.h),
          //   decoration: BoxDecoration(
          //     color: Colors.blue.shade50,
          //     borderRadius: BorderRadius.circular(12.r),
          //     border: Border.all(color: Colors.blue.shade200),
          //   ),
          //   child: Row(
          //     children: [
          //       Icon(Icons.info_outline,
          //           color: Colors.blue.shade600, size: 20.w),
          //       SizedBox(width: 12.w),
          //       Expanded(
          //         child: Text(
          //           '您已参与此活动，当前为查看模式。如需修改设置，请先退出活动。',
          //           style: TextStyle(
          //             fontSize: 14.sp,
          //             color: Colors.blue.shade700,
          //           ),
          //         ),
          //       ),
          //     ],
          //   ),
          // ),

          // 操作按钮
          Row(
            children: [
              // Expanded(
              //   child: ElevatedButton.icon(
              //     onPressed: () => _goToEditMode(),
              //     icon: const Icon(Icons.edit),
              //     label: const Text('修改设置'),
              //     style: ElevatedButton.styleFrom(
              //       backgroundColor: themeColor,
              //       foregroundColor: Colors.white,
              //       minimumSize: Size(0, 48.h),
              //       shape: RoundedRectangleBorder(
              //         borderRadius: BorderRadius.circular(12.r),
              //       ),
              //     ),
              //   ),
              // ),
              // SizedBox(width: 12.w),
              Expanded(
                child: ElevatedButton(
                  onPressed: () => _showExitDialog(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red,
                    foregroundColor: Colors.white,
                    minimumSize: Size(0, 48.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: const Text('退出活动'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 进入编辑模式
  void _goToEditMode() async {
    final result = await Get.to(() => MerchantActivityDetailPage(
          activity: {
            ...widget.activity,
            'isParticipating': false, // 设为编辑模式
          },
          controller: widget.controller,
        ));

    // 从编辑页返回后刷新数据
    if (result == true) {
      // 刷新当前页面数据
      setState(() {});
    }
  }

  /// 显示退出确认对话框
  void _showExitDialog() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20.r),
            color: Colors.white,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                width: 80.w,
                height: 80.w,
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(40.r),
                ),
                child: Icon(
                  Icons.warning_rounded,
                  color: Colors.red.shade400,
                  size: 40.w,
                ),
              ),
              SizedBox(height: 20.h),

              // 标题
              Text(
                '退出活动',
                style: TextStyle(
                  fontSize: 22.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 12.h),

              // 内容
              Text(
                '确定要退出"${widget.activity['title']}"活动吗？',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.grey[600],
                  height: 1.4,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                '退出后您的活动设置将被清除',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[500],
                ),
              ),
              SizedBox(height: 32.h),

              // 按钮
              Row(
                children: [
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () => Navigator.pop(context),
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.grey.shade100,
                        foregroundColor: Colors.grey.shade700,
                        elevation: 0,
                        minimumSize: Size(0, 48.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _exitActivity();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: Colors.red,
                        foregroundColor: Colors.white,
                        elevation: 0,
                        minimumSize: Size(0, 48.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        '确认退出',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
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

  /// 退出活动
  void _exitActivity() async {
    try {
      // 调用退出活动API
      if (widget.controller != null) {
        await widget.controller!.leaveActivity(widget.activity['activity_id']);
      }

      Fluttertoast.showToast(msg: '已退出活动');
      Get.back(result: true); // 返回活动列表并刷新
    } catch (e) {
      Fluttertoast.showToast(msg: '退出失败: $e');
    }
  }

  /// 解析颜色
  Color _parseColor(dynamic color) {
    if (color == null) return const Color(0xFFFF6B35);

    if (color is String) {
      if (color.startsWith('#')) {
        return Color(int.parse(color.replaceFirst('#', '0xFF')));
      }
      switch (color.toLowerCase()) {
        case 'red':
          return Colors.red;
        case 'blue':
          return Colors.blue;
        case 'green':
          return Colors.green;
        case 'orange':
          return Colors.orange;
        case 'purple':
          return Colors.purple;
        default:
          return const Color(0xFFFF6B35);
      }
    }

    return const Color(0xFFFF6B35);
  }

  /// 判断是否需要时间选择
  bool _needsTimeSelection(String? activityType) {
    if (activityType == null) return false;

    const timeRequiredTypes = [
      'tenth_anniversary',
      'anniversary',
      'free_bill',
      'today_nopay',
      'surprise_dinner',
      'black_fifth',
    ];

    return timeRequiredTypes
        .any((type) => activityType == type || activityType.contains(type));
  }
}

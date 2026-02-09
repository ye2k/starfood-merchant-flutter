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

  // 时间选择相关状态
  DateTime? selectedStartDate;
  DateTime? selectedEndDate;
  List<DateTime> selectedDates = [];

  @override
  void initState() {
    super.initState();
    isParticipating = widget.activity['isParticipating'] ?? false;
    _initializeDefaultDates();
  }

  void _initializeDefaultDates() {
    final activityType = widget.activity['id'];
    print(' [ActivityDetail] 初始化默认时间, activityType: $activityType');
    print(' [ActivityDetail] 完整activity数据: ${widget.activity}');

    if (activityType == 'black_fifth') {
      // 黑月五号：默认每月5号
      final now = DateTime.now();
      selectedStartDate = DateTime(now.year, now.month, 5);
      if (selectedStartDate!.isBefore(now)) {
        // 如果当月5号已过，设置为下个月5号
        selectedStartDate = DateTime(now.year, now.month + 1, 5);
      }
      selectedEndDate = selectedStartDate;
    } else if (activityType == 'surprise_dinner') {
      // 惊喜年夜饭：默认除夕到年初二（三天）
      final now = DateTime.now();
      final currentYear = now.year;
      // 农历除夕通常在1-2月之间，这里简化为固定日期
      final chineseNewYearEve = DateTime(currentYear + 1, 2, 9); // 2025年除夕
      selectedStartDate = chineseNewYearEve;
      selectedEndDate = chineseNewYearEve.add(const Duration(days: 2));
    }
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
            backgroundColor: Colors.white,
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
                    '成本说明122',
                    Icons.account_balance_wallet,
                    Colors.orange,
                    [
                      _buildCostExplanation(),
                    ],
                  ),

                  // 时间设置区域（根据活动类型显示）
                  _buildTimeSettingSection(),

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

  /// 构建时间设置区域（显示在主页面）
  Widget _buildTimeSettingSection() {
    final activityType = widget.activity['id'];
    final needsTimeSelection = _needsTimeSelection(activityType);

    print(
        '🕐 [主页面] 检查是否需要显示时间设置区域, activityType: $activityType, needsTimeSelection: $needsTimeSelection');

    if (!needsTimeSelection) {
      return const SizedBox.shrink(); // 不需要时间选择则不显示
    }

    final Color themeColor = _parseColor(widget.activity['color']);

    return _buildSection(
      '时间设置',
      Icons.schedule,
      themeColor,
      [
        _buildMainTimeSelector(activityType, themeColor),
      ],
    );
  }

  /// 构建主页面的时间选择器
  Widget _buildMainTimeSelector(String? activityType, Color actionColor) {
    print('🕐 [_buildMainTimeSelector] 构建主页面时间选择器，活动类型: $activityType');

    if (activityType == 'tenth_anniversary' ||
        activityType?.contains('anniversary') == true) {
      return _buildMainAnniversaryTimeSelector(actionColor);
    } else if (activityType == 'free_bill' ||
        activityType?.contains('free') == true) {
      return _buildMainFreeBillTimeSelector(actionColor);
    } else if (activityType == 'surprise_dinner') {
      return _buildMainSurpriseDinnerTimeSelector(actionColor);
    } else if (activityType == 'black_fifth') {
      return _buildMainBlackFifthTimeSelector(actionColor);
    } else {
      return _buildMainGenericTimeSelector(actionColor, activityType);
    }
  }

  /// 主页面：十周年庆典时间选择器（3天）
  Widget _buildMainAnniversaryTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '请选择庆典开始日期（活动将持续3天）',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 12.h),
        GestureDetector(
          onTap: () => _selectDateRange(3),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: actionColor.withOpacity(0.3), width: 2),
              boxShadow: [
                BoxShadow(
                  color: actionColor.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: actionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Icon(Icons.calendar_today,
                      color: actionColor, size: 20.w),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        selectedStartDate != null && selectedEndDate != null
                            ? '${_formatDate(selectedStartDate!)} - ${_formatDate(selectedEndDate!)}'
                            : '点击选择庆典时间',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: selectedStartDate != null
                              ? Colors.black87
                              : Colors.grey[600],
                        ),
                      ),
                      if (selectedStartDate != null && selectedEndDate != null)
                        Padding(
                          padding: EdgeInsets.only(top: 4.h),
                          child: Text(
                            '共 ${selectedEndDate!.difference(selectedStartDate!).inDays + 1} 天',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: actionColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                    ],
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 16.w, color: Colors.grey[400]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 主页面：今天不买单时间选择器（1天）
  Widget _buildMainFreeBillTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '请选择"今天不买单"的具体日期',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 12.h),
        GestureDetector(
          onTap: () => _selectSingleDate(),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: actionColor.withOpacity(0.3), width: 2),
              boxShadow: [
                BoxShadow(
                  color: actionColor.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: actionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Icon(Icons.calendar_today,
                      color: actionColor, size: 20.w),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Text(
                    selectedStartDate != null
                        ? _formatDate(selectedStartDate!)
                        : '点击选择免费日期',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: selectedStartDate != null
                          ? Colors.black87
                          : Colors.grey[600],
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 16.w, color: Colors.grey[400]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 主页面：惊喜年夜饭时间显示器（预设时间）
  Widget _buildMainSurpriseDinnerTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '惊喜年夜饭活动时间',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.red.shade50,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: Colors.red.shade200, width: 2),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: Colors.red.shade100,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Icon(Icons.celebration,
                    color: Colors.red.shade600, size: 20.w),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      selectedStartDate != null && selectedEndDate != null
                          ? '${_formatDate(selectedStartDate!)} - ${_formatDate(selectedEndDate!)}'
                          : '春节期间（除夕至年初二）',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.red.shade700,
                      ),
                    ),
                    Text(
                      '自动生效，共3天',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.red.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.info_outline, size: 16.w, color: Colors.red.shade400),
            ],
          ),
        ),
      ],
    );
  }

  /// 主页面：黑月五号时间显示器（预设时间）
  Widget _buildMainBlackFifthTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '黑月五号活动时间',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          width: double.infinity,
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.grey.shade900.withOpacity(0.05),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: Colors.grey.shade400, width: 2),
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
                      selectedStartDate != null
                          ? _formatDate(selectedStartDate!)
                          : '每月5号',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey.shade700,
                      ),
                    ),
                    Text(
                      '自动循环生效',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.info_outline, size: 16.w, color: Colors.grey.shade400),
            ],
          ),
        ),
      ],
    );
  }

  /// 主页面：通用时间选择器
  Widget _buildMainGenericTimeSelector(
      Color actionColor, String? activityType) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '请选择活动时间',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 12.h),
        GestureDetector(
          onTap: () => _selectDateRange(1),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: actionColor.withOpacity(0.3), width: 2),
              boxShadow: [
                BoxShadow(
                  color: actionColor.withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: actionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Icon(Icons.calendar_today,
                      color: actionColor, size: 20.w),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Text(
                    selectedStartDate != null
                        ? _formatDate(selectedStartDate!)
                        : '点击选择活动时间',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: selectedStartDate != null
                          ? Colors.black87
                          : Colors.grey[600],
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 16.w, color: Colors.grey[400]),
              ],
            ),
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
        color: Colors.orange.shade50,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.orange.shade300, width: 2),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning,
                color: Colors.orange.shade700,
                size: 20.w,
              ),
              SizedBox(width: 8.w),
              Text(
                '风险提示',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.orange.shade700,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.orange.shade100,
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Text(
              '⚠️ 开启后，活动当天将自动生效\n请确保可承受优惠成本',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.orange.shade700,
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

    final activityType = widget.activity['id'];
    final needsTimeSelection = _needsTimeSelection(activityType);

    // 注意：对于需要时间设置的活动，即使已参与也要显示时间选择器（用于修改时间）
    print('🔍 [ConfirmDialog] 是否需要时间选择: $needsTimeSelection');

    print('🔍 [ConfirmDialog] activityType: $activityType');
    print('🔍 [ConfirmDialog] isParticipating: $isParticipating');
    print('🔍 [ConfirmDialog] needsTimeSelection: $needsTimeSelection');

    Get.dialog(
      Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 顶部图标
              Container(
                width: 60.w,
                height: 60.w,
                decoration: BoxDecoration(
                  color: actionColor.withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isParticipating
                      ? Icons.exit_to_app
                      : Icons.check_circle_outline,
                  color: actionColor,
                  size: 32.w,
                ),
              ),

              SizedBox(height: 20.h),

              // 标题
              Text(
                actionTitle,
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
                textAlign: TextAlign.center,
              ),

              SizedBox(height: 16.h),

              // 活动信息卡片
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.grey.shade50,
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: Colors.grey.shade200),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Icon(Icons.event_note,
                            size: 16.w, color: Colors.grey.shade600),
                        SizedBox(width: 8.w),
                        Text(
                          '活动名称',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      widget.activity['title'],
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 12.h),
                    Row(
                      children: [
                        Icon(Icons.local_offer,
                            size: 16.w, color: Colors.grey.shade600),
                        SizedBox(width: 8.w),
                        Text(
                          '优惠力度',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey.shade600,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      widget.activity['discount'],
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: actionColor,
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 16.h),

              // 时间选择器已移动到主页面，这里不再显示

              // 提示信息
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: isParticipating
                      ? Colors.red.shade50
                      : Colors.orange.shade50,
                  borderRadius: BorderRadius.circular(10.r),
                  border: Border.all(
                    color: isParticipating
                        ? Colors.red.shade200
                        : Colors.orange.shade200,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: isParticipating
                          ? Colors.red.shade600
                          : Colors.orange.shade600,
                      size: 16.w,
                    ),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Text(
                        isParticipating
                            ? '确认退出此活动吗？退出后将停止享受活动权益。'
                            : _getConfirmationText(activityType),
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: isParticipating
                              ? Colors.red.shade600
                              : Colors.orange.shade600,
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              SizedBox(height: 24.h),

              // 按钮区域
              Row(
                children: [
                  Expanded(
                    child: TextButton(
                      onPressed: () => Get.back(),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                          side: BorderSide(color: Colors.grey.shade300),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        if (needsTimeSelection &&
                            !_validateTimeSelection(activityType)) {
                          return;
                        }
                        Get.back();
                        _handleActivityToggle();
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: actionColor,
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        '确认${action}',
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

  Future<void> _handleActivityToggle() async {
    final controller = widget.controller;
    final activityId = widget.activity['activity_id'];

    if (controller != null && activityId != null) {
      bool success;

      if (isParticipating) {
        // 退出活动
        success = await controller.leaveActivity(activityId);
      } else {
        // 参与活动 - 传递时间参数
        final timeData = _buildTimeData();
        success = await controller.joinActivity(activityId, timeData: timeData);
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

  /// 判断是否需要时间选择
  bool _needsTimeSelection(String? activityType) {
    print(' [_needsTimeSelection] 检查活动类型: $activityType');

    // 扩展支持的活动类型，包含可能的变体
    final needsTime = activityType == 'tenth_anniversary' || // 十周年庆典
        activityType == 'surprise_dinner' || // 惊喜年夜饭
        activityType == 'free_bill' || // 今天不买单
        activityType == 'black_fifth' || // 黑月五号
        activityType == 'anniversary' || // 周年庆（变体）
        activityType == 'today_free' || // 今天不买单（变体）
        activityType?.contains('anniversary') == true || // 包含周年庆的活动
        activityType?.contains('free') == true || // 包含免费的活动
        activityType?.contains('dinner') == true; // 包含年夜饭的活动

    print(' [_needsTimeSelection] 结果: $needsTime');
    return needsTime;
  }

  /// 构建时间选择器
  Widget _buildTimeSelector(String? activityType, Color actionColor) {
    print('🕐 [_buildTimeSelector] 开始构建时间选择器，活动类型: $activityType');

    return Container(
      width: double.infinity,
      margin: EdgeInsets.only(bottom: 16.h),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: actionColor.withOpacity(0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule, color: actionColor, size: 18.w),
              SizedBox(width: 8.w),
              Text(
                '选择活动时间',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: actionColor,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          if (activityType == 'tenth_anniversary' ||
              activityType?.contains('anniversary') == true)
            _buildAnniversaryTimeSelector(actionColor)
          else if (activityType == 'free_bill' ||
              activityType?.contains('free') == true)
            _buildFreeBillTimeSelector(actionColor)
          else
            // 为其他需要时间选择的活动显示通用选择器
            _buildGenericTimeSelector(actionColor, activityType),
        ],
      ),
    );
  }

  /// 构建十周年庆典时间选择器（3天）
  Widget _buildAnniversaryTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '请选择庆典开始日期（活动持续3天）',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
          ),
        ),
        SizedBox(height: 8.h),
        GestureDetector(
          onTap: () => _selectDateRange(3),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: actionColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today, color: actionColor, size: 16.w),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    selectedStartDate != null && selectedEndDate != null
                        ? '${_formatDate(selectedStartDate!)} - ${_formatDate(selectedEndDate!)}'
                        : '点击选择庆典时间',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: selectedStartDate != null
                          ? Colors.black87
                          : Colors.grey[600],
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 14.w, color: Colors.grey[600]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 构建今天不买单时间选择器（1天）
  Widget _buildFreeBillTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '请选择"今天不买单"的具体日期',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
          ),
        ),
        SizedBox(height: 8.h),
        GestureDetector(
          onTap: () => _selectSingleDate(),
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: actionColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.calendar_today, color: actionColor, size: 16.w),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    selectedStartDate != null
                        ? _formatDate(selectedStartDate!)
                        : '点击选择日期',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: selectedStartDate != null
                          ? Colors.black87
                          : Colors.grey[600],
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 14.w, color: Colors.grey[600]),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 构建通用时间选择器（适用于其他需要时间选择的活动）
  Widget _buildGenericTimeSelector(Color actionColor, String? activityType) {
    // 根据活动类型显示不同的时间选择器
    if (activityType == 'surprise_dinner') {
      // 惊喜年夜饭：显示已预设的春节时间，但允许用户修改
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '惊喜年夜饭活动时间（默认：除夕至年初二）',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8.h),
          Container(
            width: double.infinity,
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: actionColor.withOpacity(0.3)),
            ),
            child: Row(
              children: [
                Icon(Icons.schedule, color: actionColor, size: 16.w),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    selectedStartDate != null && selectedEndDate != null
                        ? '${_formatDate(selectedStartDate!)} - ${_formatDate(selectedEndDate!)}'
                        : '春节期间（除夕至年初二，共3天）',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.orange.shade700,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                Icon(Icons.info_outline,
                    size: 14.w, color: Colors.orange.shade600),
              ],
            ),
          ),
        ],
      );
    } else {
      // 其他活动的通用时间选择器
      return Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            '请选择活动时间',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[700],
            ),
          ),
          SizedBox(height: 8.h),
          GestureDetector(
            onTap: () => _selectDateRange(1), // 默认1天
            child: Container(
              width: double.infinity,
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: actionColor.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.calendar_today, color: actionColor, size: 16.w),
                  SizedBox(width: 8.w),
                  Expanded(
                    child: Text(
                      selectedStartDate != null
                          ? _formatDate(selectedStartDate!)
                          : '点击选择活动时间',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: selectedStartDate != null
                            ? Colors.black87
                            : Colors.grey[600],
                      ),
                    ),
                  ),
                  Icon(Icons.arrow_forward_ios,
                      size: 14.w, color: Colors.grey[600]),
                ],
              ),
            ),
          ),
        ],
      );
    }
  }

  /// 选择日期范围
  Future<void> _selectDateRange(int durationDays) async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedStartDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('zh', 'CN'),
    );

    if (picked != null) {
      setState(() {
        selectedStartDate = picked;
        selectedEndDate = picked.add(Duration(days: durationDays - 1));
      });
    }
  }

  /// 选择单个日期
  Future<void> _selectSingleDate() async {
    final DateTime? picked = await showDatePicker(
      context: context,
      initialDate: selectedStartDate ?? DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 365)),
      locale: const Locale('zh', 'CN'),
    );

    if (picked != null) {
      setState(() {
        selectedStartDate = picked;
        selectedEndDate = picked;
      });
    }
  }

  /// 格式化日期
  String _formatDate(DateTime date) {
    return '${date.year}年${date.month}月${date.day}日';
  }

  /// 获取确认文本
  String _getConfirmationText(String? activityType) {
    switch (activityType) {
      case 'tenth_anniversary':
        return '确认参与十周年庆典活动吗？活动将在所选日期自动生效，持续3天。';
      case 'free_bill':
        return '确认参与"今天不买单"活动吗？活动将在所选日期自动生效。';
      case 'black_fifth':
        return '确认参与"黑月五号"活动吗？活动将在每月5号自动生效。';
      case 'surprise_dinner':
        return '确认参与"惊喜年夜饭"活动吗？活动将在春节期间（除夕至年初二）自动生效。';
      default:
        return '确认参与此活动吗？参与后将按活动规则自动执行。';
    }
  }

  /// 验证时间选择
  bool _validateTimeSelection(String? activityType) {
    if (activityType == 'tenth_anniversary' || activityType == 'free_bill') {
      if (selectedStartDate == null) {
        Fluttertoast.showToast(
          msg: '请先选择活动时间',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
        );
        return false;
      }
    }
    return true;
  }

  /// 构建时间数据用于API调用
  Map<String, dynamic> _buildTimeData() {
    final activityType = widget.activity['id'];

    if (activityType == 'tenth_anniversary' || activityType == 'free_bill') {
      // 自定义时间
      if (selectedStartDate != null && selectedEndDate != null) {
        return {
          'custom_start_time':
              selectedStartDate!.millisecondsSinceEpoch ~/ 1000,
          'custom_end_time': selectedEndDate!
                  .add(const Duration(hours: 23, minutes: 59))
                  .millisecondsSinceEpoch ~/
              1000,
          'duration_days':
              selectedEndDate!.difference(selectedStartDate!).inDays + 1,
        };
      }
    } else if (activityType == 'black_fifth') {
      // 每月5号
      return {
        'time_rules': [
          {
            'rule_type': 'monthly',
            'day_of_month': 5,
            'duration': 24,
          }
        ],
      };
    } else if (activityType == 'surprise_dinner') {
      // 春节期间
      return {
        'time_rules': [
          {
            'rule_type': 'festival',
            'festival_code': 'spring_festival',
            'duration': 72,
          }
        ],
      };
    }

    return {};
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

import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:dio/dio.dart';
import '../../services/activity_service.dart';
import '../../controllers/activity_controller.dart';
import 'ephemeral_dish_select_page.dart';

/// 昙花一现活动管理页面
class MerchantEphemeralDishPage extends StatefulWidget {
  const MerchantEphemeralDishPage({super.key});

  @override
  State<MerchantEphemeralDishPage> createState() =>
      _MerchantEphemeralDishPageState();
}

class _MerchantEphemeralDishPageState extends State<MerchantEphemeralDishPage> {
  final ActivityService _activityService = ActivityService();

  bool _isLoading = true;
  List<Map<String, dynamic>> _activities = [];
  String? _errorMsg;

  bool _isRestricted = false;
  String _restrictUntil = '';

  @override
  void initState() {
    super.initState();
    _loadActivities();
    try {
      final ctrl = Get.find<ActivityController>();
      _isRestricted = ctrl.complaintRestricted.value;
      _restrictUntil = ctrl.restrictUntil.value;
    } catch (_) {}
  }

  Future<void> _loadActivities() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final res = await _activityService.getEphemeralDishActivities();
      final data = res.data;
      if (data['code'] == 200) {
        setState(() {
          _activities = List<Map<String, dynamic>>.from(data['data'] ?? []);
        });
      } else {
        setState(() => _errorMsg = data['message'] ?? '加载失败');
      }
    } catch (e) {
      setState(() => _errorMsg = '网络异常，请重试');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '昙花一现',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
        actions: [
          TextButton.icon(
            onPressed: _isRestricted
                ? () => Fluttertoast.showToast(
                    msg: '因投诉处罚，您的餐厅暂时无法创建昙花一现活动，限制截止：$_restrictUntil')
                : _showCreateActivityDialog,
            icon: Icon(Icons.add,
                size: 18.w,
                color: _isRestricted ? Colors.grey : const Color(0xFF9B59B6)),
            label: Text(
              '新建',
              style: TextStyle(
                color: _isRestricted ? Colors.grey : const Color(0xFF9B59B6),
                fontSize: 14.sp,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: _loadActivities,
        child: _isLoading
            ? const Center(child: CircularProgressIndicator())
            : _errorMsg != null
                ? _buildError()
                : _buildContent(),
      ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64.w, color: Colors.grey),
          SizedBox(height: 16.h),
          Text(_errorMsg!,
              style: TextStyle(color: Colors.grey[600], fontSize: 14.sp)),
          SizedBox(height: 16.h),
          ElevatedButton(onPressed: _loadActivities, child: const Text('重试')),
        ],
      ),
    );
  }

  Widget _buildContent() {
    return SingleChildScrollView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (_isRestricted) ...[
            _buildRestrictionBanner(),
            SizedBox(height: 16.h),
          ],
          _buildRuleCard(),
          SizedBox(height: 20.h),
          _buildStatsRow(),
          SizedBox(height: 20.h),
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                '活动记录',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              Text(
                '共 ${_activities.length} 条',
                style: TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          if (_activities.isEmpty) _buildEmpty() else _buildActivityList(),
        ],
      ),
    );
  }

  Widget _buildRestrictionBanner() {
    return Container(
      padding: EdgeInsets.all(14.w),
      decoration: BoxDecoration(
        color: const Color(0xFFFFF3E0),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFFF6B35), width: 1.5),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.gavel_rounded, color: const Color(0xFFFF6B35), size: 22.w),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '活动参与限制中',
                  style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.bold,
                      color: const Color(0xFFE65100)),
                ),
                SizedBox(height: 4.h),
                Text(
                  '您的餐厅因投诉处罚被限制创建昙花一现活动，限制截止：$_restrictUntil',
                  style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFFBF360C),
                      height: 1.5),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            const Color(0xFF9B59B6).withOpacity(0.1),
            const Color(0xFF8E44AD).withOpacity(0.05),
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFF9B59B6).withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.local_florist,
                  color: const Color(0xFF9B59B6), size: 20.w),
              SizedBox(width: 8.w),
              Text(
                '昙花一现规则',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF9B59B6),
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          _buildRuleRow(Icons.schedule, '限时上架：到达开始/结束时间自动上下架'),
          SizedBox(height: 6.h),
          _buildRuleRow(Icons.inventory_2, '限量供应：库存售完后自动下架'),
          SizedBox(height: 6.h),
          _buildRuleRow(Icons.lock, '唯一参与：每道菜一生只能参与一次，不可重复'),
          SizedBox(height: 6.h),
          _buildRuleRow(Icons.block, '一旦开始：不可修改库存、时间和菜品'),
        ],
      ),
    );
  }

  Widget _buildRuleRow(IconData icon, String text) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 14.w, color: const Color(0xFF9B59B6).withOpacity(0.7)),
        SizedBox(width: 6.w),
        Expanded(
          child: Text(
            text,
            style: TextStyle(fontSize: 13.sp, color: Colors.grey[700]),
          ),
        ),
      ],
    );
  }

  Widget _buildStatsRow() {
    final pending = _activities.where((a) => a['status'] == 'pending').length;
    final active = _activities.where((a) => a['status'] == 'active').length;
    final ended = _activities
        .where(
            (a) => a['status'] == 'ended_time' || a['status'] == 'ended_sold')
        .length;

    return Container(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          _buildStatItem('待开始', '$pending', Colors.orange),
          _buildDivider(),
          _buildStatItem('进行中', '$active', const Color(0xFF9B59B6)),
          _buildDivider(),
          _buildStatItem('已结束', '$ended', Colors.grey),
        ],
      ),
    );
  }

  Widget _buildStatItem(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 22.sp, fontWeight: FontWeight.bold, color: color)),
          SizedBox(height: 4.h),
          Text(label,
              style: TextStyle(fontSize: 12.sp, color: Colors.grey[600])),
        ],
      ),
    );
  }

  Widget _buildDivider() {
    return Container(width: 1, height: 40.h, color: Colors.grey[200]);
  }

  Widget _buildEmpty() {
    return Center(
      child: Padding(
        padding: EdgeInsets.symmetric(vertical: 48.h),
        child: Column(
          children: [
            Icon(Icons.local_florist, size: 64.w, color: Colors.grey[300]),
            SizedBox(height: 16.h),
            Text(
              '还没有昙花一现活动',
              style: TextStyle(color: Colors.grey[500], fontSize: 15.sp),
            ),
            SizedBox(height: 8.h),
            Text(
              '点击右上角"新建"创建第一个活动',
              style: TextStyle(color: Colors.grey[400], fontSize: 13.sp),
            ),
            SizedBox(height: 24.h),
            ElevatedButton.icon(
              onPressed: _isRestricted
                  ? () => Fluttertoast.showToast(
                      msg: '因投诉处罚，您的餐厅暂时无法创建昙花一现活动，限制截止：$_restrictUntil')
                  : _showCreateActivityDialog,
              icon: const Icon(Icons.add),
              label: const Text('创建活动'),
              style: ElevatedButton.styleFrom(
                backgroundColor:
                    _isRestricted ? Colors.grey : const Color(0xFF9B59B6),
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildActivityList() {
    return Column(
      children:
          _activities.map((activity) => _buildActivityCard(activity)).toList(),
    );
  }

  Widget _buildActivityCard(Map<String, dynamic> activity) {
    final status = activity['status'] as String? ?? 'pending';
    final statusConfig = _getStatusConfig(status);
    final limitType = activity['limit_type'] as String? ?? 'both';
    final hasStock = activity['stock'] != null;
    final hasEndTime = activity['end_time'] != null;
    final stock = activity['stock'] as int? ?? 0;
    final stockUsed = activity['stock_used'] as int? ?? 0;
    final stockRemaining = activity['stock_remaining'] as int?;
    final startTime = activity['start_time'] as int? ?? 0;
    final endTime = activity['end_time'] as int? ?? 0;

    // 限制模式标签
    String limitLabel;
    IconData limitIcon;
    if (limitType == 'time_only') {
      limitLabel = '只限时间';
      limitIcon = Icons.schedule;
    } else if (limitType == 'stock_only') {
      limitLabel = '只限数量';
      limitIcon = Icons.inventory_2;
    } else {
      limitLabel = '时间+数量';
      limitIcon = Icons.all_inclusive;
    }

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(
          builder: (_) => _EphemeralDishDetailPage(activity: activity),
        ),
      ),
      child: Container(
        margin: EdgeInsets.only(bottom: 12.h),
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12.r),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2))
          ],
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题行
            Row(
              children: [
                Expanded(
                  child: Text(
                    activity['dish_name'] as String? ?? '未知菜品',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
                // 限制模式标签
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                  margin: EdgeInsets.only(right: 6.w),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(10.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(limitIcon, size: 10.w, color: Colors.blue),
                      SizedBox(width: 2.w),
                      Text(limitLabel,
                          style: TextStyle(
                              fontSize: 9.sp,
                              color: Colors.blue,
                              fontWeight: FontWeight.w500)),
                    ],
                  ),
                ),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: statusConfig['color'].withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Text(
                    statusConfig['label'] as String,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: statusConfig['color'] as Color,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 4.h),
            Text(
              '原价：¥${activity['dish_price'] ?? ''}',
              style: TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
            ),
            SizedBox(height: 12.h),
            // 库存进度条（仅有库存限制时显示）
            if (hasStock) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text('库存进度',
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[500])),
                  Text(
                    '剩余 ${stockRemaining ?? 0} / $stock 份',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: (stockRemaining ?? 0) == 0
                          ? Colors.red
                          : Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 6.h),
              ClipRRect(
                borderRadius: BorderRadius.circular(4.r),
                child: LinearProgressIndicator(
                  value: stock > 0 ? stockUsed / stock : 1.0,
                  backgroundColor: Colors.grey[200],
                  valueColor: AlwaysStoppedAnimation<Color>(
                    (stockRemaining ?? 0) == 0
                        ? Colors.red
                        : const Color(0xFF9B59B6),
                  ),
                  minHeight: 6.h,
                ),
              ),
              SizedBox(height: 12.h),
            ],
            // 不限量时显示已售出统计
            if (!hasStock) ...[
              Row(
                children: [
                  Icon(Icons.trending_up,
                      size: 14.w, color: const Color(0xFF9B59B6)),
                  SizedBox(width: 4.w),
                  Text('已售出 $stockUsed 份（不限量）',
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[600])),
                ],
              ),
              SizedBox(height: 12.h),
            ],
            // 时间信息
            Row(
              children: [
                Icon(Icons.schedule, size: 14.w, color: Colors.grey[500]),
                SizedBox(width: 4.w),
                Expanded(
                  child: Text(
                    hasEndTime
                        ? '${_formatTimestamp(startTime)} ~ ${_formatTimestamp(endTime)}'
                        : '${_formatTimestamp(startTime)} ~ 售罄为止',
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
            // 结束原因
            if (status == 'ended_sold') ...[
              SizedBox(height: 6.h),
              Row(
                children: [
                  Icon(Icons.check_circle_outline,
                      size: 14.w, color: Colors.green),
                  SizedBox(width: 4.w),
                  Text('已售罄结束',
                      style: TextStyle(fontSize: 12.sp, color: Colors.green)),
                ],
              ),
            ],
            if (status == 'ended_time') ...[
              SizedBox(height: 6.h),
              Row(
                children: [
                  Icon(Icons.timer_off, size: 14.w, color: Colors.grey),
                  SizedBox(width: 4.w),
                  Text('时间到期结束',
                      style: TextStyle(fontSize: 12.sp, color: Colors.grey)),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Map<String, dynamic> _getStatusConfig(String status) {
    switch (status) {
      case 'pending':
        return {'label': '待开始', 'color': Colors.orange};
      case 'active':
        return {'label': '进行中', 'color': const Color(0xFF9B59B6)};
      case 'ended_sold':
        return {'label': '已售罄', 'color': Colors.red};
      case 'ended_time':
        return {'label': '已结束', 'color': Colors.grey};
      default:
        return {'label': '未知', 'color': Colors.grey};
    }
  }

  String _formatTimestamp(int ts) {
    if (ts == 0) return '--';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    return '${dt.month}/${dt.day} ${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  // ==================== 创建活动弹窗 ====================

  void _showCreateActivityDialog() async {
    await showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _CreateActivitySheet(
        onCreated: _loadActivities,
        activityService: _activityService,
      ),
    );
  }
}

// ==================== 创建活动底部弹窗 ====================

class _CreateActivitySheet extends StatefulWidget {
  final VoidCallback onCreated;
  final ActivityService activityService;

  const _CreateActivitySheet({
    required this.onCreated,
    required this.activityService,
  });

  @override
  State<_CreateActivitySheet> createState() => _CreateActivitySheetState();
}

class _CreateActivitySheetState extends State<_CreateActivitySheet> {
  Map<String, dynamic>? _selectedDish;
  DateTime? _startDateTime;
  DateTime? _endDateTime;
  final TextEditingController _stockCtrl = TextEditingController();
  final TextEditingController _limitCtrl = TextEditingController(text: '1');
  bool _isSubmitting = false;

  // 限制模式: both=时间+数量, time_only=只限时间, stock_only=只限数量
  String _limitMode = 'both';

  @override
  void dispose() {
    _stockCtrl.dispose();
    _limitCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.88,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20.r),
          topRight: Radius.circular(20.r),
        ),
      ),
      child: Column(
        children: [
          // 顶部拖动条
          Container(
            margin: EdgeInsets.only(top: 12.h),
            width: 40.w,
            height: 4.h,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            child: Row(
              children: [
                Text(
                  '创建昙花一现活动',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const Spacer(),
                IconButton(
                  icon: const Icon(Icons.close),
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _buildWarningNote(),
                  SizedBox(height: 20.h),
                  _buildSectionTitle('选择菜品', Icons.restaurant_menu),
                  SizedBox(height: 10.h),
                  _buildDishSelector(),
                  SizedBox(height: 20.h),
                  _buildSectionTitle('限制模式', Icons.tune),
                  SizedBox(height: 10.h),
                  _buildLimitModeSelector(),
                  SizedBox(height: 20.h),
                  // 有库存限制时显示库存输入
                  if (_limitMode == 'both' || _limitMode == 'stock_only') ...[
                    _buildSectionTitle('活动库存', Icons.inventory_2),
                    SizedBox(height: 10.h),
                    _buildStockInput(),
                    SizedBox(height: 20.h),
                  ],
                  _buildSectionTitle('每人限购', Icons.person_outline),
                  SizedBox(height: 10.h),
                  _buildLimitInput(),
                  SizedBox(height: 20.h),
                  _buildSectionTitle('上架开始时间', Icons.play_arrow),
                  SizedBox(height: 10.h),
                  _buildDateTimePicker(
                    value: _startDateTime,
                    hint: '选择活动开始时间',
                    onPick: (dt) {
                      setState(() {
                        _startDateTime = dt;
                        // 结束时间超出新范围时自动重置
                        if (_endDateTime != null) {
                          final maxEnd = dt.add(const Duration(days: 21));
                          if (_endDateTime!.isAfter(maxEnd) ||
                              !_endDateTime!.isAfter(dt)) {
                            _endDateTime = null;
                          }
                        }
                      });
                    },
                  ),
                  // 只限数量时自动设置21天结束时间（只读展示）
                  if (_limitMode == 'stock_only') ...[
                    SizedBox(height: 20.h),
                    _buildSectionTitle('上架结束时间', Icons.stop),
                    SizedBox(height: 6.h),
                    Text(
                      '只限数量模式下，系统自动设定结束时间为开始时间 + 21 天',
                      style:
                          TextStyle(fontSize: 11.sp, color: Colors.grey[500]),
                    ),
                    SizedBox(height: 6.h),
                    _buildReadonlyDateTimeDisplay(
                      value: _startDateTime != null
                          ? _startDateTime!.add(const Duration(days: 21))
                          : null,
                      hint: '请先选择开始时间',
                    ),
                  ],
                  // 有时间限制时显示结束时间
                  if (_limitMode == 'both' || _limitMode == 'time_only') ...[
                    SizedBox(height: 20.h),
                    _buildSectionTitle('上架结束时间', Icons.stop),
                    SizedBox(height: 6.h),
                    Text(
                      _startDateTime != null
                          ? '可选范围：开始时间 ~ 开始时间+21天（最长21天）'
                          : '请先选择开始时间',
                      style:
                          TextStyle(fontSize: 11.sp, color: Colors.grey[500]),
                    ),
                    SizedBox(height: 6.h),
                    _buildDateTimePicker(
                      value: _endDateTime,
                      hint: '选择活动结束时间（最多21天）',
                      firstDate:
                          _startDateTime?.add(const Duration(minutes: 1)),
                      lastDate: _startDateTime?.add(const Duration(days: 21)),
                      enabled: _startDateTime != null,
                      onPick: (dt) => setState(() => _endDateTime = dt),
                    ),
                  ],
                  SizedBox(height: 32.h),
                  _buildSubmitButton(),
                  SizedBox(height: 20.h),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildWarningNote() {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.amber.withOpacity(0.1),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.amber.withOpacity(0.3)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded,
              color: Colors.amber[700], size: 18.w),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              '活动开始后将无法修改任何参数。每道菜品一生只能参与一次，请谨慎设置。',
              style: TextStyle(fontSize: 13.sp, color: Colors.amber[800]),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLimitModeSelector() {
    const Color purple = Color(0xFF9B59B6);
    final modes = [
      {
        'key': 'both',
        'label': '时间+数量',
        'icon': Icons.all_inclusive,
        'desc': '谁先触发谁结束'
      },
      {
        'key': 'time_only',
        'label': '只限时间',
        'icon': Icons.schedule,
        'desc': '到时间自动结束'
      },
      {
        'key': 'stock_only',
        'label': '只限数量',
        'icon': Icons.inventory_2,
        'desc': '售罄自动结束'
      },
    ];
    return Row(
      children: modes.map((m) {
        final key = m['key'] as String;
        final isSelected = _limitMode == key;
        return Expanded(
          child: GestureDetector(
            onTap: () {
              setState(() {
                _limitMode = key;
                // 切换模式时清除不需要的字段
                if (key == 'time_only') _stockCtrl.clear();
                if (key == 'stock_only') _endDateTime = null;
              });
            },
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: 4.w),
              padding: EdgeInsets.symmetric(vertical: 10.h),
              decoration: BoxDecoration(
                color: isSelected ? purple.withOpacity(0.1) : Colors.grey[50],
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(
                  color: isSelected ? purple : Colors.grey[300]!,
                  width: isSelected ? 2 : 1,
                ),
              ),
              child: Column(
                children: [
                  Icon(m['icon'] as IconData,
                      size: 20.w,
                      color: isSelected ? purple : Colors.grey[500]),
                  SizedBox(height: 4.h),
                  Text(
                    m['label'] as String,
                    style: TextStyle(
                      fontSize: 12.sp,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                      color: isSelected ? purple : Colors.grey[700],
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    m['desc'] as String,
                    style: TextStyle(fontSize: 9.sp, color: Colors.grey[500]),
                  ),
                ],
              ),
            ),
          ),
        );
      }).toList(),
    );
  }

  Widget _buildSectionTitle(String title, IconData icon) {
    return Row(
      children: [
        Icon(icon, size: 16.w, color: const Color(0xFF9B59B6)),
        SizedBox(width: 6.w),
        Text(
          title,
          style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  Widget _buildDishSelector() {
    return InkWell(
      onTap: () async {
        final result = await Navigator.push<Map<String, dynamic>>(
          context,
          MaterialPageRoute(
            builder: (_) => const EphemeralDishSelectPage(),
          ),
        );
        if (result != null) {
          setState(() => _selectedDish = result);
        }
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
        decoration: BoxDecoration(
          border: Border.all(
            color: _selectedDish != null
                ? const Color(0xFF9B59B6)
                : Colors.grey[400]!,
            width: _selectedDish != null ? 2 : 1,
          ),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          children: [
            Icon(
              Icons.restaurant_menu,
              size: 18.w,
              color: _selectedDish != null
                  ? const Color(0xFF9B59B6)
                  : Colors.grey[500],
            ),
            SizedBox(width: 10.w),
            Expanded(
              child: _selectedDish != null
                  ? Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _selectedDish!['name']?.toString() ?? '',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '¥${_selectedDish!['price']}',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: const Color(0xFF9B59B6),
                          ),
                        ),
                      ],
                    )
                  : Text(
                      '点击选择菜品（仅展示未参与过的菜品）',
                      style:
                          TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
                    ),
            ),
            Icon(
              _selectedDish != null
                  ? Icons.check_circle
                  : Icons.arrow_forward_ios,
              size: _selectedDish != null ? 20.w : 14.w,
              color: _selectedDish != null
                  ? const Color(0xFF9B59B6)
                  : Colors.grey[400],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildStockInput() {
    return TextField(
      controller: _stockCtrl,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
        hintText: '输入限量份数，如：100',
        suffixText: '份',
      ),
    );
  }

  Widget _buildLimitInput() {
    return TextField(
      controller: _limitCtrl,
      keyboardType: TextInputType.number,
      decoration: InputDecoration(
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(8.r)),
        contentPadding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
        hintText: '每人最多可购买份数，默认1',
        suffixText: '份/人',
      ),
    );
  }

  Widget _buildReadonlyDateTimeDisplay({
    required DateTime? value,
    required String hint,
  }) {
    final label = value != null
        ? '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}'
        : hint;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
      decoration: BoxDecoration(
        color: Colors.grey[100],
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Row(
        children: [
          Icon(Icons.calendar_today, size: 16.w, color: Colors.grey[400]),
          SizedBox(width: 8.w),
          Text(
            label,
            style: TextStyle(
              fontSize: 14.sp,
              color: value != null ? Colors.grey[600] : Colors.grey[400],
            ),
          ),
          const Spacer(),
          Icon(Icons.lock_outline, size: 14.w, color: Colors.grey[400]),
        ],
      ),
    );
  }

  Widget _buildDateTimePicker({
    required DateTime? value,
    required String hint,
    required ValueChanged<DateTime> onPick,
    DateTime? firstDate,
    DateTime? lastDate,
    bool enabled = true,
  }) {
    final now = DateTime.now();
    final effectiveFirstDate = firstDate ?? now;
    final effectiveLastDate = lastDate ?? now.add(const Duration(days: 365));
    return InkWell(
      onTap: !enabled
          ? null
          : () async {
              final date = await showDatePicker(
                context: context,
                initialDate: value != null &&
                        value.isAfter(effectiveFirstDate) &&
                        !value.isAfter(effectiveLastDate)
                    ? value
                    : effectiveFirstDate,
                firstDate: effectiveFirstDate,
                lastDate: effectiveLastDate,
              );
              if (date == null) return;
              if (!mounted) return;
              final picked = await _showScrollTimePicker(
                context: context,
                initialHour: (value ?? now).hour,
                initialMinute: (value ?? now).minute,
              );
              if (picked == null) return;
              onPick(DateTime(date.year, date.month, date.day, picked['hour']!,
                  picked['minute']!));
            },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: !enabled ? Colors.grey[100] : null,
          border: Border.all(
              color: !enabled ? Colors.grey[300]! : Colors.grey[400]!),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_today,
                size: 16.w, color: const Color(0xFF9B59B6)),
            SizedBox(width: 8.w),
            Text(
              value != null
                  ? '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')} ${value.hour.toString().padLeft(2, '0')}:${value.minute.toString().padLeft(2, '0')}'
                  : hint,
              style: TextStyle(
                fontSize: 14.sp,
                color: value != null ? Colors.black87 : Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<Map<String, int>?> _showScrollTimePicker({
    required BuildContext context,
    required int initialHour,
    required int initialMinute,
  }) {
    return showModalBottomSheet<Map<String, int>>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => _ScrollTimePickerSheet(
        initialHour: initialHour,
        initialMinute: initialMinute,
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 48.h,
      child: ElevatedButton(
        onPressed: _isSubmitting ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFF9B59B6),
          disabledBackgroundColor: Colors.grey[300],
          shape:
              RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
        ),
        child: _isSubmitting
            ? SizedBox(
                width: 20.w,
                height: 20.w,
                child: const CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white),
              )
            : Text(
                '确认创建活动',
                style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white),
              ),
      ),
    );
  }

  Future<void> _submit() async {
    if (_selectedDish == null) {
      Fluttertoast.showToast(msg: '请选择菜品');
      return;
    }

    // 根据模式校验库存
    int? stock;
    final bool needStock = _limitMode == 'both' || _limitMode == 'stock_only';
    if (needStock) {
      final stockStr = _stockCtrl.text.trim();
      if (stockStr.isEmpty) {
        Fluttertoast.showToast(msg: '请输入活动库存');
        return;
      }
      stock = int.tryParse(stockStr);
      if (stock == null || stock <= 0) {
        Fluttertoast.showToast(msg: '库存必须是大于0的整数');
        return;
      }
    }

    final limitStr = _limitCtrl.text.trim();
    final perCustomerLimit = int.tryParse(limitStr) ?? 1;
    if (perCustomerLimit <= 0) {
      Fluttertoast.showToast(msg: '每人限购必须大于0');
      return;
    }
    if (stock != null && perCustomerLimit > stock) {
      Fluttertoast.showToast(msg: '每人限购不能超过活动库存');
      return;
    }

    if (_startDateTime == null) {
      Fluttertoast.showToast(msg: '请选择开始时间');
      return;
    }

    // 根据模式校验结束时间
    int? endTs;
    final bool needEndTime = _limitMode == 'both' || _limitMode == 'time_only';
    if (_limitMode == 'stock_only') {
      // 只限数量模式：自动设定 endTime = startTime + 21 天
      final autoEnd = _startDateTime!.add(const Duration(days: 21));
      endTs = (autoEnd.millisecondsSinceEpoch / 1000).round();
    } else if (needEndTime) {
      if (_endDateTime == null) {
        Fluttertoast.showToast(msg: '请选择结束时间');
        return;
      }
      if (!_endDateTime!.isAfter(_startDateTime!)) {
        Fluttertoast.showToast(msg: '结束时间必须晚于开始时间');
        return;
      }
      if (_endDateTime!.isBefore(DateTime.now())) {
        Fluttertoast.showToast(msg: '结束时间不能是过去的时间');
        return;
      }
      endTs = (_endDateTime!.millisecondsSinceEpoch / 1000).round();
    }

    setState(() => _isSubmitting = true);
    try {
      final startTs = (_startDateTime!.millisecondsSinceEpoch / 1000).round();

      final res = await widget.activityService.createEphemeralDishActivity(
        dishId: _selectedDish!['id'] as int,
        startTime: startTs,
        endTime: endTs,
        stock: stock,
        perCustomerLimit: perCustomerLimit,
      );

      final code = res.data['code'];
      if (code == 201) {
        Fluttertoast.showToast(
          msg: '活动创建成功！',
          backgroundColor: Colors.green,
        );
        widget.onCreated();
        if (mounted) Navigator.pop(context);
      } else {
        Fluttertoast.showToast(
          msg: res.data['message'] ?? '创建失败',
          backgroundColor: Colors.red,
          toastLength: Toast.LENGTH_LONG,
        );
      }
    } on DioException catch (e) {
      final msg = e.response?.data?['message'] ?? '网络异常，请重试';
      Fluttertoast.showToast(
        msg: msg,
        backgroundColor: Colors.red,
        toastLength: Toast.LENGTH_LONG,
      );
    } catch (e) {
      Fluttertoast.showToast(
        msg: '创建失败，请重试',
        backgroundColor: Colors.red,
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }
}

// ==================== 活动详情页 ====================

class _EphemeralDishDetailPage extends StatelessWidget {
  final Map<String, dynamic> activity;

  const _EphemeralDishDetailPage({required this.activity});

  static const Color _purple = Color(0xFF9B59B6);

  String _formatTimestamp(int ts) {
    if (ts == 0) return '--';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')} '
        '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
  }

  Map<String, dynamic> _getStatusConfig(String status) {
    switch (status) {
      case 'pending':
        return {'label': '待开始', 'color': Colors.orange};
      case 'active':
        return {'label': '进行中', 'color': _purple};
      case 'ended_sold':
        return {'label': '已售罄', 'color': Colors.red};
      case 'ended_time':
        return {'label': '已结束', 'color': Colors.grey};
      default:
        return {'label': '未知', 'color': Colors.grey};
    }
  }

  @override
  Widget build(BuildContext context) {
    final status = activity['status'] as String? ?? 'pending';
    final statusConfig = _getStatusConfig(status);
    final hasStock = activity['stock'] != null;
    final hasEndTime = activity['end_time'] != null;
    final stock = activity['stock'] as int? ?? 0;
    final stockUsed = activity['stock_used'] as int? ?? 0;
    final stockRemaining = activity['stock_remaining'] as int?;
    final startTime = activity['start_time'] as int? ?? 0;
    final endTime = activity['end_time'] as int? ?? 0;
    final dishName = activity['dish_name'] as String? ?? '未知菜品';
    final dishPrice = activity['dish_price']?.toString() ?? '--';

    final double progress = hasStock && stock > 0 ? stockUsed / stock : 0.0;
    final double progressPct = progress * 100;
    final bool nearSoldOut = hasStock &&
        stock > 0 &&
        (stockRemaining ?? 0) <= (stock * 0.1).ceil() &&
        (stockRemaining ?? 0) > 0;
    final bool soldOut = hasStock &&
        (stockRemaining ?? 0) == 0 &&
        (status == 'active' || status == 'ended_sold');

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '活动详情',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 菜品信息卡
            _buildDishCard(dishName, dishPrice, status, statusConfig),
            SizedBox(height: 16.h),
            // 库存销售卡
            if (hasStock)
              _buildStockCard(stock, stockUsed, stockRemaining ?? 0, progress,
                  progressPct, nearSoldOut, soldOut,
                  perCustomerLimit: activity['per_customer_limit'] as int? ?? 1)
            else
              _buildUnlimitedStockCard(stockUsed,
                  perCustomerLimit:
                      activity['per_customer_limit'] as int? ?? 1),
            SizedBox(height: 16.h),
            // 时间信息卡
            _buildTimeCard(startTime, hasEndTime ? endTime : null, status),
            SizedBox(height: 16.h),
            // 结束原因卡
            if (status == 'ended_sold' || status == 'ended_time')
              _buildEndReasonCard(status),
          ],
        ),
      ),
    );
  }

  Widget _buildDishCard(String dishName, String dishPrice, String status,
      Map<String, dynamic> statusConfig) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 48.w,
            height: 48.w,
            decoration: BoxDecoration(
              color: _purple.withOpacity(0.1),
              borderRadius: BorderRadius.circular(10.r),
            ),
            child: Icon(Icons.restaurant_menu, color: _purple, size: 24.w),
          ),
          SizedBox(width: 14.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(dishName,
                    style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87)),
                SizedBox(height: 4.h),
                Text('原价：¥$dishPrice',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
            decoration: BoxDecoration(
              color: (statusConfig['color'] as Color).withOpacity(0.1),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text(
              statusConfig['label'] as String,
              style: TextStyle(
                  fontSize: 12.sp,
                  color: statusConfig['color'] as Color,
                  fontWeight: FontWeight.w600),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStockCard(int stock, int stockUsed, int stockRemaining,
      double progress, double progressPct, bool nearSoldOut, bool soldOut,
      {int perCustomerLimit = 1}) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2, size: 16.w, color: _purple),
              SizedBox(width: 6.w),
              Text('库存与销售',
                  style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
            ],
          ),
          SizedBox(height: 16.h),
          // 三列数据
          Row(
            children: [
              _buildStatBox('总库存', '$stock 份', Colors.black87),
              _buildStatBox('已售出', '$stockUsed 份', _purple),
              _buildStatBox(
                  '剩余',
                  '$stockRemaining 份',
                  soldOut
                      ? Colors.red
                      : (nearSoldOut ? Colors.orange : Colors.green)),
            ],
          ),
          SizedBox(height: 12.h),
          // 每人限购
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: _purple.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Row(
              children: [
                Icon(Icons.person_outline, size: 16.w, color: _purple),
                SizedBox(width: 6.w),
                Text('每人限购',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey[700])),
                const Spacer(),
                Text(
                  '$perCustomerLimit 份/人',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: _purple,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 16.h),
          // 进度条
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text('售卖进度',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[500])),
              Text(
                '${progressPct.toStringAsFixed(1)}%',
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: soldOut
                      ? Colors.red
                      : (progressPct >= 90 ? Colors.orange : _purple),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          ClipRRect(
            borderRadius: BorderRadius.circular(6.r),
            child: LinearProgressIndicator(
              value: progress,
              backgroundColor: Colors.grey[200],
              valueColor: AlwaysStoppedAnimation<Color>(
                soldOut
                    ? Colors.red
                    : (progressPct >= 90 ? Colors.orange : _purple),
              ),
              minHeight: 10.h,
            ),
          ),
          SizedBox(height: 12.h),
          // 状态提示
          if (soldOut)
            _buildAlertBanner(Icons.remove_shopping_cart, '已售罄', Colors.red)
          else if (nearSoldOut)
            _buildAlertBanner(Icons.warning_amber_rounded,
                '库存即将售罄，仅剩 $stockRemaining 份', Colors.orange)
          else
            _buildAlertBanner(Icons.check_circle_outline,
                '库存充足，剩余 $stockRemaining 份', Colors.green),
        ],
      ),
    );
  }

  Widget _buildUnlimitedStockCard(int stockUsed, {int perCustomerLimit = 1}) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.inventory_2, size: 16.w, color: _purple),
              SizedBox(width: 6.w),
              Text('销售统计',
                  style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
              const Spacer(),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                decoration: BoxDecoration(
                  color: Colors.blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(10.r),
                ),
                child: Text('不限量',
                    style: TextStyle(
                        fontSize: 11.sp,
                        color: Colors.blue,
                        fontWeight: FontWeight.w500)),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Row(
            children: [
              _buildStatBox('已售出', '$stockUsed 份', _purple),
              _buildStatBox('库存上限', '不限量', Colors.blue),
            ],
          ),
          SizedBox(height: 12.h),
          // 每人限购
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: _purple.withOpacity(0.06),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Row(
              children: [
                Icon(Icons.person_outline, size: 16.w, color: _purple),
                SizedBox(width: 6.w),
                Text('每人限购',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey[700])),
                const Spacer(),
                Text(
                  '$perCustomerLimit 份/人',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.bold,
                    color: _purple,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          _buildAlertBanner(Icons.all_inclusive, '不限量模式：售罄为止', Colors.blue),
        ],
      ),
    );
  }

  Widget _buildStatBox(String label, String value, Color valueColor) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: valueColor)),
          SizedBox(height: 4.h),
          Text(label,
              style: TextStyle(fontSize: 12.sp, color: Colors.grey[500])),
        ],
      ),
    );
  }

  Widget _buildAlertBanner(IconData icon, String text, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Row(
        children: [
          Icon(icon, size: 16.w, color: color),
          SizedBox(width: 8.w),
          Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 13.sp,
                      color: color,
                      fontWeight: FontWeight.w500))),
        ],
      ),
    );
  }

  Widget _buildTimeCard(int startTime, int? endTime, String status) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 8,
              offset: const Offset(0, 2))
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule, size: 16.w, color: _purple),
              SizedBox(width: 6.w),
              Text('活动时间',
                  style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87)),
            ],
          ),
          SizedBox(height: 14.h),
          _buildTimeRow(Icons.play_arrow, '开始时间', _formatTimestamp(startTime),
              Colors.green),
          SizedBox(height: 10.h),
          _buildTimeRow(
              Icons.stop,
              '结束时间',
              endTime != null ? _formatTimestamp(endTime) : '售罄为止（不限时间）',
              Colors.red[400]!),
          if (status == 'active') ...[
            SizedBox(height: 14.h),
            _buildAlertBanner(Icons.timelapse, '活动进行中', _purple),
          ],
        ],
      ),
    );
  }

  Widget _buildTimeRow(
      IconData icon, String label, String value, Color iconColor) {
    return Row(
      children: [
        Icon(icon, size: 16.w, color: iconColor),
        SizedBox(width: 8.w),
        Text('$label：',
            style: TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
        Expanded(
            child: Text(value,
                style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500))),
      ],
    );
  }

  Widget _buildEndReasonCard(String status) {
    final isSold = status == 'ended_sold';
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: isSold
            ? Colors.green.withOpacity(0.05)
            : Colors.grey.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
            color: isSold
                ? Colors.green.withOpacity(0.2)
                : Colors.grey.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Icon(isSold ? Icons.local_fire_department : Icons.timer_off,
              size: 24.w, color: isSold ? Colors.green : Colors.grey),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(isSold ? '活动圆满结束' : '活动到期结束',
                    style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: isSold ? Colors.green : Colors.grey[700])),
                SizedBox(height: 4.h),
                Text(isSold ? '库存已全部售出，本次昙花一现大获成功！' : '活动时间已到，本次昙花一现已结束。',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey[600])),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

// ==================== 滚轮时间选择器底部弹窗（CupertinoPicker风格）====================

class _ScrollTimePickerSheet extends StatefulWidget {
  final int initialHour;
  final int initialMinute;

  const _ScrollTimePickerSheet({
    required this.initialHour,
    required this.initialMinute,
  });

  @override
  State<_ScrollTimePickerSheet> createState() => _ScrollTimePickerSheetState();
}

class _ScrollTimePickerSheetState extends State<_ScrollTimePickerSheet> {
  static const Color _purple = Color(0xFF9B59B6);

  late FixedExtentScrollController _hourCtrl;
  late FixedExtentScrollController _minuteCtrl;

  late int _selectedHour;
  late int _selectedMinute;

  @override
  void initState() {
    super.initState();
    _selectedHour = widget.initialHour;
    _selectedMinute = widget.initialMinute;
    _hourCtrl = FixedExtentScrollController(initialItem: widget.initialHour);
    _minuteCtrl =
        FixedExtentScrollController(initialItem: widget.initialMinute);
  }

  @override
  void dispose() {
    _hourCtrl.dispose();
    _minuteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.4,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      child: Column(
        children: [
          // 顶部操作栏
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            decoration: BoxDecoration(
              border: Border(
                  bottom: BorderSide(color: Colors.grey[200]!, width: 1)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Icon(Icons.close, size: 24.sp, color: Colors.black87),
                ),
                Column(
                  children: [
                    Text(
                      '${_selectedHour.toString().padLeft(2, '0')}:${_selectedMinute.toString().padLeft(2, '0')}',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () => Navigator.pop(context, {
                    'hour': _selectedHour,
                    'minute': _selectedMinute,
                  }),
                  child: Text(
                    '确认',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: _purple,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // 滚轮区
          Expanded(
            child: Row(
              children: [
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _hourCtrl,
                    itemExtent: 40.h,
                    onSelectedItemChanged: (i) =>
                        setState(() => _selectedHour = i),
                    children: List.generate(
                      24,
                      (i) => Center(
                        child: Text(
                          '${i.toString().padLeft(2, '0')}时',
                          style: TextStyle(fontSize: 18.sp),
                        ),
                      ),
                    ),
                  ),
                ),
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _minuteCtrl,
                    itemExtent: 40.h,
                    onSelectedItemChanged: (i) =>
                        setState(() => _selectedMinute = i),
                    children: List.generate(
                      60,
                      (i) => Center(
                        child: Text(
                          '${i.toString().padLeft(2, '0')}分',
                          style: TextStyle(fontSize: 18.sp),
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }
}

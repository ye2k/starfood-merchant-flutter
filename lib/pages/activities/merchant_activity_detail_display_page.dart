import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../controllers/activity_controller.dart';
import '../../services/activity_service.dart';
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
  final ActivityService _activityService = ActivityService();

  // 状态管理
  Map<String, dynamic> _currentActivity = {};
  bool _isLoading = false;
  bool get isParticipating =>
      (_currentActivity['isParticipating'] as bool?) == true ||
      (_currentActivity['has_surprise_participation'] as bool?) == true ||
      _currentActivity.isEmpty;

  // 活动菜品（仅今天不买单使用）
  List<Map<String, dynamic>> _activityDishes = [];
  bool _isLoadingDishes = false;

  // 限量变更日志
  List<Map<String, dynamic>> _quotaChangeLogs = [];
  int _quotaLimit = 0;
  int _quotaUsed = 0;
  bool _isLoadingQuota = false;

  // 连续参加状态（黑月八号等周期性活动）
  bool _autoRenew = true;
  bool _isTogglingAutoRenew = false;

  // 判断是否是今天不买单活动
  bool get _isFreeBillActivity {
    final id = widget.activity['id'];
    return id == 'today_nopay' || id == 'free_bill';
  }

  @override
  void initState() {
    super.initState();
    // 使用传入的activity数据作为初始数据
    _currentActivity = Map<String, dynamic>.from(widget.activity);
    // 立即获取最新的活动详情数据
    _fetchActivityDetail();
    // 如果是今天不买单活动，加载菜品和限量信息
    if (_isFreeBillActivity) {
      _loadActivityDishes();
      _loadQuotaInfo();
    }
  }

  /// 获取活动详情数据
  Future<void> _fetchActivityDetail() async {
    if (_isLoading) return;

    setState(() {
      _isLoading = true;
    });

    try {
      final activityId = widget.activity['id'];
      if (activityId == null) return;

      print('🔍 [活动详情] 正在获取活动数据: $activityId');

      // ActivityService现在接受字符串类型的activityType
      final response =
          await _activityService.getActivityDetail(activityId.toString());

      if (response.statusCode == 200 && response.data != null) {
        final responseData = response.data;
        if (responseData['success'] == true && responseData['data'] != null) {
          setState(() {
            _currentActivity = Map<String, dynamic>.from(responseData['data']);
            _autoRenew = (_currentActivity['auto_renew'] as bool?) ?? true;
          });
          print('✅ [活动详情] 数据获取成功');

          // 检查是否有quotaStats数据
          if (_currentActivity['quotaStats'] != null) {
            print('📊 [活动详情] 名额统计数据: ${_currentActivity['quotaStats']}');
          }
        } else {
          print('❌ [活动详情] 获取失败: ${responseData['message']}');
        }
      } else {
        print('❌ [活动详情] 请求失败: ${response.statusCode}');
      }
    } catch (e) {
      print('❌ [活动详情] 获取异常: $e');
    } finally {
      if (mounted) {
        setState(() {
          _isLoading = false;
        });
      }
    }
  }

  /// 加载活动菜品
  Future<void> _loadActivityDishes() async {
    setState(() => _isLoadingDishes = true);
    try {
      final response = await _activityService.getFreeBillDishes();
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data['data'];
        if (data != null && data['dishes'] != null) {
          setState(() {
            _activityDishes = List<Map<String, dynamic>>.from(data['dishes']);
          });
          print('🍽️ [活动菜品] 加载成功: ${_activityDishes.length} 道');
        }
      }
    } catch (e) {
      print('❌ [活动菜品] 加载失败: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingDishes = false);
      }
    }
  }

  /// 加载限量信息和变更日志
  Future<void> _loadQuotaInfo() async {
    setState(() => _isLoadingQuota = true);
    try {
      final response = await _activityService.getQuotaInfo();
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data['data'];
        if (data != null) {
          setState(() {
            _quotaLimit = data['quota_limit'] ?? 0;
            _quotaUsed = data['quota_used'] ?? 0;
            _quotaChangeLogs =
                List<Map<String, dynamic>>.from(data['change_logs'] ?? []);
          });
          print(
              '📊 [限量信息] 限量: $_quotaLimit, 已售: $_quotaUsed, 日志: ${_quotaChangeLogs.length}条');
        }
      }
    } catch (e) {
      print('❌ [限量信息] 加载失败: $e');
    } finally {
      if (mounted) {
        setState(() => _isLoadingQuota = false);
      }
    }
  }

  /// 显示修改限量弹窗
  void _showModifyQuotaDialog() {
    final controller = TextEditingController(text: _quotaLimit.toString());

    showDialog(
      context: context,
      builder: (ctx) {
        return AlertDialog(
          title: Text('修改限量',
              style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w600)),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 当前状态提示
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: Colors.blue.shade50,
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '当前已售 $_quotaUsed / 原限量 $_quotaLimit',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.blue.shade700,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      '剩余 ${_quotaLimit - _quotaUsed} 份可用',
                      style: TextStyle(
                          fontSize: 12.sp, color: Colors.blue.shade600),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),
              Text('新的限量数量',
                  style:
                      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500)),
              SizedBox(height: 8.h),
              TextField(
                controller: controller,
                keyboardType: TextInputType.number,
                decoration: InputDecoration(
                  hintText: '输入新的限量数量',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r)),
                  contentPadding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
                  suffixText: '份',
                ),
                style: TextStyle(fontSize: 16.sp),
              ),
              SizedBox(height: 8.h),
              // 动态提示
              StatefulBuilder(
                builder: (context, setInnerState) {
                  controller.addListener(() => setInnerState(() {}));
                  final newVal = int.tryParse(controller.text) ?? 0;
                  final diff = newVal - _quotaLimit;
                  if (controller.text.isEmpty) return const SizedBox.shrink();
                  if (diff <= 0) {
                    return Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: Colors.red.shade50,
                        borderRadius: BorderRadius.circular(6.r),
                      ),
                      child: Text(
                        '新限量必须大于当前限量($_quotaLimit)',
                        style: TextStyle(
                            fontSize: 12.sp, color: Colors.red.shade700),
                      ),
                    );
                  }
                  return Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(6.r),
                    ),
                    child: Text(
                      '修改为 $newVal 后，将新增 $diff 份库存',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.green.shade700,
                      ),
                    ),
                  );
                },
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: Text('取消', style: TextStyle(color: Colors.grey[600])),
            ),
            ElevatedButton(
              onPressed: () async {
                final newQuota = int.tryParse(controller.text);
                if (newQuota == null || newQuota < 1) {
                  Fluttertoast.showToast(msg: '请输入有效的限量数量');
                  return;
                }
                if (newQuota <= _quotaLimit) {
                  Fluttertoast.showToast(msg: '新限量必须大于当前限量($_quotaLimit)');
                  return;
                }
                Navigator.pop(ctx);
                await _doModifyQuota(newQuota);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
              ),
              child: const Text('确认修改'),
            ),
          ],
        );
      },
    );
  }

  /// 执行修改限量
  Future<void> _doModifyQuota(int newQuota) async {
    try {
      final response = await _activityService.modifyQuota(newQuota);
      if (response.statusCode == 200 && response.data != null) {
        final data = response.data['data'];
        if (data != null) {
          setState(() {
            _quotaLimit = data['quota_limit'] ?? newQuota;
            _quotaUsed = data['quota_used'] ?? _quotaUsed;
            _quotaChangeLogs =
                List<Map<String, dynamic>>.from(data['change_logs'] ?? []);
          });
        }
        Fluttertoast.showToast(msg: response.data['message'] ?? '修改成功');
        // 刷新活动详情以同步quotaStats
        _fetchActivityDetail();
      }
    } catch (e) {
      print('❌ [限量修改] 失败: $e');
      String msg = '修改失败';
      if (e is DioException && e.response?.data != null) {
        msg = e.response!.data['message'] ?? msg;
      }
      Fluttertoast.showToast(msg: msg);
    }
  }

  /// 刷新活动数据
  Future<void> _refreshActivityData() async {
    await _fetchActivityDetail();
    if (_isFreeBillActivity) {
      await _loadActivityDishes();
      await _loadQuotaInfo();
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity =
        _currentActivity.isNotEmpty ? _currentActivity : widget.activity;
    final Color themeColor = _parseColor(activity['color']);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('活动详情1'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: _refreshActivityData,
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

            // 今天不买单活动专属：活动菜品展示
            if (_isFreeBillActivity) ...[
              SizedBox(height: 12.h),
              _buildFreeBillDishesDisplayCard(),
            ],

            SizedBox(height: 60.h), // 底部按钮空间
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomButton(themeColor),
    );
  }

  /// 构建状态概览卡片
  Widget _buildStatusCard(Color themeColor) {
    final activity =
        _currentActivity.isNotEmpty ? _currentActivity : widget.activity;
    final String activityId = activity['id'] ?? '';

    // 黑月八号特殊处理
    if (activityId == 'black_eighth') {
      return _buildBlackFifthStatusCard(themeColor);
    }

    // 今天不买单活动特殊处理
    if (activityId == 'free_bill' || activityId == 'today_nopay') {
      return _buildFreeBillStatusCard(themeColor);
    }

    // 其他活动的默认状态卡片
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

  /// 构建黑月八号专用状态卡片
  Widget _buildBlackFifthStatusCard(Color themeColor) {
    final activity = widget.activity;
    final String phase = activity['activityPhase'] ?? 'registration';
    final String phaseDisplay = activity['activityPhaseDisplay'] ?? '报名进行中';
    final Color phaseColor = _getPhaseColor(phase);

    IconData statusIcon;
    String statusText;
    String statusDetail;

    switch (phase) {
      case 'registration':
        statusIcon = Icons.access_time;
        statusText = isParticipating ? '已报名，等待开始' : '报名进行中';
        statusDetail = isParticipating ? '等待活动开始' : '点击参与报名';
        break;
      case 'active':
        statusIcon = Icons.flash_on;
        statusText = isParticipating ? '活动进行中' : '活动进行中';
        statusDetail = '黑月八号正在进行！';
        break;
      case 'ended':
        statusIcon = Icons.event_busy;
        statusText = '当月已结束';
        statusDetail = '等待下月活动';
        break;
      default:
        statusIcon = Icons.help_outline;
        statusText = '状态未知';
        statusDetail = '';
    }

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [phaseColor, phaseColor.withOpacity(0.8)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: phaseColor.withOpacity(0.3),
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
              statusIcon,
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
                  statusText,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                if (statusDetail.isNotEmpty) ...[
                  SizedBox(height: 4.h),
                  Text(
                    statusDetail,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.white.withOpacity(0.8),
                    ),
                  ),
                ],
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
              phaseDisplay,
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
    final bool isBlackEighth = (activity['id'] ?? '') == 'black_eighth';
    final bool isSurpriseDinner = (activity['id'] ?? '') == 'surprise_dinner';
    final String? customDiscount = activity['custom_discount'] as String?;
    final String? customStartDate = activity['custom_start_date'] as String?;
    final String? customEndDate = activity['custom_end_date'] as String?;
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
          value: isSurpriseDinner
              ? (customDiscount != null ? '商家自设：$customDiscount' : '商家自设')
              : (activity['discount'] ?? '暂无'),
        ),
        Divider(height: 20.h, color: Colors.grey[200]),
        _buildDisplayItem(
          icon: Icons.schedule,
          label: '活动周期',
          value: isSurpriseDinner
              ? (customStartDate != null && customEndDate != null
                  ? '$customStartDate 至 $customEndDate'
                  : (customStartDate ?? '商家自定义'))
              : (activity['duration'] ?? '暂无'),
        ),
        if (activity['rules'] != null && !isSurpriseDinner) ...[
          Divider(height: 20.h, color: Colors.grey[200]),
          _buildRulesDisplayItem(activity['rules'].toString()),
        ],
        if (isSurpriseDinner && isParticipating && customDiscount != null) ...[
          Divider(height: 20.h, color: Colors.grey[200]),
          _buildDisplayItem(
            icon: Icons.info_outline,
            label: '活动说明',
            value: '顾客下单享受 $customDiscount 优惠，活动期间自动生效',
          ),
        ],
        if (isBlackEighth && isParticipating) ...[
          Divider(height: 20.h, color: Colors.grey[200]),
          _buildAutoRenewToggle(Colors.green),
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
                  '优惠由商家承担，平台提供流量支持3',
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
    } else if (activityType == 'black_eighth') {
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
                      '活动日期12',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      _getParticipationDateText(),
                      // '123',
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
                          _isLoadingQuota
                              ? '加载中...'
                              : '已启用，限量${_quotaLimit}份（已售${_quotaUsed}份）',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 修改按钮
                  InkWell(
                    onTap: _showModifyQuotaDialog,
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: themeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(20.r),
                        border: Border.all(color: themeColor.withOpacity(0.3)),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit, size: 14.w, color: themeColor),
                          SizedBox(width: 4.w),
                          Text(
                            '修改',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: themeColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
              // 变更历史记录
              if (_quotaChangeLogs.isNotEmpty) ...[
                SizedBox(height: 12.h),
                Divider(height: 1, color: Colors.grey.shade300),
                SizedBox(height: 12.h),
                Text(
                  '变更记录',
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
                SizedBox(height: 8.h),
                ..._quotaChangeLogs.take(5).map((log) {
                  final oldQ = log['old_quota'] ?? 0;
                  final newQ = log['new_quota'] ?? 0;
                  final change = log['change_amount'] ?? 0;
                  final ts = log['created_time'] ?? 0;
                  final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
                  final timeStr =
                      '${dt.hour.toString().padLeft(2, '0')}:${dt.minute.toString().padLeft(2, '0')}';
                  final dateStr = '${dt.month}/${dt.day}';
                  final usedAtChange = log['quota_used_at_change'] ?? 0;

                  return Padding(
                    padding: EdgeInsets.only(bottom: 6.h),
                    child: Row(
                      children: [
                        Icon(
                          change > 0
                              ? Icons.arrow_upward
                              : Icons.arrow_downward,
                          size: 14.w,
                          color: change > 0 ? Colors.green : Colors.orange,
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: Text(
                            '$oldQ → $newQ（${change > 0 ? '+' : ''}$change）',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.black87,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        Text(
                          '已售$usedAtChange',
                          style: TextStyle(
                              fontSize: 11.sp, color: Colors.grey[500]),
                        ),
                        SizedBox(width: 8.w),
                        Text(
                          '$dateStr $timeStr',
                          style: TextStyle(
                            fontSize: 11.sp,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
                if (_quotaChangeLogs.length > 5)
                  Padding(
                    padding: EdgeInsets.only(top: 4.h),
                    child: Text(
                      '共${_quotaChangeLogs.length}条记录，仅显示最近5条',
                      style:
                          TextStyle(fontSize: 11.sp, color: Colors.grey[400]),
                    ),
                  ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 家乡年夜饭时间显示（显示商家自定义折扣和日期）
  Widget _buildSurpriseDinnerTimeDisplay() {
    final activity =
        _currentActivity.isNotEmpty ? _currentActivity : widget.activity;
    final String? customDiscount = activity['custom_discount'] as String?;
    final String? customStartDate = activity['custom_start_date'] as String?;
    final String? customEndDate = activity['custom_end_date'] as String?;

    final String dateText = (customStartDate != null && customEndDate != null)
        ? '$customStartDate  →  $customEndDate'
        : (customStartDate ?? '商家自定义日期');
    final String discountText = customDiscount ?? '商家自设';

    return Column(
      children: [
        Container(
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
                child: Icon(Icons.celebration,
                    color: Colors.red.shade600, size: 20.w),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '家乡年夜饭活动时间',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.red.shade700,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      dateText,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.red.shade600,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        Container(
          padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: Colors.orange.shade50,
            borderRadius: BorderRadius.circular(10.r),
            border: Border.all(color: Colors.orange.shade200),
          ),
          child: Row(
            children: [
              Icon(Icons.local_offer,
                  color: Colors.orange.shade700, size: 18.w),
              SizedBox(width: 10.w),
              Text(
                '折扣：$discountText',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.orange.shade800,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 黑月八号时间显示
  Widget _buildBlackFifthTimeDisplay() {
    final activity =
        _currentActivity.isNotEmpty ? _currentActivity : widget.activity;
    final String phase = activity['activityPhase'] ?? 'registration';
    final String phaseDisplay = activity['activityPhaseDisplay'] ?? '报名进行中';
    final String statusMessage = activity['statusMessage'] ?? '每月8号活动';
    final Color phaseColor = _getPhaseColor(phase);

    return Column(
      children: [
        // 当前状态显示
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: phaseColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(color: phaseColor.withOpacity(0.3)),
          ),
          child: Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: phaseColor.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child:
                    Icon(Icons.nightlight_round, color: phaseColor, size: 20.w),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          '黑月八号',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        SizedBox(width: 8.w),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: phaseColor.withOpacity(0.2),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Text(
                            phaseDisplay,
                            style: TextStyle(
                              fontSize: 10.sp,
                              color: phaseColor,
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      statusMessage,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: phaseColor,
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

        // 活动规则说明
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
                  Icon(Icons.info_outline,
                      color: Colors.grey.shade600, size: 16.w),
                  SizedBox(width: 8.w),
                  Text(
                    '活动时间规则',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.grey.shade700,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              Text(
                '• 每月1日00:00开放报名\n• 每月7日23:59结束报名\n• 每月8日全天执行活动\n• 每月9日起显示"当月已结束"',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey.shade600,
                  height: 1.4,
                ),
              ),
            ],
          ),
        ),
      ],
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

  /// 构建活动菜品展示卡片（只读模式）
  Widget _buildFreeBillDishesDisplayCard() {
    return _buildDisplayCard(
      title: '活动套餐菜品',
      icon: Icons.restaurant_menu,
      color: Colors.green,
      children: [
        if (_isLoadingDishes)
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h),
              child: Column(
                children: [
                  SizedBox(
                    width: 24.w,
                    height: 24.w,
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    '加载菜品中...',
                    style: TextStyle(color: Colors.grey[500], fontSize: 13.sp),
                  ),
                ],
              ),
            ),
          )
        else if (_activityDishes.isEmpty)
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h),
              child: Column(
                children: [
                  Icon(Icons.restaurant, size: 48.w, color: Colors.grey[300]),
                  SizedBox(height: 8.h),
                  Text(
                    '暂无活动菜品',
                    style: TextStyle(color: Colors.grey[500], fontSize: 14.sp),
                  ),
                ],
              ),
            ),
          )
        else ...[
          // 菜品数量统计
          Container(
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Row(
              children: [
                Icon(Icons.check_circle,
                    color: Colors.green.shade700, size: 16.w),
                SizedBox(width: 6.w),
                Text(
                  '已设置 ${_activityDishes.length} 道活动菜品，用户不可修改',
                  style: TextStyle(
                    color: Colors.green.shade700,
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          // 菜品列表
          ..._activityDishes.asMap().entries.map((entry) {
            return _buildDishDisplayItem(entry.value, entry.key);
          }),
        ],
      ],
    );
  }

  /// 构建单个菜品展示项（只读）
  Widget _buildDishDisplayItem(Map<String, dynamic> dish, int index) {
    final imageUrl = dish['thumbnail_image'] ?? dish['image_url'] ?? '';

    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.grey.shade50,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey.shade200),
      ),
      child: Row(
        children: [
          // 菜品图片
          Container(
            width: 56.w,
            height: 56.w,
            decoration: BoxDecoration(
              color: Colors.grey[200],
              borderRadius: BorderRadius.circular(8.r),
              image: imageUrl.toString().isNotEmpty
                  ? DecorationImage(
                      image: NetworkImage(imageUrl.toString()),
                      fit: BoxFit.cover,
                    )
                  : null,
            ),
            child: imageUrl.toString().isEmpty
                ? Icon(Icons.restaurant, size: 24.w, color: Colors.grey[400])
                : null,
          ),
          SizedBox(width: 10.w),
          // 菜品信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dish['name'] ?? '',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                if (dish['description'] != null &&
                    dish['description'].toString().isNotEmpty)
                  Padding(
                    padding: EdgeInsets.only(top: 2.h),
                    child: Text(
                      dish['description'],
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                SizedBox(height: 4.h),
                Row(
                  children: [
                    Text(
                      'x${dish['quantity'] ?? 1}',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[700],
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (dish['original_price'] != null &&
                        dish['original_price'].toString() != '0' &&
                        dish['original_price'].toString() != '0.00')
                      Padding(
                        padding: EdgeInsets.only(left: 12.w),
                        child: Text(
                          '原价 ¥${dish['original_price']}',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[400],
                            decoration: TextDecoration.lineThrough,
                          ),
                        ),
                      ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建底部按钮
  Widget _buildBottomButton(Color themeColor) {
    final activity = widget.activity;
    final String activityId = activity['id'] ?? '';

    // 黑月八号特殊处理
    if (activityId == 'black_eighth') {
      return _buildBlackFifthBottomButton(themeColor);
    }

    // 其他活动的默认底部按钮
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
          // 操作按钮
          Row(
            children: [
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

  /// 构建黑月八号专用底部按钮
  Widget _buildBlackFifthBottomButton(Color themeColor) {
    final activity =
        _currentActivity.isNotEmpty ? _currentActivity : widget.activity;
    final String phase = activity['activityPhase'] ?? 'registration';
    final bool canRegister = activity['canRegister'] ?? true;
    final String statusMessage = activity['statusMessage'] ?? '';
    final Color phaseColor = _getPhaseColor(phase);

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
          // 状态提示信息
          if (statusMessage.isNotEmpty) ...[
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              margin: EdgeInsets.only(bottom: 16.h),
              decoration: BoxDecoration(
                color: phaseColor.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: phaseColor.withOpacity(0.3)),
              ),
              child: Row(
                children: [
                  Icon(Icons.info_outline, color: phaseColor, size: 20.w),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      statusMessage,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: phaseColor,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],

          // 根据不同阶段显示不同按钮
          _buildPhaseSpecificButtons(phase, canRegister, phaseColor),
        ],
      ),
    );
  }

  /// 根据活动阶段构建相应的按钮
  Widget _buildPhaseSpecificButtons(
      String phase, bool canRegister, Color phaseColor) {
    switch (phase) {
      case 'registration':
        // 报名阶段
        return Row(
          children: [
            if (isParticipating) ...[
              // 已报名状态
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: null,
                  icon: const Icon(Icons.check_circle),
                  label: const Text('已报名，等待开始'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green,
                    foregroundColor: Colors.white,
                    minimumSize: Size(0, 48.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                flex: 0,
                child: ElevatedButton(
                  onPressed: () => _showExitDialog(),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.grey.shade600,
                    foregroundColor: Colors.white,
                    minimumSize: Size(80.w, 48.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: const Text('取消报名'),
                ),
              ),
            ] else ...[
              // 未报名状态
              Expanded(
                child: ElevatedButton.icon(
                  onPressed: canRegister ? () => _joinActivity() : null,
                  icon: const Icon(Icons.how_to_reg),
                  label: const Text('立即报名'),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: canRegister ? phaseColor : Colors.grey,
                    foregroundColor: Colors.white,
                    minimumSize: Size(0, 48.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                ),
              ),
            ],
          ],
        );

      case 'active':
        // 活动进行阶段
        return Row(
          children: [
            Expanded(
              child: ElevatedButton.icon(
                onPressed: null,
                icon: const Icon(Icons.flash_on),
                label: const Text('活动进行中'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: phaseColor,
                  foregroundColor: Colors.white,
                  minimumSize: Size(0, 48.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
            ),
          ],
        );

      case 'ended':
        // 活动结束阶段：不显示按钮，只显示下月提示
        final activity =
            _currentActivity.isNotEmpty ? _currentActivity : widget.activity;
        final nextPhaseDate = activity['nextPhaseDate'] ?? '下月1日';
        return Container(
          padding: EdgeInsets.symmetric(vertical: 12.h, horizontal: 16.w),
          decoration: BoxDecoration(
            color: Colors.grey.shade100,
            borderRadius: BorderRadius.circular(12.r),
          ),
          child: Row(
            children: [
              Icon(Icons.event_available,
                  color: Colors.grey.shade500, size: 18.w),
              SizedBox(width: 10.w),
              Text(
                '下月报名将于 $nextPhaseDate 开始',
                style: TextStyle(fontSize: 13.sp, color: Colors.grey.shade600),
              ),
            ],
          ),
        );

      default:
        // 默认按钮
        return Row(
          children: [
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
        );
    }
  }

  /// 参与活动
  void _joinActivity() async {
    try {
      if (widget.controller != null) {
        final activityId = widget.activity['activity_id'];
        if (activityId != null) {
          final success = await widget.controller!.joinActivity(activityId);
          if (success) {
            // 更新本地状态
            setState(() {
              widget.activity['isParticipating'] = true;
            });
            Fluttertoast.showToast(msg: '报名成功！等待活动开始');
          }
        } else {
          Fluttertoast.showToast(msg: '活动ID不存在');
        }
      } else {
        Fluttertoast.showToast(msg: '无法连接到活动服务');
      }
    } catch (e) {
      print('❌ [DetailDisplay] 参与活动失败: $e');
      Fluttertoast.showToast(msg: '参与活动失败，请稍后重试');
    }
  }

  /// 构建连续参加开关（黑月八号专属）
  Widget _buildAutoRenewToggle(Color accentColor) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 4.w, vertical: 8.h),
      child: Row(
        children: [
          Icon(Icons.autorenew, color: accentColor, size: 20.w),
          SizedBox(width: 10.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '连续参加',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                Text(
                  _autoRenew ? '每月自动参加，无需手动开启' : '已关闭，需每月手动报名',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey.shade600,
                  ),
                ),
              ],
            ),
          ),
          _isTogglingAutoRenew
              ? SizedBox(
                  width: 24.w,
                  height: 24.w,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: accentColor,
                  ),
                )
              : Switch(
                  value: _autoRenew,
                  activeColor: Colors.green,
                  onChanged: (val) => _toggleAutoRenew(val),
                ),
        ],
      ),
    );
  }

  /// 切换连续参加状态
  Future<void> _toggleAutoRenew(bool value) async {
    final activityType = widget.activity['id'] ?? '';
    setState(() => _isTogglingAutoRenew = true);
    try {
      final response =
          await _activityService.toggleAutoRenew(activityType, value);
      if (response.statusCode == 200) {
        setState(() => _autoRenew = value);
        Fluttertoast.showToast(
          msg: value ? '已开启连续参加' : '已关闭连续参加',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
        );
      } else {
        Fluttertoast.showToast(msg: '设置失败，请重试');
      }
    } catch (e) {
      print('❌ [连续参加] 切换失败: $e');
      Fluttertoast.showToast(msg: '操作失败，请稍后重试');
    } finally {
      if (mounted) setState(() => _isTogglingAutoRenew = false);
    }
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

  Color _getPhaseColor(String? phase) {
    switch (phase) {
      case 'registration':
        return Colors.blue;
      case 'active':
        return Colors.green;
      case 'ended':
        return Colors.grey;
      default:
        return Colors.grey;
    }
  }

  /// 构建今天不买单活动的状态卡片
  Widget _buildFreeBillStatusCard(Color themeColor) {
    final activity =
        _currentActivity.isNotEmpty ? _currentActivity : widget.activity;
    final quotaStats = activity['quotaStats'] as Map<String, dynamic>?;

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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题行
          Row(
            children: [
              Container(
                padding: EdgeInsets.all(8.w),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Icon(
                  Icons.celebration,
                  color: Colors.white,
                  size: 24.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '今天不买单活动',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                    ),
                    Text(
                      '名额使用情况1',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.white.withOpacity(0.8),
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(15.r),
                ),
                child: Text(
                  '进行中',
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ],
          ),

          SizedBox(height: 16.h),

          // 名额统计信息
          if (quotaStats != null) ...[
            _buildQuotaStatsGrid(quotaStats),
            SizedBox(height: 12.h),
            _buildQuotaProgressBar(quotaStats, themeColor),
          ] else ...[
            // 加载失败或数据不可用时的占位符
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Row(
                children: [
                  Icon(
                    Icons.error_outline,
                    color: Colors.white.withOpacity(0.7),
                    size: 16.sp,
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    '名额数据加载中...',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.white.withOpacity(0.7),
                    ),
                  ),
                ],
              ),
            ),
          ]
        ],
      ),
    );
  }

  /// 构建名额统计网格
  Widget _buildQuotaStatsGrid(Map<String, dynamic> quotaStats) {
    final quotaLimit = quotaStats['quota_limit'] ?? 0;
    final usedQuota = quotaStats['used_quota'] ?? 0;
    final reservedCount = quotaStats['reserved_count'] ?? 0; // 未核销
    final verifiedCount = quotaStats['verified_count'] ?? 0; // 已核销
    final expiredCount = quotaStats['expired_count'] ?? 0; // 已过期

    return Column(
      children: [
        // 第一行：限量、已使用、剩余
        Row(
          children: [
            Expanded(
              child: _buildStatItem(
                  '限量', quotaLimit.toString(), '总名额', Icons.inventory),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _buildStatItem(
                  '已使用', usedQuota.toString(), '已分配', Icons.people),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _buildStatItem('剩余', (quotaLimit - usedQuota).toString(),
                  '可用', Icons.access_time),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        // 第二行：未核销、已核销、已过期
        Row(
          children: [
            Expanded(
              child: _buildStatItem('未核销', reservedCount.toString(), '待确认',
                  Icons.pending_actions),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _buildStatItem(
                  '已核销', verifiedCount.toString(), '已完成', Icons.check_circle),
            ),
            SizedBox(width: 8.w),
            Expanded(
              child: _buildStatItem(
                  '已过期', expiredCount.toString(), '已作废', Icons.cancel,
                  isExpired: true),
            ),
          ],
        ),
      ],
    );
  }

  /// 构建单个统计项
  Widget _buildStatItem(
      String title, String value, String subtitle, IconData icon,
      {bool isExpired = false}) {
    return Container(
      padding: EdgeInsets.all(8.w),
      decoration: BoxDecoration(
        color: isExpired
            ? Colors.red.withOpacity(0.2) // 过期订单用红色背景
            : Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(8.r),
        border: isExpired
            ? Border.all(color: Colors.red.withOpacity(0.3), width: 1)
            : null,
      ),
      child: Column(
        children: [
          Icon(
            icon,
            color: isExpired ? Colors.red[100] : Colors.white,
            size: 16.sp,
          ),
          SizedBox(height: 4.h),
          Text(
            value,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
              color: isExpired ? Colors.red[100] : Colors.white,
            ),
          ),
          Text(
            title,
            style: TextStyle(
              fontSize: 10.sp,
              color: isExpired
                  ? Colors.red[100]?.withOpacity(0.8)
                  : Colors.white.withOpacity(0.8),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建名额进度条
  Widget _buildQuotaProgressBar(
      Map<String, dynamic> quotaStats, Color themeColor) {
    final quotaLimit = quotaStats['quota_limit'] ?? 0;
    final usedQuota = quotaStats['used_quota'] ?? 0;
    final availableQuota = quotaStats['available_quota'] ?? 0;

    final double usageRate = quotaLimit > 0 ? (usedQuota / quotaLimit) : 0.0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '使用进度',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.white.withOpacity(0.9),
                fontWeight: FontWeight.w500,
              ),
            ),
            Text(
              '剩余 $availableQuota 个名额',
              style: TextStyle(
                fontSize: 11.sp,
                color: Colors.white.withOpacity(0.8),
              ),
            ),
          ],
        ),
        SizedBox(height: 6.h),
        Container(
          height: 8.h,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(0.2),
            borderRadius: BorderRadius.circular(4.r),
          ),
          child: FractionallySizedBox(
            widthFactor: usageRate.clamp(0.0, 1.0),
            alignment: Alignment.centerLeft,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(4.r),
              ),
            ),
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          '${(usageRate * 100).toStringAsFixed(1)}% 已使用 ($usedQuota/$quotaLimit)',
          style: TextStyle(
            fontSize: 10.sp,
            color: Colors.white.withOpacity(0.7),
          ),
        ),
      ],
    );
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
    ];

    return timeRequiredTypes
        .any((type) => activityType == type || activityType.contains(type));
  }

  /// 获取商家参与日期文本
  String _getParticipationDateText() {
    final activity =
        _currentActivity.isNotEmpty ? _currentActivity : widget.activity;

    // 检查是否有参与信息
    final participationInfo =
        activity['participationInfo'] as Map<String, dynamic>?;
    if (participationInfo != null && participationInfo['joined_at'] != null) {
      try {
        // 从参与信息中获取加入时间
        final joinedAt = participationInfo['joined_at'];
        DateTime participationDate;

        if (joinedAt is String) {
          // 如果是字符串格式的时间戳或日期
          if (RegExp(r'^\d+$').hasMatch(joinedAt)) {
            // 纯数字，当作时间戳处理
            participationDate =
                DateTime.fromMillisecondsSinceEpoch(int.parse(joinedAt) * 1000);
          } else {
            // 尝试解析日期字符串
            participationDate = DateTime.parse(joinedAt);
          }
        } else if (joinedAt is int) {
          // 如果是整数时间戳
          participationDate =
              DateTime.fromMillisecondsSinceEpoch(joinedAt * 1000);
        } else {
          throw Exception('无法识别的日期格式: $joinedAt');
        }

        // 格式化为中文日期
        return '${participationDate.year}年${participationDate.month}月${participationDate.day}日';
      } catch (e) {
        print('❌ [日期格式化] 解析参与日期失败: $e');
        return '日期解析失败';
      }
    }

    // 如果没有参与信息，显示今天的日期作为默认值
    final now = DateTime.now();
    return '${now.year}年${now.month}月${now.day}日';
  }
}

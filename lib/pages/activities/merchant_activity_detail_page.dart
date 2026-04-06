import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../controllers/activity_controller.dart';
import '../../services/activity_service.dart';
import 'merchant_activity_detail_display_page.dart';
import 'activity_dish_select_page.dart';

/// 商家活动详情页面（编辑模式）
/// 用于配置未参与的活动信息，提供参与功能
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
  bool isParticipating = false; // 编辑模式默认为未参与
  final ActivityService _activityService = ActivityService();

  // 活动菜品列表（仅今天不买单使用）
  List<Map<String, dynamic>> _activityDishes = [];
  bool _isSavingDishes = false;

  // 判断是否是今天不买单活动
  bool get _isFreeBillActivity {
    final id = widget.activity['id'];
    return id == 'today_nopay' || id == 'free_bill';
  }

  // 时间选择相关状态
  DateTime? selectedStartDate;
  DateTime? selectedEndDate;
  List<DateTime> selectedDates = [];

  // 限量相关状态（用于“今天不买单”活动）
  bool quotaEnabled = true; // 默认启用限量
  int quotaLimit = 100; // 默认限量100份
  final TextEditingController _quotaController =
      TextEditingController(text: '100');

  // 家乡年夜饭商家自定义折扣（滑动条 1折～9.9折，每格 0.1）
  double _discountSliderValue = 8.0; // 默认 8.0 = 8折
  String _selectedDiscount = '8折';
  static const Map<String, double> _discountQuickPicks = {
    '7折': 7.0,
    '8折': 8.0,
    '8.5折': 8.5,
    '9折': 9.0,
  };

  String _formatDiscount(double v) {
    final rounded = (v * 10).round() / 10;
    if (rounded == rounded.truncateToDouble()) {
      return '${rounded.toInt()}折';
    }
    return '${rounded.toStringAsFixed(1)}折';
  }

  @override
  void initState() {
    super.initState();
    // 初始化参与状态，编辑模式通常是未参与的活动
    isParticipating = widget.activity['isParticipating'] ?? false;
    _initializeDefaultDates();
  }

  @override
  void dispose() {
    _quotaController.dispose();
    super.dispose();
  }

  void _initializeDefaultDates() {
    final activityType = widget.activity['id'];
    print(' [ActivityDetail] 初始化默认时间, activityType: $activityType');
    print(' [ActivityDetail] 完整activity数据: ${widget.activity}');

    if (activityType == 'black_eighth') {
      // 黑月八号：默认每月8号
      final now = DateTime.now();
      selectedStartDate = DateTime(now.year, now.month, 8);
      if (selectedStartDate!.isBefore(now)) {
        // 如果当月8号已过，设置为下个月8号
        final nextMonth = now.month == 12 ? 1 : now.month + 1;
        final nextYear = now.month == 12 ? now.year + 1 : now.year;
        selectedStartDate = DateTime(nextYear, nextMonth, 8);
      }
      selectedEndDate = selectedStartDate;
    } else if (activityType == 'surprise_dinner') {
      // 家乡年夜饭：由商家自主设定活动时间，默认不预填
    } else if (activityType == 'today_nopay' ||
        activityType == 'free_bill' ||
        activityType?.contains('nopay') == true ||
        activityType?.contains('free') == true) {
      // 今天不买单：默认今天
      final now = DateTime.now();
      selectedStartDate = DateTime(now.year, now.month, now.day);
      selectedEndDate = selectedStartDate;
    }
  }

  @override
  Widget build(BuildContext context) {
    final activity = widget.activity;
    final Color themeColor = _parseColor(activity['color']);

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('配置活动'),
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
            // 活动详情卡片
            _buildActivityDetailsCard(activity, themeColor),
            SizedBox(height: 12.h),

            // 时间设置卡片（根据活动类型显示）
            if (_needsTimeSelection(activity['id']))
              _buildTimeSettingCard(activity, themeColor),

            // 成本说明卡片
            _buildCostExplanationCard(activity),
            SizedBox(height: 12.h),

            // 今天不买单活动专属：活动菜品管理
            if (_isFreeBillActivity) ...[
              SizedBox(height: 12.h),
              _buildFreeBillDishesCard(themeColor),
            ],

            // 风险提示卡片
            _buildRiskWarningCard(),

            SizedBox(height: 60.h), // 底部按钮空间
          ],
        ),
      ),
      bottomNavigationBar: _buildBottomButton(themeColor),
    );
  }

  /// 构建活动详情卡片
  Widget _buildActivityDetailsCard(
      Map<String, dynamic> activity, Color themeColor) {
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
          activity['cost'] ?? '优惠由商家承担，平台提供流量支持2',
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
                  '优惠由商家承担，平台提供流量支持2',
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

  /// 构建时间设置卡片
  Widget _buildTimeSettingCard(
      Map<String, dynamic> activity, Color themeColor) {
    final activityType = activity['id'];

    return _buildDisplayCard(
      title: '时间设置',
      icon: Icons.access_time,
      color: themeColor,
      children: [
        _buildMainTimeSelector(activityType, themeColor),
      ],
    );
  }

  /// 构建活动菜品管理卡片（今天不买单专属）
  Widget _buildFreeBillDishesCard(Color themeColor) {
    return _buildDisplayCard(
      title: '活动套餐菜品',
      icon: Icons.restaurant_menu,
      color: Colors.green,
      children: [
        // 提示信息
        Container(
          padding: EdgeInsets.all(10.w),
          decoration: BoxDecoration(
            color: Colors.green.shade50,
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Row(
            children: [
              Icon(Icons.info_outline,
                  color: Colors.green.shade700, size: 16.w),
              SizedBox(width: 6.w),
              Expanded(
                child: Text(
                  '请设置活动当天提供的免费餐食套餐，套餐为固定菜品，用户不可修改',
                  style: TextStyle(
                    color: Colors.green.shade700,
                    fontSize: 12.sp,
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(height: 12.h),

        // 菜品列表
        if (_activityDishes.isEmpty)
          Center(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 20.h),
              child: Column(
                children: [
                  Icon(Icons.restaurant, size: 48.w, color: Colors.grey[300]),
                  SizedBox(height: 8.h),
                  Text(
                    '暂未添加活动菜品',
                    style: TextStyle(color: Colors.grey[500], fontSize: 14.sp),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    '点击下方按钮开始添加',
                    style: TextStyle(color: Colors.grey[400], fontSize: 12.sp),
                  ),
                ],
              ),
            ),
          )
        else
          ..._activityDishes.asMap().entries.map((entry) {
            return _buildDishItem(entry.value, entry.key);
          }),

        SizedBox(height: 12.h),

        // 添加菜品按钮 - 跳转到餐厅菜品选择页面
        SizedBox(
          width: double.infinity,
          child: OutlinedButton.icon(
            onPressed: () => _navigateToDishSelect(),
            icon: Icon(Icons.add, size: 18.w),
            label: Text('从菜单中选择菜品', style: TextStyle(fontSize: 14.sp)),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.green,
              side: BorderSide(color: Colors.green.shade300),
              padding: EdgeInsets.symmetric(vertical: 12.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8.r),
              ),
            ),
          ),
        ),

        // 已参与时显示保存按钮
        if (isParticipating && _activityDishes.isNotEmpty) ...[
          SizedBox(height: 8.h),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _isSavingDishes ? null : () => _saveActivityDishes(),
              icon: _isSavingDishes
                  ? SizedBox(
                      width: 16.w,
                      height: 16.w,
                      child: const CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                  : Icon(Icons.save, size: 18.w),
              label: Text(
                _isSavingDishes ? '保存中...' : '保存菜品设置',
                style: TextStyle(fontSize: 14.sp),
              ),
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green,
                foregroundColor: Colors.white,
                padding: EdgeInsets.symmetric(vertical: 12.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
            ),
          ),
        ],
      ],
    );
  }

  /// 构建单个菜品项
  Widget _buildDishItem(Map<String, dynamic> dish, int index) {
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
          // 删除
          IconButton(
            icon: Icon(Icons.delete_outline, size: 18.w, color: Colors.red),
            onPressed: () {
              setState(() => _activityDishes.removeAt(index));
            },
            padding: EdgeInsets.zero,
            constraints: BoxConstraints(minWidth: 32.w, minHeight: 32.w),
          ),
        ],
      ),
    );
  }

  /// 跳转到菜品选择页面（从餐厅现有菜品中选择）
  Future<void> _navigateToDishSelect() async {
    // 构建已添加的菜品数据（带id和quantity），用于回显选中状态
    final alreadySelected = _activityDishes
        .where((d) => d['dish_id'] != null)
        .map((d) => <String, dynamic>{
              'id': d['dish_id'].toString(),
              'quantity': d['quantity'] ?? 1,
            })
        .toList();

    final result = await Get.to<List<Map<String, dynamic>>>(
      () => ActivityDishSelectPage(alreadySelectedDishes: alreadySelected),
      transition: Transition.rightToLeft,
    );

    if (result != null && result.isNotEmpty) {
      // 用返回的完整选中列表替换当前菜品列表
      setState(() {
        _activityDishes.clear();
        for (int i = 0; i < result.length; i++) {
          final dish = result[i];
          _activityDishes.add({
            'dish_id': dish['id'],
            'name': dish['name'],
            'description': dish['description'] ?? '',
            'original_price': dish['price'] ?? 0,
            'image_url': dish['image_url'] ?? '',
            'thumbnail_image': dish['thumbnail_image'] ?? '',
            'quantity': dish['quantity'] ?? 1,
            'sort_order': i,
          });
        }
      });
      print('🍽️ [活动菜品] 更新菜品列表: ${result.length} 道');
    }
  }

  /// 添加/编辑菜品弹窗（用于编辑已添加菜品的数量等信息）
  void _showAddDishDialog({int? editIndex}) {
    final isEdit = editIndex != null;
    final existing = isEdit ? _activityDishes[editIndex] : <String, dynamic>{};

    final nameCtrl =
        TextEditingController(text: existing['name']?.toString() ?? '');
    final descCtrl =
        TextEditingController(text: existing['description']?.toString() ?? '');
    final priceCtrl = TextEditingController(
        text: (existing['original_price'] ?? '').toString());
    final qtyCtrl =
        TextEditingController(text: (existing['quantity'] ?? 1).toString());

    showDialog(
      context: context,
      builder: (ctx) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: EdgeInsets.all(20.w),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    isEdit ? '编辑菜品' : '添加活动菜品',
                    style:
                        TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
                  ),
                  SizedBox(height: 16.h),
                  // 菜品名称
                  TextField(
                    controller: nameCtrl,
                    decoration: InputDecoration(
                      labelText: '菜品名称 *',
                      hintText: '例如：宫保鸡丁',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                  ),
                  SizedBox(height: 12.h),
                  // 菜品描述
                  TextField(
                    controller: descCtrl,
                    decoration: InputDecoration(
                      labelText: '菜品描述',
                      hintText: '可选，简短描述',
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                    maxLines: 2,
                  ),
                  SizedBox(height: 12.h),
                  // 原价和数量
                  Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: priceCtrl,
                          keyboardType: const TextInputType.numberWithOptions(
                              decimal: true),
                          decoration: InputDecoration(
                            labelText: '原价（¥）',
                            hintText: '0.00',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r)),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: TextField(
                          controller: qtyCtrl,
                          keyboardType: TextInputType.number,
                          decoration: InputDecoration(
                            labelText: '数量',
                            hintText: '1',
                            border: OutlineInputBorder(
                                borderRadius: BorderRadius.circular(8.r)),
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 20.h),
                  Row(
                    children: [
                      Expanded(
                        child: TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          style: TextButton.styleFrom(
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.r),
                              side: BorderSide(color: Colors.grey.shade300),
                            ),
                          ),
                          child: const Text('取消'),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            final name = nameCtrl.text.trim();
                            if (name.isEmpty) {
                              Fluttertoast.showToast(msg: '菜品名称不能为空');
                              return;
                            }
                            final dishData = {
                              'name': name,
                              'description': descCtrl.text.trim(),
                              'original_price':
                                  double.tryParse(priceCtrl.text) ?? 0,
                              'quantity': int.tryParse(qtyCtrl.text) ?? 1,
                              'sort_order':
                                  isEdit ? editIndex : _activityDishes.length,
                            };
                            setState(() {
                              if (isEdit) {
                                _activityDishes[editIndex] = dishData;
                              } else {
                                _activityDishes.add(dishData);
                              }
                            });
                            Navigator.pop(ctx);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8.r)),
                          ),
                          child: Text(isEdit ? '保存修改' : '添加'),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  /// 保存活动菜品到服务端
  Future<void> _saveActivityDishes() async {
    if (_activityDishes.isEmpty) {
      Fluttertoast.showToast(msg: '请至少添加一道活动菜品');
      return;
    }
    setState(() => _isSavingDishes = true);
    try {
      final response =
          await _activityService.saveFreeBillDishes(_activityDishes);
      if (response.statusCode == 200) {
        Fluttertoast.showToast(msg: '活动菜品保存成功');
      }
    } catch (e) {
      print('❌ 保存活动菜品失败: $e');
      Fluttertoast.showToast(msg: '保存失败，请稍后重试');
    } finally {
      setState(() => _isSavingDishes = false);
    }
  }

  /// 构建风险提示卡片
  Widget _buildRiskWarningCard() {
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
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: Colors.orange.shade50,
              borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
            ),
            child: Row(
              children: [
                Icon(Icons.warning, size: 20.sp, color: Colors.orange.shade700),
                SizedBox(width: 8.w),
                Text(
                  '风险提示',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.orange.shade700,
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Container(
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
          ),
        ],
      ),
    );
  }

  /// 构建底部按钮
  Widget _buildBottomButton(Color themeColor) {
    // 投诉惩罚限制检查
    final bool isComplaintRestricted =
        widget.activity['complaint_restricted'] == true;
    final String? restrictUntil = widget.activity['restrict_until'] as String?;

    // 今天不买单活动：未添加菜品时禁用按钮
    final bool disableForDishes =
        _isFreeBillActivity && _activityDishes.isEmpty;

    final bool isDisabled = isComplaintRestricted || disableForDishes;

    final String buttonText = isComplaintRestricted
        ? '活动参与受限${restrictUntil != null ? "（$restrictUntil 解除）" : ""}'
        : _isFreeBillActivity
            ? (_activityDishes.isEmpty
                ? '请先添加活动菜品'
                : '确认参与活动（含${_activityDishes.length}道菜品）')
            : '确认参与活动';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (isComplaintRestricted)
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
            color: const Color(0xFFFFF3E0),
            child: Row(
              children: [
                Icon(Icons.gavel_rounded,
                    size: 16.w, color: const Color(0xFFE65100)),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    '因投诉处罚，您的餐厅暂时无法参与此活动，限制截止：${restrictUntil ?? ""}',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFFBF360C),
                      height: 1.4,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Container(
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
          child: SafeArea(
            child: SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton(
                onPressed: isDisabled ? null : () => _showConfirmDialog(),
                style: ElevatedButton.styleFrom(
                  backgroundColor:
                      isDisabled ? Colors.grey.shade400 : themeColor,
                  foregroundColor: Colors.white,
                  elevation: 0,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24.r),
                  ),
                ),
                child: Text(
                  buttonText,
                  style: TextStyle(
                    fontSize: isComplaintRestricted ? 13.sp : 16.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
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
        activityType == 'today_nopay' ||
        activityType?.contains('free') == true ||
        activityType?.contains('nopay') == true) {
      return _buildMainFreeBillTimeSelector(actionColor);
    } else if (activityType == 'surprise_dinner') {
      return _buildMainSurpriseDinnerTimeSelector(actionColor);
    } else if (activityType == 'black_eighth') {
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
              color: false ? Colors.grey.shade50 : Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                  color: false
                      ? Colors.grey.shade300
                      : actionColor.withOpacity(0.3),
                  width: 2),
              boxShadow: true
                  ? [
                      BoxShadow(
                        color: actionColor.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [],
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: false
                        ? Colors.grey.shade200
                        : actionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Icon(Icons.calendar_today,
                      color: false ? Colors.grey.shade500 : actionColor,
                      size: 20.w),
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

  /// 主页面：今天不买单时间选择器（1天）+ 限量设置
  Widget _buildMainFreeBillTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 日期选择
        Text(
          false ? '"今天不买单"活动日期' : '请选择"今天不买单"的具体日期',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 12.h),
        GestureDetector(
          onTap: true ? () => _selectSingleDate() : null,
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: false ? Colors.grey.shade50 : Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                  color: false
                      ? Colors.grey.shade300
                      : actionColor.withOpacity(0.3),
                  width: 2),
              boxShadow: true
                  ? [
                      BoxShadow(
                        color: actionColor.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [],
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: false
                        ? Colors.grey.shade200
                        : actionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Icon(Icons.calendar_today,
                      color: false ? Colors.grey.shade500 : actionColor,
                      size: 20.w),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: Text(
                    selectedStartDate != null
                        ? _formatDate(selectedStartDate!)
                        : (false ? '活动日期未设置' : '点击选择免费日期'),
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: false
                          ? Colors.grey.shade600
                          : (selectedStartDate != null
                              ? Colors.black87
                              : Colors.grey[600]),
                    ),
                  ),
                ),
                Icon(Icons.arrow_forward_ios,
                    size: 16.w, color: Colors.grey[400]),
              ],
            ),
          ),
        ),

        SizedBox(height: 20.h),

        // 限量设置
        Text(
          false ? '限量设置2' : '限量设置3',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 12.h),
        Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: false ? Colors.grey.shade50 : Colors.white,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
                color:
                    false ? Colors.grey.shade300 : actionColor.withOpacity(0.3),
                width: 2),
            boxShadow: true
                ? [
                    BoxShadow(
                      color: actionColor.withOpacity(0.1),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ]
                : [],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 启用限量开关
              Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: actionColor.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child:
                        Icon(Icons.inventory, color: actionColor, size: 20.w),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '启用限量',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '限制免单名额，售完即止',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: quotaEnabled,
                    onChanged: true
                        ? (value) {
                            setState(() {
                              quotaEnabled = value;
                              if (!value) {
                                quotaLimit = 0; // 不限量时设为0
                              } else if (quotaLimit == 0) {
                                quotaLimit = 100; // 启用时如果是0则设为默认值
                                _quotaController.text = '100';
                              }
                            });
                          }
                        : null,
                    activeColor: false ? Colors.grey.shade400 : actionColor,
                    inactiveThumbColor: false ? Colors.grey.shade400 : null,
                    inactiveTrackColor: false ? Colors.grey.shade300 : null,
                  ),
                ],
              ),

              // 限量数量输入框
              if (quotaEnabled) ...[
                SizedBox(height: 16.h),
                Row(
                  children: [
                    Text(
                      '限量数量：',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                        color: Colors.grey[700],
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: TextFormField(
                        controller: _quotaController,
                        keyboardType: TextInputType.number,
                        enabled: true,
                        decoration: InputDecoration(
                          hintText: false ? '' : '请输入限量数量',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8.r),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8.r),
                            borderSide: BorderSide(color: actionColor),
                          ),
                          disabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(8.r),
                            borderSide: BorderSide(color: Colors.grey.shade300),
                          ),
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 12.w,
                            vertical: 8.h,
                          ),
                          suffixText: '份',
                          fillColor: false ? Colors.grey.shade100 : null,
                          filled: false,
                        ),
                        onChanged: (value) {
                          final intValue = int.tryParse(value);
                          if (intValue != null && intValue > 0) {
                            quotaLimit = intValue;
                          }
                        },
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                Text(
                  '建议设置 50-500 份，超出限额的用户将无法获得免单机会',
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ],
          ),
        ),
      ],
    );
  }

  /// 主页面：家乡年夜饭配置（商家自选折扣+日期）
  Widget _buildMainSurpriseDinnerTimeSelector(Color actionColor) {
    // 从活动数据解析 start_time（Unix秒级时间戳），计算日期选择的 first/last约束
    final rawStartTime = widget.activity['start_time'];
    DateTime activityFirstDate = DateTime.now();
    DateTime activityLastDate = DateTime.now().add(const Duration(days: 365));
    if (rawStartTime != null) {
      try {
        final ts = int.parse(rawStartTime.toString());
        activityFirstDate = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
        activityLastDate = activityFirstDate.add(const Duration(days: 45));
      } catch (_) {}
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 折扣设置
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                Icon(Icons.local_offer, color: actionColor, size: 18.w),
                SizedBox(width: 6.w),
                Text(
                  '设置折扣',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[700],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 6.h),
              decoration: BoxDecoration(
                color: actionColor,
                borderRadius: BorderRadius.circular(20.r),
              ),
              child: Text(
                _selectedDiscount,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.white,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 10.h),
        // 常用快捷选项
        Wrap(
          spacing: 10.w,
          runSpacing: 8.h,
          children: _discountQuickPicks.entries.map((e) {
            final selected = _selectedDiscount == e.key;
            return GestureDetector(
              onTap: () => setState(() {
                _selectedDiscount = e.key;
                _discountSliderValue = e.value;
              }),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 160),
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                decoration: BoxDecoration(
                  color: selected ? actionColor : Colors.white,
                  borderRadius: BorderRadius.circular(20.r),
                  border: Border.all(
                    color: selected ? actionColor : Colors.grey[300]!,
                    width: selected ? 2 : 1,
                  ),
                  boxShadow: selected
                      ? [
                          BoxShadow(
                            color: actionColor.withOpacity(0.25),
                            blurRadius: 5,
                            offset: const Offset(0, 2),
                          )
                        ]
                      : [],
                ),
                child: Text(
                  e.key,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: selected ? FontWeight.w700 : FontWeight.w400,
                    color: selected ? Colors.white : Colors.grey[700],
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        SizedBox(height: 12.h),
        // 滑动条 1折 ~ 9.9折，每格 0.1
        Row(
          children: [
            Text(
              '1折',
              style: TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
            ),
            Expanded(
              child: SliderTheme(
                data: SliderTheme.of(context).copyWith(
                  trackHeight: 4,
                  thumbShape: RoundSliderThumbShape(enabledThumbRadius: 10.r),
                  overlayShape: RoundSliderOverlayShape(overlayRadius: 18.r),
                ),
                child: Slider(
                  value: _discountSliderValue,
                  min: 1.0,
                  max: 9.9,
                  divisions: 89,
                  activeColor: actionColor,
                  inactiveColor: actionColor.withOpacity(0.2),
                  label: _selectedDiscount,
                  onChanged: (v) {
                    setState(() {
                      _discountSliderValue = v;
                      _selectedDiscount = _formatDiscount(v);
                    });
                  },
                ),
              ),
            ),
            Text(
              '9.9折',
              style: TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
            ),
          ],
        ),
        SizedBox(height: 16.h),
        // 活动日期范围
        Row(
          children: [
            Text(
              '设置活动日期',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[700],
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(width: 8.w),
            Text(
              rawStartTime != null
                  ? '（${_formatDate(activityFirstDate)} 至 ${_formatDate(activityLastDate)}）'
                  : '（最长45天）',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        GestureDetector(
          onTap: () async {
            final picked = await showDateRangePicker(
              context: context,
              firstDate: activityFirstDate,
              lastDate: activityLastDate,
              initialDateRange:
                  (selectedStartDate != null && selectedEndDate != null)
                      ? DateTimeRange(
                          start: selectedStartDate!, end: selectedEndDate!)
                      : null,
              locale: const Locale('zh'),
              helpText: '选择活动日期范围（最长45天）',
              cancelText: '取消',
              confirmText: '确定',
              builder: (ctx, child) => Theme(
                data: Theme.of(ctx).copyWith(
                  colorScheme: ColorScheme.light(
                    primary: actionColor,
                    onPrimary: Colors.white,
                  ),
                ),
                child: child!,
              ),
            );
            if (picked != null) {
              setState(() {
                selectedStartDate = picked.start;
                selectedEndDate = picked.end;
              });
            }
          },
          child: Container(
            width: double.infinity,
            padding: EdgeInsets.all(14.w),
            decoration: BoxDecoration(
              color: (selectedStartDate != null)
                  ? actionColor.withOpacity(0.05)
                  : Colors.white,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(
                color: (selectedStartDate != null)
                    ? actionColor
                    : Colors.grey[300]!,
              ),
            ),
            child: Row(
              children: [
                Icon(Icons.date_range, color: actionColor, size: 20.w),
                SizedBox(width: 10.w),
                Expanded(
                  child: Text(
                    (selectedStartDate != null && selectedEndDate != null)
                        ? '${_formatDate(selectedStartDate!)}  →  ${_formatDate(selectedEndDate!)}'
                        : '点击选择活动开始和结束日期',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: (selectedStartDate != null)
                          ? Colors.black87
                          : Colors.grey[400],
                    ),
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey[400], size: 18.w),
              ],
            ),
          ),
        ),
      ],
    );
  }

  /// 主页面：黑月八号时间显示器（预设时间）
  Widget _buildMainBlackFifthTimeSelector(Color actionColor) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '黑月八号活动时间',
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
                          : '每月8号',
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
              color: false ? Colors.grey.shade50 : Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                  color: false
                      ? Colors.grey.shade300
                      : actionColor.withOpacity(0.3),
                  width: 2),
              boxShadow: true
                  ? [
                      BoxShadow(
                        color: actionColor.withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : [],
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: false
                        ? Colors.grey.shade200
                        : actionColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Icon(Icons.calendar_today,
                      color: false ? Colors.grey.shade500 : actionColor,
                      size: 20.w),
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

        // 如果是参与活动成功，跳转到查看模式页面
        if (isParticipating) {
          final String message = '成功参与活动 ${widget.activity['title']}';
          Fluttertoast.showToast(
            msg: message,
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.CENTER,
          );

          // 延迟一下让用户看到成功提示
          Future.delayed(const Duration(milliseconds: 1500), () {
            if (mounted) {
              Get.off(() => MerchantActivityDetailDisplayPage(
                    activity: widget.activity,
                    controller: widget.controller,
                  ));
            }
          });
        } else {
          // 退出活动成功，显示提示并返回活动列表
          Fluttertoast.showToast(
            msg: '已退出活动 ${widget.activity['title']}',
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.CENTER,
          );

          Future.delayed(const Duration(milliseconds: 1500), () {
            if (mounted) {
              Get.back(result: true);
            }
          });
        }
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
        activityType == 'today_nopay' || // 今天不买单（新增）
        activityType == 'black_eighth' || // 黑月八号
        activityType == 'anniversary' || // 周年庆（变体）
        activityType == 'today_free' || // 今天不买单（变体）
        activityType?.contains('anniversary') == true || // 包含周年庆的活动
        activityType?.contains('free') == true || // 包含免费的活动
        activityType?.contains('nopay') == true || // 包含不买单的活动（新增）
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
      return _buildMainSurpriseDinnerTimeSelector(actionColor);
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
      case 'today_nopay':
        final quotaText = quotaEnabled ? '限量${quotaLimit}份，' : '';
        return '确认参与"今天不买单"活动吗？${quotaText}活动将在所选日期自动生效。';
      case 'black_eighth':
        return '确认参与"黑月八号"活动吗？活动将在每月8号自动生效，开启后每月自动续期。';
      case 'surprise_dinner':
        final dateRange = (selectedStartDate != null && selectedEndDate != null)
            ? '（${_formatDate(selectedStartDate!)} 至 ${_formatDate(selectedEndDate!)}）'
            : '';
        final discountText = '折扣: $_selectedDiscount，';
        return '确认参与"家乡年夜饭"活动吗？$discountText活动时间$dateRange。';
      default:
        return '确认参与此活动吗？参与后将按活动规则自动执行。';
    }
  }

  /// 验证时间选择和配置
  bool _validateTimeSelection(String? activityType) {
    // 验证时间选择
    if (activityType == 'tenth_anniversary' ||
        activityType == 'free_bill' ||
        activityType == 'today_nopay') {
      if (selectedStartDate == null) {
        Fluttertoast.showToast(
          msg: '请先选择活动时间',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
        );
        return false;
      }
    }

    // 家乡年夜饭：必须选日期
    if (activityType == 'surprise_dinner') {
      if (selectedStartDate == null || selectedEndDate == null) {
        Fluttertoast.showToast(
          msg: '请先选择活动日期范围',
          toastLength: Toast.LENGTH_SHORT,
          gravity: ToastGravity.CENTER,
        );
        return false;
      }
    }

    // 验证限量设置（针对今天不买单活动）
    if (activityType == 'free_bill' || activityType == 'today_nopay') {
      if (quotaEnabled) {
        if (quotaLimit <= 0) {
          Fluttertoast.showToast(
            msg: '启用限量时，限量数量必须大于0',
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.CENTER,
          );
          return false;
        }
        if (quotaLimit > 10000) {
          Fluttertoast.showToast(
            msg: '限量数量不能超过10000',
            toastLength: Toast.LENGTH_SHORT,
            gravity: ToastGravity.CENTER,
          );
          return false;
        }
      }
    }

    return true;
  }

  /// 构建时间数据和配置数据用于API调用
  Map<String, dynamic> _buildTimeData() {
    final activityType = widget.activity['id'];
    Map<String, dynamic> data = {};

    if (activityType == 'tenth_anniversary' ||
        activityType == 'free_bill' ||
        activityType == 'today_nopay') {
      // 自定义时间
      if (selectedStartDate != null && selectedEndDate != null) {
        data.addAll({
          'custom_start_time':
              selectedStartDate!.millisecondsSinceEpoch ~/ 1000,
          'custom_end_time': selectedEndDate!
                  .add(const Duration(hours: 23, minutes: 59))
                  .millisecondsSinceEpoch ~/
              1000,
          'duration_days':
              selectedEndDate!.difference(selectedStartDate!).inDays + 1,
        });
      }
    } else if (activityType == 'black_eighth') {
      // 每月8号
      data.addAll({
        'time_rules': [
          {
            'rule_type': 'monthly',
            'day_of_month': 8,
            'duration': 24,
          }
        ],
      });
    } else if (activityType == 'surprise_dinner') {
      // 家乡年夜饭：商家自定义折扣和日期
      data['custom_discount'] = _selectedDiscount;
      if (selectedStartDate != null) {
        data['custom_start_date'] =
            '${selectedStartDate!.year.toString().padLeft(4, '0')}-'
            '${selectedStartDate!.month.toString().padLeft(2, '0')}-'
            '${selectedStartDate!.day.toString().padLeft(2, '0')}';
      }
      if (selectedEndDate != null) {
        data['custom_end_date'] =
            '${selectedEndDate!.year.toString().padLeft(4, '0')}-'
            '${selectedEndDate!.month.toString().padLeft(2, '0')}-'
            '${selectedEndDate!.day.toString().padLeft(2, '0')}';
      }
    }

    // 为"今天不买单"活动添加限量设置和菜品数据
    if (activityType == 'free_bill' || activityType == 'today_nopay') {
      data.addAll({
        'quota_enabled': quotaEnabled,
        'quota_limit': quotaEnabled ? quotaLimit : null,
      });

      // 附带活动菜品数据
      if (_activityDishes.isNotEmpty) {
        data['dishes'] = _activityDishes;
        print('🍽️ [API数据] 活动菜品: ${_activityDishes.length} 道');
      }

      print(
          '🔍 [API数据] 限量设置: quota_enabled=$quotaEnabled, quota_limit=${quotaEnabled ? quotaLimit : null}');
    }

    return data;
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

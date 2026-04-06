import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'activity_dish_select_page.dart';
import '../../services/activity_service.dart';
import '../../controllers/activity_controller.dart';

/// 幸运的100活动配置页面（商家端）
class MerchantLucky100Page extends StatefulWidget {
  const MerchantLucky100Page({super.key});

  @override
  State<MerchantLucky100Page> createState() => _MerchantLucky100PageState();
}

class _MerchantLucky100PageState extends State<MerchantLucky100Page> {
  // 套餐列表：每项 {name, quantity, nameController, quantityController, dishes}
  final List<Map<String, dynamic>> _packages = [];

  // 当前展开的套餐索引（手风琴，每次只展开一个）
  int? _expandedPackageIndex;

  // 开奖日期（1-7天后，固定17:30）
  DateTime? _selectedDrawDate;
  bool _isSubmitting = false;
  bool _isDrawing = false;

  // 已有活动状态
  bool _isLoadingStatus = true;
  Map<String, dynamic>? _existingActivity;

  // 投诉惩罚限制状态
  bool _isRestricted = false;
  String _restrictUntil = '';

  @override
  void initState() {
    super.initState();
    _addPackage(defaultName: '单人餐', defaultQty: 50);
    _addPackage(defaultName: '双人餐', defaultQty: 50);
    _loadExistingActivity();
    _readRestrictionState();
  }

  void _readRestrictionState() {
    try {
      final ctrl = Get.find<ActivityController>();
      _isRestricted = ctrl.complaintRestricted.value;
      _restrictUntil = ctrl.restrictUntil.value;
    } catch (_) {}
  }

  Future<void> _loadExistingActivity() async {
    try {
      final response = await ActivityService().getActivityDetail('lucky_100');
      final resp = response.data;
      print('🎰 [MerchantLucky100] 活动详情响应: $resp');
      if (resp != null && resp['success'] == true && resp['data'] != null) {
        if (mounted)
          setState(() {
            _existingActivity = Map<String, dynamic>.from(resp);
          });
      }
    } catch (e) {
      print('❌ [MerchantLucky100] 加载活动状态失败: $e');
    }
    if (mounted) setState(() => _isLoadingStatus = false);
  }

  Future<void> _leaveActivity() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('退出活动'),
        content: const Text('确定要退出幸运的100活动吗？退出后活动数据将保留，但活动将对用户不可见。'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('取消')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('确认退出'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await ActivityService().leaveLucky100Activity();
      Fluttertoast.showToast(msg: '已退出活动');
      if (mounted) setState(() => _existingActivity = null);
    } catch (e) {
      Fluttertoast.showToast(msg: '操作失败，请重试');
    }
  }

  @override
  void dispose() {
    for (final pkg in _packages) {
      (pkg['nameController'] as TextEditingController).dispose();
      (pkg['quantityController'] as TextEditingController).dispose();
    }
    super.dispose();
  }

  void _addPackage({String defaultName = '', int defaultQty = 1}) {
    final nameCtrl = TextEditingController(text: defaultName);
    final qtyCtrl = TextEditingController(text: '$defaultQty');
    setState(() {
      _packages.add({
        'nameController': nameCtrl,
        'quantityController': qtyCtrl,
        'dishes': <Map<String, dynamic>>[], // 套餐包含的菜品列表
      });
    });
  }

  void _removePackage(int index) {
    (_packages[index]['nameController'] as TextEditingController).dispose();
    (_packages[index]['quantityController'] as TextEditingController).dispose();
    setState(() => _packages.removeAt(index));
  }

  Future<void> _selectDishesForPackage(int packageIndex) async {
    final currentDishes =
        _packages[packageIndex]['dishes'] as List<Map<String, dynamic>>;

    final selectedDishes = await Navigator.push<List<Map<String, dynamic>>>(
      context,
      MaterialPageRoute(
        builder: (context) => ActivityDishSelectPage(
          alreadySelectedDishes: currentDishes,
        ),
      ),
    );

    if (selectedDishes != null) {
      setState(() {
        _packages[packageIndex]['dishes'] = selectedDishes;
      });
    }
  }

  int get _totalPrizes {
    int total = 0;
    for (final pkg in _packages) {
      final qty = int.tryParse(
              (pkg['quantityController'] as TextEditingController).text) ??
          0;
      total += qty;
    }
    return total;
  }

  // 可选日期范围：明天起 ~ 7天后
  DateTime get _minDrawDate => DateTime.now().add(const Duration(days: 1));
  DateTime get _maxDrawDate => DateTime.now().add(const Duration(days: 7));

  Future<void> _pickDrawDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDrawDate ?? _minDrawDate,
      firstDate: _minDrawDate,
      lastDate: _maxDrawDate,
      locale: const Locale('zh'),
      helpText: '选择开奖日期',
      cancelText: '取消',
      confirmText: '确定',
      builder: (ctx, child) => Theme(
        data: Theme.of(ctx).copyWith(
          colorScheme: ColorScheme.light(
            primary: const Color(0xFFE67E22),
            onPrimary: Colors.white,
            surface: Colors.white,
          ),
        ),
        child: child!,
      ),
    );
    if (picked != null) {
      setState(() => _selectedDrawDate = picked);
    }
  }

  bool _validate() {
    if (_packages.isEmpty) {
      Fluttertoast.showToast(msg: '请至少添加一个套餐奖品');
      return false;
    }
    for (int i = 0; i < _packages.length; i++) {
      final name =
          (_packages[i]['nameController'] as TextEditingController).text.trim();
      final qty = int.tryParse(
          (_packages[i]['quantityController'] as TextEditingController).text);
      final dishes = _packages[i]['dishes'] as List<Map<String, dynamic>>;

      if (name.isEmpty) {
        Fluttertoast.showToast(msg: '套餐${i + 1}名称不能为空');
        return false;
      }
      if (qty == null || qty <= 0) {
        Fluttertoast.showToast(msg: '套餐${i + 1}数量必须大于0');
        return false;
      }
      if (dishes.isEmpty) {
        Fluttertoast.showToast(msg: '套餐${i + 1}还未选择菜品');
        return false;
      }
    }
    if (_totalPrizes < 100) {
      Fluttertoast.showToast(msg: '总奖品份数不足，至少需要 100 份（当前 $_totalPrizes 份）');
      return false;
    }
    if (_selectedDrawDate == null) {
      Fluttertoast.showToast(msg: '请选择开奖日期');
      return false;
    }
    return true;
  }

  Future<void> _submit() async {
    if (!_validate()) return;
    setState(() => _isSubmitting = true);

    try {
      final packages = _packages.map((pkg) {
        final name =
            (pkg['nameController'] as TextEditingController).text.trim();
        final quantity = int.parse(
            (pkg['quantityController'] as TextEditingController).text);
        final dishes = pkg['dishes'] as List<Map<String, dynamic>>;
        return {
          'name': name,
          'quantity': quantity,
          'dishes': dishes,
        };
      }).toList();

      final drawDate = '${_selectedDrawDate!.year.toString().padLeft(4, '0')}-'
          '${_selectedDrawDate!.month.toString().padLeft(2, '0')}-'
          '${_selectedDrawDate!.day.toString().padLeft(2, '0')}';

      final response = await ActivityService().joinLucky100Activity(
        packages: packages,
        drawDate: drawDate,
      );

      final data = response.data;
      if (data != null && (data['code'] == 200 || data['code'] == 201)) {
        Fluttertoast.showToast(
            msg: '活动创建成功！开奖时间：${_formatDate(_selectedDrawDate!)} 17:30');
        Get.back();
      } else {
        Fluttertoast.showToast(msg: data?['message'] ?? '创建失败，请重试');
      }
    } catch (e) {
      print('❌ [Lucky100] 创建活动失败: $e');
      Fluttertoast.showToast(msg: '网络异常，请稍后重试');
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  String _formatDate(DateTime d) => '${d.year}年${d.month}月${d.day}日';

  Future<void> _triggerTestDraw() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Row(
          children: [
            Icon(Icons.bolt, color: Color(0xFFE67E22)),
            SizedBox(width: 8),
            Text('测试开奖'),
          ],
        ),
        content: const Text(
          '这是测试功能，将立即触发开奖（忽略开奖时间限制）。\n\n已参与报名的用户将被随机抽取中奖，此操作不可撤销！',
          style: TextStyle(fontSize: 14),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('取消'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFE67E22),
            ),
            child: const Text('确认开奖', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    setState(() => _isDrawing = true);
    try {
      final response = await ActivityService().triggerTestDraw();
      final data = response.data;
      if (data != null && data['code'] == 200) {
        final d = data['data'];
        Fluttertoast.showToast(
          msg: '🎉 开奖成功！共 ${d['total_entries']} 人参与，${d['total_winners']} 人中奖',
          toastLength: Toast.LENGTH_LONG,
        );
        if (mounted) {
          showDialog(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('开奖结果'),
              content: SingleChildScrollView(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text('参与人数：${d['total_entries']} 人'),
                    Text('中奖人数：${d['total_winners']} 人'),
                    const Divider(),
                    ...(d['winners'] as List).map((w) => Padding(
                          padding: const EdgeInsets.symmetric(vertical: 3),
                          child: Text('• ${w['username']}  →  ${w['prize']}'),
                        )),
                  ],
                ),
              ),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(ctx),
                    child: const Text('关闭'))
              ],
            ),
          );
        }
      } else {
        Fluttertoast.showToast(msg: data?['message'] ?? '开奖失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '网络异常，请重试');
    } finally {
      if (mounted) setState(() => _isDrawing = false);
    }
  }

  Widget _dishImagePlaceholder() {
    return Container(
      width: 52.w,
      height: 52.w,
      decoration: BoxDecoration(
        color: Colors.grey[200],
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Icon(Icons.restaurant, size: 26.sp, color: Colors.grey[400]),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '幸运的100 - 活动配置',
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
          _isDrawing
              ? Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  child: SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFE67E22),
                    ),
                  ),
                )
              : IconButton(
                  onPressed: _triggerTestDraw,
                  icon: const Icon(Icons.bolt, color: Color(0xFFE67E22)),
                  tooltip: '测试开奖',
                ),
        ],
      ),
      body: _isLoadingStatus
          ? const Center(child: CircularProgressIndicator())
          : _existingActivity != null
              ? _buildExistingActivityView()
              : SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(16.w, 16.w, 16.w, 80.h),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      if (_isRestricted) ...[
                        _buildRestrictionBanner(),
                        SizedBox(height: 16.h),
                      ],
                      _buildActivityIntro(),
                      SizedBox(height: 20.h),
                      _buildPackagesSection(),
                      SizedBox(height: 20.h),
                      _buildTotalPrizesCard(),
                      SizedBox(height: 20.h),
                      _buildDrawTimeSection(),
                      SizedBox(height: 20.h),
                      _buildRulesCard(),
                    ],
                  ),
                ),
      bottomNavigationBar: (!_isLoadingStatus && _existingActivity == null)
          ? SafeArea(
              child: Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
                child: _buildSubmitButton(),
              ),
            )
          : null,
    );
  }

  Widget _buildExistingActivityView() {
    final act = _existingActivity!;
    final detail = (act['data'] as Map<String, dynamic>?) ?? {};
    final status = detail['status'] ?? 'registration';
    final drawTime = detail['draw_time'] ?? '';
    final totalPrizes = detail['total_prizes'] ?? 0;
    final totalEntries = detail['total_entries'] ?? 0;
    final packages = List<Map<String, dynamic>>.from(detail['packages'] ?? []);

    final statusLabel = {
          'registration': '报名中',
          'drawn': '已开奖',
          'ended': '已结束',
          'cancelled': '已取消',
        }[status] ??
        status;

    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 状态卡片
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              gradient: const LinearGradient(
                colors: [Color(0xFFE67E22), Color(0xFFF39C12)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.emoji_events, color: Colors.white, size: 28.w),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: Text(
                        '幸运的100 · 活动已创建',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 18.sp,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20.r),
                      ),
                      child: Text(
                        statusLabel,
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 16.h),
                _buildStatRow(Icons.schedule, '开奖时间',
                    drawTime.isNotEmpty ? drawTime : '待定'),
                SizedBox(height: 8.h),
                _buildStatRow(Icons.card_giftcard, '总奖品数', '$totalPrizes 份'),
                SizedBox(height: 8.h),
                _buildStatRow(Icons.people, '已报名人数', '$totalEntries 人'),
              ],
            ),
          ),
          SizedBox(height: 16.h),

          // 套餐列表
          if (packages.isNotEmpty) ...[
            Text('🎁 奖品套餐',
                style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87)),
            SizedBox(height: 10.h),
            ...packages.map((pkg) {
              final dishes = (pkg['dishes'] as List<dynamic>?) ?? [];
              return Container(
                  margin: EdgeInsets.only(bottom: 10.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(10.r),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 套餐名称行
                      Padding(
                        padding: EdgeInsets.all(12.w),
                        child: Row(
                          children: [
                            Icon(Icons.fastfood,
                                color: const Color(0xFFE67E22), size: 20.w),
                            SizedBox(width: 10.w),
                            Expanded(
                              child: Text(
                                pkg['name'] ?? '',
                                style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: FontWeight.w600),
                              ),
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.w, vertical: 3.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFFE67E22),
                                borderRadius: BorderRadius.circular(10.r),
                              ),
                              child: Text(
                                '${pkg['quantity'] ?? 1} 份',
                                style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 12.sp,
                                    fontWeight: FontWeight.bold),
                              ),
                            ),
                          ],
                        ),
                      ),
                      // 菜品列表
                      if (dishes.isNotEmpty) ...[
                        Divider(
                            height: 1,
                            indent: 12.w,
                            endIndent: 12.w,
                            color: Colors.grey.shade100),
                        Padding(
                          padding: EdgeInsets.fromLTRB(12.w, 8.h, 12.w, 12.h),
                          child: Column(
                            children: dishes.map((d) {
                              final dish = d as Map<String, dynamic>;
                              return Padding(
                                padding: EdgeInsets.symmetric(vertical: 3.h),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.fiber_manual_record,
                                      size: 6.sp,
                                      color: const Color(0xFFE67E22),
                                    ),
                                    SizedBox(width: 6.w),
                                    Expanded(
                                      child: Text(
                                        dish['name']?.toString() ?? '',
                                        style: TextStyle(
                                            fontSize: 13.sp,
                                            color: Colors.black87),
                                      ),
                                    ),
                                    Text(
                                      'x${dish['quantity'] ?? 1}',
                                      style: TextStyle(
                                        fontSize: 12.sp,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                          ),
                        ),
                      ] else
                        Padding(
                          padding: EdgeInsets.fromLTRB(12.w, 0, 12.w, 10.h),
                          child: Text(
                            '暂无菜品信息',
                            style: TextStyle(
                                fontSize: 12.sp, color: Colors.grey[400]),
                          ),
                        ),
                    ],
                  ));
            }),
            SizedBox(height: 8.h),
          ],

          // 操作按钮
          if (status == 'drawn') ...[
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: ElevatedButton.icon(
                onPressed: () => setState(() => _existingActivity = null),
                icon: Icon(Icons.add_circle_outline, size: 18.w),
                label: Text('创建新一期活动', style: TextStyle(fontSize: 15.sp)),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFE67E22),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r)),
                ),
              ),
            ),
            SizedBox(height: 10.h),
          ],
          // 仅在报名中时显示「退出活动」按钮
          if (status == 'registration') ...[
            SizedBox(
              width: double.infinity,
              height: 48.h,
              child: OutlinedButton.icon(
                onPressed: _leaveActivity,
                icon: Icon(Icons.exit_to_app, size: 18.w),
                label: Text('退出活动', style: TextStyle(fontSize: 15.sp)),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.red,
                  side: const BorderSide(color: Colors.red),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10.r)),
                ),
              ),
            ),
          ],
          SizedBox(height: 24.h),
        ],
      ),
    );
  }

  Widget _buildStatRow(IconData icon, String label, String value) {
    return Row(
      children: [
        Icon(icon, color: Colors.white70, size: 16.w),
        SizedBox(width: 8.w),
        Text(label, style: TextStyle(color: Colors.white70, fontSize: 13.sp)),
        const Spacer(),
        Text(value,
            style: TextStyle(
                color: Colors.white,
                fontSize: 13.sp,
                fontWeight: FontWeight.w600)),
      ],
    );
  }

  Widget _buildActivityIntro() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFE67E22), Color(0xFFF39C12)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
      ),
      child: Row(
        children: [
          Icon(Icons.emoji_events, color: Colors.white, size: 40.w),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '幸运的100',
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '设置套餐奖品池，系统定时开奖，随机抽取中奖用户',
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.9),
                    fontSize: 13.sp,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPackagesSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Text(
              '🎁 套餐奖品设置',
              style: TextStyle(
                fontSize: 16.sp,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            TextButton.icon(
              onPressed: () => _addPackage(),
              icon: Icon(Icons.add_circle,
                  color: const Color(0xFFE67E22), size: 18.w),
              label: Text(
                '添加套餐',
                style: TextStyle(
                  color: const Color(0xFFE67E22),
                  fontSize: 14.sp,
                ),
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Text(
          '设置不同类型的套餐及对应份数，例如：单人餐50份、双人餐30份',
          style: TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
        ),
        SizedBox(height: 12.h),
        if (_packages.isEmpty)
          Container(
            padding: EdgeInsets.symmetric(vertical: 24.h),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Text(
              '暂无套餐，点击"添加套餐"开始配置',
              style: TextStyle(color: Colors.grey, fontSize: 14.sp),
            ),
          )
        else
          ...List.generate(
            _packages.length,
            (i) => _buildPackageRow(i),
          ),
      ],
    );
  }

  Widget _buildPackageRow(int index) {
    final pkg = _packages[index];
    final nameCtrl = pkg['nameController'] as TextEditingController;
    final qtyCtrl = pkg['quantityController'] as TextEditingController;
    final dishes = pkg['dishes'] as List<Map<String, dynamic>>;
    final dishCount = dishes.length;
    final totalQty =
        dishes.fold<int>(0, (sum, d) => sum + ((d['quantity'] as int?) ?? 1));

    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 第一行：序号 + 名称 + 份数 + 删除
          Row(
            children: [
              // 序号
              Container(
                width: 28.w,
                height: 28.w,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: const Color(0xFFE67E22).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Text(
                  '${index + 1}',
                  style: TextStyle(
                    fontSize: 13.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFE67E22),
                  ),
                ),
              ),
              SizedBox(width: 10.w),
              // 套餐名称
              Expanded(
                flex: 3,
                child: TextField(
                  controller: nameCtrl,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(fontSize: 14.sp),
                  decoration: InputDecoration(
                    hintText: '套餐名称',
                    hintStyle:
                        TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      borderSide: const BorderSide(color: Color(0xFFE67E22)),
                    ),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              // 数量
              Expanded(
                flex: 2,
                child: TextField(
                  controller: qtyCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  style: TextStyle(fontSize: 14.sp),
                  decoration: InputDecoration(
                    hintText: '份数',
                    hintStyle:
                        TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
                    suffixText: '份',
                    suffixStyle:
                        TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      borderSide: const BorderSide(color: Color(0xFFE67E22)),
                    ),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 10.w, vertical: 8.h),
                    isDense: true,
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              // 删除按钮
              GestureDetector(
                onTap: () => _removePackage(index),
                child: Icon(Icons.remove_circle,
                    color: Colors.red[400], size: 22.w),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          // 菜品选择区域
          _buildDishSection(index, dishes, dishCount, totalQty),
        ],
      ),
    );
  }

  Widget _buildDishSection(int index, List<Map<String, dynamic>> dishes,
      int dishCount, int totalQty) {
    // 未选菜品：直接显示跳转按钮
    if (dishCount == 0) {
      return GestureDetector(
        onTap: () => _selectDishesForPackage(index),
        child: Container(
          padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8F3),
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(
              color: const Color(0xFFE67E22).withOpacity(0.4),
            ),
          ),
          child: Row(
            children: [
              Icon(Icons.add_circle_outline,
                  color: const Color(0xFFE67E22), size: 18.w),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '点击选择套餐包含的菜品（必填）',
                  style: TextStyle(fontSize: 13.sp, color: Colors.grey[500]),
                ),
              ),
              Icon(Icons.chevron_right, color: Colors.grey[400], size: 18.w),
            ],
          ),
        ),
      );
    }

    // 已选菜品：手风琴展开/收起
    final isExpanded = _expandedPackageIndex == index;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 摘要行（点击展开/收起）
        GestureDetector(
          onTap: () {
            setState(() {
              _expandedPackageIndex = isExpanded ? null : index;
            });
          },
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: Colors.green.shade50,
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: Colors.green.shade300),
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Icon(Icons.restaurant_menu,
                    color: Colors.green.shade600, size: 18.w),
                SizedBox(width: 8.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      // 第一行：已选N种 · N份
                      Text(
                        '已选$dishCount种 · $totalQty份',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.green.shade700,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      SizedBox(height: 2.h),
                      // 第二行：菜品名预览（最多3个，超出显示+N）
                      Builder(builder: (_) {
                        final names = dishes
                            .take(3)
                            .map((d) => d['name']?.toString() ?? '')
                            .where((n) => n.isNotEmpty)
                            .toList();
                        final overflow = dishCount - 3;
                        final preview = names.join(' · ') +
                            (overflow > 0 ? ' · +$overflow' : '');
                        return Text(
                          preview,
                          style: TextStyle(
                              fontSize: 11.sp, color: Colors.green.shade600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        );
                      }),
                    ],
                  ),
                ),
                // 旋转箭头
                AnimatedRotation(
                  turns: isExpanded ? 0.25 : 0,
                  duration: const Duration(milliseconds: 250),
                  curve: Curves.easeInOut,
                  child: Icon(Icons.chevron_right,
                      color: Colors.green.shade600, size: 20.w),
                ),
              ],
            ),
          ),
        ),
        // 展开内容：菜品列表（AnimatedSize 高度动画）
        AnimatedSize(
          duration: const Duration(milliseconds: 250),
          curve: Curves.easeInOut,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: isExpanded
                ? [
                    SizedBox(height: 8.h),
                    // 菜品列表
                    ...dishes.map((d) => Container(
                          margin: EdgeInsets.only(bottom: 8.h),
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(10.r),
                            border: Border.all(color: Colors.grey.shade200),
                          ),
                          child: Row(
                            children: [
                              // 菜品图片区域（较大）
                              ClipRRect(
                                borderRadius: BorderRadius.circular(8.r),
                                child: d['image_url'] != null &&
                                        (d['image_url'] as String).isNotEmpty
                                    ? Image.network(
                                        d['image_url'],
                                        width: 52.w,
                                        height: 52.w,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            _dishImagePlaceholder(),
                                      )
                                    : _dishImagePlaceholder(),
                              ),
                              SizedBox(width: 12.w),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d['name'] ?? '',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        fontWeight: FontWeight.w500,
                                        color: Colors.black87,
                                      ),
                                    ),
                                    if ((d['description']?.toString() ?? '')
                                        .isNotEmpty) ...[
                                      SizedBox(height: 2.h),
                                      Text(
                                        d['description'],
                                        style: TextStyle(
                                            fontSize: 11.sp,
                                            color: Colors.grey[500]),
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                              Text(
                                '×${d['quantity'] ?? 1}',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  color: Colors.green.shade700,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            ],
                          ),
                        )),
                    // 修改菜品按钮
                    GestureDetector(
                      onTap: () => _selectDishesForPackage(index),
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 12.w, vertical: 8.h),
                        decoration: BoxDecoration(
                          color: Colors.grey.shade100,
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(color: Colors.grey.shade300),
                        ),
                        child: Row(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.edit,
                                size: 14.w, color: Colors.grey[600]),
                            SizedBox(width: 6.w),
                            Text(
                              '修改菜品',
                              style: TextStyle(
                                  fontSize: 13.sp, color: Colors.grey[600]),
                            ),
                          ],
                        ),
                      ),
                    ),
                    SizedBox(height: 4.h),
                  ]
                : [],
          ),
        ),
      ],
    );
  }

  Widget _buildTotalPrizesCard() {
    final isEnough = _totalPrizes >= 100;
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: isEnough
              ? const Color(0xFFE67E22).withOpacity(0.3)
              : Colors.red.withOpacity(0.5),
          width: isEnough ? 1 : 1.5,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Icon(Icons.celebration,
                      color: const Color(0xFFE67E22), size: 20.w),
                  SizedBox(width: 8.w),
                  Text(
                    '总奖品数量',
                    style: TextStyle(fontSize: 15.sp, color: Colors.black87),
                  ),
                ],
              ),
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(
                    '$_totalPrizes',
                    style: TextStyle(
                      fontSize: 24.sp,
                      fontWeight: FontWeight.bold,
                      color: isEnough ? const Color(0xFFE67E22) : Colors.red,
                    ),
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    '份',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
                  ),
                  SizedBox(width: 8.w),
                  Text(
                    '/ 最少100份',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: isEnough ? Colors.grey[400] : Colors.red,
                    ),
                  ),
                ],
              ),
            ],
          ),
          if (!isEnough) ...[
            SizedBox(height: 6.h),
            Text(
              '⚠️ 还差 ${100 - _totalPrizes} 份才能达到最低要求（合计 ≥ 100 份）',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.red[700],
              ),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildDrawTimeSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '⏰ 开奖时间设置',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          '开奖时间固定为17:30，可选范围：明天 ~ 7天后',
          style: TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
        ),
        SizedBox(height: 12.h),
        GestureDetector(
          onTap: _pickDrawDate,
          child: Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: _selectedDrawDate != null
                    ? const Color(0xFFE67E22)
                    : Colors.grey[300]!,
              ),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 6,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: Row(
              children: [
                Icon(
                  Icons.calendar_today,
                  color: _selectedDrawDate != null
                      ? const Color(0xFFE67E22)
                      : Colors.grey[400],
                  size: 22.w,
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        _selectedDrawDate != null
                            ? _formatDate(_selectedDrawDate!)
                            : '点击选择开奖日期',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: _selectedDrawDate != null
                              ? Colors.black87
                              : Colors.grey[400],
                        ),
                      ),
                      if (_selectedDrawDate != null) ...[
                        SizedBox(height: 4.h),
                        Text(
                          '开奖时间：17:30',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
                Icon(Icons.chevron_right, color: Colors.grey[400], size: 20.w),
              ],
            ),
          ),
        ),
        if (_selectedDrawDate != null) ...[
          SizedBox(height: 8.h),
          _buildDateRangeHint(),
        ],
      ],
    );
  }

  Widget _buildDateRangeHint() {
    final now = DateTime.now();
    final diff = _selectedDrawDate!.difference(now).inDays;
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.green.shade50,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: Colors.green.shade700, size: 16.w),
          SizedBox(width: 8.w),
          Text(
            '距今 $diff 天后开奖，报名截止时间为开奖当天17:00',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.green.shade700,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRulesCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.blue.shade50,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.blue.shade200),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, color: Colors.blue.shade700, size: 18.w),
              SizedBox(width: 8.w),
              Text(
                '活动规则说明',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade700,
                ),
              ),
            ],
          ),
          SizedBox(height: 10.h),
          _buildRuleItem('用户无需选择套餐，直接报名参与抽奖'),
          _buildRuleItem('每位用户只能参与一次，不可重复报名'),
          _buildRuleItem('参与人数 ≤ 奖品数量时，全部参与者中奖'),
          _buildRuleItem('参与人数 > 奖品数量时，随机抽取中奖用户'),
          _buildRuleItem('中奖后系统随机分配套餐奖励'),
          _buildRuleItem('核销码有效期7天，仅工作日可核销堂食'),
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
                Text('活动参与限制中',
                    style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.bold,
                        color: const Color(0xFFE65100))),
                SizedBox(height: 4.h),
                Text(
                  '您的餐厅因投诉处罚被限制参与幸运的100活动，限制截止：$_restrictUntil',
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

  Widget _buildRuleItem(String text) {
    return Padding(
      padding: EdgeInsets.only(bottom: 6.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('• ',
              style: TextStyle(color: Colors.blue.shade600, fontSize: 13.sp)),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                  fontSize: 13.sp, color: Colors.blue.shade600, height: 1.4),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 50.h,
      child: ElevatedButton(
        onPressed: (_isSubmitting || _isRestricted) ? null : _submit,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFE67E22),
          disabledBackgroundColor: Colors.grey[300],
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
          elevation: 0,
        ),
        child: _isSubmitting
            ? SizedBox(
                width: 22.w,
                height: 22.w,
                child: const CircularProgressIndicator(
                  color: Colors.white,
                  strokeWidth: 2,
                ),
              )
            : Text(
                '创建幸运的100活动',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.white,
                ),
              ),
      ),
    );
  }
}

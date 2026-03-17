import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'activity_dish_select_page.dart';

/// 幸运的100活动配置页面（商家端）
class MerchantLucky100Page extends StatefulWidget {
  const MerchantLucky100Page({super.key});

  @override
  State<MerchantLucky100Page> createState() => _MerchantLucky100PageState();
}

class _MerchantLucky100PageState extends State<MerchantLucky100Page> {
  // 套餐列表：每项 {name, quantity, nameController, quantityController}
  final List<Map<String, dynamic>> _packages = [];

  // 开奖日期（1-7天后，固定17:30）
  DateTime? _selectedDrawDate;
  bool _isSubmitting = false;

  @override
  void initState() {
    super.initState();
    // 默认添加两个示例套餐
    _addPackage(defaultName: '单人餐', defaultQty: 50);
    _addPackage(defaultName: '双人餐', defaultQty: 30);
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
    if (_selectedDrawDate == null) {
      Fluttertoast.showToast(msg: '请选择开奖日期');
      return false;
    }
    return true;
  }

  Future<void> _submit() async {
    if (!_validate()) return;
    setState(() => _isSubmitting = true);

    // TODO: 调用后端API创建幸运的100活动
    // final packages = _packages.map((pkg) => {
    //   'name': (pkg['nameController'] as TextEditingController).text.trim(),
    //   'quantity': int.parse((pkg['quantityController'] as TextEditingController).text),
    // }).toList();
    // final drawTime = DateTime(_selectedDrawDate!.year, _selectedDrawDate!.month,
    //     _selectedDrawDate!.day, 17, 30);
    // await Lucky100Service.createActivity(packages: packages, drawTime: drawTime);

    await Future.delayed(const Duration(seconds: 1)); // 模拟网络请求

    setState(() => _isSubmitting = false);
    Fluttertoast.showToast(
        msg: '活动创建成功！开奖时间：${_formatDate(_selectedDrawDate!)} 17:30');
    Get.back();
  }

  String _formatDate(DateTime d) => '${d.year}年${d.month}月${d.day}日';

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
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            _buildActivityIntro(),
            SizedBox(height: 20.h),
            _buildPackagesSection(),
            SizedBox(height: 20.h),
            _buildTotalPrizesCard(),
            SizedBox(height: 20.h),
            _buildDrawTimeSection(),
            SizedBox(height: 20.h),
            _buildRulesCard(),
            SizedBox(height: 32.h),
            _buildSubmitButton(),
            SizedBox(height: 24.h),
          ],
        ),
      ),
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
      child: Row(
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
                hintStyle: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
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
                hintStyle: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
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
            child:
                Icon(Icons.remove_circle, color: Colors.red[400], size: 22.w),
          ),
        ],
      ),
    );
  }

  Widget _buildTotalPrizesCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: const Color(0xFFE67E22).withOpacity(0.3)),
      ),
      child: Row(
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
            children: [
              Text(
                '$_totalPrizes',
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFE67E22),
                ),
              ),
              SizedBox(width: 4.w),
              Text(
                '份',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
              ),
            ],
          ),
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
        onPressed: _isSubmitting ? null : _submit,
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

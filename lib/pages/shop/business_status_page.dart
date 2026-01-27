import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'dart:convert';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../../utils/permission_helper.dart';

class BusinessStatusPage extends StatefulWidget {
  const BusinessStatusPage({Key? key}) : super(key: key);

  @override
  State<BusinessStatusPage> createState() => _BusinessStatusPageState();
}

class _BusinessStatusPageState extends State<BusinessStatusPage> {
  final ApiService _apiService = ApiService();

  // 加载状态
  bool _isLoading = true;

  // 营业状态：open-营业中, closed-打烊了, booking_only-仅接受预订, manually_stopped-商家手动停业
  String _businessStatus = 'booking_only';

  // 后端营业状态（区别于根据营业时间计算的状态）
  String _backendStatus = 'operating';

  // 今日营业时间
  List<Map<String, String>> _todayHours = [];

  // 预订设置
  int _advanceBookingDays = 0; // 提前预订天数
  bool _acceptBookingWhenClosed = true; // 休息时是否支持预订

  // 店铺信息
  String _shopName = '餐厅名称';
  String? _shopImageUrl;

  @override
  void initState() {
    super.initState();
    _loadBusinessData();
  }

  /// 加载营业数据
  Future<void> _loadBusinessData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 并行加载营业时间和商家信息
      final results = await Future.wait([
        _loadBusinessHours(),
        _loadMerchantInfo(),
      ]);

      setState(() {
        _isLoading = false;
      });
    } catch (e) {
      print('加载营业数据失败：$e');
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 加载营业时间
  Future<void> _loadBusinessHours() async {
    try {
      final response = await _apiService.get(ApiConfig.businessHours);
      final responseData = response.data;

      if (responseData is Map &&
          responseData['code'] == 200 &&
          responseData['data'] != null) {
        final data = responseData['data'];
        final businessHours = data['businessHours'] as Map?;

        if (businessHours != null) {
          // 计算今日营业时间
          _todayHours = _calculateTodayHours(businessHours);

          // 根据营业时间判断当前状态
          _businessStatus = _calculateBusinessStatus();
        }
      }
    } catch (e) {
      print('加载营业时间失败：$e');
    }
  }

  /// 加载商家信息和营业状态
  Future<void> _loadMerchantInfo() async {
    try {
      // 获取营业状态（包含餐厅信息）
      final response = await _apiService.get(ApiConfig.businessStatus);
      final responseData = response.data;

      if (responseData is Map &&
          responseData['success'] == true &&
          responseData['data'] != null) {
        final data = responseData['data'];
        _shopName = data['restaurant_name'] ?? '餐厅名称';
        _backendStatus = data['status'] ?? 'operating';

        // 获取封面图
        final coverImages = data['cover_images'] as List? ?? [];
        if (coverImages.isNotEmpty) {
          _shopImageUrl = coverImages[0];
        }

        // 如果是商家手动停业状态，覆盖计算的状态
        if (_backendStatus == 'manually_stopped') {
          _businessStatus = 'manually_stopped';
        }
      }
    } catch (e) {
      print('加载商家信息失败：$e');
    }
  }

  /// 计算今日营业时间
  List<Map<String, String>> _calculateTodayHours(Map businessHours) {
    final now = DateTime.now();
    final weekdays = [
      'monday',
      'tuesday',
      'wednesday',
      'thursday',
      'friday',
      'saturday',
      'sunday'
    ];
    final todayKey = weekdays[now.weekday - 1];

    final todayData = businessHours[todayKey];

    if (todayData == null) return [];

    if (todayData == '24hours') {
      return [
        {'start': '00:00', 'end': '24:00'}
      ];
    }

    if (todayData is List) {
      return todayData.map<Map<String, String>>((slot) {
        return {
          'start': slot['start']?.toString() ?? '00:00',
          'end': slot['end']?.toString() ?? '00:00',
        };
      }).toList();
    }

    return [];
  }

  /// 计算营业状态
  String _calculateBusinessStatus() {
    if (_todayHours.isEmpty) {
      return 'closed'; // 今日不营业
    }

    final now = DateTime.now();
    final currentTime = now.hour * 60 + now.minute; // 转换为分钟数

    for (final slot in _todayHours) {
      final startTime = _timeToMinutes(slot['start']!);
      final endTime = _timeToMinutes(slot['end']!);

      // 处理跨夜情况
      if (startTime <= endTime) {
        // 正常情况（如12:00-14:00）
        if (currentTime >= startTime && currentTime <= endTime) {
          return 'open';
        }
      } else {
        // 跨夜情况（如22:00-06:00）
        if (currentTime >= startTime || currentTime <= endTime) {
          return 'open';
        }
      }
    }

    return 'booking_only'; // 不在营业时间内，仅接受预订
  }

  /// 将时间字符串转换为分钟数
  int _timeToMinutes(String timeStr) {
    final parts = timeStr.split(':');
    if (parts.length != 2) return 0;

    final hours = int.tryParse(parts[0]) ?? 0;
    final minutes = int.tryParse(parts[1]) ?? 0;

    return hours * 60 + minutes;
  }

  /// 获取营业状态文本
  String get _statusText {
    switch (_businessStatus) {
      case 'open':
        return '营业中';
      case 'closed':
        return '打烊了';
      case 'booking_only':
        return '仅接受预订';
      case 'manually_stopped':
        return '已停止营业';
      default:
        return '未知状态';
    }
  }

  /// 获取营业状态说明
  String get _statusDescription {
    switch (_businessStatus) {
      case 'open':
        return '本店正常营业中。';
      case 'closed':
        return '本店已打烊，暂不接收订单。';
      case 'booking_only':
        return '本店已打烊，仅受收预订订单。';
      case 'manually_stopped':
        return '您已手动停止营业，需要手动恢复营业。';
      default:
        return '';
    }
  }

  /// 获取营业状态颜色
  Color get _statusColor {
    switch (_businessStatus) {
      case 'open':
        return const Color(0xFF4CAF50); // 绿色
      case 'closed':
        return const Color(0xFFFF5252); // 红色
      case 'booking_only':
        return const Color(0xFF81C784); // 浅绿色
      case 'manually_stopped':
        return const Color(0xFFFF9800); // 橙色
      default:
        return Colors.grey;
    }
  }

  /// 格式化营业时间
  String get _formattedHours {
    if (_todayHours.isEmpty) {
      return '今日休息';
    }
    return _todayHours
        .map((slot) => '${slot['start']}-${slot['end']}')
        .join(',');
  }

  /// 停止营业
  void _stopBusiness() {
    // 检查权限
    if (!PermissionHelper.canEditBusinessStatus()) {
      Get.snackbar(
        '权限不足',
        '仅管理员可修改营业状态',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange.withOpacity(0.9),
        colorText: Colors.white,
        margin: EdgeInsets.all(16.w),
        borderRadius: 12.r,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20.r),
            topRight: Radius.circular(20.r),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 顶部拖动条
                Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(height: 24.h),
                // 警告图标
                Container(
                  width: 64.w,
                  height: 64.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF9800).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.pause_circle_outline,
                    size: 36.sp,
                    color: const Color(0xFFFF9800),
                  ),
                ),
                SizedBox(height: 16.h),
                // 标题
                Text(
                  '确认停止营业？',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),
                // 说明文字
                Text(
                  '停止营业后，门店将不再接收新订单。\n您需要手动恢复营业才能继续接单。',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 24.h),
                // 按钮区域
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          side: BorderSide(color: Colors.grey[300]!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.grey[700],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _updateBusinessStatus('manually_stopped');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF9800),
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          '确认停业',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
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
      ),
    );
  }

  /// 恢复营业
  void _resumeBusiness() {
    // 检查权限
    if (!PermissionHelper.canEditBusinessStatus()) {
      Get.snackbar(
        '权限不足',
        '仅管理员可修改营业状态',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange.withOpacity(0.9),
        colorText: Colors.white,
        margin: EdgeInsets.all(16.w),
        borderRadius: 12.r,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20.r),
            topRight: Radius.circular(20.r),
          ),
        ),
        child: SafeArea(
          child: Padding(
            padding: EdgeInsets.all(24.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(height: 24.h),
                Container(
                  width: 64.w,
                  height: 64.w,
                  decoration: BoxDecoration(
                    color: const Color(0xFF4CAF50).withOpacity(0.1),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.play_circle_outline,
                    size: 36.sp,
                    color: const Color(0xFF4CAF50),
                  ),
                ),
                SizedBox(height: 16.h),
                Text(
                  '恢复营业？',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),
                Text(
                  '恢复营业后，门店将重新开始接收订单。',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                    height: 1.5,
                  ),
                  textAlign: TextAlign.center,
                ),
                SizedBox(height: 24.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          side: BorderSide(color: Colors.grey[300]!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.grey[700],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () {
                          Navigator.pop(context);
                          _updateBusinessStatus('operating');
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF4CAF50),
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          '恢复营业',
                          style: TextStyle(
                            fontSize: 16.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.w500,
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
      ),
    );
  }

  /// 更新营业状态（调用API）
  Future<void> _updateBusinessStatus(String newStatus) async {
    try {
      final response = await _apiService.post(
        ApiConfig.businessStatus,
        data: {'status': newStatus},
      );

      if (response.data['success'] == true) {
        setState(() {
          _backendStatus = newStatus;
          if (newStatus == 'manually_stopped') {
            _businessStatus = 'manually_stopped';
          } else if (newStatus == 'operating') {
            // 恢复营业后，重新根据营业时间计算状态
            _businessStatus = _calculateBusinessStatus();
          }
        });
        Get.snackbar(
          '操作成功',
          response.data['message'] ?? '营业状态已更新',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.green.withOpacity(0.9),
          colorText: Colors.white,
          margin: EdgeInsets.all(16.w),
          borderRadius: 12.r,
        );
      } else {
        Get.snackbar(
          '操作失败',
          response.data['message'] ?? '更新失败',
          snackPosition: SnackPosition.TOP,
          backgroundColor: Colors.red.withOpacity(0.9),
          colorText: Colors.white,
          margin: EdgeInsets.all(16.w),
          borderRadius: 12.r,
        );
      }
    } catch (e) {
      print('更新营业状态失败：$e');
      Get.snackbar(
        '网络错误',
        '请检查网络连接',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.red.withOpacity(0.9),
        colorText: Colors.white,
        margin: EdgeInsets.all(16.w),
        borderRadius: 12.r,
      );
    }
  }

  /// 编辑营业时间
  void _editBusinessHours() async {
    // 检查权限
    if (!PermissionHelper.canEditBusinessHours()) {
      // 员工点击时显示权限提示
      Get.snackbar(
        '权限不足',
        '仅管理员可修改营业时间',
        snackPosition: SnackPosition.TOP,
        backgroundColor: Colors.orange.withOpacity(0.9),
        colorText: Colors.white,
        margin: EdgeInsets.all(16.w),
        borderRadius: 12.r,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    // 跳转到营业时间编辑页面
    final result = await Get.toNamed('/shop/business-hours');
    if (result == true) {
      // 刷新营业时间数据
      await _loadBusinessHours();
      setState(() {
        // 触发UI更新
      });
    }
  }

  /// 编辑预订设置
  void _editBookingSettings() {
    // TODO: 跳转到预订设置页面
    Get.snackbar('提示', '预订设置功能开发中');
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20.sp),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '营业状态',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(),
            )
          : Column(
              children: [
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      children: [
                        // 店铺信息卡片
                        Container(
                          color: Colors.grey[100],
                          padding: EdgeInsets.symmetric(vertical: 24.h),
                          child: Column(
                            children: [
                              // 店铺图片
                              Container(
                                width: 80.w,
                                height: 80.w,
                                decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(8),
                                  image: _shopImageUrl != null
                                      ? DecorationImage(
                                          image: NetworkImage(_shopImageUrl!),
                                          fit: BoxFit.cover,
                                        )
                                      : null,
                                ),
                                child: _shopImageUrl == null
                                    ? Icon(
                                        Icons.store,
                                        size: 40.sp,
                                        color: Colors.grey[400],
                                      )
                                    : null,
                              ),
                              SizedBox(height: 12.h),
                              // 店铺名称
                              Text(
                                _shopName,
                                style: TextStyle(
                                  fontSize: 16.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        ),

                        // 员工权限提示
                        if (!PermissionHelper.canEditBusinessStatus()) ...[
                          Container(
                            width: double.infinity,
                            color: Colors.grey[50],
                            padding: EdgeInsets.symmetric(vertical: 8.h),
                            child: Text(
                              '当前为员工账号，仅可查看营业状态',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[500],
                              ),
                              textAlign: TextAlign.center,
                            ),
                          ),
                        ],

                        SizedBox(height: 12.h),

                        // 统一卡片容器
                        Container(
                          margin: EdgeInsets.symmetric(horizontal: 16.w),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.05),
                                blurRadius: 10,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Column(
                            children: [
                              // 营业状态提示
                              Container(
                                margin: EdgeInsets.all(16.w),
                                padding: EdgeInsets.all(16.w),
                                decoration: BoxDecoration(
                                  color: _statusColor.withOpacity(0.1),
                                  borderRadius: BorderRadius.circular(8),
                                  border: Border.all(
                                    color: _statusColor.withOpacity(0.3),
                                    width: 1,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8.w,
                                      height: 8.w,
                                      decoration: BoxDecoration(
                                        color: _statusColor,
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    SizedBox(width: 8.w),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            _statusText,
                                            style: TextStyle(
                                              fontSize: 16.sp,
                                              fontWeight: FontWeight.w600,
                                              color: _statusColor,
                                            ),
                                          ),
                                          SizedBox(height: 4.h),
                                          Text(
                                            _statusDescription,
                                            style: TextStyle(
                                              fontSize: 13.sp,
                                              color: Colors.grey[600],
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),

                              // 今日营业时间
                              ListTile(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 8.h,
                                ),
                                title: Text(
                                  '今日营业时间',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.grey[500],
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: EdgeInsets.only(top: 8.h),
                                  child: Text(
                                    _formattedHours,
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey[400],
                                ),
                                onTap: _editBusinessHours,
                              ),

                              Divider(
                                height: 1.h,
                                thickness: 1,
                                indent: 16.w,
                                endIndent: 16.w,
                              ),

                              // 预订单设置
                              ListTile(
                                contentPadding: EdgeInsets.symmetric(
                                  horizontal: 16.w,
                                  vertical: 8.h,
                                ),
                                title: Text(
                                  '预订单设置',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.grey[500],
                                  ),
                                ),
                                subtitle: Padding(
                                  padding: EdgeInsets.only(top: 8.h),
                                  child: Text(
                                    '提前${_advanceBookingDays}天预订，${_acceptBookingWhenClosed ? "休息时支持预订" : "休息时不支持预订"}',
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.black87,
                                    ),
                                  ),
                                ),
                                trailing: Icon(
                                  Icons.chevron_right,
                                  color: Colors.grey[400],
                                ),
                                onTap: _editBookingSettings,
                              ),

                              SizedBox(height: 8.h),

                              // 提示文字
                              Padding(
                                padding:
                                    EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
                                child: Text(
                                  '停业后，门店将不再接收订单，不会自动恢复营业。',
                                  style: TextStyle(
                                    fontSize: 12.sp,
                                    color: Colors.grey[500],
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ],
                          ),
                        ),

                        SizedBox(height: 32.h),
                      ],
                    ),
                  ),
                ),

                // 底部操作按钮 - 仅管理员可见
                if (PermissionHelper.canEditBusinessStatus())
                  Container(
                    color: Colors.white,
                    padding: EdgeInsets.all(16.w),
                    child: SafeArea(
                      child: SizedBox(
                        width: double.infinity,
                        height: 48.h,
                        child: _businessStatus == 'manually_stopped'
                            // 恢复营业按钮（绿色）
                            ? ElevatedButton(
                                onPressed: _resumeBusiness,
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: const Color(0xFF4CAF50),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                  elevation: 0,
                                ),
                                child: Text(
                                  '恢复营业',
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.white,
                                  ),
                                ),
                              )
                            // 停止营业按钮（普通样式）
                            : OutlinedButton(
                                onPressed: _stopBusiness,
                                style: OutlinedButton.styleFrom(
                                  side: BorderSide(
                                    color: Colors.grey[400]!,
                                    width: 1,
                                  ),
                                  shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12.r),
                                  ),
                                ),
                                child: Text(
                                  '停止营业',
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

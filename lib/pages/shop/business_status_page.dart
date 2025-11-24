import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class BusinessStatusPage extends StatefulWidget {
  const BusinessStatusPage({Key? key}) : super(key: key);

  @override
  State<BusinessStatusPage> createState() => _BusinessStatusPageState();
}

class _BusinessStatusPageState extends State<BusinessStatusPage> {
  // 营业状态：open-营业中, closed-打烊了, booking_only-仅接受预订
  String _businessStatus = 'booking_only';
  
  // 今日营业时间
  List<Map<String, String>> _todayHours = [
    {'start': '00:00', 'end': '02:00'},
    {'start': '18:00', 'end': '24:00'},
  ];
  
  // 预订设置
  int _advanceBookingDays = 0; // 提前预订天数
  bool _acceptBookingWhenClosed = true; // 休息时是否支持预订
  
  // 店铺信息
  String _shopName = '餐厅名称';
  String? _shopImageUrl;

  /// 获取营业状态文本
  String get _statusText {
    switch (_businessStatus) {
      case 'open':
        return '营业中';
      case 'closed':
        return '打烊了';
      case 'booking_only':
        return '仅接受预订';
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
      default:
        return Colors.grey;
    }
  }

  /// 格式化营业时间
  String get _formattedHours {
    return _todayHours
        .map((slot) => '${slot['start']}-${slot['end']}')
        .join(',');
  }

  /// 停止营业
  void _stopBusiness() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认停止营业'),
        content: const Text('停止后，门店将不再接收订单，不会自动恢复营业。'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _businessStatus = 'closed';
              });
              // TODO: 调用API更新营业状态
            },
            child: const Text(
              '确定',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
  }

  /// 编辑营业时间
  void _editBusinessHours() async {
    // 跳转到营业时间编辑页面
    final result = await Get.toNamed('/shop/business-hours');
    if (result == true) {
      // TODO: 刷新营业时间数据
      setState(() {
        // 刷新页面数据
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
      body: Column(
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
                                  crossAxisAlignment: CrossAxisAlignment.start,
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
                          padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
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
          
          // 底部停止营业按钮
          Container(
            color: Colors.white,
            padding: EdgeInsets.all(16.w),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 48.h,
                child: OutlinedButton(
                  onPressed: _businessStatus == 'closed' ? null : _stopBusiness,
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(
                      color: _businessStatus == 'closed'
                          ? Colors.grey[300]!
                          : Colors.grey[400]!,
                      width: 1,
                    ),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                  ),
                  child: Text(
                    _businessStatus == 'closed' ? '已停止营业' : '停止营业',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                      color: _businessStatus == 'closed'
                          ? Colors.grey[400]
                          : Colors.black87,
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

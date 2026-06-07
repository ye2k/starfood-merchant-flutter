import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

class SystemNotificationsPage extends StatefulWidget {
  const SystemNotificationsPage({Key? key}) : super(key: key);

  @override
  State<SystemNotificationsPage> createState() => _SystemNotificationsPageState();
}

class _SystemNotificationsPageState extends State<SystemNotificationsPage> {
  // 当前选中的分类：'全部', '订单', '商品', '活动', '平台', '其他'
  String _selectedCategory = '全部';

  // 分类列表
  final List<String> _categories = ['全部', '订单', '商品', '活动', '平台', '其他'];

  // 模拟通知数据
  final List<Map<String, dynamic>> _allNotifications = [
    {
      'id': 'rec_tag_adopted',
      'category': '平台',
      'title': '推荐标签采纳通知',
      'content': '您的店铺申请的推荐标签「招牌推荐」已被系统采纳！算法推荐权重已调优。',
      'time': '刚刚',
      'isUnread': true,
      'icon': Icons.local_offer,
      'iconColor': const Color(0xFFFF6200),
      'bgColor': const Color(0xFFFFF0E6),
    },
    {
      'id': 'order_payment_success',
      'category': '订单',
      'title': '订单支付成功',
      'content': '订单已支付成功，订单号 20420518000123，实收金额 ¥198.00',
      'time': '刚刚',
      'isUnread': true,
      'icon': Icons.notifications_active,
      'iconColor': const Color(0xFF2F80ED),
      'bgColor': const Color(0xFFE8F2FF),
    },
    {
      'id': 'product_audit_pass',
      'category': '商品',
      'title': '商品审核通过',
      'content': '您提交的商品「简约保温杯 500ml」已通过审核',
      'time': '10分钟前',
      'isUnread': true,
      'icon': Icons.shopping_bag_outlined,
      'iconColor': const Color(0xFF27AE60),
      'bgColor': const Color(0xFFEAF9EE),
    },
    {
      'id': 'platform_activity_notice',
      'category': '活动',
      'title': '平台活动通知',
      'content': '「夏日促销活动」报名已开始，点击查看详情，参与活动可获得更多流量曝光',
      'time': '1小时前',
      'isUnread': false,
      'icon': Icons.campaign,
      'iconColor': const Color(0xFFF2C94C),
      'bgColor': const Color(0xFFFFF9E6),
      'hasAction': true,
    },
    {
      'id': 'account_funds_change',
      'category': '其他',
      'title': '账户资金变动',
      'content': '您的账户有一笔收入到账，金额 ¥256.00，可前往账户余额查看',
      'time': '3小时前',
      'isUnread': false,
      'icon': Icons.account_balance_wallet,
      'iconColor': const Color(0xFF9B51E0),
      'bgColor': const Color(0xFFF3E8FF),
    },
    {
      'id': 'shop_security_reminder',
      'category': '其他',
      'title': '店铺安全提醒',
      'content': '为保障您的店铺安全，建议您定期修改密码并开启二次验证',
      'time': '昨天 18:30',
      'isUnread': false,
      'icon': Icons.security,
      'iconColor': const Color(0xFF2F80ED),
      'bgColor': const Color(0xFFE8F2FF),
    },
    {
      'id': 'system_upgrade_notice',
      'category': '平台',
      'title': '系统升级通知',
      'content': '系统将于 5月20日 02:00-04:00 进行升级维护，期间可能影响部分功能使用',
      'time': '05-18 10:00',
      'isUnread': false,
      'icon': Icons.chat_bubble,
      'iconColor': const Color(0xFF2D9CDB),
      'bgColor': const Color(0xFFE8F6FF),
    },
  ];

  @override
  Widget build(BuildContext context) {
    // 过滤列表
    final List<Map<String, dynamic>> filteredNotifications = _selectedCategory == '全部'
        ? _allNotifications
        : _allNotifications.where((n) => n['category'] == _selectedCategory).toList();

    return Scaffold(
      backgroundColor: const Color(0xFFF9FAFC),
      appBar: AppBar(
        title: Text(
          '系统通知',
          style: TextStyle(
            color: Colors.black87,
            fontWeight: FontWeight.bold,
            fontSize: 18.sp,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20),
          onPressed: () => Get.back(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.black87),
            onPressed: () {
              // 跳转通知设置页面
              Get.toNamed('/settings/notification');
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // 水平滑动分类标签栏
          Container(
            color: Colors.white,
            height: 52.h,
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              itemBuilder: (context, index) {
                final category = _categories[index];
                final isSelected = category == _selectedCategory;
                return GestureDetector(
                  onTap: () {
                    setState(() {
                      _selectedCategory = category;
                    });
                  },
                  child: Container(
                    margin: EdgeInsets.only(right: 12.w),
                    padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: isSelected ? const Color(0xFFEBF3FF) : const Color(0xFFF2F3F5),
                      borderRadius: BorderRadius.circular(20.r),
                    ),
                    child: Center(
                      child: Text(
                        category,
                        style: TextStyle(
                          color: isSelected ? const Color(0xFF1E6CFF) : Colors.black54,
                          fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                          fontSize: 14.sp,
                        ),
                      ),
                    ),
                  ),
                );
              },
            ),
          ),
          SizedBox(height: 8.h),
          // 通知卡片列表
          Expanded(
            child: filteredNotifications.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.notifications_none, size: 64.w, color: Colors.grey[300]),
                        SizedBox(height: 12.h),
                        Text(
                          '暂无相关通知',
                          style: TextStyle(color: Colors.grey[400], fontSize: 14.sp),
                        ),
                      ],
                    ),
                  )
                : ListView.builder(
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    itemCount: filteredNotifications.length + 1,
                    itemBuilder: (context, index) {
                      if (index == filteredNotifications.length) {
                        return Container(
                          padding: EdgeInsets.symmetric(vertical: 24.h),
                          child: Center(
                            child: Text(
                              '没有更多了 ~',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: 12.sp,
                              ),
                            ),
                          ),
                        );
                      }

                      final notification = filteredNotifications[index];
                      final bool isUnread = notification['isUnread'] == true;

                      return GestureDetector(
                        onTap: () {
                          // 点击未读消息变成已读
                          if (isUnread) {
                            setState(() {
                              notification['isUnread'] = false;
                            });
                          }
                          // 可以跳转到对应的通知详情
                          if (notification['id'] == 'rec_tag_adopted') {
                            Get.snackbar(
                              '系统提示',
                              '感谢您对平台的建言献策！推荐标签已全量生效。',
                              snackPosition: SnackPosition.TOP,
                              backgroundColor: Colors.white,
                              colorText: Colors.black87,
                            );
                          }
                        },
                        child: Container(
                          margin: EdgeInsets.only(bottom: 12.h),
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12.r),
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.015),
                                blurRadius: 8,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // 左侧红点及图标
                              Stack(
                                clipBehavior: Clip.none,
                                children: [
                                  Container(
                                    width: 44.w,
                                    height: 44.w,
                                    decoration: BoxDecoration(
                                      color: notification['bgColor'],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      notification['icon'],
                                      color: notification['iconColor'],
                                      size: 22.w,
                                    ),
                                  ),
                                  if (isUnread)
                                    Positioned(
                                      top: -1.h,
                                      left: -1.w,
                                      child: Container(
                                        width: 8.w,
                                        height: 8.w,
                                        decoration: const BoxDecoration(
                                          color: Colors.red,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                    ),
                                ],
                              ),
                              SizedBox(width: 12.w),
                              // 右侧内容
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                      children: [
                                        Text(
                                          notification['title'],
                                          style: TextStyle(
                                            color: Colors.black87,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15.sp,
                                          ),
                                        ),
                                        Text(
                                          notification['time'],
                                          style: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: 12.sp,
                                          ),
                                        ),
                                      ],
                                    ),
                                    SizedBox(height: 6.h),
                                    Text(
                                      notification['content'],
                                      style: TextStyle(
                                        color: Colors.black54,
                                        fontSize: 13.sp,
                                        height: 1.4,
                                      ),
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ],
                                ),
                              ),
                              if (notification['hasAction'] == true) ...[
                                SizedBox(width: 4.w),
                                Icon(
                                  Icons.chevron_right_rounded,
                                  color: Colors.grey[300],
                                  size: 20.w,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
    );
  }
}

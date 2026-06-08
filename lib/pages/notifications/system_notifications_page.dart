import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../settings/notification_settings_page.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../../routes/app_routes.dart';

class SystemNotificationsPage extends StatefulWidget {
  const SystemNotificationsPage({Key? key}) : super(key: key);

  @override
  State<SystemNotificationsPage> createState() =>
      _SystemNotificationsPageState();
}

class _SystemNotificationsPageState extends State<SystemNotificationsPage> {
  final ApiService _apiService = ApiService();
  bool _isFetching = false;

  // 当前选中的分类：'全部', '订单', '商品', '活动', '平台', '其他'
  String _selectedCategory = '全部';

  // 分类列表
  final List<String> _categories = ['全部', '订单', '商品', '活动', '平台', '其他'];

  // 模拟及真实通知数据
  final List<Map<String, dynamic>> _allNotifications = [];

  @override
  void initState() {
    super.initState();
    _fetchNotifications();
  }

  Future<void> _fetchNotifications() async {
    try {
      setState(() {
        _isFetching = true;
      });
      final response = await _apiService.get(ApiConfig.merchantNotifications);
      if (response.data['success'] == true) {
        final List list = response.data['data'] as List;
        setState(() {
          _allNotifications.clear();
          _allNotifications.addAll(list.map((item) {
            final String notificationType = item['notification_type'] ?? '';
            final String category = item['category'] ?? '其他';

            IconData icon = Icons.notifications_active;
            Color iconColor = const Color(0xFF2F80ED);
            Color bgColor = const Color(0xFFE8F2FF);

            if (notificationType == 'tag_apply' || category == '平台') {
              icon = Icons.local_offer;
              iconColor = const Color(0xFFFF6200);
              bgColor = const Color(0xFFFFF0E6);
            } else if (notificationType == 'order' || category == '订单') {
              icon = Icons.notifications_active;
              iconColor = const Color(0xFF2F80ED);
              bgColor = const Color(0xFFE8F2FF);
            } else if (notificationType == 'dish' || category == '商品') {
              icon = Icons.shopping_bag;
              iconColor = const Color(0xFF27AE60);
              bgColor = const Color(0xFFEAF9EE);
            } else if (notificationType == 'activity' || category == '活动') {
              icon = Icons.campaign;
              iconColor = const Color(0xFFFA8C16);
              bgColor = const Color(0xFFFFF7E6);
            } else if (notificationType == 'funds') {
              icon = Icons.account_balance_wallet;
              iconColor = const Color(0xFF722ED1);
              bgColor = const Color(0xFFF9F0FF);
            } else if (notificationType == 'security') {
              icon = Icons.verified_user;
              iconColor = const Color(0xFF1890FF);
              bgColor = const Color(0xFFE6F7FF);
            } else if (notificationType == 'upgrade') {
              icon = Icons.sms;
              iconColor = const Color(0xFF1890FF);
              bgColor = const Color(0xFFE6F7FF);
            }

            return {
              'id': item['id'],
              'category': category,
              'notification_type': notificationType,
              'title': item['title'] ?? '',
              'content': item['content'] ?? '',
              'time': item['time'] ?? '刚刚',
              'isUnread': item['isUnread'] == true,
              'icon': icon,
              'iconColor': iconColor,
              'bgColor': bgColor,
            };
          }).toList());
          _isFetching = false;
        });
      } else {
        setState(() {
          _isFetching = false;
        });
      }
    } catch (e) {
      print('❌ [系统通知] 获取通知数据失败: $e');
      setState(() {
        _isFetching = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    // 过滤列表
    final List<Map<String, dynamic>> filteredNotifications =
        _selectedCategory == '全部'
            ? _allNotifications
            : _allNotifications
                .where((n) => n['category'] == _selectedCategory)
                .toList();

    return Scaffold(
      backgroundColor: Colors.white,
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
        surfaceTintColor: Colors.white,
        scrolledUnderElevation: 0,
        elevation: 0,
        leading: IconButton(
          icon:
              const Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20),
          onPressed: () => Get.back(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.settings_outlined, color: Colors.black87),
            onPressed: () {
              // 跳转通知设置页面
              Get.to(() => const NotificationSettingsPage());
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
                    padding:
                        EdgeInsets.symmetric(horizontal: 18.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFF0F5FF)
                          : Colors.transparent,
                      borderRadius: BorderRadius.circular(20.r),
                      border: isSelected
                          ? Border.all(
                              color: const Color(0xFFD0E1FF), width: 1.w)
                          : null,
                    ),
                    child: Center(
                      child: Text(
                        category,
                        style: TextStyle(
                          color: isSelected
                              ? const Color(0xFF2F80ED)
                              : const Color(0xFF909399),
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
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
            child: _isFetching && filteredNotifications.isEmpty
                ? const Center(
                    child: CircularProgressIndicator(
                      color: Color(0xFFFF6B35),
                    ),
                  )
                : filteredNotifications.isEmpty
                    ? Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(Icons.notifications_none,
                                size: 64.w, color: Colors.grey[300]),
                            SizedBox(height: 12.h),
                            Text(
                              '暂无相关通知',
                              style: TextStyle(
                                  color: Colors.grey[400], fontSize: 14.sp),
                            ),
                          ],
                        ),
                      )
                    : ListView.builder(
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.w, vertical: 8.h),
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
                          final bool isUnread =
                              notification['isUnread'] == true;

                          return GestureDetector(
                            onTap: () async {
                              // 点击未读消息变成已读
                              if (isUnread) {
                                setState(() {
                                  notification['isUnread'] = false;
                                });
                                try {
                                  await _apiService.post(
                                    '/merchant/notifications/',
                                    data: {'id': notification['id']},
                                  );
                                } catch (e) {
                                  print('❌ [系统通知] 标记已读失败: $e');
                                }
                              }

                              // 根据通知类型/分类跳转到对应页面
                              final String type =
                                  notification['notification_type'] ?? '';
                              final String category =
                                  notification['category'] ?? '';

                              if (type == 'tag_apply' || category == '平台') {
                                // 跳转到标签申请审核详情页面
                                Get.toNamed(AppRoutes.tagApplicationDetail,
                                    arguments: notification);
                              } else if (type == 'order' || category == '订单') {
                                // 跳转到待处理订单
                                Get.toNamed(AppRoutes.pendingOrders);
                              } else if (type == 'activity' ||
                                  category == '活动') {
                                // 跳转到商家活动参与页面
                                Get.toNamed(AppRoutes.merchantActivities);
                              } else if (type == 'dish' || category == '商品') {
                                // 跳转到商品管理页面
                                Get.toNamed(AppRoutes.dishList);
                              } else {
                                // 显示详情弹窗作为 fallback
                                Get.dialog(
                                  AlertDialog(
                                    title: Text(
                                      notification['title'],
                                      style: const TextStyle(
                                          fontWeight: FontWeight.bold),
                                    ),
                                    content: Text(
                                      notification['content'],
                                      style: const TextStyle(
                                          fontSize: 14, height: 1.4),
                                    ),
                                    actions: [
                                      TextButton(
                                        onPressed: () => Get.back(),
                                        child: const Text('确定'),
                                      ),
                                    ],
                                  ),
                                );
                              }
                            },
                            child: Container(
                              margin: EdgeInsets.only(bottom: 12.h),
                              padding: EdgeInsets.symmetric(
                                  horizontal: 16.w, vertical: 16.h),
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
                                          top: -2.h,
                                          left: -2.w,
                                          child: Container(
                                            width: 10.w,
                                            height: 10.w,
                                            decoration: BoxDecoration(
                                              color: Colors.red,
                                              shape: BoxShape.circle,
                                              border: Border.all(
                                                color: Colors.white,
                                                width: 1.5.w,
                                              ),
                                            ),
                                          ),
                                        ),
                                    ],
                                  ),
                                  SizedBox(width: 12.w),
                                  // 中间内容 (标题 + 内容)
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          notification['title'],
                                          style: TextStyle(
                                            color: Colors.black87,
                                            fontWeight: FontWeight.bold,
                                            fontSize: 15.sp,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        SizedBox(height: 8.h),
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
                                  SizedBox(width: 12.w),
                                  // 右侧: 时间在上，指示器在下
                                  Column(
                                    crossAxisAlignment: CrossAxisAlignment.end,
                                    children: [
                                      Text(
                                        notification['time'],
                                        style: TextStyle(
                                          color: Colors.grey[400],
                                          fontSize: 12.sp,
                                        ),
                                      ),
                                      SizedBox(height: 12.h),
                                      Icon(
                                        Icons.chevron_right_rounded,
                                        color: Colors.grey[300],
                                        size: 20.w,
                                      ),
                                    ],
                                  ),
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

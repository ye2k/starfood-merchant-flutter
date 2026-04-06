import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'merchant_activity_detail_page.dart';
import 'merchant_activity_detail_display_page.dart';
import 'merchant_lucky100_page.dart';
import 'merchant_ephemeral_dish_page.dart';
import '../../controllers/activity_controller.dart';

class MerchantActivitiesPage extends StatelessWidget {
  const MerchantActivitiesPage({super.key});

  @override
  Widget build(BuildContext context) {
    final ActivityController controller = Get.put(ActivityController());

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        title: Text(
          '参与活动1',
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
      body: Obx(() {
        if (controller.isLoading.value && controller.activities.isEmpty) {
          return const Center(child: CircularProgressIndicator());
        }

        if (controller.hasError() && controller.activities.isEmpty) {
          return Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(Icons.error_outline, size: 64.w, color: Colors.grey),
                SizedBox(height: 16.h),
                Text(controller.errorMessage.value),
                SizedBox(height: 16.h),
                ElevatedButton(
                  onPressed: controller.loadActivities,
                  child: const Text('重试'),
                ),
              ],
            ),
          );
        }

        return RefreshIndicator(
          onRefresh: controller.refreshActivities,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 页面说明
                _buildPageDescription(),

                // 投诉惩罚限制横幅
                if (controller.complaintRestricted.value) ...[
                  SizedBox(height: 16.h),
                  _buildRestrictionBanner(controller.restrictUntil.value),
                ],

                SizedBox(height: 24.h),

                // 活动统计卡片
                _buildActivityStats(controller),

                SizedBox(height: 24.h),

                // 昙花一现活动入口（独立模块，始终显示）
                _buildEphemeralDishCard(),

                SizedBox(height: 24.h),

                // 活动列表标题
                Text(
                  '平台活动',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),

                SizedBox(height: 16.h),

                // 活动列表
                if (controller.activities.isEmpty)
                  Center(
                    child: Padding(
                      padding: EdgeInsets.symmetric(vertical: 32.h),
                      child: Column(
                        children: [
                          Icon(Icons.event_busy,
                              size: 64.w, color: Colors.grey),
                          SizedBox(height: 16.h),
                          Text(
                            '暂无可参与的活动',
                            style: TextStyle(
                              color: Colors.grey[600],
                              fontSize: 16.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else
                  ...controller.activities.map(
                      (activity) => _buildActivityCard(activity, controller)),
              ],
            ),
          ),
        );
      }),
    );
  }

  Widget _buildRestrictionBanner(String restrictUntil) {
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
                    color: const Color(0xFFE65100),
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '您的餐厅因投诉处罚被限制参与以下活动（黑月八号、十周年庆典、家乡年夜饭、幸运的100），限制截止：$restrictUntil',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: const Color(0xFFBF360C),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPageDescription() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.blue.shade50,
            Colors.blue.shade100,
          ],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.white),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline,
                color: Colors.blue.shade700,
                size: 20.w,
              ),
              SizedBox(width: 8.w),
              Text(
                '活动说明',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.blue.shade700,
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          Text(
            '• 平台活动可提升曝光与客流\n• 开启后将按活动规则自动执行\n• 点击卡片进入活动详情页面',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.blue.shade600,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityStats(ActivityController controller) {
    final stats = controller.getStats();
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _buildStatItem('已参与', '${stats['participating'] ?? 0}',
                Colors.green, Icons.check_circle_outline),
          ),
          Container(
            width: 1,
            height: 40.h,
            color: Colors.grey[300],
          ),
          Expanded(
            child: _buildStatItem('可参与', '${stats['available'] ?? 0}',
                Colors.orange, Icons.access_time),
          ),
          Container(
            width: 1,
            height: 40.h,
            color: Colors.grey[300],
          ),
          Expanded(
            child: _buildStatItem(
                '总活动', '${stats['total'] ?? 0}', Colors.blue, Icons.campaign),
          ),
        ],
      ),
    );
  }

  Widget _buildStatItem(
      String title, String value, Color color, IconData icon) {
    return Column(
      children: [
        Icon(icon, color: color, size: 24.w),
        SizedBox(height: 8.h),
        Text(
          value,
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        SizedBox(height: 4.h),
        Text(
          title,
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey[600],
          ),
        ),
      ],
    );
  }

  Widget _buildActivityCard(
      Map<String, dynamic> activity, ActivityController controller) {
    final bool isParticipating = activity['isParticipating'];
    final Color cardColor = _parseColor(activity['color']);

    return Container(
      margin: EdgeInsets.only(bottom: 16.h),
      child: GestureDetector(
        onTap: () {
          // 幸运的100活动跳转专属配置页面
          if (activity['id'] == 'lucky_100') {
            Get.to(
              () => const MerchantLucky100Page(),
              transition: Transition.rightToLeft,
            );
            return;
          }
          // 昙花一现活动跳转专属管理页面
          if (activity['id'] == 'ephemeral_dish') {
            Get.to(
              () => const MerchantEphemeralDishPage(),
              transition: Transition.rightToLeft,
            );
            return;
          }
          // 根据参与状态显示不同页面
          if (isParticipating) {
            // 已参与 -> 显示查看模式页面
            Get.to(
              () => MerchantActivityDetailDisplayPage(
                activity: activity,
                controller: controller,
              ),
              transition: Transition.rightToLeft,
            );
          } else {
            // 未参与 -> 显示编辑模式页面
            Get.to(
              () => MerchantActivityDetailPage(
                activity: activity,
                controller: controller,
              ),
              transition: Transition.rightToLeft,
            );
          }
        },
        child: Container(
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: Colors.white,
              width: 1,
            ),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withOpacity(0.05),
                blurRadius: 8,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          child: Row(
            children: [
              // 活动图标
              Container(
                width: 60.w,
                height: 60.w,
                decoration: BoxDecoration(
                  color: cardColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(30.r),
                ),
                child: Icon(
                  _parseIcon(activity['icon']),
                  color: cardColor,
                  size: 28.w,
                ),
              ),

              SizedBox(width: 16.w),

              // 活动信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          activity['title'],
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        if (activity['complaint_restricted'] == true)
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFF6B35).withOpacity(0.12),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Text(
                              '禁止参与',
                              style: TextStyle(
                                fontSize: 10.sp,
                                color: const Color(0xFFE65100),
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          )
                        else if (isParticipating)
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: Colors.green.withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Text(
                              '已参与',
                              style: TextStyle(
                                fontSize: 10.sp,
                                color: Colors.green.shade700,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          )
                        else if (activity['id'] == 'black_eighth' &&
                            activity['activityPhaseDisplay'] != null)
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: _getPhaseColor(activity['activityPhase'])
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(10.r),
                            ),
                            child: Text(
                              activity['activityPhaseDisplay'],
                              style: TextStyle(
                                fontSize: 10.sp,
                                color:
                                    _getPhaseColor(activity['activityPhase']),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      activity['subtitle'],
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: cardColor,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Text(
                      activity['description'],
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Icon(
                              Icons.local_offer,
                              size: 14.w,
                              color: Colors.red.shade600,
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              activity['discount'],
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.bold,
                                color: Colors.red.shade600,
                              ),
                            ),
                          ],
                        ),
                        Row(
                          children: [
                            Icon(
                              Icons.schedule,
                              size: 14.w,
                              color: Colors.grey[500],
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              activity['duration'],
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ),
              ),

              SizedBox(width: 8.w),

              Icon(
                Icons.arrow_forward_ios,
                color: Colors.grey[400],
                size: 16.w,
              ),
            ],
          ),
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _getActivities() {
    return [
      {
        'id': 'today_nopay',
        'title': '今天不买单（👑 会员专属）',
        'subtitle': '免单活动',
        'description': '顾客消费可享受免单机会',
        'discount': '免单',
        'duration': '每天',
        'color': '#2196F3',
        'icon': 'free_breakfast',
        'isParticipating': false,
        'rules': '随机为顾客提供免单机会，提升店铺人气',
        'cost': '商家承担免单成本，平台提供流量支持',
      },
      {
        'id': 'surprise_dinner',
        'title': '惊喜年夜饭',
        'subtitle': '新年特惠',
        'description': '年夜饭优惠活动',
        'discount': '8-9折',
        'duration': '春节期间',
        'color': '#E74C3C',
        'icon': 'celebration',
        'isParticipating': true,
        'rules': '春节期间为顾客提供年夜饭优惠，增加节日氛围',
        'cost': '商家承担折扣成本，平台提供专题推广',
      },
      {
        'id': 'tenth_anniversary',
        'title': '十周年庆典',
        'subtitle': '资深商家专享',
        'description': '十年以上商家庆典活动',
        'discount': '7折',
        'duration': '3天',
        'color': '#9B59B6',
        'icon': 'cake',
        'isParticipating': false,
        'rules': '仅限经营10年以上的商家参与，连续3天优惠活动',
        'cost': '商家承担7折成本，平台重点推荐位展示',
      },
      {
        'id': 'black_eighth',
        'title': '黑月八号',
        'subtitle': '每月限时',
        'description': '每月5号神秘优惠',
        'discount': '5折',
        'duration': '每月5号',
        'color': '#2C3E50',
        'icon': 'nightlight_round',
        'isParticipating': false,
        'rules': '每月5号当天提供5折优惠，限时24小时',
        'cost': '商家承担5折成本，平台首页推荐',
        'activityPhase': 'registration', // 模拟数据，实际从后端获取
        'activityPhaseDisplay': '报名进行中',
        'canRegister': true,
        'statusMessage': '报名截止时间：2026年3月4日 23:59',
      },
      {
        'id': 'lucky_100',
        'title': '幸运的100',
        'subtitle': '抓奖抽奖',
        'description': '商家提供套餐奖品，用户参与抽奖，系统定时开奖',
        'discount': '免单套餐',
        'duration': '1-7天',
        'color': '#E67E22',
        'icon': 'emoji_events',
        'isParticipating': false,
        'rules': '商家设定套餐奖品池，在指定时间开奖，随机抽取中奖用户',
        'cost': '商家承担奖品成本，平台提供活动推广',
      },
    ];
  }

  Color _parseColor(String colorString) {
    try {
      return Color(int.parse(colorString.replaceFirst('#', '0xFF')));
    } catch (e) {
      return Colors.grey;
    }
  }

  // 昙花一现活动独立入口卡片
  Widget _buildEphemeralDishCard() {
    return GestureDetector(
      onTap: () => Get.to(
        () => const MerchantEphemeralDishPage(),
        transition: Transition.rightToLeft,
      ),
      child: Container(
        padding: EdgeInsets.all(16.w),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFF9B59B6).withOpacity(0.08),
              const Color(0xFF8E44AD).withOpacity(0.04),
            ],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
              color: const Color(0xFF9B59B6).withOpacity(0.25), width: 1.5),
        ),
        child: Row(
          children: [
            Container(
              width: 56.w,
              height: 56.w,
              decoration: BoxDecoration(
                color: const Color(0xFF9B59B6).withOpacity(0.12),
                borderRadius: BorderRadius.circular(28.r),
              ),
              child: Icon(
                Icons.local_florist,
                color: const Color(0xFF9B59B6),
                size: 28.w,
              ),
            ),
            SizedBox(width: 14.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '昙花一现',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 7.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFF9B59B6).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(10.r),
                        ),
                        child: Text(
                          '自营活动',
                          style: TextStyle(
                            fontSize: 10.sp,
                            color: const Color(0xFF9B59B6),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    '限时限量菜品活动',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFF9B59B6),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    '指定菜品在限定时间与库存内上架，售完或到时间后自动下架',
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                  ),
                  SizedBox(height: 8.h),
                  Row(
                    children: [
                      Icon(Icons.local_offer,
                          size: 13.w, color: Colors.red.shade600),
                      SizedBox(width: 4.w),
                      Text(
                        '限时 · 限量 · 唯一',
                        style: TextStyle(
                          fontSize: 13.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade600,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            SizedBox(width: 8.w),
            Icon(Icons.arrow_forward_ios, color: Colors.grey[400], size: 16.w),
          ],
        ),
      ),
    );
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
      case 'emoji_events':
        return Icons.emoji_events;
      default:
        return Icons.local_activity;
    }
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
}

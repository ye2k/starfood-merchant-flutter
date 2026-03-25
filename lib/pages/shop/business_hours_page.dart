import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'dart:convert';
import '../../services/api_service.dart';
import '../../config/api_config.dart';

class BusinessHoursPage extends StatefulWidget {
  const BusinessHoursPage({Key? key}) : super(key: key);

  @override
  State<BusinessHoursPage> createState() => _BusinessHoursPageState();
}

class _BusinessHoursPageState extends State<BusinessHoursPage>
    with TickerProviderStateMixin {
  final ApiService _apiService = ApiService();

  // 时间冲突提示状态 Map<groupIndex, hasConflict>
  Map<int, bool> _timeConflictMap = {};

  // 动画控制器映射 Map<groupIndex_slotIndex, AnimationController>
  Map<String, AnimationController> _animationControllers = {};

  // 营业日组列表（每组最多3个时段）
  List<BusinessDayGroup> _dayGroups = [
    BusinessDayGroup(
      days: [1, 2, 3], // 周一到周三
      is24Hours: false,
      timeSlots: [
        TimeSlot(startTime: '11:00', endTime: '14:00'),
        TimeSlot(startTime: '17:00', endTime: '22:00'),
      ],
    ),
    BusinessDayGroup(
      days: [4, 5, 6, 7], // 周四到周日
      is24Hours: false,
      timeSlots: [
        TimeSlot(startTime: '09:00', endTime: '次日05:00'),
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    // 初始化时检查所有营业日组的时间冲突
    for (int i = 0; i < _dayGroups.length; i++) {
      _timeConflictMap[i] = _hasTimeConflictInGroup(i);
    }
    // 加载现有的营业时间
    _loadBusinessHours();
  }

  /// 加载现有的营业时间
  Future<void> _loadBusinessHours() async {
    try {
      final response = await _apiService.get(ApiConfig.businessHours);
      final responseData = response.data;

      if (responseData is Map &&
          responseData['code'] == 200 &&
          responseData['data'] != null) {
        final data = responseData['data'];
        final dayGroups = data is Map ? data['dayGroups'] as List? : null;

        if (dayGroups != null && dayGroups.isNotEmpty) {
          setState(() {
            _dayGroups = dayGroups.map((group) {
              return BusinessDayGroup(
                days: List<int>.from(group['days'] ?? []),
                is24Hours: group['is24Hours'] ?? false,
                timeSlots: (group['timeSlots'] as List? ?? []).map((slot) {
                  return TimeSlot(
                    startTime: slot['startTime'] ?? '09:00',
                    endTime: slot['endTime'] ?? '22:00',
                  );
                }).toList(),
              );
            }).toList();

            // 重新检查时间冲突
            for (int i = 0; i < _dayGroups.length; i++) {
              _timeConflictMap[i] = _hasTimeConflictInGroup(i);
            }
          });
        }
      }
    } catch (e) {
      print('加载营业时间失败：$e');
      // 使用默认数据，不显示错误提示
    }
  }

  @override
  void dispose() {
    // 清理所有动画控制器
    _animationControllers.forEach((key, controller) {
      controller.dispose();
    });
    super.dispose();
  }

  /// 获取当前营业时间摘要
  String get _currentSummary {
    // TODO: 根据实际数据生成摘要
    return '00:00~23:59';
  }

  /// 保存营业时间
  Future<void> _saveBusinessHours() async {
    // 验证每个营业日组至少选中一天
    for (int i = 0; i < _dayGroups.length; i++) {
      if (_dayGroups[i].days.isEmpty) {
        Get.snackbar(
          '验证失败',
          '第${i + 1}个营业日组未选择任何营业日，请至少选择一天',
          backgroundColor: Colors.red.withOpacity(0.8),
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 2),
        );
        return;
      }
    }

    // 检查是否有时间冲突
    for (int i = 0; i < _dayGroups.length; i++) {
      if (_timeConflictMap[i] == true) {
        Get.snackbar(
          '验证失败',
          '第${i + 1}个营业日组存在时间段重叠，请修正后再保存',
          backgroundColor: Colors.red.withOpacity(0.8),
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 2),
        );
        return;
      }
    }

    try {
      // 准备API数据
      final requestData = {
        'dayGroups': _dayGroups
            .map((group) => {
                  'days': group.days,
                  'is24Hours': group.is24Hours,
                  'timeSlots': group.timeSlots
                      .map((slot) => {
                            'startTime': slot.startTime,
                            'endTime': slot.endTime,
                          })
                      .toList(),
                })
            .toList(),
      };

      // 调用API保存营业时间
      final response = await _apiService.post(
        ApiConfig.businessHours,
        data: requestData,
      );
      final responseData = response.data;

      if (responseData is Map && responseData['code'] == 200) {
        Get.back(result: true);
        Get.snackbar(
          '成功',
          '营业时间已保存',
          backgroundColor: Colors.green.withOpacity(0.8),
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 2),
        );
      } else {
        final message =
            (responseData is Map && responseData.containsKey('message'))
                ? responseData['message'].toString()
                : '保存营业时间失败';
        Get.snackbar(
          '保存失败',
          message,
          backgroundColor: Colors.red.withOpacity(0.8),
          colorText: Colors.white,
          snackPosition: SnackPosition.TOP,
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      Get.snackbar(
        '网络错误',
        '保存营业时间失败：$e',
        backgroundColor: Colors.red.withOpacity(0.8),
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 2),
      );
    }
  }

  /// 获取所有已被选中的日期
  Set<int> _getAllSelectedDays() {
    final Set<int> selectedDays = {};
    for (var group in _dayGroups) {
      selectedDays.addAll(group.days);
    }
    return selectedDays;
  }

  /// 获取未被选中的日期
  List<int> _getAvailableDays() {
    final selectedDays = _getAllSelectedDays();
    final List<int> available = [];
    for (int i = 1; i <= 7; i++) {
      if (!selectedDays.contains(i)) {
        available.add(i);
      }
    }
    return available;
  }

  /// 检查是否还有可添加的营业日
  bool _hasAvailableDays() {
    return _getAvailableDays().isNotEmpty;
  }

  /// 添加新的营业日组
  void _addDayGroup() {
    final availableDays = _getAvailableDays();
    if (availableDays.isEmpty) {
      Get.snackbar(
        '提示',
        '所有日期都已被选中，无法添加新的营业日',
        backgroundColor: Colors.orange.withOpacity(0.8),
        colorText: Colors.white,
        snackPosition: SnackPosition.TOP,
        duration: const Duration(seconds: 2),
      );
      return;
    }

    setState(() {
      _dayGroups.add(
        BusinessDayGroup(
          days: [availableDays.first], // 默认选中第一个可用日期
          is24Hours: false,
          timeSlots: [
            TimeSlot(startTime: '09:00', endTime: '22:00'),
          ],
        ),
      );
    });
  }

  /// 删除营业日组
  void _removeDayGroup(int index) {
    setState(() {
      // 清理该组的时间冲突状态
      _timeConflictMap.remove(index);

      // 清理该组的动画控制器
      final keysToRemove = <String>[];
      _animationControllers.forEach((key, controller) {
        if (key.startsWith('${index}_')) {
          controller.dispose();
          keysToRemove.add(key);
        }
      });
      for (var key in keysToRemove) {
        _animationControllers.remove(key);
      }

      // 删除营业日组
      _dayGroups.removeAt(index);

      // 重新映射剩余组的键值
      final newConflictMap = <int, bool>{};
      final newAnimationControllers = <String, AnimationController>{};

      _timeConflictMap.forEach((key, value) {
        if (key > index) {
          newConflictMap[key - 1] = value;
        } else if (key < index) {
          newConflictMap[key] = value;
        }
      });

      _animationControllers.forEach((key, controller) {
        final parts = key.split('_');
        final gIndex = int.parse(parts[0]);
        final sIndex = parts[1];

        if (gIndex > index) {
          newAnimationControllers['${gIndex - 1}_$sIndex'] = controller;
        } else if (gIndex < index) {
          newAnimationControllers[key] = controller;
        }
      });

      _timeConflictMap = newConflictMap;
      _animationControllers = newAnimationControllers;
    });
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
          '日常营业时间1',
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
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 当前营业时间提示
                  // Container(
                  //   color: Colors.white,
                  //   padding: EdgeInsets.all(16.w),
                  //   child: Row(
                  //     children: [
                  //       Icon(
                  //         Icons.info_outline,
                  //         size: 16.sp,
                  //         color: Colors.grey[500],
                  //       ),
                  //       SizedBox(width: 8.w),
                  //       // Expanded(
                  //       //   child: Text(
                  //       //     '零售目前设为一个营业时间：$_currentSummary',
                  //       //     style: TextStyle(
                  //       //       fontSize: 13.sp,
                  //       //       color: Colors.grey[600],
                  //       //     ),
                  //       //   ),
                  //       // ),
                  //     ],
                  //   ),
                  // ),

                  SizedBox(height: 12.h),

                  // 营业时间标题
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 12.h),
                    child: Text(
                      '营业时间',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ),

                  // 营业日组列表
                  ...List.generate(_dayGroups.length, (index) {
                    return _buildDayGroupCard(index, _dayGroups[index]);
                  }),

                  // 添加营业日按钮（当有空缺日期时显示）
                  if (_hasAvailableDays())
                    Container(
                      margin:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      child: InkWell(
                        onTap: _addDayGroup,
                        borderRadius: BorderRadius.circular(12.r),
                        child: Container(
                          padding: EdgeInsets.all(16.w),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: const Color(0xFFFF3B30).withOpacity(0.3),
                              width: 1,
                              style: BorderStyle.solid,
                            ),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add_circle_outline,
                                color: const Color(0xFFFF3B30),
                                size: 22.sp,
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                '添加营业日',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  color: const Color(0xFFFF3B30),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),

                  SizedBox(height: 80.h),
                ],
              ),
            ),
          ),

          // 底部保存按钮
          Container(
            color: Colors.white,
            padding: EdgeInsets.all(16.w),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: _saveBusinessHours,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF3B30),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    '保存',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                      color: Colors.white,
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

  /// 构建营业日组卡片
  Widget _buildDayGroupCard(int groupIndex, BusinessDayGroup group) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 营业日标题和删除按钮
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Colors.grey[100]!,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF3B30).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '营业日',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFFFF3B30),
                    ),
                  ),
                ),
                const Spacer(),
                if (_dayGroups.length > 1)
                  IconButton(
                    icon: Icon(
                      Icons.delete_outline,
                      color: Colors.grey[400],
                      size: 20.sp,
                    ),
                    onPressed: () => _removeDayGroup(groupIndex),
                  ),
              ],
            ),
          ),

          // 日常营业时间显示
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '日常营业时间：',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[600],
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  _formatDayGroupTime(group),
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 16.h),

          // 日期选择（周一到周日）
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 12.h, 16.w, 0),
            child: Row(
              children: List.generate(7, (index) {
                final dayIndex = index + 1; // 1=周一, 7=周日
                final isSelected = group.days.contains(dayIndex);
                final isDisabled = _isDayUsedByOtherGroup(groupIndex, dayIndex);
                return Expanded(
                  child: Padding(
                    padding: EdgeInsets.symmetric(horizontal: 2.w),
                    child: _buildDayChip(
                      groupIndex,
                      dayIndex,
                      _getDayName(dayIndex),
                      isSelected,
                      isDisabled,
                    ),
                  ),
                );
              }),
            ),
          ),

          // 最少选中一天的提示
          if (group.days.length == 1)
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 0),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.orange[400],
                    size: 14.sp,
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    '日常营业时间最少选中一天',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.orange[600],
                    ),
                  ),
                ],
              ),
            ),

          SizedBox(height: 16.h),

          // 营业时段选项
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '营业时段',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),
                Row(
                  children: [
                    Radio<bool>(
                      value: true,
                      groupValue: group.is24Hours,
                      onChanged: (value) {
                        setState(() {
                          group.is24Hours = value!;
                        });
                      },
                      activeColor: const Color(0xFFFF3B30),
                    ),
                    Text(
                      '24小时营业',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(width: 24.w),
                    Radio<bool>(
                      value: false,
                      groupValue: group.is24Hours,
                      onChanged: (value) {
                        setState(() {
                          group.is24Hours = value!;
                        });
                      },
                      activeColor: const Color(0xFFFF3B30),
                    ),
                    Text(
                      '固定时间营业',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                // 提示
                Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 14.sp,
                      color: Colors.grey[400],
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      '营业时段支持跨天设置',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),

          // 时间段列表
          if (!group.is24Hours) ...[
            SizedBox(height: 16.h),
            ...List.generate(group.timeSlots.length, (slotIndex) {
              return _buildTimeSlot(
                  groupIndex, slotIndex, group.timeSlots[slotIndex]);
            }),
            // 时间冲突提示
            if (_timeConflictMap[groupIndex] == true)
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
                child: Row(
                  children: [
                    Icon(
                      Icons.error_outline,
                      color: Colors.red[400],
                      size: 16.sp,
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      '请不要重复选择时段',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.red[400],
                      ),
                    ),
                  ],
                ),
              ),
            // 新增时段按钮
            if (group.timeSlots.length < 3)
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 16.h),
                child: InkWell(
                  onTap: () {
                    // 触感反馈
                    HapticFeedback.lightImpact();

                    setState(() {
                      final newSlotIndex = group.timeSlots.length;
                      group.timeSlots.add(
                        TimeSlot(startTime: '09:00', endTime: '22:00'),
                      );
                      // 新增后检查冲突
                      _timeConflictMap[groupIndex] =
                          _hasTimeConflictInGroup(groupIndex);

                      // 为新时段创建动画控制器
                      final key = '${groupIndex}_$newSlotIndex';
                      final controller = AnimationController(
                        duration: const Duration(milliseconds: 400),
                        vsync: this,
                      );
                      _animationControllers[key] = controller;

                      // 启动动画
                      controller.forward();
                    });
                  },
                  child: Row(
                    children: [
                      Icon(
                        Icons.add_circle,
                        color: const Color(0xFFFF3B30),
                        size: 20.sp,
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '新增时段（最多3段）',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF3B30),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            if (group.timeSlots.length >= 3)
              Padding(
                padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 16.h),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline,
                      color: Colors.grey[400],
                      size: 16.sp,
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '已达到最多3个时段',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ),
          ] else ...[
            SizedBox(height: 8.h),
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
              child: Row(
                children: [
                  Icon(
                    Icons.info_outline,
                    color: Colors.grey[400],
                    size: 14.sp,
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    '24小时营业模式',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 构建星期选择芯片
  Widget _buildDayChip(int groupIndex, int dayIndex, String label,
      bool isSelected, bool isDisabled) {
    return InkWell(
      onTap: isDisabled
          ? null
          : () {
              // 如果是选中状态，检查是否是最后一个
              if (isSelected && _dayGroups[groupIndex].days.length <= 1) {
                Get.snackbar(
                  '提示',
                  '日常营业时间最少选中一天',
                  backgroundColor: Colors.orange.withOpacity(0.8),
                  colorText: Colors.white,
                  snackPosition: SnackPosition.TOP,
                  duration: const Duration(seconds: 2),
                );
                return;
              }

              setState(() {
                if (isSelected) {
                  _dayGroups[groupIndex].days.remove(dayIndex);
                } else {
                  _dayGroups[groupIndex].days.add(dayIndex);
                }
              });
            },
      child: Opacity(
        opacity: isDisabled ? 0.5 : 1.0,
        child: Container(
          height: 56.h,
          decoration: BoxDecoration(
            color: isDisabled
                ? Colors.grey[50]
                : (isSelected ? const Color(0xFFFF3B30) : Colors.white),
            borderRadius: BorderRadius.circular(10),
            border: isSelected
                ? null
                : Border.all(
                    color: Colors.grey[200]!,
                    width: 1,
                  ),
            boxShadow: isSelected && !isDisabled
                ? [
                    BoxShadow(
                      color: const Color(0xFFFF3B30).withOpacity(0.25),
                      blurRadius: 8,
                      offset: Offset(0, 2),
                    ),
                  ]
                : null,
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              // 星期文字
              Text(
                label,
                style: TextStyle(
                  fontSize: 15.sp,
                  color: isDisabled
                      ? Colors.grey[400]
                      : (isSelected ? Colors.white : Colors.black87),
                  fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                  height: 1.2,
                ),
              ),
              SizedBox(height: 6.h),
              // 选中标记
              SizedBox(
                height: 18.h,
                child: isSelected && !isDisabled
                    ? Icon(
                        Icons.check_circle,
                        size: 18.sp,
                        color: Colors.white,
                      )
                    : SizedBox.shrink(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建时间段
  Widget _buildTimeSlot(int groupIndex, int slotIndex, TimeSlot slot) {
    final key = '${groupIndex}_$slotIndex';
    final controller = _animationControllers[key];

    // 如果没有动画控制器，直接显示（用于初始化时已存在的时段）
    if (controller == null) {
      return _buildTimeSlotContent(groupIndex, slotIndex, slot);
    }

    // 有动画控制器，使用动画
    return AnimatedBuilder(
      animation: controller,
      builder: (context, child) {
        return ScaleTransition(
          scale: Tween<double>(
            begin: 0.85,
            end: 1.0,
          ).animate(CurvedAnimation(
            parent: controller,
            curve: Curves.easeOutBack,
          )),
          child: FadeTransition(
            opacity: CurvedAnimation(
              parent: controller,
              curve: Curves.easeOut,
            ),
            child: SlideTransition(
              position: Tween<Offset>(
                begin: const Offset(0, 0.3),
                end: Offset.zero,
              ).animate(CurvedAnimation(
                parent: controller,
                curve: Curves.easeOutCubic,
              )),
              child: child,
            ),
          ),
        );
      },
      child: _buildTimeSlotContent(groupIndex, slotIndex, slot),
    );
  }

  /// 构建时间段内容
  Widget _buildTimeSlotContent(int groupIndex, int slotIndex, TimeSlot slot) {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 12.h),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(
          color: Colors.grey[200]!,
          width: 1,
        ),
      ),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              onTap: () => _showTimeRangePicker(groupIndex, slotIndex, slot),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.access_time,
                        size: 18.sp,
                        color: const Color(0xFFFF3B30),
                      ),
                      SizedBox(width: 8.w),
                      Expanded(
                        child: Text(
                          '${slot.startTime}-${slot.endTime}',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.black87,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 4.h),
                  Padding(
                    padding: EdgeInsets.only(left: 26.w),
                    child: Text(
                      _calculateDuration(slot.startTime, slot.endTime),
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          if (_dayGroups[groupIndex].timeSlots.length > 1)
            IconButton(
              icon: Icon(
                Icons.remove_circle_outline,
                color: Colors.grey[400],
                size: 20.sp,
              ),
              onPressed: () {
                setState(() {
                  _dayGroups[groupIndex].timeSlots.removeAt(slotIndex);
                  // 删除后重新检查冲突
                  _timeConflictMap[groupIndex] =
                      _hasTimeConflictInGroup(groupIndex);

                  // 清理被删除时段的动画控制器
                  final key = '${groupIndex}_$slotIndex';
                  _animationControllers[key]?.dispose();
                  _animationControllers.remove(key);

                  // 重新映射剩余时段的动画控制器键值
                  final keysToUpdate = <String, AnimationController>{};
                  _animationControllers.forEach((k, v) {
                    final parts = k.split('_');
                    final gIndex = int.parse(parts[0]);
                    final sIndex = int.parse(parts[1]);

                    if (gIndex == groupIndex && sIndex > slotIndex) {
                      // 索引需要减1
                      keysToUpdate['${gIndex}_${sIndex - 1}'] = v;
                    } else if (k != key) {
                      keysToUpdate[k] = v;
                    }
                  });
                  _animationControllers = keysToUpdate;
                });
              },
            ),
        ],
      ),
    );
  }

  /// 获取星期名称
  String _getDayName(int dayIndex) {
    const days = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return days[dayIndex - 1];
  }

  /// 检查某个星期是否已被其他营业日组选中
  bool _isDayUsedByOtherGroup(int currentGroupIndex, int dayIndex) {
    for (int i = 0; i < _dayGroups.length; i++) {
      if (i != currentGroupIndex && _dayGroups[i].days.contains(dayIndex)) {
        return true;
      }
    }
    return false;
  }

  /// 计算时长
  String _calculateDuration(String startTime, String endTime) {
    // 移除"次日"前缀
    final cleanEndTime = endTime.replaceAll('次日', '');

    // 解析时间
    final startParts = startTime.split(':');
    final endParts = cleanEndTime.split(':');

    int startHour = int.parse(startParts[0]);
    int startMinute = int.parse(startParts[1]);
    int endHour = int.parse(endParts[0]);
    int endMinute = int.parse(endParts[1]);

    // 计算总分钟数
    int startTotalMinutes = startHour * 60 + startMinute;
    int endTotalMinutes = endHour * 60 + endMinute;

    // 如果结束时间包含"次日"，加24小时
    if (endTime.contains('次日')) {
      endTotalMinutes += 24 * 60;
    }

    // 如果结束时间小于开始时间（同一天跨0点），加24小时
    if (endTotalMinutes <= startTotalMinutes && !endTime.contains('次日')) {
      endTotalMinutes += 24 * 60;
    }

    int durationMinutes = endTotalMinutes - startTotalMinutes;
    int hours = durationMinutes ~/ 60;
    int minutes = durationMinutes % 60;

    return '共${hours}小时${minutes}分';
  }

  /// 显示时间范围选择器
  void _showTimeRangePicker(int groupIndex, int slotIndex, TimeSlot slot) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => TimeRangePickerDialog(
        initialStartTime: slot.startTime,
        initialEndTime: slot.endTime,
        onConfirm: (startTime, endTime) {
          setState(() {
            // 先更新时间
            _dayGroups[groupIndex].timeSlots[slotIndex].startTime = startTime;
            _dayGroups[groupIndex].timeSlots[slotIndex].endTime = endTime;

            // 检查该组是否有时间冲突
            _timeConflictMap[groupIndex] = _hasTimeConflictInGroup(groupIndex);
          });
        },
      ),
    );
  }

  /// 检查某个营业日组内是否有时间冲突
  bool _hasTimeConflictInGroup(int groupIndex) {
    final slots = _dayGroups[groupIndex].timeSlots;
    if (slots.length <= 1) return false;

    // 将时间转换为分钟数
    int getMinutes(String time) {
      final cleanTime = time.replaceAll('次日', '');
      final parts = cleanTime.split(':');
      int minutes = int.parse(parts[0]) * 60 + int.parse(parts[1]);
      if (time.contains('次日')) {
        minutes += 24 * 60;
      }
      return minutes;
    }

    // 检查所有时段对
    for (int i = 0; i < slots.length; i++) {
      final slot1Start = getMinutes(slots[i].startTime);
      var slot1End = getMinutes(slots[i].endTime);
      if (slot1End <= slot1Start && !slots[i].endTime.contains('次日')) {
        slot1End += 24 * 60;
      }

      for (int j = i + 1; j < slots.length; j++) {
        final slot2Start = getMinutes(slots[j].startTime);
        var slot2End = getMinutes(slots[j].endTime);
        if (slot2End <= slot2Start && !slots[j].endTime.contains('次日')) {
          slot2End += 24 * 60;
        }

        // 检查是否重叠
        if ((slot1Start >= slot2Start && slot1Start < slot2End) ||
            (slot1End > slot2Start && slot1End <= slot2End) ||
            (slot1Start <= slot2Start && slot1End >= slot2End) ||
            (slot2Start >= slot1Start && slot2Start < slot1End)) {
          return true;
        }
      }
    }

    return false;
  }

  /// 格式化营业日组的时间显示
  String _formatDayGroupTime(BusinessDayGroup group) {
    final days = group.days..sort();

    // 如果没有选中任何星期，返回默认提示
    if (days.isEmpty) {
      return '请选择营业日';
    }

    final dayNames = days.map((d) => _getDayName(d)).toList();

    String dayRange;
    if (days.length == 7) {
      dayRange = '每天';
    } else if (days.length == 1) {
      dayRange = dayNames.first;
    } else {
      // 检查是否连续
      bool isContinuous = true;
      for (int i = 1; i < days.length; i++) {
        if (days[i] != days[i - 1] + 1) {
          isContinuous = false;
          break;
        }
      }
      if (isContinuous) {
        dayRange = '${dayNames.first}至${dayNames.last}';
      } else {
        dayRange = dayNames.join('、');
      }
    }

    if (group.is24Hours) {
      return '$dayRange 00:00-24:00';
    } else {
      final timeRanges = group.timeSlots
          .map((slot) => '${slot.startTime}-${slot.endTime}')
          .join('，');
      return '$dayRange $timeRanges';
    }
  }
}

/// 营业日组数据模型
class BusinessDayGroup {
  List<int> days; // 1-7 代表周一到周日
  bool is24Hours;
  List<TimeSlot> timeSlots;

  BusinessDayGroup({
    required this.days,
    required this.is24Hours,
    required this.timeSlots,
  });
}

/// 时间段数据模型
class TimeSlot {
  String startTime;
  String endTime;

  TimeSlot({
    required this.startTime,
    required this.endTime,
  });
}

/// 时间范围选择器弹窗
class TimeRangePickerDialog extends StatefulWidget {
  final String initialStartTime;
  final String initialEndTime;
  final Function(String startTime, String endTime) onConfirm;

  const TimeRangePickerDialog({
    Key? key,
    required this.initialStartTime,
    required this.initialEndTime,
    required this.onConfirm,
  }) : super(key: key);

  @override
  State<TimeRangePickerDialog> createState() => _TimeRangePickerDialogState();
}

class _TimeRangePickerDialogState extends State<TimeRangePickerDialog> {
  late FixedExtentScrollController _startHourController;
  late FixedExtentScrollController _startMinuteController;
  late FixedExtentScrollController _endHourController;
  late FixedExtentScrollController _endMinuteController;

  int _startHour = 0;
  int _startMinute = 0;
  int _endHour = 0;
  int _endMinute = 0;

  @override
  void initState() {
    super.initState();
    _parseInitialTime();
    _startHourController = FixedExtentScrollController(initialItem: _startHour);
    _startMinuteController =
        FixedExtentScrollController(initialItem: _startMinute);
    _endHourController = FixedExtentScrollController(initialItem: _endHour);
    _endMinuteController = FixedExtentScrollController(initialItem: _endMinute);
  }

  void _parseInitialTime() {
    final startParts = widget.initialStartTime.split(':');
    _startHour = int.parse(startParts[0]);
    _startMinute = int.parse(startParts[1]);

    final endTimeClean = widget.initialEndTime.replaceAll('次日', '');
    final endParts = endTimeClean.split(':');
    _endHour = int.parse(endParts[0]);
    _endMinute = int.parse(endParts[1]);
  }

  @override
  void dispose() {
    _startHourController.dispose();
    _startMinuteController.dispose();
    _endHourController.dispose();
    _endMinuteController.dispose();
    super.dispose();
  }

  String _formatTime(int hour, int minute) {
    return '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}';
  }

  String _getEndTimeWithPrefix() {
    final endTime = _formatTime(_endHour, _endMinute);
    final startTotalMinutes = _startHour * 60 + _startMinute;
    final endTotalMinutes = _endHour * 60 + _endMinute;

    if (endTotalMinutes <= startTotalMinutes) {
      return '次日$endTime';
    }
    return endTime;
  }

  String _calculateDuration() {
    int startTotalMinutes = _startHour * 60 + _startMinute;
    int endTotalMinutes = _endHour * 60 + _endMinute;

    if (endTotalMinutes <= startTotalMinutes) {
      endTotalMinutes += 24 * 60;
    }

    int durationMinutes = endTotalMinutes - startTotalMinutes;
    int hours = durationMinutes ~/ 60;
    int minutes = durationMinutes % 60;

    return '共${hours}小时${minutes}分';
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.45,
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
                bottom: BorderSide(
                  color: Colors.grey[200]!,
                  width: 1,
                ),
              ),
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
                      '${_formatTime(_startHour, _startMinute)}-${_getEndTimeWithPrefix()}',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      _calculateDuration(),
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () {
                    widget.onConfirm(
                      _formatTime(_startHour, _startMinute),
                      _getEndTimeWithPrefix(),
                    );
                    Navigator.pop(context);
                  },
                  child: Text(
                    '确认',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: const Color(0xFFFF3B30),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 时间选择器
          Expanded(
            child: Row(
              children: [
                // 开始时间 - 小时
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _startHourController,
                    itemExtent: 44.h,
                    selectionOverlay: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Colors.grey[200]!, width: 1),
                          bottom:
                              BorderSide(color: Colors.grey[200]!, width: 1),
                        ),
                      ),
                    ),
                    onSelectedItemChanged: (index) {
                      HapticFeedback.selectionClick();
                      setState(() => _startHour = index);
                    },
                    children: List.generate(24, (index) {
                      final isSelected = _startHour == index;
                      return Center(
                        child: Text(
                          '${index.toString().padLeft(2, '0')}时',
                          style: TextStyle(
                            fontSize: isSelected ? 20.sp : 16.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color:
                                isSelected ? Colors.black87 : Colors.grey[400],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                // 开始时间 - 分钟
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _startMinuteController,
                    itemExtent: 44.h,
                    selectionOverlay: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Colors.grey[200]!, width: 1),
                          bottom:
                              BorderSide(color: Colors.grey[200]!, width: 1),
                        ),
                      ),
                    ),
                    onSelectedItemChanged: (index) {
                      HapticFeedback.selectionClick();
                      setState(() => _startMinute = index);
                    },
                    children: List.generate(60, (index) {
                      final isSelected = _startMinute == index;
                      return Center(
                        child: Text(
                          '${index.toString().padLeft(2, '0')}分',
                          style: TextStyle(
                            fontSize: isSelected ? 20.sp : 16.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color: isSelected
                                ? Colors.grey[400]
                                : Colors.grey[400],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                // 至
                Container(
                  width: 40.w,
                  alignment: Alignment.center,
                  child: Text(
                    '至',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ),
                // 结束时间 - 小时
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _endHourController,
                    itemExtent: 44.h,
                    selectionOverlay: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Colors.grey[200]!, width: 1),
                          bottom:
                              BorderSide(color: Colors.grey[200]!, width: 1),
                        ),
                      ),
                    ),
                    onSelectedItemChanged: (index) {
                      HapticFeedback.selectionClick();
                      setState(() => _endHour = index);
                    },
                    children: List.generate(24, (index) {
                      final isSelected = _endHour == index;
                      return Center(
                        child: Text(
                          '${index.toString().padLeft(2, '0')}时',
                          style: TextStyle(
                            fontSize: isSelected ? 20.sp : 16.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color:
                                isSelected ? Colors.black87 : Colors.grey[400],
                          ),
                        ),
                      );
                    }),
                  ),
                ),
                // 结束时间 - 分钟
                Expanded(
                  child: CupertinoPicker(
                    scrollController: _endMinuteController,
                    itemExtent: 44.h,
                    selectionOverlay: Container(
                      decoration: BoxDecoration(
                        border: Border(
                          top: BorderSide(color: Colors.grey[200]!, width: 1),
                          bottom:
                              BorderSide(color: Colors.grey[200]!, width: 1),
                        ),
                      ),
                    ),
                    onSelectedItemChanged: (index) {
                      HapticFeedback.selectionClick();
                      setState(() => _endMinute = index);
                    },
                    children: List.generate(60, (index) {
                      final isSelected = _endMinute == index;
                      return Center(
                        child: Text(
                          '${index.toString().padLeft(2, '0')}分',
                          style: TextStyle(
                            fontSize: isSelected ? 20.sp : 16.sp,
                            fontWeight: isSelected
                                ? FontWeight.w600
                                : FontWeight.normal,
                            color: isSelected
                                ? Colors.grey[400]
                                : Colors.grey[400],
                          ),
                        ),
                      );
                    }),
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

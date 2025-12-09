import 'package:flutter/cupertino.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/api_service.dart';

/// 商家预约配置管理页面
class BookingConfigPage extends StatefulWidget {
  final int restaurantId;

  const BookingConfigPage({
    super.key,
    required this.restaurantId,
  });

  @override
  State<BookingConfigPage> createState() => _BookingConfigPageState();
}

class _BookingConfigPageState extends State<BookingConfigPage> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  bool _isSaving = false;
  Map<String, dynamic>? _configData;

  // 控制器
  final _maxAdvanceDaysController = TextEditingController();
  final _depositRateController = TextEditingController();

  // 时段组列表
  List<TimeSlotGroup> _timeSlotGroups = [];

  // 时段组展开状态
  Map<int, bool> _expandedGroups = {};

  // 座位区域列表
  List<SeatArea> _seatAreas = [];

  // 服务选项列表
  List<ServiceOption> _serviceOptions = [];

  @override
  void initState() {
    super.initState();
    _loadBookingConfig();
  }

  @override
  void dispose() {
    _maxAdvanceDaysController.dispose();
    _depositRateController.dispose();
    super.dispose();
  }

  /// 加载预约配置
  Future<void> _loadBookingConfig() async {
    setState(() => _isLoading = true);
    try {
      final response = await _apiService
          .get('/merchant/booking-config/${widget.restaurantId}/');
      final data = response.data;

      if (data['code'] == 200 && data['data'] != null) {
        final config = data['data'];
        setState(() {
          // 解析时段组配置
          _timeSlotGroups = _parseTimeSlotGroups(config['available_times']);

          // 解析座位区域配置
          _seatAreas = _parseSeatAreas(config['seats']);

          // 解析服务选项配置
          _serviceOptions = _parseServiceOptions(config['services']);

          // 基础配置
          _configData = {
            'is_active': config['is_active'] ?? true,
            'max_advance_days': config['max_advance_days'] ?? 7,
            'deposit_rate': (config['deposit_rate'] ?? 0.10).toDouble(),
            'party_sizes': List<String>.from(
                config['party_sizes'] ?? ['2位', '3位', '4位', '5位', '6位']),
          };

          _maxAdvanceDaysController.text =
              _configData!['max_advance_days'].toString();
          _depositRateController.text =
              ((_configData!['deposit_rate'] as double) * 100)
                  .toStringAsFixed(0);
          _isLoading = false;
        });
      } else {
        throw Exception(data['message'] ?? '获取配置失败');
      }
    } catch (e) {
      setState(() {
        // 使用默认配置
        _timeSlotGroups = [
          TimeSlotGroup(
            days: [1, 2, 3, 4, 5],
            timeRanges: [
              TimeRange(startTime: '10:00', endTime: '14:00'),
              TimeRange(startTime: '17:00', endTime: '21:00')
            ],
            interval: 30,
            isEnabled: true,
          ),
          TimeSlotGroup(
              days: [6, 7],
              timeRanges: [TimeRange(startTime: '10:00', endTime: '22:00')],
              interval: 30,
              isEnabled: true),
        ];
        _seatAreas = [
          SeatArea(name: 'A区', minCapacity: 2, maxCapacity: 4, count: 5),
          SeatArea(name: 'B区', minCapacity: 4, maxCapacity: 8, count: 3),
        ];
        _serviceOptions = [ServiceOption(name: '无需赠礼', description: '普通预约')];
        _configData = {
          'is_active': true,
          'max_advance_days': 7,
          'deposit_rate': 0.10,
          'party_sizes': ['2位', '3位', '4位', '5位', '6位', '8位', '10位'],
        };
        _maxAdvanceDaysController.text = '7';
        _depositRateController.text = '10';
        _isLoading = false;
      });
      Fluttertoast.showToast(msg: '加载配置失败，使用默认配置');
    }
  }

  /// 解析时段组配置
  List<TimeSlotGroup> _parseTimeSlotGroups(dynamic availableTimes) {
    if (availableTimes == null) return [];

    try {
      // 尝试解析为时段组格式
      if (availableTimes is List &&
          availableTimes.isNotEmpty &&
          availableTimes.first is Map) {
        return availableTimes.map((group) {
          return TimeSlotGroup(
            days: List<int>.from(group['days'] ?? [1, 2, 3, 4, 5, 6, 7]),
            timeRanges: (group['time_ranges'] as List?)?.map((r) {
                  return TimeRange(
                      startTime: r['start'] ?? '09:00',
                      endTime: r['end'] ?? '22:00');
                }).toList() ??
                [TimeRange(startTime: '09:00', endTime: '22:00')],
            interval: group['interval'] ?? 30,
            isEnabled: group['is_enabled'] ?? true,
          );
        }).toList();
      }

      // 兼容旧格式：简单时间列表转换为默认时段组
      if (availableTimes is List &&
          availableTimes.isNotEmpty &&
          availableTimes.first is String) {
        return [
          TimeSlotGroup(
            days: [1, 2, 3, 4, 5, 6, 7],
            timeRanges: [TimeRange(startTime: '09:00', endTime: '22:00')],
            interval: 30,
            isEnabled: true,
          )
        ];
      }
    } catch (e) {
      print('解析时段组失败: $e');
    }
    return [];
  }

  /// 解析座位区域配置
  List<SeatArea> _parseSeatAreas(dynamic seats) {
    if (seats == null) return [];

    try {
      if (seats is List) {
        return seats.map((s) {
          // 解析桌号列表
          List<TableInfo> tables = [];
          if (s['tables'] != null && s['tables'] is List) {
            tables = (s['tables'] as List)
                .map((t) => TableInfo.fromJson(t))
                .toList();
          }

          return SeatArea(
            name: s['name'] ?? '',
            minCapacity: s['min_capacity'] ?? 2,
            maxCapacity: s['max_capacity'] ?? 8,
            count: s['count'] ?? 1,
            tables: tables,
          );
        }).toList();
      }

      // 兼容 Map 格式
      if (seats is Map) {
        return seats.entries.map((entry) {
          final value = entry.value;
          return SeatArea(
            name: entry.key,
            minCapacity: value['min_capacity'] ?? 2,
            maxCapacity: value['max_capacity'] ?? value['capacity'] ?? 8,
            count: value['count'] ?? 1,
          );
        }).toList();
      }
    } catch (e) {
      print('解析座位区域失败: $e');
    }
    return [];
  }

  /// 解析服务选项配置
  List<ServiceOption> _parseServiceOptions(dynamic services) {
    if (services == null) return [];

    try {
      if (services is List) {
        return services.map((s) {
          return ServiceOption(
            name: s['name'] ?? '',
            description: s['description'] ?? '',
          );
        }).toList();
      }

      // 兼容 Map 格式
      if (services is Map) {
        return services.entries.map((entry) {
          final value = entry.value;
          return ServiceOption(
            name: entry.key,
            description: value['description'] ?? '',
          );
        }).toList();
      }
    } catch (e) {
      print('解析服务选项失败: $e');
    }
    return [];
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('预约配置'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        actions: [
          _isSaving
              ? Padding(
                  padding: EdgeInsets.only(right: 16.w),
                  child: SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Color(0xFFFF6B35),
                    ),
                  ),
                )
              : TextButton.icon(
                  onPressed: _saveConfig,
                  icon: const Icon(Icons.save, size: 18),
                  label: const Text('保存'),
                  style: TextButton.styleFrom(
                    foregroundColor: const Color(0xFFFF6B35),
                  ),
                ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadBookingConfig,
              child: ListView(
                padding: EdgeInsets.all(16.w),
                children: [
                  // 基础配置
                  _buildBasicConfigCard(),
                  SizedBox(height: 12.h),

                  // 时间配置
                  _buildTimeConfigCard(),
                  SizedBox(height: 12.h),

                  // 人数配置
                  _buildPartySizeCard(),
                  SizedBox(height: 12.h),

                  // 座位配置
                  _buildSeatsCard(),
                  SizedBox(height: 12.h),

                  // 服务配置
                  _buildServicesCard(),
                  SizedBox(height: 20.h),
                ],
              ),
            ),
    );
  }

  /// 构建基础配置卡片
  Widget _buildBasicConfigCard() {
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
          _buildCardHeader('基础配置', Icons.settings),
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              children: [
                // 是否开放预订
                _buildSwitchItem(
                  title: '开放预订',
                  subtitle: '关闭后顾客将无法在线预约',
                  value: _configData!['is_active'],
                  onChanged: (value) {
                    setState(() {
                      _configData!['is_active'] = value;
                    });
                  },
                ),
                Divider(height: 24.h, thickness: 1),

                // 最多提前预订天数
                _buildTextFieldItem(
                  label: '最多提前预订天数',
                  controller: _maxAdvanceDaysController,
                  suffix: '天',
                  keyboardType: TextInputType.number,
                  hint: '例如：7',
                ),
                SizedBox(height: 16.h),

                // 定金比例
                _buildTextFieldItem(
                  label: '定金比例',
                  controller: _depositRateController,
                  suffix: '%',
                  keyboardType: TextInputType.number,
                  hint: '例如：10',
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 获取星期名称
  String _getDayName(int day) {
    const names = ['周一', '周二', '周三', '周四', '周五', '周六', '周日'];
    return names[day - 1];
  }

  /// 格式化营业日显示
  String _formatDays(List<int> days) {
    if (days.isEmpty) return '';
    days.sort();

    if (days.length == 7) return '每天';
    if (days.length == 5 && days.every((d) => d <= 5)) return '工作日';
    if (days.length == 2 && days.contains(6) && days.contains(7)) return '周末';

    // 检查是否连续
    bool isContinuous = true;
    for (int i = 1; i < days.length; i++) {
      if (days[i] != days[i - 1] + 1) {
        isContinuous = false;
        break;
      }
    }

    if (isContinuous && days.length > 2) {
      return '${_getDayName(days.first)}至${_getDayName(days.last)}';
    }

    return days.map((d) => _getDayName(d)).join('、');
  }

  /// 构建时间配置卡片
  Widget _buildTimeConfigCard() {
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
          _buildCardHeader(
            '可预订时间段',
            Icons.access_time,
            action: IconButton(
              icon: const Icon(Icons.add_circle, color: Color(0xFFFF6B35)),
              onPressed: () => _showAddTimeGroupDialog(),
            ),
          ),

          // 时段组列表
          if (_timeSlotGroups.isEmpty)
            Padding(
              padding: EdgeInsets.all(24.w),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.access_time,
                        size: 48.sp, color: Colors.grey[300]),
                    SizedBox(height: 12.h),
                    Text(
                      '暂无时段配置',
                      style: TextStyle(fontSize: 14.sp, color: Colors.grey),
                    ),
                    SizedBox(height: 8.h),
                    TextButton.icon(
                      onPressed: _showAddTimeGroupDialog,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('添加时段组'),
                      style: TextButton.styleFrom(
                        foregroundColor: const Color(0xFFFF6B35),
                      ),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              itemCount: _timeSlotGroups.length,
              separatorBuilder: (_, __) => SizedBox(height: 12.h),
              itemBuilder: (context, index) => _buildTimeSlotGroupCard(index),
            ),

          // 添加时段组按钮（最多3组）
          if (_timeSlotGroups.isNotEmpty && _timeSlotGroups.length < 3)
            Padding(
              padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
              child: InkWell(
                onTap: _showAddTimeGroupDialog,
                borderRadius: BorderRadius.circular(8.r),
                child: Container(
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  decoration: BoxDecoration(
                    border: Border.all(
                      color: const Color(0xFFFF6B35).withOpacity(0.3),
                      style: BorderStyle.solid,
                    ),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add_circle_outline,
                          color: const Color(0xFFFF6B35), size: 20.sp),
                      SizedBox(width: 6.w),
                      Text(
                        '添加时段组（最多3组）',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  /// 构建时段组卡片
  Widget _buildTimeSlotGroupCard(int index) {
    final group = _timeSlotGroups[index];
    final isExpanded = _expandedGroups[index] ?? false;
    final times = group.generateTimes();

    return Container(
      decoration: BoxDecoration(
        color: group.isEnabled ? Colors.grey[50] : Colors.grey[100],
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(
          color: group.isEnabled
              ? const Color(0xFFFF6B35).withOpacity(0.2)
              : Colors.grey[300]!,
        ),
      ),
      child: Column(
        children: [
          // 头部：区间概览
          InkWell(
            onTap: () {
              setState(() {
                _expandedGroups[index] = !isExpanded;
              });
            },
            borderRadius: BorderRadius.vertical(top: Radius.circular(10.r)),
            child: Padding(
              padding: EdgeInsets.all(12.w),
              child: Column(
                children: [
                  // 第一行：营业日 + 编辑 + 删除
                  Row(
                    children: [
                      Icon(
                        isExpanded
                            ? Icons.keyboard_arrow_up
                            : Icons.keyboard_arrow_down,
                        color: Colors.grey[600],
                        size: 20.sp,
                      ),
                      SizedBox(width: 6.w),
                      Expanded(
                        child: Text(
                          _formatDays(group.days),
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: const Color(0xFFFF6B35),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => _showEditTimeGroupDialog(index),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(Icons.edit,
                                  size: 14.sp, color: const Color(0xFFFF6B35)),
                              SizedBox(width: 4.w),
                              Text('编辑',
                                  style: TextStyle(
                                      fontSize: 12.sp,
                                      color: const Color(0xFFFF6B35))),
                            ],
                          ),
                        ),
                      ),
                      SizedBox(width: 8.w),
                      GestureDetector(
                        onTap: () => _deleteTimeSlotGroup(index),
                        child: Icon(Icons.delete_outline,
                            color: Colors.grey[400], size: 20.sp),
                      ),
                    ],
                  ),
                  SizedBox(height: 6.h),
                  // 第二行：时间范围 + 间隔 + 时段数
                  Row(
                    children: [
                      SizedBox(width: 26.w),
                      Icon(Icons.access_time,
                          size: 14.sp, color: Colors.grey[600]),
                      SizedBox(width: 4.w),
                      Expanded(
                        child: Text(
                          group.getTimeRangesText(),
                          style: TextStyle(
                              fontSize: 13.sp,
                              fontWeight: FontWeight.w500,
                              color: Colors.black87),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      SizedBox(width: 6.w),
                      Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 6.w, vertical: 2.h),
                        decoration: BoxDecoration(
                          color: const Color(0xFFFF6B35).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4.r),
                        ),
                        child: Text(
                          '${group.interval}分钟',
                          style: TextStyle(
                              fontSize: 11.sp, color: const Color(0xFFFF6B35)),
                        ),
                      ),
                      SizedBox(width: 4.w),
                      Text(
                        '${times.length}个',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),

          // 展开的时间点列表
          if (isExpanded) ...[
            Divider(height: 1, color: Colors.grey[200]),
            Padding(
              padding: EdgeInsets.all(12.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '包含时间点：',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children: times
                        .map((time) => Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 10.w, vertical: 6.h),
                              decoration: BoxDecoration(
                                color: group.isEnabled
                                    ? const Color(0xFFFF6B35).withOpacity(0.1)
                                    : Colors.grey[200],
                                borderRadius: BorderRadius.circular(6.r),
                              ),
                              child: Text(
                                time,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: group.isEnabled
                                      ? const Color(0xFFFF6B35)
                                      : Colors.grey,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ))
                        .toList(),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 删除时段组
  void _deleteTimeSlotGroup(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: const Text('确定要删除此时段组吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                _timeSlotGroups.removeAt(index);
                _expandedGroups.remove(index);
              });
              Navigator.pop(context);
              Fluttertoast.showToast(msg: '已删除');
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  /// 检查时段组是否重复（检查营业日是否已被其他组占用）
  bool _isTimeSlotGroupDuplicate(TimeSlotGroup newGroup) {
    for (var existing in _timeSlotGroups) {
      // 检查营业日是否有重叠
      final hasOverlapDays =
          existing.days.any((d) => newGroup.days.contains(d));
      if (hasOverlapDays) {
        return true; // 同一营业日只能有一个时段组
      }
    }
    return false;
  }

  int _timeToMinutes(String time) {
    final parts = time.split(':');
    return int.parse(parts[0]) * 60 + int.parse(parts[1]);
  }

  /// 显示添加时段组对话框
  void _showAddTimeGroupDialog() {
    // 检查是否已达到最大数量
    if (_timeSlotGroups.length >= 3) {
      Fluttertoast.showToast(msg: '最多只能添加3个时段组');
      return;
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _TimeSlotGroupConfigSheet(
        onConfirm: (TimeSlotGroup group) {
          // 检查是否重复
          if (_isTimeSlotGroupDuplicate(group)) {
            Fluttertoast.showToast(msg: '该营业日已存在重叠的时间段');
            return;
          }

          setState(() {
            _timeSlotGroups.add(group);
          });
          Fluttertoast.showToast(msg: '已添加时段组');
        },
      ),
    );
  }

  /// 显示编辑时段组对话框
  void _showEditTimeGroupDialog(int index) {
    final existingGroup = _timeSlotGroups[index];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _TimeSlotGroupConfigSheet(
        initialGroup: existingGroup,
        onConfirm: (TimeSlotGroup group) {
          // 检查是否与其他组重复（排除当前编辑的组）
          for (int i = 0; i < _timeSlotGroups.length; i++) {
            if (i == index) continue;
            final hasOverlapDays =
                _timeSlotGroups[i].days.any((d) => group.days.contains(d));
            if (hasOverlapDays) {
              Fluttertoast.showToast(msg: '该营业日已存在重叠的时间段');
              return;
            }
          }

          setState(() {
            _timeSlotGroups[index] = group;
          });
          Fluttertoast.showToast(msg: '已更新时段组');
        },
      ),
    );
  }

  /// 构建人数配置卡片
  Widget _buildPartySizeCard() {
    final sizes = List<String>.from(_configData!['party_sizes']);

    // 解析人数范围
    int? minSize;
    int? maxSize;
    if (sizes.isNotEmpty) {
      final numbers =
          sizes.map((s) => int.tryParse(s.replaceAll('位', '')) ?? 0).toList();
      numbers.sort();
      minSize = numbers.first;
      maxSize = numbers.last;
    }

    final hasData = sizes.isNotEmpty && minSize != null && maxSize != null;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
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
          _buildCardHeader(
            '招待人数',
            Icons.people,
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 8.h, 16.w, 16.h),
            child: hasData
                ? _buildPartySizeRangeDisplay(minSize, maxSize, sizes.length)
                : _buildPartySizeEmptyState(),
          ),
        ],
      ),
    );
  }

  /// 构建人数范围显示
  Widget _buildPartySizeRangeDisplay(int minSize, int maxSize, int count) {
    return GestureDetector(
      onTap: () => _showAddPartySizeDialog(),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          children: [
            // 人数范围显示
            Expanded(
              child: Row(
                children: [
                  // 最小人数
                  _buildSizeTag(minSize, const Color(0xFF5B8DEF)),
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    child: Text(
                      '至',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                  ),
                  // 最大人数
                  _buildSizeTag(maxSize, const Color(0xFF4CAF50)),
                  SizedBox(width: 16.w),
                  // 可选数量
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    child: Text(
                      '共$count个',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: const Color(0xFFFF6B35),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 编辑图标
            Icon(Icons.chevron_right, size: 20.sp, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }

  /// 构建人数标签
  Widget _buildSizeTag(int size, Color color) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: color.withOpacity(0.3)),
        boxShadow: [
          BoxShadow(
            color: color.withOpacity(0.1),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Text(
        '$size位',
        style: TextStyle(
          fontSize: 16.sp,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  /// 构建人数空状态
  Widget _buildPartySizeEmptyState() {
    return GestureDetector(
      onTap: () => _showAddPartySizeDialog(),
      child: Container(
        padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12.r),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_circle_outline,
                color: const Color(0xFFFF6B35), size: 22.sp),
            SizedBox(width: 8.w),
            Text(
              '点击配置招待人数范围',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建座位区域配置卡片
  Widget _buildSeatsCard() {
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
          _buildCardHeader(
            '座位区域',
            Icons.event_seat,
            action: IconButton(
              icon: const Icon(Icons.add_circle, color: Color(0xFFFF6B35)),
              onPressed: () => _showAddSeatAreaDialog(),
            ),
          ),
          if (_seatAreas.isEmpty)
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Center(
                child: Text('暂无座位区域，请添加',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey)),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.all(16.w),
              itemCount: _seatAreas.length,
              separatorBuilder: (context, index) => SizedBox(height: 10.h),
              itemBuilder: (context, index) {
                final area = _seatAreas[index];
                return _buildSeatAreaItem(area, index);
              },
            ),
        ],
      ),
    );
  }

  /// 构建座位区域项
  Widget _buildSeatAreaItem(SeatArea area, int index) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 区域信息行
          Row(
            children: [
              Container(
                width: 40.w,
                height: 40.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: Icon(
                  area.name.contains('包间') ? Icons.meeting_room : Icons.chair,
                  color: const Color(0xFFFF6B35),
                  size: 22.sp,
                ),
              ),
              SizedBox(width: 12.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(area.name,
                        style: TextStyle(
                            fontSize: 15.sp, fontWeight: FontWeight.w600)),
                    SizedBox(height: 2.h),
                    Text(
                      '容纳 ${area.capacityText} · 共${area.count}${area.name.contains('包间') ? '间' : '桌'}',
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                    ),
                  ],
                ),
              ),
              GestureDetector(
                onTap: () => _showEditSeatAreaDialog(index),
                child: Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(4.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.edit,
                          size: 14.sp, color: const Color(0xFFFF6B35)),
                      SizedBox(width: 4.w),
                      Text('编辑',
                          style: TextStyle(
                              fontSize: 12.sp, color: const Color(0xFFFF6B35))),
                    ],
                  ),
                ),
              ),
              SizedBox(width: 8.w),
              GestureDetector(
                onTap: () => _deleteSeatArea(index),
                child: Icon(Icons.delete_outline,
                    color: Colors.grey[400], size: 20.sp),
              ),
            ],
          ),
          // 桌号列表
          SizedBox(height: 10.h),
          Divider(height: 1, color: Colors.grey[200]),
          SizedBox(height: 10.h),
          Row(
            children: [
              Icon(Icons.table_restaurant,
                  size: 14.sp, color: Colors.grey[500]),
              SizedBox(width: 4.w),
              Text(
                area.name.contains('包间') ? '房间：' : '桌号：',
                style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
              ),
              const Spacer(),
              if (area.tables.isEmpty)
                GestureDetector(
                  onTap: () => _quickGenerateTables(index),
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.auto_fix_high,
                            size: 12.sp, color: Colors.blue[600]),
                        SizedBox(width: 4.w),
                        Text(
                          '快速生成',
                          style: TextStyle(
                              fontSize: 11.sp, color: Colors.blue[600]),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8.h),
          if (area.tables.isEmpty)
            Container(
              padding: EdgeInsets.symmetric(vertical: 12.h),
              child: Center(
                child: Text(
                  '暂无${area.name.contains('包间') ? '房间' : '桌号'}，点击"快速生成"或编辑添加',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[400]),
                ),
              ),
            )
          else
            Wrap(
              spacing: 6.w,
              runSpacing: 6.h,
              children: area.tables.map((table) {
                return Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                  decoration: BoxDecoration(
                    color: table.isAvailable
                        ? const Color(0xFFFF6B35).withOpacity(0.1)
                        : Colors.grey[200],
                    borderRadius: BorderRadius.circular(15.r),
                    border: Border.all(
                      color: table.isAvailable
                          ? const Color(0xFFFF6B35).withOpacity(0.3)
                          : Colors.grey[300]!,
                    ),
                  ),
                  child: Text(
                    table.name,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: table.isAvailable
                          ? const Color(0xFFFF6B35)
                          : Colors.grey[500],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                );
              }).toList(),
            ),
        ],
      ),
    );
  }

  /// 显示添加座位区域页面
  void _showAddSeatAreaDialog() async {
    final result = await Navigator.push<SeatArea>(
      context,
      MaterialPageRoute(builder: (context) => const SeatAreaEditPage()),
    );
    if (result != null) {
      if (_seatAreas.any((a) => a.name == result.name)) {
        Fluttertoast.showToast(msg: '该区域名称已存在');
        return;
      }
      setState(() {
        _seatAreas.add(result);
      });
      Fluttertoast.showToast(msg: '已添加座位区域');
    }
  }

  /// 显示编辑座位区域页面
  void _showEditSeatAreaDialog(int index) async {
    final result = await Navigator.push<SeatArea>(
      context,
      MaterialPageRoute(
        builder: (context) => SeatAreaEditPage(initialArea: _seatAreas[index]),
      ),
    );
    if (result != null) {
      for (int i = 0; i < _seatAreas.length; i++) {
        if (i == index) continue;
        if (_seatAreas[i].name == result.name) {
          Fluttertoast.showToast(msg: '该区域名称已存在');
          return;
        }
      }
      setState(() {
        _seatAreas[index] = result;
      });
      Fluttertoast.showToast(msg: '已更新座位区域');
    }
  }

  /// 删除座位区域
  void _deleteSeatArea(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除"${_seatAreas[index].name}"吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _seatAreas.removeAt(index);
              });
              Fluttertoast.showToast(msg: '已删除座位区域');
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  /// 快速生成桌号
  void _quickGenerateTables(int index) {
    final area = _seatAreas[index];
    final isPrivateRoom = area.name.contains('包间') ||
        area.name.contains('VIP') ||
        area.name.contains('厅') ||
        area.name.contains('房');

    // 根据区域名称生成前缀
    String prefix;
    final nameMatch = RegExp(r'^([A-Za-z])区?$').firstMatch(area.name);
    if (nameMatch != null) {
      prefix = nameMatch.group(1)!.toUpperCase();
    } else if (isPrivateRoom) {
      prefix = '${area.name}';
    } else {
      prefix = area.name;
    }

    // 生成桌号
    final tables = <TableInfo>[];
    for (int i = 1; i <= area.count; i++) {
      tables.add(TableInfo(
        id: 't_${DateTime.now().millisecondsSinceEpoch}_$i',
        name: '$prefix$i',
        isAvailable: true,
      ));
    }

    setState(() {
      _seatAreas[index] = SeatArea(
        name: area.name,
        minCapacity: area.minCapacity,
        maxCapacity: area.maxCapacity,
        count: area.count,
        tables: tables,
      );
    });

    Fluttertoast.showToast(
      msg: '已生成 ${area.count} 个${isPrivateRoom ? '房间' : '桌号'}',
    );
  }

  /// 构建服务配置卡片
  Widget _buildServicesCard() {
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
          _buildCardHeader(
            '服务配置',
            Icons.card_giftcard,
            action: IconButton(
              icon: const Icon(Icons.add_circle, color: Color(0xFFFF6B35)),
              onPressed: () => _showAddServiceOptionDialog(),
            ),
          ),
          if (_serviceOptions.isEmpty)
            Padding(
              padding: EdgeInsets.all(16.w),
              child: Center(
                child: Text('暂无服务选项，请添加',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey)),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              padding: EdgeInsets.all(16.w),
              itemCount: _serviceOptions.length,
              separatorBuilder: (context, index) => SizedBox(height: 10.h),
              itemBuilder: (context, index) {
                final service = _serviceOptions[index];
                return _buildServiceOptionItem(service, index);
              },
            ),
        ],
      ),
    );
  }

  /// 构建服务选项项
  Widget _buildServiceOptionItem(ServiceOption service, int index) {
    return Container(
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          Container(
            width: 40.w,
            height: 40.w,
            decoration: BoxDecoration(
              color: service.color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Icon(service.icon, color: service.color, size: 22.sp),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(service.name,
                    style: TextStyle(
                        fontSize: 15.sp, fontWeight: FontWeight.w600)),
                SizedBox(height: 4.h),
                Text(service.description,
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis),
              ],
            ),
          ),
          GestureDetector(
            onTap: () => _showEditServiceOptionDialog(index),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35).withOpacity(0.1),
                borderRadius: BorderRadius.circular(4.r),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(Icons.edit, size: 14.sp, color: const Color(0xFFFF6B35)),
                  SizedBox(width: 4.w),
                  Text('编辑',
                      style: TextStyle(
                          fontSize: 12.sp, color: const Color(0xFFFF6B35))),
                ],
              ),
            ),
          ),
          SizedBox(width: 8.w),
          GestureDetector(
            onTap: () => _deleteServiceOption(index),
            child: Icon(Icons.delete_outline,
                color: Colors.grey[400], size: 20.sp),
          ),
        ],
      ),
    );
  }

  /// 显示添加服务选项页面
  void _showAddServiceOptionDialog() async {
    final result = await Navigator.push<ServiceOption>(
      context,
      MaterialPageRoute(builder: (context) => const ServiceOptionEditPage()),
    );
    if (result != null) {
      if (_serviceOptions.any((s) => s.name == result.name)) {
        Fluttertoast.showToast(msg: '该服务名称已存在');
        return;
      }
      setState(() {
        _serviceOptions.add(result);
      });
      Fluttertoast.showToast(msg: '已添加服务选项');
    }
  }

  /// 显示编辑服务选项页面
  void _showEditServiceOptionDialog(int index) async {
    final result = await Navigator.push<ServiceOption>(
      context,
      MaterialPageRoute(
        builder: (context) =>
            ServiceOptionEditPage(initialOption: _serviceOptions[index]),
      ),
    );
    if (result != null) {
      for (int i = 0; i < _serviceOptions.length; i++) {
        if (i == index) continue;
        if (_serviceOptions[i].name == result.name) {
          Fluttertoast.showToast(msg: '该服务名称已存在');
          return;
        }
      }
      setState(() {
        _serviceOptions[index] = result;
      });
      Fluttertoast.showToast(msg: '已更新服务选项');
    }
  }

  /// 删除服务选项
  void _deleteServiceOption(int index) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除"${_serviceOptions[index].name}"吗？'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context), child: const Text('取消')),
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _serviceOptions.removeAt(index);
              });
              Fluttertoast.showToast(msg: '已删除服务选项');
            },
            child: const Text('删除', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
  }

  /// 构建卡片头部
  Widget _buildCardHeader(String title, IconData icon, {Widget? action}) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        border: Border(
          left: BorderSide(color: const Color(0xFFFF6B35), width: 4.w),
        ),
      ),
      child: Row(
        children: [
          Icon(icon, color: const Color(0xFFFF6B35), size: 20.sp),
          SizedBox(width: 8.w),
          Text(
            title,
            style: TextStyle(
              fontSize: 16.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          const Spacer(),
          if (action != null) action,
        ],
      ),
    );
  }

  /// 构建开关项
  Widget _buildSwitchItem({
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Icon(Icons.power_settings_new,
            color: value ? Colors.green : Colors.grey, size: 24.sp),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              if (subtitle != null) ...[
                SizedBox(height: 4.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: const Color(0xFFFF6B35),
        ),
      ],
    );
  }

  /// 构建文本输入项
  Widget _buildTextFieldItem({
    required String label,
    required TextEditingController controller,
    String? suffix,
    String? hint,
    TextInputType? keyboardType,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[700],
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: controller,
          keyboardType: keyboardType,
          inputFormatters: keyboardType == TextInputType.number
              ? [FilteringTextInputFormatter.digitsOnly]
              : null,
          decoration: InputDecoration(
            hintText: hint,
            suffixText: suffix,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.r),
            ),
            filled: true,
            fillColor: Colors.grey[50],
            contentPadding:
                EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
          ),
        ),
      ],
    );
  }

  /// 构建人数芯片
  Widget _buildPartySizeChip(String size) {
    return Chip(
      label: Text(size),
      deleteIcon: const Icon(Icons.close, size: 16),
      onDeleted: () {
        setState(() {
          final sizes = List<String>.from(_configData!['party_sizes']);
          sizes.remove(size);
          _configData!['party_sizes'] = sizes;
        });
      },
      backgroundColor: Colors.blue.withOpacity(0.1),
      labelStyle: const TextStyle(color: Colors.blue),
      deleteIconColor: Colors.blue,
    );
  }

  /// 构建座位项
  Widget _buildSeatItem(String key, Map<String, dynamic> seat) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8.r),
          child: Image.network(
            seat['image'] ?? '',
            width: 60.w,
            height: 50.h,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                width: 60.w,
                height: 50.h,
                color: Colors.grey[200],
                child: Icon(Icons.event_seat, color: Colors.grey[400]),
              );
            },
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                seat['display_name'] ?? key,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 4.h),
              Row(
                children: [
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(4.r),
                    ),
                    child: Text(
                      seat['area_type'] ?? '',
                      style: TextStyle(fontSize: 11.sp, color: Colors.blue),
                    ),
                  ),
                  SizedBox(width: 6.w),
                  Text(
                    '${seat['capacity']}人',
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                  ),
                ],
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.edit, color: Colors.grey),
          onPressed: () => _showEditSeatDialog(key, seat),
        ),
        IconButton(
          icon: const Icon(Icons.delete, color: Colors.red),
          onPressed: () => _deleteSeat(key),
        ),
      ],
    );
  }

  /// 构建服务项
  Widget _buildServiceItem(String key, Map<String, dynamic> service) {
    return Row(
      children: [
        ClipRRect(
          borderRadius: BorderRadius.circular(8.r),
          child: Image.network(
            service['image'] ?? '',
            width: 60.w,
            height: 50.h,
            fit: BoxFit.cover,
            errorBuilder: (context, error, stackTrace) {
              return Container(
                width: 60.w,
                height: 50.h,
                color: Colors.grey[200],
                child: Icon(Icons.room_service, color: Colors.grey[400]),
              );
            },
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                service['display_name'] ?? key,
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 4.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: Colors.purple.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(4.r),
                ),
                child: Text(
                  service['category'] ?? '',
                  style: TextStyle(fontSize: 11.sp, color: Colors.purple),
                ),
              ),
            ],
          ),
        ),
        IconButton(
          icon: const Icon(Icons.edit, color: Colors.grey),
          onPressed: () => _showEditServiceDialog(key, service),
        ),
        IconButton(
          icon: const Icon(Icons.delete, color: Colors.red),
          onPressed: () => _deleteService(key),
        ),
      ],
    );
  }

  /// 显示批量添加人数对话框
  void _showAddPartySizeDialog() {
    // 获取当前配置的人数范围
    final sizes = List<String>.from(_configData!['party_sizes'] ?? []);
    int? currentMin;
    int? currentMax;
    if (sizes.isNotEmpty) {
      final numbers = sizes
          .map((s) => int.tryParse(s.replaceAll('位', '')) ?? 0)
          .where((n) => n > 0)
          .toList();
      if (numbers.isNotEmpty) {
        numbers.sort();
        currentMin = numbers.first;
        currentMax = numbers.last;
      }
    }

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => _BatchPartySizeConfigSheet(
        initialMin: currentMin,
        initialMax: currentMax,
        onConfirm: (List<String> newSizes) {
          setState(() {
            // 直接替换为新的人数范围
            _configData!['party_sizes'] = newSizes;
          });
        },
      ),
    );
  }

  /// 显示添加座位对话框
  void _showAddSeatDialog() {
    Fluttertoast.showToast(msg: '添加座位功能开发中');
    // TODO: 实现完整的座位添加表单
  }

  /// 显示编辑座位对话框
  void _showEditSeatDialog(String key, Map<String, dynamic> seat) {
    Fluttertoast.showToast(msg: '编辑座位功能开发中');
    // TODO: 实现完整的座位编辑表单
  }

  /// 删除座位
  void _deleteSeat(String key) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除座位"$key"吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                final seats = Map<String, dynamic>.from(_configData!['seats']);
                seats.remove(key);
                _configData!['seats'] = seats;
              });
              Navigator.pop(context);
              Fluttertoast.showToast(msg: '已删除');
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  /// 显示添加服务对话框
  void _showAddServiceDialog() {
    Fluttertoast.showToast(msg: '添加服务功能开发中');
    // TODO: 实现完整的服务添加表单
  }

  /// 显示编辑服务对话框
  void _showEditServiceDialog(String key, Map<String, dynamic> service) {
    Fluttertoast.showToast(msg: '编辑服务功能开发中');
    // TODO: 实现完整的服务编辑表单
  }

  /// 删除服务
  void _deleteService(String key) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认删除'),
        content: Text('确定要删除服务"$key"吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              setState(() {
                final services =
                    Map<String, dynamic>.from(_configData!['services']);
                services.remove(key);
                _configData!['services'] = services;
              });
              Navigator.pop(context);
              Fluttertoast.showToast(msg: '已删除');
            },
            style: TextButton.styleFrom(foregroundColor: Colors.red),
            child: const Text('删除'),
          ),
        ],
      ),
    );
  }

  /// 保存配置
  Future<void> _saveConfig() async {
    if (_isSaving) return;

    // 验证数据
    final maxDays = int.tryParse(_maxAdvanceDaysController.text);
    final depositRate = int.tryParse(_depositRateController.text);

    if (maxDays == null || maxDays < 1) {
      Fluttertoast.showToast(msg: '请输入有效的提前预订天数');
      return;
    }

    if (depositRate == null || depositRate < 0 || depositRate > 100) {
      Fluttertoast.showToast(msg: '定金比例必须在0-100之间');
      return;
    }

    // 验证时段组
    if (_timeSlotGroups.isEmpty) {
      Fluttertoast.showToast(msg: '请至少添加一个可预订时段');
      return;
    }

    // 验证座位区域
    if (_seatAreas.isEmpty) {
      Fluttertoast.showToast(msg: '请至少添加一个座位区域');
      return;
    }

    // 验证人数配置
    final partySizes = List<String>.from(_configData!['party_sizes'] ?? []);
    if (partySizes.isEmpty) {
      Fluttertoast.showToast(msg: '请配置招待人数范围');
      return;
    }

    setState(() => _isSaving = true);

    try {
      // 构建请求数据
      final requestData = {
        'is_active': _configData!['is_active'] ?? true,
        'max_advance_days': maxDays,
        'deposit_rate': depositRate / 100,
        'party_sizes': partySizes,
        'available_times': _buildAvailableTimesData(),
        'seats': _buildSeatsData(),
        'services': _buildServicesData(),
      };

      // 调用API保存配置
      final response = await _apiService.post(
        '/merchant/booking-config/${widget.restaurantId}/',
        data: requestData,
      );

      final data = response.data;
      if (data['code'] == 200) {
        Fluttertoast.showToast(msg: '✅ 保存成功');
        // 返回上一页并通知刷新
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        throw Exception(data['message'] ?? '保存失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '保存失败：$e');
    } finally {
      if (mounted) {
        setState(() => _isSaving = false);
      }
    }
  }

  /// 构建时段配置数据
  List<Map<String, dynamic>> _buildAvailableTimesData() {
    return _timeSlotGroups.map((group) {
      return {
        'days': group.days,
        'time_ranges': group.timeRanges.map((r) {
          return {'start': r.startTime, 'end': r.endTime};
        }).toList(),
        'interval': group.interval,
        'is_enabled': group.isEnabled,
      };
    }).toList();
  }

  /// 构建座位区域数据
  List<Map<String, dynamic>> _buildSeatsData() {
    return _seatAreas.map((area) {
      return {
        'name': area.name,
        'min_capacity': area.minCapacity,
        'max_capacity': area.maxCapacity,
        'count': area.count,
        'tables': area.tables.map((t) => t.toJson()).toList(),
      };
    }).toList();
  }

  /// 构建服务选项数据
  List<Map<String, dynamic>> _buildServicesData() {
    return _serviceOptions.map((option) {
      return {
        'name': option.name,
        'description': option.description,
      };
    }).toList();
  }
}

// ==================== 时间范围数据模型 ====================
class TimeRange {
  String startTime;
  String endTime;

  TimeRange({required this.startTime, required this.endTime});

  /// 生成时间点列表
  List<String> generateTimes(int interval) {
    final List<String> times = [];
    final startParts = startTime.split(':');
    final endParts = endTime.split(':');

    int startMinutes = int.parse(startParts[0]) * 60 + int.parse(startParts[1]);
    int endMinutes = int.parse(endParts[0]) * 60 + int.parse(endParts[1]);

    if (endMinutes <= startMinutes) {
      endMinutes += 24 * 60;
    }

    int currentMinutes = startMinutes;
    while (currentMinutes <= endMinutes) {
      final hour = (currentMinutes ~/ 60) % 24;
      final minute = currentMinutes % 60;
      times.add(
          '${hour.toString().padLeft(2, '0')}:${minute.toString().padLeft(2, '0')}');
      currentMinutes += interval;
    }

    return times;
  }
}

// ==================== 服务选项数据模型 ====================
class ServiceOption {
  String name; // 服务名称，如"生日"、"约会"
  String description; // 服务描述

  ServiceOption({
    required this.name,
    required this.description,
  });

  /// 根据名称自动获取图标
  IconData get icon {
    if (name.contains('生日')) return Icons.cake;
    if (name.contains('约会') || name.contains('纪念')) return Icons.favorite;
    if (name.contains('商') || name.contains('宴')) return Icons.business;
    if (name.contains('聚') || name.contains('家庭')) return Icons.groups;
    return Icons.card_giftcard;
  }

  /// 根据名称自动获取颜色
  Color get color {
    if (name.contains('生日')) return Colors.orange;
    if (name.contains('约会') || name.contains('纪念')) return Colors.pink;
    if (name.contains('商') || name.contains('宴')) return Colors.blue;
    if (name.contains('聚') || name.contains('家庭')) return Colors.purple;
    return Colors.grey;
  }
}

// ==================== 桌号数据模型 ====================
class TableInfo {
  String id;
  String name;
  bool isAvailable;

  TableInfo({
    required this.id,
    required this.name,
    this.isAvailable = true,
  });

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'is_available': isAvailable,
      };

  factory TableInfo.fromJson(Map<String, dynamic> json) => TableInfo(
        id: json['id'] ?? '',
        name: json['name'] ?? '',
        isAvailable: json['is_available'] ?? true,
      );
}

// ==================== 座位区域数据模型 ====================
class SeatArea {
  String name; // 区域名称，如"大厅"、"包间"
  int minCapacity; // 最小人数
  int maxCapacity; // 最大人数
  int count; // 该区域座位数量
  List<TableInfo> tables; // 桌号列表

  SeatArea({
    required this.name,
    required this.minCapacity,
    required this.maxCapacity,
    required this.count,
    List<TableInfo>? tables,
  }) : tables = tables ?? [];

  String get capacityText => '$minCapacity-$maxCapacity人';

  /// 根据 count 自动生成桌号
  void generateTables() {
    // 保留已有的桌号（在 count 范围内）
    final existingTables = tables.take(count).toList();
    final newTables = <TableInfo>[];

    for (int i = 0; i < count; i++) {
      if (i < existingTables.length) {
        newTables.add(existingTables[i]);
      } else {
        // 生成新桌号
        newTables.add(TableInfo(
          id: 't_${DateTime.now().millisecondsSinceEpoch}_$i',
          name: '$name${i + 1}',
          isAvailable: true,
        ));
      }
    }
    tables = newTables;
  }
}

// ==================== 时段组数据模型 ====================
class TimeSlotGroup {
  List<int> days; // 1-7 代表周一到周日
  List<TimeRange> timeRanges; // 多个时间范围
  int interval; // 间隔分钟数
  bool isEnabled;

  TimeSlotGroup({
    required this.days,
    required this.timeRanges,
    required this.interval,
    this.isEnabled = true,
  });

  /// 生成所有时间点列表
  List<String> generateTimes() {
    final List<String> allTimes = [];
    for (var range in timeRanges) {
      allTimes.addAll(range.generateTimes(interval));
    }
    return allTimes;
  }

  /// 获取时间范围显示文本
  String getTimeRangesText() {
    return timeRanges.map((r) => '${r.startTime}-${r.endTime}').join('，');
  }
}

// ==================== 时段组配置底部弹窗 ====================
class _TimeSlotGroupConfigSheet extends StatefulWidget {
  final Function(TimeSlotGroup) onConfirm;
  final TimeSlotGroup? initialGroup;

  const _TimeSlotGroupConfigSheet({
    required this.onConfirm,
    this.initialGroup,
  });

  @override
  State<_TimeSlotGroupConfigSheet> createState() =>
      _TimeSlotGroupConfigSheetState();
}

class _TimeSlotGroupConfigSheetState extends State<_TimeSlotGroupConfigSheet> {
  List<int> _selectedDays = [1, 2, 3, 4, 5];
  List<TimeRange> _timeRanges = [
    TimeRange(startTime: '09:00', endTime: '22:00')
  ];
  int _intervalIndex = 1;
  final List<int> _intervals = [15, 30, 60];

  @override
  void initState() {
    super.initState();
    if (widget.initialGroup != null) {
      _selectedDays = List.from(widget.initialGroup!.days);
      _timeRanges = List.from(widget.initialGroup!.timeRanges);
      _intervalIndex = _intervals.indexOf(widget.initialGroup!.interval);
      if (_intervalIndex < 0) _intervalIndex = 1;
    }
  }

  String _getDayName(int day) {
    const names = ['一', '二', '三', '四', '五', '六', '日'];
    return names[day - 1];
  }

  int _getTotalTimeSlotsCount() {
    int total = 0;
    for (var range in _timeRanges) {
      total += range.generateTimes(_intervals[_intervalIndex]).length;
    }
    return total;
  }

  /// 检查时间段是否有冲突
  bool _hasTimeConflict() {
    if (_timeRanges.length <= 1) return false;

    int getMinutes(String time) {
      final parts = time.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    }

    for (int i = 0; i < _timeRanges.length; i++) {
      final range1Start = getMinutes(_timeRanges[i].startTime);
      var range1End = getMinutes(_timeRanges[i].endTime);
      if (range1End <= range1Start) range1End += 24 * 60;

      for (int j = i + 1; j < _timeRanges.length; j++) {
        final range2Start = getMinutes(_timeRanges[j].startTime);
        var range2End = getMinutes(_timeRanges[j].endTime);
        if (range2End <= range2Start) range2End += 24 * 60;

        // 检查是否重叠
        if ((range1Start >= range2Start && range1Start < range2End) ||
            (range1End > range2Start && range1End <= range2End) ||
            (range1Start <= range2Start && range1End >= range2End) ||
            (range2Start >= range1Start && range2Start < range1End)) {
          return true;
        }
      }
    }
    return false;
  }

  /// 检查某个时间段是否与其他时间段冲突
  bool _isRangeConflict(int index) {
    if (_timeRanges.length <= 1) return false;

    int getMinutes(String time) {
      final parts = time.split(':');
      return int.parse(parts[0]) * 60 + int.parse(parts[1]);
    }

    final range1Start = getMinutes(_timeRanges[index].startTime);
    var range1End = getMinutes(_timeRanges[index].endTime);
    if (range1End <= range1Start) range1End += 24 * 60;

    for (int j = 0; j < _timeRanges.length; j++) {
      if (j == index) continue;

      final range2Start = getMinutes(_timeRanges[j].startTime);
      var range2End = getMinutes(_timeRanges[j].endTime);
      if (range2End <= range2Start) range2End += 24 * 60;

      if ((range1Start >= range2Start && range1Start < range2End) ||
          (range1End > range2Start && range1End <= range2End) ||
          (range1Start <= range2Start && range1End >= range2End) ||
          (range2Start >= range1Start && range2Start < range1End)) {
        return true;
      }
    }
    return false;
  }

  void _addTimeRange() {
    if (_timeRanges.length >= 3) {
      Fluttertoast.showToast(msg: '最多添加3个时间段');
      return;
    }
    setState(() {
      _timeRanges.add(TimeRange(startTime: '17:00', endTime: '21:00'));
    });
  }

  void _removeTimeRange(int index) {
    if (_timeRanges.length <= 1) {
      Fluttertoast.showToast(msg: '至少保留1个时间段');
      return;
    }
    setState(() {
      _timeRanges.removeAt(index);
    });
  }

  void _editTimeRange(int index) {
    final range = _timeRanges[index];
    final startParts = range.startTime.split(':');
    final endParts = range.endTime.split(':');

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => _TimeRangeEditSheet(
        startHour: int.parse(startParts[0]),
        startMinute: int.parse(startParts[1]),
        endHour: int.parse(endParts[0]),
        endMinute: int.parse(endParts[1]),
        onConfirm: (start, end) {
          setState(() {
            _timeRanges[index] = TimeRange(startTime: start, endTime: end);
          });
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final hasConflict = _hasTimeConflict();
    final canConfirm =
        _selectedDays.isNotEmpty && _timeRanges.isNotEmpty && !hasConflict;

    return Container(
      height: MediaQuery.of(context).size.height * 0.7,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(20),
          topRight: Radius.circular(20),
        ),
      ),
      child: Column(
        children: [
          // 头部
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Icon(Icons.close, size: 24.sp),
                ),
                Text(widget.initialGroup != null ? '编辑时段组' : '添加时段组',
                    style: TextStyle(
                        fontSize: 18.sp, fontWeight: FontWeight.bold)),
                GestureDetector(
                  onTap: canConfirm
                      ? () {
                          final group = TimeSlotGroup(
                            days: _selectedDays,
                            timeRanges: _timeRanges,
                            interval: _intervals[_intervalIndex],
                            isEnabled: true,
                          );
                          widget.onConfirm(group);
                          Navigator.pop(context);
                        }
                      : null,
                  child: Text('确认',
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: canConfirm
                            ? const Color(0xFFFF6B35)
                            : Colors.grey[400],
                        fontWeight: FontWeight.w500,
                      )),
                ),
              ],
            ),
          ),

          Expanded(
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 营业日选择
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('营业日',
                            style: TextStyle(
                                fontSize: 15.sp, fontWeight: FontWeight.w600)),
                        SizedBox(height: 12.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: List.generate(7, (index) {
                            final day = index + 1;
                            final isSelected = _selectedDays.contains(day);
                            return GestureDetector(
                              onTap: () => setState(() {
                                if (isSelected)
                                  _selectedDays.remove(day);
                                else
                                  _selectedDays.add(day);
                                _selectedDays.sort();
                              }),
                              child: Container(
                                width: 40.w,
                                height: 40.w,
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? const Color(0xFFFF6B35)
                                      : Colors.grey[100],
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Center(
                                  child: Text('周${_getDayName(day)}',
                                      style: TextStyle(
                                          fontSize: 12.sp,
                                          fontWeight: FontWeight.w600,
                                          color: isSelected
                                              ? Colors.white
                                              : Colors.grey[700])),
                                ),
                              ),
                            );
                          }),
                        ),
                        SizedBox(height: 8.h),
                        Row(
                          children: [
                            _buildQuickSelectChip('工作日', [1, 2, 3, 4, 5]),
                            SizedBox(width: 8.w),
                            _buildQuickSelectChip('周末', [6, 7]),
                            SizedBox(width: 8.w),
                            _buildQuickSelectChip('每天', [1, 2, 3, 4, 5, 6, 7]),
                          ],
                        ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: Colors.grey[200]),

                  // 时间段列表
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Text('时间段',
                                style: TextStyle(
                                    fontSize: 15.sp,
                                    fontWeight: FontWeight.w600)),
                            const Spacer(),
                            if (hasConflict)
                              Row(
                                children: [
                                  Icon(Icons.warning_amber_rounded,
                                      size: 14.sp, color: Colors.red),
                                  SizedBox(width: 4.w),
                                  Text('时间段重叠',
                                      style: TextStyle(
                                          fontSize: 12.sp, color: Colors.red)),
                                  SizedBox(width: 8.w),
                                ],
                              ),
                            Text('共${_getTotalTimeSlotsCount()}个时段',
                                style: TextStyle(
                                    fontSize: 12.sp, color: Colors.grey)),
                          ],
                        ),
                        SizedBox(height: 12.h),
                        ...List.generate(_timeRanges.length, (index) {
                          final range = _timeRanges[index];
                          final isConflict = _isRangeConflict(index);
                          return Container(
                            margin: EdgeInsets.only(bottom: 8.h),
                            padding: EdgeInsets.symmetric(
                                horizontal: 12.w, vertical: 10.h),
                            decoration: BoxDecoration(
                              color:
                                  isConflict ? Colors.red[50] : Colors.grey[50],
                              borderRadius: BorderRadius.circular(8.r),
                              border: Border.all(
                                color: isConflict
                                    ? Colors.red
                                    : const Color(0xFFFF6B35).withOpacity(0.2),
                                width: isConflict ? 1.5 : 1,
                              ),
                            ),
                            child: Row(
                              children: [
                                Icon(Icons.access_time,
                                    size: 18.sp,
                                    color: isConflict
                                        ? Colors.red
                                        : const Color(0xFFFF6B35)),
                                SizedBox(width: 8.w),
                                Expanded(
                                  child: GestureDetector(
                                    onTap: () => _editTimeRange(index),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                            '${range.startTime}-${range.endTime}',
                                            style: TextStyle(
                                                fontSize: 15.sp,
                                                fontWeight: FontWeight.w600,
                                                color: isConflict
                                                    ? Colors.red
                                                    : Colors.black87)),
                                        if (isConflict)
                                          Text('与其他时间段重叠',
                                              style: TextStyle(
                                                  fontSize: 11.sp,
                                                  color: Colors.red)),
                                      ],
                                    ),
                                  ),
                                ),
                                Text(
                                    '${range.generateTimes(_intervals[_intervalIndex]).length}个',
                                    style: TextStyle(
                                        fontSize: 12.sp, color: Colors.grey)),
                                SizedBox(width: 8.w),
                                GestureDetector(
                                  onTap: () => _editTimeRange(index),
                                  child: Icon(Icons.edit,
                                      size: 18.sp, color: Colors.grey[400]),
                                ),
                                SizedBox(width: 8.w),
                                GestureDetector(
                                  onTap: () => _removeTimeRange(index),
                                  child: Icon(Icons.remove_circle_outline,
                                      size: 18.sp, color: Colors.red[300]),
                                ),
                              ],
                            ),
                          );
                        }),
                        if (_timeRanges.length < 3)
                          GestureDetector(
                            onTap: _addTimeRange,
                            child: Container(
                              padding: EdgeInsets.symmetric(vertical: 10.h),
                              decoration: BoxDecoration(
                                border: Border.all(
                                    color: const Color(0xFFFF6B35)
                                        .withOpacity(0.3),
                                    style: BorderStyle.solid),
                                borderRadius: BorderRadius.circular(8.r),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Icon(Icons.add_circle_outline,
                                      color: const Color(0xFFFF6B35),
                                      size: 18.sp),
                                  SizedBox(width: 6.w),
                                  Text('添加时间段（最多3段）',
                                      style: TextStyle(
                                          fontSize: 13.sp,
                                          color: const Color(0xFFFF6B35))),
                                ],
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: Colors.grey[200]),

                  // 间隔时长选择
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('间隔时长',
                            style: TextStyle(
                                fontSize: 15.sp, fontWeight: FontWeight.w600)),
                        SizedBox(height: 12.h),
                        Row(
                          children: List.generate(3, (index) {
                            final isSelected = _intervalIndex == index;
                            final labels = ['15分钟', '30分钟', '60分钟'];
                            return Expanded(
                              child: GestureDetector(
                                onTap: () =>
                                    setState(() => _intervalIndex = index),
                                child: Container(
                                  margin: EdgeInsets.symmetric(horizontal: 4.w),
                                  padding: EdgeInsets.symmetric(vertical: 12.h),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFFF6B35)
                                            .withOpacity(0.1)
                                        : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(8.r),
                                    border: Border.all(
                                        color: isSelected
                                            ? const Color(0xFFFF6B35)
                                            : Colors.transparent),
                                  ),
                                  child: Center(
                                    child: Text(labels[index],
                                        style: TextStyle(
                                            fontSize: 14.sp,
                                            color: isSelected
                                                ? const Color(0xFFFF6B35)
                                                : Colors.grey[700],
                                            fontWeight: isSelected
                                                ? FontWeight.w500
                                                : FontWeight.normal)),
                                  ),
                                ),
                              ),
                            );
                          }),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }

  Widget _buildQuickSelectChip(String label, List<int> days) {
    final isSelected = _selectedDays.length == days.length &&
        _selectedDays.every((d) => days.contains(d));
    return GestureDetector(
      onTap: () => setState(() => _selectedDays = List.from(days)),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isSelected
              ? const Color(0xFFFF6B35).withOpacity(0.1)
              : Colors.grey[100],
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
              color: isSelected ? const Color(0xFFFF6B35) : Colors.transparent),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12.sp,
                color:
                    isSelected ? const Color(0xFFFF6B35) : Colors.grey[600])),
      ),
    );
  }
}

// ==================== 时间范围编辑弹窗 ====================
class _TimeRangeEditSheet extends StatefulWidget {
  final int startHour, startMinute, endHour, endMinute;
  final Function(String start, String end) onConfirm;

  const _TimeRangeEditSheet({
    required this.startHour,
    required this.startMinute,
    required this.endHour,
    required this.endMinute,
    required this.onConfirm,
  });

  @override
  State<_TimeRangeEditSheet> createState() => _TimeRangeEditSheetState();
}

class _TimeRangeEditSheetState extends State<_TimeRangeEditSheet> {
  late int _startHour, _startMinute, _endHour, _endMinute;
  late FixedExtentScrollController _startHourCtrl,
      _startMinuteCtrl,
      _endHourCtrl,
      _endMinuteCtrl;

  @override
  void initState() {
    super.initState();
    _startHour = widget.startHour;
    _startMinute = widget.startMinute;
    _endHour = widget.endHour;
    _endMinute = widget.endMinute;
    _startHourCtrl = FixedExtentScrollController(initialItem: _startHour);
    _startMinuteCtrl = FixedExtentScrollController(initialItem: _startMinute);
    _endHourCtrl = FixedExtentScrollController(initialItem: _endHour);
    _endMinuteCtrl = FixedExtentScrollController(initialItem: _endMinute);
  }

  @override
  void dispose() {
    _startHourCtrl.dispose();
    _startMinuteCtrl.dispose();
    _endHourCtrl.dispose();
    _endMinuteCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.4,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20), topRight: Radius.circular(20)),
      ),
      child: Column(
        children: [
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
            decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: Colors.grey[200]!))),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Icon(Icons.close, size: 24.sp)),
                Text(
                    '${_startHour.toString().padLeft(2, '0')}:${_startMinute.toString().padLeft(2, '0')}-${_endHour.toString().padLeft(2, '0')}:${_endMinute.toString().padLeft(2, '0')}',
                    style: TextStyle(
                        fontSize: 18.sp, fontWeight: FontWeight.bold)),
                GestureDetector(
                  onTap: () {
                    widget.onConfirm(
                      '${_startHour.toString().padLeft(2, '0')}:${_startMinute.toString().padLeft(2, '0')}',
                      '${_endHour.toString().padLeft(2, '0')}:${_endMinute.toString().padLeft(2, '0')}',
                    );
                    Navigator.pop(context);
                  },
                  child: Text('确认',
                      style: TextStyle(
                          fontSize: 16.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.w500)),
                ),
              ],
            ),
          ),
          Expanded(
            child: Row(
              children: [
                Expanded(
                    child: CupertinoPicker(
                        scrollController: _startHourCtrl,
                        itemExtent: 40.h,
                        onSelectedItemChanged: (i) =>
                            setState(() => _startHour = i),
                        children: List.generate(
                            24,
                            (i) => Center(
                                child: Text('${i.toString().padLeft(2, '0')}时',
                                    style: TextStyle(fontSize: 18.sp)))))),
                Expanded(
                    child: CupertinoPicker(
                        scrollController: _startMinuteCtrl,
                        itemExtent: 40.h,
                        onSelectedItemChanged: (i) =>
                            setState(() => _startMinute = i),
                        children: List.generate(
                            60,
                            (i) => Center(
                                child: Text('${i.toString().padLeft(2, '0')}分',
                                    style: TextStyle(fontSize: 18.sp)))))),
                Padding(
                    padding: EdgeInsets.symmetric(horizontal: 8.w),
                    child: Text('至',
                        style: TextStyle(fontSize: 16.sp, color: Colors.grey))),
                Expanded(
                    child: CupertinoPicker(
                        scrollController: _endHourCtrl,
                        itemExtent: 40.h,
                        onSelectedItemChanged: (i) =>
                            setState(() => _endHour = i),
                        children: List.generate(
                            24,
                            (i) => Center(
                                child: Text('${i.toString().padLeft(2, '0')}时',
                                    style: TextStyle(fontSize: 18.sp)))))),
                Expanded(
                    child: CupertinoPicker(
                        scrollController: _endMinuteCtrl,
                        itemExtent: 40.h,
                        onSelectedItemChanged: (i) =>
                            setState(() => _endMinute = i),
                        children: List.generate(
                            60,
                            (i) => Center(
                                child: Text('${i.toString().padLeft(2, '0')}分',
                                    style: TextStyle(fontSize: 18.sp)))))),
              ],
            ),
          ),
          SizedBox(height: MediaQuery.of(context).padding.bottom),
        ],
      ),
    );
  }
}

// ==================== 批量人数配置底部弹窗 ====================
class _BatchPartySizeConfigSheet extends StatefulWidget {
  final Function(List<String>) onConfirm;
  final int? initialMin;
  final int? initialMax;

  const _BatchPartySizeConfigSheet({
    required this.onConfirm,
    this.initialMin,
    this.initialMax,
  });

  @override
  State<_BatchPartySizeConfigSheet> createState() =>
      _BatchPartySizeConfigSheetState();
}

class _BatchPartySizeConfigSheetState
    extends State<_BatchPartySizeConfigSheet> {
  late int _minSize;
  late int _maxSize;

  late FixedExtentScrollController _minController;
  late FixedExtentScrollController _maxController;

  @override
  void initState() {
    super.initState();
    _minSize = widget.initialMin ?? 2;
    _maxSize = widget.initialMax ?? 10;
    _minController = FixedExtentScrollController(initialItem: _minSize - 1);
    _maxController = FixedExtentScrollController(initialItem: _maxSize - 1);
  }

  @override
  void dispose() {
    _minController.dispose();
    _maxController.dispose();
    super.dispose();
  }

  /// 生成人数选项（从最小到最大，每个都包含）
  List<String> _generateSizes() {
    if (_minSize > _maxSize) return [];
    final List<String> sizes = [];
    for (int i = _minSize; i <= _maxSize; i++) {
      sizes.add('${i}位');
    }
    return sizes;
  }

  @override
  Widget build(BuildContext context) {
    final isValid = _minSize <= _maxSize;
    final count = isValid ? (_maxSize - _minSize + 1) : 0;

    return Container(
      height: MediaQuery.of(context).size.height * 0.45,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.only(
          topLeft: Radius.circular(24),
          topRight: Radius.circular(24),
        ),
      ),
      child: Column(
        children: [
          // 顶部拖动条
          Container(
            margin: EdgeInsets.only(top: 12.h),
            width: 40.w,
            height: 4.h,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(2.r),
            ),
          ),

          // 头部
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                GestureDetector(
                  onTap: () => Navigator.pop(context),
                  child: Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      shape: BoxShape.circle,
                    ),
                    child:
                        Icon(Icons.close, size: 20.sp, color: Colors.grey[600]),
                  ),
                ),
                Column(
                  children: [
                    Text(
                      '招待人数范围',
                      style: TextStyle(
                        fontSize: 17.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: isValid
                            ? const Color(0xFFFF6B35).withOpacity(0.1)
                            : Colors.red[50],
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Text(
                        isValid
                            ? '$_minSize位 - $_maxSize位 · 共${count}个选项'
                            : '请选择有效范围',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: isValid ? const Color(0xFFFF6B35) : Colors.red,
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: isValid
                      ? () {
                          final sizes = _generateSizes();
                          widget.onConfirm(sizes);
                          Navigator.pop(context);
                          Fluttertoast.showToast(
                              msg: '已添加 ${sizes.length} 个人数选项');
                        }
                      : null,
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      gradient: isValid
                          ? const LinearGradient(
                              colors: [Color(0xFFFF6B35), Color(0xFFFF8F5A)],
                            )
                          : null,
                      color: isValid ? null : Colors.grey[300],
                      borderRadius: BorderRadius.circular(20.r),
                      boxShadow: isValid
                          ? [
                              BoxShadow(
                                color: const Color(0xFFFF6B35).withOpacity(0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ]
                          : null,
                    ),
                    child: Text(
                      '确认',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: isValid ? Colors.white : Colors.grey[500],
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),

          Divider(height: 1, color: Colors.grey[100]),

          // 人数选择器
          Expanded(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 24.w),
              child: Row(
                children: [
                  // 最小人数
                  Expanded(
                    child: Column(
                      children: [
                        SizedBox(height: 12.h),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 16.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          child: Text(
                            '最少',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.blue[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Expanded(
                          child: CupertinoPicker(
                            scrollController: _minController,
                            itemExtent: 44.h,
                            selectionOverlay: Container(
                              decoration: BoxDecoration(
                                border: Border.symmetric(
                                  horizontal: BorderSide(
                                      color: Colors.blue[200]!, width: 1),
                                ),
                              ),
                            ),
                            onSelectedItemChanged: (index) {
                              setState(() => _minSize = index + 1);
                            },
                            children: List.generate(30, (index) {
                              return Center(
                                child: Text(
                                  '${index + 1}位',
                                  style: TextStyle(
                                    fontSize: 20.sp,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 至
                  Container(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.grey[200],
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '至',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  // 最大人数
                  Expanded(
                    child: Column(
                      children: [
                        SizedBox(height: 12.h),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 16.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(16.r),
                          ),
                          child: Text(
                            '最多',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.green[700],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        SizedBox(height: 8.h),
                        Expanded(
                          child: CupertinoPicker(
                            scrollController: _maxController,
                            itemExtent: 44.h,
                            selectionOverlay: Container(
                              decoration: BoxDecoration(
                                border: Border.symmetric(
                                  horizontal: BorderSide(
                                      color: Colors.green[200]!, width: 1),
                                ),
                              ),
                            ),
                            onSelectedItemChanged: (index) {
                              setState(() => _maxSize = index + 1);
                            },
                            children: List.generate(30, (index) {
                              return Center(
                                child: Text(
                                  '${index + 1}位',
                                  style: TextStyle(
                                    fontSize: 20.sp,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          SizedBox(height: MediaQuery.of(context).padding.bottom + 16.h),
        ],
      ),
    );
  }
}

// ==================== 座位区域编辑页面 ====================
class SeatAreaEditPage extends StatefulWidget {
  final SeatArea? initialArea;

  const SeatAreaEditPage({super.key, this.initialArea});

  @override
  State<SeatAreaEditPage> createState() => _SeatAreaEditPageState();
}

class _SeatAreaEditPageState extends State<SeatAreaEditPage> {
  final _nameController = TextEditingController();
  int _minCapacity = 2;
  int _maxCapacity = 8;
  int _count = 10;
  List<TableInfo> _tables = [];

  late FixedExtentScrollController _minController;
  late FixedExtentScrollController _maxController;
  late FixedExtentScrollController _countController;

  @override
  void initState() {
    super.initState();
    if (widget.initialArea != null) {
      _nameController.text = widget.initialArea!.name;
      _minCapacity = widget.initialArea!.minCapacity;
      _maxCapacity = widget.initialArea!.maxCapacity;
      _count = widget.initialArea!.count;
      _tables = List.from(widget.initialArea!.tables);
    }
    _minController = FixedExtentScrollController(initialItem: _minCapacity - 1);
    _maxController = FixedExtentScrollController(initialItem: _maxCapacity - 1);
    _countController = FixedExtentScrollController(initialItem: _count - 1);
  }

  @override
  void dispose() {
    _nameController.dispose();
    _minController.dispose();
    _maxController.dispose();
    _countController.dispose();
    super.dispose();
  }

  bool get _canConfirm =>
      _nameController.text.isNotEmpty && _maxCapacity >= _minCapacity;

  /// 判断是否为包间类型区域
  bool get _isPrivateRoom {
    final name = _nameController.text.trim();
    return name.contains('包间') ||
        name.contains('VIP') ||
        name.contains('厅') ||
        name.contains('房');
  }

  /// 自动生成桌号
  void _generateTables() {
    final areaName = _nameController.text.trim();
    if (areaName.isEmpty) {
      Fluttertoast.showToast(msg: '请先输入区域名称');
      return;
    }

    // 包间类型不自动生成，提示手动输入
    if (_isPrivateRoom) {
      Fluttertoast.showToast(msg: '包间建议手动输入房间名称');
      // 生成空白占位，让用户编辑
      final newTables = <TableInfo>[];
      for (int i = 0; i < _count; i++) {
        if (i < _tables.length && _tables[i].name.isNotEmpty) {
          newTables.add(_tables[i]);
        } else {
          newTables.add(TableInfo(
            id: 't_${DateTime.now().millisecondsSinceEpoch}_$i',
            name: '${_isPrivateRoom ? "房间" : areaName}${i + 1}',
            isAvailable: true,
          ));
        }
      }
      setState(() {
        _tables = newTables;
      });
      return;
    }

    final existingTables = _tables.take(_count).toList();
    final newTables = <TableInfo>[];

    // 智能命名规则
    String prefix;
    if (RegExp(r'^[A-Za-z]区?$').hasMatch(areaName)) {
      // 单字母或字母+区：A、B、A区、B区 → A1, A2...
      prefix = areaName.replaceAll('区', '').toUpperCase();
    } else if (RegExp(r'^[A-Za-z]$').hasMatch(areaName)) {
      // 纯单字母：A、B、C → A1, A2...
      prefix = areaName.toUpperCase();
    } else {
      // 其他：大厅 → 大厅1, 大厅2...
      prefix = areaName;
    }

    for (int i = 0; i < _count; i++) {
      if (i < existingTables.length) {
        newTables.add(existingTables[i]);
      } else {
        newTables.add(TableInfo(
          id: 't_${DateTime.now().millisecondsSinceEpoch}_$i',
          name: '$prefix${i + 1}',
          isAvailable: true,
        ));
      }
    }
    setState(() {
      _tables = newTables;
    });
    Fluttertoast.showToast(msg: '已生成 $_count 个桌号');
  }

  /// 编辑单个桌号名称
  void _editTableName(int index) {
    final table = _tables[index];
    final controller = TextEditingController(text: table.name);

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('编辑桌号'),
        content: TextField(
          controller: controller,
          autofocus: true,
          decoration: InputDecoration(
            hintText: '请输入桌号名称',
            filled: true,
            fillColor: Colors.grey[100],
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.r),
              borderSide: BorderSide.none,
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              if (controller.text.trim().isNotEmpty) {
                setState(() {
                  _tables[index] = TableInfo(
                    id: table.id,
                    name: controller.text.trim(),
                    isAvailable: table.isAvailable,
                  );
                });
              }
              Navigator.pop(context);
            },
            child: const Text('确定', style: TextStyle(color: Color(0xFFFF6B35))),
          ),
        ],
      ),
    );
  }

  /// 切换桌号可用状态
  void _toggleTableAvailable(int index) {
    setState(() {
      _tables[index] = TableInfo(
        id: _tables[index].id,
        name: _tables[index].name,
        isAvailable: !_tables[index].isAvailable,
      );
    });
  }

  void _handleConfirm() {
    if (!_canConfirm) return;
    final area = SeatArea(
      name: _nameController.text.trim(),
      minCapacity: _minCapacity,
      maxCapacity: _maxCapacity,
      count: _count,
      tables: _tables,
    );
    Navigator.pop(context, area);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: Text(
          widget.initialArea != null ? '编辑座位区域' : '添加座位区域',
          style: TextStyle(fontSize: 17.sp, fontWeight: FontWeight.w600),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        surfaceTintColor: Colors.transparent,
        actions: [
          Container(
            margin: EdgeInsets.only(right: 12.w),
            child: TextButton(
              onPressed: _canConfirm ? _handleConfirm : null,
              style: TextButton.styleFrom(
                backgroundColor:
                    _canConfirm ? const Color(0xFFFF6B35) : Colors.grey[300],
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20.r),
                ),
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
              ),
              child: Text(
                '保存',
                style: TextStyle(
                  color: _canConfirm ? Colors.white : Colors.grey[500],
                  fontWeight: FontWeight.w600,
                  fontSize: 14.sp,
                ),
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // 命名提示 - 优化样式
            Container(
              margin: EdgeInsets.all(16.w),
              padding: EdgeInsets.all(14.w),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [const Color(0xFFE8F4FD), const Color(0xFFF0F7FF)],
                  begin: Alignment.topLeft,
                  end: Alignment.bottomRight,
                ),
                borderRadius: BorderRadius.circular(12.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.blue.withOpacity(0.08),
                    blurRadius: 8,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: EdgeInsets.all(6.w),
                    decoration: BoxDecoration(
                      color: Colors.amber[100],
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Text('💡', style: TextStyle(fontSize: 16.sp)),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '命名建议',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.w600,
                            color: const Color(0xFF1565C0),
                          ),
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          '• 大厅按桌型分区：A区(小桌2-4人)、B区(大桌4-8人)\n• 使用字母命名可自动生成：A1, A2, B1...\n• 包间建议手动输入房间名',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: const Color(0xFF1976D2),
                            height: 1.6,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            // 区域名称卡片 - 优化样式
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题区域
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            Icons.edit_location_alt,
                            size: 20.sp,
                            color: const Color(0xFFFF6B35),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          '区域名称',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.grey[100]),
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // 输入框
                        TextField(
                          controller: _nameController,
                          style: TextStyle(
                              fontSize: 15.sp, fontWeight: FontWeight.w500),
                          decoration: InputDecoration(
                            hintText: '请输入区域名称',
                            hintStyle: TextStyle(
                                color: Colors.grey[400], fontSize: 15.sp),
                            filled: true,
                            fillColor: const Color(0xFFF8F9FC),
                            border: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide.none,
                            ),
                            enabledBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: BorderSide(
                                  color: Colors.grey[200]!, width: 1),
                            ),
                            focusedBorder: OutlineInputBorder(
                              borderRadius: BorderRadius.circular(12.r),
                              borderSide: const BorderSide(
                                  color: Color(0xFFFF6B35), width: 1.5),
                            ),
                            contentPadding: EdgeInsets.symmetric(
                                horizontal: 16.w, vertical: 14.h),
                            prefixIcon: Icon(Icons.badge_outlined,
                                color: Colors.grey[400], size: 20.sp),
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                        SizedBox(height: 20.h),

                        // 大厅桌型快捷选项
                        Row(
                          children: [
                            Icon(Icons.table_restaurant,
                                size: 14.sp, color: Colors.grey[500]),
                            SizedBox(width: 6.w),
                            Text(
                              '大厅桌型',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 10.w,
                          runSpacing: 10.h,
                          children: ['A区', 'B区', 'C区', 'D区'].map((name) {
                            final isSelected = _nameController.text == name;
                            return GestureDetector(
                              onTap: () =>
                                  setState(() => _nameController.text = name),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: EdgeInsets.symmetric(
                                    horizontal: 20.w, vertical: 10.h),
                                decoration: BoxDecoration(
                                  gradient: isSelected
                                      ? const LinearGradient(
                                          colors: [
                                            Color(0xFFFF6B35),
                                            Color(0xFFFF8F5A)
                                          ],
                                        )
                                      : null,
                                  color: isSelected
                                      ? null
                                      : const Color(0xFFF5F6FA),
                                  borderRadius: BorderRadius.circular(25.r),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.transparent
                                        : Colors.grey[300]!,
                                    width: 1,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color: const Color(0xFFFF6B35)
                                                .withOpacity(0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 3),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.grey[700],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                        SizedBox(height: 18.h),

                        // 其他区域快捷选项
                        Row(
                          children: [
                            Icon(Icons.meeting_room_outlined,
                                size: 14.sp, color: Colors.grey[500]),
                            SizedBox(width: 6.w),
                            Text(
                              '其他区域',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                        SizedBox(height: 10.h),
                        Wrap(
                          spacing: 10.w,
                          runSpacing: 10.h,
                          children: ['包间', '露台', '庭院', '雅座'].map((name) {
                            final isSelected = _nameController.text == name;
                            return GestureDetector(
                              onTap: () =>
                                  setState(() => _nameController.text = name),
                              child: AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                padding: EdgeInsets.symmetric(
                                    horizontal: 20.w, vertical: 10.h),
                                decoration: BoxDecoration(
                                  gradient: isSelected
                                      ? const LinearGradient(
                                          colors: [
                                            Color(0xFFFF6B35),
                                            Color(0xFFFF8F5A)
                                          ],
                                        )
                                      : null,
                                  color: isSelected
                                      ? null
                                      : const Color(0xFFF5F6FA),
                                  borderRadius: BorderRadius.circular(25.r),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.transparent
                                        : Colors.grey[300]!,
                                    width: 1,
                                  ),
                                  boxShadow: isSelected
                                      ? [
                                          BoxShadow(
                                            color: const Color(0xFFFF6B35)
                                                .withOpacity(0.3),
                                            blurRadius: 8,
                                            offset: const Offset(0, 3),
                                          ),
                                        ]
                                      : null,
                                ),
                                child: Text(
                                  name,
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.w500,
                                    color: isSelected
                                        ? Colors.white
                                        : Colors.grey[700],
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 16.h),

            // 容纳人数卡片 - 优化样式
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题区域
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFF4CAF50).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            Icons.groups,
                            size: 20.sp,
                            color: const Color(0xFF4CAF50),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          '容纳人数',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const Spacer(),
                        if (_maxCapacity < _minCapacity)
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 10.w, vertical: 5.h),
                            decoration: BoxDecoration(
                              color: Colors.red[50],
                              borderRadius: BorderRadius.circular(20.r),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.warning_amber_rounded,
                                    size: 14.sp, color: Colors.red),
                                SizedBox(width: 4.w),
                                Text('请检查人数范围',
                                    style: TextStyle(
                                        fontSize: 12.sp, color: Colors.red)),
                              ],
                            ),
                          )
                        else
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 14.w, vertical: 6.h),
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFFFF6B35), Color(0xFFFF8F5A)],
                              ),
                              borderRadius: BorderRadius.circular(20.r),
                              boxShadow: [
                                BoxShadow(
                                  color:
                                      const Color(0xFFFF6B35).withOpacity(0.3),
                                  blurRadius: 6,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Text(
                              '$_minCapacity-$_maxCapacity人',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.grey[100]),
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F9FC),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: SizedBox(
                        height: 160.h,
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                children: [
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 16.w, vertical: 6.h),
                                    decoration: BoxDecoration(
                                      color: Colors.blue[50],
                                      borderRadius: BorderRadius.circular(16.r),
                                    ),
                                    child: Text(
                                      '最少',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        color: Colors.blue[700],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 8.h),
                                  Expanded(
                                    child: CupertinoPicker(
                                      scrollController: _minController,
                                      itemExtent: 44.h,
                                      selectionOverlay: Container(
                                        decoration: BoxDecoration(
                                          border: Border.symmetric(
                                            horizontal: BorderSide(
                                                color: Colors.blue[200]!,
                                                width: 1),
                                          ),
                                        ),
                                      ),
                                      onSelectedItemChanged: (i) =>
                                          setState(() => _minCapacity = i + 1),
                                      children: List.generate(
                                        20,
                                        (i) => Center(
                                          child: Text(
                                            '${i + 1}人',
                                            style: TextStyle(
                                              fontSize: 18.sp,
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
                            ),
                            Container(
                              padding: EdgeInsets.symmetric(horizontal: 20.w),
                              child: Column(
                                mainAxisAlignment: MainAxisAlignment.center,
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(10.w),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[200],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Text(
                                      '至',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.grey[600],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Expanded(
                              child: Column(
                                children: [
                                  Container(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 16.w, vertical: 6.h),
                                    decoration: BoxDecoration(
                                      color: Colors.green[50],
                                      borderRadius: BorderRadius.circular(16.r),
                                    ),
                                    child: Text(
                                      '最多',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        color: Colors.green[700],
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  SizedBox(height: 8.h),
                                  Expanded(
                                    child: CupertinoPicker(
                                      scrollController: _maxController,
                                      itemExtent: 44.h,
                                      selectionOverlay: Container(
                                        decoration: BoxDecoration(
                                          border: Border.symmetric(
                                            horizontal: BorderSide(
                                                color: Colors.green[200]!,
                                                width: 1),
                                          ),
                                        ),
                                      ),
                                      onSelectedItemChanged: (i) =>
                                          setState(() => _maxCapacity = i + 1),
                                      children: List.generate(
                                        20,
                                        (i) => Center(
                                          child: Text(
                                            '${i + 1}人',
                                            style: TextStyle(
                                              fontSize: 18.sp,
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
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 16.h),

            // 座位数量卡片 - 优化样式
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题区域
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFF9C27B0).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            _isPrivateRoom
                                ? Icons.meeting_room
                                : Icons.event_seat,
                            size: 20.sp,
                            color: const Color(0xFF9C27B0),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          '座位数量',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 14.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF6B35), Color(0xFFFF8F5A)],
                            ),
                            borderRadius: BorderRadius.circular(20.r),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF6B35).withOpacity(0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Text(
                            '$_count${_isPrivateRoom ? '间' : '桌'}',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.white,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.grey[100]),
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Container(
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFFF8F9FC),
                        borderRadius: BorderRadius.circular(16.r),
                        border: Border.all(color: Colors.grey[200]!),
                      ),
                      child: SizedBox(
                        height: 130.h,
                        child: CupertinoPicker(
                          scrollController: _countController,
                          itemExtent: 48.h,
                          selectionOverlay: Container(
                            decoration: BoxDecoration(
                              border: Border.symmetric(
                                horizontal: BorderSide(
                                    color: const Color(0xFFFF6B35)
                                        .withOpacity(0.3),
                                    width: 1.5),
                              ),
                            ),
                          ),
                          onSelectedItemChanged: (i) =>
                              setState(() => _count = i + 1),
                          children: List.generate(
                            50,
                            (i) => Center(
                              child: Text(
                                '${i + 1}',
                                style: TextStyle(
                                  fontSize: 24.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.black87,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 16.h),

            // 桌号管理卡片 - 优化样式
            Container(
              margin: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.04),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 标题区域
                  Padding(
                    padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(8.w),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(10.r),
                          ),
                          child: Icon(
                            _isPrivateRoom
                                ? Icons.meeting_room
                                : Icons.table_restaurant,
                            size: 20.sp,
                            color: const Color(0xFFFF6B35),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Text(
                          _isPrivateRoom ? '房间名称' : '桌号管理',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                        const Spacer(),
                        Container(
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFFF6B35), Color(0xFFFF8F5A)],
                            ),
                            borderRadius: BorderRadius.circular(20.r),
                            boxShadow: [
                              BoxShadow(
                                color: const Color(0xFFFF6B35).withOpacity(0.3),
                                blurRadius: 6,
                                offset: const Offset(0, 2),
                              ),
                            ],
                          ),
                          child: Material(
                            color: Colors.transparent,
                            child: InkWell(
                              onTap: _generateTables,
                              borderRadius: BorderRadius.circular(20.r),
                              child: Padding(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 14.w, vertical: 8.h),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    Icon(
                                      _isPrivateRoom
                                          ? Icons.add
                                          : Icons.auto_fix_high,
                                      size: 16.sp,
                                      color: Colors.white,
                                    ),
                                    SizedBox(width: 6.w),
                                    Text(
                                      _isPrivateRoom ? '添加房间' : '自动生成',
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        color: Colors.white,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  Divider(height: 1, color: Colors.grey[100]),
                  Padding(
                    padding: EdgeInsets.all(16.w),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 12.w, vertical: 8.h),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Row(
                            children: [
                              Icon(Icons.info_outline,
                                  size: 14.sp, color: Colors.grey[500]),
                              SizedBox(width: 6.w),
                              Expanded(
                                child: Text(
                                  _isPrivateRoom
                                      ? '请为每个房间设置名称，点击可编辑'
                                      : '点击桌号可编辑名称，长按可切换启用/停用状态',
                                  style: TextStyle(
                                      fontSize: 12.sp, color: Colors.grey[600]),
                                ),
                              ),
                            ],
                          ),
                        ),
                        SizedBox(height: 16.h),
                        if (_tables.isEmpty)
                          Container(
                            padding: EdgeInsets.all(32.w),
                            decoration: BoxDecoration(
                              color: const Color(0xFFF8F9FC),
                              borderRadius: BorderRadius.circular(16.r),
                              border: Border.all(
                                  color: Colors.grey[200]!,
                                  style: BorderStyle.solid),
                            ),
                            child: Center(
                              child: Column(
                                children: [
                                  Container(
                                    padding: EdgeInsets.all(16.w),
                                    decoration: BoxDecoration(
                                      color: Colors.grey[100],
                                      shape: BoxShape.circle,
                                    ),
                                    child: Icon(
                                      _isPrivateRoom
                                          ? Icons.meeting_room
                                          : Icons.table_restaurant,
                                      size: 36.sp,
                                      color: Colors.grey[400],
                                    ),
                                  ),
                                  SizedBox(height: 12.h),
                                  Text(
                                    _isPrivateRoom ? '暂无房间' : '暂无桌号',
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      color: Colors.grey[600],
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                  SizedBox(height: 4.h),
                                  Text(
                                    _isPrivateRoom
                                        ? '点击上方"添加房间"按钮创建'
                                        : '点击上方"自动生成"按钮快速创建',
                                    style: TextStyle(
                                        fontSize: 12.sp,
                                        color: Colors.grey[400]),
                                  ),
                                ],
                              ),
                            ),
                          )
                        else
                          Wrap(
                            spacing: 10.w,
                            runSpacing: 10.h,
                            children: _tables.asMap().entries.map((entry) {
                              final index = entry.key;
                              final table = entry.value;
                              return GestureDetector(
                                onTap: () => _editTableName(index),
                                onLongPress: () => _toggleTableAvailable(index),
                                child: AnimatedContainer(
                                  duration: const Duration(milliseconds: 200),
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 14.w, vertical: 10.h),
                                  decoration: BoxDecoration(
                                    gradient: table.isAvailable
                                        ? LinearGradient(
                                            colors: [
                                              const Color(0xFFFF6B35)
                                                  .withOpacity(0.1),
                                              const Color(0xFFFF8F5A)
                                                  .withOpacity(0.1),
                                            ],
                                          )
                                        : null,
                                    color: table.isAvailable
                                        ? null
                                        : Colors.grey[100],
                                    borderRadius: BorderRadius.circular(25.r),
                                    border: Border.all(
                                      color: table.isAvailable
                                          ? const Color(0xFFFF6B35)
                                              .withOpacity(0.4)
                                          : Colors.grey[300]!,
                                      width: 1.5,
                                    ),
                                    boxShadow: table.isAvailable
                                        ? [
                                            BoxShadow(
                                              color: const Color(0xFFFF6B35)
                                                  .withOpacity(0.1),
                                              blurRadius: 4,
                                              offset: const Offset(0, 2),
                                            ),
                                          ]
                                        : null,
                                  ),
                                  child: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Text(
                                        table.name,
                                        style: TextStyle(
                                          fontSize: 13.sp,
                                          color: table.isAvailable
                                              ? const Color(0xFFFF6B35)
                                              : Colors.grey[500],
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      SizedBox(width: 6.w),
                                      Icon(
                                        Icons.edit_outlined,
                                        size: 14.sp,
                                        color: table.isAvailable
                                            ? const Color(0xFFFF6B35)
                                                .withOpacity(0.7)
                                            : Colors.grey[400],
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            }).toList(),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 32.h),
          ],
        ),
      ),
    );
  }
}

// ==================== 服务选项编辑页面 ====================
class ServiceOptionEditPage extends StatefulWidget {
  final ServiceOption? initialOption;

  const ServiceOptionEditPage({super.key, this.initialOption});

  @override
  State<ServiceOptionEditPage> createState() => _ServiceOptionEditPageState();
}

class _ServiceOptionEditPageState extends State<ServiceOptionEditPage> {
  final _nameController = TextEditingController();
  final _descController = TextEditingController();

  @override
  void initState() {
    super.initState();
    if (widget.initialOption != null) {
      _nameController.text = widget.initialOption!.name;
      _descController.text = widget.initialOption!.description;
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    super.dispose();
  }

  bool get _canConfirm => _nameController.text.isNotEmpty;

  void _handleConfirm() {
    if (!_canConfirm) return;
    final option = ServiceOption(
      name: _nameController.text.trim(),
      description: _descController.text.trim(),
    );
    Navigator.pop(context, option);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(widget.initialOption != null ? '编辑服务选项' : '添加服务选项'),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _canConfirm ? _handleConfirm : null,
            child: Text(
              '保存',
              style: TextStyle(
                color: _canConfirm ? const Color(0xFFFF6B35) : Colors.grey[400],
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
      body: SingleChildScrollView(
        child: Column(
          children: [
            // 服务名称
            Container(
              color: Colors.white,
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('服务名称',
                      style: TextStyle(
                          fontSize: 15.sp, fontWeight: FontWeight.w600)),
                  SizedBox(height: 12.h),
                  TextField(
                    controller: _nameController,
                    decoration: InputDecoration(
                      hintText: '例如：生日、约会、纪念日',
                      filled: true,
                      fillColor: Colors.grey[100],
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r),
                          borderSide: BorderSide.none),
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.w, vertical: 14.h),
                    ),
                    onChanged: (_) => setState(() {}),
                  ),
                  SizedBox(height: 12.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 8.h,
                    children:
                        ['无需赠礼', '生日', '约会', '纪念日', '商宴', '家庭聚餐'].map((name) {
                      final isSelected = _nameController.text == name;
                      return GestureDetector(
                        onTap: () =>
                            setState(() => _nameController.text = name),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 16.w, vertical: 8.h),
                          decoration: BoxDecoration(
                            color: isSelected
                                ? const Color(0xFFFF6B35).withOpacity(0.1)
                                : Colors.grey[100],
                            borderRadius: BorderRadius.circular(20.r),
                            border: Border.all(
                              color: isSelected
                                  ? const Color(0xFFFF6B35)
                                  : Colors.transparent,
                            ),
                          ),
                          child: Text(name,
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: isSelected
                                    ? const Color(0xFFFF6B35)
                                    : Colors.grey[600],
                              )),
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

            SizedBox(height: 12.h),

            // 服务描述
            Container(
              color: Colors.white,
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('服务描述',
                      style: TextStyle(
                          fontSize: 15.sp, fontWeight: FontWeight.w600)),
                  SizedBox(height: 12.h),
                  TextField(
                    controller: _descController,
                    maxLines: 5,
                    decoration: InputDecoration(
                      hintText: '描述该服务包含的内容...',
                      filled: true,
                      fillColor: Colors.grey[100],
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8.r),
                          borderSide: BorderSide.none),
                      contentPadding: EdgeInsets.symmetric(
                          horizontal: 12.w, vertical: 14.h),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 24.h),
          ],
        ),
      ),
    );
  }
}

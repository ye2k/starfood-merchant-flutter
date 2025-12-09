import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import '../../services/api_service.dart';
import 'booking_config_page.dart';

/// 商家预约配置展示页面（只读模式）
/// 用于展示已配置的预约信息，提供编辑入口
class BookingConfigDisplayPage extends StatefulWidget {
  final int restaurantId;

  const BookingConfigDisplayPage({
    super.key,
    required this.restaurantId,
  });

  @override
  State<BookingConfigDisplayPage> createState() =>
      _BookingConfigDisplayPageState();
}

class _BookingConfigDisplayPageState extends State<BookingConfigDisplayPage> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  Map<String, dynamic>? _configData;

  // 解析后的配置数据
  List<Map<String, dynamic>> _timeSlotGroups = [];
  List<Map<String, dynamic>> _seatAreas = [];
  List<Map<String, dynamic>> _serviceOptions = [];
  List<String> _partySizes = [];

  @override
  void initState() {
    super.initState();
    _loadBookingConfig();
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
          _configData = {
            'is_active': config['is_active'] ?? false,
            'max_advance_days': config['max_advance_days'] ?? 7,
            'deposit_rate': (config['deposit_rate'] ?? 0.10).toDouble(),
          };

          // 解析时段组
          _timeSlotGroups = _parseTimeSlotGroups(config['available_times']);

          // 解析座位区域
          _seatAreas = _parseSeatAreas(config['seats']);

          // 解析服务选项
          _serviceOptions = _parseServiceOptions(config['services']);

          // 解析人数选项
          _partySizes = List<String>.from(
              config['party_sizes'] ?? ['2位', '3位', '4位', '5位', '6位']);

          _isLoading = false;
        });
      } else {
        throw Exception(data['message'] ?? '获取配置失败');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
        _configData = null;
      });
      print('加载预约配置失败: $e');
    }
  }

  /// 解析时段组
  List<Map<String, dynamic>> _parseTimeSlotGroups(dynamic availableTimes) {
    if (availableTimes == null) return [];

    try {
      if (availableTimes is List && availableTimes.isNotEmpty) {
        if (availableTimes.first is Map) {
          return availableTimes
              .map((group) {
                return {
                  'days':
                      List<int>.from(group['days'] ?? [1, 2, 3, 4, 5, 6, 7]),
                  'time_ranges': (group['time_ranges'] as List?)?.map((r) {
                        return {
                          'start': r['start'] ?? '09:00',
                          'end': r['end'] ?? '22:00'
                        };
                      }).toList() ??
                      [],
                  'interval': group['interval'] ?? 30,
                  'is_enabled': group['is_enabled'] ?? true,
                };
              })
              .toList()
              .cast<Map<String, dynamic>>();
        }
      }
    } catch (e) {
      print('解析时段组失败: $e');
    }
    return [];
  }

  /// 解析座位区域
  List<Map<String, dynamic>> _parseSeatAreas(dynamic seats) {
    if (seats == null) return [];

    try {
      if (seats is List) {
        return seats
            .map((s) {
              // 解析桌号列表
              List<Map<String, dynamic>> tables = [];
              if (s['tables'] != null && s['tables'] is List) {
                tables = (s['tables'] as List)
                    .map((t) {
                      return {
                        'id': t['id'] ?? '',
                        'name': t['name'] ?? '',
                        'is_available': t['is_available'] ?? true,
                      };
                    })
                    .toList()
                    .cast<Map<String, dynamic>>();
              }

              return {
                'name': s['name'] ?? '',
                'min_capacity': s['min_capacity'] ?? 2,
                'max_capacity': s['max_capacity'] ?? 8,
                'count': s['count'] ?? 1,
                'tables': tables,
              };
            })
            .toList()
            .cast<Map<String, dynamic>>();
      }
    } catch (e) {
      print('解析座位区域失败: $e');
    }
    return [];
  }

  /// 解析服务选项
  List<Map<String, dynamic>> _parseServiceOptions(dynamic services) {
    if (services == null) return [];

    try {
      if (services is List) {
        return services
            .map((s) {
              return {
                'name': s['name'] ?? '',
                'description': s['description'] ?? '',
              };
            })
            .toList()
            .cast<Map<String, dynamic>>();
      }
    } catch (e) {
      print('解析服务选项失败: $e');
    }
    return [];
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

  /// 格式化时间范围
  String _formatTimeRanges(List<dynamic> timeRanges) {
    if (timeRanges.isEmpty) return '未设置';
    return timeRanges.map((r) => '${r['start']}-${r['end']}').join('，');
  }

  /// 进入编辑页面
  void _goToEditPage() async {
    final result = await Get.to(() => BookingConfigPage(
          restaurantId: widget.restaurantId,
        ));

    // 从编辑页返回后刷新数据
    if (result == true) {
      _loadBookingConfig();
    }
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
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF6B35)))
          : _configData == null
              ? _buildEmptyState()
              : _buildConfigDisplay(),
      bottomNavigationBar: _configData != null ? _buildBottomButton() : null,
    );
  }

  /// 构建空状态（无配置）
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.event_busy,
            size: 80.sp,
            color: Colors.grey[300],
          ),
          SizedBox(height: 16.h),
          Text(
            '您尚未开启预约功能',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.w600,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '配置预约功能后，顾客可在线预订座位',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[500],
            ),
          ),
          SizedBox(height: 32.h),
          ElevatedButton.icon(
            onPressed: _goToEditPage,
            icon: const Icon(Icons.add),
            label: const Text('立即配置'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              foregroundColor: Colors.white,
              padding: EdgeInsets.symmetric(horizontal: 32.w, vertical: 14.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(25.r),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建配置信息展示
  Widget _buildConfigDisplay() {
    return RefreshIndicator(
      onRefresh: _loadBookingConfig,
      color: const Color(0xFFFF6B35),
      child: ListView(
        padding: EdgeInsets.all(16.w),
        children: [
          // 状态概览卡片
          _buildStatusCard(),
          SizedBox(height: 12.h),

          // 基础配置卡片
          _buildBasicConfigCard(),
          SizedBox(height: 12.h),

          // 时间配置卡片
          _buildTimeConfigCard(),
          SizedBox(height: 12.h),

          // 人数配置卡片
          _buildPartySizeCard(),
          SizedBox(height: 12.h),

          // 座位配置卡片
          if (_seatAreas.isNotEmpty) ...[
            _buildSeatsCard(),
            SizedBox(height: 12.h),
          ],

          // 服务配置卡片
          if (_serviceOptions.isNotEmpty) ...[
            _buildServicesCard(),
            SizedBox(height: 12.h),
          ],

          SizedBox(height: 60.h), // 底部按钮空间
        ],
      ),
    );
  }

  /// 构建状态概览卡片
  Widget _buildStatusCard() {
    final isActive = _configData!['is_active'] ?? false;

    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: isActive
              ? [const Color(0xFFFF6B35), const Color(0xFFFF8F5E)]
              : [Colors.grey[400]!, Colors.grey[500]!],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: (isActive ? const Color(0xFFFF6B35) : Colors.grey)
                .withOpacity(0.3),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Icon(
              isActive ? Icons.event_available : Icons.event_busy,
              color: Colors.white,
              size: 28.sp,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  isActive ? '预约功能已开启' : '预约功能已关闭',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  isActive ? '顾客可在线预订座位' : '顾客无法在线预约',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.white.withOpacity(0.9),
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.2),
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Text(
              isActive ? '运行中' : '已停用',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.white,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建基础配置卡片
  Widget _buildBasicConfigCard() {
    return _buildDisplayCard(
      title: '基础配置',
      icon: Icons.settings,
      children: [
        _buildDisplayItem(
          icon: Icons.calendar_today,
          label: '最多提前预订',
          value: '${_configData!['max_advance_days']} 天',
        ),
        Divider(height: 20.h, color: Colors.grey[200]),
        _buildDisplayItem(
          icon: Icons.payments,
          label: '定金比例',
          value:
              '${((_configData!['deposit_rate'] as double) * 100).toStringAsFixed(0)}%',
        ),
      ],
    );
  }

  /// 构建时间配置卡片
  Widget _buildTimeConfigCard() {
    return _buildDisplayCard(
      title: '可预订时间段',
      icon: Icons.access_time,
      children: _timeSlotGroups.isEmpty
          ? [
              Padding(
                padding: EdgeInsets.all(16.w),
                child: Text(
                  '暂未配置时间段',
                  style: TextStyle(fontSize: 14.sp, color: Colors.grey),
                ),
              ),
            ]
          : _timeSlotGroups.map((group) {
              final days = List<int>.from(group['days']);
              final timeRanges = group['time_ranges'] as List;
              final interval = group['interval'];
              final isEnabled = group['is_enabled'] ?? true;

              return Container(
                margin: EdgeInsets.only(bottom: 10.h),
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  color: isEnabled ? Colors.grey[50] : Colors.grey[100],
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(
                    color: isEnabled
                        ? const Color(0xFFFF6B35).withOpacity(0.2)
                        : Colors.grey[300]!,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 8.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Text(
                            _formatDays(days),
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: const Color(0xFFFF6B35),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        const Spacer(),
                        if (!isEnabled)
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 6.w, vertical: 2.h),
                            decoration: BoxDecoration(
                              color: Colors.grey[300],
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Text(
                              '已停用',
                              style: TextStyle(
                                  fontSize: 11.sp, color: Colors.grey[600]),
                            ),
                          ),
                      ],
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Icon(Icons.access_time,
                            size: 14.sp, color: Colors.grey[600]),
                        SizedBox(width: 4.w),
                        Expanded(
                          child: Text(
                            _formatTimeRanges(timeRanges),
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: Colors.blue.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Text(
                            '间隔$interval分钟',
                            style:
                                TextStyle(fontSize: 11.sp, color: Colors.blue),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              );
            }).toList(),
    );
  }

  /// 构建人数配置卡片
  Widget _buildPartySizeCard() {
    // 解析人数范围
    int? minSize;
    int? maxSize;
    if (_partySizes.isNotEmpty) {
      final numbers = _partySizes
          .map((s) => int.tryParse(s.replaceAll('位', '')) ?? 0)
          .where((n) => n > 0)
          .toList();
      if (numbers.isNotEmpty) {
        numbers.sort();
        minSize = numbers.first;
        maxSize = numbers.last;
      }
    }

    return _buildDisplayCard(
      title: '招待人数',
      icon: Icons.people,
      children: [
        if (minSize != null && maxSize != null)
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(12.r),
            ),
            child: Row(
              children: [
                // 最小人数
                _buildSizeTag(minSize, const Color(0xFF5B8DEF)),
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.w),
                  child: Text(
                    '至',
                    style: TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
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
                    '共${_partySizes.length}个',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFFFF6B35),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          )
        else
          Center(
            child: Text(
              '暂未配置招待人数',
              style: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
            ),
          ),
      ],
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

  /// 构建座位配置卡片
  Widget _buildSeatsCard() {
    return _buildDisplayCard(
      title: '座位区域',
      icon: Icons.event_seat,
      children: _seatAreas.map((area) {
        final name = area['name'];
        final minCapacity = area['min_capacity'];
        final maxCapacity = area['max_capacity'];
        final count = area['count'];
        final tables = area['tables'] as List<Map<String, dynamic>>? ?? [];

        return Container(
          margin: EdgeInsets.only(bottom: 10.h),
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
                      name.toString().contains('包间')
                          ? Icons.meeting_room
                          : Icons.chair,
                      color: const Color(0xFFFF6B35),
                      size: 22.sp,
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          name,
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        SizedBox(height: 2.h),
                        Text(
                          '容纳 $minCapacity-$maxCapacity 人 · 共 $count ${name.toString().contains('包间') ? '间' : '桌'}',
                          style: TextStyle(
                              fontSize: 12.sp, color: Colors.grey[600]),
                        ),
                      ],
                    ),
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
                    name.toString().contains('包间') ? '房间：' : '桌号：',
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                  ),
                ],
              ),
              SizedBox(height: 8.h),
              if (tables.isEmpty)
                Container(
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  child: Center(
                    child: Text(
                      '暂无${name.toString().contains('包间') ? '房间' : '桌号'}信息',
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[400]),
                    ),
                  ),
                )
              else
                Wrap(
                  spacing: 6.w,
                  runSpacing: 6.h,
                  children: tables.map((table) {
                    final isAvailable = table['is_available'] ?? true;
                    return Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10.w, vertical: 5.h),
                      decoration: BoxDecoration(
                        color: isAvailable
                            ? const Color(0xFFFF6B35).withOpacity(0.1)
                            : Colors.grey[200],
                        borderRadius: BorderRadius.circular(15.r),
                        border: Border.all(
                          color: isAvailable
                              ? const Color(0xFFFF6B35).withOpacity(0.3)
                              : Colors.grey[300]!,
                        ),
                      ),
                      child: Text(
                        table['name'] ?? '',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: isAvailable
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
      }).toList(),
    );
  }

  /// 构建服务配置卡片
  Widget _buildServicesCard() {
    return _buildDisplayCard(
      title: '服务选项',
      icon: Icons.room_service,
      children: _serviceOptions.map((service) {
        return Container(
          margin: EdgeInsets.only(bottom: 10.h),
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: Colors.grey[50],
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(color: Colors.grey[200]!),
          ),
          child: Row(
            children: [
              Icon(Icons.check_circle,
                  color: const Color(0xFFFF6B35), size: 20.sp),
              SizedBox(width: 10.w),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      service['name'],
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (service['description']?.isNotEmpty ?? false)
                      Text(
                        service['description'],
                        style:
                            TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                      ),
                  ],
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }

  /// 通用展示卡片
  Widget _buildDisplayCard({
    required String title,
    required IconData icon,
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
                Icon(icon, size: 20.sp, color: const Color(0xFFFF6B35)),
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
      children: [
        Container(
          width: 36.w,
          height: 36.w,
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(icon, size: 18.sp, color: const Color(0xFFFF6B35)),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[600],
            ),
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 15.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }

  /// 构建底部编辑按钮
  Widget _buildBottomButton() {
    return Container(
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
        child: ElevatedButton.icon(
          onPressed: _goToEditPage,
          icon: const Icon(Icons.edit),
          label: const Text('编辑配置'),
          style: ElevatedButton.styleFrom(
            backgroundColor: const Color(0xFFFF6B35),
            foregroundColor: Colors.white,
            minimumSize: Size(double.infinity, 48.h),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12.r),
            ),
          ),
        ),
      ),
    );
  }
}

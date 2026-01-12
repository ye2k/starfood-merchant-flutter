import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/auth_service.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../../routes/app_routes.dart';
import './account_info_page.dart';
import './about_us_page.dart';
import './notification_settings_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AuthService _authService = AuthService();
  final ApiService _apiService = ApiService();

  // 营业状态：open-营业中, closed-打烊了, booking_only-仅接受预订, manually_stopped-商家手动停业
  String _businessStatus = 'booking_only';

  // 后端营业状态
  String _backendStatus = 'operating';

  // 今日营业时间
  List<Map<String, String>> _todayHours = [];

  /// 获取营业状态显示文本
  String get _businessStatusText {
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
        return '未知';
    }
  }

  /// 获取营业状态颜色
  Color get _businessStatusColor {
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

  @override
  void initState() {
    super.initState();
    // TODO: 从API获取当前营业状态
    _loadBusinessStatus();
  }

  /// 加载营业状态
  Future<void> _loadBusinessStatus() async {
    try {
      // 并行加载营业时间和后端状态
      final results = await Future.wait([
        _apiService.get(ApiConfig.businessHours),
        _apiService.get(ApiConfig.businessStatus),
      ]);

      final hoursResponse = results[0].data;
      final statusResponse = results[1].data;

      // 处理营业时间
      if (hoursResponse is Map &&
          hoursResponse['code'] == 200 &&
          hoursResponse['data'] != null) {
        final data = hoursResponse['data'];
        final businessHours = data['businessHours'] as Map?;

        if (businessHours != null) {
          _todayHours = _calculateTodayHours(businessHours);
        }
      }

      // 处理后端营业状态
      if (statusResponse is Map &&
          statusResponse['success'] == true &&
          statusResponse['data'] != null) {
        _backendStatus = statusResponse['data']['status'] ?? 'operating';
      }

      // 根据后端状态和营业时间判断显示状态
      setState(() {
        if (_backendStatus == 'manually_stopped') {
          _businessStatus = 'manually_stopped';
        } else {
          _businessStatus = _calculateBusinessStatus();
        }
      });
    } catch (e) {
      print('加载营业状态失败：$e');
      // 失败时保持默认状态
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

  void _handleLogout() {
    showDialog(
      context: context,
      barrierDismissible: true,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20),
        ),
        elevation: 10,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(20),
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                Colors.white,
                Colors.grey.shade50,
              ],
            ),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.logout_rounded,
                  size: 48,
                  color: Colors.red.shade400,
                ),
              ),
              const SizedBox(height: 20),

              // 标题
              const Text(
                '确认退出',
                style: TextStyle(
                  fontSize: 22,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFF2D3748),
                ),
              ),
              const SizedBox(height: 12),

              // 内容
              Text(
                '确定要退出登录吗？',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 15,
                  color: Colors.grey.shade600,
                  height: 1.5,
                ),
              ),
              const SizedBox(height: 28),

              // 按钮组
              Row(
                children: [
                  // 取消按钮
                  Expanded(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: Colors.grey.shade300,
                          width: 1.5,
                        ),
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () => Navigator.pop(context),
                          child: Center(
                            child: Text(
                              '取消',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey.shade700,
                              ),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(width: 12),

                  // 确定按钮
                  Expanded(
                    child: Container(
                      height: 48,
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(12),
                        gradient: LinearGradient(
                          colors: [
                            Colors.red.shade400,
                            Colors.red.shade600,
                          ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.red.shade200,
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          borderRadius: BorderRadius.circular(12),
                          onTap: () async {
                            Navigator.pop(context);
                            await _authService.logout();
                            Fluttertoast.showToast(msg: '已退出登录');
                            Get.offAllNamed(AppRoutes.login);
                          },
                          child: const Center(
                            child: Text(
                              '确定',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            ),
                          ),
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
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('设置'),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.person),
            title: const Text('账号信息'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Get.to(() => const AccountInfoPage());
            },
          ),
          ListTile(
            leading: const Icon(Icons.access_time),
            title: const Text('营业时间'),
            subtitle: Text(
              _businessStatusText,
              style: TextStyle(
                color: _businessStatusColor,
                fontSize: 12,
                fontWeight: FontWeight.w500,
              ),
            ),
            trailing: const Icon(Icons.chevron_right),
            onTap: () async {
              // 跳转到营业状态页面，返回时刷新状态
              await Get.toNamed(AppRoutes.businessStatus);
              _loadBusinessStatus();
            },
          ),
          ListTile(
            leading: const Icon(Icons.lock),
            title: const Text('修改密码'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: 修改密码页面
            },
          ),
          ListTile(
            leading: const Icon(Icons.settings),
            title: const Text('订单设置'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Get.toNamed(AppRoutes.orderSettings);
            },
          ),
          ListTile(
            leading: const Icon(Icons.notifications),
            title: const Text('消息通知'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Get.to(() => const NotificationSettingsPage());
            },
          ),
          ListTile(
            leading: const Icon(Icons.help),
            title: const Text('帮助与反馈'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: 帮助页面
            },
          ),
          ListTile(
            leading: const Icon(Icons.info),
            title: const Text('关于我们'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Get.to(() => const AboutUsPage());
            },
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              '退出登录',
              style: TextStyle(color: Colors.red),
            ),
            onTap: _handleLogout,
          ),
        ],
      ),
    );
  }
}

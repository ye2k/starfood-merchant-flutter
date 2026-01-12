import 'package:flutter/material.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../../utils/permission_helper.dart';

class AutoAcceptSettingsPage extends StatefulWidget {
  const AutoAcceptSettingsPage({super.key});

  @override
  State<AutoAcceptSettingsPage> createState() => _AutoAcceptSettingsPageState();
}

class _AutoAcceptSettingsPageState extends State<AutoAcceptSettingsPage> {
  final ApiService _apiService = ApiService();
  bool _autoAcceptEnabled = false;
  bool _isLoading = true;
  bool _isRiskExpanded = false;
  List<Map<String, String>> _todayHours = [];
  String _businessStatus = '';

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    await Future.wait([
      _loadAutoAcceptStatus(),
      _loadBusinessHours(),
    ]);
  }

  Future<void> _loadAutoAcceptStatus() async {
    try {
      final response = await _apiService.get(ApiConfig.autoAccept);

      if (response.data is Map &&
          response.data['code'] == 200 &&
          response.data['data'] != null) {
        setState(() {
          _autoAcceptEnabled =
              response.data['data']['auto_accept_enabled'] ?? false;
        });
      }
    } catch (e) {
      print('加载预约自动确认状态失败：$e');
    }
  }

  Future<void> _loadBusinessHours() async {
    try {
      final response = await _apiService.get(ApiConfig.businessHours);

      if (response.data is Map &&
          response.data['code'] == 200 &&
          response.data['data'] != null) {
        final data = response.data['data'];
        final businessHours = data['businessHours'] as Map?;

        if (businessHours != null) {
          setState(() {
            _todayHours = _calculateTodayHours(businessHours);
            _businessStatus = _calculateBusinessStatus();
          });
        }
      }
    } catch (e) {
      print('加载营业时间失败：$e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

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

  String _calculateBusinessStatus() {
    if (_todayHours.isEmpty) {
      return '今日休息';
    }

    final now = DateTime.now();
    final currentTime = now.hour * 60 + now.minute;

    for (final slot in _todayHours) {
      final startTime = _timeToMinutes(slot['start']!);
      final endTime = _timeToMinutes(slot['end']!);

      if (startTime <= endTime) {
        if (currentTime >= startTime && currentTime <= endTime) {
          return '营业中';
        }
      } else {
        if (currentTime >= startTime || currentTime <= endTime) {
          return '营业中';
        }
      }
    }

    return '休息中';
  }

  int _timeToMinutes(String timeStr) {
    final parts = timeStr.split(':');
    if (parts.length != 2) return 0;

    final hours = int.tryParse(parts[0]) ?? 0;
    final minutes = int.tryParse(parts[1]) ?? 0;

    return hours * 60 + minutes;
  }

  String _formatBusinessHours() {
    if (_todayHours.isEmpty) {
      return '今日休息';
    }

    if (_todayHours.length == 1 &&
        _todayHours[0]['start'] == '00:00' &&
        _todayHours[0]['end'] == '24:00') {
      return '24小时营业';
    }

    return _todayHours
        .map((slot) => '${slot['start']} - ${slot['end']}')
        .join('、');
  }

  Future<void> _toggleAutoAccept(bool value) async {
    // 检查权限
    if (!PermissionHelper.canEditOrderSettings()) {
      Fluttertoast.showToast(
        msg: '当前为员工账号，仅可查看',
        backgroundColor: Colors.orange,
        textColor: Colors.white,
      );
      return;
    }

    try {
      final response = await _apiService.post(
        ApiConfig.autoAccept,
        data: {'enabled': value},
      );

      if (response.data is Map && response.data['code'] == 200) {
        setState(() {
          _autoAcceptEnabled = value;
        });
        Fluttertoast.showToast(
          msg: value ? '已开启预约自动确认' : '已关闭预约自动确认',
          backgroundColor: value ? Colors.green : Colors.grey,
        );
      } else {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '操作失败',
          backgroundColor: Colors.red,
        );
      }
    } catch (e) {
      print('切换预约自动确认失败：$e');
      Fluttertoast.showToast(
        msg: '操作失败，请重试',
        backgroundColor: Colors.red,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        appBar: AppBar(
          title: const Text('预约自动确认设置'),
        ),
        body: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text('预约自动确认设置'),
      ),
      body: ListView(
        children: [
          // 员工权限提示
          if (!PermissionHelper.isAdmin) ...[
            Container(
              width: double.infinity,
              color: Colors.grey[50],
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Text(
                '当前为员工账号，仅可查看',
                style: TextStyle(
                  fontSize: 12,
                  color: Colors.grey[500],
                ),
                textAlign: TextAlign.center,
              ),
            ),
          ],

          // 1. 预约自动确认主开关
          _buildMainSwitch(),

          const Divider(height: 1),

          // 2. 生效时间规则（不可配置，只展示）
          _buildEffectiveTimeSection(),

          const Divider(height: 1),

          // 3. 支持的订单类型（展示型）
          _buildSupportedOrderTypes(),

          const Divider(height: 1),

          // 4. 非营业时间说明（强认知）
          _buildNonBusinessHoursNote(),

          const Divider(height: 1),

          // 5. 风险提示（可折叠）
          _buildRiskWarning(),
        ],
      ),
    );
  }

  // 1. 预约自动确认主开关
  Widget _buildMainSwitch() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              const Text(
                '预约自动确认',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w600,
                ),
              ),
              Row(
                children: [
                  Text(
                    _autoAcceptEnabled ? '开启' : '关闭',
                    style: TextStyle(
                      fontSize: 14,
                      color: _autoAcceptEnabled ? Colors.green : Colors.grey,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Switch(
                    value: _autoAcceptEnabled,
                    onChanged: PermissionHelper.canEditOrderSettings()
                        ? _toggleAutoAccept
                        : null,
                    activeColor: PermissionHelper.canEditOrderSettings()
                        ? Colors.green
                        : Colors.grey,
                    inactiveThumbColor: PermissionHelper.canEditOrderSettings()
                        ? null
                        : Colors.grey[400],
                    inactiveTrackColor: PermissionHelper.canEditOrderSettings()
                        ? null
                        : Colors.grey[300],
                  ),
                ],
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            '开启后，系统将在营业时间内自动确认订单，避免漏单',
            style: TextStyle(
              fontSize: 13,
              color: Colors.grey[600],
              height: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  // 2. 生效时间规则
  Widget _buildEffectiveTimeSection() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.schedule, size: 18, color: Colors.grey[600]),
              const SizedBox(width: 8),
              const Text(
                '生效时间',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.blue[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.blue[100]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(Icons.info_outline, size: 16, color: Colors.blue[700]),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '仅在营业时间内生效',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.blue[900],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ),
                  ],
                ),
                if (_todayHours.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(vertical: 6, horizontal: 10),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(6),
                    ),
                    child: Row(
                      children: [
                        Container(
                          width: 6,
                          height: 6,
                          decoration: BoxDecoration(
                            color: _businessStatus == '营业中'
                                ? Colors.green
                                : Colors.orange,
                            shape: BoxShape.circle,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          _businessStatus,
                          style: TextStyle(
                            fontSize: 12,
                            color: _businessStatus == '营业中'
                                ? Colors.green
                                : Colors.orange,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Text(
                            _formatBusinessHours(),
                            style: TextStyle(
                              fontSize: 12,
                              color: Colors.grey[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 3. 支持的订单类型
  Widget _buildSupportedOrderTypes() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.check_circle_outline,
                  size: 18, color: Colors.grey[600]),
              const SizedBox(width: 8),
              const Text(
                '支持订单类型',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          // _buildOrderTypeItem('立即就餐（营业时间）'),
          // const SizedBox(height: 8),
          _buildOrderTypeItem('预约（营业时间）'),
          const SizedBox(height: 8),
          _buildOrderTypeItem('预约（非营业时间提交，营业时间自动确认）'),
        ],
      ),
    );
  }

  Widget _buildOrderTypeItem(String text) {
    return Row(
      children: [
        const Icon(
          Icons.check_circle,
          size: 18,
          color: Colors.green,
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Text(
            text,
            style: const TextStyle(
              fontSize: 14,
              color: Color(0xFF333333),
            ),
          ),
        ),
      ],
    );
  }

  // 4. 非营业时间说明
  Widget _buildNonBusinessHoursNote() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.nightlight_round, size: 18, color: Colors.grey[600]),
              const SizedBox(width: 8),
              const Text(
                '非营业时间规则',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange[100]!),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '·',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.orange[900],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '非营业时间仅支持预约下单',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.orange[900],
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 4),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '·',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.orange[900],
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '预约单将在营业时间内自动处理',
                        style: TextStyle(
                          fontSize: 13,
                          color: Colors.orange[900],
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  // 5. 温馨提示
  Widget _buildRiskWarning() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.info_outline, size: 18, color: Colors.orange[700]),
              const SizedBox(width: 8),
              Text(
                '温馨提示',
                style: TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w600,
                  color: Colors.orange[700],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange[100]!),
            ),
            child: Text(
              '建议在开启预约自动确认前，确认营业时间、接待能力及桌位信息已正确设置，以保障订单正常履约。',
              style: TextStyle(
                fontSize: 13,
                color: Colors.orange[900],
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

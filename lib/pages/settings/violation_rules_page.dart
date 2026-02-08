import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:get/get.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import '../../widgets/skeleton_loader.dart';

class ViolationRulesPage extends StatefulWidget {
  final int restaurantId;
  final String restaurantName;

  const ViolationRulesPage({
    super.key,
    required this.restaurantId,
    required this.restaurantName,
  });

  @override
  State<ViolationRulesPage> createState() => _ViolationRulesPageState();
}

class _ViolationRulesPageState extends State<ViolationRulesPage> {
  final ApiService _apiService = ApiService();

  // 加载和保存状态
  bool _isLoading = true;
  bool _isSaving = false;

  // 档位顺延配置
  int _startPunishmentLevel = 2;

  // 第二档位配置
  String _tier2Action = 'ban';
  int _tier2Days = 7;

  // 第三档位配置
  String _tier3Action = 'ban';
  int _tier3Days = 30;

  // 选项数据
  Map<int, String> _startPunishmentOptions = {};
  Map<String, String> _tier2ActionOptions = {};
  Map<int, String> _tier2DaysOptions = {};
  Map<String, String> _tier3ActionOptions = {};
  Map<int, String> _tier3DaysOptions = {};

  // 平台规则说明
  Map<int, String> _platformRules = {};

  @override
  void initState() {
    super.initState();
    _loadViolationRules();
  }

  // 加载违约规则
  Future<void> _loadViolationRules() async {
    try {
      setState(() => _isLoading = true);

      final response = await _apiService.get(
        ApiConfig.violationRules,
        params: {
          'restaurant_id': widget.restaurantId,
        },
      );

      if (response.data['success'] == true) {
        final data = response.data['data'];
        setState(() {
          // 加载档位配置 - 安全类型转换
          _startPunishmentLevel =
              _parseIntSafely(data['start_punishment_level'], 2);
          _tier2Action = data['tier_2_action']?.toString() ?? 'ban';
          _tier2Days = _parseIntSafely(data['tier_2_days'], 7);
          _tier3Action = data['tier_3_action']?.toString() ?? 'ban';
          _tier3Days = _parseIntSafely(data['tier_3_days'], 30);

          // 加载选项数据 - 安全类型转换
          _startPunishmentOptions = _parseMapIntString(
              data['start_punishment_options'], {2: '第2次', 3: '第3次'});
          _tier2ActionOptions = _parseMapStringString(
              data['tier_2_action_options'], {'none': '不限制', 'ban': '限制预订'});
          _tier2DaysOptions = _parseMapIntString(
              data['tier_2_days_options'], {7: '7天', 15: '15天', 30: '30天'});
          _tier3ActionOptions = _parseMapStringString(
              data['tier_3_action_options'], {'ban': '限制预订'});
          _tier3DaysOptions = _parseMapIntString(
              data['tier_3_days_options'], {15: '15天', 30: '30天', 60: '60天'});

          // 加载平台规则说明
          _platformRules = _parseMapIntString(data['platform_rules'],
              {1: '提醒，不限制', 2: '限制预订该店 7 天', 3: '限制预订该店 30 天'});
        });
        print(
            '📋 [违约规则] 加载成功: startLevel=$_startPunishmentLevel, tier2=$_tier2Action($_tier2Days天), tier3=$_tier3Action($_tier3Days天)');
      } else {
        throw Exception(response.data['message'] ?? '加载违约规则失败');
      }
    } catch (e) {
      print('❌ [违约规则] 加载失败: $e');
      Fluttertoast.showToast(
        msg: '加载违约规则失败：$e',
        backgroundColor: Colors.red,
      );
    } finally {
      setState(() => _isLoading = false);
    }
  }

  // 保存违约规则
  Future<void> _saveViolationRules() async {
    try {
      setState(() => _isSaving = true);

      final response = await _apiService.post(
        ApiConfig.violationRules,
        data: {
          'restaurant_id': widget.restaurantId,
          'start_punishment_level': _startPunishmentLevel,
          'tier_2_action': _tier2Action,
          'tier_2_days': _tier2Days,
          'tier_3_action': _tier3Action,
          'tier_3_days': _tier3Days,
        },
      );

      if (response.data['success'] == true) {
        // 保存成功，规则已更新

        Fluttertoast.showToast(
          msg: response.data['message'] ?? '保存成功',
          backgroundColor: Colors.green,
        );
        print('✅ [违约规则] 保存成功');
      } else {
        throw Exception(response.data['message'] ?? '保存失败');
      }
    } catch (e) {
      print('❌ [违约规则] 保存失败: $e');
      Fluttertoast.showToast(
        msg: '保存失败：$e',
        backgroundColor: Colors.red,
      );
    } finally {
      setState(() => _isSaving = false);
    }
  }

  // 获取预览效果
  Future<Map<String, dynamic>?> _getPreview() async {
    try {
      final response = await _apiService.post(
        ApiConfig.violationRulesPreview,
        data: {
          'start_punishment_level': _startPunishmentLevel,
          'tier_2_action': _tier2Action,
          'tier_2_days': _tier2Days,
          'tier_3_action': _tier3Action,
          'tier_3_days': _tier3Days,
        },
      );

      if (response.data['success'] == true) {
        return response.data['data']['rule_preview'];
      }
    } catch (e) {
      print('❌ [规则预览] 获取失败: $e');
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FA),
      appBar: AppBar(
        title: Text(
          '预订限制规则',
          style: TextStyle(
            color: Colors.black87,
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
      ),
      body: _isLoading
          ? const Center(child: SkeletonLoader(height: 200))
          : SingleChildScrollView(
              child: Column(
                children: [
                  // 餐厅信息
                  _buildRestaurantInfo(),

                  SizedBox(height: 16.h),

                  // 规则配置
                  _buildRuleConfig(),

                  SizedBox(height: 16.h),

                  // 平台规则说明
                  _buildPlatformRules(),

                  SizedBox(height: 16.h),

                  // 规则预览
                  _buildRulePreview(),

                  SizedBox(height: 32.h),
                ],
              ),
            ),
      bottomNavigationBar: _buildSaveButton(),
    );
  }

  Widget _buildRestaurantInfo() {
    return Container(
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35).withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              Icons.store,
              color: const Color(0xFFFF6B35),
              size: 24.sp,
            ),
          ),
          SizedBox(width: 16.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  widget.restaurantName,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  '餐厅ID: ${widget.restaurantId}',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRuleConfig() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题
          Row(
            children: [
              Icon(
                Icons.rule,
                color: const Color(0xFFFF6B35),
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Text(
                '违约规则设置',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),

          SizedBox(height: 20.h),

          // 开始惩罚次数设置
          Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '生效起始档位',
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w500,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 8.h),
              Text(
                '从第几次有责取消开始执行限制',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[600],
                ),
              ),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: DropdownButton<int>(
                  value: _startPunishmentLevel,
                  isExpanded: true,
                  underline: const SizedBox(),
                  items: _startPunishmentOptions.isNotEmpty
                      ? _startPunishmentOptions.entries.map((entry) {
                          return DropdownMenuItem<int>(
                            value: entry.key,
                            child: Text(entry.value),
                          );
                        }).toList()
                      : [
                          const DropdownMenuItem<int>(
                            value: 2,
                            child: Text('第2次'),
                          ),
                          const DropdownMenuItem<int>(
                            value: 3,
                            child: Text('第3次'),
                          ),
                        ],
                  onChanged: (value) {
                    if (value != null) {
                      setState(() {
                        _startPunishmentLevel = value;
                      });
                    }
                  },
                ),
              ),
            ],
          ),

          SizedBox(height: 20.h),

          // 第二档位配置
          _buildTierConfig(
            title: '阶梯 2（商家可选）',
            subtitle: '第2次违约处理方式',
            actionValue: _tier2Action,
            daysValue: _tier2Days,
            actionOptions: _tier2ActionOptions,
            daysOptions: _tier2DaysOptions,
            onActionChanged: (value) {
              setState(() => _tier2Action = value!);
            },
            onDaysChanged: (value) {
              setState(() => _tier2Days = value!);
            },
          ),

          SizedBox(height: 20.h),

          // 第三档位配置
          _buildTierConfig(
            title: '阶梯 3（商家可选）',
            subtitle: '第3次及以上违约处理方式',
            actionValue: _tier3Action,
            daysValue: _tier3Days,
            actionOptions: _tier3ActionOptions,
            daysOptions: _tier3DaysOptions,
            onActionChanged: (value) {
              setState(() => _tier3Action = value!);
            },
            onDaysChanged: (value) {
              setState(() => _tier3Days = value!);
            },
          ),

          SizedBox(height: 20.h),

          // 提示信息
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.orange[50],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.orange[200]!),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.info_outline,
                  color: Colors.orange[700],
                  size: 16.sp,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    '商家只能「延后」或「保持默认」，不能提前执行',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.orange[700],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPlatformRules() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.policy,
                color: const Color(0xFFFF6B35),
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Text(
                '平台统一规则（固定，不可改）',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          ..._platformRules.entries.map((entry) {
            return Padding(
              padding: EdgeInsets.only(bottom: 8.h),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 20.w,
                    height: 20.w,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Text(
                        entry.key.toString(),
                        style: TextStyle(
                          fontSize: 12.sp,
                          fontWeight: FontWeight.w600,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      '第${entry.key}次：${entry.value}',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.black87,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }).toList(),
        ],
      ),
    );
  }

  Widget _buildRulePreview() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.08),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.preview,
                color: const Color(0xFFFF6B35),
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Text(
                '实际效果预览',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                  color: Colors.black87,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: const Color(0xFFF8F9FA),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  _getEffectiveDescription(),
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),
                ..._getPreviewItems(),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _getEffectiveDescription() {
    String tier2Desc = _tier2Action == 'none' ? '不限制' : '限制${_tier2Days}天';
    String tier3Desc = '限制${_tier3Days}天';

    if (_startPunishmentLevel == 2) {
      return '第1次：提醒，第2次：$tier2Desc，第3次：$tier3Desc';
    } else {
      return '第1次：提醒，第2次：提醒，第3次：$tier2Desc，第4次：$tier3Desc（档位顺延）';
    }
  }

  List<Widget> _getPreviewItems() {
    final Map<int, Map<String, dynamic>> preview = {};

    // 第1次：固定提醒
    preview[1] = {'description': '提醒，不限制', 'action': 'warning'};

    // 根据档位顺延逻辑生成预览
    if (_startPunishmentLevel == 2) {
      // 第2次开始执行惩罚
      String tier2Desc =
          _tier2Action == 'none' ? '不限制' : '限制预订该店 ${_tier2Days} 天';
      preview[2] = {'description': tier2Desc, 'action': _tier2Action};
      preview[3] = {'description': '限制预订该店 ${_tier3Days} 天', 'action': 'ban'};
    } else {
      // 第3次开始执行惩罚（档位顺延）
      preview[2] = {'description': '提醒，不限制', 'action': 'warning'};
      String tier2Desc =
          _tier2Action == 'none' ? '不限制' : '限制预订该店 ${_tier2Days} 天';
      preview[3] = {'description': tier2Desc, 'action': _tier2Action};
      preview[4] = {'description': '限制预订该店 ${_tier3Days} 天', 'action': 'ban'};
    }

    return preview.entries.map((entry) {
      final level = entry.key;
      final data = entry.value;
      final isWarning = data['action'] == 'warning';

      return Container(
        margin: EdgeInsets.only(bottom: 8.h),
        padding: EdgeInsets.all(12.w),
        decoration: BoxDecoration(
          color: isWarning ? Colors.yellow[50] : Colors.red[50],
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: isWarning ? Colors.yellow[200]! : Colors.red[200]!,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 24.w,
              height: 24.w,
              decoration: BoxDecoration(
                color: isWarning ? Colors.yellow[100] : Colors.red[100],
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(
                  '$level',
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: isWarning ? Colors.yellow[800] : Colors.red[800],
                  ),
                ),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Text(
                '第${level}次：${data['description']}',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: isWarning ? Colors.yellow[800] : Colors.red[800],
                  fontWeight: FontWeight.w500,
                ),
              ),
            ),
            Icon(
              isWarning ? Icons.warning : Icons.block,
              color: isWarning ? Colors.yellow[800] : Colors.red[800],
              size: 16.sp,
            ),
          ],
        ),
      );
    }).toList();
  }

  Widget _buildSaveButton() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Color(0xFFE5E5E5), width: 1),
        ),
      ),
      child: SafeArea(
        child: SizedBox(
          width: double.infinity,
          height: 50.h,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveViolationRules,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              foregroundColor: Colors.white,
              elevation: 0,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(12),
              ),
            ),
            child: _isSaving
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 16.w,
                        height: 16.w,
                        child: const CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '保存中...',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  )
                : Text(
                    '保存规则',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  // 安全类型转换方法
  int _parseIntSafely(dynamic value, int defaultValue) {
    if (value == null) return defaultValue;
    if (value is int) return value;
    if (value is String) {
      return int.tryParse(value) ?? defaultValue;
    }
    return defaultValue;
  }

  Map<int, String> _parseMapIntString(
      dynamic value, Map<int, String> defaultValue) {
    if (value == null) return defaultValue;
    try {
      if (value is Map<String, String>) {
        // 转换String key为int key
        Map<int, String> result = {};
        value.forEach((key, val) {
          int? intKey = int.tryParse(key);
          if (intKey != null) {
            result[intKey] = val;
          }
        });
        return result.isNotEmpty ? result : defaultValue;
      }
      return Map<int, String>.from(value);
    } catch (e) {
      print('转换Map<int, String>失败: $e');
      return defaultValue;
    }
  }

  Map<String, String> _parseMapStringString(
      dynamic value, Map<String, String> defaultValue) {
    if (value == null) return defaultValue;
    try {
      return Map<String, String>.from(value);
    } catch (e) {
      print('转换Map<String, String>失败: $e');
      return defaultValue;
    }
  }

  // 构建档位配置UI组件
  Widget _buildTierConfig({
    required String title,
    required String subtitle,
    required String actionValue,
    required int daysValue,
    required Map<String, String> actionOptions,
    required Map<int, String> daysOptions,
    required ValueChanged<String?> onActionChanged,
    required ValueChanged<int?> onDaysChanged,
  }) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 14.sp,
              fontWeight: FontWeight.w600,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            subtitle,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 16.h),

          // 处理方式选择
          Text(
            '惩罚方式：',
            style: TextStyle(
              fontSize: 13.sp,
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 8.h),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(6),
            ),
            child: DropdownButton<String>(
              value: actionValue,
              isExpanded: true,
              underline: const SizedBox(),
              items: actionOptions.isNotEmpty
                  ? actionOptions.entries.map((entry) {
                      return DropdownMenuItem<String>(
                        value: entry.key,
                        child: Text(entry.value),
                      );
                    }).toList()
                  : [
                      const DropdownMenuItem<String>(
                        value: 'none',
                        child: Text('不限制'),
                      ),
                      const DropdownMenuItem<String>(
                        value: 'ban',
                        child: Text('限制预订'),
                      ),
                    ],
              onChanged: onActionChanged,
            ),
          ),

          if (actionValue == 'ban') ...[
            SizedBox(height: 16.h),
            Text(
              '限制天数：',
              style: TextStyle(
                fontSize: 13.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(height: 8.h),
            Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
              decoration: BoxDecoration(
                border: Border.all(color: Colors.grey[300]!),
                borderRadius: BorderRadius.circular(6),
              ),
              child: DropdownButton<int>(
                value: daysValue,
                isExpanded: true,
                underline: const SizedBox(),
                items: daysOptions.isNotEmpty
                    ? daysOptions.entries.map((entry) {
                        return DropdownMenuItem<int>(
                          value: entry.key,
                          child: Text(entry.value),
                        );
                      }).toList()
                    : [
                        const DropdownMenuItem<int>(
                          value: 7,
                          child: Text('7天'),
                        ),
                        const DropdownMenuItem<int>(
                          value: 15,
                          child: Text('15天'),
                        ),
                        const DropdownMenuItem<int>(
                          value: 30,
                          child: Text('30天'),
                        ),
                      ],
                onChanged: onDaysChanged,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

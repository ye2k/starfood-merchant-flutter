import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:audioplayers/audioplayers.dart';
import '../../services/api_service.dart';

class NotificationSettingsPage extends StatefulWidget {
  const NotificationSettingsPage({super.key});

  @override
  State<NotificationSettingsPage> createState() =>
      _NotificationSettingsPageState();
}

class _NotificationSettingsPageState extends State<NotificationSettingsPage> {
  bool _vibrationEnabled = true;
  final AudioPlayer _audioPlayer = AudioPlayer();
  final ApiService _apiService = ApiService();
  bool _soundEnabled = true;
  bool _notificationEnabled = true;

  @override
  void initState() {
    super.initState();
    _loadNotificationSettings();
  }

  @override
  void dispose() {
    _audioPlayer.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        title: const Text(
          '消息通知',
          style: TextStyle(
            fontSize: 18,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        centerTitle: true, // 标题居中
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
      ),
      body: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          children: [
            // 设置项列表 - 大卡片样式
            Container(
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
              child: Column(
                children: [
                  // 消息通知（系统级）
                  _buildSettingItem(
                    icon: Icons.notifications_outlined,
                    title: '消息通知（系统级）',
                    subtitle: '打开系统通知权限，及时接收新订单',
                    onTap: () => _openSystemNotificationSettings(),
                    showArrow: true,
                  ),
                  _buildDivider(),

                  // 震动提醒
                  _buildSwitchItem(
                    icon: Icons.vibration,
                    title: '震动提醒',
                    subtitle: '新消息到达时震动提示',
                    value: _vibrationEnabled,
                    onChanged: _updateVibrationSetting,
                  ),
                  _buildDivider(),

                  // 铃声试听
                  _buildSettingItem(
                    icon: Icons.volume_up_outlined,
                    title: '铃声试听',
                    subtitle: '点击试听消息提示音',
                    onTap: () => _playNotificationSound(),
                    trailing: IconButton(
                      onPressed: () => _playNotificationSound(),
                      icon: Icon(
                        Icons.play_circle_outline,
                        color: const Color(0xFF1976D2),
                        size: 28.sp,
                      ),
                    ),
                  ),
                ],
              ),
            ),

            SizedBox(height: 24.h),

            // 说明文字
            Container(
              padding: EdgeInsets.all(16.w),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F8FF),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(color: const Color(0xFFE3F2FD)),
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(
                    Icons.info_outline,
                    size: 20.sp,
                    color: const Color(0xFF1976D2),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: Text(
                      '请确保系统通知与音量已开启，避免错过新订单',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: const Color(0xFF1976D2),
                        height: 1.5,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建设置项
  Widget _buildSettingItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required VoidCallback onTap,
    Widget? trailing,
    bool showArrow = false,
  }) {
    return ListTile(
      leading: Container(
        width: 40.w,
        height: 40.w,
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Icon(
          icon,
          size: 24.sp,
          color: Colors.grey[600],
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16.sp,
          fontWeight: FontWeight.w500,
          color: Colors.black87,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
                height: 1.4,
              ),
            )
          : null,
      trailing: trailing ??
          (showArrow
              ? Icon(
                  Icons.chevron_right,
                  size: 20.sp,
                  color: Colors.grey[400],
                )
              : null),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      onTap: onTap,
    );
  }

  /// 构建开关设置项
  Widget _buildSwitchItem({
    required IconData icon,
    required String title,
    String? subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return ListTile(
      leading: Container(
        width: 40.w,
        height: 40.w,
        decoration: BoxDecoration(
          color: Colors.grey[100],
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Icon(
          icon,
          size: 24.sp,
          color: Colors.grey[600],
        ),
      ),
      title: Text(
        title,
        style: TextStyle(
          fontSize: 16.sp,
          fontWeight: FontWeight.w500,
          color: Colors.black87,
        ),
      ),
      subtitle: subtitle != null
          ? Text(
              subtitle,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
                height: 1.4,
              ),
            )
          : null,
      trailing: Switch(
        value: value,
        onChanged: onChanged,
        activeColor: const Color(0xFF1976D2),
      ),
      contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
    );
  }

  /// 构建分割线
  Widget _buildDivider() {
    return Padding(
      padding: EdgeInsets.only(left: 72.w),
      child: Divider(
        height: 1,
        color: Colors.grey[200],
      ),
    );
  }

  /// 打开系统通知设置
  Future<void> _openSystemNotificationSettings() async {
    try {
      // 先检查通知权限状态
      final status = await Permission.notification.status;

      if (status.isDenied) {
        // 如果权限被拒绝，先尝试请求权限
        final result = await Permission.notification.request();

        if (result.isGranted) {
          Get.snackbar(
            '通知权限',
            '通知权限已开启',
            duration: const Duration(seconds: 2),
            backgroundColor: Colors.green,
            colorText: Colors.white,
            snackPosition: SnackPosition.BOTTOM,
          );
        } else if (result.isPermanentlyDenied) {
          // 权限被永久拒绝，引导用户到系统设置
          _showPermissionDialog();
        }
      } else if (status.isPermanentlyDenied) {
        // 权限已被永久拒绝，直接显示对话框
        _showPermissionDialog();
      } else if (status.isGranted) {
        // 权限已开启，跳转到应用通知设置页面
        await openAppSettings();
      } else {
        // 其他情况，跳转到应用设置
        await openAppSettings();
      }
    } catch (e) {
      // iOS和Android都支持，出错时跳转到应用设置
      await openAppSettings();
    }
  }

  /// 显示权限对话框
  void _showPermissionDialog() {
    Get.dialog(
      AlertDialog(
        title: const Text('开启通知权限'),
        content:
            const Text('为了及时接收新订单通知，请在系统设置中开启通知权限。\n\n支持iOS和Android系统自动跳转。'),
        actions: [
          TextButton(
            onPressed: () => Get.back(),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () {
              Get.back();
              openAppSettings();
            },
            child: const Text('去设置'),
          ),
        ],
      ),
    );
  }

  /// 播放通知铃声
  Future<void> _playNotificationSound() async {
    try {
      // 先停止之前的播放
      await _audioPlayer.stop();

      // 播放订单音频
      await _audioPlayer.play(AssetSource('audio/dingdan.wav'));

      Get.snackbar(
        '铃声试听',
        '正在播放通知铃声...',
        duration: const Duration(seconds: 3),
        backgroundColor: Colors.black87,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    } catch (e) {
      // 播放失败时的提示
      Get.snackbar(
        '播放失败',
        '无法播放通知铃声，请检查音频文件',
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
      print('音频播放错误: $e');
    }
  }

  /// 加载通知设置
  Future<void> _loadNotificationSettings() async {
    try {
      final response =
          await _apiService.get('/merchant/notification-settings/get/');

      if (response.data['success'] == true) {
        final data = response.data['data'];
        setState(() {
          _vibrationEnabled = data['vibrate_enabled'] ?? true;
          _soundEnabled = data['sound_enabled'] ?? true;
          _notificationEnabled = data['notification_enabled'] ?? true;
        });

        print('✅ [通知设置] 加载成功: 震动=${_vibrationEnabled}, 铃声=${_soundEnabled}');
      } else {
        // API返回失败，使用默认值
        setState(() {
          _vibrationEnabled = true;
          _soundEnabled = true;
          _notificationEnabled = true;
        });

        print('⚠️ [通知设置] API返回失败，使用默认值');
      }
    } catch (e) {
      // 网络错误或其他异常，使用默认值
      setState(() {
        _vibrationEnabled = true;
        _soundEnabled = true;
        _notificationEnabled = true;
      });

      print('❌ [通知设置] 加载失败: $e，使用默认值');

      // 只在真正的错误时显示提示（不是404等预期错误）
      if (!e.toString().contains('404')) {
        Get.snackbar(
          '提示',
          '加载通知设置失败，已使用默认设置',
          duration: const Duration(seconds: 2),
          backgroundColor: Colors.orange,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    }
  }

  /// 更新震动设置
  Future<void> _updateVibrationSetting(bool value) async {
    try {
      // 先更新UI
      setState(() {
        _vibrationEnabled = value;
      });

      // 调用API更新
      final response = await _apiService
          .post('/merchant/notification-settings/update/', data: {
        'vibrate_enabled': value,
        'sound_enabled': _soundEnabled,
        'notification_enabled': _notificationEnabled,
      });

      if (response.data['success'] == true) {
        print('✅ [震动设置] 更新成功: ${value}');

        // 显示成功提示
        Get.snackbar(
          '震动提醒',
          value ? '已开启震动提醒' : '已关闭震动提醒',
          duration: const Duration(seconds: 2),
          backgroundColor: Colors.black87,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      } else {
        // API更新失败，回滚UI状态
        setState(() {
          _vibrationEnabled = !value;
        });

        Get.snackbar(
          '更新失败',
          response.data['message'] ?? '震动设置更新失败',
          duration: const Duration(seconds: 2),
          backgroundColor: Colors.red,
          colorText: Colors.white,
          snackPosition: SnackPosition.BOTTOM,
        );
      }
    } catch (e) {
      // 网络错误，回滚UI状态
      setState(() {
        _vibrationEnabled = !value;
      });

      print('❌ [震动设置] 更新失败: $e');

      Get.snackbar(
        '网络错误',
        '震动设置更新失败，请检查网络连接',
        duration: const Duration(seconds: 2),
        backgroundColor: Colors.red,
        colorText: Colors.white,
        snackPosition: SnackPosition.BOTTOM,
      );
    }
  }
}

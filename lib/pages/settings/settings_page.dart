import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/auth_service.dart';
import '../../routes/app_routes.dart';
import './account_info_page.dart';

class SettingsPage extends StatefulWidget {
  const SettingsPage({super.key});

  @override
  State<SettingsPage> createState() => _SettingsPageState();
}

class _SettingsPageState extends State<SettingsPage> {
  final AuthService _authService = AuthService();
  
  // 营业状态：open-营业中, closed-打烊了, booking_only-仅接受预订
  String _businessStatus = 'booking_only';
  
  /// 获取营业状态显示文本
  String get _businessStatusText {
    switch (_businessStatus) {
      case 'open':
        return '营业中';
      case 'closed':
        return '打烊了';
      case 'booking_only':
        return '仅接受预订';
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
    // TODO: 调用API获取营业状态
    // 这里暂时使用模拟数据
    setState(() {
      _businessStatus = 'booking_only';
    });
  }

  void _handleLogout() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认退出'),
        content: const Text('确定要退出登录吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _authService.logout();
              Fluttertoast.showToast(msg: '已退出登录');
              Get.offAllNamed(AppRoutes.login);
            },
            child: const Text(
              '确定',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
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
            leading: const Icon(Icons.notifications),
            title: const Text('消息通知'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: 消息通知设置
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
              // TODO: 关于页面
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

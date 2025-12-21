import 'package:flutter/material.dart';
import 'package:get/get.dart';
import '../../routes/app_routes.dart';

class OrderSettingsPage extends StatelessWidget {
  const OrderSettingsPage({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('订单设置'),
      ),
      body: ListView(
        children: [
          ListTile(
            leading: const Icon(Icons.notifications_active),
            title: const Text('消息与铃声设置'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: 跳转到消息与铃声设置页面
            },
          ),
          ListTile(
            leading: const Icon(Icons.auto_mode),
            title: const Text('预约自动确认设置'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              Get.toNamed(AppRoutes.autoAcceptSettings);
            },
          ),
          ListTile(
            leading: const Icon(Icons.calendar_today),
            title: const Text('预订单设置'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: 跳转到预订单设置页面
            },
          ),
          ListTile(
            leading: const Icon(Icons.print),
            title: const Text('打印设置'),
            trailing: const Icon(Icons.chevron_right),
            onTap: () {
              // TODO: 跳转到打印设置页面
            },
          ),
        ],
      ),
    );
  }
}

import 'package:flutter/material.dart';

/// 消息徽标控制器
/// 用于管理底部导航栏的徽标显示
class NotificationBadgeController extends ChangeNotifier {
  int _orderBadgeCount = 0;

  int get orderBadgeCount => _orderBadgeCount;

  /// 增加订单徽标数量
  void incrementOrderBadge() {
    _orderBadgeCount++;
    notifyListeners();
  }

  /// 清除订单徽标
  void clearOrderBadge() {
    _orderBadgeCount = 0;
    notifyListeners();
  }

  /// 设置订单徽标数量
  void setOrderBadgeCount(int count) {
    _orderBadgeCount = count;
    notifyListeners();
  }
}

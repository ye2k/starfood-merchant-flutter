import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../config/api_config.dart';
import '../../services/api_service.dart';
import '../../utils/permission_helper.dart';
import '../../widgets/verification_dialogs.dart';
import '../../widgets/table_selection_dialog.dart';
import 'order_add_dish_page.dart';

class PendingOrdersPage extends StatefulWidget {
  const PendingOrdersPage({Key? key}) : super(key: key);

  @override
  State<PendingOrdersPage> createState() => _PendingOrdersPageState();
}

class _PendingOrdersPageState extends State<PendingOrdersPage>
    with SingleTickerProviderStateMixin {
  final ApiService _apiService = ApiService();

  late TabController _tabController;
  List<Map<String, dynamic>> _allOrders = [];
  bool _isLoading = false;
  String? _restaurantType;
  int? _restaurantId;
  final Set<int> _calledRefundOrders = {};

  static const _tabDefs = [
    {'key': 'all', 'label': '全部'},
    {'key': 'pending', 'label': '待确认'},
    {'key': 'confirmed', 'label': '已确认'},
    {'key': 'dine_in_pending', 'label': '待核销'},
    {'key': 'verifying', 'label': '待支付'},
    {'key': 'paid', 'label': '已支付'},
    {'key': 'refund', 'label': '待退款'},
  ];

  static const Map<String, Map<String, dynamic>> _statusConfig = {
    'pending': {
      'label': '待确认',
      'color': Color(0xFFFF9500),
      'bg': Color(0xFFFFF3E0),
    },
    'confirmed': {
      'label': '已确认',
      'color': Color(0xFF2196F3),
      'bg': Color(0xFFE3F2FD),
    },
    'dine_in_pending': {
      'label': '待核销',
      'color': Color(0xFF9C27B0),
      'bg': Color(0xFFF3E5F5),
    },
    'verifying': {
      'label': '待支付',
      'color': Color(0xFFFF3B30),
      'bg': Color(0xFFFFEBEE),
    },
    'paid': {
      'label': '已支付',
      'color': Color(0xFF34C759),
      'bg': Color(0xFFE8F5E9),
    },
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabDefs.length, vsync: this);
    _loadRestaurantAndOrders();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadRestaurantAndOrders() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final info = prefs.getString('selected_restaurant');
      if (info != null) {
        final map = jsonDecode(info);
        _restaurantType = map['type'];
        _restaurantId = map['id'];
        await _loadOrders();
      }
    } catch (e) {
      debugPrint('PendingOrdersPage: 加载餐厅信息失败 $e');
    }
  }

  Future<void> _loadOrders() async {
    if (_restaurantType == null || _restaurantId == null) return;
    setState(() => _isLoading = true);
    try {
      final response = await _apiService.get(
        ApiConfig.merchantReservations,
        params: {
          'restaurant_type': _restaurantType,
          'restaurant_id': _restaurantId,
          'date_filter': 'all',
          'status': 'pending_all',
          'page': 1,
          'page_size': 200,
        },
      );
      if (response.statusCode == 200 && response.data['success'] == true) {
        final List<dynamic> orders = response.data['data']['orders'] ?? [];
        setState(() {
          _allOrders = orders.cast<Map<String, dynamic>>();
        });
      }
    } catch (e) {
      debugPrint('PendingOrdersPage: 加载订单失败 $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> _getOrdersForTab(String key) {
    if (key == 'all') return _allOrders;
    if (key == 'refund') {
      return _allOrders.where((o) => o['has_pending_refund'] == true).toList();
    }
    return _allOrders.where((o) => o['status'] == key).toList();
  }

  int _countForTab(String key) => _getOrdersForTab(key).length;

  @override
  Widget build(BuildContext context) {
    final totalCount = _allOrders.length;

    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon:
              const Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20),
          onPressed: () => Get.back(),
        ),
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              '待处理订单',
              style: TextStyle(
                fontSize: 17.sp,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            if (!_isLoading && totalCount > 0)
              Text(
                '共 $totalCount 单需处理',
                style: TextStyle(
                  fontSize: 11.sp,
                  color: Colors.grey[500],
                  fontWeight: FontWeight.normal,
                ),
              ),
          ],
        ),
        centerTitle: false,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(44),
          child: Container(
            color: Colors.white,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: EdgeInsets.zero,
              labelPadding: EdgeInsets.symmetric(horizontal: 14.w),
              labelColor: const Color(0xFFFF3B30),
              unselectedLabelColor: Colors.grey[600],
              labelStyle:
                  TextStyle(fontSize: 13.sp, fontWeight: FontWeight.w600),
              unselectedLabelStyle: TextStyle(fontSize: 13.sp),
              indicatorColor: const Color(0xFFFF3B30),
              indicatorWeight: 2.5,
              tabs: _tabDefs.map((tab) {
                final key = tab['key']!;
                final label = tab['label']!;
                final count = _countForTab(key);
                return Tab(
                  child: count > 0
                      ? Stack(
                          clipBehavior: Clip.none,
                          children: [
                            Padding(
                              padding: EdgeInsets.only(
                                  right: count > 9 ? 16.w : 12.w),
                              child: Text(label),
                            ),
                            Positioned(
                              right: 0,
                              top: -2,
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                    horizontal: 3.w, vertical: 1.h),
                                decoration: BoxDecoration(
                                  color: Colors.red,
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                constraints: BoxConstraints(
                                    minWidth: 14.w, minHeight: 14.w),
                                child: Text(
                                  count > 99 ? '99+' : '$count',
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 9.sp,
                                    fontWeight: FontWeight.bold,
                                  ),
                                  textAlign: TextAlign.center,
                                ),
                              ),
                            ),
                          ],
                        )
                      : Text(label),
                );
              }).toList(),
            ),
          ),
        ),
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFF3B30)))
          : TabBarView(
              controller: _tabController,
              children: _tabDefs.map((tab) {
                return _buildOrderList(_getOrdersForTab(tab['key']!));
              }).toList(),
            ),
    );
  }

  // ─────────────────── 操作方法 ────────────────────

  Future<void> _updateOrderStatus(int reservationId, String action,
      {String? reason, String? tableName, String? verificationCode}) async {
    try {
      final data = <String, dynamic>{
        'reservation_id': reservationId,
        'action': action,
      };
      if (reason != null) data['reason'] = reason;
      if (tableName != null) data['table_name'] = tableName;
      if (verificationCode != null)
        data['verification_code'] = verificationCode;
      final response = await _apiService.post(
        ApiConfig.merchantReservationsUpdate,
        data: data,
      );
      if (response.data['success'] == true) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(response.data['message'] ?? '操作成功')),
          );
        }
        await _loadOrders();
      } else {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(response.data['message'] ?? '操作失败')),
          );
        }
      }
    } catch (e) {
      String errMsg = '操作失败';
      try {
        dynamic dioErr = e;
        final rd = dioErr.response?.data;
        if (rd is Map && rd.containsKey('message')) errMsg = rd['message'];
      } catch (_) {}
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(errMsg), backgroundColor: Colors.red),
        );
      }
    }
  }

  void _confirmOrder(int reservationId, String orderId) {
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0xFF4CAF50), Color(0xFF45A049)]),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.check_circle_outline,
                    size: 36.sp, color: Colors.white),
              ),
              SizedBox(height: 20.h),
              Text('确认预约',
                  style:
                      TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 12.h),
              Text('确认接受此预约订单？',
                  style: TextStyle(fontSize: 14.sp, color: Colors.grey[600])),
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                decoration: BoxDecoration(
                    color: Colors.green[50],
                    borderRadius: BorderRadius.circular(8.r)),
                child: Text(orderId,
                    style:
                        TextStyle(fontSize: 12.sp, color: Colors.green[700])),
              ),
              SizedBox(height: 24.h),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                    child: const Text('取消'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _updateOrderStatus(reservationId, 'confirm');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                      elevation: 0,
                    ),
                    child:
                        const Text('确认', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Future<String?> _showReasonPicker() async {
    const reasons = ['座位已订满', '预约时段非营业时间', '菜品/食材缺货', '店铺临时故障/停业', '其他'];
    String? selected;
    return await showModalBottomSheet<String>(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => Container(
          constraints:
              BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.7),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: EdgeInsets.only(top: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r)),
                ),
                SizedBox(height: 16.h),
                Text('选择拒绝理由',
                    style: TextStyle(
                        fontSize: 18.sp, fontWeight: FontWeight.bold)),
                SizedBox(height: 16.h),
                Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.symmetric(horizontal: 20.w),
                    child: Column(
                      children: reasons
                          .map((r) => InkWell(
                                onTap: () => ss(() => selected = r),
                                child: Container(
                                  margin: EdgeInsets.only(bottom: 10.h),
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 16.w, vertical: 14.h),
                                  decoration: BoxDecoration(
                                    color: selected == r
                                        ? const Color(0xFFFF5252)
                                            .withOpacity(0.1)
                                        : Colors.grey[50],
                                    borderRadius: BorderRadius.circular(10.r),
                                    border: Border.all(
                                      color: selected == r
                                          ? const Color(0xFFFF5252)
                                          : Colors.grey[200]!,
                                      width: selected == r ? 2 : 1,
                                    ),
                                  ),
                                  child: Row(children: [
                                    Icon(
                                      selected == r
                                          ? Icons.radio_button_checked
                                          : Icons.radio_button_unchecked,
                                      size: 20.sp,
                                      color: selected == r
                                          ? const Color(0xFFFF5252)
                                          : Colors.grey[400],
                                    ),
                                    SizedBox(width: 12.w),
                                    Text(r, style: TextStyle(fontSize: 14.sp)),
                                  ]),
                                ),
                              ))
                          .toList(),
                    ),
                  ),
                ),
                Padding(
                  padding: EdgeInsets.fromLTRB(20.w, 8.h, 20.w, 16.h),
                  child: SizedBox(
                    width: double.infinity,
                    child: ElevatedButton(
                      onPressed: selected != null
                          ? () => Navigator.pop(ctx, selected)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF5252),
                        padding: EdgeInsets.symmetric(vertical: 14.h),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r)),
                        elevation: 0,
                      ),
                      child: const Text('确认',
                          style: TextStyle(color: Colors.white)),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _rejectOrder(int reservationId, String orderId) {
    String? selectedReason;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, ss) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(24.w, 20.h, 24.w, 16.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2.r)),
                  ),
                  SizedBox(height: 20.h),
                  Container(
                    width: 64.w,
                    height: 64.w,
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF5252).withOpacity(0.1),
                      shape: BoxShape.circle,
                    ),
                    child: Icon(Icons.cancel_outlined,
                        size: 32.sp, color: const Color(0xFFFF5252)),
                  ),
                  SizedBox(height: 16.h),
                  Text('拒绝预约',
                      style: TextStyle(
                          fontSize: 20.sp, fontWeight: FontWeight.bold)),
                  SizedBox(height: 8.h),
                  Text(orderId,
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[500])),
                  SizedBox(height: 20.h),
                  GestureDetector(
                    onTap: () async {
                      final r = await _showReasonPicker();
                      if (r != null) ss(() => selectedReason = r);
                    },
                    child: Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(
                          horizontal: 16.w, vertical: 14.h),
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(10.r),
                        border: Border.all(
                          color: selectedReason != null
                              ? const Color(0xFFFF5252)
                              : Colors.grey[300]!,
                          width: selectedReason != null ? 2 : 1,
                        ),
                      ),
                      child: Row(children: [
                        Expanded(
                          child: Text(
                            selectedReason ?? '请选择拒绝理由',
                            style: TextStyle(
                              fontSize: 15.sp,
                              color: selectedReason != null
                                  ? Colors.black87
                                  : Colors.grey[400],
                            ),
                          ),
                        ),
                        Icon(Icons.arrow_forward_ios,
                            size: 14.sp, color: Colors.grey[400]),
                      ]),
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Row(children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.r)),
                        ),
                        child: const Text('取消'),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: selectedReason != null
                            ? () async {
                                Navigator.pop(ctx);
                                await _updateOrderStatus(
                                    reservationId, 'reject',
                                    reason: selectedReason);
                              }
                            : null,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFFFF5252),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(8.r)),
                          elevation: 0,
                        ),
                        child: const Text('确认拒绝',
                            style: TextStyle(color: Colors.white)),
                      ),
                    ),
                  ]),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _completeOrder(int reservationId, String orderId) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
        title: Text('完成订单',
            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
        content: Text('确认完成此订单？',
            style: TextStyle(fontSize: 14.sp, color: Colors.grey[600])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('取消', style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              await _updateOrderStatus(reservationId, 'complete');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFF4CAF50),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r)),
            ),
            child: const Text('确定', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _sendBill(int reservationId, String orderId) async {
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(12.r)),
        title: Text('发送账单',
            style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
        content: Text('确认向用户发送账单？',
            style: TextStyle(fontSize: 14.sp, color: Colors.grey[600])),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: Text('取消', style: TextStyle(color: Colors.grey[600])),
          ),
          ElevatedButton(
            onPressed: () async {
              Navigator.pop(ctx);
              ScaffoldMessenger.of(context).showSnackBar(
                SnackBar(
                  content: Row(children: [
                    const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2,
                          valueColor: AlwaysStoppedAnimation(Colors.white)),
                    ),
                    SizedBox(width: 12.w),
                    const Text('正在发送账单...'),
                  ]),
                  duration: const Duration(seconds: 2),
                ),
              );
              await _updateOrderStatus(reservationId, 'send_bill');
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              elevation: 0,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r)),
            ),
            child: const Text('发送', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Future<void> _resendBillNotification(Map<String, dynamic> order) async {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Row(children: [
          const SizedBox(
            width: 20,
            height: 20,
            child: CircularProgressIndicator(
                strokeWidth: 2,
                valueColor: AlwaysStoppedAnimation(Colors.white)),
          ),
          SizedBox(width: 12.w),
          const Text('正在发送账单通知...'),
        ]),
        duration: const Duration(seconds: 2),
      ),
    );
    try {
      final response = await _apiService.post(
        ApiConfig.resendBillNotification,
        data: {'reservation_id': order['id']},
      );
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.data['message'] ?? '账单已发送'),
            backgroundColor:
                response.data['success'] == true ? Colors.green : Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('发送失败: $e'), backgroundColor: Colors.red),
        );
      }
    }
  }

  Future<void> _addDishes(int reservationId, String orderId) async {
    final result = await Navigator.push(
      context,
      MaterialPageRoute(
        builder: (_) => OrderAddDishPage(
          reservationId: reservationId,
          orderId: orderId,
        ),
      ),
    );
    if (result == true && mounted) await _loadOrders();
  }

  Future<void> _arriveOrder(
      int reservationId, String orderId, Map<String, dynamic> order) async {
    if (order['order_type'] == 'reservation') {
      final code =
          await VerificationDialogs.showVerificationCodeDialog(context);
      if (code == null || code.isEmpty) return;
      Map<String, dynamic>? orderDetails;
      try {
        final resp = await ApiService().post(
          '/api/v1/merchant/reservations/verify-arrival/',
          data: {'verification_code': code, 'auto_confirm': false},
        );
        if (resp.statusCode == 200 && resp.data['success'] == true) {
          orderDetails = resp.data['data']['order_details'];
        }
      } catch (_) {}
      final tableResult = await TableSelectionDialog.showTableSelectionDialog(
        context: context,
        restaurantType: _restaurantType,
        restaurantId: _restaurantId,
        confirmButtonText: '确认到店',
        orderDetails: orderDetails,
      );
      if (tableResult != null && tableResult.confirmed) {
        await _updateOrderStatus(reservationId, 'arrived',
            tableName: tableResult.selectedTable, verificationCode: code);
      }
      return;
    }
    final tableResult = await TableSelectionDialog.showTableSelectionDialog(
      context: context,
      restaurantType: _restaurantType,
      restaurantId: _restaurantId,
      confirmButtonText: '确认到店',
      orderDetails: {
        'order_number': orderId,
        'guest_count': order['guest_count'] ?? 1,
        'total_amount': order['total_amount'] ?? 0.0,
        'order_note': order['note'] ?? '',
        'dishes': <dynamic>[],
      },
    );
    if (tableResult != null && tableResult.confirmed) {
      await _updateOrderStatus(reservationId, 'arrived',
          tableName: tableResult.selectedTable);
    }
  }

  void _verifyOrder(int reservationId, String orderId, String phoneNumber) {
    final ctrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(16.r)),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 56.w,
                height: 56.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.verified_outlined,
                    size: 32.sp, color: const Color(0xFFFF6B35)),
              ),
              SizedBox(height: 16.h),
              Text('核销结账',
                  style:
                      TextStyle(fontSize: 20.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 8.h),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(6.r)),
                child: Text('订单编号：$orderId',
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[700])),
              ),
              SizedBox(height: 16.h),
              Text('请输入用户手机号后四位进行核销',
                  style: TextStyle(fontSize: 14.sp, color: Colors.grey[600])),
              SizedBox(height: 12.h),
              TextField(
                controller: ctrl,
                keyboardType: TextInputType.number,
                maxLength: 4,
                textAlign: TextAlign.center,
                style: TextStyle(
                    fontSize: 24.sp,
                    fontWeight: FontWeight.bold,
                    letterSpacing: 8),
                decoration: InputDecoration(
                  counterText: '',
                  hintText: '****',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r)),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8.r),
                    borderSide:
                        const BorderSide(color: Color(0xFFFF6B35), width: 2),
                  ),
                ),
              ),
              SizedBox(height: 20.h),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                    child: const Text('取消'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      final input = ctrl.text.trim();
                      if (input.length != 4) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('请输入完整的四位数字')),
                        );
                        return;
                      }
                      final lastFour = phoneNumber.length >= 4
                          ? phoneNumber.substring(phoneNumber.length - 4)
                          : phoneNumber;
                      if (input != lastFour) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(
                              content: Text('手机号后四位不匹配'),
                              backgroundColor: Colors.red),
                        );
                        return;
                      }
                      Navigator.pop(ctx);
                      await _updateOrderStatus(reservationId, 'complete');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                      elevation: 0,
                    ),
                    child:
                        const Text('核销', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildActionButton(Map<String, dynamic> order) {
    final finalAmount = (order['final_amount'] ?? 0.0).toDouble();
    final paidAmount = (order['paid_amount'] ?? 0.0).toDouble();
    final isPaidFull = (finalAmount - paidAmount) <= 0.01;
    final actionButton = order['action_button'];
    final isComplete = isPaidFull ||
        (actionButton != null && actionButton['type'] == 'complete');
    final label =
        isComplete ? '完成' : (actionButton?['text'] as String? ?? '发送账单');
    return ElevatedButton(
      key: ValueKey('action_${order['order_id']}_${finalAmount}_$paidAmount'),
      onPressed: () {
        if (isComplete) {
          _completeOrder(order['id'], order['order_id']);
        } else {
          _sendBill(order['id'], order['order_id']);
        }
      },
      style: ElevatedButton.styleFrom(
        backgroundColor:
            isComplete ? const Color(0xFF4CAF50) : const Color(0xFFFF6B35),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8.r)),
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
        elevation: 0,
      ),
      child:
          Text(label, style: TextStyle(fontSize: 13.sp, color: Colors.white)),
    );
  }

  Future<void> _makeRefundPhoneCall(int orderId, String phoneNumber) async {
    setState(() => _calledRefundOrders.add(orderId));
    final uri = Uri(scheme: 'tel', path: phoneNumber);
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri);
    } else if (mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('无法拨打: $phoneNumber')),
      );
    }
  }

  void _approveRefund(Map<String, dynamic> order) {
    final refundInfo = order['pending_refund'];
    if (refundInfo == null) return;
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                decoration: const BoxDecoration(
                  gradient: LinearGradient(
                      colors: [Color(0xFF4CAF50), Color(0xFF45A049)]),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.check_circle_outline,
                    color: Colors.white, size: 32),
              ),
              SizedBox(height: 16.h),
              Text('确认同意退款？',
                  style:
                      TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 12.h),
              Container(
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(8.r)),
                child: Column(children: [
                  _refundRow('退款单号', refundInfo['refund_no'] ?? ''),
                  SizedBox(height: 6.h),
                  _refundRow('退款金额', '¥${refundInfo['refund_amount'] ?? 0}',
                      valueColor: const Color(0xFFE91E63)),
                  SizedBox(height: 6.h),
                  _refundRow('退款原因', refundInfo['apply_reason'] ?? ''),
                ]),
              ),
              SizedBox(height: 24.h),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                    child: const Text('取消'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      Navigator.pop(ctx);
                      await _processRefund(refundInfo['id'], 'approve');
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                    child: const Text('确认同意',
                        style: TextStyle(color: Colors.white)),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  void _rejectRefund(Map<String, dynamic> order) {
    final refundInfo = order['pending_refund'];
    if (refundInfo == null) return;
    final rejectCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => Dialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20.r)),
        child: Container(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF5252).withOpacity(0.1),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.cancel_outlined,
                    size: 32, color: Color(0xFFFF5252)),
              ),
              SizedBox(height: 16.h),
              Text('拒绝退款',
                  style:
                      TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold)),
              SizedBox(height: 12.h),
              TextField(
                controller: rejectCtrl,
                maxLines: 3,
                decoration: InputDecoration(
                  hintText: '请输入拒绝原因（必填）',
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r)),
                  contentPadding: EdgeInsets.all(12.w),
                ),
              ),
              SizedBox(height: 20.h),
              Row(children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => Navigator.pop(ctx),
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                    child: const Text('取消'),
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () async {
                      final reason = rejectCtrl.text.trim();
                      if (reason.isEmpty) {
                        ScaffoldMessenger.of(context).showSnackBar(
                          const SnackBar(content: Text('请输入拒绝原因')),
                        );
                        return;
                      }
                      Navigator.pop(ctx);
                      await _processRefund(refundInfo['id'], 'reject',
                          reason: reason);
                    },
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF5252),
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r)),
                    ),
                    child: const Text('确认拒绝',
                        style: TextStyle(color: Colors.white)),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
  }

  Widget _refundRow(String label, String value, {Color? valueColor}) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: TextStyle(color: Colors.grey[600], fontSize: 13.sp)),
        Text(value,
            style: TextStyle(
                fontWeight: FontWeight.w500,
                fontSize: 13.sp,
                color: valueColor)),
      ],
    );
  }

  Future<void> _processRefund(int refundId, String action,
      {String? reason}) async {
    try {
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (_) => const Center(child: CircularProgressIndicator()),
      );
      final response = await _apiService.post(
        '/merchant/refunds/approval/',
        data: {
          'refund_id': refundId,
          'action': action,
          if (action == 'reject' && reason != null) 'reason': reason,
        },
      );
      if (mounted) Navigator.pop(context);
      if (response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(action == 'approve' ? '退款已批准' : '退款已拒绝'),
            backgroundColor: action == 'approve' ? Colors.green : Colors.red,
          ),
        );
        await _loadOrders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(response.data['message'] ?? '操作失败'),
            backgroundColor: Colors.red,
          ),
        );
      }
    } catch (e) {
      if (mounted) Navigator.pop(context);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('操作失败: $e'), backgroundColor: Colors.red),
      );
    }
  }

  void _viewOrderDetail(Map<String, dynamic> order) {
    final cfg = _statusConfig[order['status'] ?? ''];
    final statusLabel = cfg?['label'] as String? ?? order['status'] ?? '';
    final statusColor = cfg?['color'] as Color? ?? Colors.grey;
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.55,
        maxChildSize: 0.9,
        minChildSize: 0.35,
        builder: (ctx, scroll) => Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: Column(
            children: [
              Container(
                margin: EdgeInsets.only(top: 12.h),
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r)),
              ),
              Padding(
                padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 0),
                child: Row(children: [
                  Expanded(
                    child: Text('订单详情',
                        style: TextStyle(
                            fontSize: 18.sp, fontWeight: FontWeight.bold)),
                  ),
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                    decoration: BoxDecoration(
                      color: cfg?['bg'] as Color? ?? Colors.grey[100]!,
                      borderRadius: BorderRadius.circular(10.r),
                    ),
                    child: Text(statusLabel,
                        style: TextStyle(
                            fontSize: 12.sp,
                            color: statusColor,
                            fontWeight: FontWeight.w500)),
                  ),
                ]),
              ),
              Divider(height: 20.h, indent: 20.w, endIndent: 20.w),
              Expanded(
                child: ListView(
                  controller: scroll,
                  padding: EdgeInsets.symmetric(horizontal: 20.w),
                  children: [
                    _detailRow('订单编号', order['order_id'] ?? ''),
                    _detailRow(
                        '客户',
                        (order['customer_name'] as String?)?.isNotEmpty == true
                            ? order['customer_name']
                            : order['customer_phone'] ?? ''),
                    _detailRow('联系电话', order['customer_phone'] ?? ''),
                    _detailRow(
                        '预约时间',
                        '${order['booking_date'] ?? ''} ${order['booking_time_text'] ?? order['booking_time'] ?? ''}'
                            .trim()),
                    _detailRow('用餐人数', '${order['party_size'] ?? 0}人'),
                    _detailRow('订单类型',
                        order['order_type'] == 'reservation' ? '预约' : '即时'),
                    _detailRow('应收金额',
                        '¥${((order['final_amount'] as num?) ?? 0).toStringAsFixed(2)}'),
                    _detailRow('已收金额',
                        '¥${((order['paid_amount'] as num?) ?? 0).toStringAsFixed(2)}'),
                    if ((order['user_remark'] ?? '').toString().isNotEmpty)
                      _detailRow('客户备注', order['user_remark'].toString()),
                    if ((order['table_name'] ?? '').toString().isNotEmpty)
                      _detailRow('桌号', order['table_name'].toString()),
                    SizedBox(height: 20.h),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 12.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72.w,
            child: Text(label,
                style: TextStyle(fontSize: 13.sp, color: Colors.grey[500])),
          ),
          Expanded(
            child: Text(value,
                style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.black87,
                    fontWeight: FontWeight.w500)),
          ),
        ],
      ),
    );
  }

  // ─────────────────── 卡片操作按钮区 ──────────────────

  Widget _buildCardActions(Map<String, dynamic> order) {
    final orderStatus = order['status'] as String? ?? '';
    final hasPendingRefund = order['has_pending_refund'] == true;
    final reservationId = order['id'] as int? ?? 0;
    final orderId = order['order_id'] as String? ?? '';
    final phone = order['customer_phone'] as String? ?? '';

    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 6.h, 14.w, 12.h),
      child: Wrap(
        alignment: WrapAlignment.end,
        spacing: 8.w,
        runSpacing: 8.h,
        children: [
          // 查看详情（所有订单）
          OutlinedButton(
            onPressed: () => _viewOrderDetail(order),
            style: OutlinedButton.styleFrom(
              side: BorderSide(color: Colors.grey[300]!),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r)),
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
            ),
            child: Text('查看详情',
                style: TextStyle(fontSize: 13.sp, color: Colors.black87)),
          ),

          // 待确认：拒绝 + 确认
          if (orderStatus == 'pending' &&
              PermissionHelper.canConfirmOrder()) ...[
            OutlinedButton(
              onPressed: () => _rejectOrder(reservationId, orderId),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFFFF5252)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
              ),
              child: Text('拒绝',
                  style: TextStyle(
                      fontSize: 13.sp, color: const Color(0xFFFF5252))),
            ),
            ElevatedButton(
              onPressed: () => _confirmOrder(reservationId, orderId),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
                elevation: 0,
              ),
              child: Text('确认',
                  style: TextStyle(fontSize: 13.sp, color: Colors.white)),
            ),
          ],

          // 已确认：加菜 + 到店
          if (orderStatus == 'confirmed' &&
              PermissionHelper.canConfirmOrder()) ...[
            OutlinedButton.icon(
              onPressed: () => _addDishes(reservationId, orderId),
              icon: Icon(Icons.add_circle_outline,
                  size: 16.sp, color: const Color(0xFF2196F3)),
              label: Text('加菜',
                  style: TextStyle(
                      fontSize: 13.sp, color: const Color(0xFF2196F3))),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF2196F3)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
              ),
            ),
            ElevatedButton(
              onPressed: () => _arriveOrder(reservationId, orderId, order),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF2196F3),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
                elevation: 0,
              ),
              child: Text('到店',
                  style: TextStyle(fontSize: 13.sp, color: Colors.white)),
            ),
          ],

          // 待核销：核销
          if (orderStatus == 'dine_in_pending' &&
              PermissionHelper.canConfirmOrder())
            ElevatedButton.icon(
              onPressed: () => _verifyOrder(reservationId, orderId, phone),
              icon: Icon(Icons.how_to_reg, size: 16.sp, color: Colors.white),
              label: Text('核销',
                  style: TextStyle(fontSize: 13.sp, color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF43A047),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 7.h),
                elevation: 0,
              ),
            ),

          // 待支付：加菜 + 发送账单
          if (orderStatus == 'verifying' &&
              PermissionHelper.canConfirmOrder()) ...[
            OutlinedButton.icon(
              onPressed: () => _addDishes(reservationId, orderId),
              icon: Icon(Icons.add_circle_outline,
                  size: 16.sp, color: const Color(0xFF2196F3)),
              label: Text('加菜',
                  style: TextStyle(
                      fontSize: 13.sp, color: const Color(0xFF2196F3))),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF2196F3)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
              ),
            ),
            ElevatedButton.icon(
              onPressed: () => _resendBillNotification(order),
              icon: const Icon(Icons.send, size: 16, color: Colors.white),
              label: Text('发送账单',
                  style: TextStyle(fontSize: 13.sp, color: Colors.white)),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                elevation: 0,
              ),
            ),
          ],

          // 已支付：加菜 + 智能按钮
          if (orderStatus == 'paid' && PermissionHelper.canConfirmOrder()) ...[
            OutlinedButton.icon(
              onPressed: () => _addDishes(reservationId, orderId),
              icon: Icon(Icons.add_circle_outline,
                  size: 16.sp, color: const Color(0xFF2196F3)),
              label: Text('加菜',
                  style: TextStyle(
                      fontSize: 13.sp, color: const Color(0xFF2196F3))),
              style: OutlinedButton.styleFrom(
                side: const BorderSide(color: Color(0xFF2196F3)),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
              ),
            ),
            StatefulBuilder(
              builder: (_, __) => _buildActionButton(order),
            ),
          ],

          // 待退款：联系用户 + 拒绝退款 + 同意退款
          if (hasPendingRefund && PermissionHelper.canConfirmOrder()) ...[
            GestureDetector(
              onTap: () => _makeRefundPhoneCall(reservationId, phone),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                decoration: BoxDecoration(
                  color: _calledRefundOrders.contains(reservationId)
                      ? const Color(0xFF4CAF50).withOpacity(0.1)
                      : Colors.orange[50],
                  borderRadius: BorderRadius.circular(8.r),
                  border: Border.all(
                    color: _calledRefundOrders.contains(reservationId)
                        ? const Color(0xFF4CAF50)
                        : Colors.orange[400]!,
                  ),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(
                    _calledRefundOrders.contains(reservationId)
                        ? Icons.phone_in_talk
                        : Icons.phone_outlined,
                    size: 15.sp,
                    color: _calledRefundOrders.contains(reservationId)
                        ? const Color(0xFF4CAF50)
                        : Colors.orange[700],
                  ),
                  SizedBox(width: 4.w),
                  Text(
                    _calledRefundOrders.contains(reservationId)
                        ? '已联系'
                        : '联系用户',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: _calledRefundOrders.contains(reservationId)
                          ? const Color(0xFF4CAF50)
                          : Colors.orange[700],
                    ),
                  ),
                ]),
              ),
            ),
            Tooltip(
              message: _calledRefundOrders.contains(reservationId)
                  ? ''
                  : '请先联系用户确认后再拒绝',
              child: OutlinedButton(
                onPressed: _calledRefundOrders.contains(reservationId)
                    ? () => _rejectRefund(order)
                    : null,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(
                    color: _calledRefundOrders.contains(reservationId)
                        ? const Color(0xFFFF5252)
                        : Colors.grey[300]!,
                  ),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r)),
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                  backgroundColor: _calledRefundOrders.contains(reservationId)
                      ? null
                      : Colors.grey[100],
                ),
                child: Text('拒绝退款',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: _calledRefundOrders.contains(reservationId)
                          ? const Color(0xFFFF5252)
                          : Colors.grey[400],
                    )),
              ),
            ),
            ElevatedButton(
              onPressed: () => _approveRefund(order),
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFF4CAF50),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r)),
                padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 7.h),
                elevation: 0,
              ),
              child: Text('同意退款',
                  style: TextStyle(fontSize: 13.sp, color: Colors.white)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildOrderList(List<Map<String, dynamic>> orders) {
    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.inbox_outlined, size: 64.sp, color: Colors.grey[300]),
            SizedBox(height: 12.h),
            Text(
              '暂无待处理订单',
              style: TextStyle(fontSize: 15.sp, color: Colors.grey[400]),
            ),
          ],
        ),
      );
    }

    return RefreshIndicator(
      color: const Color(0xFFFF3B30),
      onRefresh: _loadOrders,
      child: ListView.builder(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
        itemCount: orders.length,
        itemBuilder: (context, index) => _buildOrderCard(orders[index]),
      ),
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final orderStatus = order['status'] as String? ?? '';
    final hasPendingRefund = order['has_pending_refund'] == true;
    final cfg = _statusConfig[orderStatus];
    final statusLabel = cfg?['label'] as String? ?? orderStatus;
    final statusColor = cfg?['color'] as Color? ?? Colors.grey;
    final statusBg = cfg?['bg'] as Color? ?? Colors.grey[100]!;

    final orderId = order['order_id'] as String? ?? '';
    final customerName = order['customer_name'] as String? ?? '';
    final customerPhone = order['customer_phone'] as String? ?? '';
    final bookingDate = order['booking_date'] as String? ?? '';
    final bookingTime = order['booking_time_text'] as String? ??
        order['booking_time'] as String? ??
        '';
    final partySize = order['party_size'] ?? 0;
    final finalAmount = (order['final_amount'] as num?)?.toDouble() ?? 0.0;
    final paidAmount = (order['paid_amount'] as num?)?.toDouble() ?? 0.0;
    final remaining = finalAmount - paidAmount;
    final orderType = order['order_type'] as String? ?? '';

    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 订单头部
          Container(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.only(
                topLeft: Radius.circular(12.r),
                topRight: Radius.circular(12.r),
              ),
            ),
            child: Row(
              children: [
                // 订单编号
                Expanded(
                  child: Text(
                    orderId,
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.grey[500],
                      fontFamily: 'monospace',
                    ),
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                SizedBox(width: 8.w),
                // 订单类型标签
                if (orderType == 'reservation')
                  _buildChip(
                      '预约', const Color(0xFF2196F3), const Color(0xFFE3F2FD)),
                if (orderType == 'immediate')
                  _buildChip(
                      '即时', const Color(0xFF4CAF50), const Color(0xFFE8F5E9)),
                SizedBox(width: 6.w),
                // 状态标签
                if (hasPendingRefund)
                  _buildChip(
                      '待退款', const Color(0xFFFF6B00), const Color(0xFFFFF3E0))
                else
                  _buildChip(statusLabel, statusColor, statusBg),
              ],
            ),
          ),
          // 订单内容
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 客户信息行
                Row(
                  children: [
                    Icon(Icons.person_outline,
                        size: 15.sp, color: Colors.grey[500]),
                    SizedBox(width: 5.w),
                    Expanded(
                      child: Text(
                        customerName.isNotEmpty ? customerName : customerPhone,
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                      ),
                    ),
                    Icon(Icons.people_outline,
                        size: 15.sp, color: Colors.grey[500]),
                    SizedBox(width: 4.w),
                    Text(
                      '$partySize人',
                      style:
                          TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
                    ),
                  ],
                ),
                SizedBox(height: 6.h),
                // 时间行
                Row(
                  children: [
                    Icon(Icons.access_time,
                        size: 14.sp, color: Colors.grey[400]),
                    SizedBox(width: 5.w),
                    Text(
                      '$bookingDate $bookingTime'.trim(),
                      style:
                          TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
                    ),
                  ],
                ),
                SizedBox(height: 8.h),
                // 金额行
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 10.w, vertical: 6.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFF8F8F8),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    children: [
                      _amountItem('应收', '¥${finalAmount.toStringAsFixed(2)}',
                          Colors.black87),
                      _divider(),
                      _amountItem('已收', '¥${paidAmount.toStringAsFixed(2)}',
                          const Color(0xFF34C759)),
                      if (remaining > 0.01) ...[
                        _divider(),
                        _amountItem('待收', '¥${remaining.toStringAsFixed(2)}',
                            const Color(0xFFFF3B30)),
                      ] else ...[
                        _divider(),
                        _amountItem('', '已结清', const Color(0xFF34C759)),
                      ],
                    ],
                  ),
                ),
              ],
            ),
          ),
          // 操作按钮区
          const Divider(height: 1, thickness: 0.5),
          _buildCardActions(order),
        ],
      ),
    );
  }

  Widget _buildChip(String label, Color color, Color bg) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 7.w, vertical: 2.h),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Text(
        label,
        style: TextStyle(
          fontSize: 11.sp,
          color: color,
          fontWeight: FontWeight.w500,
        ),
      ),
    );
  }

  Widget _amountItem(String label, String value, Color valueColor) {
    return Expanded(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (label.isNotEmpty)
            Text(label,
                style: TextStyle(fontSize: 10.sp, color: Colors.grey[500])),
          Text(
            value,
            style: TextStyle(
              fontSize: 12.sp,
              fontWeight: FontWeight.w600,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }

  Widget _divider() {
    return Container(width: 0.5, height: 24.h, color: Colors.grey[300]);
  }
}

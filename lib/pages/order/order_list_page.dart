import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';

class OrderListPage extends StatefulWidget {
  const OrderListPage({super.key});

  @override
  State<OrderListPage> createState() => _OrderListPageState();
}

class _OrderListPageState extends State<OrderListPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final ApiService _apiService = ApiService();

  // 订单状态类型
  final List<String> _tabLabels = ['全部', '待确认', '已确认', '已完成', '已取消'];

  // 加载状态
  bool _isLoading = false;

  // 订单数据
  List<Map<String, dynamic>> _allOrders = [];

  // 餐厅信息
  String? _restaurantType;
  int? _restaurantId;

  // 统计数据
  Map<String, int> _statistics = {
    'total': 0,
    'pending': 0,
    'confirmed': 0,
    'completed': 0,
    'cancelled': 0,
  };

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: _tabLabels.length, vsync: this);
    _loadRestaurantInfo();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  /// 公共方法：刷新订单列表
  Future<void> refreshOrders() async {
    await _loadOrders();
  }

  /// 加载餐厅信息
  Future<void> _loadRestaurantInfo() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final restaurantInfoStr = prefs.getString('selected_restaurant');

      if (restaurantInfoStr != null) {
        final restaurantInfo = jsonDecode(restaurantInfoStr);
        _restaurantType = restaurantInfo['type'];
        _restaurantId = restaurantInfo['id'];

        print(
            '📍 当前餐厅：type=$_restaurantType, id=$_restaurantId, name=${restaurantInfo['name']}');
        await _loadOrders();
      } else {
        print('⚠️ 未找到餐厅信息，请先进入首页加载商家信息');
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('请先进入首页加载商家信息')),
          );
        }
      }
    } catch (e) {
      print('加载餐厅信息失败: $e');
    }
  }

  /// 加载订单列表
  Future<void> _loadOrders() async {
    if (_restaurantType == null || _restaurantId == null) return;

    setState(() {
      _isLoading = true;
    });

    try {
      print('📡 正在请求订单列表...');
      print('   restaurant_type: $_restaurantType');
      print('   restaurant_id: $_restaurantId');

      final response = await _apiService.get(
        ApiConfig.merchantReservations,
        params: {
          'restaurant_type': _restaurantType,
          'restaurant_id': _restaurantId.toString(),
          'page': 1,
          'page_size': 100,
        },
      );

      print('✅ API响应: ${response.data}');

      if (response.data['success'] == true) {
        final data = response.data['data'];
        final orders = List<Map<String, dynamic>>.from(data['orders'] ?? []);
        final stats = Map<String, int>.from(data['statistics'] ?? {});

        print('📊 订单数量: ${orders.length}');
        print('📊 统计信息: $stats');

        // 打印每个订单的详细信息
        for (var i = 0; i < orders.length && i < 3; i++) {
          final order = orders[i];
          print('\n订单 ${i + 1}:');
          print('  order_id: ${order['order_id']}');
          print(
              '  customer_name: ${order['customer_name']} (类型: ${order['customer_name'].runtimeType})');
          print(
              '  customer_phone: ${order['customer_phone']} (类型: ${order['customer_phone'].runtimeType})');
          print('  status: ${order['status']}');
          print('  booking_date: ${order['booking_date']}');
          print('  booking_time: ${order['booking_time']}');
        }

        setState(() {
          _allOrders = orders;
          _statistics = stats;
        });
      } else {
        print('❌ API返回失败: ${response.data['message']}');
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] ?? '加载失败')),
        );
      }
    } catch (e) {
      print('❌ 加载订单失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('加载订单失败: $e')),
      );
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  /// 根据tab索引过滤订单
  List<Map<String, dynamic>> _getOrdersByStatus(int tabIndex) {
    if (tabIndex == 0) {
      return _allOrders; // 全部
    } else if (tabIndex == 1) {
      return _allOrders.where((order) => order['status'] == 'pending').toList();
    } else if (tabIndex == 2) {
      return _allOrders
          .where((order) => order['status'] == 'confirmed')
          .toList();
    } else if (tabIndex == 3) {
      return _allOrders
          .where((order) => order['status'] == 'completed')
          .toList();
    } else {
      // 已取消包含多种取消状态
      return _allOrders
          .where((order) =>
              order['status'] == 'cancelled_by_user' ||
              order['status'] == 'cancelled_by_merchant' ||
              order['status'] == 'cancelled_by_system')
          .toList();
    }
  }

  /// 获取订单状态文本和颜色
  Map<String, dynamic> _getStatusInfo(String status) {
    switch (status) {
      case 'pending':
        return {'text': '待确认', 'color': const Color(0xFFFF9800)};
      case 'confirmed':
        return {'text': '已确认', 'color': const Color(0xFF4CAF50)};
      case 'completed':
        return {'text': '已完成', 'color': const Color(0xFF9E9E9E)};
      case 'cancelled_by_user':
      case 'cancelled_by_merchant':
      case 'cancelled_by_system':
        return {'text': '已取消', 'color': const Color(0xFFFF5252)};
      default:
        return {'text': '未知', 'color': Colors.grey};
    }
  }

  /// 确认订单
  void _confirmOrder(int reservationId, String orderId) {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('确认预约'),
        content: Text('确定接受订单 $orderId 吗？'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              Navigator.pop(context);
              await _updateOrderStatus(reservationId, 'confirm');
            },
            child: const Text('确定'),
          ),
        ],
      ),
    );
  }

  /// 拒绝订单
  void _rejectOrder(int reservationId, String orderId) {
    final reasonController = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('拒绝预约'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('确定拒绝订单 $orderId 吗？'),
            SizedBox(height: 16.h),
            TextField(
              controller: reasonController,
              decoration: const InputDecoration(
                labelText: '拒绝原因',
                hintText: '请输入拒绝原因',
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('取消'),
          ),
          TextButton(
            onPressed: () async {
              if (reasonController.text.trim().isEmpty) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('请输入拒绝原因')),
                );
                return;
              }
              Navigator.pop(context);
              await _updateOrderStatus(reservationId, 'reject',
                  reason: reasonController.text);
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

  /// 更新订单状态
  Future<void> _updateOrderStatus(int reservationId, String action,
      {String? reason}) async {
    try {
      final data = {
        'reservation_id': reservationId,
        'action': action,
      };

      if (reason != null) {
        data['reason'] = reason;
      }

      final response = await _apiService.post(
        ApiConfig.merchantReservationsUpdate,
        data: data,
      );

      if (response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'])),
        );
        // 刷新订单列表
        await _loadOrders();
      } else {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(response.data['message'] ?? '操作失败')),
        );
      }
    } catch (e) {
      print('更新订单状态失败: $e');
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('操作失败: $e')),
      );
    }
  }

  /// 查看订单详情
  void _viewOrderDetail(Map<String, dynamic> order) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.7,
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
        ),
        child: Column(
          children: [
            // 顶部标题栏
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              decoration: BoxDecoration(
                border: Border(
                  bottom: BorderSide(color: Colors.grey[200]!, width: 1),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    '订单详情',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () => Navigator.pop(context),
                  ),
                ],
              ),
            ),
            // 详情内容
            Expanded(
              child: SingleChildScrollView(
                padding: EdgeInsets.all(16.w),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _buildDetailRow('订单编号', order['order_id'] ?? ''),
                    _buildDetailRow('顾客姓名', order['customer_name'] ?? ''),
                    _buildDetailRow('联系电话', order['customer_phone'] ?? ''),
                    _buildDetailRow('预约日期', order['booking_date'] ?? ''),
                    _buildDetailRow('预约时间', order['booking_time'] ?? ''),
                    _buildDetailRow('用餐人数', '${order['guest_count'] ?? 0}人'),
                    _buildDetailRow('订单状态',
                        _getStatusInfo(order['status'] ?? 'pending')['text']),

                    // 菜品列表
                    if (order['dishes'] != null &&
                        (order['dishes'] as List).isNotEmpty) ...[
                      SizedBox(height: 8.h),
                      Text(
                        '预定菜品',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      SizedBox(height: 12.h),
                      ...((order['dishes'] as List)
                          .map((dish) => _buildDishItem(dish))
                          .toList()),

                      // 总金额
                      Divider(height: 24.h),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            '菜品总额',
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            '¥${order['total_amount']?.toStringAsFixed(2) ?? '0.00'}',
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                        ],
                      ),
                      if (order['paid_amount'] != null &&
                          order['paid_amount'] > 0) ...[
                        SizedBox(height: 8.h),
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Text(
                              '已支付',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                            Text(
                              '¥${order['paid_amount']?.toStringAsFixed(2) ?? '0.00'}',
                              style: TextStyle(
                                fontSize: 16.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.green,
                              ),
                            ),
                          ],
                        ),
                      ],
                      SizedBox(height: 16.h),
                    ],

                    if ((order['note'] ?? '').toString().isNotEmpty)
                      _buildDetailRow('备注信息', order['note'] ?? ''),
                    _buildDetailRow('下单时间', order['create_time'] ?? ''),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDetailRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDishItem(Map<String, dynamic> dish) {
    return Container(
      margin: EdgeInsets.only(bottom: 8.h),
      padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 10.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Row(
        children: [
          // 菜品图片
          Container(
            width: 50.w,
            height: 50.w,
            decoration: BoxDecoration(
              color: Colors.grey[300],
              borderRadius: BorderRadius.circular(6.r),
            ),
            child: Icon(
              Icons.restaurant,
              size: 24.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(width: 12.w),

          // 菜品信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  dish['dish_name'] ?? '未知菜品',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                if ((dish['specifications'] ?? '').toString().isNotEmpty ||
                    (dish['remarks'] ?? '').toString().isNotEmpty) ...[
                  SizedBox(height: 2.h),
                  Text(
                    [
                      if ((dish['specifications'] ?? '').toString().isNotEmpty)
                        dish['specifications'],
                      if ((dish['remarks'] ?? '').toString().isNotEmpty)
                        dish['remarks'],
                    ].join(' · '),
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ],
              ],
            ),
          ),

          SizedBox(width: 12.w),

          // 数量和价格
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                'x${dish['quantity'] ?? 1}',
                style: TextStyle(
                  fontSize: 13.sp,
                  color: Colors.grey[700],
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                '¥${(dish['unit_price'] ?? 0).toStringAsFixed(2)}',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: const Color(0xFFFF6B35),
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        title: Text(
          '订单管理',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(48),
          child: Align(
            alignment: Alignment.centerLeft,
            child: TabBar(
              controller: _tabController,
              isScrollable: true,
              tabAlignment: TabAlignment.start,
              padding: EdgeInsets.zero,
              labelPadding: EdgeInsets.symmetric(horizontal: 16.w),
              labelColor: const Color(0xFFFF6B6B),
              unselectedLabelColor: Colors.grey[600],
              labelStyle: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
              ),
              unselectedLabelStyle: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.normal,
              ),
              indicatorColor: const Color(0xFFFF6B6B),
              indicatorWeight: 3,
              tabs: _tabLabels.map((label) => Tab(text: label)).toList(),
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: List.generate(
          _tabLabels.length,
          (index) => _buildOrderList(index),
        ),
      ),
    );
  }

  Widget _buildOrderList(int tabIndex) {
    // 显示加载状态
    if (_isLoading) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    final orders = _getOrdersByStatus(tabIndex);

    if (orders.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.inbox_outlined,
              size: 64.sp,
              color: Colors.grey[400],
            ),
            SizedBox(height: 16.h),
            Text(
              '暂无订单',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(12.w),
      itemCount: orders.length,
      itemBuilder: (context, index) {
        final order = orders[index];
        return _buildOrderCard(order);
      },
    );
  }

  Widget _buildOrderCard(Map<String, dynamic> order) {
    final statusInfo = _getStatusInfo(order['status'] ?? 'pending');

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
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
          // 顶部：订单编号和状态
          Container(
            padding: EdgeInsets.all(12.w),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.vertical(top: Radius.circular(12.r)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  order['order_id'] ?? '未知订单',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[700],
                    fontWeight: FontWeight.w500,
                  ),
                ),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: statusInfo['color'].withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                  child: Text(
                    statusInfo['text'],
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: statusInfo['color'],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),

          // 订单信息
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 顾客信息
                Row(
                  children: [
                    Icon(Icons.person_outline,
                        size: 20.sp, color: Colors.grey[600]),
                    SizedBox(width: 8.w),
                    Text(
                      order['customer_name'] ?? '匿名用户',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Text(
                      order['customer_phone'] ?? '未提供',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 12.h),

                // 预约时间
                Row(
                  children: [
                    Icon(Icons.access_time,
                        size: 20.sp, color: Colors.grey[600]),
                    SizedBox(width: 8.w),
                    Text(
                      '${order['booking_date'] ?? ''} ${order['booking_time'] ?? ''}',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),

                SizedBox(height: 12.h),

                // 用餐人数
                Row(
                  children: [
                    Icon(Icons.people_outline,
                        size: 20.sp, color: Colors.grey[600]),
                    SizedBox(width: 8.w),
                    Text(
                      '${order['guest_count'] ?? 0}人',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),

                // 菜品预览（如果有）
                if (order['dishes'] != null &&
                    (order['dishes'] as List).isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 菜品列表（最多显示3个）
                      ...(order['dishes'] as List).take(3).map((dish) {
                        return Container(
                          width: 60.w,
                          margin: EdgeInsets.only(right: 12.w),
                          child: Column(
                            children: [
                              // 菜品图标
                              Container(
                                width: 50.w,
                                height: 50.w,
                                decoration: BoxDecoration(
                                  color: Colors.grey[300],
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Icon(
                                  Icons.restaurant,
                                  size: 24.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                              SizedBox(height: 4.h),
                              // 菜品名称
                              Text(
                                dish['dish_name'] ?? '',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.grey[800],
                                ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                textAlign: TextAlign.center,
                              ),
                              // 数量
                              Text(
                                '× ${dish['quantity'] ?? 1} 份',
                                style: TextStyle(
                                  fontSize: 10.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),

                      // 显示还有更多菜品
                      if ((order['dishes'] as List).length > 3)
                        Container(
                          width: 60.w,
                          child: Column(
                            children: [
                              Container(
                                width: 50.w,
                                height: 50.w,
                                decoration: BoxDecoration(
                                  color: Colors.grey[200],
                                  borderRadius: BorderRadius.circular(8.r),
                                ),
                                child: Center(
                                  child: Text(
                                    '+${(order['dishes'] as List).length - 3}',
                                    style: TextStyle(
                                      fontSize: 16.sp,
                                      fontWeight: FontWeight.w600,
                                      color: Colors.grey[700],
                                    ),
                                  ),
                                ),
                              ),
                              SizedBox(height: 4.h),
                              Text(
                                '更多',
                                style: TextStyle(
                                  fontSize: 11.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],

                // 备注（如果有）
                if ((order['note'] ?? '').toString().isNotEmpty) ...[
                  SizedBox(height: 12.h),
                  Container(
                    padding: EdgeInsets.all(12.w),
                    decoration: BoxDecoration(
                      color: Colors.orange[50],
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.note_outlined,
                            size: 16.sp, color: Colors.orange[700]),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            order['note'] ?? '',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.orange[900],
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

          // 操作按钮
          Container(
            padding: EdgeInsets.fromLTRB(16.w, 0, 16.w, 16.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // 查看详情按钮
                OutlinedButton(
                  onPressed: () => _viewOrderDetail(order),
                  style: OutlinedButton.styleFrom(
                    side: BorderSide(color: Colors.grey[300]!),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  ),
                  child: Text(
                    '查看详情',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.black87,
                    ),
                  ),
                ),

                // 待确认状态显示操作按钮
                if (order['status'] == 'pending') ...[
                  SizedBox(width: 8.w),
                  OutlinedButton(
                    onPressed: () =>
                        _rejectOrder(order['id'], order['order_id']),
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: Color(0xFFFF5252)),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    ),
                    child: Text(
                      '拒绝',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: const Color(0xFFFF5252),
                      ),
                    ),
                  ),
                  SizedBox(width: 8.w),
                  ElevatedButton(
                    onPressed: () =>
                        _confirmOrder(order['id'], order['order_id']),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFF4CAF50),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                      elevation: 0,
                    ),
                    child: Text(
                      '确认',
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.white,
                      ),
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
}

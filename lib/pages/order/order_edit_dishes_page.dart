import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'order_select_dish_page.dart';

class OrderEditDishesPage extends StatefulWidget {
  final Map<String, dynamic> order;
  final List<Map<String, dynamic>> dishes;

  const OrderEditDishesPage({
    super.key,
    required this.order,
    required this.dishes,
  });

  @override
  State<OrderEditDishesPage> createState() => _OrderEditDishesPageState();
}

class _OrderEditDishesPageState extends State<OrderEditDishesPage> {
  late List<Map<String, dynamic>> _currentDishes;
  List<Map<String, dynamic>> _replacements = [];
  final TextEditingController _reasonController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _currentDishes =
        List.from(widget.dishes.map((dish) => Map<String, dynamic>.from(dish)));
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  void _incrementQuantity(int index) {
    setState(() {
      _currentDishes[index]['quantity'] =
          (_currentDishes[index]['quantity'] ?? 1) + 1;
    });
  }

  void _decrementQuantity(int index) {
    setState(() {
      final currentQty = _currentDishes[index]['quantity'] ?? 1;
      if (currentQty > 1) {
        _currentDishes[index]['quantity'] = currentQty - 1;
      }
    });
  }

  void _deleteDish(int index) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('请通过换菜功能替换为其他菜品，或直接取消修改'),
        backgroundColor: Colors.orange,
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  Future<void> _replaceDish(int index) async {
    final selectedDish = await Navigator.push<Map<String, dynamic>>(
      context,
      MaterialPageRoute(
        builder: (context) => OrderSelectDishPage(
          restaurantId: widget.order['restaurant_id'],
        ),
      ),
    );

    if (selectedDish != null) {
      final oldDishId = _currentDishes[index]['dish_id'];
      final oldDishName = _currentDishes[index]['dish_name'] ?? '';
      final newDishId = selectedDish['id'];
      final newDishName = selectedDish['name'] ?? '';
      final quantity = _currentDishes[index]['quantity'] ?? 1;

      setState(() {
        // 更新当前显示的菜品
        _currentDishes[index] = {
          'dish_id': selectedDish['id'],
          'dish_name': selectedDish['name'],
          'price': selectedDish['price'],
          'quantity': quantity,
          'image_url': selectedDish['image_url'],
        };

        // 记录换菜操作
        _replacements.add({
          'old_dish_id': oldDishId,
          'new_dish_id': newDishId,
          'quantity': quantity,
          'old_dish_name': oldDishName,
          'new_dish_name': newDishName,
        });
      });
    }
  }

  String _getDisplayPrice(Map<String, dynamic> dish) {
    final price = dish['price'] ?? dish['unit_price'] ?? 0;
    if (price is String) {
      return double.tryParse(price)?.toStringAsFixed(2) ?? '0.00';
    }
    return price.toStringAsFixed(2);
  }

  void _confirmModification() {
    if (_replacements.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('请至少替换一个菜品'),
          backgroundColor: Colors.orange,
          behavior: SnackBarBehavior.floating,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
        ),
      );
      return;
    }

    Navigator.pop(context, {
      'replacements': _replacements
          .map((r) => {
                'old_dish_id': r['old_dish_id'],
                'new_dish_id': r['new_dish_id'],
                'quantity': r['quantity'],
              })
          .toList(),
      'reason': _reasonController.text.trim(),
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          '编辑菜品',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              child: Column(
                children: [
                  Container(
                    margin: EdgeInsets.all(16.w),
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(12.r),
                      border: Border.all(color: Colors.blue[200]!),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.receipt_long_rounded,
                          size: 20.sp,
                          color: Colors.blue[700],
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: Text(
                            '订单：${widget.order['order_id'] ?? ''}',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: Colors.blue[900],
                              fontWeight: FontWeight.w600,
                              fontFamily: 'monospace',
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    itemCount: _currentDishes.length,
                    itemBuilder: (context, index) {
                      final dish = _currentDishes[index];
                      return Container(
                        margin: EdgeInsets.only(bottom: 12.h),
                        padding: EdgeInsets.all(16.w),
                        decoration: BoxDecoration(
                          color: (dish['is_deleted'] == true)
                              ? Colors.grey[50]
                              : Colors.white,
                          borderRadius: BorderRadius.circular(12.r),
                          border: (dish['is_deleted'] == true)
                              ? Border.all(color: Colors.grey[300]!, width: 1)
                              : null,
                          boxShadow: (dish['is_deleted'] == true)
                              ? []
                              : [
                                  BoxShadow(
                                    color: Colors.black.withOpacity(0.05),
                                    blurRadius: 8,
                                    offset: const Offset(0, 2),
                                  ),
                                ],
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(8.r),
                                  child: Container(
                                    width: 60.w,
                                    height: 60.w,
                                    color: Colors.grey[100],
                                    child: dish['image_url'] != null &&
                                            dish['image_url']
                                                .toString()
                                                .isNotEmpty
                                        ? Image.network(
                                            dish['image_url'],
                                            fit: BoxFit.cover,
                                            errorBuilder:
                                                (context, error, stackTrace) {
                                              return Icon(
                                                Icons.restaurant,
                                                size: 30.sp,
                                                color: Colors.grey[400],
                                              );
                                            },
                                          )
                                        : Icon(
                                            Icons.restaurant,
                                            size: 30.sp,
                                            color: Colors.grey[400],
                                          ),
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(
                                              dish['dish_name'] ?? '',
                                              style: TextStyle(
                                                fontSize: 16.sp,
                                                fontWeight: FontWeight.w600,
                                                color:
                                                    (dish['is_deleted'] == true)
                                                        ? Colors.grey[500]
                                                        : Colors.black87,
                                                decoration:
                                                    (dish['is_deleted'] == true)
                                                        ? TextDecoration
                                                            .lineThrough
                                                        : null,
                                              ),
                                            ),
                                          ),
                                          if (dish['is_deleted'] == true)
                                            Container(
                                              padding: EdgeInsets.symmetric(
                                                  horizontal: 8.w,
                                                  vertical: 2.h),
                                              decoration: BoxDecoration(
                                                color: Colors.grey[200],
                                                borderRadius:
                                                    BorderRadius.circular(12.r),
                                              ),
                                              child: Text(
                                                '已退菜',
                                                style: TextStyle(
                                                  fontSize: 12.sp,
                                                  color: Colors.grey[600],
                                                  fontWeight: FontWeight.w500,
                                                ),
                                              ),
                                            ),
                                        ],
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        '¥${_getDisplayPrice(dish)}',
                                        style: TextStyle(
                                          fontSize: 15.sp,
                                          color: (dish['is_deleted'] == true)
                                              ? Colors.grey[400]
                                              : Colors.orange[700],
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                            SizedBox(height: 12.h),
                            if (dish['is_deleted'] != true)
                              Row(
                                children: [
                                  Container(
                                    decoration: BoxDecoration(
                                      border:
                                          Border.all(color: Colors.grey[300]!),
                                      borderRadius: BorderRadius.circular(8.r),
                                    ),
                                    child: Row(
                                      children: [
                                        InkWell(
                                          onTap: () =>
                                              _decrementQuantity(index),
                                          child: Container(
                                            padding: EdgeInsets.all(8.w),
                                            child: Icon(
                                              Icons.remove,
                                              size: 18.sp,
                                              color: Colors.grey[700],
                                            ),
                                          ),
                                        ),
                                        Container(
                                          padding: EdgeInsets.symmetric(
                                              horizontal: 16.w),
                                          child: Text(
                                            '${dish['quantity'] ?? 1}',
                                            style: TextStyle(
                                              fontSize: 15.sp,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ),
                                        InkWell(
                                          onTap: () =>
                                              _incrementQuantity(index),
                                          child: Container(
                                            padding: EdgeInsets.all(8.w),
                                            child: Icon(
                                              Icons.add,
                                              size: 18.sp,
                                              color: Colors.grey[700],
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  SizedBox(width: 12.w),
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      onPressed: () => _replaceDish(index),
                                      icon: Icon(
                                        Icons.swap_horiz,
                                        size: 18.sp,
                                      ),
                                      label: Text(
                                        '换菜',
                                        style: TextStyle(fontSize: 14.sp),
                                      ),
                                      style: OutlinedButton.styleFrom(
                                        foregroundColor: Colors.blue[700],
                                        side: BorderSide(
                                            color: Colors.blue[300]!),
                                        padding: EdgeInsets.symmetric(
                                            vertical: 10.h),
                                        shape: RoundedRectangleBorder(
                                          borderRadius:
                                              BorderRadius.circular(8.r),
                                        ),
                                      ),
                                    ),
                                  ),
                                  SizedBox(width: 8.w),
                                  OutlinedButton.icon(
                                    onPressed: () => _deleteDish(index),
                                    icon: Icon(
                                      Icons.delete_outline,
                                      size: 18.sp,
                                    ),
                                    label: Text(
                                      '退菜',
                                      style: TextStyle(fontSize: 14.sp),
                                    ),
                                    style: OutlinedButton.styleFrom(
                                      foregroundColor: Colors.red[700],
                                      side: BorderSide(color: Colors.red[300]!),
                                      padding: EdgeInsets.symmetric(
                                        horizontal: 12.w,
                                        vertical: 10.h,
                                      ),
                                      shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(8.r),
                                      ),
                                    ),
                                  ),
                                ],
                              )
                            else
                              Container(
                                padding: EdgeInsets.symmetric(vertical: 8.h),
                                child: Row(
                                  children: [
                                    Icon(
                                      Icons.block,
                                      size: 16.sp,
                                      color: Colors.grey[500],
                                    ),
                                    SizedBox(width: 8.w),
                                    Text(
                                      '已退菜（不可编辑）',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.grey[600],
                                        fontStyle: FontStyle.italic,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                          ],
                        ),
                      );
                    },
                  ),
                  SizedBox(height: 16.h),
                ],
              ),
            ),
          ),
          Container(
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
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '修改原因（可选）',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.grey[700],
                  ),
                ),
                SizedBox(height: 8.h),
                TextField(
                  controller: _reasonController,
                  maxLines: 3,
                  decoration: InputDecoration(
                    hintText: '商家备注：缺货，已与顾客协商',
                    hintStyle: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[400],
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8.r),
                      borderSide:
                          BorderSide(color: Colors.blue[400]!, width: 2),
                    ),
                    contentPadding: EdgeInsets.all(12.w),
                    filled: true,
                    fillColor: Colors.grey[50],
                  ),
                  style: TextStyle(fontSize: 14.sp),
                ),
                SizedBox(height: 16.h),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(context),
                        style: OutlinedButton.styleFrom(
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          side: BorderSide(color: Colors.grey[300]!),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.grey[700],
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _confirmModification,
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.blue[600],
                          padding: EdgeInsets.symmetric(vertical: 14.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          elevation: 0,
                        ),
                        child: Text(
                          '确认修改',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.white,
                          ),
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
}

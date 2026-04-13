import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../services/dish_service.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';

class OrderAddDishPage extends StatefulWidget {
  final int reservationId;
  final String orderId;

  const OrderAddDishPage({
    super.key,
    required this.reservationId,
    required this.orderId,
  });

  @override
  State<OrderAddDishPage> createState() => _OrderAddDishPageState();
}

class _OrderAddDishPageState extends State<OrderAddDishPage> {
  final DishService _dishService = DishService();
  final ApiService _apiService = ApiService();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _allDishes = [];
  String? _selectedCategoryId;
  bool _isLoading = true;
  bool _isSubmitting = false;

  // 选中的菜品ID
  Set<int> _selectedDishIds = {};

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
    });

    try {
      final data = await _dishService.getDishesWithCategories();

      setState(() {
        final categoriesRaw = data['categories'] as List? ?? [];
        _categories = categoriesRaw.map((item) {
          if (item is Map<String, dynamic>) return item;
          if (item is Map) return Map<String, dynamic>.from(item);
          return <String, dynamic>{};
        }).toList();

        final dishesRaw = data['dishes'] as List? ?? [];
        _allDishes = dishesRaw.map((item) {
          if (item is Map<String, dynamic>) return item;
          if (item is Map) return Map<String, dynamic>.from(item);
          return <String, dynamic>{};
        }).toList();

        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加载菜品失败：$e')),
        );
      }
    }
  }

  // 当前分类下可选择的菜品（只显示审核通过且上架的）
  List<Map<String, dynamic>> get _filteredDishes {
    final availableDishes = _allDishes.where((dish) {
      final auditStatus = dish['audit_status'];
      final saleStatus = dish['sale_status'];
      return auditStatus == 'approved' && saleStatus == 'on_sale';
    }).toList();

    if (_selectedCategoryId == null || _selectedCategoryId == '0') {
      return availableDishes;
    }

    return availableDishes.where((dish) {
      return dish['category_id']?.toString() == _selectedCategoryId;
    }).toList();
  }

  Future<void> _onConfirm() async {
    if (_selectedDishIds.isEmpty || _isSubmitting) return;

    setState(() {
      _isSubmitting = true;
    });

    try {
      final selectedDishes = _allDishes.where((dish) {
        final dishId = dish['id'] as int?;
        return dishId != null && _selectedDishIds.contains(dishId);
      }).toList();

      for (final dish in selectedDishes) {
        final dishId = dish['id'] as int?;
        if (dishId == null) continue;
        await _addDishToReservation(
          dishId: dishId,
          dishName: dish['name']?.toString(),
        );
      }

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              Text('已为订单 ${widget.orderId} 添加 ${_selectedDishIds.length} 道菜品'),
        ),
      );

      Navigator.pop(context, true);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('加菜失败：$e')),
        );
      }
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  Future<void> _addDishToReservation({
    required int dishId,
    String? dishName,
  }) async {
    final response = await _apiService.post(
      ApiConfig.merchantAddDishes,
      data: {
        'reservation_id': widget.reservationId,
        'dish_id': dishId,
        'quantity': 1,
      },
    );

    final data = response.data;
    bool isSuccess = false;
    if (data is Map<String, dynamic>) {
      if (data.containsKey('success') || data.containsKey('code')) {
        isSuccess = (data['success'] == true) || (data['code'] == 200);
      } else {
        isSuccess = response.statusCode == 200;
      }
    } else {
      isSuccess = response.statusCode == 200;
    }

    if (!isSuccess) {
      final message =
          (data is Map<String, dynamic>) ? (data['message'] ?? '添加失败') : '添加失败';
      throw Exception(message.toString());
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          '选择加菜2',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Container(
                  width: double.infinity,
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  color: Colors.grey[100],
                  child: Text(
                    '为订单 ${widget.orderId} 选择要加的菜品（只显示已上架的菜品）',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[700],
                    ),
                  ),
                ),
                Expanded(
                  child: Row(
                    children: [
                      _buildCategoryList(),
                      Expanded(child: _buildDishList()),
                    ],
                  ),
                ),
                _buildBottomBar(),
              ],
            ),
    );
  }

  Widget _buildCategoryList() {
    return Container(
      width: 100.w,
      decoration: BoxDecoration(
        color: Colors.grey[50],
        border: Border(
          right: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: ListView.builder(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final categoryId = category['id']?.toString();
          final isSelected = _selectedCategoryId == categoryId ||
              (_selectedCategoryId == null && index == 0);

          final availableDishes = _allDishes.where((d) {
            final auditStatus = d['audit_status'];
            final saleStatus = d['sale_status'];
            return auditStatus == 'approved' && saleStatus == 'on_sale';
          });
          final dishCount = categoryId == '0' || categoryId == null
              ? availableDishes.length
              : availableDishes
                  .where((d) => d['category_id']?.toString() == categoryId)
                  .length;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategoryId = categoryId;
              });
            },
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.transparent,
                border: Border(
                  left: BorderSide(
                    color: isSelected
                        ? const Color(0xFFFF6B35)
                        : Colors.transparent,
                    width: 3,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category['name'] ?? '全部',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color:
                          isSelected ? const Color(0xFFFF6B35) : Colors.black87,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    '$dishCount个',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDishList() {
    final dishes = _filteredDishes;

    if (dishes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant_menu,
              size: 48.sp,
              color: Colors.grey[300],
            ),
            SizedBox(height: 12.h),
            Text(
              '该分类下暂无可加的菜品',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(12.w),
      itemCount: dishes.length,
      itemBuilder: (context, index) {
        final dish = dishes[index];
        final dishId = dish['id'] as int?;
        final isSelected = dishId != null && _selectedDishIds.contains(dishId);

        return GestureDetector(
          onTap: () {
            if (dishId != null) {
              setState(() {
                if (isSelected) {
                  _selectedDishIds.remove(dishId);
                } else {
                  _selectedDishIds.add(dishId);
                }
              });
            }
          },
          child: Container(
            margin: EdgeInsets.only(bottom: 10.h),
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFFFF6B35).withOpacity(0.05)
                  : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[200]!,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 22.w,
                  height: 22.w,
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFFF6B35) : Colors.white,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFFF6B35)
                          : Colors.grey[300]!,
                      width: 1.5,
                    ),
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          size: 14.sp,
                          color: Colors.white,
                        )
                      : null,
                ),
                SizedBox(width: 10.w),
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    width: 50.w,
                    height: 50.w,
                    color: Colors.grey[200],
                    child: dish['thumbnail_image'] != null
                        ? Image.network(
                            dish['thumbnail_image'],
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.restaurant,
                                size: 24.sp,
                                color: Colors.grey[400],
                              );
                            },
                          )
                        : Icon(
                            Icons.restaurant,
                            size: 24.sp,
                            color: Colors.grey[400],
                          ),
                  ),
                ),
                SizedBox(width: 10.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dish['name'] ?? '未知菜品',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '¥${dish['price'] ?? 0}',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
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
      child: SafeArea(
        child: Row(
          children: [
            if (_selectedDishIds.isNotEmpty)
              Text(
                '已选 ${_selectedDishIds.length} 道',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: const Color(0xFFFF6B35),
                  fontWeight: FontWeight.w500,
                ),
              ),
            const Spacer(),
            SizedBox(
              width: 140.w,
              height: 44.h,
              child: ElevatedButton(
                onPressed: _selectedDishIds.isEmpty || _isSubmitting
                    ? null
                    : _onConfirm,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  disabledBackgroundColor: Colors.grey[300],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  _selectedDishIds.isEmpty
                      ? '请选择菜品'
                      : (_isSubmitting ? '提交中...' : '确认加菜'),
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/dish_service.dart';

/// 活动菜品选择页面
/// 从餐厅现有菜品中多选，返回选中的菜品列表
class ActivityDishSelectPage extends StatefulWidget {
  /// 已选中的菜品（包含id、quantity等完整数据，用于回显）
  final List<Map<String, dynamic>> alreadySelectedDishes;

  const ActivityDishSelectPage({
    super.key,
    this.alreadySelectedDishes = const [],
  });

  @override
  State<ActivityDishSelectPage> createState() => _ActivityDishSelectPageState();
}

class _ActivityDishSelectPageState extends State<ActivityDishSelectPage> {
  final DishService _dishService = DishService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _dishes = [];
  List<Map<String, dynamic>> _categories = [];
  String? _selectedCategory;
  final TextEditingController _searchController = TextEditingController();

  // 多选：已选中的菜品列表
  final List<Map<String, dynamic>> _selectedDishes = [];

  @override
  void initState() {
    super.initState();
    // 预填充已添加的菜品（带数量）
    for (final dish in widget.alreadySelectedDishes) {
      _selectedDishes.add(Map<String, dynamic>.from(dish));
    }
    _loadMenu();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadMenu() async {
    setState(() => _isLoading = true);

    try {
      final data = await _dishService.getDishesWithCategories(
        categoryId: _selectedCategory,
        keyword: _searchController.text.trim().isEmpty
            ? null
            : _searchController.text.trim(),
      );

      final categoriesList =
          List<Map<String, dynamic>>.from(data['categories'] ?? []);
      final dishesList = List<Map<String, dynamic>>.from(data['dishes'] ?? []);

      setState(() {
        _dishes = dishesList
            .map((dish) => {
                  'id': dish['id'].toString(),
                  'name': dish['name'],
                  'price':
                      double.tryParse(dish['price']?.toString() ?? '0') ?? 0.0,
                  'category_id': dish['category_id'],
                  'category_name': dish['category_name'] ?? '',
                  'description': dish['description'] ?? '',
                  'image_url': dish['image_url'] ?? '',
                  'thumbnail_image': dish['thumbnail_image'] ?? '',
                  'is_available': dish['is_available'] ?? true,
                })
            .toList();

        _categories = [
          {'id': null, 'name': '全部'},
          ...categoriesList.map((cat) => {
                'id': cat['id']?.toString(),
                'name': cat['name'] ?? '',
              }),
        ];

        // 将预填充的已选菜品与完整菜品数据合并（补充name/price等字段）
        for (int i = 0; i < _selectedDishes.length; i++) {
          final selId = _selectedDishes[i]['id']?.toString();
          final fullDish = _dishes.firstWhere(
            (d) => d['id'] == selId,
            orElse: () => {},
          );
          if (fullDish.isNotEmpty) {
            final qty = _selectedDishes[i]['quantity'] ?? 1;
            _selectedDishes[i] = Map<String, dynamic>.from(fullDish);
            _selectedDishes[i]['quantity'] = qty;
          }
        }

        _isLoading = false;
      });
    } catch (e) {
      print('❌ [活动菜品选择] 加载菜单失败: $e');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('加载菜单失败: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  bool _isDishSelected(Map<String, dynamic> dish) {
    return _selectedDishes.any((d) => d['id'] == dish['id']);
  }

  void _toggleDish(Map<String, dynamic> dish) {
    setState(() {
      final index = _selectedDishes.indexWhere((d) => d['id'] == dish['id']);
      if (index >= 0) {
        _selectedDishes.removeAt(index);
      } else {
        final d = Map<String, dynamic>.from(dish);
        d['quantity'] = 1;
        _selectedDishes.add(d);
      }
    });
  }

  int _getDishQuantity(String dishId) {
    final d = _selectedDishes.firstWhere(
      (d) => d['id'] == dishId,
      orElse: () => {},
    );
    return (d['quantity'] as int?) ?? 0;
  }

  void _updateDishQuantity(String dishId, int delta) {
    setState(() {
      final index = _selectedDishes.indexWhere((d) => d['id'] == dishId);
      if (index >= 0) {
        final newQty =
            ((_selectedDishes[index]['quantity'] as int?) ?? 1) + delta;
        if (newQty <= 0) {
          _selectedDishes.removeAt(index);
        } else {
          _selectedDishes[index]['quantity'] = newQty;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          '选择活动菜品',
          style: TextStyle(fontSize: 18.sp, fontWeight: FontWeight.w600),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          if (_selectedDishes.isNotEmpty)
            Center(
              child: Padding(
                padding: EdgeInsets.only(right: 16.w),
                child: Text(
                  '已选 ${_selectedDishes.length}',
                  style: TextStyle(
                    color: Colors.green,
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
        ],
      ),
      body: Column(
        children: [
          // 搜索框
          Container(
            color: Colors.white,
            padding: EdgeInsets.all(16.w),
            child: TextField(
              controller: _searchController,
              onChanged: (value) => _loadMenu(),
              decoration: InputDecoration(
                hintText: '搜索菜品名称',
                hintStyle: TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
                prefixIcon: Icon(Icons.search, color: Colors.grey[400]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.r),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.r),
                  borderSide: BorderSide(color: Colors.green, width: 2),
                ),
                contentPadding: EdgeInsets.symmetric(
                  horizontal: 16.w,
                  vertical: 12.h,
                ),
                filled: true,
                fillColor: Colors.grey[50],
              ),
              style: TextStyle(fontSize: 14.sp),
            ),
          ),
          Divider(height: 1, color: Colors.grey[200]),

          // 主体布局：左边分类，右边菜品
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    children: [
                      // 左侧分类列表
                      Container(
                        width: 90.w,
                        color: Colors.grey[100],
                        child: ListView.builder(
                          itemCount: _categories.length,
                          itemBuilder: (context, index) {
                            final category = _categories[index];
                            final isSelected =
                                _selectedCategory == category['id'];

                            return InkWell(
                              onTap: () {
                                setState(() {
                                  _selectedCategory =
                                      isSelected ? null : category['id'];
                                });
                                _loadMenu();
                              },
                              child: Container(
                                padding: EdgeInsets.symmetric(
                                  horizontal: 12.w,
                                  vertical: 16.h,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.transparent,
                                  border: Border(
                                    right: BorderSide(
                                      color: isSelected
                                          ? Colors.green
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  category['name'] ?? '',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? Colors.green
                                        : Colors.black87,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                      ),

                      // 右侧菜品列表
                      Expanded(
                        child: Container(
                          color: Colors.white,
                          child: _dishes.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.restaurant,
                                          size: 64.sp, color: Colors.grey[300]),
                                      SizedBox(height: 16.h),
                                      Text(
                                        '暂无菜品',
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          color: Colors.grey[400],
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.builder(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 12.w,
                                    vertical: 8.h,
                                  ),
                                  itemCount: _dishes.length,
                                  itemBuilder: (context, index) {
                                    final dish = _dishes[index];
                                    final isAvailable =
                                        dish['is_available'] ?? true;
                                    final price = double.tryParse(
                                            dish['price']?.toString() ?? '0') ??
                                        0.0;
                                    final selected = _isDishSelected(dish);

                                    final qty = _getDishQuantity(dish['id']);

                                    return Container(
                                      margin: EdgeInsets.only(bottom: 8.h),
                                      child: InkWell(
                                        onTap: isAvailable
                                            ? () => _toggleDish(dish)
                                            : null,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: selected
                                                ? Colors.green.shade50
                                                : Colors.transparent,
                                            border: Border.all(
                                              color: selected
                                                  ? Colors.green
                                                  : Colors.grey.shade200,
                                              width: selected ? 1.5 : 1,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(8.r),
                                          ),
                                          padding: EdgeInsets.all(10.w),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  // 菜品图片占位
                                                  Container(
                                                    width: 60.w,
                                                    height: 60.w,
                                                    decoration: BoxDecoration(
                                                      color: Colors.grey[200],
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              8.r),
                                                    ),
                                                    child: Icon(
                                                      Icons.restaurant,
                                                      size: 26.sp,
                                                      color: Colors.grey[400],
                                                    ),
                                                  ),
                                                  SizedBox(width: 10.w),

                                                  // 菜品信息
                                                  Expanded(
                                                    child: Column(
                                                      crossAxisAlignment:
                                                          CrossAxisAlignment
                                                              .start,
                                                      children: [
                                                        Text(
                                                          dish['name'] ?? '',
                                                          style: TextStyle(
                                                            fontSize: 14.sp,
                                                            fontWeight:
                                                                FontWeight.w500,
                                                            color: isAvailable
                                                                ? Colors.black87
                                                                : Colors
                                                                    .grey[400],
                                                          ),
                                                          maxLines: 1,
                                                          overflow: TextOverflow
                                                              .ellipsis,
                                                        ),
                                                        if (dish['description'] !=
                                                                null &&
                                                            dish['description']
                                                                .toString()
                                                                .isNotEmpty) ...[
                                                          SizedBox(height: 2.h),
                                                          Text(
                                                            dish['description'],
                                                            style: TextStyle(
                                                              fontSize: 11.sp,
                                                              color: Colors
                                                                  .grey[500],
                                                            ),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                        ],
                                                        SizedBox(height: 4.h),
                                                        Row(
                                                          children: [
                                                            Text(
                                                              '¥${price.toStringAsFixed(2)}',
                                                              style: TextStyle(
                                                                fontSize: 15.sp,
                                                                color: isAvailable
                                                                    ? Colors.orange[
                                                                        700]
                                                                    : Colors.grey[
                                                                        400],
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                            if (!isAvailable) ...[
                                                              SizedBox(
                                                                  width: 8.w),
                                                              Container(
                                                                padding: EdgeInsets
                                                                    .symmetric(
                                                                  horizontal:
                                                                      6.w,
                                                                  vertical: 2.h,
                                                                ),
                                                                decoration:
                                                                    BoxDecoration(
                                                                  color: Colors
                                                                      .red[50],
                                                                  borderRadius:
                                                                      BorderRadius
                                                                          .circular(
                                                                              4.r),
                                                                ),
                                                                child: Text(
                                                                  '已下架',
                                                                  style:
                                                                      TextStyle(
                                                                    fontSize:
                                                                        10.sp,
                                                                    color: Colors
                                                                            .red[
                                                                        400],
                                                                  ),
                                                                ),
                                                              ),
                                                            ],
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              // 数量选择器（选中后显示在右下角）
                                              if (selected)
                                                Align(
                                                  alignment:
                                                      Alignment.centerRight,
                                                  child: Padding(
                                                    padding: EdgeInsets.only(
                                                        top: 6.h),
                                                    child: Container(
                                                      decoration: BoxDecoration(
                                                        color: Colors.white,
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(20.r),
                                                        border: Border.all(
                                                            color: Colors.green
                                                                .shade200),
                                                      ),
                                                      child: Row(
                                                        mainAxisSize:
                                                            MainAxisSize.min,
                                                        children: [
                                                          // 减号
                                                          InkWell(
                                                            onTap: () =>
                                                                _updateDishQuantity(
                                                                    dish['id'],
                                                                    -1),
                                                            child: Container(
                                                              width: 28.w,
                                                              height: 28.w,
                                                              alignment:
                                                                  Alignment
                                                                      .center,
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: Colors
                                                                    .green
                                                                    .shade50,
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .only(
                                                                  topLeft: Radius
                                                                      .circular(
                                                                          20.r),
                                                                  bottomLeft: Radius
                                                                      .circular(
                                                                          20.r),
                                                                ),
                                                              ),
                                                              child: Icon(
                                                                  Icons.remove,
                                                                  size: 16.w,
                                                                  color: Colors
                                                                      .green),
                                                            ),
                                                          ),
                                                          // 数量
                                                          Container(
                                                            width: 32.w,
                                                            alignment: Alignment
                                                                .center,
                                                            child: Text(
                                                              '$qty',
                                                              style: TextStyle(
                                                                fontSize: 14.sp,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                                color: Colors
                                                                    .green,
                                                              ),
                                                            ),
                                                          ),
                                                          // 加号
                                                          InkWell(
                                                            onTap: () =>
                                                                _updateDishQuantity(
                                                                    dish['id'],
                                                                    1),
                                                            child: Container(
                                                              width: 28.w,
                                                              height: 28.w,
                                                              alignment:
                                                                  Alignment
                                                                      .center,
                                                              decoration:
                                                                  BoxDecoration(
                                                                color: Colors
                                                                    .green,
                                                                borderRadius:
                                                                    BorderRadius
                                                                        .only(
                                                                  topRight: Radius
                                                                      .circular(
                                                                          20.r),
                                                                  bottomRight: Radius
                                                                      .circular(
                                                                          20.r),
                                                                ),
                                                              ),
                                                              child: Icon(
                                                                  Icons.add,
                                                                  size: 16.w,
                                                                  color: Colors
                                                                      .white),
                                                            ),
                                                          ),
                                                        ],
                                                      ),
                                                    ),
                                                  ),
                                                )
                                              else if (isAvailable)
                                                // 未选中时显示加号按钮（右下角）
                                                Align(
                                                  alignment:
                                                      Alignment.centerRight,
                                                  child: Padding(
                                                    padding: EdgeInsets.only(
                                                        top: 6.h),
                                                    child: Container(
                                                      width: 28.w,
                                                      height: 28.w,
                                                      decoration: BoxDecoration(
                                                        color: Colors.green,
                                                        shape: BoxShape.circle,
                                                      ),
                                                      child: Icon(Icons.add,
                                                          size: 16.w,
                                                          color: Colors.white),
                                                    ),
                                                  ),
                                                ),
                                            ],
                                          ),
                                        ),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ),
                    ],
                  ),
          ),

          // 底部确认按钮
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  offset: const Offset(0, -2),
                  blurRadius: 4,
                ),
              ],
            ),
            child: SafeArea(
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        side: BorderSide(color: Colors.grey[400]!),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style:
                            TextStyle(fontSize: 16.sp, color: Colors.grey[700]),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    flex: 2,
                    child: ElevatedButton(
                      onPressed: _selectedDishes.isNotEmpty
                          ? () => Navigator.pop(context, _selectedDishes)
                          : null,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: _selectedDishes.isNotEmpty
                            ? Colors.green
                            : Colors.grey[300],
                        foregroundColor: Colors.white,
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: Text(
                        _selectedDishes.isEmpty
                            ? '请选择菜品'
                            : '确认添加（${_selectedDishes.length}道）',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

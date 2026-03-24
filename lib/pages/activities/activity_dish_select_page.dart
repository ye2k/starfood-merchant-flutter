import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/dish_service.dart';
import '../../widgets/weight_items_dialog.dart';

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
                  'weight_grams': dish['weight_grams'],
                  'weight_items': dish['weight_items'],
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

  Widget _buildQtyControl(String dishId, int qty) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(20.r),
        border: Border.all(color: Colors.green.shade200),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          InkWell(
            onTap: () => _updateDishQuantity(dishId, -1),
            child: Container(
              width: 26.w,
              height: 26.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(20.r),
                  bottomLeft: Radius.circular(20.r),
                ),
              ),
              child: Icon(Icons.remove, size: 14.w, color: Colors.green),
            ),
          ),
          Container(
            width: 28.w,
            alignment: Alignment.center,
            child: Text(
              '$qty',
              style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w700,
                  color: Colors.green),
            ),
          ),
          InkWell(
            onTap: () => _updateDishQuantity(dishId, 1),
            child: Container(
              width: 26.w,
              height: 26.w,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.green,
                borderRadius: BorderRadius.only(
                  topRight: Radius.circular(20.r),
                  bottomRight: Radius.circular(20.r),
                ),
              ),
              child: Icon(Icons.add, size: 14.w, color: Colors.white),
            ),
          ),
        ],
      ),
    );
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

                                    final imgUrl = (dish['thumbnail_image'] ??
                                            dish['image_url'] ??
                                            '')
                                        .toString();

                                    return GestureDetector(
                                      onTap: isAvailable
                                          ? () => _toggleDish(dish)
                                          : null,
                                      child: Container(
                                        margin: EdgeInsets.only(bottom: 10.h),
                                        decoration: BoxDecoration(
                                          color: Colors.white,
                                          borderRadius:
                                              BorderRadius.circular(10.r),
                                          border: Border.all(
                                            color: selected
                                                ? Colors.green
                                                : Colors.grey.shade100,
                                            width: selected ? 1.5 : 1,
                                          ),
                                          boxShadow: [
                                            BoxShadow(
                                              color: Colors.black
                                                  .withOpacity(0.04),
                                              blurRadius: 6,
                                              offset: const Offset(0, 2),
                                            ),
                                          ],
                                        ),
                                        child: Padding(
                                          padding: EdgeInsets.all(10.w),
                                          child: Column(
                                            mainAxisSize: MainAxisSize.min,
                                            crossAxisAlignment:
                                                CrossAxisAlignment.stretch,
                                            children: [
                                              Row(
                                                crossAxisAlignment:
                                                    CrossAxisAlignment.center,
                                                children: [
                                                  // 图片 + 选中勾
                                                  Stack(
                                                    children: [
                                                      ClipRRect(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(8.r),
                                                        child: Container(
                                                          width: 64.w,
                                                          height: 64.w,
                                                          color:
                                                              Colors.grey[100],
                                                          child: imgUrl
                                                                  .isNotEmpty
                                                              ? Image.network(
                                                                  imgUrl,
                                                                  fit: BoxFit
                                                                      .cover,
                                                                  errorBuilder: (_,
                                                                          __,
                                                                          ___) =>
                                                                      Icon(
                                                                    Icons
                                                                        .restaurant,
                                                                    size: 26.sp,
                                                                    color: Colors
                                                                            .grey[
                                                                        300],
                                                                  ),
                                                                )
                                                              : Icon(
                                                                  Icons
                                                                      .restaurant,
                                                                  size: 26.sp,
                                                                  color: Colors
                                                                          .grey[
                                                                      300],
                                                                ),
                                                        ),
                                                      ),
                                                      if (!isAvailable)
                                                        ClipRRect(
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      8.r),
                                                          child: Container(
                                                            width: 64.w,
                                                            height: 64.w,
                                                            color: Colors.black
                                                                .withOpacity(
                                                                    0.35),
                                                            alignment: Alignment
                                                                .center,
                                                            child: Text(
                                                              '已下架',
                                                              style: TextStyle(
                                                                fontSize: 11.sp,
                                                                color: Colors
                                                                    .white,
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w600,
                                                              ),
                                                            ),
                                                          ),
                                                        ),
                                                      if (selected)
                                                        Positioned(
                                                          top: 4.w,
                                                          right: 4.w,
                                                          child: Container(
                                                            width: 18.w,
                                                            height: 18.w,
                                                            decoration:
                                                                const BoxDecoration(
                                                              color:
                                                                  Colors.green,
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                            child: Icon(
                                                                Icons.check,
                                                                size: 12.w,
                                                                color: Colors
                                                                    .white),
                                                          ),
                                                        ),
                                                    ],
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
                                                                FontWeight.w600,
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
                                                                    .grey[500]),
                                                            maxLines: 1,
                                                            overflow:
                                                                TextOverflow
                                                                    .ellipsis,
                                                          ),
                                                        ],
                                                        SizedBox(height: 6.h),
                                                        Row(
                                                          crossAxisAlignment:
                                                              CrossAxisAlignment
                                                                  .center,
                                                          children: [
                                                            Text(
                                                              '¥${price.toStringAsFixed(2)}',
                                                              style: TextStyle(
                                                                fontSize: 15.sp,
                                                                color: isAvailable
                                                                    ? const Color(
                                                                        0xFFFF6B35)
                                                                    : Colors.grey[
                                                                        400],
                                                                fontWeight:
                                                                    FontWeight
                                                                        .w700,
                                                              ),
                                                            ),
                                                            Builder(
                                                              builder: (ctx) {
                                                                final items =
                                                                    dish['weight_items']
                                                                        as List?;
                                                                String? label;
                                                                if (items !=
                                                                        null &&
                                                                    items
                                                                        .isNotEmpty) {
                                                                  num total = 0;
                                                                  final allMl =
                                                                      items.every((e) =>
                                                                          e['unit'] ==
                                                                          'ml');
                                                                  for (final e
                                                                      in items) {
                                                                    total +=
                                                                        num.tryParse(e['value']?.toString() ??
                                                                                '') ??
                                                                            0;
                                                                  }
                                                                  label =
                                                                      '总克数：$total${allMl ? 'ml' : 'g'}';
                                                                } else if (dish[
                                                                        'weight_grams'] !=
                                                                    null) {
                                                                  label =
                                                                      '总克数：${dish['weight_grams']}g';
                                                                }
                                                                if (label ==
                                                                    null)
                                                                  return const SizedBox
                                                                      .shrink();
                                                                final hasDetail =
                                                                    items !=
                                                                            null &&
                                                                        items
                                                                            .isNotEmpty;
                                                                return Row(
                                                                  mainAxisSize:
                                                                      MainAxisSize
                                                                          .min,
                                                                  children: [
                                                                    SizedBox(
                                                                        width: 6
                                                                            .w),
                                                                    GestureDetector(
                                                                      onTap: hasDetail
                                                                          ? () => showWeightItemsDialog(
                                                                              ctx,
                                                                              items)
                                                                          : null,
                                                                      child:
                                                                          Container(
                                                                        padding: EdgeInsets.symmetric(
                                                                            horizontal:
                                                                                5.w,
                                                                            vertical: 1.h),
                                                                        decoration:
                                                                            BoxDecoration(
                                                                          color:
                                                                              const Color(0xFFF0F9F4),
                                                                          borderRadius:
                                                                              BorderRadius.circular(4.r),
                                                                          border:
                                                                              Border.all(color: const Color(0xFF16A34A).withOpacity(0.3)),
                                                                        ),
                                                                        child:
                                                                            Row(
                                                                          mainAxisSize:
                                                                              MainAxisSize.min,
                                                                          children: [
                                                                            Text(label,
                                                                                style: TextStyle(fontSize: 10.sp, color: const Color(0xFF15803D))),
                                                                            if (hasDetail) ...[
                                                                              SizedBox(width: 2.w),
                                                                              Icon(Icons.info_outline, size: 9.sp, color: const Color(0xFF15803D)),
                                                                            ],
                                                                          ],
                                                                        ),
                                                                      ),
                                                                    ),
                                                                  ],
                                                                );
                                                              },
                                                            ),
                                                          ],
                                                        ),
                                                      ],
                                                    ),
                                                  ),
                                                ],
                                              ),
                                              // 底部：数量控制
                                              if (isAvailable) ...[
                                                SizedBox(height: 6.h),
                                                Align(
                                                  alignment:
                                                      Alignment.centerRight,
                                                  child: selected
                                                      ? _buildQtyControl(
                                                          dish['id'], qty)
                                                      : GestureDetector(
                                                          onTap: () =>
                                                              _toggleDish(dish),
                                                          child: Container(
                                                            width: 26.w,
                                                            height: 26.w,
                                                            decoration:
                                                                const BoxDecoration(
                                                              color:
                                                                  Colors.green,
                                                              shape: BoxShape
                                                                  .circle,
                                                            ),
                                                            child: Icon(
                                                                Icons.add,
                                                                size: 14.w,
                                                                color: Colors
                                                                    .white),
                                                          ),
                                                        ),
                                                ),
                                              ],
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

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/dish_service.dart';

class OrderSelectDishPage extends StatefulWidget {
  final int restaurantId;

  const OrderSelectDishPage({
    super.key,
    required this.restaurantId,
  });

  @override
  State<OrderSelectDishPage> createState() => _OrderSelectDishPageState();
}

class _OrderSelectDishPageState extends State<OrderSelectDishPage> {
  final DishService _dishService = DishService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _dishes = [];
  List<Map<String, dynamic>> _categories = [];
  String? _selectedCategory;
  Map<String, dynamic>? _selectedDish;
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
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
      print('📦 [选择菜品] 开始加载菜品数据...');

      final data = await _dishService.getDishesWithCategories(
        categoryId: _selectedCategory,
        keyword: _searchController.text.trim().isEmpty
            ? null
            : _searchController.text.trim(),
      );

      print('✅ [选择菜品] 数据加载成功');
      print('   分类数: ${data['categories']?.length ?? 0}');
      print('   菜品数: ${data['dishes']?.length ?? 0}');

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

        _isLoading = false;
      });

      print('✅ [选择菜品] UI更新完成');
    } catch (e) {
      print('❌ [选择菜品] 加载菜单失败: $e');
      setState(() => _isLoading = false);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('加载菜单失败: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  List<Map<String, dynamic>> get _filteredDishes {
    return _dishes;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          '选择菜品',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
      ),
      body: Column(
        children: [
          // 搜索框
          Container(
            color: Colors.white,
            padding: EdgeInsets.all(16.w),
            child: TextField(
              controller: _searchController,
              onChanged: (value) {
                _loadMenu();
              },
              decoration: InputDecoration(
                hintText: '搜索菜品名称',
                hintStyle: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[400],
                ),
                prefixIcon: Icon(Icons.search, color: Colors.grey[400]),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.r),
                  borderSide: BorderSide(color: Colors.grey[300]!),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(8.r),
                  borderSide: BorderSide(color: Colors.blue[400]!, width: 2),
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
                ? Center(
                    child: CircularProgressIndicator(
                      valueColor:
                          AlwaysStoppedAnimation<Color>(Colors.blue[600]!),
                    ),
                  )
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
                                  horizontal: 16.w,
                                  vertical: 16.h,
                                ),
                                decoration: BoxDecoration(
                                  color: isSelected
                                      ? Colors.white
                                      : Colors.transparent,
                                  border: Border(
                                    right: BorderSide(
                                      color: isSelected
                                          ? Colors.red
                                          : Colors.transparent,
                                      width: 2,
                                    ),
                                  ),
                                ),
                                child: Text(
                                  category['name'] ?? '',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    fontWeight: isSelected
                                        ? FontWeight.w600
                                        : FontWeight.normal,
                                    color: isSelected
                                        ? Colors.red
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
                          child: _filteredDishes.isEmpty
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.restaurant,
                                        size: 64.sp,
                                        color: Colors.grey[300],
                                      ),
                                      SizedBox(height: 16.h),
                                      Text(
                                        '暂无菜品',
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          color: Colors.grey[400],
                                        ),
                                      ),
                                      SizedBox(height: 8.h),
                                      Text(
                                        '月售0',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: Colors.grey[400],
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : ListView.builder(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 16.w,
                                    vertical: 8.h,
                                  ),
                                  itemCount: _filteredDishes.length,
                                  itemBuilder: (context, index) {
                                    final dish = _filteredDishes[index];
                                    final isAvailable =
                                        dish['is_available'] ?? true;
                                    final price = double.tryParse(
                                            dish['price']?.toString() ?? '0') ??
                                        0.0;

                                    return Container(
                                      margin: EdgeInsets.only(bottom: 12.h),
                                      child: InkWell(
                                        onTap: isAvailable
                                            ? () {
                                                setState(() {
                                                  if (_selectedDish?['id'] ==
                                                      dish['id']) {
                                                    _selectedDish = null;
                                                  } else {
                                                    _selectedDish = dish;
                                                  }
                                                });
                                              }
                                            : null,
                                        child: Container(
                                          decoration: BoxDecoration(
                                            color: _selectedDish?['id'] ==
                                                    dish['id']
                                                ? Colors.blue[50]
                                                : Colors.transparent,
                                            border: Border.all(
                                              color: _selectedDish?['id'] ==
                                                      dish['id']
                                                  ? Colors.blue
                                                  : Colors.transparent,
                                              width: 1,
                                            ),
                                            borderRadius:
                                                BorderRadius.circular(8.r),
                                          ),
                                          padding: EdgeInsets.all(8.w),
                                          child: Row(
                                            crossAxisAlignment:
                                                CrossAxisAlignment.start,
                                            children: [
                                              // 菜品图片占位
                                              Container(
                                                width: 80.w,
                                                height: 80.h,
                                                decoration: BoxDecoration(
                                                  color: Colors.grey[200],
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          8.r),
                                                ),
                                                child: Icon(
                                                  Icons.restaurant,
                                                  size: 32.sp,
                                                  color: Colors.grey[400],
                                                ),
                                              ),
                                              SizedBox(width: 12.w),

                                              // 菜品信息
                                              Expanded(
                                                child: Column(
                                                  crossAxisAlignment:
                                                      CrossAxisAlignment.start,
                                                  children: [
                                                    // 菜品名称和状态
                                                    Row(
                                                      children: [
                                                        Expanded(
                                                          child: Text(
                                                            dish['name'] ?? '',
                                                            style: TextStyle(
                                                              fontSize: 16.sp,
                                                              fontWeight:
                                                                  FontWeight
                                                                      .w500,
                                                              color: isAvailable
                                                                  ? Colors
                                                                      .black87
                                                                  : Colors.grey[
                                                                      400],
                                                            ),
                                                          ),
                                                        ),
                                                        // if (!isAvailable) ...[
                                                        //   Icon(
                                                        //     Icons.close,
                                                        //     size: 16.sp,
                                                        //     color: Colors.red,
                                                        //   ),
                                                        //   SizedBox(width: 4.w),
                                                        //   Text(
                                                        //     '招牌不当',
                                                        //     style: TextStyle(
                                                        //       fontSize: 12.sp,
                                                        //       color: Colors.red,
                                                        //     ),
                                                        //   ),
                                                        // ] else ...[
                                                        //   Text(
                                                        //     'asd',
                                                        //     style: TextStyle(
                                                        //       fontSize: 12.sp,
                                                        //       color: Colors.red,
                                                        //     ),
                                                        //   ),
                                                        // ],
                                                      ],
                                                    ),

                                                    // 售卖状态标签
                                                    if (!isAvailable) ...[
                                                      SizedBox(height: 4.h),
                                                      Container(
                                                        padding: EdgeInsets
                                                            .symmetric(
                                                          horizontal: 8.w,
                                                          vertical: 2.h,
                                                        ),
                                                        decoration:
                                                            BoxDecoration(
                                                          color:
                                                              Colors.grey[600],
                                                          borderRadius:
                                                              BorderRadius
                                                                  .circular(
                                                                      4.r),
                                                        ),
                                                        child: Text(
                                                          '暂核不通过',
                                                          style: TextStyle(
                                                            fontSize: 10.sp,
                                                            color: Colors.white,
                                                          ),
                                                        ),
                                                      ),
                                                    ],

                                                    SizedBox(height: 8.h),

                                                    // 月售量
                                                    Text(
                                                      '月售0',
                                                      style: TextStyle(
                                                        fontSize: 12.sp,
                                                        color: Colors.grey[500],
                                                      ),
                                                    ),

                                                    SizedBox(height: 8.h),

                                                    // 价格和按钮
                                                    Row(
                                                      children: [
                                                        Text(
                                                          '¥${price.toStringAsFixed(0)}',
                                                          style: TextStyle(
                                                            fontSize: 18.sp,
                                                            color: isAvailable
                                                                ? Colors
                                                                    .orange[700]
                                                                : Colors
                                                                    .grey[400],
                                                            fontWeight:
                                                                FontWeight.w600,
                                                          ),
                                                        ),
                                                        Spacer(),
                                                        if (_selectedDish?[
                                                                'id'] ==
                                                            dish['id'])
                                                          Icon(
                                                            Icons.check_circle,
                                                            color: Colors.blue,
                                                            size: 20.sp,
                                                          ),
                                                      ],
                                                    ),
                                                  ],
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
          // 底部固定按钮
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  offset: Offset(0, -2),
                  blurRadius: 4,
                ),
              ],
            ),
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
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: Colors.grey[700],
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _selectedDish != null
                        ? () {
                            // Ensure price is double before returning
                            final safeDish =
                                Map<String, dynamic>.from(_selectedDish!);
                            // Force convert price to double to prevent String type errors in parent widget
                            safeDish['price'] =
                                double.tryParse(safeDish['price'].toString()) ??
                                    0.0;
                            Navigator.pop(context, safeDish);
                          }
                        : null,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: _selectedDish != null
                          ? Colors.blue[600]
                          : Colors.grey[300],
                      padding: EdgeInsets.symmetric(vertical: 12.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                    ),
                    child: Text(
                      '确定',
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

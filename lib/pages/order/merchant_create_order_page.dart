import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';
import '../../services/dish_service.dart';

class MerchantCreateOrderPage extends StatefulWidget {
  const MerchantCreateOrderPage({super.key});

  @override
  State<MerchantCreateOrderPage> createState() =>
      _MerchantCreateOrderPageState();
}

class _MerchantCreateOrderPageState extends State<MerchantCreateOrderPage> {
  final DishService _dishService = DishService();
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();
  final TextEditingController _tableOrUserController = TextEditingController();
  final TextEditingController _remarkController = TextEditingController();

  bool _isLoading = true;
  bool _isCreating = false;
  String? _selectedCategoryId;

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _dishes = [];
  final Map<String, Map<String, dynamic>> _dishCache = {};
  final Map<String, int> _cart = {};

  @override
  void initState() {
    super.initState();
    _loadMenu();
  }

  @override
  void dispose() {
    _searchController.dispose();
    _tableOrUserController.dispose();
    _remarkController.dispose();
    super.dispose();
  }

  Future<void> _loadMenu() async {
    setState(() => _isLoading = true);
    try {
      final data = await _dishService.getDishesWithCategories(
        categoryId: _selectedCategoryId,
        status: 'approved',
        isAvailable: 'on_sale',
        keyword: _searchController.text.trim().isEmpty
            ? null
            : _searchController.text.trim(),
      );
      final rawCategories =
          List<Map<String, dynamic>>.from(data['categories'] ?? []);
      final rawDishes = List<Map<String, dynamic>>.from(data['dishes'] ?? []);
      setState(() {
        _categories = [
          {'id': null, 'name': '全部'},
          ...rawCategories,
        ];
        _dishes = rawDishes
            .where((dish) => dish['sale_status'] == 'on_sale')
            .map((dish) {
          final priceText = dish['discounted_price'] ?? dish['price'] ?? '0';
          return {
            'id': dish['id'].toString(),
            'name': dish['name'] ?? '',
            'price': double.tryParse(priceText.toString()) ?? 0,
            'category_id': dish['category_id']?.toString(),
            'category_name': dish['category_name'] ?? '未分类',
            'thumbnail_image': dish['thumbnail_image'] ?? '',
            'tags': List<dynamic>.from(dish['tags'] ?? []),
            'is_recommended': dish['is_recommended'] ?? false,
          };
        }).toList();
        for (final dish in _dishes) {
          _dishCache[dish['id']] = dish;
        }
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      Fluttertoast.showToast(msg: '加载菜品失败：$e');
    }
  }

  int get _selectedCount =>
      _cart.values.fold(0, (sum, quantity) => sum + quantity);

  double get _totalAmount {
    double total = 0;
    for (final entry in _cart.entries) {
      final dish = _dishCache[entry.key];
      if (dish != null) {
        total += (dish['price'] as double) * entry.value;
      }
    }
    return total;
  }

  List<Map<String, dynamic>> get _selectedItems {
    return _cart.entries
        .where((entry) => entry.value > 0)
        .map((entry) {
          final dish = _dishCache[entry.key];
          if (dish == null) {
            return null;
          }
          return {
            'dish_id': int.parse(entry.key),
            'name': dish['name'],
            'quantity': entry.value,
            'price': dish['price'],
            'subtotal': (dish['price'] as double) * entry.value,
          };
        })
        .whereType<Map<String, dynamic>>()
        .toList();
  }

  void _changeQuantity(String dishId, int delta) {
    setState(() {
      final current = _cart[dishId] ?? 0;
      final next = current + delta;
      if (next <= 0) {
        _cart.remove(dishId);
      } else {
        _cart[dishId] = next;
      }
    });
  }

  void _clearCart() {
    setState(() {
      _cart.clear();
    });
  }

  Future<void> _createOrder() async {
    if (_selectedCount == 0) {
      Fluttertoast.showToast(msg: '请先选择菜品');
      return;
    }
    if (_isCreating) return;
    setState(() => _isCreating = true);
    try {
      final response = await _apiService.post(
        ApiConfig.merchantCreateScanOrder,
        data: {
          'table_or_user': _tableOrUserController.text.trim(),
          'remark': _remarkController.text.trim(),
          'items': _selectedItems
              .map((item) => {
                    'dish_id': item['dish_id'],
                    'quantity': item['quantity'],
                  })
              .toList(),
        },
      );
      if (response.data['code'] == 200) {
        Fluttertoast.showToast(msg: '订单已创建，用户已支付');
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        Fluttertoast.showToast(msg: response.data['message'] ?? '创建订单失败');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '创建订单失败：$e');
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F7F7),
      appBar: AppBar(
        title: const Text('创建订单'),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: _clearCart,
            child: Text('清空',
                style: TextStyle(color: Colors.black87, fontSize: 14.sp)),
          ),
        ],
      ),
      body: Column(
        children: [
          _buildTopForm(),
          Expanded(child: _buildMenuBody()),
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildTopForm() {
    return Container(
      margin: EdgeInsets.fromLTRB(8.w, 8.h, 8.w, 8.h),
      padding: EdgeInsets.symmetric(horizontal: 16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8.r),
      ),
      child: Column(
        children: [
          _buildInputRow('桌台/用户', '请选择桌台或输入用户信息', _tableOrUserController,
              Icons.chevron_right),
          Divider(height: 1, color: Colors.grey[200]),
          _buildInputRow('备注', '请输入备注（如口味、做法等）', _remarkController, null,
              maxLength: 100),
        ],
      ),
    );
  }

  Widget _buildInputRow(String label, String hint,
      TextEditingController controller, IconData? suffixIcon,
      {int? maxLength}) {
    return SizedBox(
      height: 56.h,
      child: Row(
        children: [
          SizedBox(
              width: 76.w,
              child: Text(label,
                  style:
                      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600))),
          Expanded(
            child: TextField(
              controller: controller,
              maxLength: maxLength,
              decoration: InputDecoration(
                hintText: hint,
                counterText: '',
                border: InputBorder.none,
                hintStyle: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
              ),
            ),
          ),
          if (suffixIcon != null) Icon(suffixIcon, color: Colors.grey[500]),
          if (maxLength != null)
            Text('${controller.text.length}/$maxLength',
                style: TextStyle(fontSize: 12.sp, color: Colors.grey[500])),
        ],
      ),
    );
  }

  Widget _buildMenuBody() {
    if (_isLoading) {
      return const Center(
          child: CircularProgressIndicator(color: Color(0xFFFFB21A)));
    }
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 8.w),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(8.r)),
      child: Row(
        children: [
          _buildCategoryList(),
          Expanded(
            child: Column(
              children: [
                _buildSearchBar(),
                Expanded(child: _buildDishList()),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryList() {
    return Container(
      width: 108.w,
      color: const Color(0xFFF8F8F8),
      child: ListView.builder(
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final id = category['id']?.toString();
          final selected = _selectedCategoryId == id;
          return GestureDetector(
            onTap: () {
              setState(() => _selectedCategoryId = id);
              _loadMenu();
            },
            child: Container(
              height: 54.h,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: selected ? Colors.white : Colors.transparent,
                border: Border(
                    left: BorderSide(
                        color: selected
                            ? const Color(0xFFFFB21A)
                            : Colors.transparent,
                        width: 3.w)),
              ),
              child: Text(
                category['name'] ?? '',
                style: TextStyle(
                    fontSize: 14.sp,
                    color: selected ? const Color(0xFFFFA000) : Colors.black87,
                    fontWeight: selected ? FontWeight.w600 : FontWeight.normal),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildSearchBar() {
    return Padding(
      padding: EdgeInsets.fromLTRB(14.w, 12.h, 12.w, 8.h),
      child: Row(
        children: [
          Expanded(
            child: Container(
              height: 40.h,
              padding: EdgeInsets.symmetric(horizontal: 12.w),
              decoration: BoxDecoration(
                  color: const Color(0xFFF7F7F7),
                  borderRadius: BorderRadius.circular(8.r)),
              child: TextField(
                controller: _searchController,
                onSubmitted: (_) => _loadMenu(),
                decoration: InputDecoration(
                  icon:
                      Icon(Icons.search, color: Colors.grey[400], size: 20.sp),
                  hintText: '搜索菜品名称',
                  border: InputBorder.none,
                  hintStyle:
                      TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
                ),
              ),
            ),
          ),
          IconButton(onPressed: _loadMenu, icon: const Icon(Icons.tune)),
        ],
      ),
    );
  }

  Widget _buildDishList() {
    if (_dishes.isEmpty) {
      return Center(
          child: Text('暂无可售菜品',
              style: TextStyle(fontSize: 14.sp, color: Colors.grey[500])));
    }
    return ListView.builder(
      padding: EdgeInsets.fromLTRB(14.w, 0, 12.w, 16.h),
      itemCount: _dishes.length,
      itemBuilder: (context, index) => _buildDishItem(_dishes[index]),
    );
  }

  Widget _buildDishItem(Map<String, dynamic> dish) {
    final id = dish['id'];
    final quantity = _cart[id] ?? 0;
    final imageUrl = dish['thumbnail_image']?.toString() ?? '';
    return Padding(
      padding: EdgeInsets.only(bottom: 14.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: Container(
              width: 78.w,
              height: 78.w,
              color: Colors.grey[200],
              child: imageUrl.isNotEmpty
                  ? Image.network(imageUrl,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) =>
                          Icon(Icons.restaurant, color: Colors.grey[400]))
                  : Icon(Icons.restaurant, color: Colors.grey[400]),
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: SizedBox(
              height: 82.w,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                          child: Text(dish['name'],
                              style: TextStyle(
                                  fontSize: 15.sp, fontWeight: FontWeight.w700),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis)),
                      if (dish['is_recommended'] == true) _buildTag('推荐'),
                    ],
                  ),
                  const Spacer(),
                  Row(
                    children: [
                      Text('¥${(dish['price'] as double).toStringAsFixed(0)}',
                          style: TextStyle(
                              fontSize: 15.sp,
                              color: const Color(0xFFFF3B1F),
                              fontWeight: FontWeight.w700)),
                      const Spacer(),
                      if (quantity > 0) ...[
                        _buildQuantityButton(
                            Icons.remove, () => _changeQuantity(id, -1),
                            outlined: true),
                        SizedBox(width: 12.w),
                        Text('$quantity',
                            style: TextStyle(
                                fontSize: 15.sp, fontWeight: FontWeight.w600)),
                        SizedBox(width: 12.w),
                      ],
                      _buildQuantityButton(
                          Icons.add, () => _changeQuantity(id, 1)),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTag(String text) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 5.w, vertical: 2.h),
      decoration: BoxDecoration(
          color: Colors.orange.withOpacity(0.15),
          borderRadius: BorderRadius.circular(4.r)),
      child: Text(text,
          style: TextStyle(fontSize: 10.sp, color: Colors.orange[700])),
    );
  }

  Widget _buildQuantityButton(IconData icon, VoidCallback onTap,
      {bool outlined = false}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 26.w,
        height: 26.w,
        decoration: BoxDecoration(
          color: outlined ? Colors.white : const Color(0xFFFFC330),
          shape: BoxShape.circle,
          border: outlined ? Border.all(color: Colors.grey[300]!) : null,
        ),
        child: Icon(icon,
            size: 16.sp, color: outlined ? Colors.grey[600] : Colors.black87),
      ),
    );
  }

  Widget _buildBottomBar() {
    return Container(
      margin: EdgeInsets.all(8.w),
      padding: EdgeInsets.symmetric(horizontal: 18.w, vertical: 12.h),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(8.r)),
      child: SafeArea(
        top: false,
        child: Row(
          children: [
            Stack(
              clipBehavior: Clip.none,
              children: [
                Container(
                  width: 50.w,
                  height: 50.w,
                  decoration: const BoxDecoration(
                      color: Color(0xFFFFB21A), shape: BoxShape.circle),
                  child: Icon(Icons.shopping_cart_outlined,
                      color: Colors.white, size: 28.sp),
                ),
                if (_selectedCount > 0)
                  Positioned(
                    right: -2.w,
                    top: -8.h,
                    child: Container(
                      padding: EdgeInsets.all(5.w),
                      decoration: const BoxDecoration(
                          color: Color(0xFFFF3B1F), shape: BoxShape.circle),
                      child: Text('$_selectedCount',
                          style: TextStyle(
                              color: Colors.white,
                              fontSize: 11.sp,
                              fontWeight: FontWeight.w700)),
                    ),
                  ),
              ],
            ),
            SizedBox(width: 16.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text('¥ ${_totalAmount.toStringAsFixed(0)}',
                      style: TextStyle(
                          fontSize: 18.sp, fontWeight: FontWeight.w800)),
                  SizedBox(height: 4.h),
                  Text('已选 $_selectedCount 件菜品',
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[600])),
                ],
              ),
            ),
            SizedBox(
              width: 164.w,
              height: 48.h,
              child: ElevatedButton(
                onPressed: _isCreating ? null : _createOrder,
                style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFFB21A),
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(24.r))),
                child: _isCreating
                    ? SizedBox(
                        width: 18.w,
                        height: 18.w,
                        child: const CircularProgressIndicator(
                            strokeWidth: 2, color: Colors.white))
                    : Text('去生成二维码',
                        style: TextStyle(
                            fontSize: 15.sp, fontWeight: FontWeight.w700)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

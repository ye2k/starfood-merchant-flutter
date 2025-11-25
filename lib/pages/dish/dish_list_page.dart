import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../routes/app_routes.dart';
import '../../services/dish_service.dart';
import 'category_management_page.dart';

class DishListPage extends StatefulWidget {
  const DishListPage({super.key});

  @override
  State<DishListPage> createState() => _DishListPageState();
}

class _DishListPageState extends State<DishListPage> with SingleTickerProviderStateMixin {
  late TabController _tabController;
  final DishService _dishService = DishService();
  
  // 分类数据
  List<Map<String, dynamic>> _categories = [];
  String? _selectedCategoryId;
  bool _loadingCategories = true;
  
  // 菜品数据
  List<Map<String, dynamic>> _allDishes = [];
  Map<String, dynamic>? _summary;
  bool _loadingDishes = true;
  
  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 7, vsync: this);
    _loadData();
  }
  
  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }
  
  /// 加载菜品和分类数据
  Future<void> _loadData() async {
    setState(() {
      _loadingCategories = true;
      _loadingDishes = true;
    });
    
    try {
      // 调用商家端整合接口
      final data = await _dishService.getDishesWithCategories(
        categoryId: _selectedCategoryId,
      );
      
      setState(() {
        _categories = List<Map<String, dynamic>>.from(data['categories'] ?? []);
        _allDishes = List<Map<String, dynamic>>.from(data['dishes'] ?? []);
        _summary = data['summary'];
        _loadingCategories = false;
        _loadingDishes = false;
      });
      
      print('✅ 加载成功：${_categories.length} 个分类，${_allDishes.length} 个菜品');
    } catch (e) {
      setState(() {
        _loadingCategories = false;
        _loadingDishes = false;
      });
      Fluttertoast.showToast(msg: '加载失败：$e');
      print('❌ 加载失败：$e');
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('菜品管理'),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          tabs: const [
            Tab(text: '全部'),
            Tab(text: '已下架'),
            Tab(text: '售卖中'),
            Tab(text: '已售罄'),
            Tab(text: '即将售罄'),
            Tab(text: '审核中'),
            Tab(text: '审核不通过'),
          ],
        ),
      ),
      body: Column(
        children: [
          // 分类横向滚动列表
          _buildCategoryBar(),
          
          // 菜品列表
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildDishList('all'),          // 全部
                _buildDishList('offline'),      // 已下架
                _buildDishList('selling'),      // 售卖中
                _buildDishList('sold_out'),     // 已售罄
                _buildDishList('low_stock'),    // 即将售罄
                _buildDishList('pending'),      // 审核中
                _buildDishList('rejected'),     // 审核不通过
              ],
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () {
          Get.toNamed(AppRoutes.dishAdd);
        },
        backgroundColor: const Color(0xFFFF6B35),
        icon: const Icon(Icons.add),
        label: const Text('添加菜品'),
      ),
      bottomNavigationBar: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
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
          child: TextButton(
            onPressed: () async {
              await Get.to(() => const CategoryManagementPage());
              _loadData(); // 返回后刷新数据
            },
            style: TextButton.styleFrom(
              padding: EdgeInsets.symmetric(vertical: 12.h),
              backgroundColor: Colors.grey[100],
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(8),
              ),
            ),
            child: Text(
              '分类管理',
              style: TextStyle(
                fontSize: 16.sp,
                color: const Color(0xFFFF6B35),
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ),
      ),
    );
  }
  
  Widget _buildCategoryBar() {
    if (_loadingCategories) {
      return Container(
        height: 60.h,
        padding: EdgeInsets.symmetric(vertical: 12.h),
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }
    
    return Container(
      height: 60.h,
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: ListView.builder(
        scrollDirection: Axis.horizontal,
        padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final isSelected = _selectedCategoryId == category['id'];
          
          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategoryId = category['id'].toString();
              });
              // 刷新菜品列表
              _loadData();
            },
            onLongPress: () {
              // 长按编辑分类（全部分类不能编辑）
              if (category['id'] != '0') {
                _showCategoryMenu(category);
              }
            },
            child: Container(
              margin: EdgeInsets.symmetric(horizontal: 4.w),
              padding: EdgeInsets.symmetric(horizontal: 16.w),
              decoration: BoxDecoration(
                color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[100],
                borderRadius: BorderRadius.circular(20),
              ),
              child: Row(
                children: [
                  Text(
                    category['name'],
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: isSelected ? Colors.white : Colors.black87,
                      fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                  if (category['dish_count'] != null) ...[
                    SizedBox(width: 4.w),
                    Text(
                      '(${category['dish_count']})',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: isSelected ? Colors.white70 : Colors.grey,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          );
        },
      ),
    );
  }
  
  Widget _buildDishList(String type) {
    if (_loadingDishes) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }
    
    // 根据 tab 类型筛选菜品
    List<Map<String, dynamic>> dishes = _allDishes.where((dish) {
      final auditStatus = dish['audit_status'] ?? '';
      final isAvailable = dish['is_available'] ?? false;
      final stockCount = dish['stock_count'];
      
      switch (type) {
        case 'all':
          return true;
        case 'offline':
          return auditStatus == 'approved' && !isAvailable;
        case 'selling':
          return auditStatus == 'approved' && isAvailable;
        case 'sold_out':
          return stockCount != null && stockCount == 0;
        case 'low_stock':
          return stockCount != null && stockCount > 0 && stockCount < 10;
        case 'pending':
          return auditStatus == 'pending';
        case 'rejected':
          return auditStatus == 'rejected';
        default:
          return true;
      }
    }).toList();
    
    if (dishes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant_menu,
              size: 80.sp,
              color: Colors.grey[300],
            ),
            SizedBox(height: 16.h),
            Text(
              '暂无菜品',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey,
              ),
            ),
            SizedBox(height: 8.h),
            TextButton(
              onPressed: () {
                Get.toNamed(AppRoutes.dishAdd);
              },
              child: const Text('立即添加'),
            ),
          ],
        ),
      );
    }
    
    return ListView.builder(
      padding: EdgeInsets.all(16.w),
      itemCount: dishes.length,
      itemBuilder: (context, index) {
        final dish = dishes[index];
        return _buildDishCard(dish);
      },
    );
  }
  
  Widget _buildDishCard(Map<String, dynamic> dish) {
    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: InkWell(
        onTap: () {
          // TODO: 跳转到详情/编辑页
          Get.toNamed(AppRoutes.dishAdd, arguments: dish);
        },
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.all(12.w),
          child: Row(
            children: [
              // 菜品图片
              ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: Container(
                  width: 80.w,
                  height: 80.w,
                  color: Colors.grey[200],
                  child: dish['thumbnail_image'] != null
                      ? Image.network(
                          dish['thumbnail_image'],
                          fit: BoxFit.cover,
                        )
                      : Icon(
                          Icons.restaurant,
                          size: 40.sp,
                          color: Colors.grey[400],
                        ),
                ),
              ),
              SizedBox(width: 12.w),
              // 菜品信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dish['name'] ?? '未命名菜品',
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.bold,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      dish['description'] ?? '',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[600],
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    SizedBox(height: 8.h),
                    Row(
                      children: [
                        Text(
                          '¥${dish['price'] ?? '0'}',
                          style: TextStyle(
                            fontSize: 18.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFF6B35),
                          ),
                        ),
                        const Spacer(),
                        _buildStatusChip(
                          dish['audit_status'] ?? 'draft',
                          isAvailable: dish['is_available'] ?? true,
                          stock: dish['stock_count'],
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(width: 8.w),
              // 更多按钮
              IconButton(
                icon: const Icon(Icons.more_vert),
                onPressed: () {
                  _showDishActions(dish);
                },
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  Widget _buildStatusChip(String status, {bool isAvailable = true, int? stock}) {
    final Map<String, Map<String, dynamic>> statusConfig = {
      // 审核状态
      'draft': {'label': '草稿', 'color': Colors.grey, 'icon': Icons.edit_note},
      'pending': {'label': '审核中', 'color': Colors.orange, 'icon': Icons.schedule},
      'approved': {'label': '已通过', 'color': Colors.green, 'icon': Icons.check_circle},
      'rejected': {'label': '审核不通过', 'color': Colors.red, 'icon': Icons.cancel},
      
      // 上架状态
      'offline': {'label': '已下架', 'color': Colors.grey[600], 'icon': Icons.visibility_off},
      'selling': {'label': '售卖中', 'color': Colors.green, 'icon': Icons.check_circle},
      'sold_out': {'label': '已售罄', 'color': Colors.red, 'icon': Icons.remove_shopping_cart},
      'low_stock': {'label': '即将售罄', 'color': Colors.orange, 'icon': Icons.warning},
    };
    
    // 根据实际情况决定显示哪个状态
    String displayStatus = status;
    if (status == 'approved') {
      if (!isAvailable) {
        displayStatus = 'offline';
      } else if (stock != null) {
        if (stock == 0) {
          displayStatus = 'sold_out';
        } else if (stock < 10) {
          displayStatus = 'low_stock';
        } else {
          displayStatus = 'selling';
        }
      } else {
        displayStatus = 'selling';
      }
    }
    
    final config = statusConfig[displayStatus] ?? statusConfig['draft']!;
    
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
      decoration: BoxDecoration(
        color: (config['color'] as Color).withOpacity(0.1),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            config['icon'] as IconData,
            size: 12.sp,
            color: config['color'] as Color,
          ),
          SizedBox(width: 4.w),
          Text(
            config['label'] as String,
            style: TextStyle(
              fontSize: 11.sp,
              color: config['color'] as Color,
              fontWeight: FontWeight.w500,
            ),
          ),
          if (stock != null && stock > 0 && stock < 10) ...[
            SizedBox(width: 4.w),
            Text(
              '($stock)',
              style: TextStyle(
                fontSize: 10.sp,
                color: config['color'] as Color,
              ),
            ),
          ],
        ],
      ),
    );
  }
  
  void _showDishActions(Map<String, dynamic> dish) {
    final auditStatus = dish['audit_status'] ?? 'draft';
    final isAvailable = dish['is_available'] ?? true;
    
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 编辑 - 所有状态都可以编辑
              ListTile(
                leading: const Icon(Icons.edit, color: Color(0xFFFF6B35)),
                title: const Text('编辑'),
                onTap: () {
                  Navigator.pop(context);
                  Get.toNamed(AppRoutes.dishAdd, arguments: dish);
                },
              ),
              
              // 提交审核 - 仅草稿和审核不通过可以提交
              if (auditStatus == 'draft' || auditStatus == 'rejected')
                ListTile(
                  leading: const Icon(Icons.upload, color: Colors.blue),
                  title: const Text('提交审核'),
                  onTap: () {
                    Navigator.pop(context);
                    // TODO: 提交审核
                    Fluttertoast.showToast(msg: '提交审核功能开发中');
                  },
                ),
              
              // 上架 - 仅审核通过且已下架的可以上架
              if (auditStatus == 'approved' && !isAvailable)
                ListTile(
                  leading: const Icon(Icons.visibility, color: Colors.green),
                  title: const Text('上架'),
                  onTap: () {
                    Navigator.pop(context);
                    // TODO: 上架菜品
                    Fluttertoast.showToast(msg: '上架功能开发中');
                  },
                ),
              
              // 下架 - 仅审核通过且已上架的可以下架
              if (auditStatus == 'approved' && isAvailable)
                ListTile(
                  leading: const Icon(Icons.visibility_off, color: Colors.orange),
                  title: const Text('下架'),
                  onTap: () {
                    Navigator.pop(context);
                    // TODO: 下架菜品
                    Fluttertoast.showToast(msg: '下架功能开发中');
                  },
                ),
              
              // 查看审核历史 - 仅审核不通过的显示
              if (auditStatus == 'rejected')
                ListTile(
                  leading: const Icon(Icons.history, color: Colors.purple),
                  title: const Text('查看审核历史'),
                  onTap: () {
                    Navigator.pop(context);
                    // TODO: 查看审核历史
                    Fluttertoast.showToast(msg: '查看审核历史功能开发中');
                  },
                ),
              
              const Divider(),
              
              // 删除 - 所有状态都可以删除
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('删除', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _confirmDeleteDish(dish);
                },
              ),
            ],
          ),
        );
      },
    );
  }
  
  void _confirmDeleteDish(Map<String, dynamic> dish) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('确认删除'),
          content: Text('确定要删除菜品"${dish['name']}"吗？\n删除后无法恢复。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                // TODO: 调用API删除菜品
                Fluttertoast.showToast(msg: '删除功能开发中');
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
  }
  
  void _showCategoryMenu(Map<String, dynamic> category) {
    showModalBottomSheet(
      context: context,
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: EdgeInsets.all(16.w),
                child: Text(
                  category['name'],
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
              const Divider(height: 1),
              ListTile(
                leading: const Icon(Icons.edit),
                title: const Text('编辑分类'),
                onTap: () {
                  Navigator.pop(context);
                  _showEditCategoryDialog(category);
                },
              ),
              ListTile(
                leading: const Icon(Icons.delete, color: Colors.red),
                title: const Text('删除分类', style: TextStyle(color: Colors.red)),
                onTap: () {
                  Navigator.pop(context);
                  _confirmDeleteCategory(category);
                },
              ),
            ],
          ),
        );
      },
    );
  }
  
  void _showEditCategoryDialog(Map<String, dynamic> category) {
    final TextEditingController nameController = TextEditingController(
      text: category['name'],
    );
    final TextEditingController descController = TextEditingController(
      text: category['description'] ?? '',
    );
    
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('编辑分类'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: '分类名称',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                maxLength: 10,
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: descController,
                decoration: InputDecoration(
                  labelText: '分类描述（可选）',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                maxLength: 50,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  Fluttertoast.showToast(msg: '请输入分类名称');
                  return;
                }
                
                Navigator.pop(context);
                await _updateCategory(
                  category['id'],
                  name,
                  descController.text.trim(),
                );
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
              ),
              child: const Text('保存'),
            ),
          ],
        );
      },
    );
  }
  
  Future<void> _updateCategory(String id, String name, String description) async {
    try {
      // TODO: 调用API更新分类
      
      // 模拟更新
      await Future.delayed(const Duration(milliseconds: 500));
      
      setState(() {
        final index = _categories.indexWhere((c) => c['id'] == id);
        if (index != -1) {
          _categories[index]['name'] = name;
          _categories[index]['description'] = description;
        }
      });
      
      Fluttertoast.showToast(msg: '分类更新成功');
    } catch (e) {
      Fluttertoast.showToast(msg: '更新失败：$e');
    }
  }
  
  void _confirmDeleteCategory(Map<String, dynamic> category) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('确认删除'),
          content: Text(
            '确定要删除分类"${category['name']}"吗？\n\n'
            '该分类下有 ${category['dish_count'] ?? 0} 个菜品，删除后这些菜品将变为未分类。',
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                Navigator.pop(context);
                await _deleteCategory(category['id']);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.red,
              ),
              child: const Text('删除'),
            ),
          ],
        );
      },
    );
  }
  
  Future<void> _deleteCategory(String id) async {
    try {
      // TODO: 调用API删除分类
      
      // 模拟删除
      await Future.delayed(const Duration(milliseconds: 500));
      
      setState(() {
        _categories.removeWhere((c) => c['id'] == id);
        if (_selectedCategoryId == id) {
          _selectedCategoryId = '0'; // 回到"全部"
        }
      });
      
      Fluttertoast.showToast(msg: '分类已删除');
    } catch (e) {
      Fluttertoast.showToast(msg: '删除失败：$e');
    }
  }
}

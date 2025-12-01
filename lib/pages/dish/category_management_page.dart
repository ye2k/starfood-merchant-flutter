import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:starfood_merchant/pages/dish/category_sort_page.dart';
import 'package:starfood_merchant/services/category_service.dart';
import 'package:starfood_merchant/utils/auth_helper.dart';

class CategoryManagementPage extends StatefulWidget {
  const CategoryManagementPage({super.key});

  @override
  State<CategoryManagementPage> createState() => _CategoryManagementPageState();
}

class _CategoryManagementPageState extends State<CategoryManagementPage> {
  final CategoryService _categoryService = CategoryService();
  bool _isLoading = true;
  List<Map<String, dynamic>> _categories = [];

  @override
  void initState() {
    super.initState();
    _checkLoginAndLoad();
  }

  /// 检查登录状态并加载数据
  Future<void> _checkLoginAndLoad() async {
    // 显示Token信息（调试用）
    await AuthHelper.showTokenInfo();
    
    // 检查登录状态
    final isLoggedIn = await AuthHelper.checkLoginStatus(
      showToast: true,
      autoRedirect: false,
    );
    
    if (!isLoggedIn) {
      setState(() {
        _isLoading = false;
      });
      Fluttertoast.showToast(
        msg: '请先登录后再访问此页面',
        toastLength: Toast.LENGTH_LONG,
      );
      return;
    }
    
    // 已登录，加载分类数据
    await _loadCategories();
  }

  Future<void> _loadCategories() async {
    setState(() {
      _isLoading = true;
    });

    try {
      // 调用API获取分类列表
      final categories = await _categoryService.getCategories();
      setState(() {
        _categories = categories;
      });
    } catch (e) {
      Fluttertoast.showToast(msg: '加载分类失败：${e.toString()}');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('分类管理'),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () => _showMoreOptions(),
            child: Text(
              '更多功能',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _categories.isEmpty
              ? _buildEmptyState()
              : _buildCategoryList(),
      bottomNavigationBar: _buildBottomBar(),
    );
  }
  
  /// 底部操作栏
  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          top: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: SafeArea(
        child: Row(
          children: [
            // 分类排序按钮
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showSortCategories(),
                icon: Icon(Icons.sort, size: 18.sp),
                label: Text(
                  '分类排序',
                  style: TextStyle(fontSize: 14.sp),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black87,
                  side: BorderSide(color: Colors.grey[300]!),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
            SizedBox(width: 12.w),
            // 新建分类按钮
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _showAddCategoryDialog(),
                icon: Icon(Icons.add_box_outlined, size: 18.sp),
                label: Text(
                  '新建分类',
                  style: TextStyle(fontSize: 14.sp),
                ),
                style: OutlinedButton.styleFrom(
                  foregroundColor: Colors.black87,
                  side: BorderSide(color: Colors.grey[300]!),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  /// 显示更多功能菜单
  void _showMoreOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  margin: EdgeInsets.symmetric(vertical: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                ListTile(
                  leading: const Icon(Icons.delete_sweep_outlined),
                  title: const Text('批量删除'),
                  onTap: () {
                    Navigator.pop(context);
                    Fluttertoast.showToast(msg: '批量删除功能开发中');
                  },
                ),
                ListTile(
                  leading: const Icon(Icons.refresh),
                  title: const Text('刷新列表'),
                  onTap: () {
                    Navigator.pop(context);
                    _loadCategories();
                  },
                ),
                SizedBox(height: 16.h),
              ],
            ),
          ),
        );
      },
    );
  }
  
  /// 显示分类排序
  void _showSortCategories() async {
    if (_categories.isEmpty) {
      Fluttertoast.showToast(msg: '暂无分类可排序');
      return;
    }
    
    final result = await Navigator.push<bool>(
      context,
      MaterialPageRoute(
        builder: (context) => CategorySortPage(categories: _categories),
      ),
    );
    
    // 如果保存成功，刷新列表
    if (result == true) {
      await _loadCategories();
    }
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.category_outlined, size: 80.sp, color: Colors.grey),
          SizedBox(height: 16.h),
          Text(
            '还没有分类',
            style: TextStyle(fontSize: 16.sp, color: Colors.grey[600]),
          ),
          SizedBox(height: 24.h),
          ElevatedButton.icon(
            onPressed: () => _showAddCategoryDialog(),
            icon: const Icon(Icons.add),
            label: const Text('创建第一个分类'),
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6B35),
              padding: EdgeInsets.symmetric(horizontal: 24.w, vertical: 12.h),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryList() {
    return SingleChildScrollView(
      padding: EdgeInsets.all(16.w),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.grey[50],
          borderRadius: BorderRadius.circular(12),
        ),
        child: ListView.separated(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          itemCount: _categories.length,
          separatorBuilder: (context, index) => Divider(
            height: 1,
            thickness: 0.5,
            color: Colors.grey[200],
            indent: 16.w,
            endIndent: 16.w,
          ),
          itemBuilder: (context, index) {
            final category = _categories[index];
            return _buildCategoryItem(category, index);
          },
        ),
      ),
    );
  }

  Widget _buildCategoryItem(Map<String, dynamic> category, int index) {
    final dishCount = category['dish_count'] ?? 0;
    final subCategoryCount = category['sub_category_count'] ?? 0;
    
    // 构建副标题
    String subtitle = '';
    if (subCategoryCount > 0) {
      subtitle = '二级分类$subCategoryCount 商品$dishCount';
    } else {
      subtitle = '商品$dishCount';
    }
    
    return Container(
      key: ValueKey(category['id']),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
      child: Row(
        children: [
          // 展开箭头（如果有子分类）
          if (subCategoryCount > 0)
            Padding(
              padding: EdgeInsets.only(right: 8.w),
              child: Icon(
                Icons.chevron_right,
                size: 20.sp,
                color: Colors.grey[400],
              ),
            ),
          
          // 中间内容
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  category['name'] as String,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 4.h),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[500],
                  ),
                ),
              ],
            ),
          ),
          
          // 右侧设置按钮
          OutlinedButton(
            onPressed: () => _showCategoryOptions(category),
            style: OutlinedButton.styleFrom(
              foregroundColor: Colors.black87,
              side: BorderSide(color: Colors.grey[300]!),
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 6.h),
              minimumSize: Size.zero,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
            ),
            child: Text(
              '设置',
              style: TextStyle(fontSize: 13.sp),
            ),
          ),
        ],
      ),
    );
  }

  void _showCategoryOptions(Map<String, dynamic> category) {
    showModalBottomSheet(
      context: context,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(height: 8.h),
              Container(
                width: 40.w,
                height: 4.h,
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              SizedBox(height: 16.h),
              ListTile(
                leading: const Icon(Icons.edit, color: Color(0xFFFF6B35)),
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
              SizedBox(height: 8.h),
            ],
          ),
        );
      },
    );
  }


  void _showAddCategoryDialog() {
    final TextEditingController nameController = TextEditingController();

    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          elevation: 0,
          backgroundColor: Colors.white,
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题栏
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.add,
                        color: const Color(0xFFFF6B35),
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Text(
                      '新建分类',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                
                SizedBox(height: 24.h),
                
                // 分类名称输入框
                TextField(
                  controller: nameController,
                  autofocus: true,
                  style: TextStyle(fontSize: 15.sp),
                  decoration: InputDecoration(
                    labelText: '分类名称',
                    labelStyle: TextStyle(
                      fontSize: 14.sp,
                      color: const Color(0xFFFF6B35),
                    ),
                    hintText: '如：热菜、凉菜、主食',
                    hintStyle: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[400],
                    ),
                    prefixIcon: Icon(
                      Icons.label_outline,
                      size: 20.sp,
                      color: Colors.grey[400],
                    ),
                    counterText: '',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFFFF6B35),
                        width: 1.5,
                      ),
                    ),
                  ),
                  maxLength: 10,
                ),
                
                // 字数提示
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.only(top: 4.h),
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: nameController,
                      builder: (context, value, child) {
                        return Text(
                          '${value.text.length}/10',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[400],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                
                SizedBox(height: 24.h),
                
                // 按钮行
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20.w,
                          vertical: 10.h,
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
                    ElevatedButton(
                      onPressed: () async {
                        final name = nameController.text.trim();
                        if (name.isEmpty) {
                          Fluttertoast.showToast(msg: '请输入分类名称');
                          return;
                        }

                        Navigator.pop(context);
                        await _createCategory(name, '', 'restaurant');
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: 24.w,
                          vertical: 10.h,
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        '创建',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _showEditCategoryDialog(Map<String, dynamic> category) {
    final TextEditingController nameController = TextEditingController(text: category['name']);

    showDialog(
      context: context,
      barrierColor: Colors.black54,
      builder: (context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          elevation: 0,
          backgroundColor: Colors.white,
          child: Padding(
            padding: EdgeInsets.all(20.w),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 标题栏
                Row(
                  children: [
                    Container(
                      padding: EdgeInsets.all(8.w),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        shape: BoxShape.circle,
                      ),
                      child: Icon(
                        Icons.edit_outlined,
                        color: const Color(0xFFFF6B35),
                        size: 20.sp,
                      ),
                    ),
                    SizedBox(width: 12.w),
                    Text(
                      '编辑分类',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
                
                SizedBox(height: 24.h),
                
                // 分类名称输入框
                TextField(
                  controller: nameController,
                  autofocus: true,
                  style: TextStyle(fontSize: 15.sp),
                  decoration: InputDecoration(
                    labelText: '分类名称',
                    labelStyle: TextStyle(
                      fontSize: 14.sp,
                      color: const Color(0xFFFF6B35),
                    ),
                    hintText: '如：热菜、凉菜、主食',
                    hintStyle: TextStyle(
                      fontSize: 14.sp,
                      color: Colors.grey[400],
                    ),
                    prefixIcon: Icon(
                      Icons.label_outline,
                      size: 20.sp,
                      color: Colors.grey[400],
                    ),
                    counterText: '',
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 14.h,
                    ),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey[300]!),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: const BorderSide(
                        color: Color(0xFFFF6B35),
                        width: 1.5,
                      ),
                    ),
                  ),
                  maxLength: 10,
                ),
                
                // 字数提示
                Align(
                  alignment: Alignment.centerRight,
                  child: Padding(
                    padding: EdgeInsets.only(top: 4.h),
                    child: ValueListenableBuilder<TextEditingValue>(
                      valueListenable: nameController,
                      builder: (context, value, child) {
                        return Text(
                          '${value.text.length}/10',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[400],
                          ),
                        );
                      },
                    ),
                  ),
                ),
                
                SizedBox(height: 24.h),
                
                // 按钮行
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(
                          horizontal: 20.w,
                          vertical: 10.h,
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                    SizedBox(width: 12.w),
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
                          '',
                          'restaurant',
                        );
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFFFF6B35),
                        foregroundColor: Colors.white,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(20),
                        ),
                        padding: EdgeInsets.symmetric(
                          horizontal: 24.w,
                          vertical: 10.h,
                        ),
                        elevation: 0,
                      ),
                      child: Text(
                        '保存',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteCategory(Map<String, dynamic> category) {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('确认删除'),
          content: Text('确定要删除分类"${category['name']}"吗？\n该分类下的菜品将不会被删除。'),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                _deleteCategory(category['id']);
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

  Future<void> _createCategory(String name, String description, String icon) async {
    try {
      // 调用API创建分类
      final newCategory = await _categoryService.createCategory(
        name: name,
        description: description.isNotEmpty ? description : null,
        icon: icon,
      );

      // 重新加载分类列表
      await _loadCategories();

      Fluttertoast.showToast(msg: '分类创建成功');
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );
      
      // 如果是401错误，提示重新登录
      if (errorMsg.contains('登录已过期')) {
        await AuthHelper.handle401Error();
      }
    }
  }

  Future<void> _updateCategory(int id, String name, String description, String icon) async {
    try {
      // 调用API更新分类
      await _categoryService.updateCategory(
        id: id,
        name: name,
        description: description.isNotEmpty ? description : null,
        icon: icon,
      );

      // 重新加载分类列表
      await _loadCategories();

      Fluttertoast.showToast(msg: '分类更新成功');
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );
      
      // 如果是401错误，提示重新登录
      if (errorMsg.contains('登录已过期')) {
        await AuthHelper.handle401Error();
      }
    }
  }

  Future<void> _deleteCategory(int id) async {
    try {
      // 调用API删除分类
      await _categoryService.deleteCategory(id);

      // 重新加载分类列表
      await _loadCategories();

      Fluttertoast.showToast(msg: '分类删除成功');
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );
      
      // 如果是401错误，提示重新登录
      if (errorMsg.contains('登录已过期')) {
        await AuthHelper.handle401Error();
      }
    }
  }
}

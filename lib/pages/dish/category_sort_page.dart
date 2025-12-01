import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:starfood_merchant/services/category_service.dart';

class CategorySortPage extends StatefulWidget {
  final List<Map<String, dynamic>> categories;
  
  const CategorySortPage({
    super.key,
    required this.categories,
  });

  @override
  State<CategorySortPage> createState() => _CategorySortPageState();
}

class _CategorySortPageState extends State<CategorySortPage> {
  final CategoryService _categoryService = CategoryService();
  late List<Map<String, dynamic>> _categories;
  bool _isSaving = false;
  bool _hasChanges = false;

  @override
  void initState() {
    super.initState();
    // 深拷贝分类列表
    _categories = widget.categories.map((e) => Map<String, dynamic>.from(e)).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: const Text('分类排序'),
        centerTitle: true,
        backgroundColor: Colors.white,
        elevation: 0,
        actions: [
          TextButton(
            onPressed: () => _showTutorial(),
            child: Text(
              '教程',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.black87,
              ),
            ),
          ),
        ],
      ),
      body: _buildCategoryList(),
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  Widget _buildCategoryList() {
    return Container(
      margin: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
      ),
      child: ReorderableListView.builder(
        shrinkWrap: true,
        padding: EdgeInsets.zero,
        itemCount: _categories.length,
        onReorder: _onReorder,
        proxyDecorator: (child, index, animation) {
          return AnimatedBuilder(
            animation: animation,
            builder: (context, child) {
              final double elevation = Tween<double>(begin: 0, end: 6)
                  .animate(CurvedAnimation(
                    parent: animation,
                    curve: Curves.easeInOut,
                  ))
                  .value;
              return Material(
                elevation: elevation,
                color: Colors.white,
                borderRadius: BorderRadius.circular(8),
                child: child,
              );
            },
            child: child,
          );
        },
        itemBuilder: (context, index) {
          final category = _categories[index];
          return _buildCategoryItem(category, index);
        },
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
    
    final isFirst = index == 0;
    
    return Container(
      key: ValueKey(category['id']),
      decoration: BoxDecoration(
        border: index < _categories.length - 1
            ? Border(
                bottom: BorderSide(
                  color: Colors.grey[200]!,
                  width: 0.5,
                ),
              )
            : null,
      ),
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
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
            
            // 置顶按钮（非第一个才显示）
            if (!isFirst)
              GestureDetector(
                onTap: () => _moveToTop(index),
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  child: Icon(
                    Icons.vertical_align_top,
                    size: 22.sp,
                    color: Colors.grey[400],
                  ),
                ),
              ),
            
            // 拖拽手柄
            ReorderableDragStartListener(
              index: index,
              child: Padding(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 8.h),
                child: Icon(
                  Icons.menu,
                  size: 22.sp,
                  color: Colors.grey[400],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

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
        child: SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveOrder,
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFFD700),
              foregroundColor: Colors.black87,
              disabledBackgroundColor: Colors.grey[300],
              padding: EdgeInsets.symmetric(vertical: 14.h),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(24),
              ),
              elevation: 0,
            ),
            child: _isSaving
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black54,
                    ),
                  )
                : Text(
                    '保存',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  void _onReorder(int oldIndex, int newIndex) {
    setState(() {
      if (newIndex > oldIndex) {
        newIndex -= 1;
      }
      final item = _categories.removeAt(oldIndex);
      _categories.insert(newIndex, item);
      _hasChanges = true;
    });
  }

  void _moveToTop(int index) {
    if (index == 0) return;
    
    setState(() {
      final item = _categories.removeAt(index);
      _categories.insert(0, item);
      _hasChanges = true;
    });
    
    Fluttertoast.showToast(msg: '已置顶');
  }

  Future<void> _saveOrder() async {
    if (!_hasChanges) {
      Navigator.pop(context, false);
      return;
    }
    
    setState(() {
      _isSaving = true;
    });

    try {
      // 构建排序数据
      final orderData = <int, int>{};
      for (int i = 0; i < _categories.length; i++) {
        final categoryId = _categories[i]['id'] as int;
        orderData[categoryId] = i;
      }
      
      // 调用API保存排序
      await _categoryService.updateCategoryOrder(orderData);
      
      Fluttertoast.showToast(msg: '排序保存成功');
      
      if (mounted) {
        Navigator.pop(context, true);
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '保存失败：${e.toString()}');
    } finally {
      if (mounted) {
        setState(() {
          _isSaving = false;
        });
      }
    }
  }

  void _showTutorial() {
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          title: Row(
            children: [
              Icon(
                Icons.help_outline,
                color: const Color(0xFFFF6B35),
                size: 24.sp,
              ),
              SizedBox(width: 8.w),
              const Text('排序教程'),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _buildTutorialItem(
                Icons.menu,
                '拖拽排序',
                '按住右侧 ≡ 图标，上下拖动调整顺序',
              ),
              SizedBox(height: 16.h),
              _buildTutorialItem(
                Icons.vertical_align_top,
                '置顶',
                '点击 ↑ 图标可将分类移至最顶部',
              ),
              SizedBox(height: 16.h),
              _buildTutorialItem(
                Icons.save,
                '保存',
                '调整完成后点击底部保存按钮',
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('知道了'),
            ),
          ],
        );
      },
    );
  }

  Widget _buildTutorialItem(IconData icon, String title, String desc) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: Colors.grey[100],
            borderRadius: BorderRadius.circular(8),
          ),
          child: Icon(icon, size: 20.sp, color: Colors.grey[600]),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.sp,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                desc,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

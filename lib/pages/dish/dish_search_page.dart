import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../services/dish_service.dart';
import '../../routes/app_routes.dart';

class DishSearchPage extends StatefulWidget {
  const DishSearchPage({Key? key}) : super(key: key);

  @override
  State<DishSearchPage> createState() => _DishSearchPageState();
}

class _DishSearchPageState extends State<DishSearchPage>
    with SingleTickerProviderStateMixin {
  final TextEditingController _searchController = TextEditingController();
  final FocusNode _searchFocusNode = FocusNode();
  final DishService _dishService = DishService();

  List<String> _searchHistory = [];
  static const String _historyKey = 'dish_search_history';
  static const int _maxHistoryCount = 20;

  // 搜索结果
  bool _hasSearched = false;
  bool _isLoading = false;
  String _currentKeyword = '';
  List<Map<String, dynamic>> _searchResults = [];

  // Tab控制
  late TabController _tabController;
  int _currentTabIndex = 0;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 5, vsync: this);
    _tabController.addListener(() {
      if (_tabController.indexIsChanging) {
        setState(() {
          _currentTabIndex = _tabController.index;
        });
      }
    });
    _loadSearchHistory();
    Future.delayed(const Duration(milliseconds: 300), () {
      _searchFocusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    _searchFocusNode.dispose();
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSearchHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyJson = prefs.getString(_historyKey);
      if (historyJson != null) {
        final List<dynamic> decoded = json.decode(historyJson);
        setState(() {
          _searchHistory = decoded.map((e) => e.toString()).toList();
        });
      }
    } catch (e) {
      print('加载搜索历史失败: $e');
    }
  }

  Future<void> _saveSearchHistory() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      final historyJson = json.encode(_searchHistory);
      await prefs.setString(_historyKey, historyJson);
    } catch (e) {
      print('保存搜索历史失败: $e');
    }
  }

  void _addSearchHistory(String keyword) {
    if (keyword.trim().isEmpty) return;
    setState(() {
      _searchHistory.remove(keyword);
      _searchHistory.insert(0, keyword);
      if (_searchHistory.length > _maxHistoryCount) {
        _searchHistory = _searchHistory.sublist(0, _maxHistoryCount);
      }
    });
    _saveSearchHistory();
  }

  Future<void> _clearSearchHistory() async {
    setState(() {
      _searchHistory.clear();
    });
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(_historyKey);
  }

  /// 执行搜索
  Future<void> _doSearch(String keyword) async {
    if (keyword.trim().isEmpty) return;

    _addSearchHistory(keyword);
    _searchController.text = keyword;
    _searchFocusNode.unfocus();

    setState(() {
      _hasSearched = true;
      _isLoading = true;
      _currentKeyword = keyword;
    });

    try {
      final data = await _dishService.getDishesWithCategories(
        keyword: keyword,
      );
      setState(() {
        _searchResults = List<Map<String, dynamic>>.from(data['dishes'] ?? []);
        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      Get.snackbar('错误', '搜索失败：$e');
    }
  }

  /// 清除搜索结果
  void _clearSearch() {
    setState(() {
      _hasSearched = false;
      _searchResults = [];
      _currentKeyword = '';
      _searchController.clear();
    });
    _searchFocusNode.requestFocus();
  }

  /// 获取各Tab的数量
  int _getTabCount(String type) {
    if (_searchResults.isEmpty) return 0;
    switch (type) {
      case 'all':
        return _searchResults.length;
      case 'selling':
        return _searchResults
            .where((d) =>
                d['sale_status'] == 'on_sale' &&
                d['audit_status'] == 'approved')
            .length;
      case 'sold_out':
        return _searchResults
            .where((d) => d['sale_status'] == 'sold_out')
            .length;
      case 'offline':
        return _searchResults
            .where((d) => d['sale_status'] == 'off_shelf')
            .length;
      case 'pending':
        return _searchResults
            .where((d) =>
                d['audit_status'] == 'pending' ||
                d['audit_status'] == 'rejected')
            .length;
      default:
        return 0;
    }
  }

  /// 获取筛选后的菜品
  List<Map<String, dynamic>> _getFilteredDishes() {
    switch (_currentTabIndex) {
      case 0:
        return _searchResults;
      case 1:
        return _searchResults
            .where((d) =>
                d['sale_status'] == 'on_sale' &&
                d['audit_status'] == 'approved')
            .toList();
      case 2:
        return _searchResults
            .where((d) => d['sale_status'] == 'sold_out')
            .toList();
      case 3:
        return _searchResults
            .where((d) => d['sale_status'] == 'off_shelf')
            .toList();
      case 4:
        return _searchResults
            .where((d) =>
                d['audit_status'] == 'pending' ||
                d['audit_status'] == 'rejected')
            .toList();
      default:
        return _searchResults;
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        scrolledUnderElevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
        title: _buildSearchBar(),
        actions: [
          if (_hasSearched)
            IconButton(
              icon: Icon(Icons.close, color: Colors.grey[600], size: 20.sp),
              onPressed: _clearSearch,
            ),
        ],
      ),
      body: _hasSearched ? _buildSearchResults() : _buildHistoryView(),
    );
  }

  /// 构建搜索结果页
  Widget _buildSearchResults() {
    return Column(
      children: [
        // Tab栏
        Container(
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(color: Colors.grey[200]!, width: 1),
            ),
          ),
          child: TabBar(
            controller: _tabController,
            isScrollable: true,
            tabAlignment: TabAlignment.start,
            labelColor: const Color(0xFFFF6B35),
            unselectedLabelColor: Colors.grey[600],
            labelStyle: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500),
            unselectedLabelStyle: TextStyle(fontSize: 14.sp),
            indicatorColor: const Color(0xFFFF6B35),
            indicatorSize: TabBarIndicatorSize.label,
            padding: EdgeInsets.zero,
            labelPadding: EdgeInsets.symmetric(horizontal: 16.w),
            tabs: [
              Tab(text: '全部 ${_getTabCount('all')}'),
              Tab(text: '售卖中 ${_getTabCount('selling')}'),
              Tab(text: '已售罄 ${_getTabCount('sold_out')}'),
              Tab(text: '已下架 ${_getTabCount('offline')}'),
              Tab(text: '审核中 ${_getTabCount('pending')}'),
            ],
          ),
        ),
        // 商品列表
        Expanded(
          child: _isLoading
              ? const Center(child: CircularProgressIndicator())
              : _buildDishList(),
        ),
      ],
    );
  }

  /// 构建商品列表
  Widget _buildDishList() {
    final dishes = _getFilteredDishes();
    if (dishes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.inbox_outlined, size: 60.sp, color: Colors.grey[300]),
            SizedBox(height: 16.h),
            Text(
              '没有找到相关商品',
              style: TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
            ),
          ],
        ),
      );
    }

    return ListView.separated(
      padding: EdgeInsets.symmetric(vertical: 12.h),
      itemCount: dishes.length + 1,
      separatorBuilder: (_, __) => Divider(height: 1, color: Colors.grey[100]),
      itemBuilder: (context, index) {
        if (index == dishes.length) {
          return Padding(
            padding: EdgeInsets.symmetric(vertical: 20.h),
            child: Center(
              child: Text(
                '没有更多商品了~',
                style: TextStyle(fontSize: 13.sp, color: Colors.grey[400]),
              ),
            ),
          );
        }
        return _buildDishCard(dishes[index]);
      },
    );
  }

  /// 构建商品卡片
  Widget _buildDishCard(Map<String, dynamic> dish) {
    final saleStatus = dish['sale_status'] ?? 'off_shelf';
    final auditStatus = dish['audit_status'] ?? 'draft';

    return Container(
      padding: EdgeInsets.all(12.w),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 商品图片
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: Container(
              width: 70.w,
              height: 70.w,
              color: Colors.grey[200],
              child: dish['thumbnail_image'] != null
                  ? Image.network(
                      dish['thumbnail_image'],
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) => Icon(
                        Icons.restaurant,
                        size: 30.sp,
                        color: Colors.grey[400],
                      ),
                    )
                  : Icon(Icons.restaurant,
                      size: 30.sp, color: Colors.grey[400]),
            ),
          ),
          SizedBox(width: 12.w),
          // 商品信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 商品名称（高亮关键词）
                _buildHighlightedName(dish['name'] ?? '未命名商品'),
                SizedBox(height: 4.h),
                // 月售
                Text(
                  '月售${dish['monthly_sales'] ?? 0}',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
                ),
                SizedBox(height: 4.h),
                // 价格
                Text(
                  '¥${dish['price'] ?? 0}',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFFF6B35),
                  ),
                ),
                SizedBox(height: 8.h),
                // 操作按钮
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    if (auditStatus == 'approved') ...[
                      if (saleStatus != 'sold_out')
                        _buildActionButton(
                          saleStatus == 'on_sale' ? '下架' : '上架',
                          onTap: () {},
                        ),
                      SizedBox(width: 8.w),
                      _buildActionButton(
                        saleStatus == 'sold_out' ? '取消售罄' : '售罄',
                        onTap: () {},
                      ),
                      SizedBox(width: 8.w),
                    ],
                    _buildActionButton('编辑', onTap: () {
                      Get.toNamed(AppRoutes.dishAdd, arguments: dish);
                    }),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建高亮名称
  Widget _buildHighlightedName(String name) {
    if (_currentKeyword.isEmpty) {
      return Text(
        name,
        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    final keyword = _currentKeyword.toLowerCase();
    final nameLower = name.toLowerCase();
    final index = nameLower.indexOf(keyword);

    if (index == -1) {
      return Text(
        name,
        style: TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500),
        maxLines: 2,
        overflow: TextOverflow.ellipsis,
      );
    }

    return RichText(
      maxLines: 2,
      overflow: TextOverflow.ellipsis,
      text: TextSpan(
        style: TextStyle(
            fontSize: 14.sp,
            fontWeight: FontWeight.w500,
            color: Colors.black87),
        children: [
          TextSpan(text: name.substring(0, index)),
          TextSpan(
            text: name.substring(index, index + _currentKeyword.length),
            style: const TextStyle(color: Color(0xFFFF6B35)),
          ),
          TextSpan(text: name.substring(index + _currentKeyword.length)),
        ],
      ),
    );
  }

  /// 构建操作按钮
  Widget _buildActionButton(String text, {required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(4),
        ),
        child: Text(
          text,
          style: TextStyle(fontSize: 12.sp, color: Colors.grey[700]),
        ),
      ),
    );
  }

  /// 构建历史搜索视图
  Widget _buildHistoryView() {
    if (_searchHistory.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.search, size: 60.sp, color: Colors.grey[300]),
            SizedBox(height: 16.h),
            Text(
              '请输入商品名称/品牌/条码查找',
              style: TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
            ),
          ],
        ),
      );
    }

    return SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  '历史搜索',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w500,
                    color: Colors.black87,
                  ),
                ),
                GestureDetector(
                  onTap: () {
                    showDialog(
                      context: context,
                      builder: (context) => AlertDialog(
                        title: const Text('确认'),
                        content: const Text('确定要清除所有搜索历史吗？'),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context),
                            child: const Text('取消'),
                          ),
                          TextButton(
                            onPressed: () {
                              _clearSearchHistory();
                              Navigator.pop(context);
                            },
                            child: const Text('确定'),
                          ),
                        ],
                      ),
                    );
                  },
                  child: Icon(Icons.delete_outline,
                      size: 20.sp, color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w),
            child: Wrap(
              spacing: 8.w,
              runSpacing: 8.h,
              children: _searchHistory.map((keyword) {
                return GestureDetector(
                  onTap: () => _doSearch(keyword),
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                    decoration: BoxDecoration(
                      color: Colors.grey[100],
                      borderRadius: BorderRadius.circular(4),
                    ),
                    child: Text(
                      keyword,
                      style:
                          TextStyle(fontSize: 13.sp, color: Colors.grey[700]),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建搜索栏
  Widget _buildSearchBar() {
    return Container(
      height: 36.h,
      decoration: BoxDecoration(
        color: Colors.grey[100],
        borderRadius: BorderRadius.circular(18),
      ),
      child: TextField(
        controller: _searchController,
        focusNode: _searchFocusNode,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: '请输入商品名称/品牌/条码查找',
          hintStyle: TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
          prefixIcon: Icon(Icons.search, size: 20.sp, color: Colors.grey[400]),
          suffixIcon: _searchController.text.isNotEmpty
              ? IconButton(
                  icon: Icon(Icons.clear, size: 18.sp, color: Colors.grey[400]),
                  onPressed: _clearSearch,
                )
              : null,
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(vertical: 8.h),
        ),
        style: TextStyle(fontSize: 14.sp, color: Colors.black87),
        onChanged: (value) => setState(() {}),
        onSubmitted: (value) => _doSearch(value),
      ),
    );
  }
}

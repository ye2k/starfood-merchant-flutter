import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../routes/app_routes.dart';
import '../../services/dish_service.dart';
import '../../widgets/weight_items_dialog.dart';
import 'category_management_page.dart';
import 'dish_search_page.dart';

class DishListPage extends StatefulWidget {
  const DishListPage({super.key});

  @override
  State<DishListPage> createState() => _DishListPageState();
}

class _DishListPageState extends State<DishListPage>
    with TickerProviderStateMixin {
  // 一级Tab: 菜品/套餐
  late TabController _mainTabController;
  // 二级Tab: 状态筛选（菜品用）
  late TabController _dishStatusTabController;
  // 二级Tab: 状态筛选（套餐用）
  late TabController _mealSetStatusTabController;

  final DishService _dishService = DishService();

  // 分类数据
  List<Map<String, dynamic>> _categories = [];
  String? _selectedCategoryId; // null 表示选中"全部"
  bool _loadingCategories = true;

  // 菜品数据
  List<Map<String, dynamic>> _allDishes = [];
  Map<String, dynamic>? _summary;
  bool _loadingDishes = true;
  String? _searchKeyword; // 搜索关键词

  // 套餐数据
  List<Map<String, dynamic>> _allMealSets = [];
  bool _loadingMealSets = true;

  @override
  void initState() {
    super.initState();
    // 一级Tab（菜品/套餐）
    _mainTabController = TabController(length: 2, vsync: this);
    _mainTabController.addListener(() {
      if (mounted) {
        setState(() {});
        // 切换到套餐Tab时加载套餐数据
        if (_mainTabController.index == 1 && _allMealSets.isEmpty) {
          _loadMealSetData();
        }
      }
    });

    // 二级Tab（菜品状态筛选）
    _dishStatusTabController = TabController(length: 6, vsync: this);
    _dishStatusTabController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });

    // 二级Tab（套餐状态筛选）
    _mealSetStatusTabController = TabController(length: 4, vsync: this);
    _mealSetStatusTabController.addListener(() {
      if (mounted) {
        setState(() {});
      }
    });

    _loadData();
  }

  @override
  void dispose() {
    _mainTabController.dispose();
    _dishStatusTabController.dispose();
    _mealSetStatusTabController.dispose();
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
        keyword: _searchKeyword,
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

  /// 加载套餐数据
  Future<void> _loadMealSetData() async {
    setState(() {
      _loadingMealSets = true;
    });

    try {
      final mealSets = await _dishService.getMealSets();

      setState(() {
        _allMealSets = mealSets;
        _loadingMealSets = false;
      });

      print('✅ 套餐加载成功：${_allMealSets.length} 个套餐');
    } catch (e) {
      setState(() {
        _loadingMealSets = false;
      });
      Fluttertoast.showToast(msg: '套餐加载失败：$e');
      print('❌ 套餐加载失败：$e');
    }
  }

  /// 构建菜品状态Tab
  Widget _buildDishStatusTabs() {
    return TabBar(
      controller: _dishStatusTabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: EdgeInsets.zero,
      labelPadding: EdgeInsets.symmetric(horizontal: 16.w),
      tabs: [
        Tab(text: '全部 ${_getTabCount("all")}'),
        Tab(text: '售卖中 ${_getTabCount("selling")}'),
        Tab(text: '已售罄 ${_getTabCount("sold_out")}'),
        Tab(text: '已下架 ${_getTabCount("offline")}'),
        Tab(text: '审核中 ${_getTabCount("pending")}'),
        Tab(text: '审核不通过 ${_getTabCount("rejected")}'),
      ],
    );
  }

  /// 构建套餐状态Tab
  Widget _buildMealSetStatusTabs() {
    return TabBar(
      controller: _mealSetStatusTabController,
      isScrollable: true,
      tabAlignment: TabAlignment.start,
      padding: EdgeInsets.zero,
      labelPadding: EdgeInsets.symmetric(horizontal: 16.w),
      tabs: [
        Tab(text: '全部 ${_getMealSetTabCount("all")}'),
        Tab(text: '待审核 ${_getMealSetTabCount("pending")}'),
        Tab(text: '已上架 ${_getMealSetTabCount("active")}'),
        Tab(text: '已下架 ${_getMealSetTabCount("inactive")}'),
      ],
    );
  }

  /// 获取套餐Tab对应的数量
  int _getMealSetTabCount(String type) {
    return _allMealSets.where((mealSet) {
      final auditStatus = mealSet['audit_status'] ?? '';
      final isActive = mealSet['is_active'] ?? false;

      switch (type) {
        case 'all':
          return true;
        case 'pending':
          return auditStatus == 'pending';
        case 'active':
          return auditStatus == 'approved' && isActive;
        case 'inactive':
          return auditStatus == 'approved' && !isActive;
        default:
          return true;
      }
    }).length;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[100],
      appBar: AppBar(
        title: const Text('商品管理'),
        actions: [
          IconButton(
            icon: const Icon(Icons.search),
            onPressed: () async {
              // 跳转到搜索页面
              final result = await Get.to(() => const DishSearchPage());
              if (result != null && result is String) {
                setState(() {
                  _searchKeyword = result;
                });
                _loadData();
              }
            },
          ),
        ],
        bottom: PreferredSize(
          preferredSize: Size.fromHeight(90.h),
          child: Column(
            children: [
              // 一级Tab: 菜品/套餐
              TabBar(
                controller: _mainTabController,
                indicatorColor: const Color(0xFFFF6B35),
                labelColor: const Color(0xFFFF6B35),
                unselectedLabelColor: Colors.black54,
                labelStyle: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
                ),
                tabs: const [
                  Tab(text: '菜品'),
                  Tab(text: '套餐'),
                ],
              ),
              // 二级Tab: 状态筛选
              _mainTabController.index == 0
                  ? _buildDishStatusTabs()
                  : _buildMealSetStatusTabs(),
            ],
          ),
        ),
      ),
      body: TabBarView(
        controller: _mainTabController,
        children: [
          // 菜品Tab内容
          _buildDishTabContent(),
          // 套餐Tab内容
          _buildMealSetTabContent(),
        ],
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
          child: _mainTabController.index == 0
              ? _buildDishBottomBar()
              : _buildMealSetBottomBar(),
        ),
      ),
    );
  }

  /// 获取Tab对应的菜品数量
  int _getTabCount(String type) {
    return _allDishes.where((dish) {
      final auditStatus = dish['audit_status'] ?? '';
      final saleStatus = dish['sale_status'] ?? 'off_shelf';

      switch (type) {
        case 'all':
          return true;
        case 'offline':
          return auditStatus == 'approved' && saleStatus == 'off_shelf';
        case 'selling':
          return auditStatus == 'approved' && saleStatus == 'on_sale';
        case 'sold_out':
          return saleStatus == 'sold_out';
        case 'pending':
          return auditStatus == 'pending';
        case 'rejected':
          return auditStatus == 'rejected';
        default:
          return true;
      }
    }).length;
  }

  /// 根据当前Tab获取菜品筛选类型
  String _getCurrentDishTabType() {
    switch (_dishStatusTabController.index) {
      case 0:
        return 'all';
      case 1:
        return 'selling';
      case 2:
        return 'sold_out';
      case 3:
        return 'offline';
      case 4:
        return 'pending';
      case 5:
        return 'rejected';
      default:
        return 'all';
    }
  }

  /// 构建菜品Tab的完整内容
  Widget _buildDishTabContent() {
    return Row(
      children: [
        // 左侧分类列表
        _buildLeftCategoryList(),

        // 右侧菜品列表
        Expanded(
          child: Column(
            children: [
              // 搜索关键词标签
              if (_searchKeyword != null && _searchKeyword!.isNotEmpty)
                Container(
                  width: double.infinity,
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  color: Colors.blue[50],
                  child: Row(
                    children: [
                      Icon(Icons.search, size: 16.sp, color: Colors.blue[700]),
                      SizedBox(width: 4.w),
                      Text(
                        '搜索: ',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.blue[700],
                        ),
                      ),
                      Expanded(
                        child: Text(
                          _searchKeyword!,
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.blue[900],
                            fontWeight: FontWeight.w500,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      GestureDetector(
                        onTap: () {
                          setState(() {
                            _searchKeyword = null;
                          });
                          _loadData();
                        },
                        child: Icon(
                          Icons.close,
                          size: 18.sp,
                          color: Colors.blue[700],
                        ),
                      ),
                    ],
                  ),
                ),
              // 菜品列表TabBarView
              Expanded(
                child: TabBarView(
                  controller: _dishStatusTabController,
                  children: [
                    _buildDishList('all'), // 全部
                    _buildDishList('selling'), // 售卖中
                    _buildDishList('sold_out'), // 已售罄
                    _buildDishList('offline'), // 已下架
                    _buildDishList('pending'), // 审核中
                    _buildDishList('rejected'), // 审核不通过
                  ],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建套餐Tab的完整内容
  Widget _buildMealSetTabContent() {
    return TabBarView(
      controller: _mealSetStatusTabController,
      children: [
        _buildMealSetList('all'), // 全部
        _buildMealSetList('pending'), // 待审核
        _buildMealSetList('active'), // 已上架
        _buildMealSetList('inactive'), // 已下架
      ],
    );
  }

  /// 根据Tab类型和分类ID获取菜品数量
  int _getDishCountForCategory(String categoryId, String tabType) {
    // 筛选出符合分类和Tab条件的菜品
    final dishes = _allDishes.where((dish) {
      // 分类筛选（'all'或null表示全部）
      if (categoryId != 'all' && categoryId != null) {
        if (dish['category_id']?.toString() != categoryId) {
          return false;
        }
      }

      // Tab状态筛选
      final auditStatus = dish['audit_status'] ?? '';
      final saleStatus = dish['sale_status'] ?? 'off_shelf';

      switch (tabType) {
        case 'all':
          return true;
        case 'offline':
          return auditStatus == 'approved' && saleStatus == 'off_shelf';
        case 'selling':
          return auditStatus == 'approved' && saleStatus == 'on_sale';
        case 'sold_out':
          return saleStatus == 'sold_out';
        case 'pending':
          return auditStatus == 'pending';
        case 'rejected':
          return auditStatus == 'rejected';
        default:
          return true;
      }
    }).toList();

    return dishes.length;
  }

  /// 左侧垂直分类列表
  Widget _buildLeftCategoryList() {
    if (_loadingCategories) {
      return Container(
        width: 100.w,
        color: Colors.grey[100],
        child: const Center(
          child: CircularProgressIndicator(),
        ),
      );
    }

    final currentTabType = _getCurrentDishTabType();

    // 构建完整的分类列表（"全部" + 实际分类）
    final allCategories = [
      {'id': null, 'name': '全部'}, // "全部"分类，id为null
      ..._categories,
    ];

    return Container(
      width: 100.w,
      decoration: BoxDecoration(
        color: Colors.grey[50],
        border: Border(
          right: BorderSide(
            color: Colors.grey[200]!,
            width: 1,
          ),
        ),
      ),
      child: ListView.builder(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        itemCount: allCategories.length,
        itemBuilder: (context, index) {
          final category = allCategories[index];
          final categoryId = category['id']?.toString();
          final isSelected = _selectedCategoryId == categoryId;

          // 根据当前Tab动态计算分类下的菜品数量
          final dishCount = _getDishCountForCategory(
            categoryId ?? 'all',
            currentTabType,
          );

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategoryId = categoryId; // null表示全部
              });
              // 刷新菜品列表
              _loadData();
            },
            onLongPress: () {
              // 长按编辑分类（全部分类不能编辑）
              if (categoryId != null) {
                _showCategoryMenu(category);
              }
            },
            child: Container(
              margin: EdgeInsets.symmetric(vertical: 2.h),
              padding: EdgeInsets.only(
                left: isSelected ? 16.w : 12.w, // 选中时左侧padding更大
                right: 12.w,
                top: 12.h,
                bottom: 12.h,
              ),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.transparent,
              ),
              child: Stack(
                children: [
                  // 左侧橙色竖条（居中显示，靠左放置）
                  // if (isSelected)
                  //   Positioned(
                  //     left: 0.w, // 相对于padding后的内容区域，往左偏移
                  //     top: 0,
                  //     bottom: 0,
                  //     child: Center(
                  //       child: Container(
                  //         width: 2.w,
                  //         height: 15.h, // 缩小高度
                  //         decoration: BoxDecoration(
                  //           color: const Color(0xFFFF6B35),
                  //           borderRadius: BorderRadius.circular(2),
                  //         ),
                  //       ),
                  //     ),
                  //   ),
                  // 分类文字
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Text(
                        category['name'],
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: isSelected
                              ? const Color(0xFFFF6B35)
                              : Colors.black87,
                          fontWeight:
                              isSelected ? FontWeight.bold : FontWeight.normal,
                        ),
                        textAlign: TextAlign.center,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  /// 底部文字按钮构建器
  Widget _buildBottomTextButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    bool isHighlight = false,
  }) {
    return Expanded(
      child: InkWell(
        onTap: onTap,
        child: Container(
          padding: EdgeInsets.symmetric(vertical: 12.h),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(
                icon,
                size: 16.sp,
                color: isHighlight ? const Color(0xFFFF6B35) : Colors.black87,
              ),
              SizedBox(width: 4.w),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13.sp,
                  color: isHighlight ? const Color(0xFFFF6B35) : Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 菜品Tab底部导航栏
  Widget _buildDishBottomBar() {
    return Row(
      children: [
        // 管理分类
        _buildBottomTextButton(
          icon: Icons.menu,
          label: '管理分类',
          onTap: () async {
            await Get.to(() => const CategoryManagementPage());
            _loadData();
          },
        ),
        Container(width: 1, height: 30.h, color: Colors.grey[300]),
        // 商品排序
        _buildBottomTextButton(
          icon: Icons.swap_vert,
          label: '商品排序',
          onTap: () {
            Fluttertoast.showToast(msg: '商品排序功能开发中');
          },
        ),
        Container(width: 1, height: 30.h, color: Colors.grey[300]),
        // 批量修改
        _buildBottomTextButton(
          icon: Icons.edit_note,
          label: '批量修改',
          onTap: () {
            Fluttertoast.showToast(msg: '批量修改功能开发中');
          },
        ),
        Container(width: 1, height: 30.h, color: Colors.grey[300]),
        // 新建菜品
        _buildBottomTextButton(
          icon: Icons.add,
          label: '新建菜品',
          isHighlight: true,
          onTap: () {
            Get.toNamed(AppRoutes.dishAdd);
          },
        ),
      ],
    );
  }

  /// 套餐Tab底部导航栏
  Widget _buildMealSetBottomBar() {
    return Row(
      children: [
        // 套餐排序
        _buildBottomTextButton(
          icon: Icons.swap_vert,
          label: '套餐排序',
          onTap: () {
            Fluttertoast.showToast(msg: '套餐排序功能开发中');
          },
        ),
        Container(width: 1, height: 30.h, color: Colors.grey[300]),
        // 批量上下架
        _buildBottomTextButton(
          icon: Icons.toggle_on_outlined,
          label: '批量上下架',
          onTap: () {
            Fluttertoast.showToast(msg: '批量上下架功能开发中');
          },
        ),
        Container(width: 1, height: 30.h, color: Colors.grey[300]),
        // 新建套餐
        _buildBottomTextButton(
          icon: Icons.add,
          label: '新建套餐',
          isHighlight: true,
          onTap: () async {
            if (_allMealSets.isNotEmpty) {
              // 自动拉取选中的配置直接进入
              showDialog(
                context: context,
                barrierDismissible: false,
                builder: (context) => const Center(
                  child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
                ),
              );
              try {
                final typeConfigs = await _dishService.getMealSetTypeConfigs();
                if (mounted) Navigator.pop(context); // 关掉 Loading

                final List<String> selectedNames = typeConfigs
                    .where((cfg) => cfg['is_enabled'] == true)
                    .map((cfg) => cfg['name'].toString())
                    .toList();

                if (selectedNames.isNotEmpty) {
                  Get.toNamed(
                    AppRoutes.mealSetAdd,
                    arguments: {'selected_types': selectedNames},
                  );
                  return;
                }
              } catch (e) {
                if (mounted) Navigator.pop(context); // 关掉 Loading
                print('自动加载套餐配置异常: $e');
              }
            }

            _showMealSetTypeSelectionDialog(context);
          },
        ),
      ],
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
      final saleStatus = dish['sale_status'] ?? 'off_shelf';

      switch (type) {
        case 'all':
          return true;
        case 'offline':
          return auditStatus == 'approved' && saleStatus == 'off_shelf';
        case 'selling':
          return auditStatus == 'approved' && saleStatus == 'on_sale';
        case 'sold_out':
          return saleStatus == 'sold_out';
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

    return Container(
      color: Colors.white,
      child: ListView.builder(
        padding: EdgeInsets.zero,
        itemCount: dishes.length,
        itemBuilder: (context, index) {
          final dish = dishes[index];
          return _buildDishCard(dish);
        },
      ),
    );
  }

  /// 构建套餐列表
  Widget _buildMealSetList(String type) {
    if (_loadingMealSets) {
      return const Center(
        child: CircularProgressIndicator(),
      );
    }

    // 根据 tab 类型筛选套餐
    List<Map<String, dynamic>> mealSets = _allMealSets.where((mealSet) {
      final auditStatus = mealSet['audit_status'] ?? '';
      final isActive = mealSet['is_active'] ?? false;

      switch (type) {
        case 'all':
          return true;
        case 'pending':
          return auditStatus == 'pending';
        case 'active':
          return auditStatus == 'approved' && isActive;
        case 'inactive':
          return auditStatus == 'approved' && !isActive;
        default:
          return true;
      }
    }).toList();

    if (mealSets.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.card_giftcard,
              size: 80.sp,
              color: Colors.grey[300],
            ),
            SizedBox(height: 16.h),
            Text(
              '暂无套餐',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey,
              ),
            ),
            SizedBox(height: 8.h),
            TextButton(
              onPressed: () {
                _showMealSetTypeSelectionDialog(context);
              },
              child: const Text('立即添加'),
            ),
          ],
        ),
      );
    }

    return Container(
      color: Colors.white,
      child: ListView.builder(
        padding: EdgeInsets.all(12.w),
        itemCount: mealSets.length,
        itemBuilder: (context, index) {
          final mealSet = mealSets[index];
          return _buildMealSetCard(mealSet);
        },
      ),
    );
  }

  /// 构建套餐卡片
  Widget _buildMealSetCard(Map<String, dynamic> mealSet) {
    final auditStatus = mealSet['audit_status'] ?? 'draft';
    final isActive = mealSet['is_active'] ?? false;

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 套餐名称和状态
          Row(
            children: [
              Expanded(
                child: Text(
                  mealSet['name'] ?? '未命名套餐',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              // 状态标签
              if (auditStatus == 'pending')
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.orange[50],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '待审核',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.orange[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              if (auditStatus == 'approved' && !isActive)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: Colors.grey[100],
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    '已下架',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.grey[600],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 8.h),
          // 月售和人数
          Row(
            children: [
              Text(
                '月售${mealSet['monthly_sales'] ?? 0}',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[500],
                ),
              ),
              SizedBox(width: 12.w),
              Icon(Icons.people, size: 14.sp, color: Colors.grey[500]),
              SizedBox(width: 4.w),
              Text(
                '${mealSet['serves_count'] ?? 2}人份',
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          // 价格
          Row(
            children: [
              Text(
                '¥${mealSet['set_price']}',
                style: TextStyle(
                  fontSize: 18.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFF6B35),
                ),
              ),
              if (mealSet['original_price'] != null) ...[
                SizedBox(width: 8.w),
                Text(
                  '¥${mealSet['original_price']}',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[500],
                    decoration: TextDecoration.lineThrough,
                  ),
                ),
              ],
            ],
          ),
          SizedBox(height: 10.h),
          // 操作按钮
          Row(
            mainAxisAlignment: MainAxisAlignment.end,
            children: [
              if (auditStatus == 'approved') ...[
                _buildActionButton(
                  isActive ? '下架' : '上架',
                  onTap: () {
                    _toggleMealSetActive(mealSet);
                  },
                ),
                SizedBox(width: 8.w),
              ],
              _buildActionButton(
                '编辑',
                onTap: () {
                  _editMealSet(mealSet);
                },
              ),
            ],
          ),
        ],
      ),
    );
  }

  /// 切换套餐上下架
  void _toggleMealSetActive(Map<String, dynamic> mealSet) {
    final isActive = mealSet['is_active'] ?? false;
    final action = isActive ? '下架' : '上架';
    final mealSetName = mealSet['name'] ?? '未命名套餐';

    showDialog(
      context: context,
      barrierColor: Colors.black.withOpacity(0.5),
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        elevation: 10,
        child: Container(
          width: 300.w,
          padding: EdgeInsets.all(24.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(20.r),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
              Container(
                width: 64.w,
                height: 64.w,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isActive
                        ? [
                            const Color(0xFFFF6B35).withOpacity(0.2),
                            const Color(0xFFFF8C5A).withOpacity(0.1),
                          ]
                        : [
                            const Color(0xFF4CAF50).withOpacity(0.2),
                            const Color(0xFF66BB6A).withOpacity(0.1),
                          ],
                  ),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  isActive
                      ? Icons.visibility_off_rounded
                      : Icons.visibility_rounded,
                  size: 32.sp,
                  color: isActive
                      ? const Color(0xFFFF6B35)
                      : const Color(0xFF4CAF50),
                ),
              ),
              SizedBox(height: 20.h),

              // 标题
              Text(
                '确认$action',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 16.h),

              // 套餐名称
              Container(
                width: double.infinity,
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                decoration: BoxDecoration(
                  color: Colors.grey[50],
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: Colors.grey[200]!, width: 1),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '套餐名称',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[600],
                      ),
                    ),
                    SizedBox(height: 4.h),
                    Text(
                      mealSetName,
                      style: TextStyle(
                        fontSize: 15.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              // 提示信息
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(12.w),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: isActive
                        ? [
                            const Color(0xFFFF6B35).withOpacity(0.1),
                            const Color(0xFFFF8C5A).withOpacity(0.05),
                          ]
                        : [
                            const Color(0xFF4CAF50).withOpacity(0.1),
                            const Color(0xFF66BB6A).withOpacity(0.05),
                          ],
                  ),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: isActive
                        ? const Color(0xFFFF6B35).withOpacity(0.3)
                        : const Color(0xFF4CAF50).withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Row(
                  children: [
                    Icon(
                      Icons.info_outline_rounded,
                      size: 20.sp,
                      color: isActive
                          ? const Color(0xFFFF6B35)
                          : const Color(0xFF4CAF50),
                    ),
                    SizedBox(width: 10.w),
                    Expanded(
                      child: Text(
                        isActive ? '$action后顾客将无法看到此套餐' : '$action后顾客可以购买此套餐',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.grey[700],
                          height: 1.4,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              SizedBox(height: 24.h),

              // 按钮
              Row(
                children: [
                  // 取消按钮
                  Expanded(
                    child: Container(
                      height: 44.h,
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: TextButton(
                        onPressed: () => Navigator.pop(context),
                        style: TextButton.styleFrom(
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          '取消',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  // 确认按钮
                  Expanded(
                    child: Container(
                      height: 44.h,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isActive
                              ? [
                                  const Color(0xFFFF6B35),
                                  const Color(0xFFFF8C5A)
                                ]
                              : [
                                  const Color(0xFF4CAF50),
                                  const Color(0xFF66BB6A)
                                ],
                        ),
                        borderRadius: BorderRadius.circular(12.r),
                        boxShadow: [
                          BoxShadow(
                            color: (isActive
                                    ? const Color(0xFFFF6B35)
                                    : const Color(0xFF4CAF50))
                                .withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(context);
                          await _doToggleMealSetActive(mealSet, !isActive);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: Colors.transparent,
                          shadowColor: Colors.transparent,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12.r),
                          ),
                        ),
                        child: Text(
                          '确认$action',
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 执行套餐上下架操作
  Future<void> _doToggleMealSetActive(
      Map<String, dynamic> mealSet, bool targetActive) async {
    final mealSetId = mealSet['id'];

    try {
      // 显示加载对话框
      showDialog(
        context: context,
        barrierDismissible: false,
        builder: (context) => const Center(
          child: CircularProgressIndicator(),
        ),
      );

      // 调用API
      final newIsActive = await _dishService.toggleMealSetActive(mealSetId);

      // 关闭加载对话框
      if (mounted) Navigator.pop(context);

      // 更新本地数据
      setState(() {
        mealSet['is_active'] = newIsActive;
      });

      final action = newIsActive ? '上架' : '下架';
      Fluttertoast.showToast(msg: '✅ $action成功');
    } catch (e) {
      // 关闭加载对话框
      if (mounted) Navigator.pop(context);

      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(msg: '❌ $errorMsg');
    }
  }

  void _showMealSetTypeSelectionDialog(BuildContext context) async {
    // 显示加载 Loading 的 Dialog
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
      ),
    );

    List<Map<String, dynamic>> typeConfigs = [];
    try {
      typeConfigs = await _dishService.getMealSetTypeConfigs();
      if (mounted) Navigator.pop(context); // 关掉 Loading
    } catch (e) {
      if (mounted) Navigator.pop(context); // 关掉 Loading
      Fluttertoast.showToast(msg: '加载套餐分类配置失败: $e');
      return;
    }

    if (typeConfigs.isEmpty) {
      Fluttertoast.showToast(msg: '未获取到套餐分类数据');
      return;
    }

    // 默认选中的套餐类别 ID 列表（is_enabled == true 的）
    List<int> selectedIds = typeConfigs
        .where((cfg) => cfg['is_enabled'] == true)
        .map((cfg) => int.parse(cfg['id'].toString()))
        .toList();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                '选择套餐类型',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '请至少选择 1 个，最多选择 3 个类型：',
                      style: TextStyle(fontSize: 13, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    ...typeConfigs.map((typeConfig) {
                      final int typeId = int.parse(typeConfig['id'].toString());
                      final String typeName = typeConfig['name'].toString();
                      final isChecked = selectedIds.contains(typeId);

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9F9F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFEEEEEE)),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              activeColor: const Color(0xFFFF6B35),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                              value: isChecked,
                              onChanged: (val) {
                                setDialogState(() {
                                  if (val == true) {
                                    if (selectedIds.length < 3) {
                                      selectedIds.add(typeId);
                                    } else {
                                      Fluttertoast.showToast(
                                          msg: '最多只能选择 3 个类型');
                                    }
                                  } else {
                                    selectedIds.remove(typeId);
                                  }
                                });
                              },
                            ),
                            Expanded(
                              child: Text(
                                typeName,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.redAccent, size: 20),
                              onPressed: () async {
                                bool confirmDelete = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('确认删除类型'),
                                        content: Text('确定要删除“$typeName”套餐类型吗？'),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text('取消',
                                                style: TextStyle(
                                                    color: Colors.grey)),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('删除',
                                                style: TextStyle(
                                                    color: Colors.red)),
                                          ),
                                        ],
                                      ),
                                    ) ??
                                    false;

                                if (confirmDelete) {
                                  try {
                                    await _dishService
                                        .deleteMealSetType(typeId);
                                    Fluttertoast.showToast(msg: '删除成功');

                                    final newConfigs = await _dishService
                                        .getMealSetTypeConfigs();
                                    setDialogState(() {
                                      typeConfigs = newConfigs;
                                      selectedIds.remove(typeId);
                                    });
                                  } catch (e) {
                                    final errorMsg = e
                                        .toString()
                                        .replaceAll('Exception: ', '');
                                    Fluttertoast.showToast(msg: errorMsg);
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: selectedIds.isEmpty
                        ? Colors.grey[300]
                        : const Color(0xFFFF6B35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  onPressed: selectedIds.isEmpty
                      ? null
                      : () async {
                          // 显示提交 Loading
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (context) => const Center(
                              child: CircularProgressIndicator(
                                  color: Color(0xFFFF6B35)),
                            ),
                          );

                          try {
                            // 构造要提交的完整配置状态
                            List<Map<String, dynamic>> submitConfigs =
                                typeConfigs.map((cfg) {
                              final int id = int.parse(cfg['id'].toString());
                              return {
                                'id': id,
                                'is_enabled': selectedIds.contains(id),
                              };
                            }).toList();

                            await _dishService
                                .saveMealSetTypeConfigs(submitConfigs);

                            if (context.mounted) {
                              Navigator.pop(context); // 关掉提交 Loading
                              Navigator.pop(context); // 关掉选择 Dialog
                            }

                            // 找出被选中的那些类型的名称，传递给新建套餐页面
                            List<String> selectedNames = typeConfigs
                                .where((cfg) => selectedIds
                                    .contains(int.parse(cfg['id'].toString())))
                                .map((cfg) => cfg['name'].toString())
                                .toList();

                            Get.toNamed(
                              AppRoutes.mealSetAdd,
                              arguments: {'selected_types': selectedNames},
                            );
                          } catch (e) {
                            if (context.mounted)
                              Navigator.pop(context); // 关掉提交 Loading
                            Fluttertoast.showToast(msg: '保存选择失败：$e');
                          }
                        },
                  child: Text(
                    '确认并创建',
                    style: TextStyle(
                      color:
                          selectedIds.isEmpty ? Colors.grey[600] : Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// 编辑套餐
  void _editMealSet(Map<String, dynamic> mealSet) async {
    final result = await Get.toNamed(
      AppRoutes.mealSetAdd,
      arguments: mealSet,
    );

    // 如果返回true表示有修改，刷新列表
    if (result == true) {
      _loadMealSetData();
    }
  }

  /// 获取菜品状态标签
  String _getStatusLabel(String auditStatus, String saleStatus) {
    // 优先级：审核中 > 审核不通过 > 已售罄 > 已下架
    if (auditStatus == 'pending') {
      return '审核中';
    } else if (auditStatus == 'rejected') {
      return '审核不通过';
    } else if (saleStatus == 'sold_out') {
      return '已售罄';
    } else if (saleStatus == 'off_shelf') {
      return '已下架';
    }
    return '';
  }

  Widget _buildDishCard(Map<String, dynamic> dish) {
    final saleStatus = dish['sale_status'] ?? 'off_shelf';
    final isAvailable = saleStatus == 'on_sale';
    final auditStatus = dish['audit_status'] ?? 'draft';
    final isEphemeralEnded = dish['is_ephemeral_ended'] == true;
    debugPrint(
        '🌸 [昙花一现] dish=${dish['name']}, id=${dish['id']}, is_ephemeral_ended=${dish['is_ephemeral_ended']}, isEphemeralEnded=$isEphemeralEnded');

    return Container(
      margin: EdgeInsets.only(bottom: 4.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Padding(
        padding: EdgeInsets.all(12.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 上半部分：图片 + 信息
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 菜品图片（带下架遮罩）
                Stack(
                  children: [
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
                                errorBuilder: (context, error, stackTrace) {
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
                    // 状态遮罩（底部四分之一）
                    if (!isAvailable ||
                        saleStatus == 'sold_out' ||
                        auditStatus == 'pending' ||
                        auditStatus == 'rejected')
                      Positioned(
                        bottom: 0,
                        left: 0,
                        right: 0,
                        height: 70.w * 0.25, // 图片高度的四分之一
                        child: ClipRRect(
                          borderRadius: const BorderRadius.only(
                            bottomLeft: Radius.circular(4),
                            bottomRight: Radius.circular(4),
                          ),
                          child: Container(
                            color: Colors.black.withOpacity(0.6),
                            alignment: Alignment.center,
                            child: Text(
                              _getStatusLabel(auditStatus, saleStatus),
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.sp,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                SizedBox(width: 12.w),
                // 菜品信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      // 菜品名称
                      Text(
                        dish['name'] ?? '未命名菜品',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 6.h),
                      // 昙花一现标签
                      if (isEphemeralEnded) ...[
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 6.w, vertical: 2.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFFF0E6),
                            borderRadius: BorderRadius.circular(4.r),
                            border: Border.all(
                                color:
                                    const Color(0xFFFF6B35).withOpacity(0.5)),
                          ),
                          child: Text(
                            '昙花一现',
                            style: TextStyle(
                              fontSize: 10.sp,
                              color: const Color(0xFFFF6B35),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ),
                        SizedBox(height: 4.h),
                      ],
                      // 驳回原因（审核不通过时显示）
                      if (auditStatus == 'rejected' &&
                          dish['rejection_info'] != null)
                        Padding(
                          padding: EdgeInsets.only(bottom: 6.h),
                          child: Text(
                            '❌ ${dish['rejection_info']['reason'] ?? '审核不通过'}',
                            style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.red[600],
                            ),
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      // 月售
                      Text(
                        '月售${dish['monthly_sales'] ?? 0}',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[500],
                        ),
                      ),
                      SizedBox(height: 8.h),
                      // 价格 + 克数
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Text(
                            '¥${dish['price'] ?? '0'}',
                            style: TextStyle(
                              fontSize: 16.sp,
                              fontWeight: FontWeight.bold,
                              color: const Color(0xFFFF6B35),
                            ),
                          ),
                          Builder(builder: (ctx) {
                            final items = dish['weight_items'] as List?;
                            String? weightLabel;
                            if (items != null && items.isNotEmpty) {
                              num total = 0;
                              final allMl =
                                  items.every((e) => e['unit'] == 'ml');
                              for (final e in items) {
                                total += num.tryParse(
                                        e['value']?.toString() ?? '') ??
                                    0;
                              }
                              weightLabel = '总克数：$total${allMl ? 'ml' : 'g'}';
                            } else if (dish['weight_grams'] != null) {
                              weightLabel = '总克数：${dish['weight_grams']}g';
                            }
                            if (weightLabel == null)
                              return const SizedBox.shrink();
                            final hasDetail = items != null && items.isNotEmpty;
                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                SizedBox(width: 6.w),
                                GestureDetector(
                                  onTap: hasDetail
                                      ? () => showWeightItemsDialog(ctx, items)
                                      : null,
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                        horizontal: 5.w, vertical: 1.h),
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF0F9F4),
                                      borderRadius: BorderRadius.circular(4.r),
                                      border: Border.all(
                                          color: const Color(0xFF16A34A)
                                              .withOpacity(0.3)),
                                    ),
                                    child: Row(
                                      mainAxisSize: MainAxisSize.min,
                                      children: [
                                        Text(weightLabel,
                                            style: TextStyle(
                                                fontSize: 11.sp,
                                                color:
                                                    const Color(0xFF15803D))),
                                        if (hasDetail) ...[
                                          SizedBox(width: 2.w),
                                          Icon(Icons.info_outline,
                                              size: 10.sp,
                                              color: const Color(0xFF15803D)),
                                        ],
                                      ],
                                    ),
                                  ),
                                ),
                              ],
                            );
                          }),
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
            SizedBox(height: 10.h),
            // 操作按钮
            Row(
              mainAxisAlignment: MainAxisAlignment.end,
              children: [
                // 审核中和审核不通过的菜品不显示上架/下架/售罄按钮
                if (auditStatus == 'approved') ...[
                  // 上架/下架按钮（售罄状态不显示）
                  if (saleStatus != 'sold_out')
                    isEphemeralEnded && !isAvailable
                        ? _buildActionButton(
                            '上架',
                            onTap: null,
                            disabled: true,
                            tooltip: '昙花一现活动已结束，无法重新上架',
                          )
                        : _buildActionButton(
                            isAvailable ? '下架' : '上架',
                            onTap: () => _toggleDishAvailability(dish),
                          ),
                  if (saleStatus != 'sold_out') SizedBox(width: 8.w),
                  // 售罄/取消售罄按钮
                  _buildActionButton(
                    saleStatus == 'sold_out' ? '取消售罄' : '售罄',
                    onTap: () {
                      _toggleSoldOut(dish);
                    },
                  ),
                  SizedBox(width: 8.w),
                ],
                // 编辑按钮（所有状态都显示）
                _buildActionButton(
                  '编辑',
                  onTap: () {
                    Get.toNamed(AppRoutes.dishAdd, arguments: dish);
                  },
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  /// 操作按钮构建器
  Widget _buildActionButton(String label,
      {required VoidCallback? onTap, bool disabled = false, String? tooltip}) {
    final widget = GestureDetector(
      onTap: disabled ? null : onTap,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        decoration: BoxDecoration(
          border: Border.all(
              color: disabled ? Colors.grey[200]! : Colors.grey[300]!),
          borderRadius: BorderRadius.circular(4),
          color: disabled ? Colors.grey[100] : null,
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12.sp,
            color: disabled ? Colors.grey[400] : Colors.black87,
          ),
        ),
      ),
    );
    if (disabled && tooltip != null) {
      return Tooltip(message: tooltip, child: widget);
    }
    return widget;
  }

  /// 显示新建选项（菜品/套餐）
  void _showCreateOptions() {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (context) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 40.w,
                height: 4.h,
                margin: EdgeInsets.symmetric(vertical: 12.h),
                decoration: BoxDecoration(
                  color: Colors.grey[300],
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              ListTile(
                leading: Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.restaurant_menu,
                    color: const Color(0xFFFF6B35),
                    size: 24.sp,
                  ),
                ),
                title: Text(
                  '新建菜品',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                subtitle: Text(
                  '添加单品菜品到菜单',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);
                  Get.toNamed(AppRoutes.dishAdd);
                },
              ),
              Divider(height: 1, indent: 72.w),
              ListTile(
                leading: Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: Colors.blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.card_giftcard,
                    color: Colors.blue,
                    size: 24.sp,
                  ),
                ),
                title: Text(
                  '新建套餐',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                subtitle: Text(
                  '组合多个菜品为优惠套餐',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
                trailing: const Icon(Icons.chevron_right),
                onTap: () {
                  Navigator.pop(context);
                  _showMealSetTypeSelectionDialog(context);
                },
              ),
              SizedBox(height: 16.h),
            ],
          ),
        );
      },
    );
  }

  /// 执行上下架操作
  Future<void> _doToggleAvailability(
      Map<String, dynamic> dish, String targetStatus) async {
    final dishId = dish['id'];
    if (dishId == null) {
      Fluttertoast.showToast(msg: '菜品ID无效');
      return;
    }

    try {
      final newStatus = await _dishService.toggleAvailability(
        dishId,
        saleStatus: targetStatus,
      );

      // 根据状态显示不同的提示
      String message = '操作成功';
      if (newStatus == 'on_sale') {
        message = '上架成功';
      } else if (newStatus == 'sold_out') {
        message = '已标记为售罄';
      } else {
        message = '下架成功';
      }

      Fluttertoast.showToast(msg: '✅ $message');

      // 刷新列表
      _loadData();
    } catch (e) {
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(msg: '❌ $errorMsg');
    }
  }

  /// 切换售罄状态
  void _toggleSoldOut(Map<String, dynamic> dish) {
    final saleStatus = dish['sale_status'] ?? 'off_shelf';
    final isSoldOut = saleStatus == 'sold_out';
    final action = isSoldOut ? '取消售罄' : '标记为售罄';
    final dishName = dish['name'] ?? '未命名菜品';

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
                // 标题栏
                Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 32),
                      Text(
                        '确认$action',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Icon(
                          Icons.close,
                          size: 24.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),
                Divider(height: 1, color: Colors.grey[200]),
                // 提示信息
                Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Column(
                    children: [
                      Text(
                        dishName,
                        style: TextStyle(
                          fontSize: 15.sp,
                          fontWeight: FontWeight.w500,
                          color: Colors.black87,
                        ),
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        textAlign: TextAlign.center,
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        isSoldOut ? '取消后菜品将恢复为下架状态' : '标记为售罄后顾客将无法购买',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[500],
                        ),
                        textAlign: TextAlign.center,
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 8.h),
                // 按钮组
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.grey[700],
                            side: BorderSide(color: Colors.grey[300]!),
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: Text(
                            '取消',
                            style: TextStyle(fontSize: 15.sp),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(context);
                            final targetStatus =
                                isSoldOut ? 'off_shelf' : 'sold_out';
                            await _doToggleAvailability(dish, targetStatus);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isSoldOut
                                ? const Color(0xFFFF6B35)
                                : Colors.orange[700],
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            '确认',
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 16.h),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 切换菜品上下架状态
  void _toggleDishAvailability(Map<String, dynamic> dish) {
    final saleStatus = dish['sale_status'] ?? 'off_shelf';
    final isAvailable = saleStatus == 'on_sale';
    final action = isAvailable ? '下架' : '上架';
    final dishName = dish['name'] ?? '未命名菜品';
    final dishImage = dish['thumbnail_image'] ?? dish['cover_image'];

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
                // 标题栏
                Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 32),
                      Text(
                        '确认$action',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Icon(
                          Icons.close,
                          size: 24.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: Colors.grey[200]),

                // 菜品信息
                Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Row(
                    children: [
                      // 菜品图片
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child:
                            dishImage != null && dishImage.toString().isNotEmpty
                                ? Image.network(
                                    dishImage,
                                    width: 60.w,
                                    height: 60.w,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 60.w,
                                        height: 60.w,
                                        color: Colors.grey[200],
                                        child: Icon(
                                          Icons.restaurant,
                                          size: 30.sp,
                                          color: Colors.grey[400],
                                        ),
                                      );
                                    },
                                  )
                                : Container(
                                    width: 60.w,
                                    height: 60.w,
                                    color: Colors.grey[200],
                                    child: Icon(
                                      Icons.restaurant,
                                      size: 30.sp,
                                      color: Colors.grey[400],
                                    ),
                                  ),
                      ),
                      SizedBox(width: 12.w),
                      // 菜品名称和提示
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dishName,
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              isAvailable ? '下架后顾客将无法看到此菜品' : '上架后顾客可以购买此菜品',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[500],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 8.h),

                // 按钮组
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.grey[700],
                            side: BorderSide(color: Colors.grey[300]!),
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: Text(
                            '取消',
                            style: TextStyle(fontSize: 15.sp),
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () async {
                            Navigator.pop(context);
                            await _doToggleAvailability(
                                dish, isAvailable ? 'off_shelf' : 'on_sale');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isAvailable
                                ? Colors.grey[600]
                                : const Color(0xFFFF6B35),
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            action,
                            style: TextStyle(
                              fontSize: 15.sp,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 16.h),
              ],
            ),
          ),
        );
      },
    );
  }

  void _confirmDeleteDish(Map<String, dynamic> dish) {
    final dishName = dish['name'] ?? '未命名菜品';
    final dishImage = dish['thumbnail_image'] ?? dish['cover_image'];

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
                // 标题
                Padding(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const SizedBox(width: 32),
                      Text(
                        '确认删除',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.red,
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Icon(Icons.close,
                            size: 24.sp, color: Colors.grey[600]),
                      ),
                    ],
                  ),
                ),

                Divider(height: 1, color: Colors.grey[200]),

                // 菜品信息
                Padding(
                  padding: EdgeInsets.all(16.w),
                  child: Row(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child:
                            dishImage != null && dishImage.toString().isNotEmpty
                                ? Image.network(
                                    dishImage,
                                    width: 60.w,
                                    height: 60.w,
                                    fit: BoxFit.cover,
                                    errorBuilder: (context, error, stackTrace) {
                                      return Container(
                                        width: 60.w,
                                        height: 60.w,
                                        color: Colors.grey[200],
                                        child: Icon(Icons.restaurant,
                                            size: 30.sp,
                                            color: Colors.grey[400]),
                                      );
                                    },
                                  )
                                : Container(
                                    width: 60.w,
                                    height: 60.w,
                                    color: Colors.grey[200],
                                    child: Icon(Icons.restaurant,
                                        size: 30.sp, color: Colors.grey[400]),
                                  ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              dishName,
                              style: TextStyle(
                                fontSize: 15.sp,
                                fontWeight: FontWeight.w500,
                              ),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              '删除后无法恢复',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.red[400],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 8.h),

                // 按钮
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: Row(
                    children: [
                      Expanded(
                        child: OutlinedButton(
                          onPressed: () => Navigator.pop(context),
                          style: OutlinedButton.styleFrom(
                            foregroundColor: Colors.grey[700],
                            side: BorderSide(color: Colors.grey[300]!),
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                          ),
                          child: Text('取消', style: TextStyle(fontSize: 15.sp)),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Expanded(
                        child: ElevatedButton(
                          onPressed: () {
                            Navigator.pop(context);
                            Fluttertoast.showToast(msg: '删除功能开发中');
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.red,
                            foregroundColor: Colors.white,
                            padding: EdgeInsets.symmetric(vertical: 12.h),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(24),
                            ),
                            elevation: 0,
                          ),
                          child: Text(
                            '确认删除',
                            style: TextStyle(
                                fontSize: 15.sp, fontWeight: FontWeight.w600),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                SizedBox(height: 16.h),
              ],
            ),
          ),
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

  Future<void> _updateCategory(
      String id, String name, String description) async {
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

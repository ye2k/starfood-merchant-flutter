import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/activity_service.dart';

/// 昙花一现活动菜品选择页（单选，仅展示未参与过的可选菜品）
class EphemeralDishSelectPage extends StatefulWidget {
  const EphemeralDishSelectPage({super.key});

  @override
  State<EphemeralDishSelectPage> createState() =>
      _EphemeralDishSelectPageState();
}

class _EphemeralDishSelectPageState extends State<EphemeralDishSelectPage> {
  final ActivityService _activityService = ActivityService();
  final TextEditingController _searchController = TextEditingController();

  bool _isLoading = true;
  String? _errorMsg;

  List<Map<String, dynamic>> _allDishes = [];
  List<Map<String, dynamic>> _categories = [];
  String? _selectedCategoryId;
  Map<String, dynamic>? _selectedDish;

  static const Color _purple = Color(0xFF9B59B6);

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() {
      _isLoading = true;
      _errorMsg = null;
    });
    try {
      final res = await _activityService.getEligibleDishesForEphemeral();
      final body = res.data;
      if (body['code'] == 200) {
        final dishes =
            List<Map<String, dynamic>>.from(body['data'] ?? []);
        final cats =
            List<Map<String, dynamic>>.from(body['categories'] ?? []);
        setState(() {
          _allDishes = dishes;
          _categories = cats.isEmpty
              ? [
                  {'id': null, 'name': '全部'}
                ]
              : cats;
        });
      } else {
        setState(() => _errorMsg = body['message'] ?? '加载失败');
      }
    } catch (e) {
      setState(() => _errorMsg = '网络异常，请重试');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  List<Map<String, dynamic>> get _filteredDishes {
    final keyword = _searchController.text.trim().toLowerCase();
    return _allDishes.where((d) {
      final matchCat = _selectedCategoryId == null ||
          d['category_id']?.toString() == _selectedCategoryId;
      final matchKeyword =
          keyword.isEmpty || (d['name'] as String).toLowerCase().contains(keyword);
      return matchCat && matchKeyword;
    }).toList();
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
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Navigator.pop(context),
        ),
        actions: [
          if (_selectedDish != null)
            TextButton(
              onPressed: () => Navigator.pop(context, _selectedDish),
              child: Text(
                '确定',
                style: TextStyle(
                  color: _purple,
                  fontSize: 15.sp,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ),
        ],
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : _errorMsg != null
              ? _buildError()
              : Column(
                  children: [
                    _buildSearchBar(),
                    _buildSelectedBanner(),
                    Expanded(child: _buildBody()),
                    if (_selectedDish != null) _buildConfirmBar(),
                  ],
                ),
    );
  }

  Widget _buildError() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.error_outline, size: 64.w, color: Colors.grey),
          SizedBox(height: 16.h),
          Text(_errorMsg!),
          SizedBox(height: 16.h),
          ElevatedButton(onPressed: _loadData, child: const Text('重试')),
        ],
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      color: Colors.white,
      padding: EdgeInsets.all(12.w),
      child: TextField(
        controller: _searchController,
        onChanged: (_) => setState(() {}),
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
            borderSide: const BorderSide(color: _purple, width: 2),
          ),
          contentPadding:
              EdgeInsets.symmetric(horizontal: 16.w, vertical: 10.h),
          filled: true,
          fillColor: Colors.grey[50],
        ),
        style: TextStyle(fontSize: 14.sp),
      ),
    );
  }

  Widget _buildSelectedBanner() {
    if (_selectedDish == null) return const SizedBox.shrink();
    return Container(
      color: _purple.withOpacity(0.08),
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
      child: Row(
        children: [
          Icon(Icons.check_circle, color: _purple, size: 16.w),
          SizedBox(width: 6.w),
          Expanded(
            child: Text(
              '已选：${_selectedDish!['name']}',
              style: TextStyle(
                  fontSize: 13.sp,
                  color: _purple,
                  fontWeight: FontWeight.w500),
            ),
          ),
          GestureDetector(
            onTap: () => setState(() => _selectedDish = null),
            child: Icon(Icons.close, size: 16.w, color: _purple),
          ),
        ],
      ),
    );
  }

  Widget _buildBody() {
    final dishes = _filteredDishes;
    return Row(
      children: [
        // 左侧分类
        Container(
          width: 88.w,
          color: Colors.grey[100],
          child: ListView.builder(
            itemCount: _categories.length,
            itemBuilder: (_, i) {
              final cat = _categories[i];
              final catId = cat['id']?.toString();
              final isSelected = _selectedCategoryId == catId;
              return InkWell(
                onTap: () =>
                    setState(() => _selectedCategoryId = isSelected ? null : catId),
                child: Container(
                  padding: EdgeInsets.symmetric(
                      horizontal: 10.w, vertical: 14.h),
                  decoration: BoxDecoration(
                    color: isSelected ? Colors.white : Colors.transparent,
                    border: Border(
                      right: BorderSide(
                        color: isSelected ? _purple : Colors.transparent,
                        width: 2,
                      ),
                    ),
                  ),
                  child: Text(
                    cat['name'] ?? '',
                    style: TextStyle(
                      fontSize: 13.sp,
                      fontWeight: isSelected
                          ? FontWeight.w600
                          : FontWeight.normal,
                      color: isSelected ? _purple : Colors.black87,
                    ),
                  ),
                ),
              );
            },
          ),
        ),
        // 右侧菜品列表
        Expanded(
          child: dishes.isEmpty
              ? Center(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.local_florist,
                          size: 56.w, color: Colors.grey[300]),
                      SizedBox(height: 12.h),
                      Text(
                        '暂无可选菜品',
                        style: TextStyle(
                            fontSize: 14.sp, color: Colors.grey[400]),
                      ),
                      SizedBox(height: 6.h),
                      Text(
                        '仅展示未参与过昙花一现且已审核的菜品',
                        style: TextStyle(
                            fontSize: 12.sp, color: Colors.grey[400]),
                      ),
                    ],
                  ),
                )
              : ListView.builder(
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  itemCount: dishes.length,
                  itemBuilder: (_, i) => _buildDishItem(dishes[i]),
                ),
        ),
      ],
    );
  }

  Widget _buildDishItem(Map<String, dynamic> dish) {
    final isSelected = _selectedDish?['id'] == dish['id'];
    final imgUrl = dish['thumbnail_image']?.toString() ?? '';
    final price = dish['price']?.toString() ?? '0';
    final name = dish['name']?.toString() ?? '';
    final desc = dish['description']?.toString() ?? '';

    return GestureDetector(
      onTap: () =>
          setState(() => _selectedDish = isSelected ? null : dish),
      child: Container(
        margin: EdgeInsets.only(bottom: 10.h),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(10.r),
          border: Border.all(
            color: isSelected ? _purple : Colors.grey.shade100,
            width: isSelected ? 2 : 1,
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 6,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Padding(
          padding: EdgeInsets.all(10.w),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              // 图片 + 选中遮罩
              Stack(
                children: [
                  ClipRRect(
                    borderRadius: BorderRadius.circular(8.r),
                    child: Container(
                      width: 64.w,
                      height: 64.w,
                      color: Colors.grey[100],
                      child: imgUrl.isNotEmpty
                          ? Image.network(
                              imgUrl,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Icon(
                                Icons.restaurant,
                                size: 26.w,
                                color: Colors.grey[300],
                              ),
                            )
                          : Icon(Icons.restaurant,
                              size: 26.w, color: Colors.grey[300]),
                    ),
                  ),
                  if (isSelected)
                    Positioned(
                      top: 4.w,
                      right: 4.w,
                      child: Container(
                        width: 20.w,
                        height: 20.w,
                        decoration: const BoxDecoration(
                          color: _purple,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(Icons.check,
                            size: 13.w, color: Colors.white),
                      ),
                    ),
                ],
              ),
              SizedBox(width: 10.w),
              // 菜品信息
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      name,
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.black87,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    if (desc.isNotEmpty) ...[
                      SizedBox(height: 2.h),
                      Text(
                        desc,
                        style: TextStyle(
                            fontSize: 11.sp, color: Colors.grey[500]),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                    SizedBox(height: 6.h),
                    Text(
                      '¥$price',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: const Color(0xFFFF6B35),
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
              // 单选指示
              Container(
                width: 22.w,
                height: 22.w,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: isSelected ? _purple : Colors.grey[300]!,
                    width: 2,
                  ),
                  color: isSelected ? _purple : Colors.transparent,
                ),
                child: isSelected
                    ? Icon(Icons.check, size: 14.w, color: Colors.white)
                    : null,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildConfirmBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, -2)),
        ],
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          width: double.infinity,
          height: 48.h,
          child: ElevatedButton(
            onPressed: () => Navigator.pop(context, _selectedDish),
            style: ElevatedButton.styleFrom(
              backgroundColor: _purple,
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r)),
            ),
            child: Text(
              '确认选择 · ${_selectedDish!['name']}',
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.bold,
                color: Colors.white,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

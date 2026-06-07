import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';
import 'apply_new_tag_page.dart';

class StoreTagsPage extends StatefulWidget {
  const StoreTagsPage({super.key});

  @override
  State<StoreTagsPage> createState() => _StoreTagsPageState();
}

class _StoreTagsPageState extends State<StoreTagsPage> {
  final ApiService _apiService = ApiService();
  final TextEditingController _searchController = TextEditingController();
  bool _isLoading = true;
  bool _isSaving = false;
  bool _isManagingTags = false;
  int _maxSelected = 50;
  List<Map<String, dynamic>> _tags = [];
  final Set<int> _selectedTagIds = <int>{};
  String _searchKeyword = '';
  int _recommendPage = 0;

  @override
  void initState() {
    super.initState();
    _loadTags();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadTags() async {
    try {
      setState(() => _isLoading = true);
      final response = await _apiService.get(ApiConfig.storeTags);
      if (response.data['code'] == 200) {
        final data = response.data['data'] as Map<String, dynamic>;
        final tags = List<Map<String, dynamic>>.from(data['tags'] ?? []);
        final selectedIds = List<dynamic>.from(data['selected_tag_ids'] ?? []);
        setState(() {
          _maxSelected = data['max_selected'] ?? 50;
          _tags = tags;
          _selectedTagIds
            ..clear()
            ..addAll(selectedIds.map((id) => int.parse(id.toString())));
          _isLoading = false;
        });
      } else {
        setState(() => _isLoading = false);
        Fluttertoast.showToast(msg: response.data['message'] ?? '加载标签失败');
      }
    } catch (e) {
      setState(() => _isLoading = false);
      Fluttertoast.showToast(msg: '加载标签失败');
      debugPrint('❌ [店铺标签] 加载失败: $e');
    }
  }

  Future<void> _saveTags() async {
    try {
      setState(() => _isSaving = true);
      final response = await _apiService.post(
        ApiConfig.storeTags,
        data: {'tag_ids': _selectedTagIds.toList()},
      );
      setState(() => _isSaving = false);
      if (response.data['code'] == 200) {
        Fluttertoast.showToast(msg: '保存成功', backgroundColor: Colors.green);
        if (!mounted) return;
        Navigator.of(context).pop(true);
      } else {
        Fluttertoast.showToast(msg: response.data['message'] ?? '保存失败');
      }
    } catch (e) {
      setState(() => _isSaving = false);
      Fluttertoast.showToast(msg: '保存失败，请稍后重试');
      debugPrint('❌ [店铺标签] 保存失败: $e');
    }
  }

  void _toggleTag(int tagId) {
    setState(() {
      if (_selectedTagIds.contains(tagId)) {
        _selectedTagIds.remove(tagId);
      } else {
        if (_selectedTagIds.length >= _maxSelected) {
          Fluttertoast.showToast(msg: '最多可选择 $_maxSelected 个标签');
          return;
        }
        _selectedTagIds.add(tagId);
      }
    });
  }

  void _clearSelectedTags() {
    setState(() => _selectedTagIds.clear());
  }

  List<Map<String, dynamic>> get _selectedTags {
    return _tags.where((tag) {
      final tagId = int.parse(tag['id'].toString());
      return _selectedTagIds.contains(tagId);
    }).toList();
  }

  List<Map<String, dynamic>> get _availableTags {
    final keyword = _searchKeyword.trim();
    return _tags.where((tag) {
      final tagId = int.parse(tag['id'].toString());
      final tagName = tag['name'].toString();
      if (_selectedTagIds.contains(tagId)) return false;
      if (keyword.isEmpty) return true;
      return tagName.contains(keyword);
    }).toList();
  }

  List<Map<String, dynamic>> get _recommendTags {
    final availableTags = _availableTags;
    if (_searchKeyword.trim().isNotEmpty || availableTags.length <= 16) {
      return availableTags;
    }
    final start = (_recommendPage * 16) % availableTags.length;
    final result = <Map<String, dynamic>>[];
    for (var i = 0; i < 16 && i < availableTags.length; i++) {
      result.add(availableTags[(start + i) % availableTags.length]);
    }
    return result;
  }

  void _changeRecommendTags() {
    setState(() => _recommendPage++);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        centerTitle: true,
        title: Text(
          '添加标签',
          style: TextStyle(
            fontSize: 18.sp,
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        actions: [
          TextButton(
            onPressed: _isSaving
                ? null
                : (_isManagingTags
                    ? _saveTags
                    : () => setState(() => _isManagingTags = true)),
            child: _isSaving
                ? SizedBox(
                    width: 18.w,
                    height: 18.w,
                    child: const CircularProgressIndicator(strokeWidth: 2),
                  )
                : Text(
                    _isManagingTags ? '保存' : '管理',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: const Color(0xFFFFA000),
                    ),
                  ),
          ),
        ],
      ),
      body: _isLoading
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFB21A)))
          : RefreshIndicator(
              color: const Color(0xFFFFB21A),
              onRefresh: _loadTags,
              child: Column(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (_isManagingTags) ...[
                            _buildSearchSection(),
                            _buildDivider(),
                          ],
                          _buildSelectedSection(),
                          if (_isManagingTags) ...[
                            _buildDivider(),
                            _buildRecommendSection(),
                          ],
                          SizedBox(height: 24.h),
                        ],
                      ),
                    ),
                  ),
                  if (_isManagingTags) _buildBottomSaveButton(),
                ],
              ),
            ),
    );
  }

  Widget _buildTipBar() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 10.h),
      color: const Color(0xFFFFF8E1),
      child: Row(
        children: [
          Icon(Icons.info, size: 16.sp, color: const Color(0xFFFFA000)),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              '为店铺添加合适的标签，有助于提升店铺曝光和搜索排名',
              style: TextStyle(
                fontSize: 12.sp,
                color: const Color(0xFF7A5A12),
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedSection() {
    final selectedTags = _selectedTags;
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 22.h, 20.w, 24.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                '已选标签',
                style: TextStyle(
                  fontSize: 17.sp,
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                ),
              ),
              SizedBox(width: 8.w),
              Text(
                '(${_selectedTagIds.length}/$_maxSelected)',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[600]),
              ),
              const Spacer(),
              if (_isManagingTags && _selectedTagIds.isNotEmpty)
                GestureDetector(
                  onTap: _clearSelectedTags,
                  child: Text(
                    '清空',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: const Color(0xFFFFA000),
                    ),
                  ),
                ),
            ],
          ),
          SizedBox(height: 18.h),
          if (selectedTags.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 16.h),
              alignment: Alignment.center,
              child: Text(
                '还没有选择标签',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
              ),
            )
          else
            Wrap(
              spacing: 10.w,
              runSpacing: 12.h,
              children: selectedTags.map((tag) {
                final tagId = int.parse(tag['id'].toString());
                return _buildSelectedChip(tag['name'].toString(), tagId);
              }).toList(),
            ),
        ],
      ),
    );
  }

  Widget _buildRecommendSection() {
    final availableTags = _recommendTags;
    final canChange =
        _searchKeyword.trim().isEmpty && _availableTags.length > 16;
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 26.h, 20.w, 28.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(
                _searchKeyword.trim().isEmpty ? '推荐标签' : '搜索结果',
                style: TextStyle(
                  fontSize: 17.sp,
                  color: Colors.black,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const Spacer(),
              Row(
                children: [
                  if (canChange) ...[
                    GestureDetector(
                      onTap: _changeRecommendTags,
                      child: Row(
                        children: [
                          Icon(
                            Icons.refresh,
                            size: 16.sp,
                            color: const Color(0xFFFFA000),
                          ),
                          SizedBox(width: 4.w),
                          Text(
                            '换一换',
                            style: TextStyle(
                              fontSize: 14.sp,
                              color: const Color(0xFFFFA000),
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 16.w),
                  ],
                  GestureDetector(
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (context) => const ApplyNewTagPage(),
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        Icon(
                          Icons.add_circle_outline,
                          size: 16.sp,
                          color: const Color(0xFFFFA000),
                        ),
                        SizedBox(width: 4.w),
                        Text(
                          '推荐新标签',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: const Color(0xFFFFA000),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ],
          ),
          SizedBox(height: 20.h),
          if (availableTags.isEmpty)
            Container(
              width: double.infinity,
              padding: EdgeInsets.symmetric(vertical: 18.h),
              alignment: Alignment.center,
              child: Text(
                '没有可添加的标签',
                style: TextStyle(fontSize: 14.sp, color: Colors.grey[500]),
              ),
            )
          else
            SizedBox(
              height: _searchKeyword.trim().isEmpty ? 204.h : null,
              child: SingleChildScrollView(
                physics: _searchKeyword.trim().isEmpty
                    ? const NeverScrollableScrollPhysics()
                    : const BouncingScrollPhysics(),
                child: Wrap(
                  spacing: 10.w,
                  runSpacing: 12.h,
                  children: availableTags.map((tag) {
                    final tagId = int.parse(tag['id'].toString());
                    return _buildRecommendChip(tag['name'].toString(), tagId);
                  }).toList(),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildSearchSection() {
    return Padding(
      padding: EdgeInsets.fromLTRB(20.w, 0.h, 20.w, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Text(
          //   '搜索添加',
          //   style: TextStyle(
          //     fontSize: 17.sp,
          //     color: Colors.black,
          //     fontWeight: FontWeight.w600,
          //   ),
          // ),
          // SizedBox(height: 18.h),
          TextField(
            controller: _searchController,
            onChanged: (value) => setState(() => _searchKeyword = value),
            decoration: InputDecoration(
              hintText: '搜索标签名称',
              hintStyle: TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
              suffixIcon: Icon(Icons.search, color: Colors.grey[500]),
              filled: true,
              fillColor: Colors.white,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: BorderSide(color: Colors.grey.shade300),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8.r),
                borderSide: const BorderSide(color: Color(0xFFFFB21A)),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSelectedChip(String label, int tagId) {
    return GestureDetector(
      onTap: _isManagingTags ? () => _toggleTag(tagId) : null,
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 9.h),
        decoration: BoxDecoration(
          color: const Color(0xFFFFF3D6),
          borderRadius: BorderRadius.circular(16.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: const Color(0xFF8A5B00),
                fontWeight: FontWeight.w500,
              ),
            ),
            if (_isManagingTags) ...[
              SizedBox(width: 8.w),
              Icon(Icons.close, size: 14.sp, color: const Color(0xFF8A5B00)),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildRecommendChip(String label, int tagId) {
    return GestureDetector(
      onTap: () => _toggleTag(tagId),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 15.w, vertical: 10.h),
        decoration: BoxDecoration(
          color: const Color(0xFFF7F7F7),
          borderRadius: BorderRadius.circular(8.r),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: const Color(0xFF333333),
                fontWeight: FontWeight.w500,
              ),
            ),
            SizedBox(width: 8.w),
            Icon(Icons.add, size: 16.sp, color: Colors.black87),
          ],
        ),
      ),
    );
  }

  Widget _buildDivider() {
    return SizedBox(height: 8.h);
  }

  Widget _buildBottomSaveButton() {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 14.h),
        decoration: const BoxDecoration(color: Colors.white),
        child: SizedBox(
          height: 56.h,
          child: ElevatedButton(
            onPressed: _isSaving ? null : _saveTags,
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: const Color(0xFFFFB21A),
              disabledBackgroundColor: const Color(0xFFFFD680),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.r),
              ),
            ),
            child: _isSaving
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black,
                    ),
                  )
                : Text(
                    '保存标签',
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

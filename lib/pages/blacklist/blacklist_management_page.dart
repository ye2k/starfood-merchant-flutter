import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../../services/api_service.dart';
import '../../config/api_config.dart';
import 'package:get/get.dart';

class BlacklistManagementPage extends StatefulWidget {
  const BlacklistManagementPage({super.key});

  @override
  State<BlacklistManagementPage> createState() =>
      _BlacklistManagementPageState();
}

class _BlacklistManagementPageState extends State<BlacklistManagementPage> {
  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _blacklists = [];
  bool _isLoading = true;
  int _currentPage = 1;
  final int _pageSize = 20;
  bool _hasMore = true;
  String _selectedStatus = 'active';
  String _searchQuery = '';
  final TextEditingController _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _loadBlacklists();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// 加载黑名单列表
  Future<void> _loadBlacklists({bool isRefresh = false}) async {
    if (isRefresh) {
      _currentPage = 1;
      _hasMore = true;
    }

    setState(() {
      if (isRefresh) {
        _blacklists.clear();
      }
      _isLoading = true;
    });

    try {
      final response = await _apiService.get(
        ApiConfig.merchantBlacklist,
        params: {
          'page': _currentPage,
          'page_size': _pageSize,
          'status': _selectedStatus,
          if (_searchQuery.isNotEmpty) 'search': _searchQuery,
        },
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        final List<dynamic> newBlacklists = response.data['data']['blacklists'];
        final pagination = response.data['data']['pagination'];

        setState(() {
          if (isRefresh) {
            _blacklists = newBlacklists.cast<Map<String, dynamic>>();
          } else {
            _blacklists.addAll(newBlacklists.cast<Map<String, dynamic>>());
          }
          _hasMore = pagination['has_next'] ?? false;
          _isLoading = false;
        });

        _currentPage++;
      } else {
        throw Exception(response.data['message'] ?? '加载失败');
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('加载失败: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// 解除黑名单
  Future<void> _removeFromBlacklist(Map<String, dynamic> blacklist) async {
    // 显示解除原因输入对话框
    String? reason = await _showRemovalReasonDialog();
    if (reason == null || reason.isEmpty) return;

    try {
      final response = await _apiService.post(
        ApiConfig.merchantBlacklistRemove,
        data: {
          'blacklist_id': blacklist['id'],
          'removal_reason': reason,
        },
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('已成功解除黑名单'),
            backgroundColor: Colors.green,
          ),
        );
        _loadBlacklists(isRefresh: true);
      } else {
        throw Exception(response.data['message'] ?? '解除失败');
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('解除失败: $e'),
          backgroundColor: Colors.red,
        ),
      );
    }
  }

  /// 显示解除原因输入对话框
  Future<String?> _showRemovalReasonDialog() async {
    String reason = '';
    final controller = TextEditingController();

    return await showDialog<String>(
      context: context,
      builder: (BuildContext context) {
        return AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          title: Row(
            children: [
              Icon(Icons.edit_note, color: Colors.blue[600]),
              SizedBox(width: 12.w),
              Text(
                '解除黑名单',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                '请输入解除原因',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
              SizedBox(height: 12.h),
              Container(
                decoration: BoxDecoration(
                  border: Border.all(color: Colors.grey[300]!),
                  borderRadius: BorderRadius.circular(8.r),
                ),
                child: TextField(
                  controller: controller,
                  maxLines: 3,
                  maxLength: 200,
                  onChanged: (value) {
                    reason = value.trim();
                  },
                  decoration: InputDecoration(
                    hintText: '如：误判、用户已道歉等...',
                    hintStyle: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 13.sp,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(12.w),
                  ),
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.black87,
                  ),
                ),
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: Text('取消'),
            ),
            ElevatedButton(
              onPressed: () {
                if (reason.isEmpty) {
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text('请输入解除原因')),
                  );
                  return;
                }
                Navigator.pop(context, reason);
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.blue[600],
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8.r),
                ),
              ),
              child: Text('确认解除', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(
          '黑名单管理',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.bold,
            fontSize: 18.sp,
          ),
        ),
        backgroundColor: Color(0xFFFF6B35),
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Get.back(),
        ),
      ),
      body: Column(
        children: [
          // 顶部筛选区域
          Container(
            color: Colors.white,
            padding: EdgeInsets.all(16.w),
            child: Column(
              children: [
                // 搜索框
                Container(
                  decoration: BoxDecoration(
                    border: Border.all(color: Colors.grey[300]!),
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _searchController,
                          onChanged: (value) {
                            _searchQuery = value.trim();
                          },
                          decoration: InputDecoration(
                            hintText: '搜索用户手机号或姓名',
                            border: InputBorder.none,
                            contentPadding: EdgeInsets.symmetric(
                              horizontal: 12.w,
                              vertical: 8.h,
                            ),
                            prefixIcon:
                                Icon(Icons.search, color: Colors.grey[400]),
                          ),
                        ),
                      ),
                      Container(
                        width: 1,
                        height: 40.h,
                        color: Colors.grey[300],
                      ),
                      InkWell(
                        onTap: () => _loadBlacklists(isRefresh: true),
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 16.w, vertical: 8.h),
                          child: Text(
                            '搜索',
                            style: TextStyle(
                              color: Color(0xFFFF6B35),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                SizedBox(height: 12.h),
                // 状态筛选
                Row(
                  children: [
                    Text('状态筛选：', style: TextStyle(fontSize: 14.sp)),
                    SizedBox(width: 8.w),
                    Expanded(
                      child: Row(
                        children: [
                          _buildStatusFilter('active', '生效中'),
                          SizedBox(width: 12.w),
                          _buildStatusFilter('inactive', '已解除'),
                          SizedBox(width: 12.w),
                          _buildStatusFilter('all', '全部'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          // 黑名单列表
          Expanded(
            child: _isLoading && _blacklists.isEmpty
                ? Center(child: CircularProgressIndicator())
                : _blacklists.isEmpty
                    ? _buildEmptyState()
                    : ListView.builder(
                        padding: EdgeInsets.all(16.w),
                        itemCount: _blacklists.length + (_hasMore ? 1 : 0),
                        itemBuilder: (context, index) {
                          if (index == _blacklists.length) {
                            if (_hasMore) {
                              _loadBlacklists();
                            }
                            return Center(
                              child: Padding(
                                padding: EdgeInsets.all(16.h),
                                child: CircularProgressIndicator(),
                              ),
                            );
                          }
                          return _buildBlacklistCard(_blacklists[index]);
                        },
                      ),
          ),
        ],
      ),
    );
  }

  /// 构建状态筛选器
  Widget _buildStatusFilter(String status, String label) {
    final isSelected = _selectedStatus == status;
    return InkWell(
      onTap: () {
        setState(() {
          _selectedStatus = status;
        });
        _loadBlacklists(isRefresh: true);
      },
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
        decoration: BoxDecoration(
          color: isSelected ? Color(0xFFFF6B35) : Colors.grey[100],
          borderRadius: BorderRadius.circular(16.r),
          border: Border.all(
            color: isSelected ? Color(0xFFFF6B35) : Colors.grey[300]!,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.white : Colors.black87,
            fontSize: 12.sp,
            fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
          ),
        ),
      ),
    );
  }

  /// 构建黑名单卡片
  Widget _buildBlacklistCard(Map<String, dynamic> blacklist) {
    final user = blacklist['user'];
    final isActive = blacklist['is_active'];

    return Container(
      margin: EdgeInsets.only(bottom: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 8,
            offset: Offset(0, 2),
          ),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 用户信息行
            Row(
              children: [
                Container(
                  width: 40.w,
                  height: 40.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[200],
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Icon(
                    Icons.person,
                    color: Colors.grey[600],
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user['phone'] ?? '未知用户',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.black87,
                        ),
                      ),
                      if (user['nickname'] != null && user['nickname'] != '未设置')
                        Text(
                          user['nickname'],
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                    ],
                  ),
                ),
                // 状态标签
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: isActive ? Colors.red[50] : Colors.green[50],
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(
                      color: isActive ? Colors.red[200]! : Colors.green[200]!,
                    ),
                  ),
                  child: Text(
                    isActive ? '已拉黑' : '已解除',
                    style: TextStyle(
                      fontSize: 10.sp,
                      color: isActive ? Colors.red[700] : Colors.green[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
            SizedBox(height: 12.h),
            // 拉黑信息
            Container(
              padding: EdgeInsets.all(12.w),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8.r),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.info_outline,
                          size: 14.sp, color: Colors.grey[600]),
                      SizedBox(width: 6.w),
                      Text(
                        '拉黑原因：${blacklist['reason_display']}',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  if (blacklist['reason_description'] != null &&
                      blacklist['reason_description'].toString().isNotEmpty)
                    Padding(
                      padding: EdgeInsets.only(top: 6.h, left: 20.w),
                      child: Text(
                        blacklist['reason_description'],
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ),
                  SizedBox(height: 6.h),
                  Row(
                    children: [
                      Icon(Icons.schedule,
                          size: 14.sp, color: Colors.grey[600]),
                      SizedBox(width: 6.w),
                      Text(
                        '拉黑时间：${blacklist['created_at']}',
                        style: TextStyle(
                          fontSize: 12.sp,
                          color: Colors.grey[600],
                        ),
                      ),
                    ],
                  ),
                  if (!isActive && blacklist['removed_at'] != null)
                    Padding(
                      padding: EdgeInsets.only(top: 4.h),
                      child: Row(
                        children: [
                          Icon(Icons.check_circle,
                              size: 14.sp, color: Colors.green[600]),
                          SizedBox(width: 6.w),
                          Text(
                            '解除时间：${blacklist['removed_at']}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.green[600],
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
            // 操作按钮
            if (isActive) ...[
              SizedBox(height: 12.h),
              Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  ElevatedButton(
                    onPressed: () => _removeFromBlacklist(blacklist),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: Colors.blue[600],
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8.r),
                      ),
                      padding:
                          EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                    ),
                    child: Text(
                      '解除黑名单',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.white,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// 构建空状态
  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(
            Icons.block_outlined,
            size: 80.sp,
            color: Colors.grey[400],
          ),
          SizedBox(height: 16.h),
          Text(
            '暂无黑名单记录',
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.grey[600],
              fontWeight: FontWeight.w500,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            '被加入黑名单的用户将显示在这里',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[500],
            ),
          ),
        ],
      ),
    );
  }
}

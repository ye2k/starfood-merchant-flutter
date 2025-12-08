import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' as dio;
import '../../services/api_service.dart';

class AvatarEditPage extends StatefulWidget {
  final String? currentAvatarUrl;
  final Function() onAvatarUpdated;

  const AvatarEditPage({
    super.key,
    this.currentAvatarUrl,
    required this.onAvatarUpdated,
  });

  @override
  State<AvatarEditPage> createState() => _AvatarEditPageState();
}

class _AvatarEditPageState extends State<AvatarEditPage> {
  final ApiService _apiService = ApiService();
  bool _isUploading = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: AppBar(
        title: const Text(
          '店铺头像',
          style: TextStyle(
            fontWeight: FontWeight.w600,
            letterSpacing: 0.5,
          ),
        ),
        centerTitle: true,
        backgroundColor: const Color(0xFFF8F9FD),
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios, size: 20),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        physics: const BouncingScrollPhysics(),
        child: Column(
          children: [
            // 渐变背景装饰
            Container(
              height: 120.h,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: [
                    Colors.white,
                    const Color(0xFFF8F9FD),
                  ],
                ),
              ),
            ),

            // 头像显示区域
            Transform.translate(
              offset: Offset(0, -60.h),
              child: Column(
                children: [
                  // 头像容器
                  GestureDetector(
                    onTap: () {
                      final imageUrl = _getDisplayAvatarUrl();
                      _showImagePreview(imageUrl);
                    },
                    child: Hero(
                      tag: 'shop_avatar',
                      child: Container(
                        width: 180.w,
                        height: 180.w,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(24.r),
                          gradient: LinearGradient(
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                            colors: [
                              const Color(0xFFFF6B35).withOpacity(0.3),
                              const Color(0xFFF7931E).withOpacity(0.3),
                            ],
                          ),
                        ),
                        padding: EdgeInsets.all(6.w),
                        child: Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(20.r),
                            color: Colors.white,
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 20,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(20.r),
                            child: CachedNetworkImage(
                              imageUrl: _getDisplayAvatarUrl(),
                              fit: BoxFit.cover,
                              placeholder: (context, url) => Container(
                                decoration: BoxDecoration(
                                  gradient: LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [
                                      Colors.grey[200]!,
                                      Colors.grey[100]!,
                                    ],
                                  ),
                                ),
                                child: const Center(
                                  child: CircularProgressIndicator(
                                    strokeWidth: 3,
                                    valueColor: AlwaysStoppedAnimation<Color>(
                                      Color(0xFFFF6B35),
                                    ),
                                  ),
                                ),
                              ),
                              errorWidget: (context, url, error) {
                                return CachedNetworkImage(
                                  imageUrl:
                                      'https://picsum.photos/1004/1004?random=1',
                                  fit: BoxFit.cover,
                                  errorWidget: (context, url, error) =>
                                      Container(
                                    decoration: BoxDecoration(
                                      gradient: LinearGradient(
                                        begin: Alignment.topLeft,
                                        end: Alignment.bottomRight,
                                        colors: [
                                          Colors.grey[200]!,
                                          Colors.grey[100]!,
                                        ],
                                      ),
                                    ),
                                    child: Icon(
                                      Icons.store_rounded,
                                      size: 60.sp,
                                      color: Colors.grey[400],
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: 16.h),

                  // 提示文字
                  Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
                    decoration: BoxDecoration(
                      color: Colors.white.withOpacity(0.8),
                      borderRadius: BorderRadius.circular(20.r),
                      border: Border.all(
                        color: const Color(0xFFFF6B35).withOpacity(0.2),
                        width: 1,
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.touch_app_rounded,
                          size: 16.sp,
                          color: const Color(0xFFFF6B35),
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          '点击头像预览大图',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[700],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),

                  SizedBox(height: 40.h),

                  // 修改头像按钮
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 40.w),
                    child: Container(
                      decoration: BoxDecoration(
                        borderRadius: BorderRadius.circular(16.r),
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: _isUploading
                              ? [Colors.grey[400]!, Colors.grey[500]!]
                              : [
                                  const Color(0xFFFF6B35),
                                  const Color(0xFFF7931E),
                                ],
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: _isUploading
                                ? Colors.grey.withOpacity(0.3)
                                : const Color(0xFFFF6B35).withOpacity(0.4),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Material(
                        color: Colors.transparent,
                        child: InkWell(
                          onTap: _isUploading ? null : _pickAndUploadAvatar,
                          borderRadius: BorderRadius.circular(16.r),
                          child: Container(
                            height: 56.h,
                            alignment: Alignment.center,
                            child: _isUploading
                                ? Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      SizedBox(
                                        width: 20.w,
                                        height: 20.w,
                                        child: const CircularProgressIndicator(
                                          strokeWidth: 2.5,
                                          valueColor:
                                              AlwaysStoppedAnimation<Color>(
                                            Colors.white,
                                          ),
                                        ),
                                      ),
                                      SizedBox(width: 12.w),
                                      Text(
                                        '上传中...',
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  )
                                : Row(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.photo_library_rounded,
                                        color: Colors.white,
                                        size: 24.sp,
                                      ),
                                      SizedBox(width: 12.w),
                                      Text(
                                        '从相册选择',
                                        style: TextStyle(
                                          fontSize: 16.sp,
                                          fontWeight: FontWeight.w600,
                                          color: Colors.white,
                                          letterSpacing: 0.5,
                                        ),
                                      ),
                                    ],
                                  ),
                          ),
                        ),
                      ),
                    ),
                  ),

                  SizedBox(height: 32.h),

                  // 使用提示卡片
                  Padding(
                    padding: EdgeInsets.symmetric(horizontal: 24.w),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(20.r),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withOpacity(0.04),
                            blurRadius: 20,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          // 标题栏
                          Container(
                            padding: EdgeInsets.all(20.w),
                            decoration: BoxDecoration(
                              gradient: LinearGradient(
                                begin: Alignment.topLeft,
                                end: Alignment.bottomRight,
                                colors: [
                                  const Color(0xFFFF6B35).withOpacity(0.1),
                                  const Color(0xFFF7931E).withOpacity(0.05),
                                ],
                              ),
                              borderRadius: BorderRadius.only(
                                topLeft: Radius.circular(20.r),
                                topRight: Radius.circular(20.r),
                              ),
                            ),
                            child: Row(
                              children: [
                                Container(
                                  padding: EdgeInsets.all(10.w),
                                  decoration: BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                    boxShadow: [
                                      BoxShadow(
                                        color: const Color(0xFFFF6B35)
                                            .withOpacity(0.2),
                                        blurRadius: 8,
                                      ),
                                    ],
                                  ),
                                  child: Icon(
                                    Icons.lightbulb_rounded,
                                    color: const Color(0xFFFF6B35),
                                    size: 20.sp,
                                  ),
                                ),
                                SizedBox(width: 12.w),
                                Text(
                                  '使用建议',
                                  style: TextStyle(
                                    fontSize: 16.sp,
                                    fontWeight: FontWeight.bold,
                                    color: const Color(0xFF2D3142),
                                    letterSpacing: 0.5,
                                  ),
                                ),
                              ],
                            ),
                          ),

                          // 提示内容
                          Padding(
                            padding: EdgeInsets.all(20.w),
                            child: Column(
                              children: [
                                _buildTipItem(
                                  Icons.image_rounded,
                                  '使用清晰的店铺照片或Logo',
                                  Colors.blue,
                                ),
                                SizedBox(height: 16.h),
                                _buildTipItem(
                                  Icons.aspect_ratio_rounded,
                                  '图片尺寸建议不小于 500x500',
                                  Colors.purple,
                                ),
                                SizedBox(height: 16.h),
                                _buildTipItem(
                                  Icons.insert_photo_rounded,
                                  '支持 JPG、PNG 格式',
                                  Colors.green,
                                ),
                                SizedBox(height: 16.h),
                                _buildTipItem(
                                  Icons.refresh_rounded,
                                  '上传后会自动刷新显示',
                                  Colors.orange,
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: 40.h),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建提示项
  Widget _buildTipItem(IconData icon, String text, Color color) {
    return Row(
      children: [
        Container(
          width: 36.w,
          height: 36.w,
          decoration: BoxDecoration(
            color: color.withOpacity(0.1),
            borderRadius: BorderRadius.circular(10.r),
          ),
          child: Icon(
            icon,
            color: color,
            size: 18.sp,
          ),
        ),
        SizedBox(width: 12.w),
        Expanded(
          child: Text(
            text,
            style: TextStyle(
              fontSize: 14.sp,
              color: const Color(0xFF4A5568),
              height: 1.5,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  /// 获取显示的头像URL
  String _getDisplayAvatarUrl() {
    // 如果有真实的头像URL，返回真实的
    if (widget.currentAvatarUrl != null &&
        widget.currentAvatarUrl!.isNotEmpty) {
      return widget.currentAvatarUrl!;
    }
    // 否则返回随机占位图
    return 'https://picsum.photos/1004/1004?random=1';
  }

  /// 显示图片预览对话框
  void _showImagePreview(String imageUrl) {
    showDialog(
      context: context,
      barrierColor: Colors.black87,
      builder: (context) => GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: EdgeInsets.zero,
          child: Stack(
            alignment: Alignment.center,
            children: [
              // 图片
              InteractiveViewer(
                child: CachedNetworkImage(
                  imageUrl: imageUrl,
                  fit: BoxFit.contain,
                  errorWidget: (context, url, error) => const Center(
                    child: Icon(
                      Icons.error_outline,
                      color: Colors.white,
                      size: 64,
                    ),
                  ),
                  placeholder: (context, url) => const Center(
                    child: CircularProgressIndicator(
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
              // 关闭按钮
              Positioned(
                top: 40.h,
                right: 20.w,
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(
                    Icons.close,
                    color: Colors.white,
                    size: 30,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 选择并上传头像
  Future<void> _pickAndUploadAvatar() async {
    try {
      // 先检查是否有正在审核中的头像
      final canUpload = await _checkAvatarAuditStatus();
      if (!canUpload) {
        return;
      }

      final ImagePicker picker = ImagePicker();
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image == null) return;

      setState(() {
        _isUploading = true;
      });

      // 上传图片到服务器
      final imageFile = File(image.path);
      await _uploadAvatar(imageFile);
    } catch (e) {
      print('选择图片失败: $e');
      Fluttertoast.showToast(msg: '选择图片失败：$e');
      setState(() {
        _isUploading = false;
      });
    }
  }

  /// 检查头像审核状态，如果正在审核中则提示用户
  Future<bool> _checkAvatarAuditStatus() async {
    try {
      final response = await _apiService.get(
        '/merchant/api/merchant/avatar-audit-status/',
      );

      if (response.data['code'] == 200) {
        final data = response.data['data'];
        if (data != null) {
          final status = data['status'];
          // 如果状态是 pending 或 under_review，提示用户
          if (status == 'pending' || status == 'under_review') {
            Fluttertoast.showToast(msg: '正在审核中，请勿重复提交');
            return false;
          }
        }
      }
      return true;
    } catch (e) {
      print('检查审核状态失败: $e');
      // 如果检查失败，允许继续上传，让后端做最终判断
      return true;
    }
  }

  /// 上传头像到服务器
  Future<void> _uploadAvatar(File imageFile) async {
    try {
      final formData = dio.FormData.fromMap({
        'avatar': await dio.MultipartFile.fromFile(
          imageFile.path,
          filename: 'avatar.jpg',
        ),
      });

      final response = await _apiService.post(
        '/merchant/api/merchant/update-avatar/',
        data: formData,
      );

      final code = response.data['code'];
      
      if (code == 200) {
        Fluttertoast.showToast(msg: '✅ 头像已提交审核');
        // 通知父页面刷新
        widget.onAvatarUpdated();
        // 返回上一页
        Navigator.pop(context);
      } else if (code == 400) {
        // 处理审核中的情况
        final message = response.data['message'] ?? '上传失败';
        Fluttertoast.showToast(msg: message);
      } else {
        Fluttertoast.showToast(
            msg: '❌ 上传失败：${response.data['message'] ?? '未知错误'}');
      }
    } catch (e) {
      print('上传头像失败: $e');
      // 检查是否是 DioException，提取更详细的错误信息
      String errorMsg = '上传失败';
      if (e is dio.DioException && e.response != null) {
        final responseData = e.response?.data;
        if (responseData is Map && responseData['message'] != null) {
          errorMsg = responseData['message'];
        }
      } else {
        errorMsg = '上传失败：$e';
      }
      Fluttertoast.showToast(msg: '❌ $errorMsg');
    } finally {
      setState(() {
        _isUploading = false;
      });
    }
  }
}

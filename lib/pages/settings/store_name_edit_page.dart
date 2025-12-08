import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' as dio;
import '../../services/api_service.dart';

/// 门店名称编辑页面
/// 修改门店名称需要同时上传门头照（外立面照片）进行审核
class StoreNameEditPage extends StatefulWidget {
  final String currentStoreName;
  final List<String>? currentStorefrontImages;
  final int? restaurantId;
  final Function()? onUpdated;

  const StoreNameEditPage({
    super.key,
    required this.currentStoreName,
    this.currentStorefrontImages,
    this.restaurantId,
    this.onUpdated,
  });

  @override
  State<StoreNameEditPage> createState() => _StoreNameEditPageState();
}

class _StoreNameEditPageState extends State<StoreNameEditPage> {
  final ApiService _apiService = ApiService();
  final TextEditingController _nameController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  bool _isSubmitting = false;
  List<String> _storefrontImages = []; // 已有的门头照URL
  List<File> _newImages = []; // 新选择的本地图片

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.currentStoreName;
    _storefrontImages = widget.currentStorefrontImages ?? [];
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: AppBar(
        title: const Text(
          '修改门店名称',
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
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 提示卡片
              _buildNoticeCard(),
              SizedBox(height: 24.h),

              // 门店名称输入
              _buildStoreNameSection(),
              SizedBox(height: 32.h),

              // 门头照上传
              _buildStorefrontSection(),
              SizedBox(height: 40.h),

              // 提交按钮
              _buildSubmitButton(),
              SizedBox(height: 20.h),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建提示卡片
  Widget _buildNoticeCard() {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFFF3E0),
            const Color(0xFFFFE0B2),
          ],
        ),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: const Color(0xFFFFB74D).withOpacity(0.5),
          width: 1,
        ),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: EdgeInsets.all(8.w),
            decoration: BoxDecoration(
              color: Colors.white,
              shape: BoxShape.circle,
              boxShadow: [
                BoxShadow(
                  color: const Color(0xFFFF9800).withOpacity(0.2),
                  blurRadius: 8,
                ),
              ],
            ),
            child: Icon(
              Icons.info_outline_rounded,
              color: const Color(0xFFFF9800),
              size: 20.sp,
            ),
          ),
          SizedBox(width: 12.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '修改须知',
                  style: TextStyle(
                    fontSize: 15.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFFE65100),
                  ),
                ),
                SizedBox(height: 6.h),
                Text(
                  '修改门店名称需要上传门头照（外立面照片）进行审核，审核通过后生效。',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: const Color(0xFF795548),
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建门店名称输入区域
  Widget _buildStoreNameSection() {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4.w,
                height: 18.h,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35),
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                '门店名称',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2D3142),
                ),
              ),
              Text(
                ' *',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          SizedBox(height: 16.h),
          TextField(
            controller: _nameController,
            maxLength: 30,
            decoration: InputDecoration(
              hintText: '请输入门店名称',
              hintStyle: TextStyle(
                color: Colors.grey[400],
                fontSize: 15.sp,
              ),
              filled: true,
              fillColor: const Color(0xFFF8F9FD),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: BorderSide.none,
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12.r),
                borderSide: const BorderSide(
                  color: Color(0xFFFF6B35),
                  width: 1.5,
                ),
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 16.w,
                vertical: 14.h,
              ),
              counterStyle: TextStyle(
                fontSize: 12.sp,
                color: Colors.grey[500],
              ),
            ),
            style: TextStyle(
              fontSize: 15.sp,
              color: const Color(0xFF2D3142),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建门头照上传区域
  Widget _buildStorefrontSection() {
    return Container(
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 10,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 4.w,
                height: 18.h,
                decoration: BoxDecoration(
                  color: const Color(0xFFFF6B35),
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                '门头照（外立面照片）',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2D3142),
                ),
              ),
              Text(
                ' *',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.red,
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            '请上传1-3张清晰的门头照片，需包含店铺招牌',
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 16.h),

          // 图片网格
          _buildImageGrid(),
        ],
      ),
    );
  }

  /// 构建图片网格
  Widget _buildImageGrid() {
    final totalImages = _storefrontImages.length + _newImages.length;
    final canAddMore = totalImages < 3;

    return Wrap(
      spacing: 12.w,
      runSpacing: 12.h,
      children: [
        // 已有的网络图片
        ..._storefrontImages.asMap().entries.map((entry) {
          return _buildNetworkImageItem(entry.value, entry.key);
        }),

        // 新选择的本地图片
        ..._newImages.asMap().entries.map((entry) {
          return _buildLocalImageItem(entry.value, entry.key);
        }),

        // 添加按钮
        if (canAddMore) _buildAddButton(),
      ],
    );
  }

  /// 构建网络图片项
  Widget _buildNetworkImageItem(String url, int index) {
    return Stack(
      children: [
        GestureDetector(
          onTap: () => _showImagePreview(url),
          child: Container(
            width: 100.w,
            height: 100.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: Colors.grey[300]!,
                width: 1,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11.r),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: Colors.grey[200],
                  child: const Center(
                    child: CircularProgressIndicator(strokeWidth: 2),
                  ),
                ),
                errorWidget: (context, url, error) => Container(
                  color: Colors.grey[200],
                  child: Icon(
                    Icons.broken_image,
                    color: Colors.grey[400],
                    size: 32.sp,
                  ),
                ),
              ),
            ),
          ),
        ),
        // 删除按钮
        Positioned(
          top: 4.w,
          right: 4.w,
          child: GestureDetector(
            onTap: () => _removeNetworkImage(index),
            child: Container(
              padding: EdgeInsets.all(4.w),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close,
                color: Colors.white,
                size: 16.sp,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 构建本地图片项
  Widget _buildLocalImageItem(File file, int index) {
    return Stack(
      children: [
        GestureDetector(
          onTap: () => _showLocalImagePreview(file),
          child: Container(
            width: 100.w,
            height: 100.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(
                color: const Color(0xFFFF6B35),
                width: 2,
              ),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: Image.file(
                file,
                fit: BoxFit.cover,
              ),
            ),
          ),
        ),
        // 新图片标识
        Positioned(
          bottom: 4.w,
          left: 4.w,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35),
              borderRadius: BorderRadius.circular(4.r),
            ),
            child: Text(
              '新',
              style: TextStyle(
                color: Colors.white,
                fontSize: 10.sp,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ),
        // 删除按钮
        Positioned(
          top: 4.w,
          right: 4.w,
          child: GestureDetector(
            onTap: () => _removeLocalImage(index),
            child: Container(
              padding: EdgeInsets.all(4.w),
              decoration: BoxDecoration(
                color: Colors.black.withOpacity(0.6),
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.close,
                color: Colors.white,
                size: 16.sp,
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 构建添加按钮
  Widget _buildAddButton() {
    return GestureDetector(
      onTap: _pickImage,
      child: Container(
        width: 100.w,
        height: 100.w,
        decoration: BoxDecoration(
          color: const Color(0xFFF8F9FD),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(
            color: Colors.grey[300]!,
            width: 1,
            style: BorderStyle.solid,
          ),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.add_photo_alternate_outlined,
              color: Colors.grey[500],
              size: 32.sp,
            ),
            SizedBox(height: 4.h),
            Text(
              '添加照片',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 构建提交按钮
  Widget _buildSubmitButton() {
    final isValid = _nameController.text.trim().isNotEmpty &&
        (_storefrontImages.isNotEmpty || _newImages.isNotEmpty);

    return Container(
      width: double.infinity,
      height: 52.h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.r),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: (isValid && !_isSubmitting)
              ? [const Color(0xFFFF6B35), const Color(0xFFF7931E)]
              : [Colors.grey[400]!, Colors.grey[500]!],
        ),
        boxShadow: (isValid && !_isSubmitting)
            ? [
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.4),
                  blurRadius: 20,
                  offset: const Offset(0, 8),
                ),
              ]
            : null,
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: (isValid && !_isSubmitting) ? _submitForReview : null,
          borderRadius: BorderRadius.circular(16.r),
          child: Center(
            child: _isSubmitting
                ? Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      SizedBox(
                        width: 20.w,
                        height: 20.w,
                        child: const CircularProgressIndicator(
                          strokeWidth: 2.5,
                          valueColor: AlwaysStoppedAnimation<Color>(
                            Colors.white,
                          ),
                        ),
                      ),
                      SizedBox(width: 12.w),
                      Text(
                        '提交中...',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  )
                : Text(
                    '提交审核',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                      letterSpacing: 0.5,
                    ),
                  ),
          ),
        ),
      ),
    );
  }

  /// 选择图片
  Future<void> _pickImage() async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _newImages.add(File(image.path));
        });
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '选择图片失败：$e');
    }
  }

  /// 删除网络图片
  void _removeNetworkImage(int index) {
    setState(() {
      _storefrontImages.removeAt(index);
    });
  }

  /// 删除本地图片
  void _removeLocalImage(int index) {
    setState(() {
      _newImages.removeAt(index);
    });
  }

  /// 显示网络图片预览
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
                ),
              ),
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

  /// 显示本地图片预览
  void _showLocalImagePreview(File file) {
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
              InteractiveViewer(
                child: Image.file(
                  file,
                  fit: BoxFit.contain,
                ),
              ),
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

  /// 提交审核
  Future<void> _submitForReview() async {
    final newName = _nameController.text.trim();
    if (newName.isEmpty) {
      Fluttertoast.showToast(msg: '请输入门店名称');
      return;
    }

    if (_storefrontImages.isEmpty && _newImages.isEmpty) {
      Fluttertoast.showToast(msg: '请上传至少一张门头照');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      // 构建 FormData
      final formData = dio.FormData();
      
      // 添加餐厅ID
      if (widget.restaurantId != null) {
        formData.fields.add(MapEntry('restaurant_id', widget.restaurantId.toString()));
      }
      
      // 添加新名称
      formData.fields.add(MapEntry('restaurant_name', newName));
      
      // 添加已有的门头照URL
      for (var url in _storefrontImages) {
        formData.fields.add(MapEntry('existing_storefront_images', url));
      }
      
      // 添加新上传的图片
      for (var i = 0; i < _newImages.length; i++) {
        formData.files.add(MapEntry(
          'storefront_images',
          await dio.MultipartFile.fromFile(
            _newImages[i].path,
            filename: 'storefront_$i.jpg',
          ),
        ));
      }

      final response = await _apiService.post(
        '/merchant/api/merchant/update-store-name/',
        data: formData,
      );

      if (response.data['code'] == 200) {
        Fluttertoast.showToast(msg: '✅ 已提交审核，请等待审核结果');
        widget.onUpdated?.call();
        Navigator.pop(context);
      } else {
        Fluttertoast.showToast(
          msg: '❌ 提交失败：${response.data['message'] ?? '未知错误'}',
        );
      }
    } catch (e) {
      print('提交审核失败: $e');
      Fluttertoast.showToast(msg: '❌ 提交失败：$e');
    } finally {
      setState(() {
        _isSubmitting = false;
      });
    }
  }
}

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
  bool _isLoading = true;
  
  // 门头照
  List<String> _storefrontImages = []; // 已有的门头照URL
  List<File> _newStorefrontImages = []; // 新选择的门头照
  
  // 营业执照
  List<String> _businessLicenseImages = []; // 已有的营业执照URL
  List<File> _newBusinessLicenseImages = []; // 新选择的营业执照
  
  // 品牌授权书（选填）
  List<File> _brandAuthImages = []; // 品牌授权书

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.currentStoreName;
    _storefrontImages = widget.currentStorefrontImages ?? [];
    _loadExistingData();
  }
  
  /// 加载已有的证件和门头照数据
  Future<void> _loadExistingData() async {
    try {
      final response = await _apiService.get('/merchant/restaurant-extended-info/');
      
      if (response.data['code'] == 200 && response.data['data'] != null) {
        final data = response.data['data'];
        
        if (mounted) {
          setState(() {
            // 加载门头照
            if (data['storefront_images'] != null) {
              _storefrontImages = List<String>.from(data['storefront_images']);
            }
            
            // 加载营业执照
            if (data['business_license_image'] != null && 
                data['business_license_image'].toString().isNotEmpty) {
              _businessLicenseImages = [data['business_license_image']];
            }
            
            _isLoading = false;
          });
        }
      } else {
        if (mounted) {
          setState(() => _isLoading = false);
        }
      }
    } catch (e) {
      print('加载已有数据失败: $e');
      if (mounted) {
        setState(() => _isLoading = false);
      }
    }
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
      body: _isLoading 
        ? const Center(child: CircularProgressIndicator())
        : SingleChildScrollView(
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

              // 营业执照上传（必填）
              _buildBusinessLicenseSection(),
              SizedBox(height: 24.h),
              
              // 门头照上传（必填）
              _buildStorefrontSection(),
              SizedBox(height: 24.h),
              
              // 品牌授权书（选填）
              _buildBrandAuthSection(),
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
                  '修改门店名称需要提交以下材料进行审核：',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: const Color(0xFF795548),
                    height: 1.5,
                  ),
                ),
                SizedBox(height: 8.h),
                _buildNoticeItem('1. 营业执照复印件（必填）', '店铺名称须与营业执照一致'),
                _buildNoticeItem('2. 门头照/外立面照片（必填）', '需包含店铺招牌'),
                _buildNoticeItem('3. 品牌授权书（选填）', '如名称含品牌字样需提供'),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建提示项
  Widget _buildNoticeItem(String title, String subtitle) {
    return Padding(
      padding: EdgeInsets.only(bottom: 4.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.check_circle,
            size: 14.sp,
            color: const Color(0xFFFF9800),
          ),
          SizedBox(width: 6.w),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 12.sp,
                    fontWeight: FontWeight.w600,
                    color: const Color(0xFF795548),
                  ),
                ),
                Text(
                  subtitle,
                  style: TextStyle(
                    fontSize: 11.sp,
                    color: const Color(0xFF9E9E9E),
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

  /// 构建营业执照上传区域
  Widget _buildBusinessLicenseSection() {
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
                '营业执照',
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
            '店铺名称必须与营业执照上的名称一致',
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 16.h),
          _buildImageUploadGrid(
            existingImages: _businessLicenseImages,
            newImages: _newBusinessLicenseImages,
            maxCount: 1,
            onPickImage: () => _pickImageFor('business_license'),
            onRemoveExisting: (index) => setState(() => _businessLicenseImages.removeAt(index)),
            onRemoveNew: (index) => setState(() => _newBusinessLicenseImages.removeAt(index)),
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
          _buildImageUploadGrid(
            existingImages: _storefrontImages,
            newImages: _newStorefrontImages,
            maxCount: 3,
            onPickImage: () => _pickImageFor('storefront'),
            onRemoveExisting: (index) => setState(() => _storefrontImages.removeAt(index)),
            onRemoveNew: (index) => setState(() => _newStorefrontImages.removeAt(index)),
          ),
        ],
      ),
    );
  }

  /// 构建品牌授权书上传区域（选填）
  Widget _buildBrandAuthSection() {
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
                  color: Colors.grey[400],
                  borderRadius: BorderRadius.circular(2.r),
                ),
              ),
              SizedBox(width: 10.w),
              Text(
                '品牌授权书',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2D3142),
                ),
              ),
              SizedBox(width: 8.w),
              Container(
                padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
                decoration: BoxDecoration(
                  color: Colors.grey[200],
                  borderRadius: BorderRadius.circular(4.r),
                ),
                child: Text(
                  '选填',
                  style: TextStyle(
                    fontSize: 10.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            '如店名包含品牌名称，请提供品牌授权书',
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.grey[600],
            ),
          ),
          SizedBox(height: 16.h),
          _buildImageUploadGrid(
            existingImages: [],
            newImages: _brandAuthImages,
            maxCount: 1,
            onPickImage: () => _pickImageFor('brand_auth'),
            onRemoveExisting: (index) {},
            onRemoveNew: (index) => setState(() => _brandAuthImages.removeAt(index)),
          ),
        ],
      ),
    );
  }

  /// 通用图片上传网格
  Widget _buildImageUploadGrid({
    required List<String> existingImages,
    required List<File> newImages,
    required int maxCount,
    required VoidCallback onPickImage,
    required Function(int) onRemoveExisting,
    required Function(int) onRemoveNew,
  }) {
    final totalImages = existingImages.length + newImages.length;
    final canAddMore = totalImages < maxCount;

    return Wrap(
      spacing: 12.w,
      runSpacing: 12.h,
      children: [
        // 已有的网络图片
        ...existingImages.asMap().entries.map((entry) {
          return _buildNetworkImageItemGeneric(entry.value, () => onRemoveExisting(entry.key));
        }),

        // 新选择的本地图片
        ...newImages.asMap().entries.map((entry) {
          return _buildLocalImageItemGeneric(entry.value, () => onRemoveNew(entry.key));
        }),

        // 添加按钮
        if (canAddMore) _buildAddButtonGeneric(onPickImage),
      ],
    );
  }

  /// 通用网络图片项
  Widget _buildNetworkImageItemGeneric(String url, VoidCallback onRemove) {
    return Stack(
      children: [
        GestureDetector(
          onTap: () => _showImagePreview(url),
          child: Container(
            width: 100.w,
            height: 100.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: Colors.grey[300]!, width: 1),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(11.r),
              child: CachedNetworkImage(
                imageUrl: url,
                fit: BoxFit.cover,
                placeholder: (context, url) => Container(
                  color: Colors.grey[200],
                  child: const Center(child: CircularProgressIndicator(strokeWidth: 2)),
                ),
                errorWidget: (context, url, error) => Container(
                  color: Colors.grey[200],
                  child: Icon(Icons.broken_image, color: Colors.grey[400], size: 32.sp),
                ),
              ),
            ),
          ),
        ),
        Positioned(
          top: 4.w, right: 4.w,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: EdgeInsets.all(4.w),
              decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), shape: BoxShape.circle),
              child: Icon(Icons.close, color: Colors.white, size: 16.sp),
            ),
          ),
        ),
      ],
    );
  }

  /// 通用本地图片项
  Widget _buildLocalImageItemGeneric(File file, VoidCallback onRemove) {
    return Stack(
      children: [
        GestureDetector(
          onTap: () => _showLocalImagePreview(file),
          child: Container(
            width: 100.w,
            height: 100.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(12.r),
              border: Border.all(color: const Color(0xFFFF6B35), width: 2),
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10.r),
              child: Image.file(file, fit: BoxFit.cover),
            ),
          ),
        ),
        Positioned(
          bottom: 4.w, left: 4.w,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 6.w, vertical: 2.h),
            decoration: BoxDecoration(
              color: const Color(0xFFFF6B35),
              borderRadius: BorderRadius.circular(4.r),
            ),
            child: Text('新', style: TextStyle(color: Colors.white, fontSize: 10.sp, fontWeight: FontWeight.bold)),
          ),
        ),
        Positioned(
          top: 4.w, right: 4.w,
          child: GestureDetector(
            onTap: onRemove,
            child: Container(
              padding: EdgeInsets.all(4.w),
              decoration: BoxDecoration(color: Colors.black.withOpacity(0.6), shape: BoxShape.circle),
              child: Icon(Icons.close, color: Colors.white, size: 16.sp),
            ),
          ),
        ),
      ],
    );
  }

  /// 通用添加按钮
  Widget _buildAddButtonGeneric(VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 100.w,
        height: 100.w,
        decoration: BoxDecoration(
          color: const Color(0xFFF8F9FD),
          borderRadius: BorderRadius.circular(12.r),
          border: Border.all(color: Colors.grey[300]!, width: 1),
        ),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(Icons.add_photo_alternate_outlined, color: Colors.grey[500], size: 32.sp),
            SizedBox(height: 4.h),
            Text('添加照片', style: TextStyle(fontSize: 12.sp, color: Colors.grey[500])),
          ],
        ),
      ),
    );
  }

  /// 构建提交按钮
  Widget _buildSubmitButton() {
    // 验证：名称 + 营业执照 + 门头照
    final hasName = _nameController.text.trim().isNotEmpty;
    final hasBusinessLicense = _businessLicenseImages.isNotEmpty || _newBusinessLicenseImages.isNotEmpty;
    final hasStorefront = _storefrontImages.isNotEmpty || _newStorefrontImages.isNotEmpty;
    final isValid = hasName && hasBusinessLicense && hasStorefront;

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

  /// 选择图片（根据类型）
  Future<void> _pickImageFor(String type) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          switch (type) {
            case 'storefront':
              _newStorefrontImages.add(File(image.path));
              break;
            case 'business_license':
              _newBusinessLicenseImages.add(File(image.path));
              break;
            case 'brand_auth':
              _brandAuthImages.add(File(image.path));
              break;
          }
        });
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '选择图片失败：$e');
    }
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

    // 检查营业执照
    if (_businessLicenseImages.isEmpty && _newBusinessLicenseImages.isEmpty) {
      Fluttertoast.showToast(msg: '请上传营业执照');
      return;
    }

    // 检查门头照
    if (_storefrontImages.isEmpty && _newStorefrontImages.isEmpty) {
      Fluttertoast.showToast(msg: '请上传至少一张门头照');
      return;
    }

    // 检查是否有变更
    if (newName == widget.currentStoreName && 
        _newStorefrontImages.isEmpty && 
        _newBusinessLicenseImages.isEmpty) {
      Fluttertoast.showToast(msg: '请修改门店名称或上传新的材料');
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
      
      // 添加新上传的门头照
      for (var i = 0; i < _newStorefrontImages.length; i++) {
        formData.files.add(MapEntry(
          'storefront_images',
          await dio.MultipartFile.fromFile(
            _newStorefrontImages[i].path,
            filename: 'storefront_$i.jpg',
          ),
        ));
      }
      
      // 添加已有的营业执照URL
      for (var url in _businessLicenseImages) {
        formData.fields.add(MapEntry('existing_business_license', url));
      }
      
      // 添加新上传的营业执照
      for (var i = 0; i < _newBusinessLicenseImages.length; i++) {
        formData.files.add(MapEntry(
          'business_license_images',
          await dio.MultipartFile.fromFile(
            _newBusinessLicenseImages[i].path,
            filename: 'business_license_$i.jpg',
          ),
        ));
      }
      
      // 添加品牌授权书（选填）
      for (var i = 0; i < _brandAuthImages.length; i++) {
        formData.files.add(MapEntry(
          'brand_auth_images',
          await dio.MultipartFile.fromFile(
            _brandAuthImages[i].path,
            filename: 'brand_auth_$i.jpg',
          ),
        ));
      }

      final response = await _apiService.post(
        '/merchant/update-store-name/',
        data: formData,
      );

      if (response.data['code'] == 200) {
        // 显示成功弹窗
        if (mounted) {
          _showSuccessDialog();
        }
      } else {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '提交失败',
        );
      }
    } on dio.DioException catch (e) {
      print('提交审核失败: $e');
      // 处理后端返回的错误信息
      if (e.response?.data != null && e.response?.data['message'] != null) {
        Fluttertoast.showToast(msg: e.response?.data['message']);
      } else if (e.response?.statusCode == 400) {
        Fluttertoast.showToast(msg: '正在审核中，请勿重复提交');
      } else {
        Fluttertoast.showToast(msg: '提交失败，请稍后重试');
      }
    } catch (e) {
      print('提交审核失败: $e');
      Fluttertoast.showToast(msg: '提交失败，请稍后重试');
    } finally {
      if (mounted) {
        setState(() {
          _isSubmitting = false;
        });
      }
    }
  }

  /// 显示提交成功弹窗
  void _showSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Padding(
          padding: EdgeInsets.all(24.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 成功图标
              Container(
                width: 72.w,
                height: 72.w,
                decoration: BoxDecoration(
                  color: const Color(0xFFE8F5E9),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.check_circle_outline_rounded,
                  color: const Color(0xFF4CAF50),
                  size: 40.sp,
                ),
              ),
              SizedBox(height: 20.h),
              
              // 标题
              Text(
                '提交成功',
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF2D3142),
                ),
              ),
              SizedBox(height: 12.h),
              
              // 说明
              Text(
                '您的门店名称修改申请已提交\n预计1-3个工作日内审核完成',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  height: 1.5,
                ),
              ),
              SizedBox(height: 24.h),
              
              // 确定按钮
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton(
                  onPressed: () {
                    Navigator.pop(context); // 关闭弹窗
                    widget.onUpdated?.call();
                    Navigator.pop(this.context); // 返回上一页
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                    elevation: 0,
                  ),
                  child: Text(
                    '我知道了',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.white,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:dio/dio.dart' as dio;
import '../../services/api_service.dart';

/// 门店地址编辑页面
/// 修改门店地址需要同时上传门头照和营业执照进行审核
class StoreAddressEditPage extends StatefulWidget {
  final String currentProvince;
  final String currentCity;
  final String currentDistrict;
  final String currentDetailedAddress;
  final int? restaurantId;
  final Function()? onUpdated;

  const StoreAddressEditPage({
    super.key,
    required this.currentProvince,
    required this.currentCity,
    required this.currentDistrict,
    required this.currentDetailedAddress,
    this.restaurantId,
    this.onUpdated,
  });

  @override
  State<StoreAddressEditPage> createState() => _StoreAddressEditPageState();
}

class _StoreAddressEditPageState extends State<StoreAddressEditPage> {
  final ApiService _apiService = ApiService();
  final TextEditingController _provinceController = TextEditingController();
  final TextEditingController _cityController = TextEditingController();
  final TextEditingController _districtController = TextEditingController();
  final TextEditingController _detailedAddressController = TextEditingController();
  final ImagePicker _picker = ImagePicker();

  bool _isSubmitting = false;
  bool _isLoading = true;
  
  // 门头照
  List<String> _storefrontImages = [];
  List<File> _newStorefrontImages = [];
  
  // 营业执照
  List<String> _businessLicenseImages = [];
  List<File> _newBusinessLicenseImages = [];
  
  // 原始数据（用于检测变更）
  List<String> _originalStorefrontImages = [];
  List<String> _originalBusinessLicenseImages = [];

  @override
  void initState() {
    super.initState();
    _provinceController.text = widget.currentProvince;
    _cityController.text = widget.currentCity;
    _districtController.text = widget.currentDistrict;
    _detailedAddressController.text = widget.currentDetailedAddress;
    
    // 监听文本变化
    _provinceController.addListener(_onDataChanged);
    _cityController.addListener(_onDataChanged);
    _districtController.addListener(_onDataChanged);
    _detailedAddressController.addListener(_onDataChanged);
    
    _loadExistingData();
  }
  
  void _onDataChanged() {
    if (mounted) setState(() {});
  }
  
  /// 检查是否有数据变更
  bool get _hasChanges {
    // 检查地址是否变更
    final addressChanged = 
        _provinceController.text.trim() != widget.currentProvince ||
        _cityController.text.trim() != widget.currentCity ||
        _districtController.text.trim() != widget.currentDistrict ||
        _detailedAddressController.text.trim() != widget.currentDetailedAddress;
    
    // 检查门头照是否变更
    final storefrontChanged = 
        _newStorefrontImages.isNotEmpty ||
        _storefrontImages.length != _originalStorefrontImages.length ||
        !_listEquals(_storefrontImages, _originalStorefrontImages);
    
    // 检查营业执照是否变更
    final licenseChanged = 
        _newBusinessLicenseImages.isNotEmpty ||
        _businessLicenseImages.length != _originalBusinessLicenseImages.length ||
        !_listEquals(_businessLicenseImages, _originalBusinessLicenseImages);
    
    return addressChanged || storefrontChanged || licenseChanged;
  }
  
  bool _listEquals(List<String> a, List<String> b) {
    if (a.length != b.length) return false;
    for (int i = 0; i < a.length; i++) {
      if (a[i] != b[i]) return false;
    }
    return true;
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
              _originalStorefrontImages = List<String>.from(_storefrontImages);
            }
            
            // 加载营业执照
            if (data['business_license_image'] != null && 
                data['business_license_image'].toString().isNotEmpty) {
              _businessLicenseImages = [data['business_license_image']];
              _originalBusinessLicenseImages = List<String>.from(_businessLicenseImages);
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
    _provinceController.removeListener(_onDataChanged);
    _cityController.removeListener(_onDataChanged);
    _districtController.removeListener(_onDataChanged);
    _detailedAddressController.removeListener(_onDataChanged);
    _provinceController.dispose();
    _cityController.dispose();
    _districtController.dispose();
    _detailedAddressController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF8F9FD),
      appBar: AppBar(
        title: const Text(
          '修改门店地址',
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

              // 地址输入
              _buildAddressSection(),
              SizedBox(height: 32.h),

              // 营业执照上传（必填）
              _buildBusinessLicenseSection(),
              SizedBox(height: 24.h),
              
              // 门头照上传（必填）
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
            const Color(0xFFFFF3E0).withOpacity(0.9),
            const Color(0xFFFFE0B2).withOpacity(0.7),
          ],
        ),
        borderRadius: BorderRadius.circular(16.r),
        border: Border.all(
          color: const Color(0xFFFFB74D).withOpacity(0.3),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.info_outline,
                color: const Color(0xFFFF6B35),
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Text(
                '修改须知',
                style: TextStyle(
                  fontSize: 15.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFE65100),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          _buildNoticeItem('1', '新门店实景照片/门头照（必填）', '需包含新地址的店铺招牌'),
          SizedBox(height: 8.h),
          _buildNoticeItem('2', '营业执照（必填）', '如营业执照地址也变更，需提供新执照'),
          SizedBox(height: 8.h),
          _buildNoticeItem('3', '审核时间', '1-3个工作日'),
        ],
      ),
    );
  }

  /// 构建提示项
  Widget _buildNoticeItem(String number, String title, String subtitle) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Container(
          width: 18.w,
          height: 18.w,
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35).withOpacity(0.15),
            shape: BoxShape.circle,
          ),
          child: Center(
            child: Text(
              number,
              style: TextStyle(
                fontSize: 11.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFFFF6B35),
              ),
            ),
          ),
        ),
        SizedBox(width: 10.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 13.sp,
                  fontWeight: FontWeight.w600,
                  color: const Color(0xFF5D4037),
                ),
              ),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: const Color(0xFF8D6E63),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  /// 构建地址输入区域
  Widget _buildAddressSection() {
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
                '门店地址',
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
          
          // 省份
          _buildAddressField('省份', _provinceController, '请输入省份'),
          SizedBox(height: 12.h),
          
          // 城市
          _buildAddressField('城市', _cityController, '请输入城市'),
          SizedBox(height: 12.h),
          
          // 区/县
          _buildAddressField('区/县', _districtController, '请输入区/县'),
          SizedBox(height: 12.h),
          
          // 详细地址
          _buildAddressField('详细地址', _detailedAddressController, '请输入详细地址（街道、门牌号等）', maxLines: 2),
        ],
      ),
    );
  }

  /// 构建地址输入字段
  Widget _buildAddressField(String label, TextEditingController controller, String hint, {int maxLines = 1}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 13.sp,
            color: Colors.grey[600],
          ),
        ),
        SizedBox(height: 6.h),
        TextField(
          controller: controller,
          maxLines: maxLines,
          decoration: InputDecoration(
            hintText: hint,
            hintStyle: TextStyle(
              color: Colors.grey[400],
              fontSize: 14.sp,
            ),
            filled: true,
            fillColor: const Color(0xFFF8F9FD),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide.none,
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: BorderSide(color: Colors.grey[200]!, width: 1),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12.r),
              borderSide: const BorderSide(color: Color(0xFFFF6B35), width: 1.5),
            ),
            contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
          ),
          style: TextStyle(
            fontSize: 15.sp,
            color: const Color(0xFF2D3142),
          ),
        ),
      ],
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
            '如营业执照地址也变更，请上传新的营业执照',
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
                '新门店实景照片/门头照',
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
            '请上传1-3张新地址的门头照片，需包含店铺招牌',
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
        ...existingImages.asMap().entries.map((entry) {
          return _buildNetworkImageItem(entry.value, () => onRemoveExisting(entry.key));
        }),
        ...newImages.asMap().entries.map((entry) {
          return _buildLocalImageItem(entry.value, () => onRemoveNew(entry.key));
        }),
        if (canAddMore) _buildAddButton(onPickImage),
      ],
    );
  }

  /// 网络图片项
  Widget _buildNetworkImageItem(String url, VoidCallback onRemove) {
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

  /// 本地图片项
  Widget _buildLocalImageItem(File file, VoidCallback onRemove) {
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

  /// 添加按钮
  Widget _buildAddButton(VoidCallback onTap) {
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
    final hasAddress = _provinceController.text.trim().isNotEmpty &&
        _cityController.text.trim().isNotEmpty &&
        _districtController.text.trim().isNotEmpty &&
        _detailedAddressController.text.trim().isNotEmpty;
    final hasBusinessLicense = _businessLicenseImages.isNotEmpty || _newBusinessLicenseImages.isNotEmpty;
    final hasStorefront = _storefrontImages.isNotEmpty || _newStorefrontImages.isNotEmpty;
    
    // 必须有数据变更且满足必填条件才能提交
    final canSubmit = hasAddress && hasBusinessLicense && hasStorefront && _hasChanges;

    return Container(
      width: double.infinity,
      height: 52.h,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16.r),
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: (canSubmit && !_isSubmitting)
              ? [const Color(0xFFFF6B35), const Color(0xFFF7931E)]
              : [Colors.grey[400]!, Colors.grey[500]!],
        ),
        boxShadow: (canSubmit && !_isSubmitting)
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
          onTap: (canSubmit && !_isSubmitting) ? _submitForReview : null,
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
                          valueColor: AlwaysStoppedAnimation<Color>(Colors.white),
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
                    _hasChanges ? '提交审核' : '请修改数据后提交',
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
          if (type == 'storefront') {
            _newStorefrontImages.add(File(image.path));
          } else if (type == 'business_license') {
            _newBusinessLicenseImages.add(File(image.path));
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
                ),
              ),
              Positioned(
                top: 50.h,
                right: 20.w,
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white, size: 30),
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
                child: Image.file(file, fit: BoxFit.contain),
              ),
              Positioned(
                top: 50.h,
                right: 20.w,
                child: IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close, color: Colors.white, size: 30),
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
    final province = _provinceController.text.trim();
    final city = _cityController.text.trim();
    final district = _districtController.text.trim();
    final detailedAddress = _detailedAddressController.text.trim();

    if (province.isEmpty || city.isEmpty || district.isEmpty || detailedAddress.isEmpty) {
      Fluttertoast.showToast(msg: '请填写完整的地址信息');
      return;
    }

    if (_businessLicenseImages.isEmpty && _newBusinessLicenseImages.isEmpty) {
      Fluttertoast.showToast(msg: '请上传营业执照');
      return;
    }

    if (_storefrontImages.isEmpty && _newStorefrontImages.isEmpty) {
      Fluttertoast.showToast(msg: '请上传至少一张门头照');
      return;
    }

    // 检查是否有变更
    final oldAddress = '${widget.currentProvince}${widget.currentCity}${widget.currentDistrict}${widget.currentDetailedAddress}';
    final newAddress = '$province$city$district$detailedAddress';
    if (newAddress == oldAddress && 
        _newStorefrontImages.isEmpty && 
        _newBusinessLicenseImages.isEmpty) {
      Fluttertoast.showToast(msg: '请修改地址或上传新的材料');
      return;
    }

    setState(() {
      _isSubmitting = true;
    });

    try {
      final formData = dio.FormData();
      
      if (widget.restaurantId != null) {
        formData.fields.add(MapEntry('restaurant_id', widget.restaurantId.toString()));
      }
      
      // 添加地址信息
      formData.fields.add(MapEntry('province', province));
      formData.fields.add(MapEntry('city', city));
      formData.fields.add(MapEntry('district', district));
      formData.fields.add(MapEntry('detailed_address', detailedAddress));
      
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

      final response = await _apiService.post(
        '/merchant/update-store-address/',
        data: formData,
      );

      if (response.data['code'] == 200) {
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
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              color: const Color(0xFF4CAF50),
              size: 60.sp,
            ),
            SizedBox(height: 16.h),
            Text(
              '提交成功',
              style: TextStyle(
                fontSize: 18.sp,
                fontWeight: FontWeight.bold,
                color: const Color(0xFF2D3142),
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '您的地址修改申请已提交\n审核通过后将自动更新',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
          ],
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                Navigator.pop(context);
                widget.onUpdated?.call();
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12.r),
                ),
                padding: EdgeInsets.symmetric(vertical: 12.h),
              ),
              child: const Text('知道了', style: TextStyle(color: Colors.white)),
            ),
          ),
        ],
      ),
    );
  }
}

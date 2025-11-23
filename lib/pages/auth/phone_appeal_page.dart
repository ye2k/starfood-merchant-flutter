import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:get/get.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/api_service.dart';
import '../../routes/app_routes.dart';

class PhoneAppealPage extends StatefulWidget {
  const PhoneAppealPage({super.key});

  @override
  State<PhoneAppealPage> createState() => _PhoneAppealPageState();
}

class _PhoneAppealPageState extends State<PhoneAppealPage> {
  final ApiService _apiService = ApiService();
  final ImagePicker _picker = ImagePicker();
  
  final TextEditingController _newPhoneController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  
  // 从上一页传递的参数
  String? _idType;
  String? _idNumber;
  String? _name;
  
  // 上传的图片
  File? _idFrontImage;
  File? _idBackImage;
  File? _licenseImage;
  
  bool _isLoading = false;

  @override
  void initState() {
    super.initState();
    // 获取传递的参数
    final args = Get.arguments as Map?;
    if (args != null) {
      _idType = args['id_type'];
      _idNumber = args['id_number'];
      _name = args['name'];
    }
  }

  @override
  void dispose() {
    _newPhoneController.dispose();
    _reasonController.dispose();
    super.dispose();
  }
  
  // 选择图片
  Future<void> _pickImage(String type) async {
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
            case 'id_front':
              _idFrontImage = File(image.path);
              break;
            case 'id_back':
              _idBackImage = File(image.path);
              break;
            case 'license':
              _licenseImage = File(image.path);
              break;
          }
        });
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '选择图片失败');
    }
  }
  
  // 拍照
  Future<void> _takePhoto(String type) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      
      if (image != null) {
        setState(() {
          switch (type) {
            case 'id_front':
              _idFrontImage = File(image.path);
              break;
            case 'id_back':
              _idBackImage = File(image.path);
              break;
            case 'license':
              _licenseImage = File(image.path);
              break;
          }
        });
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '拍照失败');
    }
  }
  
  // 显示选择图片来源对话框
  void _showImageSourceDialog(String type) {
    Get.bottomSheet(
      Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.only(
            topLeft: Radius.circular(20),
            topRight: Radius.circular(20),
          ),
        ),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.camera_alt, color: Color(0xFFFF6B35)),
                title: const Text('拍照'),
                onTap: () {
                  Get.back();
                  _takePhoto(type);
                },
              ),
              ListTile(
                leading: const Icon(Icons.photo_library, color: Color(0xFFFF6B35)),
                title: const Text('从相册选择'),
                onTap: () {
                  Get.back();
                  _pickImage(type);
                },
              ),
              ListTile(
                leading: const Icon(Icons.cancel, color: Colors.grey),
                title: const Text('取消'),
                onTap: () => Get.back(),
              ),
            ],
          ),
        ),
      ),
    );
  }
  
  // 提交申诉
  Future<void> _submitAppeal() async {
    // 验证必填项
    if (_idFrontImage == null) {
      Fluttertoast.showToast(msg: '请上传身份证正面照片');
      return;
    }
    
    if (_idBackImage == null) {
      Fluttertoast.showToast(msg: '请上传身份证反面照片');
      return;
    }
    
    if (_licenseImage == null) {
      Fluttertoast.showToast(msg: '请上传营业执照照片');
      return;
    }
    
    final newPhone = _newPhoneController.text.trim();
    if (newPhone.isEmpty) {
      Fluttertoast.showToast(msg: '请输入新的手机号');
      return;
    }
    
    if (!_isValidPhone(newPhone)) {
      Fluttertoast.showToast(msg: '请输入正确的手机号');
      return;
    }
    
    setState(() => _isLoading = true);
    
    try {
      // TODO: 上传图片并调用后端接口提交申诉
      // 这里暂时模拟提交
      await Future.delayed(const Duration(seconds: 2));
      
      setState(() => _isLoading = false);
      
      // 跳转到成功页面
      Get.offNamed(
        AppRoutes.appealSuccess,
        arguments: {
          'appeal_id': '202411210001',
          'estimated_time': '1-3个工作日',
        },
      );
      
    } catch (e) {
      Fluttertoast.showToast(msg: '提交失败: ${e.toString()}');
    } finally {
      setState(() => _isLoading = false);
    }
  }
  
  // 验证手机号格式
  bool _isValidPhone(String phone) {
    return RegExp(r'^1[3-9]\d{9}$').hasMatch(phone);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
        title: const Text(
          '手机号申诉',
          style: TextStyle(color: Colors.black87),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(16.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 信息提示卡片
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: Colors.blue[50],
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.info_outline,
                          color: Colors.blue[700],
                          size: 20.sp,
                        ),
                        SizedBox(width: 8.w),
                        Expanded(
                          child: Text(
                            '请上传清晰的证件照片，确保信息完整可见',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.blue[700],
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 20.h),
                  
                  // 身份信息
                  _buildSectionTitle('身份信息'),
                  SizedBox(height: 12.h),
                  
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _buildInfoRow('证件类型', _idType ?? ''),
                        Divider(height: 24.h),
                        _buildInfoRow('证件号码', _idNumber ?? ''),
                        Divider(height: 24.h),
                        _buildInfoRow('姓名', _name ?? ''),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 24.h),
                  
                  // 上传证件照片
                  _buildSectionTitle('上传证件照片'),
                  SizedBox(height: 12.h),
                  
                  Container(
                    padding: EdgeInsets.all(16.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Column(
                      children: [
                        _buildImageUpload(
                          '身份证正面',
                          _idFrontImage,
                          () => _showImageSourceDialog('id_front'),
                        ),
                        SizedBox(height: 16.h),
                        _buildImageUpload(
                          '身份证反面',
                          _idBackImage,
                          () => _showImageSourceDialog('id_back'),
                        ),
                        SizedBox(height: 16.h),
                        _buildImageUpload(
                          '营业执照',
                          _licenseImage,
                          () => _showImageSourceDialog('license'),
                        ),
                      ],
                    ),
                  ),
                  
                  SizedBox(height: 24.h),
                  
                  // 新手机号
                  _buildSectionTitle('新手机号'),
                  SizedBox(height: 12.h),
                  
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 16.w),
                    child: TextField(
                      controller: _newPhoneController,
                      keyboardType: TextInputType.phone,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(11),
                      ],
                      decoration: InputDecoration(
                        hintText: '请输入新的手机号',
                        hintStyle: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[400],
                        ),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.symmetric(vertical: 16.h),
                      ),
                    ),
                  ),
                  
                  SizedBox(height: 24.h),
                  
                  // 申诉原因（可选）
                  _buildSectionTitle('申诉原因（可选）'),
                  SizedBox(height: 12.h),
                  
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                    child: TextField(
                      controller: _reasonController,
                      maxLines: 4,
                      decoration: InputDecoration(
                        hintText: '请简要说明原因（例如：原手机号已停用）',
                        hintStyle: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[400],
                        ),
                        border: InputBorder.none,
                      ),
                    ),
                  ),
                  
                  SizedBox(height: 40.h),
                ],
              ),
            ),
          ),
          
          // 底部提交按钮
          Container(
            padding: EdgeInsets.all(16.w),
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
            child: SizedBox(
              height: 50.h,
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _isLoading ? null : _submitAppeal,
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4A90E2),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(25),
                  ),
                  elevation: 0,
                  disabledBackgroundColor: const Color(0xFF4A90E2).withOpacity(0.5),
                ),
                child: _isLoading
                    ? const SizedBox(
                        width: 24,
                        height: 24,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : Text(
                        '提交申诉',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                          color: Colors.white,
                        ),
                      ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  // 构建章节标题
  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4.w,
          height: 16.h,
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35),
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        SizedBox(width: 8.w),
        Text(
          title,
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
      ],
    );
  }
  
  // 构建信息行
  Widget _buildInfoRow(String label, String value) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[600],
          ),
        ),
        Text(
          value,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
  
  // 构建图片上传组件
  Widget _buildImageUpload(String label, File? image, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
        SizedBox(height: 8.h),
        GestureDetector(
          onTap: onTap,
          child: Container(
            height: 120.h,
            width: double.infinity,
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: image != null ? const Color(0xFFFF6B35) : Colors.grey[300]!,
                width: 1.5,
              ),
            ),
            child: image != null
                ? ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: Image.file(
                      image,
                      fit: BoxFit.cover,
                    ),
                  )
                : Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate_outlined,
                        size: 40.sp,
                        color: Colors.grey[400],
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '点击上传',
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }
}

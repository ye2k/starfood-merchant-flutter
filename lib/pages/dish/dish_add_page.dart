import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';
import 'package:starfood_merchant/services/category_service.dart';
import 'package:starfood_merchant/services/dish_service.dart';
import 'package:starfood_merchant/utils/auth_helper.dart';
import 'category_management_page.dart';

class DishAddPage extends StatefulWidget {
  const DishAddPage({super.key});

  @override
  State<DishAddPage> createState() => _DishAddPageState();
}

class _DishAddPageState extends State<DishAddPage> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  final CategoryService _categoryService = CategoryService();
  final DishService _dishService = DishService();
  
  // 表单控制器
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _priceController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();
  
  // 图片列表
  final List<File> _images = [];
  final List<String> _imageUrls = [];
  
  // 预制菜状态
  String _prefabStatus = 'no_display';
  
  // 分类
  String? _selectedCategory;
  List<Map<String, dynamic>> _categories = [];
  
  // 是否编辑模式
  bool _isEditMode = false;
  
  bool _isLoading = false;
  bool _loadingCategories = true;
  
  @override
  void initState() {
    super.initState();
    // 加载分类
    _loadCategories();
    
    // 检查是否是编辑模式
    final arguments = Get.arguments;
    if (arguments != null && arguments is Map<String, dynamic>) {
      _isEditMode = true;
      _loadDishData(arguments);
    }
  }
  
  Future<void> _loadCategories() async {
    setState(() {
      _loadingCategories = true;
    });
    
    try {
      print('📋 [添加菜品页] 开始加载分类列表...');
      
      // 检查登录状态
      final isLoggedIn = await AuthHelper.checkLoginStatus(showToast: false);
      if (!isLoggedIn) {
        print('⚠️ [添加菜品页] 未登录，无法加载分类');
        setState(() {
          _loadingCategories = false;
        });
        Fluttertoast.showToast(msg: '请先登录');
        return;
      }
      
      // 调用API获取分类列表
      final categories = await _categoryService.getCategories();
      
      print('✅ [添加菜品页] 加载到 ${categories.length} 个分类');
      
      setState(() {
        _categories = categories;
        _loadingCategories = false;
      });
      
      // 如果没有分类，提示用户
      if (categories.isEmpty) {
        Fluttertoast.showToast(
          msg: '暂无分类，请先创建分类',
          toastLength: Toast.LENGTH_LONG,
        );
      }
    } catch (e) {
      print('❌ [添加菜品页] 加载分类失败: $e');
      
      setState(() {
        _loadingCategories = false;
      });
      
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );
      
      // 如果是401错误，提示重新登录
      if (errorMsg.contains('登录已过期')) {
        await AuthHelper.handle401Error();
      }
    }
  }
  
  @override
  void dispose() {
    _nameController.dispose();
    _priceController.dispose();
    _descriptionController.dispose();
    _tagsController.dispose();
    super.dispose();
  }
  
  void _loadDishData(Map<String, dynamic> dish) {
    _nameController.text = dish['name'] ?? '';
    _priceController.text = dish['price']?.toString() ?? '';
    _descriptionController.text = dish['description'] ?? '';
    _tagsController.text = dish['tags'] ?? '';
    _prefabStatus = dish['prefab_status'] ?? 'no_display';
    
    // TODO: 加载图片
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(_isEditMode ? '编辑菜品' : '添加菜品'),
        elevation: 0,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFFFF6B35), Color(0xFFFF8C61)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          TextButton.icon(
            onPressed: _isLoading ? null : _saveDraft,
            icon: const Icon(Icons.drafts, color: Colors.white, size: 18),
            label: const Text('保存草稿', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: EdgeInsets.all(16.w),
          children: [
            // 菜品图片
            _buildImageSection(),
            
            SizedBox(height: 16.h),
            
            // 基本信息
            _buildBasicInfoSection(),
            
            SizedBox(height: 16.h),
            
            // 预制菜信息
            _buildPrefabSection(),
            
            SizedBox(height: 24.h),
            
            // 提交按钮
            _buildSubmitButton(),
            
            SizedBox(height: 40.h),
          ],
        ),
      ),
    );
  }
  
  Widget _buildImageSection() {
    return Card(
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题栏
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF2196F3), Color(0xFF42A5F5)],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.photo_library_outlined,
                    color: Colors.white,
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '菜品图片',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[800],
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '建议上传3-5张图片，展示菜品不同角度',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 20.h),
            
            SizedBox(
              height: 110.h,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  // 已选择的图片
                  ..._images.map((image) => _buildImageItem(image)),
                  
                  // 添加图片按钮
                  if (_images.length < 5)
                    GestureDetector(
                      onTap: _pickImage,
                      child: Container(
                        width: 110.w,
                        height: 110.h,
                        margin: EdgeInsets.only(right: 12.w),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [
                              Colors.grey[50]!,
                              Colors.grey[100]!,
                            ],
                            begin: Alignment.topLeft,
                            end: Alignment.bottomRight,
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(
                            color: Colors.grey[200]!,
                            width: 2,
                            style: BorderStyle.solid,
                          ),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Container(
                              padding: EdgeInsets.all(12.w),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B35).withOpacity(0.1),
                                shape: BoxShape.circle,
                              ),
                              child: Icon(
                                Icons.add_photo_alternate_outlined,
                                size: 28.sp,
                                color: const Color(0xFFFF6B35),
                              ),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              '添加图片',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildImageItem(File image) {
    return Container(
      width: 110.w,
      height: 110.h,
      margin: EdgeInsets.only(right: 12.w),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.1),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(12),
            child: Image.file(
              image,
              width: 110.w,
              height: 110.h,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: 6,
            right: 6,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _images.remove(image);
                });
              },
              child: Container(
                padding: EdgeInsets.all(6.w),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF6B35), Color(0xFFFF8C61)],
                  ),
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Icon(
                  Icons.close_rounded,
                  size: 16.sp,
                  color: Colors.white,
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
  
  Widget _buildBasicInfoSection() {
    return Card(
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题栏
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF6B35), Color(0xFFFF8C61)],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.restaurant_menu,
                    color: Colors.white,
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Text(
                  '基本信息',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.grey[800],
                  ),
                ),
              ],
            ),
            SizedBox(height: 24.h),
            
            // 菜品名称
            _buildStyledTextField(
              controller: _nameController,
              label: '菜品名称',
              hint: '请输入菜品名称',
              icon: Icons.restaurant,
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入菜品名称';
                }
                return null;
              },
            ),
            
            SizedBox(height: 20.h),
            
            // 菜品价格
            _buildStyledTextField(
              controller: _priceController,
              label: '菜品价格',
              hint: '请输入价格',
              icon: Icons.payments_outlined,
              suffix: '元',
              keyboardType: const TextInputType.numberWithOptions(decimal: true),
              inputFormatters: [
                FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
              ],
              validator: (value) {
                if (value == null || value.isEmpty) {
                  return '请输入菜品价格';
                }
                final price = double.tryParse(value);
                if (price == null || price <= 0) {
                  return '请输入有效的价格';
                }
                return null;
              },
            ),
            
            SizedBox(height: 20.h),
            
            // 菜品分类
            Row(
              children: [
                Expanded(
                  child: _loadingCategories
                      ? Container(
                          height: 56.h,
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: Center(
                            child: SizedBox(
                              width: 20.w,
                              height: 20.h,
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Color(0xFFFF6B35),
                              ),
                            ),
                          ),
                        )
                      : Container(
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            borderRadius: BorderRadius.circular(12),
                            border: Border.all(color: Colors.grey[200]!),
                          ),
                          child: DropdownButtonFormField<String>(
                            value: _selectedCategory,
                            decoration: InputDecoration(
                              labelText: '菜品分类',
                              labelStyle: TextStyle(
                                color: Colors.grey[700],
                                fontSize: 14.sp,
                              ),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.symmetric(
                                horizontal: 16.w,
                                vertical: 12.h,
                              ),
                              prefixIcon: Container(
                                margin: EdgeInsets.only(left: 8.w, right: 8.w),
                                child: const Icon(
                                  Icons.category_outlined,
                                  color: Color(0xFFFF6B35),
                                ),
                              ),
                            ),
                            hint: Text(
                              '请选择分类',
                              style: TextStyle(
                                color: Colors.grey[400],
                                fontSize: 14.sp,
                              ),
                            ),
                            icon: Icon(
                              Icons.keyboard_arrow_down_rounded,
                              color: Colors.grey[400],
                            ),
                            dropdownColor: Colors.white,
                            borderRadius: BorderRadius.circular(12),
                            items: _categories.map((category) {
                              return DropdownMenuItem<String>(
                                value: category['id'].toString(),
                                child: Row(
                                  children: [
                                    Container(
                                      width: 8.w,
                                      height: 8.w,
                                      decoration: const BoxDecoration(
                                        color: Color(0xFFFF6B35),
                                        shape: BoxShape.circle,
                                      ),
                                    ),
                                    SizedBox(width: 12.w),
                                    Text(
                                      category['name'] as String,
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.grey[800],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            }).toList(),
                            onChanged: (value) {
                              setState(() {
                                _selectedCategory = value;
                              });
                            },
                          ),
                        ),
                ),
                SizedBox(width: 12.w),
                // 分类管理按钮
                Container(
                  height: 56.h,
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF6B35), Color(0xFFFF8C61)],
                    ),
                    borderRadius: BorderRadius.circular(12),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF6B35).withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 4),
                      ),
                    ],
                  ),
                  child: Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: _loadingCategories ? null : _navigateToCategoryManagement,
                      borderRadius: BorderRadius.circular(12),
                      child: Padding(
                        padding: EdgeInsets.symmetric(horizontal: 16.w),
                        child: const Icon(
                          Icons.settings_outlined,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ),
              ],
            ),
            
            SizedBox(height: 20.h),
            
            // 菜品描述
            _buildStyledTextField(
              controller: _descriptionController,
              label: '菜品描述',
              hint: '介绍一下这道菜的特色...',
              icon: Icons.description_outlined,
              maxLines: 4,
              maxLength: 200,
            ),
            
            SizedBox(height: 20.h),
            
            // 菜品标签
            _buildStyledTextField(
              controller: _tagsController,
              label: '菜品标签',
              hint: '例如：招牌,辣,人气（用逗号分隔）',
              icon: Icons.local_offer_outlined,
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildStyledTextField({
    required TextEditingController controller,
    required String label,
    required String hint,
    required IconData icon,
    String? suffix,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    String? Function(String?)? validator,
    int maxLines = 1,
    int? maxLength,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey[50],
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.grey[200]!),
      ),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        inputFormatters: inputFormatters,
        validator: validator,
        maxLines: maxLines,
        maxLength: maxLength,
        decoration: InputDecoration(
          labelText: label,
          hintText: hint,
          labelStyle: TextStyle(
            color: Colors.grey[700],
            fontSize: 14.sp,
          ),
          hintStyle: TextStyle(
            color: Colors.grey[400],
            fontSize: 14.sp,
          ),
          border: InputBorder.none,
          contentPadding: EdgeInsets.symmetric(
            horizontal: 16.w,
            vertical: 12.h,
          ),
          prefixIcon: Container(
            margin: EdgeInsets.only(left: 8.w, right: 8.w),
            child: Icon(
              icon,
              color: const Color(0xFFFF6B35),
              size: 22.sp,
            ),
          ),
          suffixText: suffix,
          suffixStyle: TextStyle(
            color: Colors.grey[600],
            fontSize: 14.sp,
          ),
          alignLabelWithHint: maxLines > 1,
          counterStyle: TextStyle(
            color: Colors.grey[400],
            fontSize: 12.sp,
          ),
        ),
        style: TextStyle(
          fontSize: 14.sp,
          color: Colors.grey[800],
        ),
      ),
    );
  }
  
  Widget _buildPrefabSection() {
    return Card(
      elevation: 2,
      shadowColor: Colors.black.withOpacity(0.1),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
      ),
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题栏
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF4CAF50), Color(0xFF66BB6A)],
                    ),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.eco_outlined,
                    color: Colors.white,
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '预制菜标识',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.grey[800],
                      ),
                    ),
                    SizedBox(height: 2.h),
                    Text(
                      '根据平台规范，需要如实标注菜品状态',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: Colors.grey[500],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            SizedBox(height: 20.h),
            
            // 预制菜状态选择
            Container(
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.grey[200]!),
              ),
              child: Column(
                children: [
                  _buildPrefabOption(
                    title: '不展示',
                    subtitle: '不标注预制菜信息',
                    value: 'no_display',
                    icon: Icons.visibility_off_outlined,
                    isFirst: true,
                  ),
                  Divider(height: 1, color: Colors.grey[200]),
                  _buildPrefabOption(
                    title: '非预制菜',
                    subtitle: '全部现场制作',
                    value: 'non_prefab',
                    icon: Icons.restaurant_outlined,
                    isLast: true,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildPrefabOption({
    required String title,
    required String subtitle,
    required String value,
    required IconData icon,
    bool isFirst = false,
    bool isLast = false,
  }) {
    final isSelected = _prefabStatus == value;
    
    return InkWell(
      onTap: () {
        setState(() {
          _prefabStatus = value;
        });
      },
      borderRadius: BorderRadius.vertical(
        top: isFirst ? const Radius.circular(12) : Radius.zero,
        bottom: isLast ? const Radius.circular(12) : Radius.zero,
      ),
      child: Container(
        padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFF6B35).withOpacity(0.05) : null,
          borderRadius: BorderRadius.vertical(
            top: isFirst ? const Radius.circular(12) : Radius.zero,
            bottom: isLast ? const Radius.circular(12) : Radius.zero,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: EdgeInsets.all(8.w),
              decoration: BoxDecoration(
                color: isSelected 
                    ? const Color(0xFFFF6B35).withOpacity(0.1)
                    : Colors.grey[100],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Icon(
                icon,
                color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[400],
                size: 20.sp,
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[800],
                    ),
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
            Radio<String>(
              value: value,                                                                   
              groupValue: _prefabStatus,
              onChanged: (val) {    
                setState(() {
                  _prefabStatus = val!;
                });
              },
              activeColor: const Color(0xFFFF6B35),
            ),
          ],
        ),
      ),
    );
  }
  
  Widget _buildSubmitButton() {
    return Container(
      width: double.infinity,
      height: 56.h,
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFFFF6B35), Color(0xFFFF8C61)],
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6B35).withOpacity(0.4),
            blurRadius: 12,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: _isLoading ? null : _submitForReview,
          borderRadius: BorderRadius.circular(16),
          child: Center(
            child: _isLoading
                ? const SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2.5,
                    ),
                  )
                : Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(
                        Icons.check_circle_outline,
                        color: Colors.white,
                        size: 24,
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '提交审核',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                          letterSpacing: 1,
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
  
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
          _images.add(File(image.path));
        });
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '选择图片失败');
    }
  }
  
  Future<void> _saveDraft() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      print('💾 [添加菜品页] 保存草稿...');
      
      // TODO: 上传图片并获取URL（暂时使用空列表）
      final imageUrls = <String>[];
      
      // 创建菜品草稿
      await _dishService.createDish(
        name: _nameController.text.trim(),
        price: double.parse(_priceController.text.trim()),
        categoryId: _selectedCategory,
        description: _descriptionController.text.trim(),
        tags: _tagsController.text.trim(),
        carouselImages: imageUrls,
        prefabStatus: _prefabStatus,
        isDraft: true, // 保存为草稿
      );
      
      Fluttertoast.showToast(
        msg: '✅ 草稿保存成功',
        toastLength: Toast.LENGTH_SHORT,
      );
      
      // 返回上一页
      Get.back(result: true);
    } catch (e) {
      print('❌ [添加菜品页] 保存草稿失败: $e');
      
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );
      
      // 如果是401错误，提示重新登录
      if (errorMsg.contains('登录已过期')) {
        await AuthHelper.handle401Error();
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  // 提交菜品审核
  Future<void> _submitForReview() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    
    if (_images.isEmpty) {
      Fluttertoast.showToast(
        msg: '⚠️ 请至少上传一张菜品图片',
        toastLength: Toast.LENGTH_SHORT,
      );
      return;
    }
    
    if (_selectedCategory == null || _selectedCategory!.isEmpty) {
      Fluttertoast.showToast(
        msg: '⚠️ 请选择菜品分类',
        toastLength: Toast.LENGTH_SHORT,
      );
      return;
    }
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      print('📤 [添加菜品页] 提交菜品审核...');
      
      // TODO: 上传图片并获取URL（暂时使用空列表）
      final imageUrls = <String>[];
      
      // 创建菜品并直接提交审核（isDraft=false）
      final result = await _dishService.createDish(
        name: _nameController.text.trim(),
        price: double.parse(_priceController.text.trim()),
        categoryId: _selectedCategory,
        description: _descriptionController.text.trim(),
        tags: _tagsController.text.trim(),
        carouselImages: imageUrls,
        prefabStatus: _prefabStatus,
        isDraft: false, // 直接提交审核
      );
      
      print('✅ [添加菜品页] 菜品创建并提交审核成功，ID: ${result['id']}');
      
      Fluttertoast.showToast(
        msg: '✅ 提交成功，等待平台审核',
        toastLength: Toast.LENGTH_LONG,
      );
      
      // 返回上一页并刷新列表
      Get.back(result: true);
    } catch (e) {
      print('❌ [添加菜品页] 提交审核失败: $e');
      
      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );
      
      // 如果是401错误，提示重新登录
      if (errorMsg.contains('登录已过期')) {
        await AuthHelper.handle401Error();
      }
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  Future<void> _navigateToCategoryManagement() async {
    // 跳转到分类管理页面
    final result = await Get.to(() => const CategoryManagementPage());
    
    // 从分类管理页面返回后，重新加载分类列表
    if (result != null || mounted) {
      await _loadCategories();
    }
  }
}

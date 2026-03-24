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
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final TextEditingController _tagsController = TextEditingController();

  // 图片列表
  final List<File> _images = [];
  final List<String> _imageUrls = [];

  // 预制菜状态
  String _prefabStatus = 'no_display';

  // 克数条目（多条）
  List<Map<String, dynamic>> _weightItems = [];

  // 分类
  String? _selectedCategory;
  List<Map<String, dynamic>> _categories = [];

  // 是否编辑模式
  bool _isEditMode = false;
  int? _dishId; // 编辑模式下的菜品ID
  Map<String, dynamic>? _rejectionInfo; // 驳回信息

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
    _weightController.dispose();
    _descriptionController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  void _loadDishData(Map<String, dynamic> dish) {
    _dishId = dish['id'];
    _nameController.text = dish['name'] ?? '';
    _priceController.text = dish['price']?.toString() ?? '';
    _descriptionController.text = dish['description'] ?? '';

    // 处理tags，可能是List或String
    final tags = dish['tags'];
    if (tags is List) {
      _tagsController.text = tags.join(',');
    } else {
      _tagsController.text = tags?.toString() ?? '';
    }

    _weightController.text = dish['weight_grams']?.toString() ?? '';
    final rawItems = dish['weight_items'];
    if (rawItems is List) {
      _weightItems =
          rawItems.map((e) => Map<String, dynamic>.from(e as Map)).toList();
    }
    _prefabStatus = dish['prefab_status'] ?? 'no_display';
    _selectedCategory = dish['category_id']?.toString();

    // 加载驳回信息
    if (dish['rejection_info'] != null) {
      _rejectionInfo = dish['rejection_info'];
    }

    // 加载已有图片URL
    final carouselImages = dish['carousel_images'];
    if (carouselImages is List) {
      _imageUrls.addAll(carouselImages.map((e) => e.toString()));
    }

    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(_isEditMode ? '编辑菜品' : '添加菜品'),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveDraft,
            child: Text(
              '保存草稿',
              style: TextStyle(
                color: Colors.grey[600],
                fontSize: 14.sp,
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: Column(
          children: [
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  // 驳回原因警告框（仅编辑模式且有驳回信息时显示）
                  if (_isEditMode && _rejectionInfo != null)
                    Container(
                      margin: EdgeInsets.all(16.w),
                      padding: EdgeInsets.all(12.w),
                      decoration: BoxDecoration(
                        color: Colors.red[50],
                        border: Border.all(color: Colors.red[200]!),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              Icon(
                                Icons.warning_rounded,
                                color: Colors.red[700],
                                size: 20.sp,
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                '审核不通过',
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.red[700],
                                ),
                              ),
                            ],
                          ),
                          SizedBox(height: 8.h),
                          Text(
                            _rejectionInfo!['reason'] ?? '请修改后重新提交审核',
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: Colors.red[900],
                              height: 1.5,
                            ),
                          ),
                        ],
                      ),
                    ),

                  // 菜品名称
                  _buildInputRow(
                    label: '菜品名称',
                    required: true,
                    child: TextField(
                      controller: _nameController,
                      decoration: InputDecoration(
                        hintText: '规范命名有利于搜索曝光、顾客选购',
                        hintStyle:
                            TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                    ),
                  ),

                  // 菜品分类
                  _buildInputRow(
                    label: '菜品分类',
                    required: true,
                    child: GestureDetector(
                      onTap: _showCategoryPicker,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _getSelectedCategoryName(),
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: _selectedCategory == null
                                    ? Colors.grey[400]
                                    : Colors.black87,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right,
                              color: Colors.grey[400], size: 20.sp),
                        ],
                      ),
                    ),
                  ),

                  // 菜品图片
                  _buildImageSection(),

                  // 菜品描述
                  _buildInputRow(
                    label: '菜品描述',
                    required: false,
                    child: TextField(
                      controller: _descriptionController,
                      decoration: InputDecoration(
                        hintText: '15字以内突出商品特点',
                        hintStyle:
                            TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                      maxLength: 50,
                      maxLines: 1,
                      buildCounter: (context,
                              {required currentLength,
                              required isFocused,
                              maxLength}) =>
                          null,
                    ),
                  ),

                  Divider(height: 8.h, thickness: 8.h, color: Colors.grey[100]),

                  // 菜品价格
                  _buildInputRow(
                    label: '价格',
                    required: true,
                    child: Row(
                      children: [
                        Text(
                          '¥ ',
                          style: TextStyle(
                              fontSize: 14.sp, color: const Color(0xFFFF6B35)),
                        ),
                        Expanded(
                          child: TextField(
                            controller: _priceController,
                            keyboardType: const TextInputType.numberWithOptions(
                                decimal: true),
                            inputFormatters: [
                              FilteringTextInputFormatter.allow(
                                  RegExp(r'^\d+\.?\d{0,2}')),
                            ],
                            decoration: InputDecoration(
                              hintText: '请输入',
                              hintStyle: TextStyle(
                                  fontSize: 14.sp, color: Colors.grey[400]),
                              border: InputBorder.none,
                              contentPadding: EdgeInsets.zero,
                            ),
                            style: TextStyle(
                                fontSize: 14.sp,
                                color: const Color(0xFFFF6B35)),
                          ),
                        ),
                      ],
                    ),
                  ),

                  // 克数明细
                  _buildInputRow(
                    label: '克数明细',
                    required: false,
                    child: _buildWeightItemsEditor(),
                  ),

                  // 菜品标签
                  _buildInputRow(
                    label: '标签',
                    required: false,
                    child: TextField(
                      controller: _tagsController,
                      decoration: InputDecoration(
                        hintText: '例如：招牌、辣、人气（逗号分隔）',
                        hintStyle:
                            TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
                        border: InputBorder.none,
                        contentPadding: EdgeInsets.zero,
                      ),
                      style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                    ),
                  ),

                  Divider(height: 8.h, thickness: 8.h, color: Colors.grey[100]),

                  // 预制菜标识
                  _buildInputRow(
                    label: '预制菜标识',
                    required: false,
                    child: GestureDetector(
                      onTap: _showPrefabPicker,
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              _getPrefabStatusName(),
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          Icon(Icons.chevron_right,
                              color: Colors.grey[400], size: 20.sp),
                        ],
                      ),
                    ),
                  ),

                  SizedBox(height: 100.h),
                ],
              ),
            ),

            // 底部按钮
            Container(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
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
                child: _buildSubmitButton(),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInputRow({
    required String label,
    required bool required,
    required Widget child,
  }) {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        border:
            Border(bottom: BorderSide(color: Colors.grey[200]!, width: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          SizedBox(
            width: 80.w,
            child: Row(
              children: [
                if (required)
                  Text(
                    '*',
                    style: TextStyle(
                        color: const Color(0xFFFF6B35), fontSize: 14.sp),
                  ),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          Expanded(child: child),
        ],
      ),
    );
  }

  String _getSelectedCategoryName() {
    if (_selectedCategory == null) return '请选择';
    final category = _categories.firstWhere(
      (c) => c['id'].toString() == _selectedCategory,
      orElse: () => {'name': '请选择'},
    );
    return category['name'] as String;
  }

  String _getPrefabStatusName() {
    switch (_prefabStatus) {
      case 'no_display':
        return '不展示';
      case 'non_prefab':
        return '非预制菜';
      default:
        return '不展示';
    }
  }

  static const _weightPresets = [
    {'emoji': '🥩', 'label': '肉类', 'unit': 'g'},
    {'emoji': '🦐', 'label': '海鲜', 'unit': 'g'},
    {'emoji': '🥦', 'label': '蔬菜', 'unit': 'g'},
    {'emoji': '🍚', 'label': '主食', 'unit': 'g'},
    {'emoji': '🍤', 'label': '小吃/配菜', 'unit': 'g'},
    {'emoji': '🥤', 'label': '饮品', 'unit': 'ml'},
  ];

  void _addWeightItem({String label = '', String unit = 'g'}) {
    setState(() {
      _weightItems.add({'label': label, 'value': '', 'unit': unit});
    });
  }

  Widget _buildWeightItemsEditor() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 快捷预设按钮
        Wrap(
          spacing: 6.w,
          runSpacing: 6.h,
          children: _weightPresets.map((p) {
            return GestureDetector(
              onTap: () => _addWeightItem(
                label: p['label'] as String,
                unit: p['unit'] as String,
              ),
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 9.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.grey[100],
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Text(
                  '+ ${p['emoji']} ${p['label']}',
                  style: TextStyle(fontSize: 12.sp, color: Colors.black54),
                ),
              ),
            );
          }).toList(),
        ),
        if (_weightItems.isNotEmpty) ...[
          SizedBox(height: 10.h),
          ..._weightItems.asMap().entries.map((entry) {
            final i = entry.key;
            final item = entry.value;
            final labelCtrl =
                TextEditingController(text: item['label']?.toString() ?? '');
            final valueCtrl =
                TextEditingController(text: item['value']?.toString() ?? '');
            labelCtrl
                .addListener(() => _weightItems[i]['label'] = labelCtrl.text);
            valueCtrl
                .addListener(() => _weightItems[i]['value'] = valueCtrl.text);
            return Padding(
              padding: EdgeInsets.only(bottom: 6.h),
              child: Row(
                children: [
                  // 标签输入
                  Expanded(
                    flex: 4,
                    child: TextField(
                      controller: labelCtrl,
                      decoration: InputDecoration(
                        hintText: '食材名称',
                        hintStyle:
                            TextStyle(fontSize: 12.sp, color: Colors.grey[400]),
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 8.w, vertical: 6.h),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                      ),
                      style: TextStyle(fontSize: 13.sp),
                    ),
                  ),
                  SizedBox(width: 6.w),
                  // 数值输入
                  Expanded(
                    flex: 3,
                    child: TextField(
                      controller: valueCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                      decoration: InputDecoration(
                        hintText: '数量',
                        hintStyle:
                            TextStyle(fontSize: 12.sp, color: Colors.grey[400]),
                        contentPadding: EdgeInsets.symmetric(
                            horizontal: 8.w, vertical: 6.h),
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                        enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                          borderSide: BorderSide(color: Colors.grey[300]!),
                        ),
                      ),
                      style: TextStyle(fontSize: 13.sp),
                    ),
                  ),
                  SizedBox(width: 4.w),
                  // 单位选择
                  GestureDetector(
                    onTap: () => setState(() {
                      _weightItems[i]['unit'] =
                          item['unit'] == 'g' ? 'ml' : 'g';
                    }),
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 8.w, vertical: 7.h),
                      decoration: BoxDecoration(
                        color: Colors.grey[100],
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.grey[300]!),
                      ),
                      child: Text(
                        item['unit']?.toString() ?? 'g',
                        style:
                            TextStyle(fontSize: 13.sp, color: Colors.black87),
                      ),
                    ),
                  ),
                  SizedBox(width: 4.w),
                  // 删除按钮
                  GestureDetector(
                    onTap: () => setState(() => _weightItems.removeAt(i)),
                    child: Icon(Icons.remove_circle_outline,
                        size: 20.sp, color: Colors.red[300]),
                  ),
                ],
              ),
            );
          }),
        ],
        SizedBox(height: 6.h),
        // 手动添加自定义条目
        GestureDetector(
          onTap: () => _addWeightItem(),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.add_circle_outline,
                  size: 16.sp, color: const Color(0xFFFF6B35)),
              SizedBox(width: 4.w),
              Text('添加自定义',
                  style: TextStyle(
                      fontSize: 12.sp, color: const Color(0xFFFF6B35))),
            ],
          ),
        ),
      ],
    );
  }

  void _showPrefabPicker() {
    final prefabOptions = [
      {'value': 'no_display', 'title': '不展示', 'subtitle': '不标注预制菜信息'},
      {'value': 'non_prefab', 'title': '非预制菜', 'subtitle': '全部现场制作'},
    ];

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 标题栏
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(width: 32),
                    Text(
                      '预制菜标识',
                      style: TextStyle(
                          fontSize: 16.sp, fontWeight: FontWeight.w600),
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

              // 选项列表
              ...prefabOptions.map((option) {
                final isSelected = _prefabStatus == option['value'];
                return InkWell(
                  onTap: () {
                    setState(() {
                      _prefabStatus = option['value'] as String;
                    });
                    Navigator.pop(context);
                  },
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
                    decoration: BoxDecoration(
                      color: isSelected
                          ? const Color(0xFFFF6B35).withOpacity(0.05)
                          : null,
                      border: Border(
                          bottom:
                              BorderSide(color: Colors.grey[100]!, width: 0.5)),
                    ),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                option['title'] as String,
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  color: isSelected
                                      ? const Color(0xFFFF6B35)
                                      : Colors.black87,
                                  fontWeight: isSelected
                                      ? FontWeight.w500
                                      : FontWeight.normal,
                                ),
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                option['subtitle'] as String,
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (isSelected)
                          Icon(Icons.check,
                              color: const Color(0xFFFF6B35), size: 20.sp),
                      ],
                    ),
                  ),
                );
              }).toList(),

              SizedBox(height: MediaQuery.of(context).padding.bottom + 16.h),
            ],
          ),
        );
      },
    );
  }

  void _showCategoryPicker() {
    if (_loadingCategories) {
      Fluttertoast.showToast(msg: '分类加载中...');
      return;
    }

    if (_categories.isEmpty) {
      Fluttertoast.showToast(msg: '暂无分类，请先创建分类');
      return;
    }

    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) {
        return Container(
          constraints: BoxConstraints(
              maxHeight: MediaQuery.of(context).size.height * 0.6),
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 标题栏
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    const SizedBox(width: 32),
                    Text(
                      '选择分类',
                      style: TextStyle(
                          fontSize: 16.sp, fontWeight: FontWeight.w600),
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

              // 分类列表
              Flexible(
                child: ListView.builder(
                  shrinkWrap: true,
                  padding: EdgeInsets.zero,
                  itemCount: _categories.length,
                  itemBuilder: (context, index) {
                    final category = _categories[index];
                    final isSelected =
                        _selectedCategory == category['id'].toString();

                    return InkWell(
                      onTap: () {
                        setState(() {
                          _selectedCategory = category['id'].toString();
                        });
                        Navigator.pop(context);
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 16.w, vertical: 14.h),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFFFF6B35).withOpacity(0.05)
                              : null,
                          border: Border(
                              bottom: BorderSide(
                                  color: Colors.grey[100]!, width: 0.5)),
                        ),
                        child: Row(
                          children: [
                            Expanded(
                              child: Text(
                                category['name'] as String,
                                style: TextStyle(
                                  fontSize: 15.sp,
                                  color: isSelected
                                      ? const Color(0xFFFF6B35)
                                      : Colors.black87,
                                  fontWeight: isSelected
                                      ? FontWeight.w500
                                      : FontWeight.normal,
                                ),
                              ),
                            ),
                            if (isSelected)
                              Icon(Icons.check,
                                  color: const Color(0xFFFF6B35), size: 20.sp),
                          ],
                        ),
                      ),
                    );
                  },
                ),
              ),

              // 管理分类按钮
              Padding(
                padding: EdgeInsets.all(16.w),
                child: GestureDetector(
                  onTap: () {
                    Navigator.pop(context);
                    _navigateToCategoryManagement();
                  },
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.settings_outlined,
                          size: 18.sp, color: const Color(0xFFFF6B35)),
                      SizedBox(width: 6.w),
                      Text(
                        '管理分类',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              SizedBox(height: MediaQuery.of(context).padding.bottom),
            ],
          ),
        );
      },
    );
  }

  Widget _buildImageSection() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
      decoration: BoxDecoration(
        border:
            Border(bottom: BorderSide(color: Colors.grey[200]!, width: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题
          Row(
            children: [
              Text(
                '*',
                style:
                    TextStyle(color: const Color(0xFFFF6B35), fontSize: 14.sp),
              ),
              Text(
                '菜品图片',
                style: TextStyle(fontSize: 14.sp, color: Colors.black87),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // 图片列表
          SizedBox(
            height: 80.h,
            child: ListView(
              scrollDirection: Axis.horizontal,
              children: [
                // 已选择的图片
                ..._images.map((image) => _buildImageItem(image)),

                // 添加图片按钮（放在最后，5张时隐藏）
                if (_images.length < 5)
                  GestureDetector(
                    onTap: _pickImage,
                    child: Container(
                      width: 80.w,
                      height: 80.h,
                      decoration: BoxDecoration(
                        color: Colors.grey[50],
                        borderRadius: BorderRadius.circular(6),
                        border: Border.all(color: Colors.grey[300]!, width: 1),
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.add, size: 24.sp, color: Colors.grey[400]),
                          SizedBox(height: 4.h),
                          Text(
                            '上传图片',
                            style: TextStyle(
                                fontSize: 10.sp, color: Colors.grey[500]),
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
    );
  }

  Widget _buildImageItem(File image) {
    return Container(
      width: 80.w,
      height: 80.h,
      margin: EdgeInsets.only(right: 10.w),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(6),
            child: Image.file(
              image,
              width: 80.w,
              height: 80.h,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: 2,
            right: 2,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _images.remove(image);
                });
              },
              child: Container(
                padding: EdgeInsets.all(3.w),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.5),
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close,
                  size: 12.sp,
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
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Padding(
        padding: EdgeInsets.all(16.w),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // 标题栏
            Row(
              children: [
                Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Icon(
                    Icons.restaurant_menu,
                    color: const Color(0xFFFF6B35),
                    size: 20.sp,
                  ),
                ),
                SizedBox(width: 12.w),
                Text(
                  '基本信息',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
            SizedBox(height: 20.h),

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
              keyboardType:
                  const TextInputType.numberWithOptions(decimal: true),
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
                      onTap: _loadingCategories
                          ? null
                          : _navigateToCategoryManagement,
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

  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _submitForReview,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFFD700),
          foregroundColor: Colors.black87,
          disabledBackgroundColor: Colors.grey[300],
          padding: EdgeInsets.symmetric(vertical: 14.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          elevation: 0,
        ),
        child: _isLoading
            ? SizedBox(
                width: 20.w,
                height: 20.w,
                child: const CircularProgressIndicator(
                  strokeWidth: 2,
                  color: Colors.black54,
                ),
              )
            : Text(
                _isEditMode ? '保存修改' : '确定创建',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.w600,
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
      print('💾 [菜品页] 保存草稿...');

      // TODO: 上传图片并获取URL（暂时使用已有图片URL）
      final imageUrls = List<String>.from(_imageUrls);

      if (_isEditMode && _dishId != null) {
        // 编辑模式：更新菜品
        await _dishService.updateDish(
          dishId: _dishId!,
          name: _nameController.text.trim(),
          price: double.parse(_priceController.text.trim()),
          categoryId: _selectedCategory,
          description: _descriptionController.text.trim(),
          tags: _tagsController.text.trim(),
          carouselImages: imageUrls,
          prefabStatus: _prefabStatus,
          weightItems: _weightItems.isEmpty ? null : _weightItems,
        );
        Fluttertoast.showToast(
          msg: '✅ 菜品保存成功',
          toastLength: Toast.LENGTH_SHORT,
        );
      } else {
        // 新增模式：创建菜品草稿
        await _dishService.createDish(
          name: _nameController.text.trim(),
          price: double.parse(_priceController.text.trim()),
          categoryId: _selectedCategory,
          description: _descriptionController.text.trim(),
          tags: _tagsController.text.trim(),
          carouselImages: imageUrls,
          prefabStatus: _prefabStatus,
          weightItems: _weightItems.isEmpty ? null : _weightItems,
          isDraft: true,
        );
        Fluttertoast.showToast(
          msg: '✅ 草稿保存成功',
          toastLength: Toast.LENGTH_SHORT,
        );
      }

      // 返回上一页
      Get.back(result: true);
    } catch (e) {
      print('❌ [菜品页] 保存失败: $e');

      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );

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

    // 检查图片（新上传的或已有的）
    if (_images.isEmpty && _imageUrls.isEmpty) {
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
      print('📤 [菜品页] 提交菜品...');

      // TODO: 上传图片并获取URL（暂时使用已有图片URL）
      final imageUrls = List<String>.from(_imageUrls);

      if (_isEditMode && _dishId != null) {
        // 编辑模式：更新菜品
        await _dishService.updateDish(
          dishId: _dishId!,
          name: _nameController.text.trim(),
          price: double.parse(_priceController.text.trim()),
          categoryId: _selectedCategory,
          description: _descriptionController.text.trim(),
          tags: _tagsController.text.trim(),
          carouselImages: imageUrls,
          prefabStatus: _prefabStatus,
          weightItems: _weightItems.isEmpty ? null : _weightItems,
        );
        print('✅ [菜品页] 菜品更新成功，ID: $_dishId');
        Fluttertoast.showToast(
          msg: '✅ 保存成功',
          toastLength: Toast.LENGTH_LONG,
        );
      } else {
        // 新增模式：创建菜品并直接提交审核
        final result = await _dishService.createDish(
          name: _nameController.text.trim(),
          price: double.parse(_priceController.text.trim()),
          categoryId: _selectedCategory,
          description: _descriptionController.text.trim(),
          tags: _tagsController.text.trim(),
          carouselImages: imageUrls,
          prefabStatus: _prefabStatus,
          weightItems: _weightItems.isEmpty ? null : _weightItems,
          isDraft: false,
        );
        print('✅ [菜品页] 菜品创建并提交审核成功，ID: ${result['id']}');
        Fluttertoast.showToast(
          msg: '✅ 提交成功，等待平台审核',
          toastLength: Toast.LENGTH_LONG,
        );
      }

      // 返回上一页并刷新列表
      Get.back(result: true);
    } catch (e) {
      print('❌ [菜品页] 提交失败: $e');

      final errorMsg = e.toString().replaceAll('Exception: ', '');
      Fluttertoast.showToast(
        msg: '❌ $errorMsg',
        toastLength: Toast.LENGTH_LONG,
      );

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

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:io';
import 'package:image_picker/image_picker.dart';

class DishAddPage extends StatefulWidget {
  const DishAddPage({super.key});

  @override
  State<DishAddPage> createState() => _DishAddPageState();
}

class _DishAddPageState extends State<DishAddPage> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  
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
  double? _prefabRatio;
  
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
      // TODO: 调用API获取分类
      // final response = await DishService().getCategories();
      // setState(() {
      //   _categories = response['data'];
      //   _loadingCategories = false;
      // });
      
      // 模拟数据（暂时）
      await Future.delayed(const Duration(milliseconds: 500));
      setState(() {
        _categories = [
          {'id': 1, 'name': '热菜', 'icon': 'hot_dish'},
          {'id': 2, 'name': '凉菜', 'icon': 'cold_dish'},
          {'id': 3, 'name': '汤羹', 'icon': 'soup'},
          {'id': 4, 'name': '主食', 'icon': 'staple'},
          {'id': 5, 'name': '甜点', 'icon': 'dessert'},
          {'id': 6, 'name': '饮品', 'icon': 'drink'},
        ];
        _loadingCategories = false;
      });
    } catch (e) {
      setState(() {
        _loadingCategories = false;
      });
      Fluttertoast.showToast(msg: '加载分类失败');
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
    _prefabRatio = dish['mixed_prefab_ratio']?.toDouble();
    
    // TODO: 加载图片
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(_isEditMode ? '编辑菜品' : '添加菜品'),
        actions: [
          TextButton(
            onPressed: _isLoading ? null : _saveDraft,
            child: const Text('保存草稿', style: TextStyle(color: Colors.white)),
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
            
            SizedBox(height: 24.h),
            
            // 基本信息
            _buildBasicInfoSection(),
            
            SizedBox(height: 24.h),
            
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '菜品图片',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          '建议上传3-5张图片，展示菜品不同角度',
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey[600],
          ),
        ),
        SizedBox(height: 12.h),
        SizedBox(
          height: 100.h,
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
                    width: 100.w,
                    height: 100.w,
                    margin: EdgeInsets.only(right: 12.w),
                    decoration: BoxDecoration(
                      color: Colors.grey[200],
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(
                        color: Colors.grey[300]!,
                        style: BorderStyle.solid,
                        width: 1,
                      ),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(Icons.add_photo_alternate, size: 32.sp, color: Colors.grey),
                        SizedBox(height: 4.h),
                        Text(
                          '添加图片',
                          style: TextStyle(fontSize: 12.sp, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        ),
      ],
    );
  }
  
  Widget _buildImageItem(File image) {
    return Container(
      width: 100.w,
      height: 100.w,
      margin: EdgeInsets.only(right: 12.w),
      child: Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8),
            child: Image.file(
              image,
              width: 100.w,
              height: 100.w,
              fit: BoxFit.cover,
            ),
          ),
          Positioned(
            top: 4,
            right: 4,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _images.remove(image);
                });
              },
              child: Container(
                padding: EdgeInsets.all(4.w),
                decoration: const BoxDecoration(
                  color: Colors.black54,
                  shape: BoxShape.circle,
                ),
                child: Icon(
                  Icons.close,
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
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '基本信息',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 16.h),
        
        // 菜品名称
        TextFormField(
          controller: _nameController,
          decoration: InputDecoration(
            labelText: '菜品名称',
            hintText: '请输入菜品名称',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            prefixIcon: const Icon(Icons.restaurant_menu),
          ),
          validator: (value) {
            if (value == null || value.isEmpty) {
              return '请输入菜品名称';
            }
            return null;
          },
        ),
        
        SizedBox(height: 16.h),
        
        // 菜品价格
        TextFormField(
          controller: _priceController,
          decoration: InputDecoration(
            labelText: '菜品价格',
            hintText: '请输入价格',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            prefixIcon: const Icon(Icons.attach_money),
            suffixText: '元',
          ),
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
        
        SizedBox(height: 16.h),
        
        // 菜品分类
        Row(
          children: [
            Expanded(
              child: _loadingCategories
                  ? Container(
                      height: 60.h,
                      decoration: BoxDecoration(
                        border: Border.all(color: Colors.grey[300]!),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: const Center(
                        child: CircularProgressIndicator(),
                      ),
                    )
                  : DropdownButtonFormField<String>(
                      value: _selectedCategory,
                      decoration: InputDecoration(
                        labelText: '菜品分类',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                        prefixIcon: const Icon(Icons.category),
                      ),
                      hint: const Text('请选择分类'),
                      items: _categories.map((category) {
                        return DropdownMenuItem<String>(
                          value: category['id'].toString(),
                          child: Text(category['name'] as String),
                        );
                      }).toList(),
                      onChanged: (value) {
                        setState(() {
                          _selectedCategory = value;
                        });
                      },
                    ),
            ),
            SizedBox(width: 12.w),
            // 新建分类按钮
            SizedBox(
              height: 60.h,
              child: OutlinedButton(
                onPressed: _loadingCategories ? null : _showAddCategoryDialog,
                style: OutlinedButton.styleFrom(
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  side: const BorderSide(color: Color(0xFFFF6B35)),
                ),
                child: const Icon(
                  Icons.add,
                  color: Color(0xFFFF6B35),
                ),
              ),
            ),
          ],
        ),
        
        SizedBox(height: 16.h),
        
        // 菜品描述
        TextFormField(
          controller: _descriptionController,
          decoration: InputDecoration(
            labelText: '菜品描述',
            hintText: '介绍一下这道菜的特色...',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            alignLabelWithHint: true,
          ),
          maxLines: 4,
          maxLength: 200,
        ),
        
        SizedBox(height: 16.h),
        
        // 菜品标签
        TextFormField(
          controller: _tagsController,
          decoration: InputDecoration(
            labelText: '菜品标签',
            hintText: '例如：招牌,辣,人气（用逗号分隔）',
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
            ),
            prefixIcon: const Icon(Icons.local_offer),
          ),
        ),
      ],
    );
  }
  
  Widget _buildPrefabSection() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '预制菜标识',
          style: TextStyle(
            fontSize: 16.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          '根据平台规范，需要如实标注菜品的预制菜状态',
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey[600],
          ),
        ),
        SizedBox(height: 16.h),
        
        // 预制菜状态选择
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey[300]!),
            borderRadius: BorderRadius.circular(8),
          ),
          child: Column(
            children: [
              RadioListTile<String>(
                title: const Text('非预制菜'),
                subtitle: const Text('全部现场制作'),
                value: 'non_prefab',
                groupValue: _prefabStatus,
                onChanged: (value) {
                  setState(() {
                    _prefabStatus = value!;
                    _prefabRatio = null;
                  });
                },
              ),
              const Divider(height: 1),
              RadioListTile<String>(
                title: const Text('预制菜'),
                subtitle: const Text('使用预制食材'),
                value: 'prefab',
                groupValue: _prefabStatus,
                onChanged: (value) {
                  setState(() {
                    _prefabStatus = value!;
                    _prefabRatio = null;
                  });
                },
              ),
              const Divider(height: 1),
              RadioListTile<String>(
                title: const Text('混合预制菜'),
                subtitle: const Text('部分食材为预制'),
                value: 'mixed',
                groupValue: _prefabStatus,
                onChanged: (value) {
                  setState(() {
                    _prefabStatus = value!;
                  });
                },
              ),
              
              // 混合预制菜比例输入
              if (_prefabStatus == 'mixed') ...[
                const Divider(height: 1),
                Padding(
                  padding: EdgeInsets.all(16.w),
                  child: TextFormField(
                    decoration: InputDecoration(
                      labelText: '预制食材占比',
                      hintText: '请输入0-100的数值',
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                      suffixText: '%',
                    ),
                    keyboardType: const TextInputType.numberWithOptions(decimal: true),
                    inputFormatters: [
                      FilteringTextInputFormatter.allow(RegExp(r'^\d+\.?\d{0,2}')),
                    ],
                    onChanged: (value) {
                      final ratio = double.tryParse(value);
                      if (ratio != null && ratio >= 0 && ratio <= 100) {
                        _prefabRatio = ratio;
                      }
                    },
                    validator: (value) {
                      if (_prefabStatus == 'mixed') {
                        if (value == null || value.isEmpty) {
                          return '请输入预制食材占比';
                        }
                        final ratio = double.tryParse(value);
                        if (ratio == null || ratio < 0 || ratio > 100) {
                          return '请输入0-100之间的数值';
                        }
                      }
                      return null;
                    },
                  ),
                ),
              ],
              
              const Divider(height: 1),
              RadioListTile<String>(
                title: const Text('不展示'),
                subtitle: const Text('不标注预制菜信息'),
                value: 'no_display',
                groupValue: _prefabStatus,
                onChanged: (value) {
                  setState(() {
                    _prefabStatus = value!;
                    _prefabRatio = null;
                  });
                },
              ),
            ],
          ),
        ),
      ],
    );
  }
  
  Widget _buildSubmitButton() {
    return SizedBox(
      width: double.infinity,
      height: 50.h,
      child: ElevatedButton(
        onPressed: _isLoading ? null : _submitForReview,
        style: ElevatedButton.styleFrom(
          backgroundColor: const Color(0xFFFF6B35),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(25),
          ),
          elevation: 0,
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
            : const Text(
                '提交审核',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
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
    
    // TODO: 调用API保存草稿
    Fluttertoast.showToast(msg: '草稿保存成功');
  }
  
  Future<void> _submitForReview() async {
    if (!_formKey.currentState!.validate()) {
      return;
    }
    
    if (_images.isEmpty) {
      Fluttertoast.showToast(msg: '请至少上传一张菜品图片');
      return;
    }
    
    setState(() {
      _isLoading = true;
    });
    
    try {
      // TODO: 上传图片
      // TODO: 调用API提交审核
      
      await Future.delayed(const Duration(seconds: 2)); // 模拟API调用
      
      Fluttertoast.showToast(msg: '提交成功，等待平台审核');
      Get.back(result: true);
    } catch (e) {
      Fluttertoast.showToast(msg: '提交失败：$e');
    } finally {
      setState(() {
        _isLoading = false;
      });
    }
  }
  
  void _showAddCategoryDialog() {
    final TextEditingController nameController = TextEditingController();
    final TextEditingController descController = TextEditingController();
    
    showDialog(
      context: context,
      builder: (context) {
        return AlertDialog(
          title: const Text('新建分类'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: nameController,
                decoration: InputDecoration(
                  labelText: '分类名称',
                  hintText: '如：热菜、凉菜、主食',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                maxLength: 10,
              ),
              SizedBox(height: 16.h),
              TextField(
                controller: descController,
                decoration: InputDecoration(
                  labelText: '分类描述（可选）',
                  hintText: '简单描述这个分类',
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                ),
                maxLength: 50,
              ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: () {
                Navigator.pop(context);
              },
              child: const Text('取消'),
            ),
            ElevatedButton(
              onPressed: () async {
                final name = nameController.text.trim();
                if (name.isEmpty) {
                  Fluttertoast.showToast(msg: '请输入分类名称');
                  return;
                }
                
                Navigator.pop(context);
                await _createCategory(name, descController.text.trim());
              },
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
              ),
              child: const Text('创建'),
            ),
          ],
        );
      },
    );
  }
  
  Future<void> _createCategory(String name, String description) async {
    try {
      // TODO: 调用API创建分类
      // final response = await DishService().createCategory(name, description);
      
      // 模拟API调用
      await Future.delayed(const Duration(milliseconds: 500));
      
      // 模拟创建成功，添加到列表
      final newCategory = {
        'id': _categories.length + 1,
        'name': name,
        'description': description,
        'icon': 'restaurant',
      };
      
      setState(() {
        _categories.add(newCategory);
        _selectedCategory = newCategory['id'].toString();
      });
      
      Fluttertoast.showToast(msg: '分类创建成功');
    } catch (e) {
      Fluttertoast.showToast(msg: '创建失败：$e');
    }
  }
}

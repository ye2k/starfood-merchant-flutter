import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';

class ShopInfoFormPage extends StatefulWidget {
  const ShopInfoFormPage({Key? key}) : super(key: key);

  @override
  State<ShopInfoFormPage> createState() => _ShopInfoFormPageState();
}

class _ShopInfoFormPageState extends State<ShopInfoFormPage> {
  int _currentStep = 0;
  final int _totalSteps = 7;
  bool _isSubmitting = false;
  
  // 表单控制器
  final _formKey = GlobalKey<FormState>();
  
  // 第一步：店铺基本信息
  final TextEditingController _shopNameController = TextEditingController();
  final TextEditingController _shopAddressController = TextEditingController();
  final TextEditingController _contactNameController = TextEditingController();
  final TextEditingController _contactPhoneController = TextEditingController();
  final TextEditingController _shopPhoneController = TextEditingController();
  final TextEditingController _avgPriceController = TextEditingController();
  final TextEditingController _shopAreaController = TextEditingController();
  
  // 选择项
  String? _selectedCuisine; // 经营菜系
  String? _selectedCategory; // 餐厅分类
  String? _selectedPrefabricatedType; // 预制菜类型
  
  // 米其林餐厅专属字段
  String? _selectedMichelinLevel; // 米其林星级
  
  // 当地传承美食专属字段
  final TextEditingController _operatingYearsController = TextEditingController(); // 经营年限
  bool _hasChangedName = false; // 是否更换店名
  final TextEditingController _nameChangeDescController = TextEditingController(); // 更换店名简述
  bool _hasRelocated = false; // 是否搬迁位置
  final TextEditingController _relocationDescController = TextEditingController(); // 搬迁位置简述
  List<File> _historicalTraceImages = []; // 历史痕迹照片（最多9张）
  
  // 图片选择器
  final ImagePicker _picker = ImagePicker();
  
  // 第二步：营业执照图片
  File? _businessLicenseImage;
  final TextEditingController _creditCodeController = TextEditingController();
  
  // 第三步：身份证图片
  File? _idCardFrontImage;
  File? _idCardBackImage;
  File? _idCardHandImage;
  bool _isApplicantMatchLicense = true; // 申请人是否与营业执照一致
  File? _authorizationLetterImage; // 授权书
  
  // 第四步：食品许可证图片
  File? _foodLicenseImage;
  final TextEditingController _foodLicenseNumberController = TextEditingController();
  File? _healthCertificateImage; // 健康证
  
  // 第五步：店铺实景图（改为多张）
  List<File> _storeFrontImages = []; // 门牌照（3张）
  List<File> _storeInteriorImages = []; // 店铺环境（3张）
  List<File> _storeSurroundingImages = []; // 周边环境（3张）
  
  @override
  void dispose() {
    _shopNameController.dispose();
    _shopAddressController.dispose();
    _contactNameController.dispose();
    _contactPhoneController.dispose();
    _shopPhoneController.dispose();
    _avgPriceController.dispose();
    _shopAreaController.dispose();
    _operatingYearsController.dispose();
    _nameChangeDescController.dispose();
    _relocationDescController.dispose();
    _creditCodeController.dispose();
    _foodLicenseNumberController.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F5F5),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20.sp),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '完善店铺信息',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w600,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 步骤指示器
          Container(
            color: Colors.white,
            child: _buildStepIndicator(),
          ),
          
          // 内容区域
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
              child: Container(
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black.withOpacity(0.05),
                      blurRadius: 10,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                padding: EdgeInsets.all(20.w),
                child: Form(
                  key: _formKey,
                  child: _buildStepContent(),
                ),
              ),
            ),
          ),
          
          // 底部按钮
          Container(
            color: Colors.white,
            child: _buildBottomButtons(),
          ),
        ],
      ),
    );
  }
  
  // 构建步骤指示器
  Widget _buildStepIndicator() {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 24.w),
      child: Row(
        children: List.generate(_totalSteps, (index) {
          final isCompleted = index < _currentStep;
          final isCurrent = index == _currentStep;
          
          return Expanded(
            child: Row(
              children: [
                // 步骤圆圈
                Container(
                  width: 28.w,
                  height: 28.w,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: isCompleted 
                        ? const Color(0xFFFF6B35)
                        : isCurrent 
                            ? const Color(0xFFFF6B35)
                            : Colors.grey[300],
                  ),
                  child: Center(
                    child: isCompleted
                        ? Icon(Icons.check, color: Colors.white, size: 16.sp)
                        : Text(
                            '${index + 1}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: isCurrent ? Colors.white : Colors.grey[600],
                              fontWeight: FontWeight.w500,
                            ),
                          ),
                  ),
                ),
                // 连接线
                if (index < _totalSteps - 1)
                  Expanded(
                    child: Container(
                      height: 2.h,
                      margin: EdgeInsets.symmetric(horizontal: 4.w),
                      color: isCompleted ? const Color(0xFFFF6B35) : Colors.grey[300],
                    ),
                  ),
              ],
            ),
          );
        }),
      ),
    );
  }
  
  // 构建当前步骤的内容
  Widget _buildStepContent() {
    switch (_currentStep) {
      case 0:
        return _buildStep1BasicInfo();
      case 1:
        return _buildStep2BusinessLicense();
      case 2:
        return _buildStep3IdentityInfo();
      case 3:
        return _buildStep4FoodLicense();
      case 4:
        return _buildStep5ShopPhotos();
      case 5:
        return _buildStep6BankInfo();
      case 6:
        return _buildStep7Contract();
      default:
        return Container();
    }
  }
  
  // 构建步骤标题
  Widget _buildStepTitle(String title, String subtitle) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Container(
              width: 4.w,
              height: 20.h,
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35),
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            SizedBox(width: 8.w),
            Text(
              title,
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
          ],
        ),
        SizedBox(height: 8.h),
        Padding(
          padding: EdgeInsets.only(left: 12.w),
          child: Text(
            subtitle,
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.grey[500],
            ),
          ),
        ),
        SizedBox(height: 24.h),
      ],
    );
  }

  // 第一步：店铺基本信息
  Widget _buildStep1BasicInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepTitle('店铺基本信息', '请如实填写以下信息，便于平台审核'),
        
        // 店铺名称
        _buildInputField(
          label: '店铺名称',
          controller: _shopNameController,
          hintText: '请输入店铺名称',
          // helperText: '',
          isRequired: true,
        ),
        
        // 店铺地址
        _buildInputField(
          label: '店铺地址',
          controller: _shopAddressController,
          hintText: '请输入店铺详细地址',
          helperText: '精确到楼栋、街道门牌',
          isRequired: true,
        ),
        
        // 联系人姓名
        _buildInputField(
          label: '联系人姓名',
          controller: _contactNameController,
          hintText: '请输入联系人姓名',
          isRequired: true,
        ),
        
        // 联系人手机号
        _buildInputField(
          label: '联系人手机号',
          controller: _contactPhoneController,
          hintText: '请输入联系人手机号',
          keyboardType: TextInputType.phone,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
            LengthLimitingTextInputFormatter(11),
          ],
          isRequired: true,
        ),
        
        // 店铺电话
        _buildInputField(
          label: '店铺电话',
          controller: _shopPhoneController,
          hintText: '请输入店铺电话（可选）',
          keyboardType: TextInputType.phone,
        ),
        
        SizedBox(height: 8.h),
        
        // 经营菜系
        _buildDropdownField(
          label: '经营菜系',
          value: _selectedCuisine,
          hintText: '请选择经营菜系',
          items: ['川菜', '粤菜', '湘菜', '鲁菜', '苏菜', '浙菜', '闽菜', '徽菜', '东北菜', '西北菜', '清真菜', '西餐', '日料', '韩餐', '东南亚菜', '烧烤', '火锅', '快餐', '小吃', '其他'],
          onChanged: (value) {
            setState(() => _selectedCuisine = value);
          },
          isRequired: true,
        ),
        
        // 餐厅分类
        _buildDropdownField(
          label: '餐厅分类',
          value: _selectedCategory,
          hintText: '请选择餐厅分类',
          items: ['米其林餐厅', '酒宴', '当地传承美食', '户外', '深夜美食', '普通餐厅', '快餐厅'],
          onChanged: (value) {
            setState(() => _selectedCategory = value);
          },
          isRequired: true,
        ),
        
        // 预制菜类型
        _buildDropdownField(
          label: '预制菜类型',
          value: _selectedPrefabricatedType,
          hintText: '请选择预制菜使用情况',
          items: ['预制菜', '混合预制菜', '非预制菜', '不显示'],
          onChanged: (value) {
            setState(() => _selectedPrefabricatedType = value);
          },
          isRequired: true,
        ),
        
        // 人均价格
        _buildInputField(
          label: '人均价格',
          controller: _avgPriceController,
          hintText: '请输入人均消费价格',
          helperText: '单位：元',
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          isRequired: true,
        ),
        
        // 占地面积
        _buildInputField(
          label: '占地面积',
          controller: _shopAreaController,
          hintText: '请输入店铺占地面积',
          helperText: '单位：平方米',
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          isRequired: true,
        ),
        
        // 根据餐厅分类显示不同的额外字段
        if (_selectedCategory == '米其林餐厅') ...[
          SizedBox(height: 8.h),
          // 米其林星级选择
          _buildDropdownField(
            label: '米其林星级',
            value: _selectedMichelinLevel,
            hintText: '请选择米其林星级',
            items: ['米其林一星', '米其林二星', '米其林三星', '必比登推荐', '米其林指南入选餐厅', '绿星'],
            onChanged: (value) {
              setState(() => _selectedMichelinLevel = value);
            },
            isRequired: true,
          ),
        ],
        
        if (_selectedCategory == '当地传承美食') ...[
          SizedBox(height: 8.h),
          
          // 经营年限
          _buildInputField(
            label: '经营年限',
            controller: _operatingYearsController,
            hintText: '请输入经营年限',
            helperText: '单位：年',
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            isRequired: true,
          ),
          
          // 是否中途更换店名
          _buildDropdownField(
            label: '是否中途更换店名',
            value: _hasChangedName ? '是' : '否',
            hintText: '请选择是否中途更换店名',
            items: ['是', '否'],
            onChanged: (value) {
              setState(() {
                _hasChangedName = value == '是';
                if (!_hasChangedName) {
                  _nameChangeDescController.clear();
                }
              });
            },
            isRequired: false,
          ),
          
          // 如果更换过店名，显示简述输入框
          if (_hasChangedName) ...[
            _buildInputField(
              label: '更换店名简述',
              controller: _nameChangeDescController,
              hintText: '请简述更换店名的原因和时间',
              helperText: '例如：2010年从"老王餐厅"改为现名',
              maxLines: 3,
              isRequired: true,
            ),
          ],
          
          // 是否搬迁位置
          _buildDropdownField(
            label: '是否搬迁位置',
            value: _hasRelocated ? '是' : '否',
            hintText: '请选择是否搬迁位置',
            items: ['是', '否'],
            onChanged: (value) {
              setState(() {
                _hasRelocated = value == '是';
                if (!_hasRelocated) {
                  _relocationDescController.clear();
                }
              });
            },
            isRequired: false,
          ),
          
          // 如果搬迁过位置，显示简述输入框
          if (_hasRelocated) ...[
            _buildInputField(
              label: '搬迁位置简述',
              controller: _relocationDescController,
              hintText: '请简述搬迁的原因、时间和新旧地址',
              helperText: '例如：2015年从老城区搬迁至新区，原址拆迁',
              maxLines: 3,
              isRequired: true,
            ),
          ],
          
          // 历史痕迹照片（最多9张）
          _buildMultipleImagesUpload(
            title: '历史痕迹照片',
            description: '上传能体现餐厅历史传承的照片，如老照片、奖状、报道等（1-9张）',
            images: _historicalTraceImages,
            maxCount: 9,
            minCount: 1,
            onAdd: () async {
              if (_historicalTraceImages.length >= 9) {
                Fluttertoast.showToast(msg: '最多只能上传9张照片');
                return;
              }
              await _pickImage((file) {
                setState(() => _historicalTraceImages.add(file));
              });
            },
            onRemove: (index) {
              setState(() => _historicalTraceImages.removeAt(index));
            },
            isRequired: true,
          ),
        ],
      ],
    );
  }
  
  // 第二步：上传营业执照
  Widget _buildStep2BusinessLicense() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepTitle('上传营业执照', '请上传清晰的营业执照照片，确保信息完整可见'),
        
        // 营业执照照片
        _buildImageUploadCard(
          title: '营业执照照片',
          image: _businessLicenseImage,
          onTap: () => _pickImage((file) {
            setState(() => _businessLicenseImage = file);
          }),
          isRequired: true,
        ),
        
        SizedBox(height: 20.h),
        
        // 社会统一信用代码
        _buildInputField(
          label: '社会统一信用代码',
          controller: _creditCodeController,
          hintText: '请输入18位统一社会信用代码',
          helperText: '营业执照上的18位代码',
          maxLength: 18,
          isRequired: true,
        ),
      ],
    );
  }
  
  // 第三步：经营者/法人身份信息
  Widget _buildStep3IdentityInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepTitle('经营者/法人身份信息', '请上传经营者本人的身份证照片，确保照片清晰、信息完整'),
        
        // 身份证正面
        _buildImageUploadCard(
          title: '身份证正面',
          image: _idCardFrontImage,
          onTap: () => _pickImage((file) {
            setState(() => _idCardFrontImage = file);
          }),
          isRequired: true,
        ),
        
        SizedBox(height: 20.h),
        
        // 身份证反面
        _buildImageUploadCard(
          title: '身份证反面',
          image: _idCardBackImage,
          onTap: () => _pickImage((file) {
            setState(() => _idCardBackImage = file);
          }),
          isRequired: true,
        ),
        
        SizedBox(height: 20.h),
        
        // 手持身份证照片
        _buildImageUploadCard(
          title: '手持身份证照片',
          description: '请手持身份证正面与本人合照',
          image: _idCardHandImage,
          onTap: () => _pickImage((file) {
            setState(() => _idCardHandImage = file);
          }),
          isRequired: true,
        ),
        
        SizedBox(height: 8.h),
        
        // 申请人是否与营业执照一致
        _buildDropdownField(
          label: '申请人是否与营业执照法人一致',
          value: _isApplicantMatchLicense ? '是' : '否',
          hintText: '请选择',
          items: ['是', '否'],
          onChanged: (value) {
            setState(() {
              _isApplicantMatchLicense = value == '是';
              if (_isApplicantMatchLicense) {
                _authorizationLetterImage = null;
              }
            });
          },
          isRequired: true,
        ),
        
        // 如果不一致，需要上传授权书
        if (!_isApplicantMatchLicense) ...[
          _buildImageUploadCard(
            title: '授权委托书',
            description: '由营业执照法人签署的授权委托书，需加盖公章',
            image: _authorizationLetterImage,
            onTap: () => _pickImage((file) {
              setState(() => _authorizationLetterImage = file);
            }),
            isRequired: true,
          ),
        ],
      ],
    );
  }
  
  // 第四步：食品许可证
  Widget _buildStep4FoodLicense() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepTitle('食品经营许可证', '请上传有效期内的食品经营许可证和健康证'),
        
        // 食品许可证照片
        _buildImageUploadCard(
          title: '食品经营许可证照片',
          image: _foodLicenseImage,
          onTap: () => _pickImage((file) {
            setState(() => _foodLicenseImage = file);
          }),
          isRequired: true,
        ),
        
        SizedBox(height: 20.h),
        
        // 许可证编号
        _buildInputField(
          label: '许可证编号',
          controller: _foodLicenseNumberController,
          hintText: '请输入食品经营许可证编号',
          isRequired: true,
        ),
        
        // 健康证
        _buildImageUploadCard(
          title: '健康证',
          description: '请上传负责人或经营者的有效健康证明',
          image: _healthCertificateImage,
          onTap: () => _pickImage((file) {
            setState(() => _healthCertificateImage = file);
          }),
          isRequired: true,
        ),
      ],
    );
  }
  
  // 第五步：店铺实景图
  Widget _buildStep5ShopPhotos() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepTitle('店铺实景图', '请上传店铺真实照片，有助于提高审核通过率'),
        
        // 门牌照（3张）
        _buildMultipleImagesUpload(
          title: '门牌照',
          description: '店铺外观照片，需清晰显示店名招牌（3张）',
          images: _storeFrontImages,
          maxCount: 3,
          minCount: 3,
          onAdd: () async {
            if (_storeFrontImages.length >= 3) {
              Fluttertoast.showToast(msg: '门牌照最多上传3张');
              return;
            }
            await _pickImage((file) {
              setState(() => _storeFrontImages.add(file));
            });
          },
          onRemove: (index) {
            setState(() => _storeFrontImages.removeAt(index));
          },
          isRequired: true,
        ),
        
        SizedBox(height: 20.h),
        
        // 店铺环境（3张照片或视频）
        _buildMultipleImagesUpload(
          title: '店铺环境',
          description: '店铺内部整体环境照片或视频（3张）',
          images: _storeInteriorImages,
          maxCount: 3,
          minCount: 3,
          onAdd: () async {
            if (_storeInteriorImages.length >= 3) {
              Fluttertoast.showToast(msg: '店铺环境最多上传3张');
              return;
            }
            await _pickImage((file) {
              setState(() => _storeInteriorImages.add(file));
            });
          },
          onRemove: (index) {
            setState(() => _storeInteriorImages.removeAt(index));
          },
          isRequired: true,
        ),
        
        SizedBox(height: 20.h),
        
        // 周边环境（3张照片或视频）
        _buildMultipleImagesUpload(
          title: '周边环境',
          description: '店铺周边街道、建筑等环境照片或视频（3张）',
          images: _storeSurroundingImages,
          maxCount: 3,
          minCount: 3,
          onAdd: () async {
            if (_storeSurroundingImages.length >= 3) {
              Fluttertoast.showToast(msg: '周边环境最多上传3张');
              return;
            }
            await _pickImage((file) {
              setState(() => _storeSurroundingImages.add(file));
            });
          },
          onRemove: (index) {
            setState(() => _storeSurroundingImages.removeAt(index));
          },
          isRequired: true,
        ),
      ],
    );
  }
  
  Widget _buildStep6BankInfo() {
    return _buildPlaceholderStep('第六步：结算银行卡信息', '开户名、银行卡号、开户行等信息');
  }
  
  Widget _buildStep7Contract() {
    return _buildPlaceholderStep('第七步：签署电子合同', '餐饮商家合作协议、费率说明、平台规则');
  }
  
  // 占位步骤组件
  Widget _buildPlaceholderStep(String title, String description) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          description,
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[600],
          ),
        ),
        SizedBox(height: 80.h),
        Center(
          child: Column(
            children: [
              Icon(
                Icons.description,
                size: 64.sp,
                color: Colors.grey[400],
              ),
              SizedBox(height: 16.h),
              Text(
                '此步骤正在开发中',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
  
  // 选择图片
  Future<void> _pickImage(Function(File?) onImageSelected) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      
      if (image != null) {
        onImageSelected(File(image.path));
        Fluttertoast.showToast(msg: '图片选择成功');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '选择图片失败：$e');
    }
  }
  
  // 图片上传卡片
  Widget _buildImageUploadCard({
    required String title,
    String? description,
    required File? image,
    required VoidCallback onTap,
    bool isRequired = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 15.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            children: [
              TextSpan(text: title),
              if (isRequired)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: const Color(0xFFFF6B35)),
                ),
            ],
          ),
        ),
        if (description != null) ...[
          SizedBox(height: 6.h),
          Text(
            description,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[500],
            ),
          ),
        ],
        SizedBox(height: 10.h),
        GestureDetector(
          onTap: onTap,
          child: Container(
            width: double.infinity,
            height: 180.h,
            decoration: BoxDecoration(
              border: Border.all(
                color: image == null ? Colors.grey[200]! : const Color(0xFFFF6B35).withOpacity(0.5),
                width: image == null ? 1.5 : 2,
              ),
              borderRadius: BorderRadius.circular(12),
              color: image == null ? Colors.grey[50] : null,
              boxShadow: image != null ? [
                BoxShadow(
                  color: const Color(0xFFFF6B35).withOpacity(0.1),
                  blurRadius: 8,
                  offset: const Offset(0, 2),
                ),
              ] : null,
            ),
            child: image == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate,
                        size: 48.sp,
                        color: Colors.grey[400],
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '点击上传照片',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  )
                : Stack(
                    children: [
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8),
                        child: Image.file(
                          image,
                          width: double.infinity,
                          height: double.infinity,
                          fit: BoxFit.cover,
                        ),
                      ),
                      Positioned(
                        top: 8.h,
                        right: 8.w,
                        child: Container(
                          padding: EdgeInsets.all(4.w),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.5),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.edit,
                            color: Colors.white,
                            size: 20.sp,
                          ),
                        ),
                      ),
                    ],
                  ),
          ),
        ),
      ],
    );
  }

  // 多张图片上传组件
  Widget _buildMultipleImagesUpload({
    required String title,
    String? description,
    required List<File> images,
    required int maxCount,
    required int minCount,
    required VoidCallback onAdd,
    required void Function(int) onRemove,
    bool isRequired = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 15.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            children: [
              TextSpan(text: title),
              if (isRequired)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: const Color(0xFFFF6B35)),
                ),
            ],
          ),
        ),
        if (description != null) ...[
          SizedBox(height: 6.h),
          Text(
            description,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[500],
            ),
          ),
        ],
        SizedBox(height: 10.h),
        // 图片网格
        Wrap(
          spacing: 10.w,
          runSpacing: 10.h,
          children: [
            // 已上传的图片
            ...List.generate(images.length, (index) {
              return Stack(
                children: [
                  Container(
                    width: 100.w,
                    height: 100.w,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: const Color(0xFFFF6B35).withOpacity(0.5),
                        width: 2,
                      ),
                    ),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: Image.file(
                        images[index],
                        fit: BoxFit.cover,
                      ),
                    ),
                  ),
                  // 删除按钮
                  Positioned(
                    top: -5.h,
                    right: -5.w,
                    child: GestureDetector(
                      onTap: () => onRemove(index),
                      child: Container(
                        padding: EdgeInsets.all(4.w),
                        decoration: BoxDecoration(
                          color: Colors.red,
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
            }),
            // 添加按钮
            if (images.length < maxCount)
              GestureDetector(
                onTap: onAdd,
                child: Container(
                  width: 100.w,
                  height: 100.w,
                  decoration: BoxDecoration(
                    color: Colors.grey[50],
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: Colors.grey[200]!,
                      width: 1.5,
                    ),
                  ),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.add_photo_alternate,
                        size: 32.sp,
                        color: Colors.grey[400],
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '${images.length}/$maxCount',
                        style: TextStyle(
                          fontSize: 11.sp,
                          color: Colors.grey[500],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
        SizedBox(height: 16.h),
      ],
    );
  }
  
  // 高级下拉选择器组件
  Widget _buildDropdownField({
    required String label,
    required String? value,
    required String hintText,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    bool isRequired = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 15.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            children: [
              TextSpan(text: label),
              if (isRequired)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: const Color(0xFFFF6B35)),
                ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        GestureDetector(
          onTap: () => _showCustomDropdown(
            context: context,
            title: label,
            items: items,
            selectedValue: value,
            onChanged: onChanged,
          ),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              border: Border.all(
                color: value != null ? const Color(0xFFFF6B35).withOpacity(0.3) : Colors.grey[200]!,
                width: value != null ? 1.5 : 1.5,
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    value ?? hintText,
                    style: TextStyle(
                      fontSize: 15.sp,
                      color: value != null ? Colors.black87 : Colors.grey[400],
                      fontWeight: value != null ? FontWeight.w500 : FontWeight.normal,
                    ),
                  ),
                ),
                Icon(
                  Icons.arrow_drop_down_rounded,
                  color: value != null ? const Color(0xFFFF6B35) : Colors.grey[500],
                  size: 24.sp,
                ),
              ],
            ),
          ),
        ),
        SizedBox(height: 16.h),
      ],
    );
  }

  // 显示自定义下拉菜单（中间对话框）
  void _showCustomDropdown({
    required BuildContext context,
    required String title,
    required List<String> items,
    required String? selectedValue,
    required ValueChanged<String?> onChanged,
  }) {
    showDialog(
      context: context,
      builder: (BuildContext context) {
        return Dialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16.r),
          ),
          backgroundColor: Colors.white,
          child: Container(
            width: 320.w,
            height: 480.h,
            child: Column(
              children: [
                // 顶部标题栏
                Container(
                  padding: EdgeInsets.symmetric(vertical: 16.h, horizontal: 20.w),
                  decoration: BoxDecoration(
                    border: Border(
                      bottom: BorderSide(color: Colors.grey[200]!, width: 1),
                    ),
                    borderRadius: BorderRadius.only(
                      topLeft: Radius.circular(16.r),
                      topRight: Radius.circular(16.r),
                    ),
                  ),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          title,
                          style: TextStyle(
                            fontSize: 17.sp,
                            fontWeight: FontWeight.w600,
                            color: Colors.black87,
                          ),
                        ),
                      ),
                      GestureDetector(
                        onTap: () => Navigator.pop(context),
                        child: Container(
                          padding: EdgeInsets.all(4.w),
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.close,
                            size: 20.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                // 选项列表（可滚动）
                Expanded(
                  child: ListView.separated(
                    itemCount: items.length,
                    padding: EdgeInsets.symmetric(vertical: 8.h),
                    separatorBuilder: (context, index) => Divider(
                      height: 1.h,
                      thickness: 1,
                      color: Colors.grey[200],
                      indent: 20.w,
                      endIndent: 20.w,
                    ),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      final isSelected = item == selectedValue;
                      return InkWell(
                        onTap: () {
                          onChanged(item);
                          Navigator.pop(context);
                        },
                        child: Container(
                          padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 14.h),
                          decoration: BoxDecoration(
                            color: isSelected ? const Color(0xFFFF6B35).withOpacity(0.08) : null,
                          ),
                          child: Row(
                            children: [
                              // 左侧指示条
                              Container(
                                width: 3.w,
                                height: 18.h,
                                decoration: BoxDecoration(
                                  color: isSelected ? const Color(0xFFFF6B35) : Colors.transparent,
                                  borderRadius: BorderRadius.circular(2),
                                ),
                              ),
                              SizedBox(width: 12.w),
                              // 文字
                              Expanded(
                                child: Text(
                                  item,
                                  style: TextStyle(
                                    fontSize: 15.sp,
                                    fontWeight: isSelected ? FontWeight.w600 : FontWeight.normal,
                                    color: isSelected ? const Color(0xFFFF6B35) : Colors.black87,
                                  ),
                                ),
                              ),
                              // 选中图标
                              if (isSelected)
                                Icon(
                                  Icons.check_circle,
                                  color: const Color(0xFFFF6B35),
                                  size: 20.sp,
                                ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
  
  // 选择卡片组件（替代开关）
  Widget _buildChoiceCard({
    required String label,
    required bool value,
    String? description,
    required ValueChanged<bool> onChanged,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: 15.sp,
            color: Colors.black87,
            fontWeight: FontWeight.w600,
          ),
        ),
        if (description != null) ...[
          SizedBox(height: 4.h),
          Text(
            description,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[500],
            ),
          ),
        ],
        SizedBox(height: 10.h),
        Row(
          children: [
            Expanded(
              child: _buildOptionCard(
                title: '是',
                isSelected: value,
                onTap: () => onChanged(true),
              ),
            ),
            SizedBox(width: 12.w),
            Expanded(
              child: _buildOptionCard(
                title: '否',
                isSelected: !value,
                onTap: () => onChanged(false),
              ),
            ),
          ],
        ),
        SizedBox(height: 16.h),
      ],
    );
  }

  // 选项卡片
  Widget _buildOptionCard({
    required String title,
    required bool isSelected,
    required VoidCallback onTap,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: EdgeInsets.symmetric(vertical: 14.h),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFF6B35).withOpacity(0.1) : Colors.grey[50],
          border: Border.all(
            color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[200]!,
            width: isSelected ? 2 : 1.5,
          ),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (isSelected)
              Icon(
                Icons.check_circle,
                color: const Color(0xFFFF6B35),
                size: 20.sp,
              ),
            if (isSelected) SizedBox(width: 6.w),
            Text(
              title,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: isSelected ? FontWeight.w600 : FontWeight.w500,
                color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[600],
              ),
            ),
          ],
        ),
      ),
    );
  }
  
  // 输入框组件
  Widget _buildInputField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    String? helperText,
    bool isRequired = false,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    int? maxLines,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 15.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w600,
            ),
            children: [
              TextSpan(text: label),
              if (isRequired)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: const Color(0xFFFF6B35)),
                ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        Container(
          decoration: BoxDecoration(
            color: Colors.grey[50],
            border: Border.all(color: Colors.grey[200]!),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            maxLength: maxLength,
            maxLines: maxLines ?? 1,
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.black87,
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[400],
              ),
              border: InputBorder.none,
              contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              suffixIcon: suffixIcon,
              counterText: maxLength != null ? '' : null, // 隐藏字符计数器
            ),
          ),
        ),
        if (helperText != null) ...[
          SizedBox(height: 4.h),
          Text(
            helperText,
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.grey[500],
            ),
          ),
        ],
        SizedBox(height: 20.h),
      ],
    );
  }
  
  // 底部按钮
  Widget _buildBottomButtons() {
    return Container(
      padding: EdgeInsets.all(24.w),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            spreadRadius: 0,
            blurRadius: 8,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 上一步按钮
          if (_currentStep > 0)
            Expanded(
              child: OutlinedButton(
                onPressed: _previousStep,
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.grey[400]!),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                ),
                child: Text(
                  '上一步',
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: Colors.grey[600],
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          
          if (_currentStep > 0) SizedBox(width: 16.w),
          
          // 下一步/提交按钮
          Expanded(
            flex: _currentStep > 0 ? 1 : 2,
            child: ElevatedButton(
              onPressed: _isSubmitting ? null : _nextStep,
              style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: EdgeInsets.symmetric(vertical: 14.h),
                elevation: 0,
              ),
              child: _isSubmitting
                  ? SizedBox(
                      width: 20.w,
                      height: 20.w,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Text(
                      _currentStep == _totalSteps - 1 ? '提交审核' : '下一步',
                      style: TextStyle(
                        fontSize: 16.sp,
                        color: Colors.white,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
            ),
          ),
        ],
      ),
    );
  }
  
  // 上一步
  void _previousStep() {
    if (_currentStep > 0) {
      setState(() {
        _currentStep--;
      });
    }
  }
  
  // 下一步
  void _nextStep() {
    // 验证当前步骤
    if (_validateCurrentStep()) {
      if (_currentStep < _totalSteps - 1) {
        setState(() {
          _currentStep++;
        });
      } else {
        // 最后一步，提交审核
        _submitForReview();
      }
    }
  }
  
  // 验证当前步骤
  bool _validateCurrentStep() {
    switch (_currentStep) {
      case 0:
        // 验证店铺基本信息
        if (_shopNameController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入店铺名称');
          return false;
        }
        if (_shopAddressController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入店铺地址');
          return false;
        }
        if (_contactNameController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入联系人姓名');
          return false;
        }
        if (_contactPhoneController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入联系人手机号');
          return false;
        }
        if (!RegExp(r'^1[3-9]\d{9}$').hasMatch(_contactPhoneController.text.trim())) {
          Fluttertoast.showToast(msg: '请输入正确的手机号');
          return false;
        }
        if (_selectedCuisine == null) {
          Fluttertoast.showToast(msg: '请选择经营菜系');
          return false;
        }
        if (_selectedCategory == null) {
          Fluttertoast.showToast(msg: '请选择餐厅分类');
          return false;
        }
        if (_selectedPrefabricatedType == null) {
          Fluttertoast.showToast(msg: '请选择预制菜类型');
          return false;
        }
        if (_avgPriceController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入人均价格');
          return false;
        }
        if (_shopAreaController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入占地面积');
          return false;
        }
        
        // 米其林餐厅额外验证
        if (_selectedCategory == '米其林餐厅') {
          if (_selectedMichelinLevel == null) {
            Fluttertoast.showToast(msg: '请选择米其林星级');
            return false;
          }
        }
        
        // 当地传承美食额外验证
        if (_selectedCategory == '当地传承美食') {
          if (_operatingYearsController.text.trim().isEmpty) {
            Fluttertoast.showToast(msg: '请输入经营年限');
            return false;
          }
          if (_hasChangedName && _nameChangeDescController.text.trim().isEmpty) {
            Fluttertoast.showToast(msg: '请填写更换店名简述');
            return false;
          }
          if (_hasRelocated && _relocationDescController.text.trim().isEmpty) {
            Fluttertoast.showToast(msg: '请填写搬迁位置简述');
            return false;
          }
          if (_historicalTraceImages.isEmpty) {
            Fluttertoast.showToast(msg: '请至少上传1张历史痕迹照片');
            return false;
          }
          if (_historicalTraceImages.length > 9) {
            Fluttertoast.showToast(msg: '历史痕迹照片最多上传9张');
            return false;
          }
        }
        break;
      case 1:
        // 验证营业执照
        if (_businessLicenseImage == null) {
          Fluttertoast.showToast(msg: '请上传营业执照照片');
          return false;
        }
        if (_creditCodeController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入社会统一信用代码');
          return false;
        }
        if (_creditCodeController.text.trim().length != 18) {
          Fluttertoast.showToast(msg: '社会统一信用代码应为18位');
          return false;
        }
        break;
      case 2:
        // 验证身份证信息
        if (_idCardFrontImage == null) {
          Fluttertoast.showToast(msg: '请上传身份证正面照片');
          return false;
        }
        if (_idCardBackImage == null) {
          Fluttertoast.showToast(msg: '请上传身份证反面照片');
          return false;
        }
        if (_idCardHandImage == null) {
          Fluttertoast.showToast(msg: '请上传手持身份证照片');
          return false;
        }
        // 如果申请人与营业执照法人不一致，需要上传授权书
        if (!_isApplicantMatchLicense && _authorizationLetterImage == null) {
          Fluttertoast.showToast(msg: '请上传授权委托书');
          return false;
        }
        break;
      case 3:
        // 验证食品许可证
        if (_foodLicenseImage == null) {
          Fluttertoast.showToast(msg: '请上传食品经营许可证照片');
          return false;
        }
        if (_foodLicenseNumberController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入许可证编号');
          return false;
        }
        if (_healthCertificateImage == null) {
          Fluttertoast.showToast(msg: '请上传健康证');
          return false;
        }
        break;
      case 4:
        // 验证店铺实景图
        if (_storeFrontImages.length < 3) {
          Fluttertoast.showToast(msg: '请上传3张门牌照');
          return false;
        }
        if (_storeInteriorImages.length < 3) {
          Fluttertoast.showToast(msg: '请上传3张店铺环境照片');
          return false;
        }
        if (_storeSurroundingImages.length < 3) {
          Fluttertoast.showToast(msg: '请上传3张周边环境照片');
          return false;
        }
        break;
      default:
        // 其他步骤暂时通过验证
        break;
    }
    return true;
  }
  
  // 提交审核
  void _submitForReview() {
    setState(() {
      _isSubmitting = true;
    });
    
    // 模拟提交
    Future.delayed(const Duration(seconds: 2), () {
      setState(() {
        _isSubmitting = false;
      });
      
      // 显示提交成功对话框
      _showSubmitSuccessDialog();
    });
  }
  
  // 提交成功对话框
  void _showSubmitSuccessDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(12),
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.check_circle,
              color: const Color(0xFFFF6B35),
              size: 64.sp,
            ),
            SizedBox(height: 16.h),
            Text(
              '提交成功！',
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '您的店铺信息已提交审核\n预计审核时间：1-3工作日\n有问题会通知您补件',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
                height: 1.5,
              ),
            ),
            SizedBox(height: 24.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: () {
                  Get.back(); // 关闭对话框
                  Get.back(); // 返回上一页
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding: EdgeInsets.symmetric(vertical: 12.h),
                  elevation: 0,
                ),
                child: Text(
                  '确定',
                  style: TextStyle(
                    fontSize: 16.sp,
                    color: Colors.white,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

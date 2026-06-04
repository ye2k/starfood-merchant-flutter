import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/config/api_config.dart';
import 'package:starfood_merchant/pages/common/map_location_picker_page.dart';

class ShopInfoFormPage extends StatefulWidget {
  final bool isEdit; // 是否编辑模式
  final int? applicationId; // 申请ID（编辑模式时必传）
  final Map<String, dynamic>? initialData; // 初始数据（编辑模式时必传）
  final List<String>? editableFields; // 可编辑字段列表（编辑模式时可选，如果为null或空则全部可编辑）

  const ShopInfoFormPage({
    Key? key,
    this.isEdit = false,
    this.applicationId,
    this.initialData,
    this.editableFields,
  }) : super(key: key);

  @override
  State<ShopInfoFormPage> createState() => _ShopInfoFormPageState();
}

class _ShopInfoFormPageState extends State<ShopInfoFormPage> {
  int _currentStep = 0;
  final int _totalSteps = 7;
  bool _isSubmitting = false;
  bool _isDialogOpen = false; // 防止重复打开对话框
  bool _isLoadingData = false; // 🔧 加载数据状态

  // 表单控制器
  final _formKey = GlobalKey<FormState>();

  // 第一步：店铺基本信息
  final TextEditingController _shopNameController = TextEditingController();
  final TextEditingController _shopAddressController = TextEditingController();
  double? _shopLatitude; // 店铺纬度
  double? _shopLongitude; // 店铺经度
  String? _shopCity; // 店铺所在城市
  String? _shopDistrict; // 店铺所在区
  final TextEditingController _contactNameController = TextEditingController();
  final TextEditingController _contactPhoneController = TextEditingController();
  final TextEditingController _shopPhoneController = TextEditingController();
  final TextEditingController _avgPriceController = TextEditingController();
  final TextEditingController _shopAreaController = TextEditingController();

  // 选择项
  String? _selectedCuisine; // 经营菜系
  String? _selectedCategory; // 餐厅分类（单选）
  List<String> _selectedAdditionalCategories = []; // 餐厅附加分类（多选）
  String? _selectedPrefabricatedType; // 预制菜类型
  File? _nonPrefabricatedVideoProof; // 非预制菜证明视频

  // 米其林餐厅专属字段
  String? _selectedMichelinLevel; // 米其林星级

  // 当地老字号美食专属字段
  final TextEditingController _operatingYearsController =
      TextEditingController(); // 经营年限
  bool _hasChangedName = false; // 是否更换店名
  final TextEditingController _nameChangeDescController =
      TextEditingController(); // 更换店名简述
  bool _hasRelocated = false; // 是否搬迁位置
  final TextEditingController _relocationDescController =
      TextEditingController(); // 搬迁位置简述
  List<File> _historicalTraceImages = []; // 历史痕迹照片（最多9张）

  // 图片选择器
  final ImagePicker _picker = ImagePicker();

  // 第二步：营业执照图片
  File? _businessLicenseImage;
  final TextEditingController _creditCodeController = TextEditingController();

  // 第三步：身份证图片
  File? _idCardFrontImage;
  File? _idCardBackImage;
  bool _isApplicantMatchLicense = true; // 申请人是否与营业执照一致
  File? _authorizationLetterImage; // 授权书

  // 第四步：食品许可证图片
  File? _foodLicenseImage;
  final TextEditingController _foodLicenseNumberController =
      TextEditingController();

  // 第五步：店铺实景图
  List<File> _storeFrontImages = []; // 门牌照（1-3张）
  List<File> _storeInteriorMedia = []; // 店铺环境（照片+视频，最多3个）
  List<File> _storeSurroundingMedia = []; // 周边环境（照片+视频，最多3个）

  // 第六步：银行卡信息
  String? _selectedBank; // 开户银行
  final TextEditingController _bankCardNumberController =
      TextEditingController();
  final TextEditingController _accountNameController = TextEditingController();
  final TextEditingController _bankBranchController = TextEditingController();

  // 第七步：电子合同
  bool _agreedToContract = false; // 是否同意合同

  // API服务实例
  final ApiService _apiService = ApiService();

  // 存储上传后的文件URL（临时方案：实际应该在选择文件时立即上传）
  final Map<String, String> _uploadedFileUrls = {};

  // 🔧 临时测试图片/视频URL（后期替换为真实OSS媒体）
  // 使用 picsum.photos 提供的随机图片服务
  // 视频使用示例视频URL（实际无法播放，仅作占位）
  static const Map<String, String> _testImageUrls = {
    // 第一步：非预制菜证明视频
    'non_prefab_video': 'https://picsum.photos/seed/video/400/300',
    // 第二步：营业执照
    'business_license': 'https://picsum.photos/seed/license/400/300',
    // 第三步：身份证相关
    'id_card_front': 'https://picsum.photos/seed/idfront/400/250',
    'id_card_back': 'https://picsum.photos/seed/idback/400/250',
    'id_card_hand': 'https://picsum.photos/seed/idhand/400/300',
    'authorization_letter': 'https://picsum.photos/seed/auth/400/300',
    // 第四步：食品许可证
    'food_license': 'https://picsum.photos/seed/food/400/300',
    // 第五步：店铺实景图
    'storefront': 'https://picsum.photos/seed/store/400/300',
    'interior': 'https://picsum.photos/seed/interior/400/300',
    'surrounding': 'https://picsum.photos/seed/surrounding/400/300',
    'historical': 'https://picsum.photos/seed/history/400/300',
  };

  /// 🔧 将占位URL转换为测试图片URL
  /// 如果URL包含 'example.com' 或无法访问，则替换为测试图片
  String _getDisplayImageUrl(String? originalUrl, String imageType) {
    if (originalUrl == null || originalUrl.isEmpty) {
      return _testImageUrls[imageType] ?? 'https://picsum.photos/400/300';
    }
    // 检查是否是占位URL（如 cdn.example.com）
    if (originalUrl.contains('example.com') ||
        originalUrl.contains('example.org') ||
        !originalUrl.startsWith('http')) {
      print('🔄 替换占位URL: $originalUrl -> 测试图片');
      return _testImageUrls[imageType] ?? 'https://picsum.photos/400/300';
    }
    return originalUrl;
  }

  // 滚动控制器
  final ScrollController _scrollController = ScrollController();

  // 🆕 动态获取的可编辑字段列表
  List<String>? _dynamicEditableFields;

  // 需要滚动到的组件的 Key
  final GlobalKey _authorizationLetterKey = GlobalKey();
  final GlobalKey _nameChangeDescKey = GlobalKey();
  final GlobalKey _relocationDescKey = GlobalKey();
  final GlobalKey _historicalTracesKey = GlobalKey();
  final GlobalKey _michelinLevelKey = GlobalKey();

  @override
  void initState() {
    super.initState();

    // 🐛 调试输出
    print('==================== 页面初始化 ====================');
    print('isEdit: ${widget.isEdit}');
    print('applicationId: ${widget.applicationId}');
    print('initialData: ${widget.initialData}');
    print('editableFields: ${widget.editableFields}');
    print('===================================================');

    // 如果是编辑模式
    if (widget.isEdit) {
      // 如果没有传入数据或可编辑字段信息，自动调用接口获取
      if (widget.initialData == null || widget.editableFields == null) {
        print('⚠️ 数据不完整，自动调用接口获取...');
        _fetchApplicationData();
      } else {
        // 数据已传入，直接加载
        _loadInitialData(widget.initialData!);
      }
    }
  }

  /// 🆕 从后端获取申请详情和可编辑字段信息
  Future<void> _fetchApplicationData() async {
    if (widget.applicationId == null) {
      print('❌ 错误：applicationId 为空');
      Fluttertoast.showToast(msg: '缺少申请ID');
      return;
    }

    // 🔧 显示加载状态
    setState(() {
      _isLoadingData = true;
    });

    try {
      print('🔄 正在获取申请详情...');
      final apiService = ApiService();

      final response = await apiService.get(
        '/platform/merchant-applications/${widget.applicationId}/',
      );

      print('📦 接口返回状态码: ${response.statusCode}');
      print('📦 接口返回数据: ${response.data}');

      // 🆕 从 response.data 中提取数据
      final responseData = response.data;

      if (responseData['code'] == 200) {
        final data = responseData['data'];

        // 🔍 提取可编辑字段信息
        print('📋 申请状态: ${data['status']}');
        print('📋 完整数据: $data');

        // 检查是否有 editable_info
        if (data['editable_info'] != null) {
          print('✅ 找到 editable_info: ${data['editable_info']}');

          final editableInfo = data['editable_info'];
          print('✏️ 可编辑: ${editableInfo['editable']}');
          print('📝 可编辑字段: ${editableInfo['fields']}');

          // 🆕 更新可编辑字段列表（使用setState）
          List<String> editableFields = [];
          if (editableInfo['editable'] == true &&
              editableInfo['fields'] != null) {
            editableFields = List<String>.from(editableInfo['fields']);
          }

          print('🎯 最终可编辑字段列表: $editableFields');

          // 🆕 使用setState更新状态
          setState(() {
            _dynamicEditableFields = editableFields;
          });

          print('✅ 已更新状态：_dynamicEditableFields = $_dynamicEditableFields');

          // ⚠️ 显示提示信息
          if (editableInfo['rejection_info'] != null) {
            final rejectionInfo = editableInfo['rejection_info'];
            print('⚠️ 驳回原因: ${rejectionInfo['audit_notes']}');
            print('💡 提示: ${rejectionInfo['hint']}');

            // 显示提示
            Fluttertoast.showToast(
              msg: rejectionInfo['hint'] ?? '请修改被驳回的字段',
              toastLength: Toast.LENGTH_LONG,
            );
          }
        } else {
          print('❌ 未找到 editable_info 字段');
        }

        // 加载数据到表单
        _loadInitialData(data);
      } else {
        print('❌ 接口返回错误: ${responseData['message']}');
        Fluttertoast.showToast(msg: responseData['message'] ?? '获取数据失败');
      }
    } catch (e) {
      print('❌ 获取数据异常: $e');
      Fluttertoast.showToast(msg: '获取数据失败：$e');
    } finally {
      // 🔧 关闭加载状态
      setState(() {
        _isLoadingData = false;
      });
    }
  }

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
    _bankCardNumberController.dispose();
    _accountNameController.dispose();
    _bankBranchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 判断字段是否可编辑
  /// 优先使用动态获取的可编辑字段列表，否则使用传入的参数
  /// 如果 editableFields 为空或null，表示全部可编辑
  /// 否则只有在列表中的字段可编辑
  bool _isFieldEditable(String fieldName) {
    if (!widget.isEdit) {
      // 新建模式，全部可编辑
      return true;
    }

    // 🆕 优先使用动态获取的可编辑字段列表
    List<String>? editableFields =
        _dynamicEditableFields ?? widget.editableFields;

    if (editableFields == null || editableFields.isEmpty) {
      // 编辑模式但没有指定可编辑字段列表，全部可编辑
      print('🔓 字段 $fieldName: 全部可编辑（editableFields 为空）');
      return true;
    }

    // 🆕 字段名映射：前端字段名 -> 后端字段名
    // 某些字段在前端使用简化名称，但后端使用完整名称
    const fieldMapping = {
      'id_card_front': 'legal_person_id_front',
      'id_card_back': 'legal_person_id_back',
    };

    // 获取实际要检查的字段名（如果有映射则使用映射后的名称）
    final actualFieldName = fieldMapping[fieldName] ?? fieldName;

    // 检查字段是否在可编辑列表中
    bool isEditable = editableFields.contains(actualFieldName);
    print(
        '🔍 字段 $fieldName${fieldName != actualFieldName ? " (映射为: $actualFieldName)" : ""}: ${isEditable ? "可编辑" : "禁用"} (列表: $editableFields)');
    return isEditable;
  }

  /// 加载初始数据（编辑模式）
  void _loadInitialData(Map<String, dynamic> data) {
    setState(() {
      // 第一步：基本信息
      _shopNameController.text = data['restaurant_name'] ?? '';
      _shopAddressController.text =
          data['full_address'] ?? data['detailed_address'] ?? ''; // 🆕 兼容两种字段名
      _contactNameController.text = data['contact_person'] ?? '';
      _contactPhoneController.text = data['contact_phone'] ?? '';
      _shopPhoneController.text = data['shop_phone'] ?? '';
      _avgPriceController.text = data['average_price']?.toString() ?? '';
      _shopAreaController.text = data['area']?.toString() ?? '';

      // 🐛 调试输出加载的数据
      print('📝 加载数据 - 餐厅名称: ${_shopNameController.text}');
      print('📝 加载数据 - 店铺地址: ${_shopAddressController.text}');
      print('📝 加载数据 - 联系人: ${_contactNameController.text}');

      // 🐛 调试：查看后端返回的类型数据
      print('📋 restaurant_types: ${data['restaurant_types']}');
      print('📋 additional_categories: ${data['additional_categories']}');
      print('📋 cuisine_type: ${data['cuisine_type']}');

      // 反向映射餐厅类型
      // 从 restaurant_types 数组中解析主类型和附加类型
      final restaurantTypes = data['restaurant_types'] as List<dynamic>?;
      if (restaurantTypes != null && restaurantTypes.isNotEmpty) {
        print('📝 解析 restaurant_types 数组: $restaurantTypes');
        // 第一个为主类型
        _selectedCategory =
            _reverseMapRestaurantType(restaurantTypes[0] as String?);
        print('📝 主类型: $_selectedCategory (${restaurantTypes[0]})');
        // 剩余的为附加类型
        if (restaurantTypes.length > 1) {
          _selectedAdditionalCategories = restaurantTypes
              .skip(1)
              .map((type) => _reverseMapTypeToCategory(type as String))
              .where((category) => category != null)
              .cast<String>()
              .toList();
          print('📝 附加类型: $_selectedAdditionalCategories');
        }
      } else {
        print('⚠️ restaurant_types 为空，尝试兼容旧数据');
        // 兼容旧数据：如果没有 restaurant_types，尝试读取 restaurant_type
        _selectedCategory = _reverseMapRestaurantType(data['restaurant_type']);
      }

      // 如果有 additional_categories 字段，直接使用（UI展示用）
      if (data['additional_categories'] != null) {
        _selectedAdditionalCategories =
            List<String>.from(data['additional_categories']);
        print('📝 直接使用 additional_categories: $_selectedAdditionalCategories');
      }

      _selectedCuisine = data['cuisine_type'];
      _selectedPrefabricatedType =
          _reverseMapPrefabricatedType(data['prefabricated_type']);

      print('📝 最终加载 - 经营菜系: $_selectedCuisine');
      print('📝 最终加载 - 餐厅分类: $_selectedCategory');
      print('📝 最终加载 - 附加分类: $_selectedAdditionalCategories');
      print('📝 最终加载 - 预制菜类型: $_selectedPrefabricatedType');

      // 🔄 加载非预制菜证明视频URL（使用测试图片替换占位URL）
      if (data['non_prefabricated_proof_video'] != null &&
          data['non_prefabricated_proof_video'].toString().isNotEmpty) {
        _uploadedFileUrls['non_prefab_video'] = _getDisplayImageUrl(
            data['non_prefabricated_proof_video'], 'non_prefab_video');
        print('✅ 已加载非预制菜证明视频URL: ${_uploadedFileUrls['non_prefab_video']}');
      }

      // 米其林星级
      _selectedMichelinLevel = data['michelin_star_level'];

      // 当地老字号美食字段
      _operatingYearsController.text =
          data['local_food_years']?.toString() ?? '';
      _hasChangedName = data['has_changed_name'] ?? false;
      _nameChangeDescController.text = data['name_change_description'] ?? '';
      _hasRelocated = data['has_relocated'] ?? false;
      _relocationDescController.text = data['relocation_description'] ?? '';

      // 第二步：营业执照
      _creditCodeController.text =
          data['business_license_number']?.toString() ?? '';
      // 🔄 始终加载已上传的营业执照图片URL（使用测试图片替换占位URL）
      if (data['business_license_image'] != null &&
          data['business_license_image'].toString().isNotEmpty) {
        _uploadedFileUrls['business_license'] = _getDisplayImageUrl(
            data['business_license_image'], 'business_license');
        print('✅ 已加载营业执照URL: ${_uploadedFileUrls['business_license']}');
      }

      // 第三步：身份信息
      _isApplicantMatchLicense = data['is_applicant_legal_person'] ?? true;
      // 🔄 始终加载已上传的身份证图片URL（使用测试图片替换占位URL）
      if (data['legal_person_id_front'] != null &&
          data['legal_person_id_front'].toString().isNotEmpty) {
        _uploadedFileUrls['id_card_front'] =
            _getDisplayImageUrl(data['legal_person_id_front'], 'id_card_front');
        print('✅ 已加载身份证正面URL: ${_uploadedFileUrls['id_card_front']}');
      }

      if (data['legal_person_id_back'] != null &&
          data['legal_person_id_back'].toString().isNotEmpty) {
        _uploadedFileUrls['id_card_back'] =
            _getDisplayImageUrl(data['legal_person_id_back'], 'id_card_back');
        print('✅ 已加载身份证反面URL: ${_uploadedFileUrls['id_card_back']}');
      }

      if (data['legal_person_id_hand'] != null &&
          data['legal_person_id_hand'].toString().isNotEmpty) {
        _uploadedFileUrls['id_card_hand'] =
            _getDisplayImageUrl(data['legal_person_id_hand'], 'id_card_hand');
        print('✅ 已加载手持身份证URL: ${_uploadedFileUrls['id_card_hand']}');
      }

      if (data['authorization_letter'] != null &&
          data['authorization_letter'].toString().isNotEmpty) {
        _uploadedFileUrls['authorization_letter'] = _getDisplayImageUrl(
            data['authorization_letter'], 'authorization_letter');
        print('✅ 已加载授权委托书URL: ${_uploadedFileUrls['authorization_letter']}');
      }

      print('📦 _uploadedFileUrls: $_uploadedFileUrls');

      // 第四步：食品许可证
      _foodLicenseNumberController.text =
          data['food_license_number']?.toString() ?? '';
      // 🔄 始终加载已上传的食品许可证图片URL（使用测试图片替换占位URL）
      if (data['food_license_image'] != null &&
          data['food_license_image'].toString().isNotEmpty) {
        _uploadedFileUrls['food_license'] =
            _getDisplayImageUrl(data['food_license_image'], 'food_license');
        print('✅ 已加载食品许可证URL: ${_uploadedFileUrls['food_license']}');
      }

      // 🔄 第五步：店铺实景图 - 始终加载已上传的图片/视频URL（无论字段是否可编辑）
      // 🐛 调试：打印后端返回的图片列表数据
      print('🖼️ storefront_images_list: ${data['storefront_images_list']}');
      print('🖼️ interior_media_list: ${data['interior_media_list']}');
      print('🖼️ surrounding_media_list: ${data['surrounding_media_list']}');
      print(
          '🖼️ historical_trace_images_list: ${data['historical_trace_images_list']}');

      // 历史痕迹照片（使用测试图片替换占位URL）
      if (data['historical_trace_images_list'] != null) {
        final historicalImages =
            data['historical_trace_images_list'] as List<dynamic>?;
        if (historicalImages != null && historicalImages.isNotEmpty) {
          for (int i = 0; i < historicalImages.length; i++) {
            final url = historicalImages[i].toString();
            if (url.isNotEmpty) {
              _uploadedFileUrls['historical_$i'] =
                  _getDisplayImageUrl(url, 'historical');
            }
          }
          print('✅ 已加载 ${historicalImages.length} 张历史痕迹照片');
        }
      }

      // 门牌照（使用测试图片替换占位URL）
      if (data['storefront_images_list'] != null) {
        final storefrontImages =
            data['storefront_images_list'] as List<dynamic>?;
        if (storefrontImages != null && storefrontImages.isNotEmpty) {
          for (int i = 0; i < storefrontImages.length; i++) {
            final url = storefrontImages[i].toString();
            if (url.isNotEmpty) {
              _uploadedFileUrls['storefront_$i'] =
                  _getDisplayImageUrl(url, 'storefront');
            }
          }
          print('✅ 已加载 ${storefrontImages.length} 张门牌照');
        }
      }

      // 店铺环境媒体（使用测试图片替换占位URL）
      if (data['interior_media_list'] != null) {
        final interiorMedia = data['interior_media_list'] as List<dynamic>?;
        if (interiorMedia != null && interiorMedia.isNotEmpty) {
          for (int i = 0; i < interiorMedia.length; i++) {
            final mediaItem = interiorMedia[i];
            String url = '';
            if (mediaItem is Map) {
              url = mediaItem['url']?.toString() ?? '';
            } else {
              url = mediaItem.toString();
            }
            if (url.isNotEmpty) {
              _uploadedFileUrls['interior_$i'] =
                  _getDisplayImageUrl(url, 'interior');
            }
          }
          print('✅ 已加载 ${interiorMedia.length} 个店铺环境媒体');
        }
      }

      // 周边环境媒体（使用测试图片替换占位URL）
      if (data['surrounding_media_list'] != null) {
        final surroundingMedia =
            data['surrounding_media_list'] as List<dynamic>?;
        if (surroundingMedia != null && surroundingMedia.isNotEmpty) {
          for (int i = 0; i < surroundingMedia.length; i++) {
            final mediaItem = surroundingMedia[i];
            String url = '';
            if (mediaItem is Map) {
              url = mediaItem['url']?.toString() ?? '';
            } else {
              url = mediaItem.toString();
            }
            if (url.isNotEmpty) {
              _uploadedFileUrls['surrounding_$i'] =
                  _getDisplayImageUrl(url, 'surrounding');
            }
          }
          print('✅ 已加载 ${surroundingMedia.length} 个周边环境媒体');
        }
      }

      // 第六步：银行信息
      _accountNameController.text = data['bank_account_name']?.toString() ?? '';
      _selectedBank = data['bank_name'];
      _bankCardNumberController.text =
          data['bank_account_number']?.toString() ?? '';
      _bankBranchController.text = data['bank_branch']?.toString() ?? '';

      // 第七步：电子合同
      _agreedToContract = data['contract_agreed'] ?? false;
    });
  }

  /// 反向映射餐厅类型（后端值 → 前端中文）
  String? _reverseMapRestaurantType(String? backendValue) {
    const map = {
      'normalrestaurant': '餐厅',
      'michelinrestaurants': '米其林',
      'fastfoodrestaurant': '简餐',
      'banquetrestaurant': '宴席酒楼',
      'localfoodrestaurant': '当地老字号美食',
      // 'outdoorsrestaurant': '户外特色餐饮',
      'nightsnackrestaurant': '夜宵美食',
    };
    return map[backendValue];
  }

  /// 反向映射餐厅类型到附加分类标签（model名称 → 中文标签）
  String? _reverseMapTypeToCategory(String modelName) {
    const map = {
      'localfoodrestaurant': '老字号美食',
      // 'outdoorsrestaurant': '户外',
      'nightsnackrestaurant': '深夜美食',
      'banquetrestaurant': '酒楼',
    };
    return map[modelName];
  }

  /// 反向映射预制菜类型（后端值 → 前端中文）
  String? _reverseMapPrefabricatedType(String? backendValue) {
    const map = {
      // 'prefabricated': '预制菜',
      // 'mixed': '混合预制菜',
      'non_prefabricated': '非预制菜',
      'not_display': '不显示',
    };
    return map[backendValue];
  }

  /// 滚动到指定的组件位置
  void _scrollToKey(GlobalKey key) {
    // 延迟执行，确保组件已经渲染
    Future.delayed(const Duration(milliseconds: 300), () {
      final context = key.currentContext;
      if (context != null) {
        Scrollable.ensureVisible(
          context,
          duration: const Duration(milliseconds: 500),
          curve: Curves.easeInOut,
          alignment: 0.2, // 组件显示在屏幕的20%位置（靠上）
        );
      }
    });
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
            child: _isLoadingData
                // 🔧 加载数据时显示加载指示器
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        CircularProgressIndicator(
                          color: const Color(0xFFFF6B35),
                        ),
                        SizedBox(height: 16.h),
                        Text(
                          '正在加载数据...',
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  )
                : SingleChildScrollView(
                    controller: _scrollController,
                    padding:
                        EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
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
                              color:
                                  isCurrent ? Colors.white : Colors.grey[600],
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
                      color: isCompleted
                          ? const Color(0xFFFF6B35)
                          : Colors.grey[300],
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
          fieldName: 'restaurant_name',
          isRequired: true,
        ),

        // 店铺地址（点击打开地图选址）
        _buildLocationPickerField(
          label: '店铺地址',
          controller: _shopAddressController,
          hintText: '点击选择店铺地址',
          helperText: '精确到楼栋、街道门牌',
          fieldName: 'detailed_address',
          isRequired: true,
        ),

        // 联系人姓名
        _buildInputField(
          label: '联系人姓名',
          controller: _contactNameController,
          hintText: '请输入联系人姓名',
          fieldName: 'contact_person',
          isRequired: true,
        ),

        // 联系人手机号
        _buildInputField(
          label: '联系人手机号',
          controller: _contactPhoneController,
          hintText: '请输入联系人手机号',
          fieldName: 'contact_phone',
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
          fieldName: 'shop_phone',
          keyboardType: TextInputType.phone,
        ),

        SizedBox(height: 8.h),

        // 经营菜系
        _buildDropdownField(
          label: '经营菜系',
          value: _selectedCuisine,
          hintText: '请选择经营菜系',
          fieldName: 'cuisine_type', // 🆕 添加字段名
          items: [
            '川菜',
            '粤菜',
            '湘菜',
            '鲁菜',
            '苏菜',
            '浙菜',
            '闽菜',
            '徽菜',
            '东北菜',
            '西北菜',
            '清真菜',
            '西餐',
            '日料',
            '韩餐',
            '东南亚菜',
            '烧烤',
            '火锅',
            '快餐',
            '小吃',
            '其他'
          ],
          onChanged: (value) {
            setState(() => _selectedCuisine = value);
          },
          isRequired: true,
        ),

        // 餐厅分类（单选）
        _buildDropdownField(
          label: '餐厅分类',
          value: _selectedCategory,
          hintText: '请选择餐厅分类',
          fieldName: 'restaurant_types', // 🆕 添加字段名
          items: ['餐厅', '米其林', '简餐'],
          onChanged: (value) {
            setState(() {
              _selectedCategory = value;
              // 如果选择"米其林"，滚动到米其林星级位置
              if (value == '米其林') {
                _scrollToKey(_michelinLevelKey);
              }
            });
          },
          isRequired: true,
        ),

        SizedBox(height: 20.h),

        // 餐厅附加分类（多选）
        _buildMultiSelectField(
          label: '餐厅附加分类（可多选）',
          selectedItems: _selectedAdditionalCategories,
          items: [/* '户外', */ '深夜美食', '酒楼'],
          fieldName: 'additional_categories', // 🆕 添加字段名
          onChanged: (value) {
            setState(() {
              if (_selectedAdditionalCategories.contains(value)) {
                _selectedAdditionalCategories.remove(value);
              } else {
                _selectedAdditionalCategories.add(value);
                // 如果添加了"老字号美食"，滚动到历史痕迹照片位置
                if (value == '老字号美食') {
                  _scrollToKey(_historicalTracesKey);
                }
              }
            });
          },
          isRequired: false,
        ),

        // SizedBox(height: 20.h),
        //
        // // 预制菜类型
        // _buildDropdownField(
        //   label: '预制菜类型',
        //   value: _selectedPrefabricatedType,
        //   hintText: '请选择预制菜使用情况',
        //   fieldName: 'prefabricated_type', // 🆕 添加字段名
        //   items: ['不显示', '非预制菜'],
        //   onChanged: (value) {
        //     setState(() {
        //       _selectedPrefabricatedType = value;
        //       // 切换选项时清除视频
        //       if (value != '非预制菜') {
        //         _nonPrefabricatedVideoProof = null;
        //       }
        //     });
        //   },
        //   isRequired: true,
        // ),
        //
        // // 如果选择"非预制菜"，显示视频上传
        // if (_selectedPrefabricatedType == '非预制菜') ...[
        //   SizedBox(height: 12.h),
        //   _buildVideoUploadCard(
        //     title: '非预制菜证明视频',
        //     description: '请上传制作过程视频，证明未使用预制菜',
        //     video: _nonPrefabricatedVideoProof,
        //     onTap: () => _pickVideo((file) {
        //       setState(() => _nonPrefabricatedVideoProof = file);
        //     }),
        //     isRequired: true,
        //   ),
        // ],

        // 人均价格
        _buildInputField(
          label: '人均价格',
          controller: _avgPriceController,
          hintText: '请输入人均消费价格',
          helperText: '单位：元',
          fieldName: 'average_price', // 🆕 添加字段名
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
          fieldName: 'area', // 🆕 添加字段名
          keyboardType: TextInputType.number,
          inputFormatters: [
            FilteringTextInputFormatter.digitsOnly,
          ],
          isRequired: true,
        ),

        // 根据餐厅分类显示不同的额外字段
        if (_selectedCategory == '米其林') ...[
          SizedBox(height: 8.h),
          // 米其林星级选择
          Container(
            key: _michelinLevelKey,
            child: _buildDropdownField(
              label: '米其林星级',
              value: _selectedMichelinLevel,
              hintText: '请选择米其林星级',
              fieldName: 'michelin_star_level',
              items: ['米其林一星', '米其林二星', '米其林三星', '必比登推荐', '米其林指南入选餐厅', '绿星'],
              onChanged: (value) {
                setState(() => _selectedMichelinLevel = value);
              },
              isRequired: true,
            ),
          ),
        ],

        if (_selectedAdditionalCategories.contains('老字号美食')) ...[
          SizedBox(height: 8.h),

          // 经营年限
          _buildInputField(
            label: '经营年限',
            controller: _operatingYearsController,
            hintText: '请输入经营年限',
            helperText: '单位：年',
            fieldName: 'local_food_years',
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
            fieldName: 'has_changed_name',
            items: ['是', '否'],
            onChanged: (value) {
              setState(() {
                _hasChangedName = value == '是';
                if (!_hasChangedName) {
                  _nameChangeDescController.clear();
                } else {
                  // 选择"是"时，滚动到更换店名简述位置
                  _scrollToKey(_nameChangeDescKey);
                }
              });
            },
            isRequired: false,
          ),

          // 如果更换过店名，显示简述输入框
          if (_hasChangedName) ...[
            Container(
              key: _nameChangeDescKey,
              child: _buildInputField(
                label: '更换店名简述',
                controller: _nameChangeDescController,
                hintText: '请简述更换店名的原因和时间',
                helperText: '例如：2010年从"老王餐厅"改为现名',
                fieldName: 'name_change_description',
                maxLines: 3,
                isRequired: true,
              ),
            ),
          ],

          // 是否搬迁位置
          _buildDropdownField(
            label: '是否搬迁位置',
            value: _hasRelocated ? '是' : '否',
            hintText: '请选择是否搬迁位置',
            fieldName: 'has_relocated',
            items: ['是', '否'],
            onChanged: (value) {
              setState(() {
                _hasRelocated = value == '是';
                if (!_hasRelocated) {
                  _relocationDescController.clear();
                } else {
                  // 选择"是"时，滚动到搬迁位置简述位置
                  _scrollToKey(_relocationDescKey);
                }
              });
            },
            isRequired: false,
          ),

          // 如果搬迁过位置，显示简述输入框
          if (_hasRelocated) ...[
            Container(
              key: _relocationDescKey,
              child: _buildInputField(
                label: '搬迁位置简述',
                controller: _relocationDescController,
                hintText: '请简述搬迁的原因、时间和新旧地址',
                helperText: '例如：2015年从老城区搬迁至新区，原址拆迁',
                fieldName: 'relocation_description',
                maxLines: 3,
                isRequired: true,
              ),
            ),
          ],

          // 历史痕迹照片（最多9张）
          Container(
            key: _historicalTracesKey,
            child: _buildScrollableImagesUpload(
              title: '历史痕迹照片',
              description: '上传能体现餐厅历史老字号的照片，如老照片、奖状、报道等（至少1张，最多9张）',
              images: _historicalTraceImages,
              maxCount: 9,
              uploadedUrlsPrefix: 'historical_', // 🆕 传递已上传图片的URL前缀
              fieldName: 'historical_trace_images', // 🆕 用于检查是否可编辑
              onAddImage: () async {
                if (_historicalTraceImages.length >= 9) {
                  Fluttertoast.showToast(msg: '历史痕迹照片最多上传9张');
                  return;
                }
                await _pickImage((file) {
                  if (file != null) {
                    setState(() => _historicalTraceImages.add(file));
                  }
                });
              },
              onRemove: (index) {
                setState(() => _historicalTraceImages.removeAt(index));
              },
              isRequired: true,
            ),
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
          fieldName: 'business_license_image', // 🆕 添加字段名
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
          fieldName: 'business_license_number',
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
          fieldName: 'id_card_front', // 🆕 添加字段名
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
          fieldName: 'id_card_back', // 🆕 添加字段名
          image: _idCardBackImage,
          onTap: () => _pickImage((file) {
            setState(() => _idCardBackImage = file);
          }),
          isRequired: true,
        ),

        SizedBox(height: 20.h),

        // 申请人是否与营业执照一致
        _buildDropdownField(
          label: '申请人是否与营业执照法人一致',
          value: _isApplicantMatchLicense ? '是' : '否',
          hintText: '请选择',
          fieldName: 'is_applicant_legal_person',
          items: ['是', '否'],
          onChanged: (value) {
            setState(() {
              _isApplicantMatchLicense = value == '是';
              if (_isApplicantMatchLicense) {
                _authorizationLetterImage = null;
              } else {
                // 选择"否"时，滚动到授权委托书位置
                _scrollToKey(_authorizationLetterKey);
              }
            });
          },
          isRequired: true,
        ),

        // 如果不一致，需要上传授权书
        if (!_isApplicantMatchLicense) ...[
          Container(
            key: _authorizationLetterKey,
            child: _buildImageUploadCard(
              title: '授权委托书',
              description: '由营业执照法人签署的授权委托书，需加盖公章',
              fieldName: 'authorization_letter', // 🆕 添加字段名
              image: _authorizationLetterImage,
              onTap: () => _pickImage((file) {
                setState(() => _authorizationLetterImage = file);
              }),
              isRequired: true,
            ),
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
        _buildStepTitle('食品经营许可证', '请上传有效期内的食品经营许可证'),

        // 食品许可证照片
        _buildImageUploadCard(
          title: '食品经营许可证照片',
          fieldName: 'food_license_image', // 🆕 添加字段名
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
          fieldName: 'food_license_number', // 🆕 添加字段名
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
        _buildStepTitle('店铺实景图', '请上传店铺真实照片或视频，有助于提高审核通过率'),

        // 门牌照（1-3张）
        _buildImageOnlyUpload(
          title: '门牌照',
          description: '店铺外观照片，需清晰显示店名招牌（至少1张，最多3张）',
          images: _storeFrontImages,
          maxCount: 3,
          uploadedUrlsPrefix: 'storefront_', // 🆕
          fieldName: 'storefront_images', // 🆕
          onAddImage: () async {
            if (_storeFrontImages.length >= 3) {
              Fluttertoast.showToast(msg: '门牌照最多上传3张');
              return;
            }
            await _pickImage((file) {
              if (file != null) {
                setState(() => _storeFrontImages.add(file));
              }
            });
          },
          onRemove: (index) {
            setState(() => _storeFrontImages.removeAt(index));
          },
          isRequired: true,
        ),

        SizedBox(height: 20.h),

        // 店铺环境（照片+视频，最多3个）
        _buildMixedMediaUpload(
          title: '店铺环境',
          description: '店铺内部整体环境，可上传照片和视频（至少1个，最多3个）',
          mediaFiles: _storeInteriorMedia,
          maxCount: 3,
          uploadedUrlsPrefix: 'interior_', // 🆕
          fieldName: 'interior_media', // 🆕
          onAddImage: () async {
            if (_storeInteriorMedia.length >= 3) {
              Fluttertoast.showToast(msg: '最多上传3个文件');
              return;
            }
            await _pickImage((file) {
              if (file != null) {
                setState(() => _storeInteriorMedia.add(file));
              }
            });
          },
          onAddVideo: () async {
            if (_storeInteriorMedia.length >= 3) {
              Fluttertoast.showToast(msg: '最多上传3个文件');
              return;
            }
            await _pickVideo((file) {
              if (file != null) {
                setState(() => _storeInteriorMedia.add(file));
              }
            });
          },
          onRemove: (index) {
            setState(() => _storeInteriorMedia.removeAt(index));
          },
          isRequired: true,
        ),

        SizedBox(height: 20.h),

        // 周边环境（照片+视频，最多3个）
        _buildMixedMediaUpload(
          title: '周边环境',
          description: '店铺周边街道、建筑等环境，可上传照片和视频（至少1个，最多3个）',
          mediaFiles: _storeSurroundingMedia,
          maxCount: 3,
          uploadedUrlsPrefix: 'surrounding_', // 🆕
          fieldName: 'surrounding_media', // 🆕
          onAddImage: () async {
            if (_storeSurroundingMedia.length >= 3) {
              Fluttertoast.showToast(msg: '最多上传3个文件');
              return;
            }
            await _pickImage((file) {
              if (file != null) {
                setState(() => _storeSurroundingMedia.add(file));
              }
            });
          },
          onAddVideo: () async {
            if (_storeSurroundingMedia.length >= 3) {
              Fluttertoast.showToast(msg: '最多上传3个文件');
              return;
            }
            await _pickVideo((file) {
              if (file != null) {
                setState(() => _storeSurroundingMedia.add(file));
              }
            });
          },
          onRemove: (index) {
            setState(() => _storeSurroundingMedia.removeAt(index));
          },
          isRequired: true,
        ),
      ],
    );
  }

  // 第六步：银行卡信息
  Widget _buildStep6BankInfo() {
    final List<String> banks = [
      '中国工商银行',
      '中国建设银行',
      '招商银行',
      '交通银行',
      '中国农业银行',
      '中国银行',
      '中国邮政储蓄银行',
      '兴业银行',
      '中信银行',
      '中国光大银行',
      '华夏银行',
      '中国民生银行',
      '广发银行',
      '平安银行',
      '浦发银行',
      '北京银行',
      '上海银行',
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepTitle('结算银行卡信息', '请填写用于结算收款的银行卡信息'),

        // 开户名
        _buildInputField(
          label: '开户名',
          controller: _accountNameController,
          hintText: '请输入银行卡开户名',
          fieldName: 'bank_account_name',
          isRequired: true,
        ),

        SizedBox(height: 20.h),

        // 开户银行
        _buildDropdownField(
          label: '开户银行',
          value: _selectedBank,
          hintText: '请选择开户银行',
          fieldName: 'bank_name',
          items: banks,
          onChanged: (value) {
            setState(() => _selectedBank = value);
          },
          isRequired: true,
        ),

        SizedBox(height: 20.h),

        // 银行卡号
        _buildInputField(
          label: '银行卡号',
          controller: _bankCardNumberController,
          hintText: '请输入银行卡号',
          fieldName: 'bank_account_number',
          keyboardType: TextInputType.number,
          isRequired: true,
        ),

        SizedBox(height: 20.h),

        // 开户行支行
        _buildInputField(
          label: '开户行支行',
          controller: _bankBranchController,
          hintText: '例如：XX市XX区XX支行',
          fieldName: 'bank_branch',
          isRequired: true,
        ),

        SizedBox(height: 16.h),

        // 提示信息
        Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35).withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(
              color: const Color(0xFFFF6B35).withOpacity(0.3),
              width: 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                color: const Color(0xFFFF6B35),
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '请确保银行卡信息准确无误，该卡将用于平台订单结算收款。',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: const Color(0xFFFF6B35),
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 第七步：电子合同
  Widget _buildStep7Contract() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildStepTitle('签署电子合同', '请仔细阅读并同意以下合作协议'),

        // 合同内容区域
        Container(
          height: 400.h,
          padding: EdgeInsets.all(16.w),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12.r),
            border: Border.all(
              color: Colors.grey[300]!,
              width: 1,
            ),
          ),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 合同标题
                Center(
                  child: Text(
                    '星食商家入驻合作协议',
                    style: TextStyle(
                      fontSize: 18.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),
                SizedBox(height: 20.h),

                // 合同内容
                _buildContractSection(
                  '一、协议双方',
                  '甲方：星食平台（以下简称"平台"）\n'
                      '乙方：商家（入驻商户）\n\n'
                      '根据《中华人民共和国合同法》及相关法律法规，甲乙双方本着平等、自愿、诚实信用的原则，就商家入驻平台事宜达成如下协议：',
                ),

                _buildContractSection(
                  '二、服务内容',
                  '1. 平台为商家提供线上店铺展示、订单管理、配送服务等功能；\n'
                      '2. 商家需按照平台规范提供真实、准确的商品信息；\n'
                      '3. 商家需确保食品安全，具备合法经营资质；\n'
                      '4. 平台有权对商家经营行为进行监督管理。',
                ),

                _buildContractSection(
                  '三、费用与结算',
                  '1. 平台服务费：按订单金额的5%-8%收取（具体费率以实际签约为准）；\n'
                      '2. 结算周期：每月1日结算上月订单款项；\n'
                      '3. 结算方式：款项将打入商家提供的银行账户；\n'
                      '4. 商家需自行承担相关税费。',
                ),

                _buildContractSection(
                  '四、商家权利与义务',
                  '权利：\n'
                      '1. 享有平台提供的各项服务功能；\n'
                      '2. 自主设置商品价格和营业时间；\n'
                      '3. 查询订单数据和收益明细。\n\n'
                      '义务：\n'
                      '1. 遵守平台规则，诚信经营；\n'
                      '2. 保证食品安全和质量；\n'
                      '3. 及时处理订单，保证配送时效；\n'
                      '4. 妥善处理用户投诉和售后问题。',
                ),

                _buildContractSection(
                  '五、违约责任',
                  '1. 商家提供虚假信息的，平台有权终止合作；\n'
                      '2. 商家违反食品安全法规的，需承担相应法律责任；\n'
                      '3. 商家恶意刷单、虚假交易的，平台有权扣除违规所得并处罚款；\n'
                      '4. 任何一方违约，需向对方支付违约金。',
                ),

                _buildContractSection(
                  '六、协议终止',
                  '1. 双方协商一致可终止协议；\n'
                      '2. 商家可提前30天书面通知平台终止合作；\n'
                      '3. 平台发现商家严重违规可立即终止合作；\n'
                      '4. 协议终止后，双方需完成所有订单结算。',
                ),

                _buildContractSection(
                  '七、其他约定',
                  '1. 本协议未尽事宜，双方可另行协商；\n'
                      '2. 本协议自双方签署之日起生效；\n'
                      '3. 本协议一式两份，双方各执一份；\n'
                      '4. 如有争议，双方应友好协商解决，协商不成可向平台所在地法院起诉。',
                ),

                SizedBox(height: 20.h),

                // 签署时间
                Text(
                  '签署时间：${DateTime.now().year}年${DateTime.now().month}月${DateTime.now().day}日',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ],
            ),
          ),
        ),

        SizedBox(height: 20.h),

        // 同意勾选
        InkWell(
          onTap: () {
            setState(() => _agreedToContract = !_agreedToContract);
          },
          child: Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: _agreedToContract
                  ? const Color(0xFFFF6B35).withOpacity(0.1)
                  : Colors.grey[50],
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(
                color: _agreedToContract
                    ? const Color(0xFFFF6B35)
                    : Colors.grey[300]!,
                width: 1.5,
              ),
            ),
            child: Row(
              children: [
                Icon(
                  _agreedToContract
                      ? Icons.check_box
                      : Icons.check_box_outline_blank,
                  color: _agreedToContract
                      ? const Color(0xFFFF6B35)
                      : Colors.grey[400],
                  size: 24.sp,
                ),
                SizedBox(width: 12.w),
                Expanded(
                  child: RichText(
                    text: TextSpan(
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: Colors.black87,
                        height: 1.5,
                      ),
                      children: [
                        TextSpan(text: '我已阅读并同意'),
                        TextSpan(
                          text: '《星食商家入驻合作协议》',
                          style: TextStyle(
                            color: const Color(0xFFFF6B35),
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        TextSpan(text: '的所有条款'),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        SizedBox(height: 16.h),

        // 提示信息
        Container(
          padding: EdgeInsets.all(12.w),
          decoration: BoxDecoration(
            color: Colors.blue[50],
            borderRadius: BorderRadius.circular(8.r),
            border: Border.all(
              color: Colors.blue[200]!,
              width: 1,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.info_outline,
                color: Colors.blue[700],
                size: 20.sp,
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  '签署电子合同即表示您同意遵守平台规则，享有相应权利并承担相应义务。请仔细阅读合同条款。',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.blue[700],
                    height: 1.5,
                  ),
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // 合同章节组件
  Widget _buildContractSection(String title, String content) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: 15.sp,
              fontWeight: FontWeight.bold,
              color: Colors.black87,
            ),
          ),
          SizedBox(height: 8.h),
          Text(
            content,
            style: TextStyle(
              fontSize: 13.sp,
              color: Colors.black87,
              height: 1.6,
            ),
          ),
        ],
      ),
    );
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

  // 选择视频
  Future<void> _pickVideo(Function(File?) onVideoSelected) async {
    try {
      final XFile? video = await _picker.pickVideo(
        source: ImageSource.gallery,
        maxDuration: const Duration(minutes: 3), // 最长3分钟
      );

      if (video != null) {
        final file = File(video.path);
        // 检查文件大小（限制100MB）
        final fileSize = await file.length();
        if (fileSize > 100 * 1024 * 1024) {
          Fluttertoast.showToast(msg: '视频文件过大，请选择小于100MB的视频');
          return;
        }
        onVideoSelected(file);
        Fluttertoast.showToast(msg: '视频选择成功');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '选择视频失败：$e');
    }
  }

  // 图片上传卡片
  Widget _buildImageUploadCard({
    required String title,
    String? description,
    String? fieldName, // 🆕 字段名称，用于判断是否可编辑
    required File? image,
    required VoidCallback onTap,
    bool isRequired = false,
  }) {
    // 🆕 判断字段是否可编辑
    final bool isEditable = fieldName == null || _isFieldEditable(fieldName);
    final bool isDisabled = !isEditable;

    // 🆕 检查是否有已上传的URL（用于显示已审核通过的图片）
    String? uploadedImageUrl;
    if (fieldName != null) {
      // 字段名到 _uploadedFileUrls key 的映射
      final Map<String, String> fieldToKeyMap = {
        'business_license_image': 'business_license',
        'id_card_front': 'id_card_front',
        'legal_person_id_front': 'id_card_front',
        'id_card_back': 'id_card_back',
        'legal_person_id_back': 'id_card_back',
        'authorization_letter': 'authorization_letter',
        'food_license_image': 'food_license',
      };
      final urlKey = fieldToKeyMap[fieldName] ?? fieldName;
      uploadedImageUrl = _uploadedFileUrls[urlKey];
    }

    // 判断是否有图片可显示（本地文件或已上传的URL）
    final bool hasImage = image != null ||
        (uploadedImageUrl != null && uploadedImageUrl.isNotEmpty);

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
              // 🆕 已通过标记
              if (isDisabled)
                WidgetSpan(
                  child: Padding(
                    padding: EdgeInsets.only(left: 8.w),
                    child: Icon(
                      Icons.check_circle,
                      size: 16.sp,
                      color: Colors.green,
                    ),
                  ),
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
          onTap: isEditable ? onTap : null, // 🆕 禁用时不响应点击
          child: Container(
            width: double.infinity,
            height: 180.h,
            decoration: BoxDecoration(
              border: Border.all(
                color: isDisabled
                    ? Colors.green.shade200
                    : (!hasImage
                        ? Colors.grey[200]!
                        : const Color(0xFFFF6B35).withOpacity(0.5)),
                width: isDisabled ? 1 : (!hasImage ? 1.5 : 2),
              ),
              borderRadius: BorderRadius.circular(12),
              color: isDisabled
                  ? Color(0xFFF5F5F5)
                  : (!hasImage ? Colors.grey[50] : null), // 🆕 禁用时灰色背景
              boxShadow: hasImage
                  ? [
                      BoxShadow(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ]
                  : null,
            ),
            child: !hasImage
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
                        child: image != null
                            ? Image.file(
                                image,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                              )
                            : Image.network(
                                uploadedImageUrl!,
                                width: double.infinity,
                                height: double.infinity,
                                fit: BoxFit.cover,
                                errorBuilder: (context, error, stackTrace) {
                                  return Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.broken_image,
                                          size: 48.sp, color: Colors.grey),
                                      SizedBox(height: 8.h),
                                      Text('图片加载失败',
                                          style: TextStyle(
                                              fontSize: 12.sp,
                                              color: Colors.grey)),
                                    ],
                                  );
                                },
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                    child: CircularProgressIndicator(
                                      value:
                                          loadingProgress.expectedTotalBytes !=
                                                  null
                                              ? loadingProgress
                                                      .cumulativeBytesLoaded /
                                                  loadingProgress
                                                      .expectedTotalBytes!
                                              : null,
                                    ),
                                  );
                                },
                              ),
                      ),
                      if (isEditable)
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
                      // 🆕 当字段被锁定时，显示"已通过"角标
                      if (isDisabled)
                        Positioned(
                          top: 8.h,
                          right: 8.w,
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 8.w, vertical: 4.h),
                            decoration: BoxDecoration(
                              color: Colors.green,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.check_circle,
                                    size: 14.sp, color: Colors.white),
                                SizedBox(width: 4.w),
                                Text(
                                  '已通过',
                                  style: TextStyle(
                                      fontSize: 11.sp,
                                      color: Colors.white,
                                      fontWeight: FontWeight.w600),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
        ),
        // 🆕 显示状态提示
        SizedBox(height: 8.h),
        if (isDisabled)
          Text(
            '✓ 已审核通过',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.green,
              fontWeight: FontWeight.w500,
            ),
          )
        else if (isEditable && widget.isEdit && fieldName != null)
          Text(
            '⚠️ 请重新上传',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.orange,
              fontWeight: FontWeight.w500,
            ),
          ),
      ],
    );
  }

  // 横向滚动的多图片上传组件（用于历史痕迹照片等）
  Widget _buildScrollableImagesUpload({
    required String title,
    required String description,
    required List<File> images,
    required int maxCount,
    required VoidCallback onAddImage,
    required Function(int) onRemove,
    bool isRequired = false,
    String? uploadedUrlsPrefix, // 🆕 已上传图片URL的键前缀（如 'historical_'）
    String? fieldName, // 🆕 字段名，用于检查是否可编辑
  }) {
    // 每个图片的宽度（正方形）
    final double imageSize = 100.w;

    // 🆕 获取已上传的图片URL列表
    List<String> uploadedUrls = [];
    if (uploadedUrlsPrefix != null) {
      uploadedUrls = _uploadedFileUrls.keys
          .where((key) => key.startsWith(uploadedUrlsPrefix))
          .map((key) => _uploadedFileUrls[key]!)
          .where((url) => url.isNotEmpty)
          .toList();
    }

    // 总图片数量 = 本地文件 + 已上传的
    final totalCount = images.length + uploadedUrls.length;

    // 🆕 检查字段是否可编辑
    final isFieldEditable = fieldName == null || _isFieldEditable(fieldName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标题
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
        SizedBox(height: 6.h),
        Text(
          description,
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey[500],
          ),
        ),
        SizedBox(height: 12.h),

        // 横向滚动列表
        SizedBox(
          height: imageSize,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            itemCount: (isFieldEditable && totalCount < maxCount)
                ? totalCount + 1
                : totalCount,
            itemBuilder: (context, index) {
              // 🆕 先显示已上传的URL图片，再显示本地文件
              if (index < uploadedUrls.length) {
                // 已上传的URL图片（只读，不可删除）
                return Container(
                  width: imageSize,
                  height: imageSize,
                  margin: EdgeInsets.only(right: 8.w),
                  child: Stack(
                    children: [
                      // 图片
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: Container(
                          width: imageSize,
                          height: imageSize,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: isFieldEditable
                                  ? Colors.orange.withOpacity(0.5)
                                  : Colors.green.withOpacity(0.5),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6.r),
                            child: Image.network(
                              uploadedUrls[index],
                              fit: BoxFit.cover,
                              width: imageSize,
                              height: imageSize,
                              errorBuilder: (context, error, stackTrace) {
                                return Container(
                                  color: Colors.grey[200],
                                  child: Icon(Icons.broken_image,
                                      color: Colors.grey),
                                );
                              },
                              loadingBuilder:
                                  (context, child, loadingProgress) {
                                if (loadingProgress == null) return child;
                                return Center(
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2));
                              },
                            ),
                          ),
                        ),
                      ),
                      // 🆕 状态标识：根据字段是否可编辑显示不同状态
                      Positioned(
                        top: 4.h,
                        right: 4.w,
                        child: Container(
                          padding: EdgeInsets.all(4.w),
                          decoration: BoxDecoration(
                            color:
                                isFieldEditable ? Colors.orange : Colors.green,
                            borderRadius: BorderRadius.circular(4.r),
                          ),
                          child: Icon(
                              isFieldEditable ? Icons.warning : Icons.check,
                              size: 12.sp,
                              color: Colors.white),
                        ),
                      ),
                    ],
                  ),
                );
              } else if (index < totalCount) {
                // 本地文件图片（可删除）
                final localIndex = index - uploadedUrls.length;
                return Container(
                  width: imageSize,
                  height: imageSize,
                  margin: EdgeInsets.only(right: 8.w),
                  child: Stack(
                    children: [
                      // 图片
                      ClipRRect(
                        borderRadius: BorderRadius.circular(8.r),
                        child: Container(
                          width: imageSize,
                          height: imageSize,
                          decoration: BoxDecoration(
                            border: Border.all(
                              color: const Color(0xFFFF6B35).withOpacity(0.5),
                              width: 2,
                            ),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(6.r),
                            child: Image.file(
                              images[localIndex],
                              fit: BoxFit.cover,
                              width: imageSize,
                              height: imageSize,
                            ),
                          ),
                        ),
                      ),
                      // 删除按钮
                      Positioned(
                        top: 4.h,
                        right: 4.w,
                        child: GestureDetector(
                          onTap: () => onRemove(localIndex),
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
                  ),
                );
              } else {
                // 添加按钮（当未达到上限时显示）
                return GestureDetector(
                  onTap: onAddImage,
                  child: Container(
                    width: imageSize,
                    height: imageSize,
                    margin: EdgeInsets.only(right: 8.w),
                    decoration: BoxDecoration(
                      border: Border.all(
                        color: const Color(0xFFFF6B35),
                        width: 1.5,
                      ),
                      borderRadius: BorderRadius.circular(8.r),
                      color: const Color(0xFFFF6B35).withOpacity(0.05),
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.add_photo_alternate,
                          color: const Color(0xFFFF6B35),
                          size: 32.sp,
                        ),
                        SizedBox(height: 6.h),
                        Text(
                          '${images.length}/$maxCount',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: const Color(0xFFFF6B35),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }
            },
          ),
        ),

        // 🆕 如果字段需要修改，显示提示（审核不通过时）
        if (widget.isEdit && fieldName != null && isFieldEditable) ...[
          SizedBox(height: 8.h),
          Container(
            // padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            // decoration: BoxDecoration(
            //   color: Colors.orange.withOpacity(0.1),
            //   borderRadius: BorderRadius.circular(6.r),
            //   border: Border.all(color: Colors.orange.withOpacity(0.3), width: 1),
            // ),
            child: Row(
              children: [
                // Icon(Icons.warning_amber_rounded, color: Colors.orange[700], size: 16.sp),
                // SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    '⚠️请修改此项，重新上传照片',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.orange[800],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],

        SizedBox(height: 16.h),
      ],
    );
  }

  // 视频上传卡片
  Widget _buildVideoUploadCard({
    required String title,
    String? description,
    required File? video,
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
              color: Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(color: Colors.grey[300]!),
            ),
            child: video == null
                ? Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        Icons.video_library,
                        size: 48.sp,
                        color: Colors.grey[400],
                      ),
                      SizedBox(height: 8.h),
                      Text(
                        '点击上传视频',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[500],
                        ),
                      ),
                      // SizedBox(height: 4.h),
                      // Text(
                      //   '时长30秒-3分钟，大小不超过100MB',
                      //   style: TextStyle(
                      //     fontSize: 11.sp,
                      //     color: Colors.grey[400],
                      //   ),
                      // ),
                    ],
                  )
                : Stack(
                    children: [
                      // 视频缩略图占位
                      Center(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.play_circle_outline,
                              size: 64.sp,
                              color: const Color(0xFFFF6B35),
                            ),
                            SizedBox(height: 8.h),
                            Text(
                              '视频已选择',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.black87,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: 4.h),
                            Text(
                              video.path.split('/').last,
                              style: TextStyle(
                                fontSize: 11.sp,
                                color: Colors.grey[600],
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ],
                        ),
                      ),
                      // 重新选择按钮
                      Positioned(
                        top: 8.h,
                        right: 8.w,
                        child: Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 12.w, vertical: 6.h),
                          decoration: BoxDecoration(
                            color: Colors.black.withOpacity(0.6),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.edit,
                                color: Colors.white,
                                size: 16.sp,
                              ),
                              SizedBox(width: 4.w),
                              Text(
                                '重新选择',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 12.sp,
                                ),
                              ),
                            ],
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

  // 纯图片上传（横向平分布局）
  Widget _buildImageOnlyUpload({
    required String title,
    required String description,
    required List<File> images,
    required int maxCount,
    required VoidCallback onAddImage,
    required Function(int) onRemove,
    bool isRequired = false,
    String? uploadedUrlsPrefix, // 🆕 已上传图片URL的键前缀
    String? fieldName, // 🆕 字段名，用于检查是否可编辑
  }) {
    // 🆕 获取已上传的图片URL列表
    List<String> uploadedUrls = [];
    if (uploadedUrlsPrefix != null) {
      uploadedUrls = _uploadedFileUrls.keys
          .where((key) => key.startsWith(uploadedUrlsPrefix))
          .map((key) => _uploadedFileUrls[key]!)
          .where((url) => url.isNotEmpty)
          .toList();
    }

    // 总图片数量 = 本地文件 + 已上传的
    final totalCount = images.length + uploadedUrls.length;

    // 🆕 检查字段是否可编辑
    final isFieldEditable = fieldName == null || _isFieldEditable(fieldName);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标题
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
        SizedBox(height: 6.h),
        Text(
          description,
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey[500],
          ),
        ),
        SizedBox(height: 12.h),

        // 横向平分布局
        Row(
          children: List.generate(maxCount, (index) {
            // 🆕 先显示已上传的URL图片，再显示本地文件
            if (index < uploadedUrls.length) {
              // 已上传的URL图片（只读）
              return Expanded(
                child: Padding(
                  padding:
                      EdgeInsets.only(right: index < maxCount - 1 ? 8.w : 0),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8.r),
                          child: Container(
                            width: double.infinity,
                            height: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: Colors.green.withOpacity(0.5),
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6.r),
                              child: Image.network(
                                uploadedUrls[index],
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                                errorBuilder: (context, error, stackTrace) {
                                  return Container(
                                    color: Colors.grey[200],
                                    child: Icon(Icons.broken_image,
                                        color: Colors.grey),
                                  );
                                },
                                loadingBuilder:
                                    (context, child, loadingProgress) {
                                  if (loadingProgress == null) return child;
                                  return Center(
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2));
                                },
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4.h,
                          right: 4.w,
                          child: Container(
                            padding: EdgeInsets.all(4.w),
                            decoration: BoxDecoration(
                              color: Colors.green,
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Icon(Icons.check,
                                size: 12.sp, color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            } else if (index < totalCount) {
              // 本地文件图片（可删除）
              final localIndex = index - uploadedUrls.length;
              return Expanded(
                child: Padding(
                  padding:
                      EdgeInsets.only(right: index < maxCount - 1 ? 8.w : 0),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: [
                        ClipRRect(
                          borderRadius: BorderRadius.circular(8.r),
                          child: Container(
                            width: double.infinity,
                            height: double.infinity,
                            decoration: BoxDecoration(
                              border: Border.all(
                                color: const Color(0xFFFF6B35).withOpacity(0.5),
                                width: 2,
                              ),
                              borderRadius: BorderRadius.circular(8.r),
                            ),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(6.r),
                              child: Image.file(
                                images[localIndex],
                                fit: BoxFit.cover,
                                width: double.infinity,
                                height: double.infinity,
                              ),
                            ),
                          ),
                        ),
                        Positioned(
                          top: 4.h,
                          right: 4.w,
                          child: GestureDetector(
                            onTap: () => onRemove(localIndex),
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
                    ),
                  ),
                ),
              );
            } else if (index == totalCount && isFieldEditable) {
              // 添加按钮（仅在字段可编辑时显示）
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    left: index > 0 ? 8.w : 0,
                    right: index < maxCount - 1 ? 8.w : 0,
                  ),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: GestureDetector(
                      onTap: onAddImage,
                      child: Container(
                        width: double.infinity,
                        height: double.infinity,
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFFFF6B35),
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                          color: const Color(0xFFFF6B35).withOpacity(0.05),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_photo_alternate,
                              color: const Color(0xFFFF6B35),
                              size: 32.sp,
                            ),
                            SizedBox(height: 6.h),
                            Text(
                              '${images.length}/$maxCount',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: const Color(0xFFFF6B35),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            } else {
              // 空占位
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(left: 8.w),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: SizedBox(),
                  ),
                ),
              );
            }
          }),
        ),

        // 🆕 如果字段需要修改，显示提示（审核不通过时）
        if (widget.isEdit && fieldName != null && isFieldEditable) ...[
          SizedBox(height: 8.h),
          Container(
            // padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            // decoration: BoxDecoration(
            //   color: Colors.orange.withOpacity(0.1),
            //   borderRadius: BorderRadius.circular(6.r),
            //   border: Border.all(color: Colors.orange.withOpacity(0.3), width: 1),
            // ),
            child: Row(
              children: [
                // Icon(Icons.warning_amber_rounded, color: Colors.orange[700], size: 16.sp),
                // SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    '⚠️请修改此项，重新上传照片',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.orange[800],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 混合媒体上传（照片+视频，总数限制）
  Widget _buildMixedMediaUpload({
    required String title,
    required String description,
    required List<File> mediaFiles,
    required int maxCount,
    required VoidCallback onAddImage,
    required VoidCallback onAddVideo,
    required Function(int) onRemove,
    bool isRequired = false,
    String? uploadedUrlsPrefix, // 🆕 已上传媒体URL的键前缀
    String? fieldName, // 🆕 字段名，用于检查是否可编辑
  }) {
    // 🆕 获取已上传的媒体URL列表
    List<String> uploadedUrls = [];
    if (uploadedUrlsPrefix != null) {
      uploadedUrls = _uploadedFileUrls.keys
          .where((key) => key.startsWith(uploadedUrlsPrefix))
          .map((key) => _uploadedFileUrls[key]!)
          .where((url) => url.isNotEmpty)
          .toList();
    }

    // 总媒体数量 = 本地文件 + 已上传的
    final totalCount = mediaFiles.length + uploadedUrls.length;

    // 🆕 检查字段是否可编辑
    final isFieldEditable = fieldName == null || _isFieldEditable(fieldName);

    // 判断文件是否为视频
    bool isVideo(File file) {
      final ext = file.path.toLowerCase();
      return ext.endsWith('.mp4') ||
          ext.endsWith('.mov') ||
          ext.endsWith('.avi') ||
          ext.endsWith('.mkv');
    }

    // 判断URL是否为视频
    bool isVideoUrl(String url) {
      final ext = url.toLowerCase();
      return ext.contains('.mp4') ||
          ext.contains('.mov') ||
          ext.contains('.avi') ||
          ext.contains('.mkv');
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 标题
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
        SizedBox(height: 6.h),
        Text(
          description,
          style: TextStyle(
            fontSize: 12.sp,
            color: Colors.grey[500],
          ),
        ),
        SizedBox(height: 12.h),

        // 横向平分布局
        Row(
          children: List.generate(maxCount, (index) {
            // 🆕 先显示已上传的URL媒体，再显示本地文件
            if (index < uploadedUrls.length) {
              // 已上传的URL媒体（只读）
              final url = uploadedUrls[index];
              final isVideoFile = isVideoUrl(url);

              return Expanded(
                child: Container(
                  margin:
                      EdgeInsets.only(right: index < maxCount - 1 ? 8.w : 0),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(
                              color: isFieldEditable
                                  ? Colors.orange.withOpacity(0.5)
                                  : Colors.green.withOpacity(0.5),
                              width: 2,
                            ),
                            color: isVideoFile
                                ? (isFieldEditable
                                    ? Colors.orange.withOpacity(0.1)
                                    : Colors.green.withOpacity(0.1))
                                : null,
                            image: !isVideoFile
                                ? DecorationImage(
                                    image: NetworkImage(url),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: isVideoFile
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(Icons.videocam,
                                          color: isFieldEditable
                                              ? Colors.orange
                                              : Colors.green,
                                          size: 32.sp),
                                      SizedBox(height: 4.h),
                                      Text('视频',
                                          style: TextStyle(
                                              color: isFieldEditable
                                                  ? Colors.orange
                                                  : Colors.green,
                                              fontSize: 12.sp)),
                                    ],
                                  ),
                                )
                              : null,
                        ),
                        // 🆕 状态标识：根据字段是否可编辑显示不同状态
                        Positioned(
                          top: 4.h,
                          right: 4.w,
                          child: Container(
                            padding: EdgeInsets.all(4.w),
                            decoration: BoxDecoration(
                              color: isFieldEditable
                                  ? Colors.orange
                                  : Colors.green,
                              borderRadius: BorderRadius.circular(4.r),
                            ),
                            child: Icon(
                                isFieldEditable ? Icons.warning : Icons.check,
                                size: 12.sp,
                                color: Colors.white),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              );
            } else if (index < totalCount) {
              // 本地文件（可删除）
              final localIndex = index - uploadedUrls.length;
              final file = mediaFiles[localIndex];
              final isVideoFile = isVideo(file);

              return Expanded(
                child: Container(
                  margin:
                      EdgeInsets.only(right: index < maxCount - 1 ? 8.w : 0),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: Stack(
                      children: [
                        Container(
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(
                              color: isVideoFile
                                  ? const Color(0xFFFF6B35)
                                  : Colors.grey[300]!,
                              width: isVideoFile ? 2 : 1,
                            ),
                            color: isVideoFile
                                ? const Color(0xFFFF6B35).withOpacity(0.1)
                                : Colors.grey[100],
                            image: !isVideoFile
                                ? DecorationImage(
                                    image: FileImage(file),
                                    fit: BoxFit.cover,
                                  )
                                : null,
                          ),
                          child: isVideoFile
                              ? Center(
                                  child: Column(
                                    mainAxisAlignment: MainAxisAlignment.center,
                                    children: [
                                      Icon(
                                        Icons.videocam,
                                        color: const Color(0xFFFF6B35),
                                        size: 32.sp,
                                      ),
                                      SizedBox(height: 4.h),
                                      Text(
                                        '视频',
                                        style: TextStyle(
                                          fontSize: 12.sp,
                                          color: const Color(0xFFFF6B35),
                                          fontWeight: FontWeight.w500,
                                        ),
                                      ),
                                    ],
                                  ),
                                )
                              : null,
                        ),
                        Positioned(
                          right: 4.w,
                          top: 4.h,
                          child: GestureDetector(
                            onTap: () => onRemove(localIndex),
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
                    ),
                  ),
                ),
              );
            } else if (index == totalCount && isFieldEditable) {
              // 添加按钮（仅在字段可编辑时显示）
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(
                    left: index > 0 ? 8.w : 0,
                    right: index < maxCount - 1 ? 8.w : 0,
                  ),
                  child: AspectRatio(
                    aspectRatio: 1,
                    child: GestureDetector(
                      onTap: () => _showMediaPickerDialog(
                        context: context,
                        onPickImage: onAddImage,
                        onPickVideo: onAddVideo,
                      ),
                      child: Container(
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFFFF6B35),
                            width: 1.5,
                          ),
                          borderRadius: BorderRadius.circular(8.r),
                          color: const Color(0xFFFF6B35).withOpacity(0.05),
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Icon(
                              Icons.add_a_photo,
                              color: const Color(0xFFFF6B35),
                              size: 32.sp,
                            ),
                            SizedBox(height: 6.h),
                            Text(
                              '${mediaFiles.length}/$maxCount',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: const Color(0xFFFF6B35),
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            } else {
              // 空占位
              return Expanded(
                child: Container(
                  margin: EdgeInsets.only(left: 8.w),
                ),
              );
            }
          }),
        ),

        // 🆕 如果字段需要修改，显示提示（审核不通过时）
        if (widget.isEdit && fieldName != null && isFieldEditable) ...[
          SizedBox(height: 12.h),
          Container(
            // padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            // decoration: BoxDecoration(
            //   color: Colors.orange.withOpacity(0.1),
            //   borderRadius: BorderRadius.circular(6.r),
            //   border: Border.all(color: Colors.orange.withOpacity(0.3), width: 1),
            // ),
            child: Row(
              children: [
                Text(
                  '⚠️ 请修改此项，重新上传图片',
                  style: TextStyle(
                    fontSize: 12.sp,
                    color: Colors.orange,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  // 显示照片/视频选择对话框
  void _showMediaPickerDialog({
    required BuildContext context,
    required VoidCallback onPickImage,
    required VoidCallback onPickVideo,
  }) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (BuildContext context) {
        return Container(
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 拖拽指示器
                Container(
                  margin: EdgeInsets.only(top: 8.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),

                // 标题
                Padding(
                  padding: EdgeInsets.symmetric(vertical: 16.h),
                  child: Text(
                    '选择上传类型',
                    style: TextStyle(
                      fontSize: 17.sp,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                ),

                Divider(height: 1, color: Colors.grey[200]),

                // 选项
                ListTile(
                  leading: Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(
                      Icons.photo_library,
                      color: const Color(0xFFFF6B35),
                      size: 24.sp,
                    ),
                  ),
                  title: Text(
                    '选择照片',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    '从相册中选择照片',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    onPickImage();
                  },
                ),

                Divider(height: 1, indent: 72.w, color: Colors.grey[200]),

                ListTile(
                  leading: Container(
                    padding: EdgeInsets.all(8.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(
                      Icons.videocam,
                      color: const Color(0xFFFF6B35),
                      size: 24.sp,
                    ),
                  ),
                  title: Text(
                    '选择视频',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    '从相册中选择视频',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  onTap: () {
                    Navigator.pop(context);
                    onPickVideo();
                  },
                ),

                SizedBox(height: 8.h),
              ],
            ),
          ),
        );
      },
    );
  }

  // 高级下拉选择器组件
  Widget _buildDropdownField({
    required String label,
    required String? value,
    required String hintText,
    String? fieldName, // 🆕 字段名称，用于判断是否可编辑
    required List<String> items,
    required ValueChanged<String?> onChanged,
    bool isRequired = false,
  }) {
    // 🆕 判断字段是否可编辑
    final bool isEditable = fieldName == null || _isFieldEditable(fieldName);
    final bool isDisabled = !isEditable;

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
              // 🆕 已通过标记
              if (isDisabled)
                WidgetSpan(
                  child: Padding(
                    padding: EdgeInsets.only(left: 8.w),
                    child: Icon(
                      Icons.check_circle,
                      size: 16.sp,
                      color: Colors.green,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        GestureDetector(
          onTap: isEditable
              ? () => _showCustomDropdown(
                    context: context,
                    title: label,
                    items: items,
                    selectedValue: value,
                    onChanged: onChanged,
                  )
              : null, // 🆕 禁用时不响应点击
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
            decoration: BoxDecoration(
              color: isDisabled
                  ? Color(0xFFF5F5F5)
                  : Colors.grey[50], // 🆕 禁用时灰色背景
              border: Border.all(
                color: isDisabled
                    ? Colors.green.shade200
                    : (value != null
                        ? const Color(0xFFFF6B35).withOpacity(0.3)
                        : Colors.grey[200]!),
                width: isDisabled ? 1 : (value != null ? 1.5 : 1.5),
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
                      color: isDisabled
                          ? Colors.grey[600]
                          : (value != null
                              ? Colors.black87
                              : Colors.grey[400]), // 🆕 禁用时灰色文字
                      fontWeight:
                          value != null ? FontWeight.w500 : FontWeight.normal,
                    ),
                  ),
                ),
                Icon(
                  isDisabled
                      ? Icons.check_circle
                      : Icons.arrow_drop_down_rounded, // 🆕 禁用时显示对勾
                  color: isDisabled
                      ? Colors.green
                      : (value != null
                          ? const Color(0xFFFF6B35)
                          : Colors.grey[500]),
                  size: 24.sp,
                ),
              ],
            ),
          ),
        ),
        // 🆕 显示状态提示
        if (isDisabled)
          Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: Text(
              '✓ 已审核通过',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.green,
                fontWeight: FontWeight.w500,
              ),
            ),
          )
        else if (isEditable && widget.isEdit && fieldName != null)
          Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: Text(
              '⚠️ 请修改此项',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.orange,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        SizedBox(height: 16.h),
      ],
    );
  }

  // 多选字段组件（弹窗形式）
  Widget _buildMultiSelectField({
    required String label,
    required List<String> selectedItems,
    required List<String> items,
    String? fieldName, // 🆕 字段名称，用于判断是否可编辑
    required ValueChanged<String> onChanged,
    bool isRequired = false,
  }) {
    // 🆕 判断字段是否可编辑
    final bool isEditable = fieldName == null || _isFieldEditable(fieldName);
    final bool isDisabled = !isEditable;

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
              // 🆕 已通过标记
              if (isDisabled)
                WidgetSpan(
                  child: Padding(
                    padding: EdgeInsets.only(left: 8.w),
                    child: Icon(
                      Icons.check_circle,
                      size: 16.sp,
                      color: Colors.green,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        GestureDetector(
          onTap: isEditable
              ? () => _showMultiSelectDropdown(
                    context: context,
                    title: label,
                    items: items,
                    selectedItems: selectedItems,
                    onChanged: onChanged,
                  )
              : null, // 🆕 禁用时不响应点击
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
            decoration: BoxDecoration(
              color: isDisabled
                  ? Color(0xFFF5F5F5)
                  : Colors.grey[50], // 🆕 禁用时灰色背景
              border: Border.all(
                color: isDisabled
                    ? Colors.green.shade200
                    : (selectedItems.isNotEmpty
                        ? const Color(0xFFFF6B35).withOpacity(0.3)
                        : Colors.grey[200]!),
                width: isDisabled ? 1 : (selectedItems.isNotEmpty ? 1.5 : 1.5),
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Expanded(
                  child: selectedItems.isEmpty
                      ? Text(
                          '请选择$label',
                          style: TextStyle(
                            fontSize: 15.sp,
                            color: Colors.grey[400],
                            fontWeight: FontWeight.normal,
                          ),
                        )
                      : Wrap(
                          spacing: 6.w,
                          runSpacing: 6.h,
                          children: selectedItems.map((item) {
                            return Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 8.w, vertical: 4.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFF6B35).withOpacity(0.1),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: Text(
                                item,
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: const Color(0xFFFF6B35),
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                ),
                SizedBox(width: 8.w),
                Icon(
                  isDisabled
                      ? Icons.check_circle
                      : Icons.arrow_drop_down_rounded, // 🆕 禁用时显示对勾
                  color: isDisabled
                      ? Colors.green
                      : (selectedItems.isNotEmpty
                          ? const Color(0xFFFF6B35)
                          : Colors.grey[500]),
                  size: 24.sp,
                ),
              ],
            ),
          ),
        ),
        // 🆕 显示状态提示
        if (isDisabled)
          Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: Text(
              '✓ 已审核通过',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.green,
                fontWeight: FontWeight.w500,
              ),
            ),
          )
        else if (isEditable && widget.isEdit && fieldName != null)
          Padding(
            padding: EdgeInsets.only(top: 4.h),
            child: Text(
              '⚠️ 请修改此项',
              style: TextStyle(
                fontSize: 12.sp,
                color: Colors.orange,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        SizedBox(height: 16.h),
      ],
    );
  }

  // 显示简洁下拉选择器（底部面板）
  void _showCustomDropdown({
    required BuildContext context,
    required String title,
    required List<String> items,
    required String? selectedValue,
    required ValueChanged<String?> onChanged,
  }) {
    // 防止重复打开
    if (_isDialogOpen) return;
    _isDialogOpen = true;

    // 🔧 在打开弹窗前移除当前焦点，防止关闭后滚动
    FocusScope.of(context).unfocus();

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      builder: (BuildContext context) {
        String searchQuery = '';
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            // 过滤选项
            final filteredItems = searchQuery.isEmpty
                ? items
                : items
                    .where((item) =>
                        item.toLowerCase().contains(searchQuery.toLowerCase()))
                    .toList();

            return Container(
              height: MediaQuery.of(context).size.height * 0.7,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              ),
              child: Column(
                children: [
                  // 顶部拖拽条
                  Container(
                    margin: EdgeInsets.only(top: 8.h),
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),

                  // 标题栏
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 12.h),
                    child: Row(
                      children: [
                        Icon(
                          Icons.arrow_drop_down_circle,
                          color: const Color(0xFFFF6B35),
                          size: 24.sp,
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        Text(
                          '${items.length}项',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[500],
                          ),
                        ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: Colors.grey[200]),

                  // 搜索框（选项多于5个时显示）
                  if (items.length > 5)
                    Padding(
                      padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 8.h),
                      child: TextField(
                        onChanged: (value) {
                          setModalState(() {
                            searchQuery = value;
                          });
                        },
                        decoration: InputDecoration(
                          hintText: '搜索...',
                          hintStyle: TextStyle(
                              fontSize: 14.sp, color: Colors.grey[400]),
                          prefixIcon: Icon(Icons.search,
                              size: 20.sp, color: Colors.grey[400]),
                          filled: true,
                          fillColor: Colors.grey[100],
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(10.r),
                            borderSide: BorderSide.none,
                          ),
                          contentPadding: EdgeInsets.symmetric(vertical: 10.h),
                        ),
                        style: TextStyle(fontSize: 14.sp),
                      ),
                    ),

                  // 选项列表
                  Expanded(
                    child: filteredItems.isEmpty
                        ? Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.search_off,
                                    size: 48.sp, color: Colors.grey[300]),
                                SizedBox(height: 8.h),
                                Text('无匹配项',
                                    style: TextStyle(color: Colors.grey[400])),
                              ],
                            ),
                          )
                        : ListView.separated(
                            padding: EdgeInsets.symmetric(
                                horizontal: 16.w, vertical: 8.h),
                            itemCount: filteredItems.length,
                            separatorBuilder: (_, __) => SizedBox(height: 8.h),
                            itemBuilder: (context, index) {
                              final item = filteredItems[index];
                              final isSelected = item == selectedValue;

                              return InkWell(
                                onTap: () {
                                  onChanged(item);
                                  Navigator.pop(context);
                                },
                                borderRadius: BorderRadius.circular(10.r),
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                      horizontal: 14.w, vertical: 12.h),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFFF6B35)
                                            .withOpacity(0.1)
                                        : Colors.grey[50],
                                    borderRadius: BorderRadius.circular(10.r),
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFFFF6B35)
                                          : Colors.grey[200]!,
                                      width: isSelected ? 1.5 : 1,
                                    ),
                                  ),
                                  child: Row(
                                    children: [
                                      // 左侧指示条
                                      Container(
                                        width: 3.w,
                                        height: 20.h,
                                        decoration: BoxDecoration(
                                          color: isSelected
                                              ? const Color(0xFFFF6B35)
                                              : Colors.transparent,
                                          borderRadius:
                                              BorderRadius.circular(2.r),
                                        ),
                                      ),
                                      SizedBox(width: 10.w),
                                      Expanded(
                                        child: Text(
                                          item,
                                          style: TextStyle(
                                            fontSize: 15.sp,
                                            fontWeight: isSelected
                                                ? FontWeight.w600
                                                : FontWeight.normal,
                                            color: isSelected
                                                ? const Color(0xFFFF6B35)
                                                : Colors.black87,
                                          ),
                                        ),
                                      ),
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
            );
          },
        );
      },
    ).whenComplete(() {
      _isDialogOpen = false;
    });
  }

  // 显示多选下拉选择器（底部面板）
  void _showMultiSelectDropdown({
    required BuildContext context,
    required String title,
    required List<String> items,
    required List<String> selectedItems,
    required ValueChanged<String> onChanged,
  }) {
    // 防止重复打开
    if (_isDialogOpen) return;
    _isDialogOpen = true;

    // 🔧 在打开弹窗前移除当前焦点，防止关闭后滚动
    FocusScope.of(context).unfocus();

    // 创建临时选中列表
    List<String> tempSelectedItems = List.from(selectedItems);

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      isDismissible: true,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (BuildContext context, StateSetter setModalState) {
            return Container(
              height: MediaQuery.of(context).size.height * 0.65,
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
              ),
              child: Column(
                children: [
                  // 顶部拖拽条
                  Container(
                    margin: EdgeInsets.only(top: 8.h),
                    width: 40.w,
                    height: 4.h,
                    decoration: BoxDecoration(
                      color: Colors.grey[300],
                      borderRadius: BorderRadius.circular(2.r),
                    ),
                  ),

                  // 标题栏
                  Padding(
                    padding: EdgeInsets.fromLTRB(20.w, 16.h, 20.w, 12.h),
                    child: Row(
                      children: [
                        Icon(
                          Icons.checklist_rounded,
                          color: const Color(0xFFFF6B35),
                          size: 24.sp,
                        ),
                        SizedBox(width: 10.w),
                        Expanded(
                          child: Text(
                            title,
                            style: TextStyle(
                              fontSize: 18.sp,
                              fontWeight: FontWeight.bold,
                              color: Colors.black87,
                            ),
                          ),
                        ),
                        Container(
                          padding: EdgeInsets.symmetric(
                              horizontal: 10.w, vertical: 4.h),
                          decoration: BoxDecoration(
                            color: const Color(0xFFFF6B35).withOpacity(0.1),
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            '已选 ${tempSelectedItems.length}/${items.length}',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFFFF6B35),
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),

                  Divider(height: 1, color: Colors.grey[200]),

                  // 选项列表
                  Expanded(
                    child: ListView.separated(
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      itemCount: items.length,
                      separatorBuilder: (context, index) => Divider(
                        height: 1,
                        indent: 20.w,
                        endIndent: 20.w,
                        color: Colors.grey[100],
                      ),
                      itemBuilder: (context, index) {
                        final item = items[index];
                        final isSelected = tempSelectedItems.contains(item);

                        return InkWell(
                          onTap: () {
                            setModalState(() {
                              if (isSelected) {
                                tempSelectedItems.remove(item);
                              } else {
                                tempSelectedItems.add(item);
                              }
                            });
                          },
                          child: Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 20.w, vertical: 14.h),
                            child: Row(
                              children: [
                                // 复选框
                                Container(
                                  width: 22.w,
                                  height: 22.w,
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFFFF6B35)
                                        : Colors.transparent,
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFFFF6B35)
                                          : Colors.grey[300]!,
                                      width: 2,
                                    ),
                                    borderRadius: BorderRadius.circular(6),
                                  ),
                                  child: isSelected
                                      ? Icon(
                                          Icons.check,
                                          color: Colors.white,
                                          size: 16.sp,
                                        )
                                      : null,
                                ),
                                SizedBox(width: 12.w),
                                Expanded(
                                  child: Text(
                                    item,
                                    style: TextStyle(
                                      fontSize: 15.sp,
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                      color: isSelected
                                          ? Colors.black87
                                          : Colors.black87,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        );
                      },
                    ),
                  ),

                  // 底部按钮区域
                  Container(
                    padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 20.h),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      border: Border(
                        top: BorderSide(
                          color: Colors.grey[200]!,
                          width: 1,
                        ),
                      ),
                    ),
                    child: Row(
                      children: [
                        // 清空按钮
                        Expanded(
                          flex: 1,
                          child: OutlinedButton(
                            onPressed: () {
                              setModalState(() {
                                tempSelectedItems.clear();
                              });
                            },
                            style: OutlinedButton.styleFrom(
                              side: BorderSide(color: Colors.grey[300]!),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(8),
                              ),
                              padding: EdgeInsets.symmetric(vertical: 12.h),
                            ),
                            child: Text(
                              '清空',
                              style: TextStyle(
                                fontSize: 15.sp,
                                color: Colors.grey[600],
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        // 确认按钮
                        Expanded(
                          flex: 2,
                          child: ElevatedButton(
                            onPressed: () {
                              // 应用选择
                              for (var item in items) {
                                final shouldBeSelected =
                                    tempSelectedItems.contains(item);
                                final isCurrentlySelected =
                                    selectedItems.contains(item);

                                if (shouldBeSelected != isCurrentlySelected) {
                                  onChanged(item);
                                }
                              }
                              Navigator.pop(context);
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
                              '确认选择',
                              style: TextStyle(
                                fontSize: 15.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            );
          },
        );
      },
    ).whenComplete(() {
      _isDialogOpen = false;
    });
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
          color: isSelected
              ? const Color(0xFFFF6B35).withOpacity(0.1)
              : Colors.grey[50],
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
    String? fieldName, // 🆕 字段名称，用于判断是否可编辑
    bool isRequired = false,
    bool readOnly = false,
    VoidCallback? onTap,
    Widget? suffixIcon,
    TextInputType? keyboardType,
    List<TextInputFormatter>? inputFormatters,
    int? maxLength,
    int? maxLines,
  }) {
    // 🆕 判断字段是否可编辑
    final bool isEditable = fieldName == null || _isFieldEditable(fieldName);
    final bool isDisabled = !isEditable;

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
              // 🆕 已通过标记
              if (isDisabled)
                WidgetSpan(
                  child: Padding(
                    padding: EdgeInsets.only(left: 8.w),
                    child: Icon(
                      Icons.check_circle,
                      size: 16.sp,
                      color: Colors.green,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        Container(
          decoration: BoxDecoration(
            color:
                isDisabled ? Color(0xFFF5F5F5) : Colors.grey[50], // 🆕 禁用时灰色背景
            border: Border.all(
              color: isDisabled
                  ? Colors.green.shade200
                  : (isEditable && widget.isEdit
                      ? Colors.orange.shade200
                      : Colors.grey[200]!), // 🆕 不同状态不同边框
              width: isDisabled ? 1 : (isEditable && widget.isEdit ? 2 : 1),
            ),
            borderRadius: BorderRadius.circular(12),
          ),
          child: TextField(
            controller: controller,
            enabled: isEditable, // 🆕 控制是否可编辑
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
            maxLength: maxLength,
            maxLines: maxLines ?? 1,
            style: TextStyle(
              fontSize: 16.sp,
              color:
                  isDisabled ? Colors.grey[600] : Colors.black87, // 🆕 禁用时灰色文字
            ),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[400],
              ),
              border: InputBorder.none,
              contentPadding:
                  EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
              suffixIcon: suffixIcon ??
                  (isDisabled
                      ? Icon(Icons.check_circle, color: Colors.green)
                      : null), // 🆕 禁用时显示对勾
              counterText: maxLength != null ? '' : null,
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
        // 🆕 显示状态提示
        if (isDisabled) ...[
          SizedBox(height: 4.h),
          Text(
            '✓ 已审核通过',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.green,
              fontWeight: FontWeight.w500,
            ),
          ),
        ] else if (isEditable && widget.isEdit && fieldName != null) ...[
          SizedBox(height: 4.h),
          Text(
            '⚠️ 请修改此项',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.orange,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        SizedBox(height: 20.h),
      ],
    );
  }

  // 地图选址输入框组件
  Widget _buildLocationPickerField({
    required String label,
    required TextEditingController controller,
    required String hintText,
    String? helperText,
    String? fieldName,
    bool isRequired = false,
  }) {
    // 判断字段是否可编辑
    final bool isEditable = fieldName == null || _isFieldEditable(fieldName);
    final bool isDisabled = !isEditable;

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
              if (isDisabled)
                WidgetSpan(
                  child: Padding(
                    padding: EdgeInsets.only(left: 8.w),
                    child: Icon(
                      Icons.check_circle,
                      size: 16.sp,
                      color: Colors.green,
                    ),
                  ),
                ),
            ],
          ),
        ),
        SizedBox(height: 10.h),
        GestureDetector(
          onTap: isEditable ? _openMapLocationPicker : null,
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: isDisabled ? Color(0xFFF5F5F5) : Colors.grey[50],
              border: Border.all(
                color: isDisabled
                    ? Colors.green.shade200
                    : (isEditable && widget.isEdit
                        ? Colors.orange.shade200
                        : Colors.grey[200]!),
                width: isDisabled ? 1 : (isEditable && widget.isEdit ? 2 : 1),
              ),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.location_on,
                  color:
                      isDisabled ? Colors.grey[400] : const Color(0xFFFF6B35),
                  size: 20.sp,
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Text(
                    controller.text.isNotEmpty ? controller.text : hintText,
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: controller.text.isNotEmpty
                          ? (isDisabled ? Colors.grey[600] : Colors.black87)
                          : Colors.grey[400],
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                if (!isDisabled)
                  Icon(
                    Icons.chevron_right,
                    color: Colors.grey[400],
                    size: 24.sp,
                  ),
                if (isDisabled)
                  Icon(Icons.check_circle, color: Colors.green, size: 20.sp),
              ],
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
        // 显示经纬度信息（如果有）
        if (_shopLatitude != null && _shopLongitude != null) ...[
          SizedBox(height: 4.h),
          Text(
            '📍 经度: ${_shopLongitude!.toStringAsFixed(6)}, 纬度: ${_shopLatitude!.toStringAsFixed(6)}',
            style: TextStyle(
              fontSize: 11.sp,
              color: Colors.grey[400],
            ),
          ),
        ],
        // 显示状态提示
        if (isDisabled) ...[
          SizedBox(height: 4.h),
          Text(
            '✓ 已审核通过',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.green,
              fontWeight: FontWeight.w500,
            ),
          ),
        ] else if (isEditable && widget.isEdit && fieldName != null) ...[
          SizedBox(height: 4.h),
          Text(
            '⚠️ 请修改此项',
            style: TextStyle(
              fontSize: 12.sp,
              color: Colors.orange,
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
        SizedBox(height: 20.h),
      ],
    );
  }

  // 打开地图选址页面
  Future<void> _openMapLocationPicker() async {
    final result = await Get.to<Map<String, dynamic>>(
      () => MapLocationPickerPage(
        initialLatitude: _shopLatitude,
        initialLongitude: _shopLongitude,
        initialAddress: _shopAddressController.text,
        initialCity: _shopCity,
        initialDistrict: _shopDistrict,
        initialDetailAddress: _shopAddressController.text,
      ),
    );

    if (result != null) {
      setState(() {
        // 使用完整地址或详细地址
        _shopAddressController.text =
            result['fullAddress'] ?? result['detailAddress'] ?? '';
        _shopLatitude = result['latitude'];
        _shopLongitude = result['longitude'];
        _shopCity = result['city'] ?? '';
        _shopDistrict = result['district'] ?? '';
      });
      print('📍 选址结果: ${_shopAddressController.text}');
      print('📍 经纬度: $_shopLongitude, $_shopLatitude');
      print('📍 城市: $_shopCity, 区: $_shopDistrict');
    }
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
      // 🔧 切换步骤后滚动到页面顶部
      _scrollToTop();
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
        // 🔧 切换步骤后滚动到页面顶部
        _scrollToTop();
      } else {
        // 最后一步，提交审核
        _submitForReview();
      }
    }
  }

  // 🔧 滚动到页面顶部
  void _scrollToTop() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          0,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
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
        if (!RegExp(r'^1[3-9]\d{9}$')
            .hasMatch(_contactPhoneController.text.trim())) {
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
        // if (_selectedPrefabricatedType == null) {
        //   Fluttertoast.showToast(msg: '请选择预制菜类型');
        //   return false;
        // }
        // // 如果选择"非预制菜"，必须上传证明视频
        // if (_selectedPrefabricatedType == '非预制菜' &&
        //     _nonPrefabricatedVideoProof == null) {
        //   Fluttertoast.showToast(msg: '请上传非预制菜证明视频');
        //   return false;
        // }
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

        // 当地老字号美食额外验证 - 已按要求注释禁用
        // if (_selectedCategory == '当地老字号美食') {
        //   if (_operatingYearsController.text.trim().isEmpty) {
        //     Fluttertoast.showToast(msg: '请输入经营年限');
        //     return false;
        //   }
        //   if (_hasChangedName &&
        //       _nameChangeDescController.text.trim().isEmpty) {
        //     Fluttertoast.showToast(msg: '请填写更换店名简述');
        //     return false;
        //   }
        //   if (_hasRelocated && _relocationDescController.text.trim().isEmpty) {
        //     Fluttertoast.showToast(msg: '请填写搬迁位置简述');
        //     return false;
        //   }
        //   // 🆕 检查本地文件或已上传的URL
        //   final hasHistoricalImages = _historicalTraceImages.isNotEmpty ||
        //       _uploadedFileUrls.keys.any((key) =>
        //           key.startsWith('historical_') &&
        //           _uploadedFileUrls[key]!.isNotEmpty);
        //
        //   if (!hasHistoricalImages) {
        //     Fluttertoast.showToast(msg: '请至少上传1张历史痕迹照片');
        //     return false;
        //   }
        //
        //   // 计算总数（本地文件 + 已上传的）
        //   final historicalCount = _historicalTraceImages.length +
        //       _uploadedFileUrls.keys
        //           .where((key) => key.startsWith('historical_'))
        //           .length;
        //   if (historicalCount > 9) {
        //     Fluttertoast.showToast(msg: '历史痕迹照片最多上传9张');
        //     return false;
        //   }
        // }
        break;
      case 1:
        // 验证营业执照
        // 🆕 如果字段被锁定或有已上传的URL，则不强制要求本地文件
        final hasBusinessLicense = _businessLicenseImage != null ||
            (_uploadedFileUrls['business_license']?.isNotEmpty ?? false);
        final isBusinessLicenseEditable =
            _isFieldEditable('business_license_image');

        if (!hasBusinessLicense && isBusinessLicenseEditable) {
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
        // 🆕 如果字段被锁定或有已上传的URL，则不强制要求本地文件
        final hasIdCardFront = _idCardFrontImage != null ||
            (_uploadedFileUrls['id_card_front']?.isNotEmpty ?? false);
        final isIdCardFrontEditable = _isFieldEditable('id_card_front');

        print('🔍 验证身份证正面:');
        print('  - 本地文件: ${_idCardFrontImage != null}');
        print('  - URL: ${_uploadedFileUrls['id_card_front']}');
        print('  - hasIdCardFront: $hasIdCardFront');
        print('  - isEditable: $isIdCardFrontEditable');

        if (!hasIdCardFront && isIdCardFrontEditable) {
          Fluttertoast.showToast(msg: '请上传身份证正面照片');
          return false;
        }

        final hasIdCardBack = _idCardBackImage != null ||
            (_uploadedFileUrls['id_card_back']?.isNotEmpty ?? false);
        final isIdCardBackEditable = _isFieldEditable('id_card_back');

        print('🔍 验证身份证反面:');
        print('  - 本地文件: ${_idCardBackImage != null}');
        print('  - URL: ${_uploadedFileUrls['id_card_back']}');
        print('  - hasIdCardBack: $hasIdCardBack');
        print('  - isEditable: $isIdCardBackEditable');

        if (!hasIdCardBack && isIdCardBackEditable) {
          Fluttertoast.showToast(msg: '请上传身份证反面照片');
          return false;
        }

        // 如果申请人与营业执照法人不一致，需要上传授权书
        if (!_isApplicantMatchLicense) {
          final hasAuthLetter = _authorizationLetterImage != null ||
              (_uploadedFileUrls['authorization_letter']?.isNotEmpty ?? false);
          final isAuthLetterEditable = _isFieldEditable('authorization_letter');

          if (!hasAuthLetter && isAuthLetterEditable) {
            Fluttertoast.showToast(msg: '请上传授权委托书');
            return false;
          }
        }
        break;
      case 3:
        // 验证食品许可证
        // 🆕 如果字段被锁定或有已上传的URL，则不强制要求本地文件
        final hasFoodLicense = _foodLicenseImage != null ||
            (_uploadedFileUrls['food_license']?.isNotEmpty ?? false);
        final isFoodLicenseEditable = _isFieldEditable('food_license_image');

        if (!hasFoodLicense && isFoodLicenseEditable) {
          Fluttertoast.showToast(msg: '请上传食品经营许可证照片');
          return false;
        }
        if (_foodLicenseNumberController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入许可证编号');
          return false;
        }
        break;
      case 4:
        // 验证店铺实景图
        // 🆕 检查本地文件或已上传的URL
        final hasStorefrontImages = _storeFrontImages.isNotEmpty ||
            _uploadedFileUrls.keys.any((key) =>
                key.startsWith('storefront_') &&
                _uploadedFileUrls[key]!.isNotEmpty);

        if (!hasStorefrontImages) {
          Fluttertoast.showToast(msg: '请至少上传1张门牌照');
          return false;
        }

        // 店铺环境：至少1个，最多3个
        final hasInteriorMedia = _storeInteriorMedia.isNotEmpty ||
            _uploadedFileUrls.keys.any((key) =>
                key.startsWith('interior_') &&
                _uploadedFileUrls[key]!.isNotEmpty);

        if (!hasInteriorMedia) {
          Fluttertoast.showToast(msg: '请上传店铺环境照片或视频（至少1个）');
          return false;
        }

        // 周边环境：至少1个，最多3个
        final hasSurroundingMedia = _storeSurroundingMedia.isNotEmpty ||
            _uploadedFileUrls.keys.any((key) =>
                key.startsWith('surrounding_') &&
                _uploadedFileUrls[key]!.isNotEmpty);

        if (!hasSurroundingMedia) {
          Fluttertoast.showToast(msg: '请上传周边环境照片或视频（至少1个）');
          return false;
        }
        break;
      case 5:
        // 验证银行卡信息
        if (_accountNameController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入开户名');
          return false;
        }
        if (_selectedBank == null) {
          Fluttertoast.showToast(msg: '请选择开户银行');
          return false;
        }
        if (_bankCardNumberController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入银行卡号');
          return false;
        }
        // 银行卡号格式验证（基本验证：16-19位数字）
        final cardNumber = _bankCardNumberController.text.trim();
        if (!RegExp(r'^\d{16,19}$').hasMatch(cardNumber)) {
          Fluttertoast.showToast(msg: '请输入正确的银行卡号（16-19位数字）');
          return false;
        }
        if (_bankBranchController.text.trim().isEmpty) {
          Fluttertoast.showToast(msg: '请输入开户行支行');
          return false;
        }
        break;
      case 6:
        // 验证电子合同
        if (!_agreedToContract) {
          Fluttertoast.showToast(msg: '请阅读并同意《星食商家入驻合作协议》');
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
  Future<void> _submitForReview() async {
    setState(() {
      _isSubmitting = true;
    });

    try {
      // 1. 先上传所有文件（实际应该在选择文件时就上传）
      await _uploadAllFiles();

      // 2. 准备提交数据
      final requestData = _prepareSubmitData();

      // 3. 调用API提交申请（根据是否编辑模式选择不同的请求方式）
      final response = widget.isEdit && widget.applicationId != null
          // 编辑模式：调用PUT更新申请
          ? await _apiService.put(
              '${ApiConfig.merchantApplications}${widget.applicationId}/',
              data: requestData,
            )
          // 创建模式：调用POST创建新申请
          : await _apiService.post(
              ApiConfig.merchantApplications,
              data: requestData,
            );

      // 4. 处理响应
      if (response.data['code'] == 200) {
        setState(() {
          _isSubmitting = false;
        });

        // 显示提交成功对话框
        _showSubmitSuccessDialog(
          message: response.data['message'] ??
              (widget.isEdit
                  ? '申请已重新提交，预计审核时间：1-3工作日'
                  : '申请提交成功，预计审核时间：1-3工作日'),
        );

        Fluttertoast.showToast(
          msg: response.data['message'] ?? (widget.isEdit ? '重新提交成功' : '提交成功'),
          toastLength: Toast.LENGTH_LONG,
        );
      } else {
        throw Exception(response.data['message'] ?? '提交失败');
      }
    } catch (e) {
      setState(() {
        _isSubmitting = false;
      });

      print('提交申请失败：$e');
      Fluttertoast.showToast(
        msg: '提交失败：${e.toString()}',
        toastLength: Toast.LENGTH_LONG,
      );
    }
  }

  // 上传所有文件
  Future<void> _uploadAllFiles() async {
    // TODO: 实际应该在用户选择文件时立即上传
    // 这里是提交时批量上传的临时方案

    try {
      // 上传营业执照
      if (_businessLicenseImage != null) {
        _uploadedFileUrls['business_license'] =
            await _uploadSingleFile(_businessLicenseImage!);
      }

      // 上传身份证
      if (_idCardFrontImage != null) {
        _uploadedFileUrls['id_card_front'] =
            await _uploadSingleFile(_idCardFrontImage!);
      }
      if (_idCardBackImage != null) {
        _uploadedFileUrls['id_card_back'] =
            await _uploadSingleFile(_idCardBackImage!);
      }

      // 上传授权书
      if (_authorizationLetterImage != null) {
        _uploadedFileUrls['authorization_letter'] =
            await _uploadSingleFile(_authorizationLetterImage!);
      }

      // 上传食品许可证
      if (_foodLicenseImage != null) {
        _uploadedFileUrls['food_license'] =
            await _uploadSingleFile(_foodLicenseImage!);
      }

      // 上传门牌照
      for (int i = 0; i < _storeFrontImages.length; i++) {
        _uploadedFileUrls['storefront_$i'] =
            await _uploadSingleFile(_storeFrontImages[i]);
      }

      // 上传店铺环境媒体
      for (int i = 0; i < _storeInteriorMedia.length; i++) {
        _uploadedFileUrls['interior_$i'] =
            await _uploadSingleFile(_storeInteriorMedia[i]);
      }

      // 上传周边环境媒体
      for (int i = 0; i < _storeSurroundingMedia.length; i++) {
        _uploadedFileUrls['surrounding_$i'] =
            await _uploadSingleFile(_storeSurroundingMedia[i]);
      }

      // 上传非预制菜证明视频
      if (_nonPrefabricatedVideoProof != null) {
        _uploadedFileUrls['non_prefab_video'] =
            await _uploadSingleFile(_nonPrefabricatedVideoProof!);
      }

      // 上传历史痕迹照片
      for (int i = 0; i < _historicalTraceImages.length; i++) {
        _uploadedFileUrls['historical_$i'] =
            await _uploadSingleFile(_historicalTraceImages[i]);
      }
    } catch (e) {
      print('文件上传失败：$e');
      throw Exception('文件上传失败：${e.toString()}');
    }
  }

  // 上传单个文件
  Future<String> _uploadSingleFile(File file) async {
    try {
      // TODO: 临时禁用文件上传，直接返回模拟URL
      // 原因：后端upload路由配置有问题，先测试表单验证
      print('⚠️ 文件上传暂时禁用，使用模拟URL：${file.path}');

      // 生成模拟URL（用于测试）
      final filename = file.path.split('/').last;
      final timestamp = DateTime.now().millisecondsSinceEpoch;
      return 'https://cdn.example.com/uploads/merchant/images/202411/${timestamp}_$filename';

      /* 实际上传代码（暂时注释）
      final response = await _apiService.uploadFile(
        ApiConfig.uploadFile,
        file.path,
      );
      
      if (response.data['code'] == 200) {
        return response.data['data']['url'] as String;
      } else {
        throw Exception(response.data['message'] ?? '上传失败');
      }
      */
    } catch (e) {
      // 临时方案：如果上传失败，返回本地路径（仅用于测试）
      print('文件上传失败，使用模拟路径：${file.path}');
      final filename = file.path.split('/').last;
      return 'https://cdn.example.com/temp/$filename';
    }
  }

  // 中文到英文的映射（主类型：一级分类）
  String _mapRestaurantType(String? chineseType) {
    const typeMap = {
      '餐厅': 'normalrestaurant',
      '米其林': 'michelinrestaurants',
      '简餐': 'fastfoodrestaurant',
    };
    return typeMap[chineseType] ?? 'normalrestaurant';
  }

  String _mapPrefabricatedType(String? chineseType) {
    const typeMap = {
      // '预制菜': 'prefabricated',
      // '混合预制菜': 'mixed',
      '非预制菜': 'non_prefabricated',
      '不显示': 'not_display',
    };
    return typeMap[chineseType] ?? '';
  }

  // 映射附加分类（中文）到附加餐厅类型（model名称）
  List<String> _mapAdditionalCategoriesToTypes(List<String> categories) {
    const categoryToTypeMap = {
      '老字号美食': 'localfoodrestaurant',
      // '户外': 'outdoorsrestaurant',
      '深夜美食': 'nightsnackrestaurant',
      '酒楼': 'banquetrestaurant',
    };

    return categories
        .map((category) => categoryToTypeMap[category])
        .where((type) => type != null)
        .cast<String>()
        .toList();
  }

  // 准备提交数据
  Map<String, dynamic> _prepareSubmitData() {
    return {
      // ==================== 第一步：基本信息 ====================
      'restaurant_name': _shopNameController.text.trim(),
      // 餐厅类型：合并主类型和附加类型为一个数组，主类型在第一位
      'restaurant_types': [
        _mapRestaurantType(_selectedCategory), // 主类型
        ..._mapAdditionalCategoriesToTypes(
            _selectedAdditionalCategories), // 附加类型
      ],
      'additional_categories': _selectedAdditionalCategories, // UI展示用的中文标签

      // 地址信息（需要从 _shopAddressController 解析）
      'province': '广东省', // TODO: 从地址选择器获取
      'city': '深圳市',
      'district': '南山区',
      'detailed_address': _shopAddressController.text.trim(),

      // 联系信息
      'contact_person': _contactNameController.text.trim(),
      'contact_phone': _contactPhoneController.text.trim(),
      'shop_phone': _shopPhoneController.text.trim(),

      // 餐厅基本信息
      'cuisine_type': _selectedCuisine ?? '',
      'prefabricated_type': _mapPrefabricatedType(_selectedPrefabricatedType),
      'non_prefabricated_proof_video':
          _uploadedFileUrls['non_prefab_video'] ?? '',
      'average_price': double.tryParse(_avgPriceController.text) ?? 0.0,
      'area': double.tryParse(_shopAreaController.text) ?? 0.0,

      // 特殊餐厅类型字段
      'michelin_star_level': _selectedMichelinLevel ?? '',
      'local_food_years': int.tryParse(_operatingYearsController.text) ?? 0,
      'has_changed_name': _hasChangedName,
      'name_change_description': _nameChangeDescController.text.trim(),
      'has_relocated': _hasRelocated,
      'relocation_description': _relocationDescController.text.trim(),
      'historical_trace_images': _historicalTraceImages
          .asMap()
          .entries
          .map((e) => _uploadedFileUrls['historical_${e.key}'] ?? '')
          .where((url) => url.isNotEmpty)
          .toList(),

      // ==================== 第二步：营业执照 ====================
      'business_license_number': _creditCodeController.text.trim(),
      'business_license_image': _uploadedFileUrls['business_license'] ?? '',

      // ==================== 第三步：身份信息 ====================
      'legal_person_name':
          _contactNameController.text.trim(), // TODO: 添加独立的法人姓名字段
      'legal_person_id_number': '440300199001011234', // TODO: 添加身份证号字段
      'legal_person_id_front': _uploadedFileUrls['id_card_front'] ?? '',
      'legal_person_id_back': _uploadedFileUrls['id_card_back'] ?? '',
      'legal_person_id_hand': _uploadedFileUrls['id_card_hand'] ?? '',
      'is_applicant_legal_person': _isApplicantMatchLicense,
      'authorization_letter': _uploadedFileUrls['authorization_letter'] ?? '',

      // ==================== 第四步：食品经营许可证 ====================
      'food_license_number': _foodLicenseNumberController.text.trim(),
      'food_license_image': _uploadedFileUrls['food_license'] ?? '',

      // ==================== 第五步：店铺实景图 ====================
      'storefront_images': _storeFrontImages
          .asMap()
          .entries
          .map((e) => _uploadedFileUrls['storefront_${e.key}'] ?? '')
          .where((url) => url.isNotEmpty)
          .toList(),

      'interior_media': _storeInteriorMedia.asMap().entries.map((e) {
        final file = e.value;
        final url = _uploadedFileUrls['interior_${e.key}'] ?? '';
        return {
          'url': url,
          'type': _isVideoFile(file) ? 'video' : 'image',
        };
      }).toList(),

      'surrounding_media': _storeSurroundingMedia.asMap().entries.map((e) {
        final file = e.value;
        final url = _uploadedFileUrls['surrounding_${e.key}'] ?? '';
        return {
          'url': url,
          'type': _isVideoFile(file) ? 'video' : 'image',
        };
      }).toList(),

      // ==================== 第六步：银行卡信息 ====================
      'bank_account_name': _accountNameController.text.trim(),
      'bank_name': _selectedBank ?? '',
      'bank_account_number': _bankCardNumberController.text.trim(),
      'bank_branch': _bankBranchController.text.trim(),

      // ==================== 第七步：电子合同 ====================
      'contract_agreed': _agreedToContract,

      // ==================== 其他信息 ====================
      'restaurant_description': '',
      'application_notes': '',
    };
  }

  // 判断是否为视频文件
  bool _isVideoFile(File file) {
    final extension = file.path.split('.').last.toLowerCase();
    return ['mp4', 'mov', 'avi', 'mkv', 'flv'].contains(extension);
  }

  // 提交成功对话框
  void _showSubmitSuccessDialog({String? message}) {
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
              widget.isEdit ? '重新提交成功！' : '提交成功！',
              style: TextStyle(
                fontSize: 20.sp,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              message ?? '您的店铺信息已提交审核\n预计审核时间：1-3工作日\n有问题会通知您补件',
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

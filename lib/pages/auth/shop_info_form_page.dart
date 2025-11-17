import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';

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
  
  @override
  void dispose() {
    _shopNameController.dispose();
    _shopAddressController.dispose();
    _contactNameController.dispose();
    _contactPhoneController.dispose();
    _shopPhoneController.dispose();
    super.dispose();
  }
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: Colors.black87, size: 20.sp),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '完善店铺信息',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.w500,
            color: Colors.black87,
          ),
        ),
        centerTitle: true,
      ),
      body: Column(
        children: [
          // 步骤指示器
          _buildStepIndicator(),
          
          // 内容区域
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.all(24.w),
              child: Form(
                key: _formKey,
                child: _buildStepContent(),
              ),
            ),
          ),
          
          // 底部按钮
          _buildBottomButtons(),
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
                        ? const Color(0xFF4A90E2)
                        : isCurrent 
                            ? const Color(0xFF4A90E2)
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
                      color: isCompleted ? const Color(0xFF4A90E2) : Colors.grey[300],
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
  
  // 第一步：店铺基本信息
  Widget _buildStep1BasicInfo() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          '第一步：填写店铺基本信息',
          style: TextStyle(
            fontSize: 20.sp,
            fontWeight: FontWeight.bold,
            color: Colors.black87,
          ),
        ),
        SizedBox(height: 8.h),
        Text(
          '请准确填写您的店铺信息，这将作为顾客了解您店铺的重要信息',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.grey[600],
          ),
        ),
        SizedBox(height: 32.h),
        
        // 店铺名称
        _buildInputField(
          label: '店铺名称',
          controller: _shopNameController,
          hintText: '请输入店铺名称',
          helperText: '可自动识别营业执照名称，也允许你先填写后改',
          isRequired: true,
        ),
        
        // 店铺地址
        _buildInputField(
          label: '店铺地址',
          controller: _shopAddressController,
          hintText: '点击选择地址',
          helperText: '精确到楼栋、街道门牌',
          isRequired: true,
          readOnly: true,
          onTap: () {
            // TODO: 打开地图选择地址
            Fluttertoast.showToast(msg: '打开地图选择地址（待实现）');
          },
          suffixIcon: Icon(Icons.location_on, color: Colors.grey[400]),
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
      ],
    );
  }
  
  // 占位步骤（后续实现）
  Widget _buildStep2BusinessLicense() {
    return _buildPlaceholderStep('第二步：上传营业执照', '营业执照照片、社会统一信用代码等信息');
  }
  
  Widget _buildStep3IdentityInfo() {
    return _buildPlaceholderStep('第三步：经营者/法人身份信息', '身份证正反面、手持身份证照片');
  }
  
  Widget _buildStep4FoodLicense() {
    return _buildPlaceholderStep('第四步：食品许可证', '食品经营许可证照片、编号、有效期等');
  }
  
  Widget _buildStep5ShopPhotos() {
    return _buildPlaceholderStep('第五步：店铺实景图', '门头照、内部环境照、操作区域照片');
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
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        RichText(
          text: TextSpan(
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
            children: [
              TextSpan(text: label),
              if (isRequired)
                TextSpan(
                  text: ' *',
                  style: TextStyle(color: Colors.red),
                ),
            ],
          ),
        ),
        SizedBox(height: 8.h),
        Container(
          decoration: BoxDecoration(
            border: Border.all(color: Colors.grey[300]!),
            borderRadius: BorderRadius.circular(8),
          ),
          child: TextField(
            controller: controller,
            readOnly: readOnly,
            onTap: onTap,
            keyboardType: keyboardType,
            inputFormatters: inputFormatters,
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
                backgroundColor: const Color(0xFF4A90E2),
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
          Fluttertoast.showToast(msg: '请选择店铺地址');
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
              color: const Color(0xFF4A90E2),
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
                  backgroundColor: const Color(0xFF4A90E2),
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

import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';

class ApplyNewTagPage extends StatefulWidget {
  const ApplyNewTagPage({super.key});

  @override
  State<ApplyNewTagPage> createState() => _ApplyNewTagPageState();
}

class _ApplyNewTagPageState extends State<ApplyNewTagPage> {
  final ApiService _apiService = ApiService();
  final TextEditingController _nameController = TextEditingController();
  final TextEditingController _descController = TextEditingController();
  final TextEditingController _reasonController = TextEditingController();
  final TextEditingController _refController = TextEditingController();
  bool _isSubmitting = false;

  @override
  void dispose() {
    _nameController.dispose();
    _descController.dispose();
    _reasonController.dispose();
    _refController.dispose();
    super.dispose();
  }

  void _submit() async {
    final name = _nameController.text.trim();
    final desc = _descController.text.trim();
    final reason = _reasonController.text.trim();

    if (name.isEmpty) {
      Fluttertoast.showToast(msg: '请输入标签名称');
      return;
    }
    if (name.length < 2) {
      Fluttertoast.showToast(msg: '标签名称最少为2个字');
      return;
    }
    if (desc.isEmpty) {
      Fluttertoast.showToast(msg: '请输入标签说明');
      return;
    }
    if (reason.isEmpty) {
      Fluttertoast.showToast(msg: '请输入为什么需要该标签');
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final response = await _apiService.post(
        ApiConfig.applyStoreTags,
        data: {
          'tag_name': name,
          'tag_description': desc,
          'reason': reason,
        },
      );

      setState(() => _isSubmitting = false);

      if (response.data['code'] == 200) {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '申请提交成功，我们将尽快审核',
          backgroundColor: Colors.green,
          textColor: Colors.white,
        );
        if (!mounted) return;
        Navigator.of(context).pop();
      } else {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '提交失败',
        );
      }
    } catch (e) {
      setState(() => _isSubmitting = false);
      Fluttertoast.showToast(msg: '网络连接异常，请稍后重试');
      debugPrint('❌ [店铺标签申请] 提交失败: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              size: 20.sp, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          '申请新标签',
          style: TextStyle(
            fontSize: 18.sp,
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              padding: EdgeInsets.symmetric(horizontal: 20.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(height: 10.h),
                  _buildTipBar(),
                  SizedBox(height: 24.h),
                  _buildField(
                    label: '标签名称',
                    hintText: '请输入标签名称（2-10个字）',
                    controller: _nameController,
                    maxLength: 10,
                    required: true,
                  ),
                  _buildField(
                    label: '标签说明',
                    hintText: '请简要描述该标签的含义和适用范围',
                    controller: _descController,
                    maxLength: 50,
                    required: true,
                    maxLines: 3,
                  ),
                  _buildField(
                    label: '为什么需要该标签',
                    hintText: '请说明该标签的使用场景和价值',
                    controller: _reasonController,
                    maxLength: 100,
                    required: true,
                    maxLines: 4,
                  ),
                  _buildField(
                    label: '相关参考',
                    hintText: '如有相关案例或参考信息，可补充说明',
                    controller: _refController,
                    maxLength: 100,
                    required: false,
                    suffixText: '（可选）',
                    maxLines: 4,
                  ),
                ],
              ),
            ),
          ),
          _buildSubmitButton(),
        ],
      ),
    );
  }

  Widget _buildTipBar() {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: const Color(0xFFFEF4E8),
        borderRadius: BorderRadius.circular(10.r),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: EdgeInsets.only(top: 2.h),
            child: Icon(Icons.info_rounded,
                size: 16.sp, color: const Color(0xFFE28C34)),
          ),
          SizedBox(width: 8.w),
          Expanded(
            child: Text(
              '感谢您的建议！平台将对申请的标签进行审核，审通结果将通过消息通知您。',
              style: TextStyle(
                fontSize: 13.sp,
                color: const Color(0xFFE28C34),
                height: 1.4,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildField({
    required String label,
    required String hintText,
    required TextEditingController controller,
    required int maxLength,
    bool required = false,
    String suffixText = '',
    int maxLines = 1,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 15.sp,
                fontWeight: FontWeight.w600,
                color: Colors.black87,
              ),
            ),
            if (suffixText.isNotEmpty)
              Text(
                suffixText,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[500],
                ),
              ),
            if (required) ...[
              SizedBox(width: 2.w),
              Text(
                '*',
                style: TextStyle(
                  fontSize: 15.sp,
                  color: Colors.red,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: 10.h),
        StatefulBuilder(
          builder: (context, setFieldState) {
            return Container(
              decoration: BoxDecoration(
                color: const Color(0xFFFAFAFA),
                borderRadius: BorderRadius.circular(10.r),
                border: Border.all(color: Colors.grey.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  TextField(
                    controller: controller,
                    maxLength: maxLength,
                    maxLines: maxLines,
                    onChanged: (_) => setFieldState(() {}),
                    style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                    decoration: InputDecoration(
                      hintText: hintText,
                      hintStyle:
                          TextStyle(fontSize: 14.sp, color: Colors.grey[400]),
                      counterText: '',
                      border: InputBorder.none,
                      contentPadding:
                          EdgeInsets.fromLTRB(16.w, 14.h, 16.w, 8.h),
                    ),
                  ),
                  Padding(
                    padding: EdgeInsets.only(right: 16.w, bottom: 10.h),
                    child: Text(
                      '${controller.text.length}/$maxLength',
                      style:
                          TextStyle(fontSize: 12.sp, color: Colors.grey[400]),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
        SizedBox(height: 20.h),
      ],
    );
  }

  Widget _buildSubmitButton() {
    return SafeArea(
      top: false,
      child: Container(
        width: double.infinity,
        padding: EdgeInsets.fromLTRB(20.w, 12.h, 20.w, 16.h),
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFF5F5F5))),
        ),
        child: SizedBox(
          height: 48.h,
          child: ElevatedButton(
            onPressed: _isSubmitting ? null : _submit,
            style: ElevatedButton.styleFrom(
              elevation: 0,
              backgroundColor: const Color(0xFFFFB21A),
              disabledBackgroundColor: const Color(0xFFFFD680),
              foregroundColor: Colors.black,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(10.r),
              ),
            ),
            child: _isSubmitting
                ? SizedBox(
                    width: 20.w,
                    height: 20.w,
                    child: const CircularProgressIndicator(
                      strokeWidth: 2,
                      color: Colors.black,
                    ),
                  )
                : Text(
                    '提交申请',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

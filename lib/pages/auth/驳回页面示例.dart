import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'shop_info_form_page.dart';

/// 申请驳回结果页面
class ApplicationRejectedPage extends StatelessWidget {
  final int applicationId;
  final String restaurantName;
  final String submittedTime;
  final List<String> rejectionReasons; // 驳回原因列表
  final String auditNotes; // 审核备注

  const ApplicationRejectedPage({
    Key? key,
    required this.applicationId,
    required this.restaurantName,
    required this.submittedTime,
    required this.rejectionReasons,
    required this.auditNotes,
  }) : super(key: key);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios, color: Colors.black87),
          onPressed: () => Get.back(),
        ),
        title: Text(
          '审核不通过',
          style: TextStyle(color: Colors.black87, fontSize: 18),
        ),
        centerTitle: true,
      ),
      body: SingleChildScrollView(
        padding: EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            SizedBox(height: 20),
            
            // 驳回图标
            Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.cancel,
                size: 60,
                color: Colors.red,
              ),
            ),
            
            SizedBox(height: 16),
            
            // 标题
            Text(
              '审核不通过',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            
            SizedBox(height: 8),
            
            Text(
              '请根据以下原因修改后重新提交',
              style: TextStyle(
                fontSize: 14,
                color: Colors.grey[600],
              ),
            ),
            
            SizedBox(height: 32),
            
            // 申请信息卡片
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.grey[50],
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '申请信息',
                    style: TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: 12),
                  _buildInfoRow('餐厅名称', restaurantName),
                  _buildInfoRow('申报时间', submittedTime),
                  _buildInfoRow('申请人员', '-'),
                ],
              ),
            ),
            
            SizedBox(height: 16),
            
            // 拒绝原因卡片
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.orange.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.orange.shade200),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.error_outline, color: Colors.orange, size: 20),
                      SizedBox(width: 8),
                      Text(
                        '拒绝原因',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.orange.shade900,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 12),
                  
                  // 显示驳回原因列表
                  ...rejectionReasons.map((reason) => Padding(
                    padding: EdgeInsets.only(bottom: 8),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(Icons.fiber_manual_record, size: 8, color: Colors.orange),
                        SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            _getReasonDisplay(reason),
                            style: TextStyle(
                              fontSize: 14,
                              color: Colors.orange.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )).toList(),
                ],
              ),
            ),
            
            SizedBox(height: 16),
            
            // 审核备注卡片
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.amber.shade50,
                borderRadius: BorderRadius.circular(8),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Icon(Icons.edit_note, color: Colors.amber.shade700, size: 20),
                      SizedBox(width: 8),
                      Text(
                        '审核备注1',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.amber.shade900,
                        ),
                      ),
                    ],
                  ),
                  SizedBox(height: 8),
                  Text(
                    auditNotes,
                    style: TextStyle(
                      fontSize: 14,
                      color: Colors.amber.shade900,
                      height: 1.5,
                    ),
                  ),
                ],
              ),
            ),
            
            SizedBox(height: 32),
            
            // 按钮组
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () {
                      // 联系客服逻辑
                      Fluttertoast.showToast(msg: '客服功能开发中');
                    },
                    style: OutlinedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      side: BorderSide(color: Colors.blue),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      '联系客服',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.blue,
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 16),
                Expanded(
                  child: ElevatedButton(
                    onPressed: () => _handleEditApplication(context),
                    style: ElevatedButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 14),
                      backgroundColor: Colors.blue,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8),
                      ),
                    ),
                    child: Text(
                      '修改申请',
                      style: TextStyle(
                        fontSize: 16,
                        color: Colors.white,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            
            SizedBox(height: 40),
          ],
        ),
      ),
    );
  }

  /// 构建信息行
  Widget _buildInfoRow(String label, String value) {
    return Padding(
      padding: EdgeInsets.only(bottom: 8),
      child: Row(
        children: [
          Icon(Icons.circle, size: 6, color: Colors.grey),
          SizedBox(width: 8),
          Text(
            label,
            style: TextStyle(
              fontSize: 14,
              color: Colors.grey[600],
            ),
          ),
          Spacer(),
          Text(
            value,
            style: TextStyle(
              fontSize: 14,
              color: Colors.black87,
            ),
          ),
        ],
      ),
    );
  }

  /// 获取驳回原因的中文显示
  String _getReasonDisplay(String reasonCode) {
    const reasonMap = {
      'license_unclear': '营业执照图片不清晰',
      'license_expired': '营业执照过期',
      'license_missing': '营业执照缺失',
      'food_license_unclear': '食品经营许可证图片不清晰',
      'food_license_expired': '食品经营许可证已过期',
      'food_license_missing': '食品经营许可证缺失',
      'storefront_unclear': '门头照片不清晰',
      'interior_nonconformant': '店内环境不符合要求',
      'contact_invalid': '联系方式无效',
      'materials_incomplete': '材料不完整',
      'application_info_error': '申请信息填写错误',
    };
    return reasonMap[reasonCode] ?? reasonCode;
  }

  /// 处理修改申请
  Future<void> _handleEditApplication(BuildContext context) async {
    try {
      // 显示加载对话框
      Get.dialog(
        Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );
      
      final apiService = ApiService();
      
      // 1. 调用 editable_fields 接口获取可编辑字段列表
      final editableResponse = await apiService.get(
        '/api/v1/platform/merchant-applications/$applicationId/editable_fields/',
      );
      
      // 2. 调用申请详情接口获取完整数据
      final detailResponse = await apiService.get(
        '/api/v1/platform/merchant-applications/$applicationId/',
      );
      
      Get.back(); // 关闭加载对话框
      
      if (editableResponse['code'] == 200 && detailResponse['code'] == 200) {
        final editableData = editableResponse['data'];
        final applicationData = detailResponse['data'];
        
        // 获取可编辑字段列表
        List<String> editableFields = [];
        if (editableData['fields'] != null) {
          editableFields = List<String>.from(editableData['fields']);
        }
        
        print('✅ 获取成功');
        print('可编辑字段: $editableFields');
        print('驳回原因: ${editableData['rejection_categories']}');
        print('审核备注: ${editableData['audit_notes']}');
        
        // 3. 跳转到修改页面
        Get.to(() => ShopInfoFormPage(
          isEdit: true,
          applicationId: applicationId,
          initialData: applicationData,
          editableFields: editableFields,
        ));
      } else {
        Fluttertoast.showToast(
          msg: editableResponse['message'] ?? detailResponse['message'] ?? '获取数据失败',
        );
      }
    } catch (e) {
      Get.back(); // 关闭加载对话框（如果还在显示）
      print('❌ 错误: $e');
      Fluttertoast.showToast(msg: '操作失败：$e');
    }
  }
}

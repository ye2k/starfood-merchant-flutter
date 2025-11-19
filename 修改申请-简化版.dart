/// 修改申请的正确实现方式（简化版）
/// 
/// 后端已修改：获取申请详情时自动返回可编辑字段信息
/// 前端只需要调用一个接口即可

import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';

// ========================================
// 示例1：从驳回详情页跳转
// ========================================
class ApplicationRejectedPage extends StatelessWidget {
  final int applicationId;
  
  const ApplicationRejectedPage({Key? key, required this.applicationId}) : super(key: key);
  
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text('审核结果')),
      body: Column(
        children: [
          // ... 显示驳回信息 ...
          
          ElevatedButton(
            onPressed: () => _handleEditApplication(context),
            child: Text('修改申请'),
          ),
        ],
      ),
    );
  }
  
  /// 🆕 修改申请 - 简化版（只需调用一个API）
  Future<void> _handleEditApplication(BuildContext context) async {
    try {
      // 显示加载
      Get.dialog(
        Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );
      
      final apiService = ApiService();
      
      // ⭐ 只需要调用详情接口，后端会自动返回可编辑字段信息
      final response = await apiService.get(
        '/api/v1/platform/merchant-applications/$applicationId/',
      );
      
      Get.back(); // 关闭加载
      
      if (response['code'] == 200) {
        final data = response['data'];
        
        // ⭐ 从返回数据中提取可编辑字段列表
        List<String> editableFields = [];
        if (data['editable_info'] != null && 
            data['editable_info']['editable'] == true &&
            data['editable_info']['fields'] != null) {
          editableFields = List<String>.from(data['editable_info']['fields']);
        }
        
        // 🐛 调试输出
        print('📋 申请状态: ${data['status']}');
        print('✏️ 可编辑: ${data['editable_info']['editable']}');
        print('📝 可编辑字段: $editableFields');
        if (data['editable_info']['rejection_info'] != null) {
          print('⚠️ 驳回原因: ${data['editable_info']['rejection_info']['audit_notes']}');
        }
        
        // ⭐ 跳转到修改页面
        Get.to(() => ShopInfoFormPage(
          isEdit: true,
          applicationId: applicationId,
          initialData: data,
          editableFields: editableFields,  // ← 传递可编辑字段列表
        ));
      } else {
        Fluttertoast.showToast(msg: response['message'] ?? '获取数据失败');
      }
    } catch (e) {
      Get.back();
      print('❌ 错误: $e');
      Fluttertoast.showToast(msg: '操作失败：$e');
    }
  }
}

// ========================================
// 示例2：从申请列表页跳转
// ========================================
class MyApplicationsPage extends StatelessWidget {
  void _handleViewApplication(int applicationId) async {
    try {
      Get.dialog(
        Center(child: CircularProgressIndicator()),
        barrierDismissible: false,
      );
      
      final apiService = ApiService();
      final response = await apiService.get(
        '/api/v1/platform/merchant-applications/$applicationId/',
      );
      
      Get.back();
      
      if (response['code'] == 200) {
        final data = response['data'];
        final status = data['status'];
        
        // 如果是驳回状态，跳转到修改页面
        if (status == 'rejected') {
          List<String> editableFields = [];
          if (data['editable_info'] != null && 
              data['editable_info']['fields'] != null) {
            editableFields = List<String>.from(data['editable_info']['fields']);
          }
          
          Get.to(() => ShopInfoFormPage(
            isEdit: true,
            applicationId: applicationId,
            initialData: data,
            editableFields: editableFields,
          ));
        } else {
          // 其他状态，跳转到详情查看页
          Get.to(() => ApplicationDetailPage(data: data));
        }
      }
    } catch (e) {
      Get.back();
      Fluttertoast.showToast(msg: '操作失败');
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Container();
  }
}

// ========================================
// 后端返回数据示例
// ========================================
/*
{
  "code": 200,
  "message": "获取成功",
  "data": {
    "id": 2,
    "status": "rejected",
    "restaurant_name": "测试餐厅",
    ... 其他字段 ...
    
    // 🆕 新增的可编辑信息
    "editable_info": {
      "editable": true,
      "fields": ["business_license_image", "food_license_image"],
      "rejection_info": {
        "categories": ["license_unclear", "food_license_expired"],
        "audit_notes": "营业执照和食品许可证需要重新上传",
        "audit_time": 1763538112,
        "hint": "只有以下字段需要修改，其他字段已审核通过"
      }
    }
  }
}
*/

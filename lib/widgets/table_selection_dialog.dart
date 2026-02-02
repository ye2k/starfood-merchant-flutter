import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import '../services/api_service.dart';
import '../config/api_config.dart';
import 'dart:convert';

/// 桌号选择弹窗组件
class TableSelectionDialog {
  /// 显示桌号选择弹窗
  static Future<TableSelectionResult?> showTableSelectionDialog({
    required BuildContext context,
    required String? restaurantType,
    required int? restaurantId,
    String? successMessage,
    bool showVerificationSuccess = true,
    String confirmButtonText = '确认到店',
    Color? confirmButtonColor,
  }) async {
    final apiService = ApiService();

    // 获取座位配置
    List<Map<String, dynamic>> seatAreas = [];

    try {
      print('开始加载座位配置...');
      print('餐厅类型: $restaurantType, 餐厅ID: $restaurantId');

      if (restaurantType != null && restaurantId != null) {
        // 调用API获取餐厅预约配置
        final response = await apiService.get(
          ApiConfig.restaurantBookingConfig,
          params: {
            'restaurant_type': restaurantType,
            'restaurant_id': restaurantId.toString(),
          },
        );

        print('API响应: ${response.data}');

        if (response.data['success'] == true && response.data['data'] != null) {
          final bookingConfig = response.data['data']['booking_config'];
          print('获取到预约配置: $bookingConfig');

          if (bookingConfig != null && bookingConfig['seats'] != null) {
            dynamic seatsData = bookingConfig['seats'];
            print('seats数据类型: ${seatsData.runtimeType}');

            // 判断是字符串还是已经解析过的对象
            if (seatsData is String) {
              print('seats是字符串，需要解析');
              seatsData = json.decode(seatsData);
            }

            print('解析后的seatsData: $seatsData');

            if (seatsData is List) {
              print('seatsData是列表，长度: ${seatsData.length}');
              for (var area in seatsData) {
                String areaName = area['name']?.toString() ?? '未命名区域';
                List<String> tables = [];
                if (area['tables'] != null && area['tables'] is List) {
                  for (var table in area['tables']) {
                    if (table['name'] != null) {
                      tables.add(table['name'].toString());
                    }
                  }
                }
                if (tables.isNotEmpty) {
                  seatAreas.add({
                    'name': areaName,
                    'tables': tables,
                  });
                  print('添加区域: $areaName, 桌号数量: ${tables.length}');
                }
              }
            }

            print('最终获取到的分区数: ${seatAreas.length}');
          } else {
            print('booking_config 或 seats 为空');
          }
        } else {
          print('API返回失败: ${response.data['message']}');
        }
      } else {
        print('餐厅信息不完整: type=$restaurantType, id=$restaurantId');
      }
    } catch (e, stackTrace) {
      print('加载座位配置失败: $e');
      print('堆栈: $stackTrace');
    }

    String? selectedTable;
    int selectedAreaIndex = 0;
    final manualInputController = TextEditingController();

    return showDialog<TableSelectionResult>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          // 获取当前分区的桌号列表
          List<String> currentTables = seatAreas.isNotEmpty
              ? List<String>.from(seatAreas[selectedAreaIndex]['tables'])
              : [];

          return Dialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(20.r),
            ),
            child: Container(
              padding: EdgeInsets.all(24.w),
              constraints: BoxConstraints(maxHeight: 650.h),
              child: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    // 顶部图标
                    Container(
                      width: 64.w,
                      height: 64.w,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [Color(0xFF2196F3), Color(0xFF1976D2)],
                        ),
                        shape: BoxShape.circle,
                        boxShadow: [
                          BoxShadow(
                            color: const Color(0xFF2196F3).withOpacity(0.3),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Icon(
                        Icons.person_pin_circle,
                        size: 36.sp,
                        color: Colors.white,
                      ),
                    ),
                    SizedBox(height: 20.h),

                    // 标题
                    Text(
                      '选择桌号',
                      style: TextStyle(
                        fontSize: 20.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                        letterSpacing: 0.5,
                      ),
                    ),
                    SizedBox(height: 8.h),

                    // 成功提示或自定义副标题
                    if (showVerificationSuccess)
                      Text(
                        successMessage ?? '验证成功！请为顾客选择桌号',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.green[600],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    SizedBox(height: 16.h),

                    // 桌号选择（必填）
                    if (seatAreas.isNotEmpty) ...[
                      // 标题
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Row(
                          children: [
                            Text(
                              '桌号',
                              style: TextStyle(
                                fontSize: 14.sp,
                                fontWeight: FontWeight.w600,
                                color: Colors.grey[800],
                              ),
                            ),
                            Text(
                              '（选填）',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      SizedBox(height: 12.h),

                      // 分区切换（如果有多个分区）
                      if (seatAreas.length > 1) ...[
                        SingleChildScrollView(
                          scrollDirection: Axis.horizontal,
                          child: Row(
                            children: List.generate(seatAreas.length, (index) {
                              bool isAreaSelected = selectedAreaIndex == index;
                              return Padding(
                                padding: EdgeInsets.only(right: 8.w),
                                child: GestureDetector(
                                  onTap: () {
                                    setState(() {
                                      selectedAreaIndex = index;
                                      // 切换分区时不清空选择，让用户可以跨区比较
                                    });
                                  },
                                  child: Container(
                                    padding: EdgeInsets.symmetric(
                                      horizontal: 16.w,
                                      vertical: 8.h,
                                    ),
                                    decoration: BoxDecoration(
                                      color: isAreaSelected
                                          ? const Color(0xFF2196F3)
                                          : Colors.grey[100],
                                      borderRadius: BorderRadius.circular(20.r),
                                    ),
                                    child: Text(
                                      seatAreas[index]['name'],
                                      style: TextStyle(
                                        fontSize: 13.sp,
                                        fontWeight: isAreaSelected
                                            ? FontWeight.bold
                                            : FontWeight.normal,
                                        color: isAreaSelected
                                            ? Colors.white
                                            : Colors.grey[700],
                                      ),
                                    ),
                                  ),
                                ),
                              );
                            }),
                          ),
                        ),
                        SizedBox(height: 12.h),
                      ],

                      // 桌号横向滚动选择
                      SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: Row(
                          children: currentTables.map((table) {
                            bool isSelected = selectedTable == table;
                            return Padding(
                              padding: EdgeInsets.only(right: 8.w),
                              child: GestureDetector(
                                onTap: () {
                                  setState(() {
                                    selectedTable = table;
                                    manualInputController.clear();
                                  });
                                },
                                child: Container(
                                  padding: EdgeInsets.symmetric(
                                    horizontal: 16.w,
                                    vertical: 10.h,
                                  ),
                                  decoration: BoxDecoration(
                                    color: isSelected
                                        ? const Color(0xFF2196F3)
                                        : Colors.white,
                                    border: Border.all(
                                      color: isSelected
                                          ? const Color(0xFF2196F3)
                                          : Colors.grey[300]!,
                                      width: 1.5,
                                    ),
                                    borderRadius: BorderRadius.circular(8.r),
                                  ),
                                  child: Text(
                                    table,
                                    style: TextStyle(
                                      fontSize: 14.sp,
                                      fontWeight: isSelected
                                          ? FontWeight.bold
                                          : FontWeight.normal,
                                      color: isSelected
                                          ? Colors.white
                                          : Colors.grey[700],
                                    ),
                                  ),
                                ),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      SizedBox(height: 12.h),

                      // 手动输入按钮（单独一行）
                      GestureDetector(
                        onTap: () {
                          // 弹出手动输入对话框
                          showDialog(
                            context: context,
                            barrierDismissible: false,
                            builder: (dialogContext) => Dialog(
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(24.r),
                              ),
                              elevation: 0,
                              backgroundColor: Colors.transparent,
                              child: Container(
                                padding: EdgeInsets.all(24.w),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    begin: Alignment.topLeft,
                                    end: Alignment.bottomRight,
                                    colors: [Colors.white, Color(0xFFFAFAFA)],
                                  ),
                                  borderRadius: BorderRadius.circular(24.r),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 20,
                                      offset: const Offset(0, 10),
                                    ),
                                  ],
                                ),
                                child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    // 顶部图标
                                    Container(
                                      width: 80.w,
                                      height: 80.w,
                                      decoration: BoxDecoration(
                                        gradient: const LinearGradient(
                                          begin: Alignment.topLeft,
                                          end: Alignment.bottomRight,
                                          colors: [
                                            Color(0xFF2196F3),
                                            Color(0xFF1976D2)
                                          ],
                                        ),
                                        shape: BoxShape.circle,
                                        boxShadow: [
                                          BoxShadow(
                                            color: const Color(0xFF2196F3)
                                                .withOpacity(0.3),
                                            blurRadius: 15,
                                            offset: const Offset(0, 5),
                                          ),
                                        ],
                                      ),
                                      child: Icon(
                                        Icons.edit_location_alt_rounded,
                                        size: 36.sp,
                                        color: Colors.white,
                                      ),
                                    ),
                                    SizedBox(height: 24.h),

                                    Text(
                                      '手动输入桌号',
                                      style: TextStyle(
                                        fontSize: 24.sp,
                                        fontWeight: FontWeight.w700,
                                        color: Colors.black87,
                                        letterSpacing: 0.5,
                                      ),
                                    ),
                                    SizedBox(height: 8.h),

                                    Text(
                                      '请输入准确的桌号',
                                      style: TextStyle(
                                        fontSize: 14.sp,
                                        color: Colors.grey[600],
                                      ),
                                    ),
                                    SizedBox(height: 28.h),

                                    // 输入框
                                    Container(
                                      decoration: BoxDecoration(
                                        color: Colors.grey[50],
                                        borderRadius:
                                            BorderRadius.circular(16.r),
                                        border: Border.all(
                                            color: Colors.grey[200]!, width: 1),
                                      ),
                                      child: TextField(
                                        controller: manualInputController,
                                        autofocus: true,
                                        textAlign: TextAlign.center,
                                        style: TextStyle(
                                          fontSize: 24.sp,
                                          fontWeight: FontWeight.w700,
                                          color: Colors.black87,
                                          letterSpacing: 2,
                                        ),
                                        decoration: InputDecoration(
                                          hintText: '桌号',
                                          hintStyle: TextStyle(
                                            color: Colors.grey[400],
                                            fontSize: 18.sp,
                                            fontWeight: FontWeight.w500,
                                          ),
                                          prefixIcon: Container(
                                            margin: EdgeInsets.all(12.w),
                                            padding: EdgeInsets.all(8.w),
                                            decoration: BoxDecoration(
                                              color: Colors.blue[100],
                                              borderRadius:
                                                  BorderRadius.circular(12.r),
                                            ),
                                            child: Icon(
                                              Icons.table_restaurant_outlined,
                                              size: 20.sp,
                                              color: Colors.blue[700],
                                            ),
                                          ),
                                          border: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(16.r),
                                            borderSide: BorderSide.none,
                                          ),
                                          focusedBorder: OutlineInputBorder(
                                            borderRadius:
                                                BorderRadius.circular(16.r),
                                            borderSide: BorderSide(
                                              color: const Color(0xFF2196F3),
                                              width: 2,
                                            ),
                                          ),
                                          contentPadding: EdgeInsets.symmetric(
                                            horizontal: 20.w,
                                            vertical: 20.h,
                                          ),
                                          filled: true,
                                          fillColor: Colors.grey[50],
                                        ),
                                      ),
                                    ),
                                    SizedBox(height: 32.h),

                                    // 按钮组
                                    Row(
                                      children: [
                                        Expanded(
                                          child: Container(
                                            height: 50.h,
                                            decoration: BoxDecoration(
                                              borderRadius:
                                                  BorderRadius.circular(16.r),
                                              border: Border.all(
                                                  color: Colors.grey[300]!,
                                                  width: 1.5),
                                            ),
                                            child: TextButton(
                                              onPressed: () =>
                                                  Navigator.pop(dialogContext),
                                              style: TextButton.styleFrom(
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16.r),
                                                ),
                                              ),
                                              child: Text(
                                                '取消',
                                                style: TextStyle(
                                                  fontSize: 16.sp,
                                                  color: Colors.grey[700],
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                        SizedBox(width: 16.w),
                                        Expanded(
                                          child: Container(
                                            height: 50.h,
                                            decoration: BoxDecoration(
                                              gradient: const LinearGradient(
                                                colors: [
                                                  Color(0xFF2196F3),
                                                  Color(0xFF1976D2)
                                                ],
                                              ),
                                              borderRadius:
                                                  BorderRadius.circular(16.r),
                                              boxShadow: [
                                                BoxShadow(
                                                  color: const Color(0xFF2196F3)
                                                      .withOpacity(0.4),
                                                  blurRadius: 8,
                                                  offset: const Offset(0, 4),
                                                ),
                                              ],
                                            ),
                                            child: ElevatedButton(
                                              onPressed: () {
                                                if (manualInputController.text
                                                    .trim()
                                                    .isNotEmpty) {
                                                  setState(() {
                                                    selectedTable =
                                                        manualInputController
                                                            .text
                                                            .trim();
                                                  });
                                                  Navigator.pop(dialogContext);
                                                } else {
                                                  ScaffoldMessenger.of(context)
                                                      .showSnackBar(
                                                    SnackBar(
                                                      content:
                                                          const Text('请输入桌号'),
                                                      backgroundColor:
                                                          Colors.orange,
                                                      behavior: SnackBarBehavior
                                                          .floating,
                                                      shape:
                                                          RoundedRectangleBorder(
                                                        borderRadius:
                                                            BorderRadius
                                                                .circular(12.r),
                                                      ),
                                                    ),
                                                  );
                                                }
                                              },
                                              style: ElevatedButton.styleFrom(
                                                backgroundColor:
                                                    Colors.transparent,
                                                elevation: 0,
                                                shadowColor: Colors.transparent,
                                                shape: RoundedRectangleBorder(
                                                  borderRadius:
                                                      BorderRadius.circular(
                                                          16.r),
                                                ),
                                              ),
                                              child: Text(
                                                '确定',
                                                style: TextStyle(
                                                  fontSize: 16.sp,
                                                  color: Colors.white,
                                                  fontWeight: FontWeight.w700,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          );
                        },
                        child: Container(
                          width: double.infinity,
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          decoration: BoxDecoration(
                            color: Colors.grey[50],
                            border: Border.all(
                              color: Colors.grey[300]!,
                              width: 1,
                            ),
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.add,
                                size: 18.sp,
                                color: Colors.grey[600],
                              ),
                              SizedBox(width: 6.w),
                              Text(
                                '手动输入',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),

                      // 显示已选桌号
                      if (selectedTable != null &&
                          selectedTable!.isNotEmpty) ...[
                        SizedBox(height: 12.h),
                        Container(
                          width: double.infinity,
                          padding: EdgeInsets.all(12.w),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(8.r),
                            border: Border.all(color: Colors.green[200]!),
                          ),
                          child: Row(
                            children: [
                              Icon(
                                Icons.check_circle,
                                size: 18.sp,
                                color: Colors.green[700],
                              ),
                              SizedBox(width: 8.w),
                              Text(
                                '已选桌号：',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: Colors.green[700],
                                ),
                              ),
                              Text(
                                selectedTable!,
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[800],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                      SizedBox(height: 16.h),
                    ],

                    // 提示文字
                    Text(
                      '确认用户已到店？',
                      style: TextStyle(
                        fontSize: 15.sp,
                        color: Colors.grey[700],
                        height: 1.5,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    SizedBox(height: 16.h),

                    // 按钮组
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () => Navigator.pop(context, null),
                            style: OutlinedButton.styleFrom(
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                              side: BorderSide(
                                color: Colors.grey[300]!,
                                width: 1.5,
                              ),
                            ),
                            child: Text(
                              '取消',
                              style: TextStyle(
                                fontSize: 15.sp,
                                color: Colors.grey[700],
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                        ),
                        SizedBox(width: 12.w),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () {
                              Navigator.pop(
                                  context,
                                  TableSelectionResult(
                                    selectedTable: selectedTable,
                                    confirmed: true,
                                  ));
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor:
                                  confirmButtonColor ?? const Color(0xFF2196F3),
                              padding: EdgeInsets.symmetric(vertical: 14.h),
                              elevation: 0,
                              shadowColor: (confirmButtonColor ??
                                      const Color(0xFF2196F3))
                                  .withOpacity(0.3),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12.r),
                              ),
                            ),
                            child: Text(
                              confirmButtonText,
                              style: TextStyle(
                                fontSize: 15.sp,
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

/// 桌号选择结果
class TableSelectionResult {
  final String? selectedTable;
  final bool confirmed;

  TableSelectionResult({
    this.selectedTable,
    required this.confirmed,
  });
}

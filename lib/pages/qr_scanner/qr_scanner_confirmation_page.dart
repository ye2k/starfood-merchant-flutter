import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import '../../services/api_service.dart';

class QRScannerConfirmationPage extends StatefulWidget {
  final String verificationCode;

  const QRScannerConfirmationPage({
    Key? key,
    required this.verificationCode,
  }) : super(key: key);

  @override
  State<QRScannerConfirmationPage> createState() =>
      _QRScannerConfirmationPageState();
}

class _QRScannerConfirmationPageState extends State<QRScannerConfirmationPage> {
  final ApiService _apiService = ApiService();
  bool _isLoading = true;
  bool _isConfirming = false;
  Map<String, dynamic>? _reservationData;
  String? _errorMessage;

  @override
  void initState() {
    super.initState();
    _fetchReservationInfo();
  }

  // 根据验证码获取预约信息
  Future<void> _fetchReservationInfo() async {
    try {
      setState(() {
        _isLoading = true;
        _errorMessage = null;
      });

      print('🔍 [扫码确认] 查询验证码: ${widget.verificationCode}');

      // 调用后端API获取预约信息
      final response = await _apiService.post(
        '/restaurant/reservations/checkin-info/',
        data: {
          'verification_code': widget.verificationCode,
        },
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        setState(() {
          _reservationData = response.data['data'];
          _isLoading = false;
        });
        print('✅ [扫码确认] 获取预约信息成功');
      } else {
        setState(() {
          _errorMessage = response.data['message'] ?? '获取预约信息失败';
          _isLoading = false;
        });
      }
    } catch (e) {
      print('❌ [扫码确认] 获取预约信息失败: $e');
      setState(() {
        _errorMessage = '网络错误，请重试';
        _isLoading = false;
      });
    }
  }

  // 确认到店（验证成功后弹出桌号选择）
  Future<void> _confirmArrival() async {
    if (_reservationData == null) return;

    try {
      setState(() {
        _isConfirming = true;
      });

      // 验证成功，显示成功提示
      Fluttertoast.showToast(
        msg: '验证成功！',
        backgroundColor: Colors.green,
        textColor: Colors.white,
      );

      // 弹出桌号选择对话框
      final selectedTable = await _showTableSelectionDialog();

      // 调用最终确认API
      await _finalConfirmArrival(selectedTable);
    } catch (e) {
      print('❌ [扫码确认] 验证失败: $e');
      Fluttertoast.showToast(
        msg: '验证失败，请重试',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      setState(() {
        _isConfirming = false;
      });
    }
  }

  // 显示桌号选择对话框
  Future<String?> _showTableSelectionDialog() async {
    final tableController = TextEditingController();

    return await showDialog<String>(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(20.r),
        ),
        child: Container(
          padding: EdgeInsets.all(24.w),
          constraints: BoxConstraints(maxWidth: 400.w),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 图标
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
                  Icons.table_restaurant,
                  size: 32.sp,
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
                ),
              ),
              SizedBox(height: 8.h),

              Text(
                '请为顾客安排桌号（可选）',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
                textAlign: TextAlign.center,
              ),
              SizedBox(height: 24.h),

              // 桌号输入框
              Container(
                decoration: BoxDecoration(
                  color: Colors.blue[50],
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(color: Colors.blue[200]!, width: 1),
                ),
                child: TextField(
                  controller: tableController,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.w600,
                  ),
                  decoration: InputDecoration(
                    hintText: '输入桌号（可留空）',
                    hintStyle: TextStyle(
                      color: Colors.grey[400],
                      fontSize: 14.sp,
                    ),
                    border: InputBorder.none,
                    contentPadding: EdgeInsets.all(16.w),
                  ),
                ),
              ),
              SizedBox(height: 20.h),

              // 按钮
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context, null),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8.r),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 12.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () {
                        String tableNumber = tableController.text.trim();
                        Navigator.pop(
                            context, tableNumber.isEmpty ? null : tableNumber);
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: const Color(0xFF2196F3),
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                      ),
                      child: Text(
                        '确认到店',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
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
  }

  // 最终确认到店
  Future<void> _finalConfirmArrival(String? tableNumber) async {
    if (_reservationData == null) return;

    try {
      final reservationId = _reservationData!['reservation_id'];
      print('🎯 [扫码确认] 最终确认到店 - 预约ID: $reservationId, 桌号: $tableNumber');

      // 调用后端API确认到店
      final response = await _apiService.post(
        '/restaurant/reservations/update/',
        data: {
          'reservation_id': reservationId,
          'action': 'arrived',
          'verification_code': widget.verificationCode,
          if (tableNumber != null) 'table_name': tableNumber,
        },
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        // 确认成功
        String successMessage = '顾客已确认到店';
        if (tableNumber != null && tableNumber.isNotEmpty) {
          successMessage += '，桌号：$tableNumber';
        }

        Fluttertoast.showToast(
          msg: successMessage,
          backgroundColor: Colors.green,
          textColor: Colors.white,
          toastLength: Toast.LENGTH_LONG,
        );

        // 返回上级页面
        Navigator.of(context).pop();
        Navigator.of(context).pop(); // 同时关闭扫码页面
      } else {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '确认失败，请重试',
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } catch (e) {
      print('❌ [扫码确认] 确认到店失败: $e');
      Fluttertoast.showToast(
        msg: '网络错误，请重试',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('确认到店'),
        backgroundColor: const Color(0xFFFF6B35),
        foregroundColor: Colors.white,
        elevation: 0,
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_isLoading) {
      return _buildLoadingState();
    }

    if (_errorMessage != null) {
      return _buildErrorState();
    }

    if (_reservationData != null) {
      return _buildConfirmationState();
    }

    return const SizedBox.shrink();
  }

  // 加载状态
  Widget _buildLoadingState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          CircularProgressIndicator(
            valueColor: AlwaysStoppedAnimation<Color>(
              const Color(0xFFFF6B35),
            ),
          ),
          SizedBox(height: 20.h),
          Text(
            '正在获取预约信息...',
            style: TextStyle(
              fontSize: 16.sp,
              color: Colors.grey[600],
            ),
          ),
        ],
      ),
    );
  }

  // 错误状态
  Widget _buildErrorState() {
    return Center(
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.error_outline,
              size: 80.sp,
              color: Colors.red[400],
            ),
            SizedBox(height: 20.h),
            Text(
              _errorMessage!,
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 18.sp,
                color: Colors.red[600],
                fontWeight: FontWeight.w600,
              ),
            ),
            SizedBox(height: 30.h),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                onPressed: _fetchReservationInfo,
                icon: Icon(Icons.refresh, size: 20.sp),
                label: Text(
                  '重新获取',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  foregroundColor: Colors.white,
                  padding: EdgeInsets.symmetric(vertical: 14.h),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12.r),
                  ),
                ),
              ),
            ),
            SizedBox(height: 16.h),
            TextButton(
              onPressed: () => Navigator.of(context).pop(),
              child: Text(
                '返回重新扫码',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.grey[600],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // 确认状态
  Widget _buildConfirmationState() {
    final reservation = _reservationData!;
    final reservationDate = reservation['reservation_date'] ?? '';
    final reservationTime = reservation['reservation_time'] ?? '';
    final partySize = reservation['party_size'] ?? 0;
    final phoneNumber = reservation['phone_number'] ?? '';
    final userName = reservation['user_name'] ?? '顾客123';
    print('🔍 [API返回数据] $reservation');
    // 格式化手机号（中间四位用*代替）
    final maskedPhone = phoneNumber.length >= 7
        ? '${phoneNumber.substring(0, 3)}****${phoneNumber.substring(phoneNumber.length - 4)}'
        : phoneNumber;

    return SingleChildScrollView(
      child: Padding(
        padding: EdgeInsets.all(20.w),
        child: Column(
          children: [
            // 成功图标
            Container(
              width: 80.w,
              height: 80.w,
              decoration: BoxDecoration(
                color: Colors.green.shade50,
                shape: BoxShape.circle,
              ),
              child: Icon(
                Icons.check_circle,
                size: 50.sp,
                color: Colors.green,
              ),
            ),
            SizedBox(height: 20.h),

            // 标题
            Text(
              '扫码成功',
              style: TextStyle(
                fontSize: 24.sp,
                fontWeight: FontWeight.bold,
                color: Colors.black87,
              ),
            ),
            SizedBox(height: 8.h),
            Text(
              '请确认以下预约信息',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.grey[600],
              ),
            ),
            SizedBox(height: 30.h),

            // 预约信息卡片
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(24.w),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16.r),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.08),
                    blurRadius: 20,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 预约时间
                  _buildInfoRow(
                    Icons.access_time,
                    '预约时间',
                    '$reservationDate $reservationTime',
                    Colors.blue,
                  ),
                  SizedBox(height: 20.h),

                  // 就餐人数
                  _buildInfoRow(
                    Icons.people,
                    '就餐人数',
                    '$partySize人',
                    Colors.green,
                  ),
                  SizedBox(height: 20.h),

                  // 顾客姓名
                  _buildInfoRow(
                    Icons.person,
                    '顾客姓名',
                    userName,
                    Colors.purple,
                  ),
                  SizedBox(height: 20.h),

                  // 手机号码
                  _buildInfoRow(
                    Icons.phone,
                    '手机号码',
                    maskedPhone,
                    Colors.orange,
                  ),
                ],
              ),
            ),
            SizedBox(height: 30.h),

            // 确认问题
            Container(
              width: double.infinity,
              padding: EdgeInsets.all(20.w),
              decoration: BoxDecoration(
                color: const Color(0xFFFF6B35).withOpacity(0.1),
                borderRadius: BorderRadius.circular(12.r),
                border: Border.all(
                  color: const Color(0xFFFF6B35).withOpacity(0.3),
                  width: 1,
                ),
              ),
              child: Text(
                '确认顾客到店？',
                textAlign: TextAlign.center,
                style: TextStyle(
                  fontSize: 20.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFFFF6B35),
                ),
              ),
            ),
            SizedBox(height: 30.h),

            // 操作按钮
            Row(
              children: [
                Expanded(
                  child: TextButton(
                    onPressed: _isConfirming
                        ? null
                        : () => Navigator.of(context).pop(),
                    style: TextButton.styleFrom(
                      padding: EdgeInsets.symmetric(vertical: 16.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                        side: BorderSide(
                          color: Colors.grey[400]!,
                          width: 1,
                        ),
                      ),
                    ),
                    child: Text(
                      '取消',
                      style: TextStyle(
                        fontSize: 18.sp,
                        fontWeight: FontWeight.w600,
                        color: Colors.grey[600],
                      ),
                    ),
                  ),
                ),
                SizedBox(width: 16.w),
                Expanded(
                  child: ElevatedButton(
                    onPressed: _isConfirming ? null : _confirmArrival,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6B35),
                      foregroundColor: Colors.white,
                      padding: EdgeInsets.symmetric(vertical: 16.h),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                    ),
                    child: _isConfirming
                        ? SizedBox(
                            width: 20.w,
                            height: 20.w,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              valueColor:
                                  AlwaysStoppedAnimation<Color>(Colors.white),
                            ),
                          )
                        : Text(
                            '确认到店',
                            style: TextStyle(
                              fontSize: 18.sp,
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
    );
  }

  // 构建信息行
  Widget _buildInfoRow(
      IconData icon, String label, String value, Color iconColor) {
    return Row(
      children: [
        Container(
          padding: EdgeInsets.all(8.w),
          decoration: BoxDecoration(
            color: iconColor.withOpacity(0.1),
            borderRadius: BorderRadius.circular(8.r),
          ),
          child: Icon(
            icon,
            size: 20.sp,
            color: iconColor,
          ),
        ),
        SizedBox(width: 16.w),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 4.h),
              Text(
                value,
                style: TextStyle(
                  fontSize: 16.sp,
                  color: Colors.black87,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

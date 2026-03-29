import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:dio/dio.dart';
import '../../services/api_service.dart';
import '../../widgets/verification_dialogs.dart';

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
  bool _isDishListExpanded = false; // 菜品清单折叠状态

  @override
  void initState() {
    super.initState();
    _fetchReservationInfo();
  }

  @override
  void dispose() {
    super.dispose();
  }

  // 根据验证码获取预约信息
  Future<void> _fetchReservationInfo() async {
    try {
      setState(() {
        _isLoading = true;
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
        // 处理不同错误状态
        String errorMsg;
        if (response.statusCode == 404) {
          errorMsg = '验证码不存在或已失效，请检查验证码是否正确';
        } else if (response.statusCode == 400) {
          errorMsg = response.data['message'] ?? '验证码已过期或无效';
        } else {
          errorMsg = response.data['message'] ?? '验证失败，请重试';
        }

        // 显示错误弹窗，参考图2设计
        await VerificationDialogs.showErrorDialog(
          context: context,
          title: '验证失败',
          message: errorMsg,
          buttonText: '重新获取',
          onPressed: () {
            Navigator.of(context).pop(); // 关闭弹窗
            Navigator.of(context).pop(); // 返回扫码页面重新扫码
          },
        );
      }
    } catch (e) {
      setState(() {
        _isLoading = false;
      });

      print('❌ [扫码确认] 验证失败: $e');

      String errorMsg = '网络连接异常，请检查网络后重试';

      // 检查是否是DioException并获取状态码
      if (e is DioException && e.response != null) {
        final statusCode = e.response!.statusCode;
        print('❌ [扫码确认] DioException状态码: $statusCode');

        if (statusCode == 404) {
          errorMsg = '验证码不存在或已失效，请检查验证码是否正确';
        } else if (statusCode == 400) {
          final responseData = e.response!.data;
          errorMsg = responseData['message'] ?? '验证码已过期或无效';
        } else {
          final responseData = e.response!.data;
          errorMsg = responseData['message'] ?? '验证失败，请重试';
        }
      }

      // 显示错误弹窗，参考图2设计
      await VerificationDialogs.showErrorDialog(
        context: context,
        title: '验证失败',
        message: errorMsg,
        buttonText: '重新获取',
        onPressed: () {
          Navigator.of(context).pop(); // 关闭弹窗
          Navigator.of(context).pop(); // 返回扫码页面重新扫码
        },
      );
    }
  }

  // 确认到店/核销
  Future<void> _confirmArrival() async {
    if (_reservationData == null) return;

    final isActivityOrder = _reservationData!['is_activity_order'] == true;
    final isDineIn = _reservationData!['order_type'] == 'immediate';

    try {
      setState(() {
        _isConfirming = true;
      });

      if (isActivityOrder) {
        // 今天不买单订单：直接调用核销接口
        print('🎁 [今天不买单] 开始核销流程');
        await _verifyTodayNopayOrder();
      } else if (isDineIn) {
        // 堂食订单：直接核销，无需选择桌号
        print('🍽️ [堂食核销] 开始堂食核销流程');
        await _finalConfirmArrival(null);
      } else {
        // 普通预约订单：弹出桌号选择弹窗并确认到店
        String? selectedTable = await _showTableSelectionDialog();
        await _finalConfirmArrival(selectedTable);
      }
    } catch (e) {
      print('❌ [扫码确认] 操作失败: $e');
      Fluttertoast.showToast(
        msg: isActivityOrder ? '核销失败，请重试' : '确认失败，请重试',
        backgroundColor: Colors.red,
        textColor: Colors.white,
      );
    } finally {
      setState(() {
        _isConfirming = false;
      });
    }
  }

  // 核销今天不买单订单
  Future<void> _verifyTodayNopayOrder() async {
    try {
      print('🎁 [今天不买单] 调用核销接口');

      // 调用今天不买单核销API
      final response = await _apiService.post(
        '/order/today-nopay/verify/',
        data: {
          'qr_code': widget.verificationCode,
        },
      );

      if (response.statusCode == 200 && response.data['success'] == true) {
        final data = response.data['data'];
        final rank = data['rank'] ?? 1;

        print('✅ [今天不买单] 核销成功，排名: $rank');

        // 显示成功弹窗
        await showDialog(
          context: context,
          barrierDismissible: false,
          builder: (context) => AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(16.r),
            ),
            title: Row(
              children: [
                Icon(
                  Icons.celebration,
                  color: const Color(0xFF4CAF50),
                  size: 24.sp,
                ),
                SizedBox(width: 8.w),
                Text(
                  '🎉 核销成功',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: const Color(0xFF4CAF50),
                  ),
                ),
              ],
            ),
            content: Text(
              '恭喜顾客获得免单！\n今日第${rank}名免单用户',
              style: TextStyle(
                fontSize: 16.sp,
                color: Colors.black87,
              ),
              textAlign: TextAlign.center,
            ),
            actions: [
              ElevatedButton(
                onPressed: () {
                  Navigator.of(context).pop(); // 关闭弹窗
                  Navigator.of(context).pop(); // 返回扫码页面
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFF4CAF50),
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(8.r),
                  ),
                ),
                child: Text(
                  '完成',
                  style: TextStyle(fontSize: 16.sp),
                ),
              ),
            ],
          ),
        );
      } else {
        String errorMsg = response.data['message'] ?? '核销失败';
        print('❌ [今天不买单] 核销失败: $errorMsg');

        await VerificationDialogs.showErrorDialog(
          context: context,
          title: '核销失败',
          message: errorMsg,
          buttonText: '重试',
          onPressed: () {
            Navigator.of(context).pop(); // 关闭弹窗
          },
        );
      }
    } catch (e) {
      print('❌ [今天不买单] 核销异常: $e');
      String errorMsg = '网络连接异常，请检查网络后重试';

      if (e is DioException && e.response != null) {
        final responseData = e.response!.data;
        errorMsg = responseData['message'] ?? errorMsg;
      }

      await VerificationDialogs.showErrorDialog(
        context: context,
        title: '核销失败',
        message: errorMsg,
        buttonText: '重试',
        onPressed: () {
          Navigator.of(context).pop(); // 关闭弹窗
        },
      );
    }
  }

  // 显示桌号选择弹窗
  Future<String?> _showTableSelectionDialog() async {
    String? selectedTable;
    final TextEditingController customTableController = TextEditingController();
    final presetTables = ['大厅1', '大厅2', '大厅3', '大厅4', '大厅5', '大厅6'];

    return await showDialog<String?>(
      context: context,
      barrierDismissible: false,
      builder: (context) => StatefulBuilder(
        builder: (context, setModalState) => Dialog(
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

                // 预设桌号选项
                Text(
                  '预设桌号',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),

                Wrap(
                  spacing: 12.w,
                  runSpacing: 12.h,
                  children: presetTables.map((table) {
                    final isSelected = selectedTable == table;
                    return GestureDetector(
                      onTap: () {
                        setModalState(() {
                          selectedTable = isSelected ? null : table;
                          customTableController.clear();
                        });
                      },
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 16.w,
                          vertical: 12.h,
                        ),
                        decoration: BoxDecoration(
                          color: isSelected
                              ? const Color(0xFF2196F3)
                              : Colors.white,
                          borderRadius: BorderRadius.circular(8.r),
                          border: Border.all(
                            color: isSelected
                                ? const Color(0xFF2196F3)
                                : Colors.grey[300]!,
                            width: 1,
                          ),
                        ),
                        child: Text(
                          table,
                          style: TextStyle(
                            fontSize: 14.sp,
                            color: isSelected ? Colors.white : Colors.black87,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                SizedBox(height: 20.h),

                // 手动输入桌号
                Text(
                  '或手动输入',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.black87,
                  ),
                ),
                SizedBox(height: 12.h),

                Container(
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12.r),
                    border: Border.all(color: Colors.blue[200]!, width: 1),
                  ),
                  child: TextField(
                    controller: customTableController,
                    onChanged: (value) {
                      if (value.isNotEmpty) {
                        setModalState(() {
                          selectedTable = null;
                        });
                      }
                    },
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 16.sp,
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
                          '不选择',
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
                          String? finalTable;
                          if (selectedTable != null) {
                            finalTable = selectedTable;
                          } else if (customTableController.text
                              .trim()
                              .isNotEmpty) {
                            finalTable = customTableController.text.trim();
                          }
                          Navigator.pop(context, finalTable);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: const Color(0xFF2196F3),
                          padding: EdgeInsets.symmetric(vertical: 12.h),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(8.r),
                          ),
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
      ),
    );
  }

  // 最终确认到店/堂食核销
  Future<void> _finalConfirmArrival(String? tableNumber) async {
    if (_reservationData == null) return;

    final isDineIn = _reservationData!['order_type'] == 'immediate';

    try {
      final reservationId = _reservationData!['reservation_id'];
      print(
          '🎯 [扫码确认] 确认到店/核销 - 预约ID: $reservationId, 堂食: $isDineIn, 桌号: $tableNumber');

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
        String successMessage = isDineIn ? '堂食核销成功，订单已转为待支付' : '顾客已确认到店';
        if (!isDineIn && tableNumber != null && tableNumber.isNotEmpty) {
          successMessage += '，桌号：$tableNumber';
        }

        Fluttertoast.showToast(
          msg: successMessage,
          backgroundColor: Colors.green,
          textColor: Colors.white,
          toastLength: Toast.LENGTH_LONG,
        );

        Navigator.of(context).pop();
        Navigator.of(context).pop();
      } else {
        Fluttertoast.showToast(
          msg: response.data['message'] ?? '操作失败，请重试',
          backgroundColor: Colors.red,
          textColor: Colors.white,
        );
      }
    } catch (e) {
      print('❌ [扫码确认] 操作失败: $e');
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

    if (_reservationData != null) {
      return _buildConfirmationState();
    }

    // 如果没有数据也没有在加载，显示空白页面（错误已通过弹窗处理）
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

  // 确认状态
  Widget _buildConfirmationState() {
    final reservation = _reservationData!;
    final reservationDate = reservation['reservation_date'] ?? '';
    final reservationTime = reservation['reservation_time'] ?? '';
    final partySize = reservation['party_size'] ?? 0;
    final orderId =
        reservation['order_id'] ?? 'MS118767020696596398'; // 从API获取或使用默认值
    final totalAmount = reservation['total_amount'] ?? '492.00';
    final dishes = reservation['dishes'] ?? [];
    final note = reservation['note'] ?? ''; // 备注信息

    // 检查是否为今天不买单活动订单
    final isActivityOrder = reservation['is_activity_order'] == true;
    final activityStatus = reservation['activity_status'] ?? '';
    final isDineIn = reservation['order_type'] == 'immediate';

    print('🔍 [API返回数据] $reservation');
    print('🎁 [今天不买单] 是否活动订单: $isActivityOrder, 状态: $activityStatus');
    print('🍽️ [堂食订单] isDineIn: $isDineIn');

    // 主题色
    final Color themeColor = isActivityOrder
        ? const Color(0xFFFF6B35)
        : isDineIn
            ? const Color(0xFF27AE60)
            : const Color(0xFF2196F3);

    return Container(
      decoration: BoxDecoration(
        color: isActivityOrder
            ? const Color(0xFFFFF8E1)
            : isDineIn
                ? const Color(0xFFF0FFF4)
                : const Color(0xFFFFF5F5),
      ),
      child: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.all(20.w),
          child: Column(
            children: [
              // 成功图标
              // Container(
              //   width: 80.w,
              //   height: 80.w,
              //   decoration: BoxDecoration(
              //     color: isActivityOrder
              //         ? Colors.orange.shade50
              //         : isDineIn
              //             ? Colors.green.shade50
              //             : Colors.green.shade50,
              //     shape: BoxShape.circle,
              //   ),
              //   child: Icon(
              //     isActivityOrder
              //         ? Icons.celebration
              //         : isDineIn
              //             ? Icons.restaurant
              //             : Icons.check_circle,
              //     size: 50.sp,
              //     color: themeColor,
              //   ),
              // ),
              // SizedBox(height: 20.h),

              // 标题
              Text(
                isActivityOrder
                    ? '今天不买单订单'
                    : isDineIn
                        ? '堂食核销'
                        : '扫码成功',
                style: TextStyle(
                  fontSize: 24.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              SizedBox(height: 8.h),

              // 副标题
              Text(
                isActivityOrder
                    ? '恭喜！顾客获得免单机会'
                    : isDineIn
                        ? '请核销堂食订单，转为待支付'
                        : '请确认以下预约信息',
                style: TextStyle(
                  fontSize: 16.sp,
                  color: isActivityOrder
                      ? const Color(0xFFFF6B35)
                      : isDineIn
                          ? const Color(0xFF27AE60)
                          : Colors.grey[600],
                  fontWeight: (isActivityOrder || isDineIn)
                      ? FontWeight.w600
                      : FontWeight.normal,
                ),
              ),

              // 堂食标签
              if (isDineIn && !isActivityOrder) ...[
                SizedBox(height: 12.h),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF27AE60), Color(0xFF2ECC71)],
                    ),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.restaurant,
                        size: 16.sp,
                        color: Colors.white,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        '🍽️ 堂食即时订单',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              // 活动标签
              if (isActivityOrder) ...[
                SizedBox(height: 12.h),
                Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFFFF6B35), Color(0xFFFF8A50)],
                    ),
                    borderRadius: BorderRadius.circular(20.r),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.local_fire_department,
                        size: 16.sp,
                        color: Colors.white,
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        '🎉 今天不买单活动',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              SizedBox(height: 30.h),

              // 订单详情卡片（蓝色背景）
              _buildOrderDetailsCard(orderId, reservationDate, reservationTime,
                  partySize, totalAmount, dishes),
              SizedBox(height: 20.h),

              // 备注信息（如果有）
              if (note.isNotEmpty) ...[
                _buildNoteSection(note),
                SizedBox(height: 20.h),
              ],

              // 确认问题
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(20.w),
                decoration: BoxDecoration(
                  color: themeColor.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12.r),
                  border: Border.all(
                    color: themeColor.withOpacity(0.3),
                    width: 1,
                  ),
                ),
                child: Text(
                  isActivityOrder
                      ? '确认核销免单？'
                      : isDineIn
                          ? '确认核销堂食订单？'
                          : '确认顾客到店？',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 20.sp,
                    fontWeight: FontWeight.bold,
                    color: themeColor,
                  ),
                ),
              ),
              SizedBox(height: 30.h),

              // 操作按钮
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: _isConfirming
                          ? null
                          : () => Navigator.of(context).pop(),
                      style: OutlinedButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 16.h),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12.r),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 16.sp,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ),
                  SizedBox(width: 16.w),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: _isConfirming ? null : _confirmArrival,
                      style: ElevatedButton.styleFrom(
                        backgroundColor: themeColor,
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
                              child: const CircularProgressIndicator(
                                strokeWidth: 2,
                                valueColor:
                                    AlwaysStoppedAnimation<Color>(Colors.white),
                              ),
                            )
                          : Text(
                              isActivityOrder
                                  ? '确认核销'
                                  : isDineIn
                                      ? '确认核销'
                                      : '确认到店',
                              style: TextStyle(
                                fontSize: 16.sp,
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
  }

  // 构建订单详情卡片（蓝色背景）
  Widget _buildOrderDetailsCard(String orderId, String reservationDate,
      String reservationTime, int partySize, String totalAmount, List dishes) {
    return Container(
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFE3F2FD), // 浅蓝色背景
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: const Color(0xFFBBDEFB),
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 订单详情标题
          Row(
            children: [
              Icon(
                Icons.receipt_long,
                size: 18.sp,
                color: const Color(0xFF1976D2),
              ),
              SizedBox(width: 8.w),
              Text(
                '订单详情',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: const Color(0xFF1976D2),
                ),
              ),
            ],
          ),
          SizedBox(height: 12.h),

          // 订单信息
          _buildDetailRow('订单号', orderId),
          SizedBox(height: 8.h),
          _buildDetailRow('预约日期', reservationDate),
          SizedBox(height: 8.h),
          _buildDetailRow('预约时间', reservationTime),
          SizedBox(height: 8.h),
          _buildDetailRow('用餐人数', '$partySize人'),
          SizedBox(height: 8.h),
          _buildDetailRow('订单金额', '￥$totalAmount'),
          SizedBox(height: 12.h),

          // 菜品清单折叠组件
          _buildDishList(dishes),
        ],
      ),
    );
  }

  // 构建详情行
  Widget _buildDetailRow(String label, String value) {
    return Row(
      children: [
        SizedBox(
          width: 70.w,
          child: Text(
            '$label：',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[700],
            ),
          ),
        ),
        Expanded(
          child: Text(
            value,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
      ],
    );
  }

  // 构建菜品清单（可折叠）
  Widget _buildDishList(List dishes) {
    final dishCount = dishes.isNotEmpty ? dishes.length : 1; // 默认显示1道菜

    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(8.r),
        border: Border.all(
          color: const Color(0xFF90CAF9).withOpacity(0.5),
          width: 1,
        ),
      ),
      child: Column(
        children: [
          // 菜品标题和折叠按钮
          InkWell(
            onTap: () {
              setState(() {
                _isDishListExpanded = !_isDishListExpanded;
              });
            },
            borderRadius: BorderRadius.circular(8.r),
            child: Padding(
              padding: EdgeInsets.all(12.w),
              child: Row(
                children: [
                  Text(
                    '菜品清单 ($dishCount道菜)',
                    style: TextStyle(
                      fontSize: 14.sp,
                      fontWeight: FontWeight.w600,
                      color: const Color(0xFF1976D2),
                    ),
                  ),
                  const Spacer(),
                  Icon(
                    _isDishListExpanded ? Icons.expand_less : Icons.expand_more,
                    size: 20.sp,
                    color: const Color(0xFF1976D2),
                  ),
                ],
              ),
            ),
          ),

          // 折叠内容
          if (_isDishListExpanded) ...[
            const Divider(height: 1),
            Padding(
              padding: EdgeInsets.all(12.w),
              child: dishes.isNotEmpty
                  ? Column(
                      children: dishes.map<Widget>((dish) {
                        return Padding(
                          padding: EdgeInsets.only(bottom: 8.h),
                          child: Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                '• ',
                                style: TextStyle(
                                  fontSize: 14.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                              Expanded(
                                child: Text(
                                  dish['name'] ?? '默认菜品',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.grey[700],
                                  ),
                                ),
                              ),
                              Text(
                                'x${dish['quantity'] ?? 1}',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: Colors.grey[600],
                                ),
                              ),
                            ],
                          ),
                        );
                      }).toList(),
                    )
                  : Text(
                      '暂无菜品信息',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[500],
                      ),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  // 构建备注信息
  Widget _buildNoteSection(String note) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.amber[50],
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(
          color: Colors.amber[200]!,
          width: 1,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.note_alt,
                size: 18.sp,
                color: Colors.amber[700],
              ),
              SizedBox(width: 8.w),
              Text(
                '备注信息',
                style: TextStyle(
                  fontSize: 16.sp,
                  fontWeight: FontWeight.bold,
                  color: Colors.amber[700],
                ),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          Text(
            note,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.black87,
              height: 1.4,
            ),
          ),
        ],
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

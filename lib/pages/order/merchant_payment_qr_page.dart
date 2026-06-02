import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:qr_flutter/qr_flutter.dart';

import '../../config/api_config.dart';
import '../../services/api_service.dart';

class MerchantPaymentQrPage extends StatefulWidget {
  final String tableOrUser;
  final String remark;
  final List<Map<String, dynamic>> items;
  final double totalAmount;

  const MerchantPaymentQrPage({
    super.key,
    required this.tableOrUser,
    required this.remark,
    required this.items,
    required this.totalAmount,
  });

  @override
  State<MerchantPaymentQrPage> createState() => _MerchantPaymentQrPageState();
}

class _MerchantPaymentQrPageState extends State<MerchantPaymentQrPage> {
  final ApiService _apiService = ApiService();
  bool _isCreating = false;

  Future<void> _completePaymentAndCreateOrder() async {
    if (_isCreating) return;
    setState(() => _isCreating = true);

    try {
      final response = await _apiService.post(
        ApiConfig.merchantCreateScanOrder,
        data: {
          'table_or_user': widget.tableOrUser,
          'remark': widget.remark,
          'items': widget.items
              .map((item) => {
                    'dish_id': item['dish_id'],
                    'quantity': item['quantity'],
                  })
              .toList(),
        },
      );

      if (response.data['code'] == 200) {
        Fluttertoast.showToast(msg: '订单创建成功，用户已支付');
        if (mounted) {
          Navigator.pop(context, true);
        }
      } else {
        Fluttertoast.showToast(
            msg: response.data['message'] ?? '创建订单失败，请重试');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '请求失败：$e');
    } finally {
      if (mounted) {
        setState(() => _isCreating = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final double originalAmount = widget.totalAmount;
    final double discountRate = 0.98; // 98 折
    final double finalAmount = originalAmount * discountRate;
    final double savingsAmount = originalAmount * (1.0 - discountRate);

    // Generate a mock payment session link for the QR Code
    final String mockPayLink =
        "https://starfood.example.com/pay/scan_order?amount=${finalAmount.toStringAsFixed(2)}&table=${Uri.encodeComponent(widget.tableOrUser)}";

    return Scaffold(
      backgroundColor: const Color(0xFFFFF8F5), // 暖粉/橙底色
      appBar: AppBar(
        title: const Text('扫码支付'),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new, size: 18),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: SingleChildScrollView(
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 16.h),
          child: Column(
            children: [
              // Amount & QR Card
              Container(
                width: double.infinity,
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFE5122).withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    // Top Discount Banner
                    Container(
                      width: double.infinity,
                      padding: EdgeInsets.symmetric(vertical: 8.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFFF2EC),
                        borderRadius: BorderRadius.vertical(
                          top: Radius.circular(16.r),
                        ),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(Icons.discount,
                              color: const Color(0xFFFE5122), size: 16.sp),
                          SizedBox(width: 6.w),
                          Text(
                            '享受优惠 98 折',
                            style: TextStyle(
                              color: const Color(0xFFFE5122),
                              fontSize: 13.sp,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(height: 18.h),

                    // Title Amount Indicator
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Text(
                          '待支付金额（已优惠 2%）',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                        SizedBox(width: 4.w),
                        Icon(Icons.info_outline,
                            size: 14.sp, color: Colors.grey[400]),
                      ],
                    ),
                    SizedBox(height: 8.h),

                    // Red Final Amount
                    Text(
                      '¥ ${finalAmount.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 32.sp,
                        fontWeight: FontWeight.w800,
                        color: const Color(0xFFFE5122),
                        letterSpacing: -0.5,
                      ),
                    ),
                    SizedBox(height: 4.h),

                    // Strikethrough Original Amount
                    Text(
                      '¥ ${originalAmount.toStringAsFixed(2)}',
                      style: TextStyle(
                        fontSize: 13.sp,
                        color: Colors.grey[400],
                        decoration: TextDecoration.lineThrough,
                      ),
                    ),
                    SizedBox(height: 16.h),

                    // QR Code Scanner Bracket Wrapper
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        // Background bracket graphics
                        Container(
                          width: 200.w,
                          height: 200.w,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(12.r),
                            border: Border.all(
                              color: const Color(0xFFFE5122).withOpacity(0.15),
                              width: 1,
                            ),
                          ),
                        ),
                        // Corner brackets
                        Positioned(
                          left: 0,
                          top: 0,
                          child: _buildCornerBracket(top: true, left: true),
                        ),
                        Positioned(
                          right: 0,
                          top: 0,
                          child: _buildCornerBracket(top: true, left: false),
                        ),
                        Positioned(
                          left: 0,
                          bottom: 0,
                          child: _buildCornerBracket(top: false, left: true),
                        ),
                        Positioned(
                          right: 0,
                          bottom: 0,
                          child: _buildCornerBracket(top: false, left: false),
                        ),

                        // Actual QR Code
                        Container(
                          padding: EdgeInsets.all(8.w),
                          child: Stack(
                            alignment: Alignment.center,
                            children: [
                              QrImageView(
                                data: mockPayLink,
                                version: QrVersions.auto,
                                size: 176.w,
                                gapless: false,
                                eyeStyle: const QrEyeStyle(
                                  eyeShape: QrEyeShape.square,
                                  color: Colors.black87,
                                ),
                                dataModuleStyle: const QrDataModuleStyle(
                                  dataModuleShape: QrDataModuleShape.square,
                                  color: Colors.black87,
                                ),
                                errorStateBuilder: (cxt, err) {
                                  return const Center(
                                    child: Text(
                                      "生成二维码失败",
                                      textAlign: TextAlign.center,
                                    ),
                                  );
                                },
                              ),
                              // Centered tag "扫码支付"
                              Container(
                                width: 44.w,
                                height: 44.w,
                                decoration: BoxDecoration(
                                  color: const Color(0xFFFE5122),
                                  borderRadius: BorderRadius.circular(8.r),
                                  border: Border.all(
                                      color: Colors.white, width: 2.w),
                                  boxShadow: [
                                    BoxShadow(
                                      color: Colors.black.withOpacity(0.1),
                                      blurRadius: 4,
                                      offset: const Offset(0, 2),
                                    ),
                                  ],
                                ),
                                alignment: Alignment.center,
                                child: Text(
                                  "扫码\n支付",
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    color: Colors.white,
                                    fontSize: 10.sp,
                                    fontWeight: FontWeight.bold,
                                    height: 1.15,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),

                    // Payment Icons
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        // WeChat Pay Icon
                        Container(
                          width: 18.w,
                          height: 18.w,
                          decoration: const BoxDecoration(
                            color: Color(0xFF09BB07),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(Icons.chat_bubble_outline,
                              size: 10.sp, color: Colors.white),
                        ),
                        SizedBox(width: 4.w),
                        // Alipay Icon
                        Container(
                          width: 18.w,
                          height: 18.w,
                          decoration: const BoxDecoration(
                            color: Color(0xFF00A0E9),
                            shape: BoxShape.circle,
                          ),
                          alignment: Alignment.center,
                          child: Icon(Icons.payment,
                              size: 10.sp, color: Colors.white),
                        ),
                        SizedBox(width: 6.w),
                        Text(
                          '微信 / 支付宝 扫码支付',
                          style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.grey[500],
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 20.h),
                  ],
                ),
              ),
              SizedBox(height: 16.h),

              // Order Details Card
              Container(
                width: double.infinity,
                padding: EdgeInsets.all(16.w),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16.r),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFFFE5122).withOpacity(0.04),
                      blurRadius: 12,
                      offset: const Offset(0, 4),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Header Row
                    Row(
                      children: [
                        Icon(Icons.receipt_long,
                            color: const Color(0xFFFE5122), size: 18.sp),
                        SizedBox(width: 8.w),
                        Text(
                          '订单明细',
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),

                    // Table / User Row
                    Row(
                      children: [
                        Icon(Icons.person,
                            color: const Color(0xFFFFB21A), size: 16.sp),
                        SizedBox(width: 10.w),
                        Text(
                          '桌台/用户：',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          widget.tableOrUser.isNotEmpty
                              ? widget.tableOrUser
                              : '未设置',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),

                    // Remark Row
                    Row(
                      children: [
                        Icon(Icons.description,
                            color: const Color(0xFF2196F3), size: 16.sp),
                        SizedBox(width: 10.w),
                        Text(
                          '备注信息：',
                          style: TextStyle(
                            fontSize: 13.sp,
                            color: Colors.grey[600],
                          ),
                        ),
                        Text(
                          widget.remark.isNotEmpty ? widget.remark : '无',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.w500,
                            color: Colors.black87,
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 16.h),

                    // Dash divider
                    _buildDashedLine(),
                    SizedBox(height: 16.h),

                    Text(
                      '已选菜品：',
                      style: TextStyle(
                        fontSize: 13.sp,
                        fontWeight: FontWeight.bold,
                        color: Colors.black87,
                      ),
                    ),
                    SizedBox(height: 12.h),

                    // Items list
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: widget.items.length,
                      itemBuilder: (context, index) {
                        final item = widget.items[index];
                        return Padding(
                          padding: EdgeInsets.only(bottom: 12.h),
                          child: Row(
                            children: [
                              // Optional image block
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6.r),
                                child: Container(
                                  width: 44.w,
                                  height: 44.w,
                                  color: Colors.grey[100],
                                  child: Icon(Icons.restaurant,
                                      size: 18.sp, color: Colors.grey[400]),
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  item['name'] ?? '',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              Text(
                                'x${item['quantity']}',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  color: Colors.grey[500],
                                ),
                              ),
                              SizedBox(width: 32.w),
                              Text(
                                '¥ ${(item['subtotal'] as double).toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13.sp,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.black87,
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    SizedBox(height: 4.h),

                    _buildDashedLine(),
                    SizedBox(height: 16.h),

                    // Discount row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Row(
                          children: [
                            Text(
                              '优惠折扣',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                            SizedBox(width: 6.w),
                            Container(
                              padding: EdgeInsets.symmetric(
                                  horizontal: 4.w, vertical: 1.h),
                              decoration: BoxDecoration(
                                color: const Color(0xFFFFECE6),
                                borderRadius: BorderRadius.circular(4.r),
                              ),
                              child: Text(
                                '98 折',
                                style: TextStyle(
                                  color: const Color(0xFFFE5122),
                                  fontSize: 10.sp,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ],
                        ),
                        Text(
                          '- ¥ ${savingsAmount.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 13.sp,
                            fontWeight: FontWeight.bold,
                            color: const Color(0xFFFE5122),
                          ),
                        ),
                      ],
                    ),
                    SizedBox(height: 12.h),

                    // Final due row
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '待支付金额',
                          style: TextStyle(
                            fontSize: 14.sp,
                            fontWeight: FontWeight.bold,
                            color: Colors.black87,
                          ),
                        ),
                        Text(
                          '¥ ${finalAmount.toStringAsFixed(2)}',
                          style: TextStyle(
                            fontSize: 16.sp,
                            fontWeight: FontWeight.w800,
                            color: const Color(0xFFFE5122),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              SizedBox(height: 32.h),

              // Button: "测试完成支付"
              SizedBox(
                width: double.infinity,
                height: 48.h,
                child: ElevatedButton.icon(
                  onPressed:
                      _isCreating ? null : _completePaymentAndCreateOrder,
                  icon: _isCreating
                      ? const SizedBox.shrink()
                      : Icon(Icons.check_circle, size: 18.sp),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFE5122), // Red Orange
                    foregroundColor: Colors.white,
                    elevation: 0,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(24.r),
                    ),
                  ),
                  label: _isCreating
                      ? SizedBox(
                          width: 20.w,
                          height: 20.w,
                          child: const CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : Text(
                          '测试完成支付',
                          style: TextStyle(
                            fontSize: 15.sp,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                ),
              ),
              SizedBox(height: 12.h),

              // Shield warning subtitle
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.verified_user,
                      size: 14.sp, color: Colors.grey[400]),
                  SizedBox(width: 4.w),
                  Text(
                    '本次为测试订单，支付金额不会实际扣除',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.grey[500],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ),
              SizedBox(height: 24.h),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildCornerBracket({required bool top, required bool left}) {
    const double size = 16;
    const double thickness = 2.5;
    const Color color = Color(0xFFFE5122);

    return Container(
      width: size.w,
      height: size.w,
      margin: EdgeInsets.all(10.w),
      child: Stack(
        children: [
          Positioned(
            left: left ? 0 : null,
            right: left ? null : 0,
            top: top ? 0 : null,
            bottom: top ? null : 0,
            child: Container(
              width: size.w,
              height: thickness.h,
              color: color,
            ),
          ),
          Positioned(
            left: left ? 0 : null,
            right: left ? null : 0,
            top: top ? 0 : null,
            bottom: top ? null : 0,
            child: Container(
              width: thickness.w,
              height: size.h,
              color: color,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDashedLine() {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final boxWidth = constraints.constrainWidth();
        const dashWidth = 4.0;
        final dashHeight = 1.0.h;
        final dashCount = (boxWidth / (2 * dashWidth)).floor();
        return Flex(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          direction: Axis.horizontal,
          children: List.generate(dashCount, (_) {
            return SizedBox(
              width: dashWidth,
              height: dashHeight,
              child: DecoratedBox(
                decoration: BoxDecoration(color: Colors.grey[200]),
              ),
            );
          }),
        );
      },
    );
  }
}

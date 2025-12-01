import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';

class BusinessQualificationPage extends StatefulWidget {
  final Map<String, dynamic> merchantData;

  const BusinessQualificationPage({
    super.key,
    required this.merchantData,
  });

  @override
  State<BusinessQualificationPage> createState() =>
      _BusinessQualificationPageState();
}

class _BusinessQualificationPageState extends State<BusinessQualificationPage> {
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('营业资质'),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView(
        children: [
          SizedBox(height: 12.h),

          // 企业认证状态
          _buildInfoCard(
            title: '企业认证状态',
            items: [
              _buildInfoItem(
                label: '认证状态',
                value: widget.merchantData['is_verified'] ? '已认证' : '未认证',
                valueColor: widget.merchantData['is_verified']
                    ? Colors.green
                    : Colors.orange,
                showDot: true,
              ),
              _buildInfoItem(
                label: '认证类型',
                value:
                    _getMerchantTypeText(widget.merchantData['merchant_type']),
              ),
            ],
          ),

          SizedBox(height: 12.h),

          // 营业执照信息
          _buildInfoCard(
            title: '营业执照信息',
            items: [
              _buildInfoItem(
                label: '统一社会信用代码',
                value: widget.merchantData['business_license'] ?? '未填写',
                copyable: true,
              ),
              _buildInfoItem(
                label: '企业名称',
                value: widget.merchantData['username'] ?? '未填写',
              ),
              _buildImageItem(
                label: '营业执照',
                imageUrl: widget.merchantData['business_license_image'] ??
                    'https://via.placeholder.com/400x300/e0e0e0/666666?text=营业执照',
              ),
            ],
          ),

          SizedBox(height: 12.h),

          // 负责人信息
          _buildInfoCard(
            title: '负责人信息',
            items: [
              _buildInfoItem(
                label: '法人代表',
                value: widget.merchantData['legal_person'] ?? '未填写',
              ),
              _buildInfoItem(
                label: '身份证号',
                value: widget.merchantData['legal_person_id_number'] ?? '未填写',
                copyable: widget.merchantData['legal_person_id_number'] != null,
              ),
              _buildInfoItem(
                label: '联系方式',
                value: widget.merchantData['contact_phone'] ??
                    widget.merchantData['phone'] ??
                    '未填写',
              ),
              _buildImageItem(
                label: '身份证正面',
                imageUrl: widget.merchantData['legal_person_id_front'] ??
                    'https://via.placeholder.com/400x250/e3f2fd/1976d2?text=身份证正面',
              ),
              _buildImageItem(
                label: '身份证反面',
                imageUrl: widget.merchantData['legal_person_id_back'] ??
                    'https://via.placeholder.com/400x250/e3f2fd/1976d2?text=身份证反面',
              ),
            ],
          ),

          SizedBox(height: 12.h),

          // 餐饮许可证
          _buildInfoCard(
            title: '餐饮许可证',
            items: [
              _buildInfoItem(
                label: '食品经营许可证',
                value: widget.merchantData['food_license_number'] ?? '未填写',
                copyable: widget.merchantData['food_license_number'] != null,
              ),
              _buildImageItem(
                label: '许可证图片',
                imageUrl: widget.merchantData['food_license_image'] ??
                    'https://via.placeholder.com/400x300/fff3e0/f57c00?text=食品经营许可证',
              ),
            ],
          ),

          SizedBox(height: 12.h),

          // 入驻信息
          _buildInfoCard(
            title: '入驻信息',
            items: [
              _buildInfoItem(
                label: '入驻时间',
                value: _formatDate(widget.merchantData['created_at']),
              ),
              _buildInfoItem(
                label: '最后更新',
                value: _formatDate(widget.merchantData['updated_at']),
              ),
              _buildInfoItem(
                label: '商户ID',
                value: widget.merchantData['id']?.toString() ?? '-',
                copyable: true,
              ),
            ],
          ),

          SizedBox(height: 20.h),
        ],
      ),
    );
  }

  /// 构建信息卡片
  Widget _buildInfoCard({
    required String title,
    required List<Widget> items,
  }) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              border: Border(
                bottom: BorderSide(
                  color: Colors.grey[100]!,
                  width: 1,
                ),
              ),
            ),
            child: Row(
              children: [
                Container(
                  width: 4.w,
                  height: 16.h,
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35),
                    borderRadius: BorderRadius.circular(2.r),
                  ),
                ),
                SizedBox(width: 8.w),
                Text(
                  title,
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ],
            ),
          ),
          // 内容
          Padding(
            padding: EdgeInsets.all(16.w),
            child: Column(
              children: items,
            ),
          ),
        ],
      ),
    );
  }

  /// 构建信息项
  Widget _buildInfoItem({
    required String label,
    required String value,
    Color? valueColor,
    bool showDot = false,
    bool copyable = false,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标签
          SizedBox(
            width: 110.w,
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
          ),
          // 值
          Expanded(
            child: Row(
              children: [
                if (showDot && valueColor != null) ...[
                  Container(
                    width: 8.w,
                    height: 8.w,
                    decoration: BoxDecoration(
                      color: valueColor,
                      shape: BoxShape.circle,
                    ),
                  ),
                  SizedBox(width: 6.w),
                ],
                Expanded(
                  child: Text(
                    value,
                    style: TextStyle(
                      fontSize: 14.sp,
                      color: valueColor ?? Colors.black87,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (copyable) ...[
                  SizedBox(width: 8.w),
                  GestureDetector(
                    onTap: () {
                      Clipboard.setData(ClipboardData(text: value));
                      Fluttertoast.showToast(
                        msg: '✅ 已复制到剪贴板',
                        toastLength: Toast.LENGTH_SHORT,
                        gravity: ToastGravity.CENTER,
                      );
                    },
                    child: Icon(
                      Icons.copy,
                      size: 16.sp,
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 构建图片项
  Widget _buildImageItem({
    required String label,
    required String imageUrl,
  }) {
    return Padding(
      padding: EdgeInsets.only(bottom: 16.h),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标签
          Padding(
            padding: EdgeInsets.only(bottom: 8.h),
            child: Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[600],
              ),
            ),
          ),
          // 图片
          GestureDetector(
            onTap: () {
              // TODO: 点击查看大图
              _showImagePreview(imageUrl);
            },
            child: Container(
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(8.r),
                border: Border.all(color: Colors.grey[300]!, width: 1),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(8.r),
                child: Stack(
                  children: [
                    Image.network(
                      imageUrl,
                      width: double.infinity,
                      height: 120.h,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          height: 120.h,
                          decoration: BoxDecoration(
                            color: Colors.grey[100],
                            borderRadius: BorderRadius.circular(8.r),
                          ),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.image_outlined,
                                  color: Colors.grey[400], size: 40.sp),
                              SizedBox(height: 8.h),
                              Text(
                                '点击查看 $label',
                                style: TextStyle(
                                  fontSize: 12.sp,
                                  color: Colors.grey[500],
                                ),
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                    // 点击提示蒙层
                    Positioned(
                      bottom: 0,
                      right: 0,
                      child: Container(
                        padding: EdgeInsets.symmetric(
                          horizontal: 8.w,
                          vertical: 4.h,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.black.withOpacity(0.5),
                          borderRadius: BorderRadius.only(
                            topLeft: Radius.circular(8.r),
                          ),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.zoom_in,
                              color: Colors.white,
                              size: 14.sp,
                            ),
                            SizedBox(width: 4.w),
                            Text(
                              '查看',
                              style: TextStyle(
                                color: Colors.white,
                                fontSize: 11.sp,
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
          ),
        ],
      ),
    );
  }

  /// 显示图片预览
  void _showImagePreview(String imageUrl) {
    showDialog(
      context: context,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Stack(
          children: [
            Center(
              child: InteractiveViewer(
                child: Image.network(
                  imageUrl,
                  fit: BoxFit.contain,
                  errorBuilder: (context, error, stackTrace) {
                    return Container(
                      padding: EdgeInsets.all(20.w),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.error_outline,
                              color: Colors.red, size: 48.sp),
                          SizedBox(height: 16.h),
                          Text(
                            '图片加载失败',
                            style: TextStyle(fontSize: 16.sp),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ),
            Positioned(
              top: 40.h,
              right: 20.w,
              child: GestureDetector(
                onTap: () => Navigator.pop(context),
                child: Container(
                  padding: EdgeInsets.all(8.w),
                  decoration: BoxDecoration(
                    color: Colors.black.withOpacity(0.5),
                    shape: BoxShape.circle,
                  ),
                  child: Icon(
                    Icons.close,
                    color: Colors.white,
                    size: 24.sp,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 获取商家类型文本
  String _getMerchantTypeText(String? type) {
    switch (type) {
      case 'individual':
        return '个体工商户';
      case 'enterprise':
        return '企业';
      case 'chain':
        return '连锁品牌';
      default:
        return type ?? '-';
    }
  }

  /// 获取餐饮许可证状态
  String _getFoodLicenseStatus(String? status) {
    switch (status) {
      case 'valid':
        return '有效';
      case 'expired':
        return '已过期';
      case 'pending':
        return '审核中';
      case 'rejected':
        return '已驳回';
      default:
        return '未上传';
    }
  }

  /// 获取餐饮许可证状态颜色
  Color _getFoodLicenseStatusColor(String? status) {
    switch (status) {
      case 'valid':
        return Colors.green;
      case 'expired':
        return Colors.red;
      case 'pending':
        return Colors.orange;
      case 'rejected':
        return Colors.red;
      default:
        return Colors.grey;
    }
  }

  /// 格式化日期
  String _formatDate(String? dateStr) {
    if (dateStr == null) return '-';
    try {
      final date = DateTime.parse(dateStr);
      return '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')} '
          '${date.hour.toString().padLeft(2, '0')}:${date.minute.toString().padLeft(2, '0')}';
    } catch (e) {
      return dateStr;
    }
  }
}

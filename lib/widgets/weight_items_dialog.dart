import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 显示克数明细弹窗
void showWeightItemsDialog(BuildContext context, List items) {
  showDialog(
    context: context,
    barrierDismissible: true,
    barrierColor: Colors.black.withOpacity(0.4),
    builder: (ctx) => _WeightItemsDialog(items: items),
  );
}

class _WeightItemsDialog extends StatelessWidget {
  final List items;

  const _WeightItemsDialog({required this.items});

  @override
  Widget build(BuildContext context) {
    final allMl = items.every((e) => e['unit'] == 'ml');
    final unit = allMl ? 'ml' : 'g';
    num total = 0;
    for (final e in items) {
      total += num.tryParse(e['value']?.toString() ?? '') ?? 0;
    }

    return Dialog(
      backgroundColor: Colors.transparent,
      insetPadding: EdgeInsets.symmetric(horizontal: 32.w),
      child: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16.r),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.12),
              blurRadius: 24,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // 顶部标题栏
            Container(
              padding: EdgeInsets.fromLTRB(20.w, 18.h, 16.w, 14.h),
              decoration: BoxDecoration(
                color: const Color(0xFFF0F9F4),
                borderRadius: BorderRadius.vertical(top: Radius.circular(16.r)),
              ),
              child: Row(
                children: [
                  Container(
                    padding: EdgeInsets.all(6.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFF15803D).withOpacity(0.12),
                      borderRadius: BorderRadius.circular(8.r),
                    ),
                    child: Icon(
                      Icons.monitor_weight_outlined,
                      size: 18.sp,
                      color: const Color(0xFF15803D),
                    ),
                  ),
                  SizedBox(width: 10.w),
                  Text(
                    '克数明细',
                    style: TextStyle(
                      fontSize: 15.sp,
                      fontWeight: FontWeight.w700,
                      color: const Color(0xFF15803D),
                    ),
                  ),
                  const Spacer(),
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
                    child: Container(
                      padding: EdgeInsets.all(4.w),
                      child: Icon(Icons.close, size: 18.sp, color: Colors.grey[500]),
                    ),
                  ),
                ],
              ),
            ),

            // 条目列表
            Padding(
              padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 4.h),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  ...items.asMap().entries.map((entry) {
                    final idx = entry.key;
                    final item = entry.value;
                    final l = item['label']?.toString() ?? '';
                    final v = item['value']?.toString() ?? '';
                    final u = item['unit']?.toString() ?? 'g';
                    return Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Padding(
                          padding: EdgeInsets.symmetric(vertical: 10.h),
                          child: Row(
                            children: [
                              Container(
                                width: 6.w,
                                height: 6.w,
                                decoration: BoxDecoration(
                                  color: const Color(0xFF15803D).withOpacity(0.6),
                                  shape: BoxShape.circle,
                                ),
                              ),
                              SizedBox(width: 10.w),
                              Expanded(
                                child: Text(
                                  l.isEmpty ? '未命名' : l,
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.black87,
                                  ),
                                ),
                              ),
                              Container(
                                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 3.h),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF0F9F4),
                                  borderRadius: BorderRadius.circular(20.r),
                                  border: Border.all(
                                    color: const Color(0xFF16A34A).withOpacity(0.3),
                                  ),
                                ),
                                child: Text(
                                  '$v$u',
                                  style: TextStyle(
                                    fontSize: 13.sp,
                                    color: const Color(0xFF15803D),
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (idx < items.length - 1)
                          Divider(height: 1, color: Colors.grey[100]),
                      ],
                    );
                  }),
                ],
              ),
            ),

            // 合计行
            Container(
              margin: EdgeInsets.fromLTRB(20.w, 0, 20.w, 16.h),
              padding: EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFF15803D), Color(0xFF22C55E)],
                ),
                borderRadius: BorderRadius.circular(10.r),
              ),
              child: Row(
                children: [
                  Text(
                    '合计',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.white.withOpacity(0.9),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  const Spacer(),
                  Text(
                    '$total$unit',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: Colors.white,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

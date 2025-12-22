import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class SkeletonLoader extends StatefulWidget {
  final double width;
  final double height;
  final double borderRadius;

  const SkeletonLoader({
    super.key,
    this.width = double.infinity,
    required this.height,
    this.borderRadius = 8.0,
  });

  @override
  State<SkeletonLoader> createState() => _SkeletonLoaderState();
}

class _SkeletonLoaderState extends State<SkeletonLoader>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;
  late Animation<double> _animation;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      duration: const Duration(milliseconds: 1000),
      vsync: this,
    );
    _animation = Tween<double>(begin: -1.0, end: 2.0).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _controller.repeat();
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _animation,
      builder: (context, child) {
        return Container(
          width: widget.width,
          height: widget.height,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(widget.borderRadius),
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              stops: const [0.0, 0.5, 1.0],
              colors: [
                Colors.grey[300]!,
                Colors.grey[100]!,
                Colors.grey[300]!,
              ],
              transform: GradientRotation(_animation.value * 3.14159 / 4),
            ),
          ),
        );
      },
    );
  }
}

// 店铺状态卡片骨架屏
class ShopStatusSkeleton extends StatelessWidget {
  const ShopStatusSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.all(16.w),
      padding: EdgeInsets.all(20.w),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [
            Colors.grey[300]!,
            Colors.grey[200]!,
          ],
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 店铺名称行骨架
          Row(
            children: [
              SkeletonLoader(width: 24.w, height: 24.h, borderRadius: 4),
              SizedBox(width: 8.w),
              Expanded(
                child: SkeletonLoader(height: 20.h, borderRadius: 4),
              ),
            ],
          ),
          SizedBox(height: 12.h),
          // 状态行骨架
          Row(
            children: [
              SkeletonLoader(width: 100.w, height: 16.h, borderRadius: 4),
              Spacer(),
              SkeletonLoader(width: 50.w, height: 30.h, borderRadius: 15),
            ],
          ),
          SizedBox(height: 8.h),
          // 营业时间骨架
          SkeletonLoader(width: 150.w, height: 14.h, borderRadius: 4),
        ],
      ),
    );
  }
}

// 今日数据概览骨架屏
class TodayOverviewSkeleton extends StatelessWidget {
  const TodayOverviewSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 16.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonLoader(height: 18.h, width: 80.w, borderRadius: 4),
          SizedBox(height: 16.h),
          Row(
            children: [
              Expanded(
                child: _buildDataItemSkeleton(),
              ),
              SizedBox(width: 16.w),
              Expanded(
                child: _buildDataItemSkeleton(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildDataItemSkeleton() {
    return Container(
      padding: EdgeInsets.symmetric(vertical: 20.h, horizontal: 16.w),
      decoration: BoxDecoration(
        color: const Color(0xFFF8F9FA),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          SkeletonLoader(height: 24.h, width: 60.w, borderRadius: 4),
          SizedBox(height: 6.h),
          SkeletonLoader(height: 12.h, width: 40.w, borderRadius: 4),
        ],
      ),
    );
  }
}

// 待处理事项骨架屏
class PendingItemsSkeleton extends StatelessWidget {
  const PendingItemsSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: EdgeInsets.fromLTRB(16.w, 0, 16.w, 32.h), // 添加底部边距
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
            color: Colors.grey.withOpacity(0.1),
            blurRadius: 6,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonLoader(height: 18.h, width: 60.w, borderRadius: 4),
          SizedBox(height: 16.h),
          _buildPendingItemSkeleton(),
          SizedBox(height: 16.h),
          _buildPendingItemSkeleton(),
          SizedBox(height: 16.h),
          _buildPendingItemSkeleton(),
        ],
      ),
    );
  }

  Widget _buildPendingItemSkeleton() {
    return Row(
      children: [
        SkeletonLoader(width: 40.w, height: 40.h, borderRadius: 8),
        SizedBox(width: 12.w),
        Expanded(
          child: SkeletonLoader(height: 16.h, borderRadius: 4),
        ),
        SizedBox(width: 12.w),
        SkeletonLoader(width: 40.w, height: 24.h, borderRadius: 12),
        SizedBox(width: 8.w),
        SkeletonLoader(width: 20.w, height: 20.h, borderRadius: 4),
      ],
    );
  }
}

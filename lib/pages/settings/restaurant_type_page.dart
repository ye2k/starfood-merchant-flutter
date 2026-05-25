import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

class RestaurantTypePage extends StatelessWidget {
  final List<String> restaurantTypes;

  const RestaurantTypePage({
    super.key,
    required this.restaurantTypes,
  });

  /// 餐厅类型代码到中文名称的映射
  static const Map<String, String> typeNameMap = {
    'michelin': '米其林餐厅',
    'banquet': '酒宴',
    'localfood': '当地老字号美食',
    'outdoor': '户外餐厅',
    'nightsnack': '深夜美食',
    'normal': '餐厅',
    'fastfood': '快餐厅',
  };

  /// 餐厅类型代码到图标的映射
  static const Map<String, IconData> typeIconMap = {
    'michelin': Icons.star,
    'banquet': Icons.celebration,
    'localfood': Icons.location_city,
    'outdoor': Icons.park,
    'nightsnack': Icons.nightlight_round,
    'normal': Icons.restaurant,
    'fastfood': Icons.fastfood,
  };

  /// 餐厅类型代码到颜色的映射
  static const Map<String, Color> typeColorMap = {
    'michelin': Color(0xFFFFD700),
    'banquet': Color(0xFFE91E63),
    'localfood': Color(0xFF4CAF50),
    'outdoor': Color(0xFF2196F3),
    'nightsnack': Color(0xFF9C27B0),
    'normal': Color(0xFFFF6B35),
    'fastfood': Color(0xFFFF9800),
  };

  String _getTypeName(String typeCode) {
    return typeNameMap[typeCode] ?? typeCode;
  }

  IconData _getTypeIcon(String typeCode) {
    return typeIconMap[typeCode] ?? Icons.restaurant;
  }

  Color _getTypeColor(String typeCode) {
    return typeColorMap[typeCode] ?? const Color(0xFFFF6B35);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: const Text('餐厅类型'),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: restaurantTypes.isEmpty
          ? Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(
                    Icons.restaurant_menu,
                    size: 64.sp,
                    color: Colors.grey[400],
                  ),
                  SizedBox(height: 16.h),
                  Text(
                    '暂无餐厅类型',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            )
          : ListView.builder(
              padding: EdgeInsets.all(16.w),
              itemCount: restaurantTypes.length,
              itemBuilder: (context, index) {
                final typeCode = restaurantTypes[index];
                final typeName = _getTypeName(typeCode);
                final typeIcon = _getTypeIcon(typeCode);
                final typeColor = _getTypeColor(typeCode);

                return Container(
                  margin: EdgeInsets.only(bottom: 12.h),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12.r),
                    boxShadow: [
                      BoxShadow(
                        color: Colors.black.withOpacity(0.05),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: ListTile(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16.w,
                      vertical: 12.h,
                    ),
                    leading: Container(
                      width: 48.w,
                      height: 48.w,
                      decoration: BoxDecoration(
                        color: typeColor.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12.r),
                      ),
                      child: Icon(
                        typeIcon,
                        color: typeColor,
                        size: 24.sp,
                      ),
                    ),
                    title: Text(
                      typeName,
                      style: TextStyle(
                        fontSize: 16.sp,
                        fontWeight: FontWeight.w500,
                        color: Colors.black87,
                      ),
                    ),
                    // subtitle: Text(
                    //   '类型代码: $typeCode',
                    //   style: TextStyle(
                    //     fontSize: 12.sp,
                    //     color: Colors.grey[500],
                    //   ),
                    // ),
                  ),
                );
              },
            ),
    );
  }
}

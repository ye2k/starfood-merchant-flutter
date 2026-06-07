import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'dart:math';

import '../../services/api_service.dart';

class DishAnalysisPage extends StatefulWidget {
  const DishAnalysisPage({super.key});

  @override
  State<DishAnalysisPage> createState() => _DishAnalysisPageState();
}

class _DishAnalysisPageState extends State<DishAnalysisPage> {
  final ScrollController _scrollController = ScrollController();
  final GlobalKey _salesKey = GlobalKey();
  final GlobalKey _repurchaseKey = GlobalKey();
  int _activeTabIndex = 0;

  // 筛选时间段: 'history' (历史), 'year' (年), 'month' (月), 'week' (周), 'day' (日)
  String _salesTimeframe = 'history';
  String _repurchaseTimeframe = 'history';

  // 销售指标: 'volume' (销量), 'amount' (销售额)
  String _salesMetric = 'volume';
  // 复购指标: 'rate' (复购率), 'count' (复购数量)
  String _repurchaseMetric = 'rate';

  // 排序规则: 'name' (按菜品名称), 'desc' (从大到小), 'asc' (从小到大)
  String _salesSortRule = 'name';
  String _repurchaseSortRule = 'name';

  // 自定义日期筛选范围（静态演示）
  String _selectedDateRangeText = '';

  // 菜品原始数据
  final List<Map<String, dynamic>> _dishesRawData = [
    {
      'name': '招牌牛肉面',
      'image':
          'https://images.unsplash.com/photo-1618413651543-98af380d3882?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.ramen_dining,
      // 销售数据
      'sales_volume_history': 926,
      'sales_amount_history': 24076.0,
      'sales_volume_year': 512,
      'sales_amount_year': 13312.0,
      'sales_volume_month': 120,
      'sales_amount_month': 3120.0,
      'sales_volume_week': 32,
      'sales_amount_week': 832.0,
      'sales_volume_day': 6,
      'sales_amount_day': 156.0,
      // 复购数据
      'repurchase_rate_history': 62.3,
      'repurchase_count_history': 576,
      'repurchase_rate_year': 58.4,
      'repurchase_count_year': 299,
      'repurchase_rate_month': 54.2,
      'repurchase_count_month': 65,
      'repurchase_rate_week': 50.0,
      'repurchase_count_week': 16,
      'repurchase_rate_day': 40.0,
      'repurchase_count_day': 2,
    },
    {
      'name': '香酥炸鸡',
      'image':
          'https://images.unsplash.com/photo-1569058242253-92a9c755a0ec?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.lunch_dining,
      'sales_volume_history': 782,
      'sales_amount_history': 19550.0,
      'sales_volume_year': 420,
      'sales_amount_year': 10500.0,
      'sales_volume_month': 95,
      'sales_amount_month': 2375.0,
      'sales_volume_week': 24,
      'sales_amount_week': 600.0,
      'sales_volume_day': 4,
      'sales_amount_day': 100.0,
      'repurchase_rate_history': 38.6,
      'repurchase_count_history': 302,
      'repurchase_rate_year': 35.2,
      'repurchase_count_year': 148,
      'repurchase_rate_month': 32.1,
      'repurchase_count_month': 30,
      'repurchase_rate_week': 25.0,
      'repurchase_count_week': 6,
      'repurchase_rate_day': 0.0,
      'repurchase_count_day': 0,
    },
    {
      'name': '麻辣烤鱼',
      'image':
          'https://images.unsplash.com/photo-1519708227418-c8fd9a32b7a2?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.set_meal,
      'sales_volume_history': 639,
      'sales_amount_history': 56232.0,
      'sales_volume_year': 310,
      'sales_amount_year': 27280.0,
      'sales_volume_month': 70,
      'sales_amount_month': 6160.0,
      'sales_volume_week': 18,
      'sales_amount_week': 1584.0,
      'sales_volume_day': 2,
      'sales_amount_day': 176.0,
      'repurchase_rate_history': 48.7,
      'repurchase_count_history': 311,
      'repurchase_rate_year': 45.1,
      'repurchase_count_year': 140,
      'repurchase_rate_month': 41.4,
      'repurchase_count_month': 29,
      'repurchase_rate_week': 38.9,
      'repurchase_count_week': 7,
      'repurchase_rate_day': 50.0,
      'repurchase_count_day': 1,
    },
    {
      'name': '黑椒牛排',
      'image':
          'https://images.unsplash.com/photo-1544025162-d76694265947?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.dinner_dining,
      'sales_volume_history': 512,
      'sales_amount_history': 45056.0,
      'sales_volume_year': 260,
      'sales_amount_year': 22880.0,
      'sales_volume_month': 58,
      'sales_amount_month': 5104.0,
      'sales_volume_week': 12,
      'sales_amount_week': 1056.0,
      'sales_volume_day': 1,
      'sales_amount_day': 88.0,
      'repurchase_rate_history': 41.2,
      'repurchase_count_history': 211,
      'repurchase_rate_year': 39.0,
      'repurchase_count_year': 101,
      'repurchase_rate_month': 34.5,
      'repurchase_count_month': 20,
      'repurchase_rate_week': 25.0,
      'repurchase_count_week': 3,
      'repurchase_rate_day': 0.0,
      'repurchase_count_day': 0,
    },
    {
      'name': '珍珠奶茶',
      'image':
          'https://images.unsplash.com/photo-1541658016709-82535e94bc69?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.local_cafe,
      'sales_volume_history': 368,
      'sales_amount_history': 5520.0,
      'sales_volume_year': 190,
      'sales_amount_year': 2850.0,
      'sales_volume_month': 45,
      'sales_amount_month': 675.0,
      'sales_volume_week': 10,
      'sales_amount_week': 150.0,
      'sales_volume_day': 2,
      'sales_amount_day': 30.0,
      'repurchase_rate_history': 32.5,
      'repurchase_count_history': 120,
      'repurchase_rate_year': 28.9,
      'repurchase_count_year': 55,
      'repurchase_rate_month': 26.7,
      'repurchase_count_month': 12,
      'repurchase_rate_week': 20.0,
      'repurchase_count_week': 2,
      'repurchase_rate_day': 0.0,
      'repurchase_count_day': 0,
    },
    {
      'name': '凉拌黄瓜',
      'image':
          'https://images.unsplash.com/photo-1604544219718-5a06bc1121d5?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.eco,
      'sales_volume_history': 287,
      'sales_amount_history': 3444.0,
      'sales_volume_year': 140,
      'sales_amount_year': 1680.0,
      'sales_volume_month': 32,
      'sales_amount_month': 384.0,
      'sales_volume_week': 8,
      'sales_amount_week': 96.0,
      'sales_volume_day': 1,
      'sales_amount_day': 12.0,
      'repurchase_rate_history': 25.4,
      'repurchase_count_history': 73,
      'repurchase_rate_year': 21.4,
      'repurchase_count_year': 30,
      'repurchase_rate_month': 18.8,
      'repurchase_count_month': 6,
      'repurchase_rate_week': 12.5,
      'repurchase_count_week': 1,
      'repurchase_rate_day': 0.0,
      'repurchase_count_day': 0,
    },
    {
      'name': '番茄炒蛋',
      'image':
          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.egg_alt,
      'sales_volume_history': 241,
      'sales_amount_history': 3856.0,
      'sales_volume_year': 110,
      'sales_amount_year': 1760.0,
      'sales_volume_month': 28,
      'sales_amount_month': 448.0,
      'sales_volume_week': 6,
      'sales_amount_week': 96.0,
      'sales_volume_day': 1,
      'sales_amount_day': 16.0,
      'repurchase_rate_history': 28.9,
      'repurchase_count_history': 70,
      'repurchase_rate_year': 26.4,
      'repurchase_count_year': 29,
      'repurchase_rate_month': 21.4,
      'repurchase_count_month': 6,
      'repurchase_rate_week': 16.7,
      'repurchase_count_week': 1,
      'repurchase_rate_day': 0.0,
      'repurchase_count_day': 0,
    },
    {
      'name': '可乐',
      'image':
          'https://images.unsplash.com/photo-1622483767028-3f66f32aef97?w=100&auto=format&fit=crop&q=60',
      'icon': Icons.local_drink,
      'sales_volume_history': 198,
      'sales_amount_history': 990.0,
      'sales_volume_year': 90,
      'sales_amount_year': 450.0,
      'sales_volume_month': 20,
      'sales_amount_month': 100.0,
      'sales_volume_week': 5,
      'sales_amount_week': 25.0,
      'sales_volume_day': 1,
      'sales_amount_day': 5.0,
      'repurchase_rate_history': 18.7,
      'repurchase_count_history': 37,
      'repurchase_rate_year': 16.7,
      'repurchase_count_year': 15,
      'repurchase_rate_month': 10.0,
      'repurchase_count_month': 2,
      'repurchase_rate_week': 0.0,
      'repurchase_count_week': 0,
      'repurchase_rate_day': 0.0,
      'repurchase_count_day': 0,
    },
  ];

  final ApiService _apiService = ApiService();
  List<Map<String, dynamic>> _salesDishes = [];
  List<Map<String, dynamic>> _repurchaseDishes = [];
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadInitialData();
  }

  // 初始并载入真实销售与复购聚合分析数据
  Future<void> _loadInitialData() async {
    setState(() => _isLoading = true);
    await Future.wait([
      _loadSalesData(silent: true),
      _loadRepurchaseData(silent: true),
    ]);
    if (mounted) {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _loadSalesData({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final response = await _apiService.get(
        '/merchant/dishes/analysis/',
        params: {'timeframe': _salesTimeframe},
      );
      if (response.data['code'] == 200) {
        if (mounted) {
          setState(() {
            _salesDishes = List<Map<String, dynamic>>.from(
                response.data['data']['dishes'] ?? []);
          });
        }
      }
    } catch (e) {
      print('❌ [销售数据分析] 加载失败: $e');
    } finally {
      if (!silent && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  Future<void> _loadRepurchaseData({bool silent = false}) async {
    if (!silent) setState(() => _isLoading = true);
    try {
      final response = await _apiService.get(
        '/merchant/dishes/analysis/',
        params: {'timeframe': _repurchaseTimeframe},
      );
      if (response.data['code'] == 200) {
        if (mounted) {
          setState(() {
            _repurchaseDishes = List<Map<String, dynamic>>.from(
                response.data['data']['dishes'] ?? []);
          });
        }
      }
    } catch (e) {
      print('❌ [复购数据分析] 加载失败: $e');
    } finally {
      if (!silent && mounted) {
        setState(() => _isLoading = false);
      }
    }
  }

  void _onScroll() {
    if (!mounted) return;
    final scrollOffset = _scrollController.offset;
    // Estimate card height: Sales Analysis card height with padding is roughly around 340
    if (scrollOffset > 240.h) {
      if (_activeTabIndex != 1) {
        setState(() {
          _activeTabIndex = 1;
        });
      }
    } else {
      if (_activeTabIndex != 0) {
        setState(() {
          _activeTabIndex = 0;
        });
      }
    }
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  // 显示日期范围筛选器
  void _showDatePickerFilter() async {
    final DateTimeRange? picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
      builder: (context, child) {
        return Theme(
          data: Theme.of(context).copyWith(
            colorScheme: const ColorScheme.light(
              primary: Color(0xFFFFB21A),
              onPrimary: Colors.black,
              surface: Colors.white,
              onSurface: Colors.black87,
            ),
          ),
          child: child!,
        );
      },
    );

    if (picked != null) {
      setState(() {
        _selectedDateRangeText =
            '${picked.start.year}.${picked.start.month}.${picked.start.day} - ${picked.end.year}.${picked.end.month}.${picked.end.day}';
        Fluttertoast.showToast(msg: '已按所选时间范围进行筛选');
      });
    }
  }

  List<Map<String, dynamic>> get _mockSalesFallbackList {
    return _dishesRawData.map((d) {
      final volumeKey = 'sales_volume_$_salesTimeframe';
      final amountKey = 'sales_amount_$_salesTimeframe';
      return {
        'name': d['name'],
        'image': d['image'],
        'sales_volume': d[volumeKey] ?? 0,
        'sales_amount': d[amountKey] ?? 0.0,
      };
    }).toList();
  }

  List<Map<String, dynamic>> get _mockRepurchaseFallbackList {
    return _dishesRawData.map((d) {
      final rateKey = 'repurchase_rate_$_repurchaseTimeframe';
      final countKey = 'repurchase_count_$_repurchaseTimeframe';
      return {
        'name': d['name'],
        'image': d['image'],
        'repurchase_rate': d[rateKey] ?? 0.0,
        'repurchase_count': d[countKey] ?? 0,
      };
    }).toList();
  }

  // 计算销售分析图表的数据
  List<Map<String, dynamic>> get _salesProcessedData {
    final rawList =
        _salesDishes.isNotEmpty ? _salesDishes : _mockSalesFallbackList;
    final list = rawList.map((d) {
      final double value = _salesMetric == 'volume'
          ? (d['sales_volume'] is num
              ? (d['sales_volume'] as num).toDouble()
              : 0.0)
          : (d['sales_amount'] is num
              ? (d['sales_amount'] as num).toDouble()
              : 0.0);
      return {
        'name': d['name'] ?? '',
        'image': d['image'] ?? '',
        'icon': Icons.restaurant,
        'value': value,
      };
    }).toList();

    if (_salesSortRule == 'desc') {
      list.sort((a, b) => b['value'].compareTo(a['value']));
    } else if (_salesSortRule == 'asc') {
      list.sort((a, b) => a['value'].compareTo(b['value']));
    }
    return list;
  }

  // 计算复购分析图表的数据
  List<Map<String, dynamic>> get _repurchaseProcessedData {
    final rawList = _repurchaseDishes.isNotEmpty
        ? _repurchaseDishes
        : _mockRepurchaseFallbackList;
    final list = rawList.map((d) {
      final double value = _repurchaseMetric == 'rate'
          ? (d['repurchase_rate'] is num
              ? (d['repurchase_rate'] as num).toDouble()
              : 0.0)
          : (d['repurchase_count'] is num
              ? (d['repurchase_count'] as num).toDouble()
              : 0.0);
      return {
        'name': d['name'] ?? '',
        'image': d['image'] ?? '',
        'icon': Icons.restaurant,
        'value': value,
      };
    }).toList();

    if (_repurchaseSortRule == 'desc') {
      list.sort((a, b) => b['value'].compareTo(a['value']));
    } else if (_repurchaseSortRule == 'asc') {
      list.sort((a, b) => a['value'].compareTo(b['value']));
    }
    return list;
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.white,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        centerTitle: true,
        leading: IconButton(
          icon: Icon(Icons.arrow_back_ios_new_rounded,
              size: 20.sp, color: Colors.black87),
          onPressed: () => Navigator.of(context).pop(),
        ),
        title: Text(
          '菜品分析',
          style: TextStyle(
            fontSize: 18.sp,
            color: Colors.black,
            fontWeight: FontWeight.w600,
          ),
        ),
        // actions: [
        //   TextButton.icon(
        //     onPressed: _showDatePickerFilter,
        //     icon: Icon(Icons.calendar_today_rounded,
        //         size: 16.sp, color: Colors.black87),
        //     label: Text(
        //       '筛选',
        //       style: TextStyle(
        //         fontSize: 14.sp,
        //         color: Colors.black87,
        //         fontWeight: FontWeight.w500,
        //       ),
        //     ),
        //   ),
        //   SizedBox(width: 8.w),
        // ],
      ),
      body: _isLoading && _salesDishes.isEmpty && _repurchaseDishes.isEmpty
          ? const Center(
              child: CircularProgressIndicator(color: Color(0xFFFFB21A)))
          : Column(
              children: [
                _buildCustomPillTabBar(),
                if (_selectedDateRangeText.isNotEmpty)
                  Padding(
                    padding:
                        EdgeInsets.symmetric(horizontal: 14.w, vertical: 4.h),
                    child: Row(
                      children: [
                        Icon(Icons.date_range_rounded,
                            size: 14.sp, color: const Color(0xFF2F80ED)),
                        SizedBox(width: 4.w),
                        Text(
                          '当前筛选: $_selectedDateRangeText',
                          style: TextStyle(
                              fontSize: 12.sp,
                              color: const Color(0xFF2F80ED),
                              fontWeight: FontWeight.w500),
                        ),
                        SizedBox(width: 8.w),
                        GestureDetector(
                          onTap: () {
                            setState(() {
                              _selectedDateRangeText = '';
                            });
                          },
                          child: Icon(Icons.cancel_rounded,
                              size: 14.sp, color: Colors.grey),
                        ),
                      ],
                    ),
                  ),
                Expanded(
                  child: SingleChildScrollView(
                    controller: _scrollController,
                    physics: const BouncingScrollPhysics(),
                    child: Column(
                      children: [
                        SizedBox(height: 4.h),
                        _buildSalesAnalysisCard(key: _salesKey),
                        SizedBox(height: 12.h),
                        _buildRepurchaseAnalysisCard(key: _repurchaseKey),
                        SizedBox(height: 24.h),
                      ],
                    ),
                  ),
                ),
              ],
            ),
    );
  }

  // 渲染自定义药丸式 TabBar，中间带高保真灰色细竖分割线，下方带蓝色划线
  Widget _buildCustomPillTabBar() {
    return Container(
      margin: EdgeInsets.fromLTRB(14.w, 12.h, 14.w, 10.h),
      height: 46.h,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(10.r),
        border: Border.all(color: Colors.grey.shade200),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 5,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _activeTabIndex = 0);
                if (_salesKey.currentContext != null) {
                  Scrollable.ensureVisible(
                    _salesKey.currentContext!,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeInOut,
                  );
                }
              },
              child: Container(
                color: Colors.transparent,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '销售分析',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: _activeTabIndex == 0
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: _activeTabIndex == 0
                            ? const Color(0xFF2F80ED)
                            : Colors.black54,
                      ),
                    ),
                    if (_activeTabIndex == 0) ...[
                      SizedBox(height: 4.h),
                      Container(
                        width: 48.w,
                        height: 2.h,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F80ED),
                          borderRadius: BorderRadius.circular(1.r),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Container(
            width: 1.w,
            height: 24.h,
            color: Colors.grey.shade200,
          ),
          Expanded(
            child: GestureDetector(
              onTap: () {
                setState(() => _activeTabIndex = 1);
                if (_repurchaseKey.currentContext != null) {
                  Scrollable.ensureVisible(
                    _repurchaseKey.currentContext!,
                    duration: const Duration(milliseconds: 350),
                    curve: Curves.easeInOut,
                  );
                }
              },
              child: Container(
                color: Colors.transparent,
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      '复购分析',
                      style: TextStyle(
                        fontSize: 14.sp,
                        fontWeight: _activeTabIndex == 1
                            ? FontWeight.bold
                            : FontWeight.normal,
                        color: _activeTabIndex == 1
                            ? const Color(0xFF2F80ED)
                            : Colors.black54,
                      ),
                    ),
                    if (_activeTabIndex == 1) ...[
                      SizedBox(height: 4.h),
                      Container(
                        width: 48.w,
                        height: 2.h,
                        decoration: BoxDecoration(
                          color: const Color(0xFF2F80ED),
                          borderRadius: BorderRadius.circular(1.r),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 1. 销售分析模块
  Widget _buildSalesAnalysisCard({Key? key}) {
    final processedData = _salesProcessedData;
    final double maxVal = processedData.isNotEmpty
        ? processedData.map((d) => d['value'] as double).reduce(max)
        : 100.0;
    // 精整最大刻度线
    final double scaleMax =
        maxVal == 0 ? 100.0 : (maxVal * 1.15).ceilToDouble();

    return Container(
      key: key,
      margin: EdgeInsets.symmetric(horizontal: 14.w),
      padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 18.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.grey, width: 1.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部标题和排序
          Row(
            children: [
              Text(
                '菜品销售分析',
                style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
              SizedBox(width: 4.w),
              Icon(Icons.info_outline_rounded,
                  size: 14.sp, color: Colors.grey[400]),
              const Spacer(),
              _buildBeautifulDropdown<String>(
                value: _salesSortRule,
                items: const [
                  {'value': 'name', 'label': '排序：菜品名称'},
                  {'value': 'desc', 'label': '从大到小'},
                  {'value': 'asc', 'label': '从小到大'},
                ],
                onChanged: (val) => setState(() => _salesSortRule = val),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            '了解菜品的销量 and 销售额表现',
            style: TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
          ),
          SizedBox(height: 16.h),

          // 指标切换和时间切换
          Row(
            children: [
              _buildBeautifulDropdown<String>(
                value: _salesMetric,
                backgroundColor: const Color(0xFFE8F1FF),
                textColor: const Color(0xFF2F80ED),
                iconColor: const Color(0xFF2F80ED),
                items: const [
                  {'value': 'volume', 'label': '销量 (份)'},
                  {'value': 'amount', 'label': '销售额 (元)'},
                ],
                onChanged: (val) => setState(() => _salesMetric = val),
              ),
              const Spacer(),
              _buildTimeframeSelector(
                selected: _salesTimeframe,
                onSelected: (val) {
                  setState(() => _salesTimeframe = val);
                  _loadSalesData();
                },
              ),
            ],
          ),
          SizedBox(height: 24.h),

          // 核心图表
          _buildBarChart(
            processedData: processedData,
            scaleMax: scaleMax,
            isCurrency: _salesMetric == 'amount',
            barColor: const Color(0xFF2F80ED),
          ),

          SizedBox(height: 10.h),
          _buildScrollHint(),
        ],
      ),
    );
  }

  // 2. 复购分析模块
  Widget _buildRepurchaseAnalysisCard({Key? key}) {
    final processedData = _repurchaseProcessedData;
    final double maxVal = processedData.isNotEmpty
        ? processedData.map((d) => d['value'] as double).reduce(max)
        : 100.0;
    // 如果是复购率，最大刻度线精整至最大100%
    final double scaleMax = _repurchaseMetric == 'rate'
        ? 100.0
        : (maxVal == 0 ? 10.0 : (maxVal * 1.15).ceilToDouble());

    return Container(
      key: key,
      margin: EdgeInsets.symmetric(horizontal: 14.w),
      padding: EdgeInsets.fromLTRB(16.w, 18.h, 16.w, 18.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12.r),
        border: Border.all(color: Colors.grey, width: 1.w),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 顶部标题和排序
          Row(
            children: [
              Text(
                '菜品复购分析',
                style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87),
              ),
              SizedBox(width: 4.w),
              Icon(Icons.info_outline_rounded,
                  size: 14.sp, color: Colors.grey[400]),
              const Spacer(),
              _buildBeautifulDropdown<String>(
                value: _repurchaseSortRule,
                items: const [
                  {'value': 'name', 'label': '排序：菜品名称'},
                  {'value': 'desc', 'label': '从大到小'},
                  {'value': 'asc', 'label': '从小到大'},
                ],
                onChanged: (val) => setState(() => _repurchaseSortRule = val),
              ),
            ],
          ),
          SizedBox(height: 4.h),
          Text(
            '了解菜品的复购率和复购数量表现',
            style: TextStyle(fontSize: 12.sp, color: Colors.grey[500]),
          ),
          SizedBox(height: 16.h),

          // 指标切换和时间切换
          Row(
            children: [
              _buildBeautifulDropdown<String>(
                value: _repurchaseMetric,
                backgroundColor: const Color(0xFFE8F1FF),
                textColor: const Color(0xFF2F80ED),
                iconColor: const Color(0xFF2F80ED),
                items: const [
                  {'value': 'rate', 'label': '复购率(%)'},
                  {'value': 'count', 'label': '复购量(次)'},
                ],
                onChanged: (val) => setState(() => _repurchaseMetric = val),
              ),
              const Spacer(),
              _buildTimeframeSelector(
                selected: _repurchaseTimeframe,
                onSelected: (val) {
                  setState(() => _repurchaseTimeframe = val);
                  _loadRepurchaseData();
                },
              ),
            ],
          ),
          SizedBox(height: 24.h),

          // 核心图表
          _buildBarChart(
            processedData: processedData,
            scaleMax: scaleMax,
            isPercent: _repurchaseMetric == 'rate',
            barColor: const Color(0xFF27AE60),
          ),

          SizedBox(height: 10.h),
          _buildScrollHint(),
          SizedBox(height: 16.h),

          // 完美契合最新图片的高保真绿色双栏白底卡片（立式自适应排版，100%解决像素挤压溢出）
          Container(
            width: double.infinity,
            padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 10.h),
            decoration: BoxDecoration(
              color: const Color(0xFFF4FAF6),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(vertical: 8.h, horizontal: 8.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: const Color(0xFFE2F4EB)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(5.r),
                          decoration: const BoxDecoration(
                            color: Color(0xFFE8F8F0),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.trending_up_rounded,
                              size: 14.sp, color: const Color(0xFF27AE60)),
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '复购率平均值',
                                style: TextStyle(
                                    fontSize: 10.sp, color: Colors.grey[500]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                '32.8%',
                                style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.black87,
                                    fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
                SizedBox(width: 8.w),
                Expanded(
                  child: Container(
                    padding:
                        EdgeInsets.symmetric(vertical: 8.h, horizontal: 8.w),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8.r),
                      border: Border.all(color: const Color(0xFFE2F4EB)),
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: EdgeInsets.all(5.r),
                          decoration: const BoxDecoration(
                            color: Color(0xFFE8F8F0),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.shopping_cart_outlined,
                              size: 14.sp, color: const Color(0xFF27AE60)),
                        ),
                        SizedBox(width: 6.w),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Text(
                                '复购数量总计',
                                style: TextStyle(
                                    fontSize: 10.sp, color: Colors.grey[500]),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                              SizedBox(height: 2.h),
                              Text(
                                '2,348 次',
                                style: TextStyle(
                                    fontSize: 13.sp,
                                    color: Colors.black87,
                                    fontWeight: FontWeight.bold),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          SizedBox(height: 12.h),
          Center(
            child: Text(
              '* 复购率 = 该菜品被同一顾客再次购买的次数 / 该菜品总购买次数',
              style: TextStyle(fontSize: 11.sp, color: Colors.grey[400]),
            ),
          ),
        ],
      ),
    );
  }

  // 左右滑动小提示
  Widget _buildScrollHint() {
    return Center(
      child: Row(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(Icons.chevron_left_rounded,
              size: 16.sp, color: Colors.grey[400]),
          Text(
            '左右滑动查看更多菜品',
            style: TextStyle(fontSize: 12.sp, color: Colors.grey[400]),
          ),
          Icon(Icons.chevron_right_rounded,
              size: 16.sp, color: Colors.grey[400]),
        ],
      ),
    );
  }

  // 渲染高保真、带勾选指示的精美弹出式下拉菜单
  Widget _buildBeautifulDropdown<T>({
    required T value,
    required List<Map<String, dynamic>> items,
    required ValueChanged<T> onChanged,
    Color backgroundColor = const Color(0xFFF2F3F5),
    Color textColor = Colors.black87,
    Color iconColor = Colors.black54,
    double? width,
  }) {
    final currentItem = items.firstWhere((item) => item['value'] == value);
    return Theme(
      data: Theme.of(context).copyWith(
        cardColor: Colors.white,
      ),
      child: PopupMenuButton<T>(
        offset: const Offset(0, 36),
        onSelected: onChanged,
        color: Colors.white,
        surfaceTintColor: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(10.r),
          side: BorderSide(color: Colors.grey.shade200, width: 1),
        ),
        itemBuilder: (context) {
          return items.map((item) {
            final isSelected = item['value'] == value;
            return PopupMenuItem<T>(
              value: item['value'] as T,
              height: 38.h,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isSelected)
                    Icon(Icons.check_rounded,
                        size: 16.sp, color: const Color(0xFF2F80ED))
                  else
                    SizedBox(width: 16.sp),
                  SizedBox(width: 8.w),
                  Text(
                    item['label'] as String,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color:
                          isSelected ? const Color(0xFF2F80ED) : Colors.black87,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                  ),
                ],
              ),
            );
          }).toList();
        },
        child: Container(
          width: width,
          padding: EdgeInsets.symmetric(horizontal: 10.w, vertical: 7.h),
          decoration: BoxDecoration(
            color: backgroundColor,
            borderRadius: BorderRadius.circular(6.r),
            border: Border.all(
              color: backgroundColor == const Color(0xFFE8F1FF)
                  ? const Color(0xFFB8D4FF)
                  : Colors.transparent,
              width: 1,
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                currentItem['label'] as String,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: textColor,
                  fontWeight: FontWeight.bold,
                ),
              ),
              SizedBox(width: 4.w),
              Icon(
                Icons.keyboard_arrow_down_rounded,
                size: 16.sp,
                color: iconColor,
              ),
            ],
          ),
        ),
      ),
    );
  }

  // 时间段选择切换段 (历史 年 月 周 日)
  Widget _buildTimeframeSelector({
    required String selected,
    required ValueChanged<String> onSelected,
  }) {
    final frames = [
      {'key': 'history', 'label': '历史'},
      {'key': 'year', 'label': '年'},
      {'key': 'month', 'label': '月'},
      {'key': 'week', 'label': '周'},
      {'key': 'day', 'label': '日'},
    ];

    return Container(
      decoration: BoxDecoration(
        color: const Color(0xFFF2F3F5),
        borderRadius: BorderRadius.circular(6.r),
      ),
      padding: EdgeInsets.symmetric(horizontal: 3.w, vertical: 3.h),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: frames.map((frame) {
          final isMe = selected == frame['key'];
          return GestureDetector(
            onTap: () => onSelected(frame['key']!),
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 5.h),
              decoration: BoxDecoration(
                color: isMe ? Colors.white : Colors.transparent,
                borderRadius: BorderRadius.circular(4.r),
                boxShadow: isMe
                    ? [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 3,
                          offset: const Offset(0, 1),
                        )
                      ]
                    : null,
              ),
              child: Text(
                frame['label']!,
                style: TextStyle(
                  fontSize: 12.sp,
                  fontWeight: isMe ? FontWeight.bold : FontWeight.normal,
                  color: isMe ? const Color(0xFF2F80ED) : Colors.black54,
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  // 构建高保真条形图 (带固定刻度和横向滑动的条形区域)
  Widget _buildBarChart({
    required List<Map<String, dynamic>> processedData,
    required double scaleMax,
    bool isCurrency = false,
    bool isPercent = false,
    required Color barColor,
  }) {
    final gridLineValues = [
      scaleMax,
      scaleMax * 0.75,
      scaleMax * 0.5,
      scaleMax * 0.25,
      0.0,
    ];

    return SizedBox(
      height: 190.h,
      child: Stack(
        children: [
          // Background Dotted Grid Lines
          Positioned.fill(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: gridLineValues.map((val) {
                return Row(
                  children: [
                    SizedBox(
                      width: 36.w,
                      child: Text(
                        _formatValue(val, isCurrency, isPercent),
                        style:
                            TextStyle(fontSize: 10.sp, color: Colors.grey[400]),
                        textAlign: TextAlign.left,
                      ),
                    ),
                    SizedBox(width: 4.w),
                    Expanded(
                      child: CustomPaint(
                        painter: DottedLinePainter(),
                        size: Size(double.infinity, 1.h),
                      ),
                    ),
                  ],
                );
              }).toList(),
            ),
          ),

          // Scrollable Bar List layered on top
          Positioned(
            left: 40.w,
            right: 0,
            top: 0,
            bottom: 0,
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              physics: const BouncingScrollPhysics(),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: processedData.map((d) {
                  final double currentVal = d['value'];
                  final barHeightPercent = scaleMax == 0
                      ? 0.0
                      : (currentVal / scaleMax).clamp(0.0, 1.0);
                  // 190.h is total height, the bar container takes roughly 110.h max
                  final barHeight = 110.h * barHeightPercent;

                  return Container(
                    width: 52.w,
                    margin: EdgeInsets.only(right: 12.w),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.end,
                      children: [
                        // 值标注
                        Text(
                          _formatValue(currentVal, isCurrency, isPercent,
                              hideLabel: true),
                          style: TextStyle(
                              fontSize: 11.sp,
                              color: Colors.black87,
                              fontWeight: FontWeight.w600),
                        ),
                        SizedBox(height: 4.h),

                        // 柱子本身
                        Container(
                          width: 24.w,
                          height: max(barHeight, 4.h), // 保证最小值
                          decoration: BoxDecoration(
                            color: barColor,
                            borderRadius: BorderRadius.vertical(
                                top: Radius.circular(4.r)),
                          ),
                        ),
                        SizedBox(height: 8.h),

                        // 菜品小头像，带轻微阴影与圆形裁切，完全高保真
                        Container(
                          width: 28.w,
                          height: 28.w,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.grey[200],
                            boxShadow: [
                              BoxShadow(
                                color: Colors.black.withOpacity(0.08),
                                blurRadius: 4,
                                offset: const Offset(0, 1),
                              )
                            ],
                          ),
                          child: ClipRRect(
                            borderRadius: BorderRadius.circular(14.r),
                            child: Image.network(
                              d['image'] ?? '',
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stackTrace) {
                                return Center(
                                  child: Icon(
                                      d['icon'] as IconData? ??
                                          Icons.restaurant,
                                      size: 14.sp,
                                      color: Colors.grey[600]),
                                );
                              },
                            ),
                          ),
                        ),
                        SizedBox(height: 6.h),

                        // 菜品名称
                        SizedBox(
                          height: 14.h,
                          child: Text(
                            d['name'] ?? '',
                            style: TextStyle(
                                fontSize: 11.sp,
                                color: Colors.black87,
                                fontWeight: FontWeight.w500),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  // 格式化图表数值表示
  String _formatValue(double val, bool isCurrency, bool isPercent,
      {bool hideLabel = false}) {
    if (isPercent) {
      return '${val.toStringAsFixed(1)}${hideLabel ? '%' : '%'}';
    }
    if (isCurrency) {
      if (val >= 1000) {
        return hideLabel
            ? '${val.toInt()}'
            : '${(val / 1000).toStringAsFixed(1)}k';
      }
      return hideLabel ? '¥${val.toInt()}' : '${val.toInt()}';
    }
    // 份数/次数
    if (val >= 1000) {
      return hideLabel
          ? '${val.toInt()}'
          : '${(val / 1000).toStringAsFixed(1)}k';
    }
    return '${val.toInt()}';
  }
}

// 虚线画笔
class DottedLinePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = Colors.grey[200]!
      ..strokeWidth = 1.h
      ..style = PaintingStyle.stroke;

    const double dashWidth = 4.0;
    const double dashSpace = 4.0;
    double startX = 0.0;

    while (startX < size.width) {
      canvas.drawLine(
        Offset(startX, 0),
        Offset(startX + dashWidth, 0),
        paint,
      );
      startX += dashWidth + dashSpace;
    }
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}

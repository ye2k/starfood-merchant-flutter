import 'dart:io';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:image_picker/image_picker.dart';
import '../../services/dish_service.dart';

// 固定的占位图片（暂时使用，后续迁移到OSS）
const String PLACEHOLDER_MEALSET_COVER =
    'https://via.placeholder.com/750x400/FF6B35/ffffff?text=套餐封面';
const String PLACEHOLDER_DISH_IMAGE =
    'https://via.placeholder.com/300x200/28a745/ffffff?text=菜品';

class MealSetAddPage extends StatefulWidget {
  const MealSetAddPage({super.key});

  @override
  State<MealSetAddPage> createState() => _MealSetAddPageState();
}

class _MealSetAddPageState extends State<MealSetAddPage> {
  final _formKey = GlobalKey<FormState>();
  final ImagePicker _picker = ImagePicker();
  final DishService _dishService = DishService();

  // 编辑模式
  bool _isEditMode = false;
  int? _mealSetId;
  Map<String, dynamic>? _editingMealSet;
  List<String> _selectedTypes = [];
  List<String> _availableTypes = ['招牌配餐', '时尚配餐', '经典配餐'];

  // 基本信息
  final _nameController = TextEditingController();
  final _descriptionController = TextEditingController();
  final _originalPriceController = TextEditingController();
  final _setPriceController = TextEditingController();
  final _servesCountController = TextEditingController(text: '2');
  final _dailyLimitController = TextEditingController();
  final _tagsController = TextEditingController();

  // 套餐类型
  String _selectedMealType = 'special';
  final List<Map<String, String>> _mealTypes = [
    {'value': 'breakfast', 'label': '早餐套餐', 'icon': '🌅'},
    {'value': 'lunch', 'label': '午餐套餐', 'icon': '☀️'},
    {'value': 'dinner', 'label': '晚餐套餐', 'icon': '🌙'},
    {'value': 'business', 'label': '商务套餐', 'icon': '💼'},
    {'value': 'family', 'label': '家庭套餐', 'icon': '👨‍👩‍👧‍👦'},
    {'value': 'couple', 'label': '情侣套餐', 'icon': '💑'},
    {'value': 'party', 'label': '聚会套餐', 'icon': '🎉'},
    {'value': 'special', 'label': '特色套餐', 'icon': '⭐'},
    {'value': 'quick', 'label': '快手套餐', 'icon': '⚡'},
    {'value': 'healthy', 'label': '健康套餐', 'icon': '🥗'},
  ];

  // 开关选项
  bool _isActive = true;
  bool _isRecommended = false;
  bool _isQuickOrder = true;

  // 供应时间
  TimeOfDay? _startTime;
  TimeOfDay? _endTime;

  // 封面图片
  File? _coverImageFile;

  // 已选菜品列表
  List<Map<String, dynamic>> _selectedDishes = [];

  List<Map<String, dynamic>> _existingMealSets = [];

  @override
  void initState() {
    super.initState();
    // 检查是否是编辑模式或新增模式传入参数
    final args = Get.arguments;
    if (args != null && args is Map<String, dynamic>) {
      if (args.containsKey('id') || args.containsKey('meal_set_id')) {
        _initEditMode(args);
      } else if (args.containsKey('selected_types')) {
        _selectedTypes = List<String>.from(args['selected_types'] ?? []);
      }
    }
    _loadAllExistingMealSets();
    _loadAllActiveTypes(); // 加载动态套餐类别

    // 监听原价变动，自动同步到套餐价以保证后端接口兼容
    _originalPriceController.addListener(() {
      _setPriceController.text = _originalPriceController.text;
    });
  }

  /// 动态加载有效的套餐类别配置
  Future<void> _loadAllActiveTypes() async {
    try {
      final configs = await _dishService.getMealSetTypeConfigs();
      final activeNames = configs
          .where((cfg) => cfg['is_enabled'] == true)
          .map((cfg) => cfg['name'].toString())
          .toList();

      setState(() {
        if (activeNames.isNotEmpty) {
          _availableTypes = activeNames;
        }
        if (_selectedTypes.isEmpty && activeNames.isNotEmpty) {
          _selectedTypes = [activeNames.first];
        } else if (_selectedTypes.isNotEmpty &&
            activeNames.isNotEmpty &&
            !activeNames.contains(_selectedTypes.first)) {
          _selectedTypes = [activeNames.first];
        }
      });
    } catch (e) {
      print('❌ [套餐创建] 动态加载可用类型配置失败: $e');
    }
  }

  /// 在新建套餐页面中显示套餐类型管理 Dialog
  void _showTypeManagementDialog() async {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(color: Color(0xFFFF6B35)),
      ),
    );

    List<Map<String, dynamic>> typeConfigs = [];
    try {
      typeConfigs = await _dishService.getMealSetTypeConfigs();
      if (mounted) Navigator.pop(context); // 关掉 Loading
    } catch (e) {
      if (mounted) Navigator.pop(context); // 关掉 Loading
      Fluttertoast.showToast(msg: '加载套餐分类配置失败: $e');
      return;
    }

    List<int> selectedIds = typeConfigs
        .where((cfg) => cfg['is_enabled'] == true)
        .map((cfg) => int.parse(cfg['id'].toString()))
        .toList();

    if (!mounted) return;

    showDialog(
      context: context,
      builder: (BuildContext context) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(16),
              ),
              title: const Text(
                '管理套餐类型',
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.bold,
                  color: Colors.black87,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      '勾选开启/关闭该套餐类别在店铺的展现状态：',
                      style: TextStyle(fontSize: 12, color: Colors.grey),
                    ),
                    const SizedBox(height: 12),
                    ...typeConfigs.map((typeConfig) {
                      final int typeId = int.parse(typeConfig['id'].toString());
                      final String typeName = typeConfig['name'].toString();
                      final isChecked = selectedIds.contains(typeId);

                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 6),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 4),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF9F9F9),
                          borderRadius: BorderRadius.circular(10),
                          border: Border.all(color: const Color(0xFFEEEEEE)),
                        ),
                        child: Row(
                          children: [
                            Checkbox(
                              activeColor: const Color(0xFFFF6B35),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(4),
                              ),
                              value: isChecked,
                              onChanged: (val) {
                                setDialogState(() {
                                  if (val == true) {
                                    if (selectedIds.length < 3) {
                                      selectedIds.add(typeId);
                                    } else {
                                      Fluttertoast.showToast(
                                          msg: '最多只能选择 3 个类型');
                                    }
                                  } else {
                                    selectedIds.remove(typeId);
                                  }
                                });
                              },
                            ),
                            Expanded(
                              child: Text(
                                typeName,
                                style: const TextStyle(
                                    fontSize: 14,
                                    fontWeight: FontWeight.w500,
                                    color: Colors.black87),
                              ),
                            ),
                            IconButton(
                              icon: const Icon(Icons.delete_outline_rounded,
                                  color: Colors.redAccent, size: 20),
                              onPressed: () async {
                                bool confirmDelete = await showDialog<bool>(
                                      context: context,
                                      builder: (context) => AlertDialog(
                                        title: const Text('确认删除类型'),
                                        content: Text('确定要删除“$typeName”套餐类型吗？'),
                                        actions: [
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, false),
                                            child: const Text('取消',
                                                style: TextStyle(
                                                    color: Colors.grey)),
                                          ),
                                          TextButton(
                                            onPressed: () =>
                                                Navigator.pop(context, true),
                                            child: const Text('删除',
                                                style: TextStyle(
                                                    color: Colors.red)),
                                          ),
                                        ],
                                      ),
                                    ) ??
                                    false;

                                if (confirmDelete) {
                                  try {
                                    await _dishService
                                        .deleteMealSetType(typeId);
                                    Fluttertoast.showToast(msg: '删除成功');

                                    final newConfigs = await _dishService
                                        .getMealSetTypeConfigs();
                                    setDialogState(() {
                                      typeConfigs = newConfigs;
                                      selectedIds.remove(typeId);
                                    });
                                  } catch (e) {
                                    final errorMsg = e
                                        .toString()
                                        .replaceAll('Exception: ', '');
                                    Fluttertoast.showToast(msg: errorMsg);
                                  }
                                }
                              },
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('取消', style: TextStyle(color: Colors.grey)),
                ),
                ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6B35),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(20),
                    ),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                  ),
                  onPressed: () async {
                    showDialog(
                      context: context,
                      barrierDismissible: false,
                      builder: (context) => const Center(
                        child:
                            CircularProgressIndicator(color: Color(0xFFFF6B35)),
                      ),
                    );

                    try {
                      List<Map<String, dynamic>> submitConfigs =
                          typeConfigs.map((cfg) {
                        final int id = int.parse(cfg['id'].toString());
                        return {
                          'id': id,
                          'is_enabled': selectedIds.contains(id),
                        };
                      }).toList();

                      await _dishService.saveMealSetTypeConfigs(submitConfigs);

                      if (context.mounted) {
                        Navigator.pop(context); // 关掉提交 Loading
                        Navigator.pop(context); // 关掉选择 Dialog
                      }

                      _loadAllActiveTypes();
                    } catch (e) {
                      if (context.mounted)
                        Navigator.pop(context); // 关掉提交 Loading
                      Fluttertoast.showToast(msg: '保存修改失败：$e');
                    }
                  },
                  child: const Text(
                    '保存并应用',
                    style: TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  /// 加载所有已有套餐，以便根据人数进行自动编排命名
  Future<void> _loadAllExistingMealSets() async {
    try {
      final list = await _dishService.getMealSets(status: 'all');
      setState(() {
        _existingMealSets = list;

        // 新建模式下，验证初始默认人数（例如2人）是否已经达到3个上限，如果是则自动跳过
        if (!_isEditMode) {
          int currentServes = int.tryParse(_servesCountController.text) ?? 2;
          String category = _getSelectedCategoryCore();
          if (_getCreatedCount(category, currentServes) >= 3) {
            int availableServes =
                _findAvailableServesCount(currentServes, true);
            _servesCountController.text = availableServes.toString();
          }
        }
      });
      _autoGenerateName();
    } catch (e) {
      print('❌ [套餐自动命名] 加载已有套餐失败: $e');
    }
  }

  String _getSelectedCategoryCore() {
    if (_selectedTypes.isEmpty) return '招牌'; // 默认 fallback
    final t = _selectedTypes.first;
    return t.replaceAll('配餐', '').replaceAll('餐', '');
  }

  int _getCreatedCount(String category, int servesCount) {
    int count = 0;
    for (var mealSet in _existingMealSets) {
      if (_isEditMode && mealSet['id'] == _mealSetId) {
        continue; // 在编辑模式下，不计算当前编辑套餐本身
      }
      int initialServes = mealSet['serves_count'] ?? 2;
      String name = (mealSet['name'] ?? '').toString().trim();

      // 判断套餐名称是否包含当前的固定套餐类型（招牌/时尚/经典），且人数相同
      if (initialServes == servesCount && name.contains(category)) {
        count++;
      }
    }
    return count;
  }

  int _findAvailableServesCount(int startValue, bool isIncrement) {
    String category = _getSelectedCategoryCore();
    int val = startValue;

    if (isIncrement) {
      while (val <= 20) {
        if (_getCreatedCount(category, val) < 3) {
          return val;
        }
        Fluttertoast.showToast(
            msg: '【${_getPeopleChinese(val)}】$category配餐已满 3 个上限，已自动跳过');
        val++;
      }
      // 如果 1-20 全满了，则往下查找
      val = startValue - 1;
      while (val >= 1) {
        if (_getCreatedCount(category, val) < 3) {
          return val;
        }
        val--;
      }
    } else {
      while (val >= 1) {
        if (_getCreatedCount(category, val) < 3) {
          return val;
        }
        Fluttertoast.showToast(
            msg: '【${_getPeopleChinese(val)}】$category配餐已满 3 个上限，已自动跳过');
        val--;
      }
      // 如果 1-20 全满了，则往上查找
      val = startValue + 1;
      while (val <= 20) {
        if (_getCreatedCount(category, val) < 3) {
          return val;
        }
        val++;
      }
    }
    return startValue; // 兜底返回
  }

  Widget _buildDropdownField({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String?> onChanged,
    bool required = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
                color: Colors.black87,
              ),
            ),
            if (required) ...[
              SizedBox(width: 4.w),
              Text(
                '*',
                style: TextStyle(
                  color: Colors.red,
                  fontSize: 14.sp,
                ),
              ),
            ],
            if (label == '套餐类型') ...[
              const Spacer(),
              GestureDetector(
                onTap: () {
                  _showTypeManagementDialog();
                },
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(Icons.settings,
                        size: 14.sp, color: const Color(0xFFFF6B35)),
                    SizedBox(width: 2.w),
                    Text(
                      '管理类型',
                      style: TextStyle(
                        fontSize: 12.sp,
                        color: const Color(0xFFFF6B35),
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
        SizedBox(height: 8.h),
        DropdownButtonFormField<String>(
          value: items.contains(value)
              ? value
              : (items.isNotEmpty ? items.first : null),
          decoration: InputDecoration(
            contentPadding:
                EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.r),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.r),
              borderSide: BorderSide(color: Colors.grey[300]!),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8.r),
              borderSide: BorderSide(color: const Color(0xFFFF6B35)),
            ),
            filled: true,
            fillColor: Colors.white,
          ),
          items: items.map((item) {
            return DropdownMenuItem<String>(
              value: item,
              child: Text(
                item,
                style: TextStyle(fontSize: 14.sp),
              ),
            );
          }).toList(),
          onChanged: onChanged,
        ),
      ],
    );
  }

  String _getSelectedTypesCoreString() {
    if (_selectedTypes.isEmpty) return '';
    return _selectedTypes.map((t) {
      if (t == '招牌配餐') return '招牌';
      if (t == '时尚配餐') return '时尚';
      if (t == '经典配餐') return '经典';
      return t.replaceAll('配餐', '');
    }).join('');
  }

  /// 自动生成符合规则的套餐名称
  void _autoGenerateName() {
    int currentServesCount = int.tryParse(_servesCountController.text) ?? 2;

    // 如果是编辑模式，且适用人数未改变，则保留原套餐名称
    if (_isEditMode && _editingMealSet != null) {
      int initialServesCount = _editingMealSet!['serves_count'] ?? 2;
      if (currentServesCount == initialServesCount) {
        _nameController.text = _editingMealSet!['name'] ?? '';
        return;
      }
    }

    // 在编辑模式下更改人数时，如果 _selectedTypes 为空，尝试从原名称反推已选类型
    if (_selectedTypes.isEmpty && _isEditMode && _editingMealSet != null) {
      String originalName = _editingMealSet!['name'] ?? '';
      List<String> foundTypes = [];
      if (originalName.contains('招牌')) foundTypes.add('招牌配餐');
      if (originalName.contains('时尚')) foundTypes.add('时尚配餐');
      if (originalName.contains('经典')) foundTypes.add('经典配餐');
      _selectedTypes = foundTypes;
    }

    // 生成前缀规则：
    // 人数 >= 2 人：「人数 + 选择的类型 + 配餐」，例：两人招牌配餐；
    // 人数 = 1 人：「一人 + 选择的类型 + 餐」（去掉“配”字），例：一人招牌餐。
    String countStr = _getPeopleChinese(currentServesCount);
    String typesStr = _getSelectedTypesCoreString();

    String prefix;
    if (currentServesCount == 1) {
      prefix = '$countStr${typesStr}餐';
    } else {
      prefix = '$countStr${typesStr}配餐';
    }

    // 查找该人数已在用的套餐名称，并提取出后缀字母
    List<String> existingLetters = [];
    for (var mealSet in _existingMealSets) {
      // 在编辑模式下，排除当前套餐本身，避免自己跟自己冲突
      if (_isEditMode && mealSet['id'] == _mealSetId) {
        continue;
      }

      String name = (mealSet['name'] ?? '').toString().trim();
      if (name.startsWith(prefix)) {
        String suffix = name.substring(prefix.length).trim();
        // 匹配后缀是否为大写字母 A/B/C/D... 等
        if (RegExp(r'^[A-Z]+$').hasMatch(suffix)) {
          existingLetters.add(suffix);
        }
      }
    }

    // 取现有末尾字母的下一位字母命名
    String nextLetter = 'A';
    if (existingLetters.isNotEmpty) {
      // 按长度及字母顺序排序，确保末尾字母在最后 (例如：A, B, C...)
      existingLetters.sort((a, b) {
        if (a.length != b.length) {
          return a.length.compareTo(b.length);
        }
        return a.compareTo(b);
      });
      String lastLetter = existingLetters.last;
      nextLetter = _getNextLetter(lastLetter);
    }

    _nameController.text = '$prefix$nextLetter';
    print('ℹ️ [套餐自动命名] 自动生成名称: ${_nameController.text}');
  }

  /// 适用人数转中文
  String _getPeopleChinese(int count) {
    if (count == 1) return '一人';
    if (count == 2) return '两人';
    final Map<int, String> map = {
      3: '三人',
      4: '四人',
      5: '五人',
      6: '六人',
      7: '七人',
      8: '八人',
      9: '九人',
      10: '十人',
    };
    if (map.containsKey(count)) {
      return map[count]!;
    }
    // 超过10人的数字转换
    final cnNums = ['零', '一', '二', '三', '四', '五', '六', '七', '八', '九', '十'];
    if (count > 10 && count < 20) {
      return '十${cnNums[count - 10]}人';
    } else if (count >= 20) {
      final tens = count ~/ 10;
      final units = count % 10;
      return '${cnNums[tens]}十${units > 0 ? cnNums[units] : ''}人';
    }
    return '${count}人';
  }

  /// 获取下一位字母 (A -> B -> C -> ...)
  String _getNextLetter(String currentLetter) {
    if (currentLetter.isEmpty) return 'A';
    int code = currentLetter.codeUnitAt(currentLetter.length - 1);
    // A 是 65, Z 是 90
    if (code >= 65 && code < 90) {
      return currentLetter.substring(0, currentLetter.length - 1) +
          String.fromCharCode(code + 1);
    } else if (code == 90) {
      // 溢出 Z 时追加字符
      return '${currentLetter}A';
    }
    return 'A';
  }

  /// 初始化编辑模式
  void _initEditMode(Map<String, dynamic> mealSet) {
    _isEditMode = true;
    _mealSetId = mealSet['id'];
    _editingMealSet = mealSet;

    // 填充基本信息
    _nameController.text = mealSet['name'] ?? '';
    _descriptionController.text = mealSet['description'] ?? '';
    _setPriceController.text = mealSet['set_price']?.toString() ?? '';
    _originalPriceController.text = mealSet['original_price']?.toString() ?? '';
    _servesCountController.text = (mealSet['serves_count'] ?? 2).toString();
    _tagsController.text = mealSet['tags'] ?? '';

    if (mealSet['daily_limit'] != null) {
      _dailyLimitController.text = mealSet['daily_limit'].toString();
    }

    // 填充开关选项
    _isActive = mealSet['is_active'] ?? true;
    _isRecommended = mealSet['is_recommended'] ?? false;
    _isQuickOrder = mealSet['is_quick_order'] ?? true;

    print('📝 编辑模式: 套餐ID=${_mealSetId}, 名称=${_nameController.text}');

    // 从 API 加载完整的套餐详情（包括菜品列表）
    _loadMealSetDetail();
  }

  /// 加载套餐详情（获取完整的菜品列表）
  Future<void> _loadMealSetDetail() async {
    if (_mealSetId == null) return;

    try {
      print('📦 加载套餐详情: ID=$_mealSetId');
      final detail = await _dishService.getMealSetDetail(_mealSetId!);

      setState(() {
        // 更新菜品列表（安全地转换类型）
        if (detail['dishes'] != null) {
          final dishesRaw = detail['dishes'] as List;
          _selectedDishes = dishesRaw.map((item) {
            if (item is Map<String, dynamic>) {
              return item;
            } else if (item is Map) {
              return Map<String, dynamic>.from(item);
            } else {
              return <String, dynamic>{};
            }
          }).toList();
          print('✅ 加载套餐菜品成功: ${_selectedDishes.length} 个菜品');
        }

        // 更新其他可能缺失的字段
        if (detail['description'] != null &&
            _descriptionController.text.isEmpty) {
          _descriptionController.text = detail['description'];
        }
        if (detail['tags'] != null && _tagsController.text.isEmpty) {
          _tagsController.text = detail['tags'];
        }
      });
    } catch (e) {
      print('❌ 加载套餐详情失败: $e');
      Fluttertoast.showToast(msg: '加载套餐详情失败');
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _descriptionController.dispose();
    _originalPriceController.dispose();
    _setPriceController.dispose();
    _servesCountController.dispose();
    _dailyLimitController.dispose();
    _tagsController.dispose();
    super.dispose();
  }

  // 计算原价（根据已选菜品）
  double get _calculatedOriginalPrice {
    double total = 0;
    for (var dish in _selectedDishes) {
      total += (dish['price'] ?? 0) * (dish['quantity'] ?? 1);
    }
    return total;
  }

  // 计算折扣率
  String get _discountRate {
    final original = double.tryParse(_originalPriceController.text) ?? 0;
    final setPrice = double.tryParse(_setPriceController.text) ?? 0;
    if (original > 0 && setPrice > 0) {
      final rate = (setPrice / original * 10).toStringAsFixed(1);
      return '$rate折';
    }
    return '';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF5F6F8),
      appBar: AppBar(
        title: Text(
          _isEditMode ? '编辑套餐' : '新建套餐',
          style: TextStyle(
            fontSize: 18.sp,
            fontWeight: FontWeight.bold,
          ),
        ),
        centerTitle: true,
        backgroundColor: Colors.white,
        foregroundColor: Colors.black87,
        elevation: 0,
        scrolledUnderElevation: 0,
        actions: [
          Container(
            margin: EdgeInsets.only(right: 12.w),
            child: TextButton(
              onPressed: _saveMealSet,
              style: TextButton.styleFrom(
                backgroundColor: const Color(0xFFFF6B35),
                padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 8.h),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(20),
                ),
              ),
              child: Text(
                '保存',
                style: TextStyle(
                  fontSize: 15.sp,
                  color: Colors.white,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          child: Column(
            children: [
              // 封面图片区域
              _buildCoverImageSection(),

              SizedBox(height: 12.h),

              // 基本信息卡片
              _buildBasicInfoCard(),

              SizedBox(height: 12.h),

              // 套餐菜品
              _buildDishesCard(),

              SizedBox(height: 12.h),

              // 价格设置
              _buildPriceCard(),

              SizedBox(height: 100.h),
            ],
          ),
        ),
      ),
      // 底部保存按钮
      bottomNavigationBar: _buildBottomBar(),
    );
  }

  /// 封面图片区域
  Widget _buildCoverImageSection() {
    return GestureDetector(
      onTap: _showImagePickerOptions,
      child: Container(
        width: double.infinity,
        height: 220.h,
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.05),
              blurRadius: 10,
              offset: const Offset(0, 3),
            ),
          ],
        ),
        child: _coverImageFile == null
            ? Stack(
                children: [
                  // 显示占位图
                  Positioned.fill(
                    child: Image.network(
                      PLACEHOLDER_MEALSET_COVER,
                      fit: BoxFit.cover,
                      errorBuilder: (context, error, stackTrace) {
                        return Container(
                          color: Colors.grey[200],
                          child: Icon(
                            Icons.image_not_supported,
                            size: 48.sp,
                            color: Colors.grey[400],
                          ),
                        );
                      },
                    ),
                  ),
                  // 提示文字覆盖层
                  Positioned.fill(
                    child: Container(
                      color: Colors.black26,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Container(
                            padding: EdgeInsets.all(20.w),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.9),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.add_photo_alternate_outlined,
                              size: 40.sp,
                              color: Colors.orange,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          Container(
                            padding: EdgeInsets.symmetric(
                                horizontal: 16.w, vertical: 8.h),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Column(
                              children: [
                                Text(
                                  '点击添加套餐封面图',
                                  style: TextStyle(
                                    fontSize: 14.sp,
                                    color: Colors.black87,
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                SizedBox(height: 4.h),
                                Text(
                                  '（暂时使用占位图，后续可上传真实图片）',
                                  style: TextStyle(
                                    fontSize: 11.sp,
                                    color: Colors.grey[600],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              )
            : Stack(
                children: [
                  // 显示已选择的图片
                  Positioned.fill(
                    child: Image.file(
                      _coverImageFile!,
                      fit: BoxFit.cover,
                    ),
                  ),
                  // 更换图片按钮
                  Positioned(
                    right: 12.w,
                    bottom: 12.h,
                    child: Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 12.w, vertical: 6.h),
                      decoration: BoxDecoration(
                        color: Colors.black54,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(Icons.edit, size: 16.sp, color: Colors.white),
                          SizedBox(width: 4.w),
                          Text(
                            '更换图片',
                            style: TextStyle(
                              fontSize: 12.sp,
                              color: Colors.white,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  // 删除图片按钮
                  Positioned(
                    right: 12.w,
                    top: 12.h,
                    child: GestureDetector(
                      onTap: () {
                        setState(() {
                          _coverImageFile = null;
                        });
                      },
                      child: Container(
                        padding: EdgeInsets.all(6.w),
                        decoration: const BoxDecoration(
                          color: Colors.black54,
                          shape: BoxShape.circle,
                        ),
                        child: Icon(
                          Icons.close,
                          size: 18.sp,
                          color: Colors.white,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }

  /// 基本信息卡片
  Widget _buildBasicInfoCard() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('基本信息'),
          SizedBox(height: 16.h),

          // 套餐名称（下拉选择框）
          _buildDropdownField(
            label: '套餐类型',
            value: _selectedTypes.isNotEmpty ? _selectedTypes.first : '招牌配餐',
            items: _availableTypes,
            required: true,
            onChanged: (newValue) {
              if (newValue != null) {
                setState(() {
                  _selectedTypes = [newValue];
                  // 切换套餐类型时，先验证当前适用人数是否已达 3 个上限
                  int currentServes =
                      int.tryParse(_servesCountController.text) ?? 2;
                  String category = _getSelectedCategoryCore();
                  if (_getCreatedCount(category, currentServes) >= 3) {
                    // 若已满，自动寻找当前方向（增加）最邻近的可用人数
                    int availableServes =
                        _findAvailableServesCount(currentServes, true);
                    _servesCountController.text = availableServes.toString();
                  }
                });
                _autoGenerateName();
              }
            },
          ),

          SizedBox(height: 8.h),

          // 最终生成套餐名称实时预览
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: Colors.grey[50],
              borderRadius: BorderRadius.circular(8.r),
              border: Border.all(color: Colors.grey[200]!),
            ),
            child: Row(
              children: [
                Icon(Icons.info_outline, size: 14.sp, color: Colors.grey[600]),
                SizedBox(width: 6.w),
                Expanded(
                  child: Text(
                    '系统将自动生成名称：${_nameController.text}',
                    style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                  ),
                ),
              ],
            ),
          ),

          SizedBox(height: 16.h),

          // 套餐描述
          _buildTextField(
            controller: _descriptionController,
            label: '套餐描述',
            hintText: '描述套餐内容和特色，吸引顾客下单',
            maxLines: 3,
            maxLength: 200,
          ),

          SizedBox(height: 16.h),

          // 适用人数
          Row(
            children: [
              Text(
                '适用人数',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
              ),
              const Spacer(),
              _buildNumberStepper(
                value: int.tryParse(_servesCountController.text) ?? 2,
                min: 1,
                max: 20,
                onChanged: (value) {
                  final int currentVal =
                      int.tryParse(_servesCountController.text) ?? 2;
                  final bool isIncrement = value > currentVal;

                  // 寻找可用的适用人数（自动跳过已创建满 3 个上限的人数）
                  final int finalVal =
                      _findAvailableServesCount(value, isIncrement);

                  setState(() {
                    _servesCountController.text = finalVal.toString();
                  });
                  _autoGenerateName();
                },
              ),
              SizedBox(width: 8.w),
              Text(
                '人份',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.grey[600],
                ),
              ),
            ],
          ),

          SizedBox(height: 16.h),

          // 标签
          _buildTextField(
            controller: _tagsController,
            label: '套餐标签',
            hintText: '例如：人气、推荐、划算（用逗号分隔）',
          ),
        ],
      ),
    );
  }

  /// 套餐类型选择卡片
  Widget _buildMealTypeCard() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('套餐类型'),
          SizedBox(height: 16.h),
          Wrap(
            spacing: 10.w,
            runSpacing: 10.h,
            children: _mealTypes.map((type) {
              final isSelected = _selectedMealType == type['value'];
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedMealType = type['value']!;
                  });
                },
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 14.w, vertical: 10.h),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? const Color(0xFFFF6B35).withOpacity(0.1)
                        : Colors.grey[100],
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFFF6B35)
                          : Colors.transparent,
                      width: 1.5,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        type['icon']!,
                        style: TextStyle(fontSize: 16.sp),
                      ),
                      SizedBox(width: 6.w),
                      Text(
                        type['label']!,
                        style: TextStyle(
                          fontSize: 13.sp,
                          color: isSelected
                              ? const Color(0xFFFF6B35)
                              : Colors.black87,
                          fontWeight:
                              isSelected ? FontWeight.w600 : FontWeight.normal,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  /// 套餐菜品卡片
  Widget _buildDishesCard() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              _buildSectionTitle('套餐菜品'),
              // 改用 GestureDetector 触发底部弹窗
              GestureDetector(
                onTap: _showDishTypeBottomSheet,
                child: Container(
                  padding:
                      EdgeInsets.symmetric(horizontal: 14.w, vertical: 8.h),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [
                        Color(0xFFFF6B35),
                        Color(0xFFFF8C5A),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(20),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFFFF6B35).withOpacity(0.3),
                        blurRadius: 8,
                        offset: const Offset(0, 2),
                      ),
                    ],
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add_circle_outline,
                          size: 18.sp, color: Colors.white),
                      SizedBox(width: 6.w),
                      Text(
                        '添加菜品',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: Colors.white,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          if (_selectedDishes.isEmpty) ...[
            SizedBox(height: 32.h),
            Center(
              child: Column(
                children: [
                  // 美化的空状态图标
                  Container(
                    width: 80.w,
                    height: 80.w,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: [
                          Colors.grey[100]!,
                          Colors.grey[50]!,
                        ],
                        begin: Alignment.topLeft,
                        end: Alignment.bottomRight,
                      ),
                      shape: BoxShape.circle,
                      boxShadow: [
                        BoxShadow(
                          color: Colors.grey.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Icon(
                      Icons.restaurant_menu,
                      size: 40.sp,
                      color: Colors.grey[400],
                    ),
                  ),
                  SizedBox(height: 20.h),
                  Text(
                    '还没有添加菜品',
                    style: TextStyle(
                      fontSize: 16.sp,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  SizedBox(height: 8.h),
                  Text(
                    '点击上方"添加菜品"按钮选择菜品',
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                  SizedBox(height: 6.h),
                  Text(
                    '可添加固定菜品或多选菜品组合',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[400],
                    ),
                  ),
                ],
              ),
            ),
            SizedBox(height: 32.h),
          ] else ...[
            SizedBox(height: 12.h),
            ...List.generate(_selectedDishes.length, (index) {
              return _buildDishItem(_selectedDishes[index], index);
            }),
            SizedBox(height: 12.h),
            // 显示原价合计
            Container(
              padding: EdgeInsets.all(14.w),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: [
                    const Color(0xFFFF6B35).withOpacity(0.1),
                    const Color(0xFFFF8C5A).withOpacity(0.05),
                  ],
                ),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(
                  color: const Color(0xFFFF6B35).withOpacity(0.2),
                  width: 1,
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    children: [
                      Icon(
                        Icons.calculate_outlined,
                        size: 18.sp,
                        color: const Color(0xFFFF6B35),
                      ),
                      SizedBox(width: 8.w),
                      Text(
                        '菜品原价合计',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                    ],
                  ),
                  Text(
                    '¥${_calculatedOriginalPrice.toStringAsFixed(2)}',
                    style: TextStyle(
                      fontSize: 18.sp,
                      color: const Color(0xFFFF6B35),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 菜品项（支持固定菜品和几选几菜品组）
  Widget _buildDishItem(Map<String, dynamic> dish, int index) {
    final dishType = dish['dish_type'] ?? 'fixed';

    if (dishType == 'choice') {
      return _buildChoiceDishGroupItem(dish, index);
    }
    return _buildFixedDishItem(dish, index);
  }

  /// 固定菜品项
  Widget _buildFixedDishItem(Map<String, dynamic> dish, int index) {
    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(
            color: const Color(0xFFFF6B35).withOpacity(0.2), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFFFF6B35).withOpacity(0.05),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Row(
        children: [
          // 菜品图片
          Container(
            width: 60.w,
            height: 60.w,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(10),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 4,
                  offset: const Offset(0, 2),
                ),
              ],
            ),
            child: ClipRRect(
              borderRadius: BorderRadius.circular(10),
              child: Container(
                color: Colors.grey[100],
                child: dish['image'] != null
                    ? Image.network(dish['image'], fit: BoxFit.cover)
                    : Icon(Icons.restaurant,
                        size: 28.sp, color: Colors.grey[400]),
              ),
            ),
          ),
          SizedBox(width: 12.w),
          // 菜品信息
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 4.w, vertical: 1.h),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6B35).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(2),
                      ),
                      child: Text(
                        '固定',
                        style: TextStyle(
                            fontSize: 10.sp, color: const Color(0xFFFF6B35)),
                      ),
                    ),
                    SizedBox(width: 6.w),
                    Expanded(
                      child: Text(
                        dish['name'] ?? '未知菜品',
                        style: TextStyle(
                            fontSize: 14.sp, fontWeight: FontWeight.w500),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 4.h),
                Text(
                  '¥${dish['price'] ?? 0}/份',
                  style: TextStyle(
                      fontSize: 13.sp, color: const Color(0xFFFF6B35)),
                ),
              ],
            ),
          ),
          // 数量控制
          _buildNumberStepper(
            value: dish['quantity'] ?? 1,
            min: 1,
            max: 10,
            onChanged: (value) {
              setState(() {
                _selectedDishes[index]['quantity'] = value;
              });
            },
          ),
          SizedBox(width: 8.w),
          // 删除按钮
          GestureDetector(
            onTap: () {
              setState(() {
                _selectedDishes.removeAt(index);
              });
            },
            child: Icon(Icons.close, size: 20.sp, color: Colors.grey[400]),
          ),
        ],
      ),
    );
  }

  /// 几选几菜品组项
  Widget _buildChoiceDishGroupItem(Map<String, dynamic> dish, int index) {
    // 安全地转换 alternatives 列表
    final alternativesRaw = dish['alternatives'];
    final List<Map<String, dynamic>> alternatives;
    if (alternativesRaw is List) {
      alternatives = alternativesRaw
          .map((item) => item is Map<String, dynamic>
              ? item
              : Map<String, dynamic>.from(item as Map))
          .toList();
    } else {
      alternatives = [];
    }

    final requiredSelections = dish['required_selections'] ?? 1;
    final groupName = dish['group_name'] ?? '可选菜品';

    return Container(
      margin: EdgeInsets.only(bottom: 10.h),
      padding: EdgeInsets.all(12.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Colors.blue.withOpacity(0.3), width: 1.5),
        boxShadow: [
          BoxShadow(
            color: Colors.blue.withOpacity(0.08),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 标题行
          Row(
            children: [
              Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFF667eea), Color(0xFF764ba2)],
                  ),
                  borderRadius: BorderRadius.circular(6),
                  boxShadow: [
                    BoxShadow(
                      color: const Color(0xFF667eea).withOpacity(0.3),
                      blurRadius: 4,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                child: Text(
                  '${alternatives.length}选$requiredSelections',
                  style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.white,
                      fontWeight: FontWeight.bold),
                ),
              ),
              SizedBox(width: 8.w),
              Expanded(
                child: Text(
                  groupName,
                  style:
                      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w600),
                ),
              ),
              // 编辑按钮
              GestureDetector(
                onTap: () => _editChoiceDishGroup(index),
                child: Icon(Icons.edit, size: 18.sp, color: Colors.blue),
              ),
              SizedBox(width: 12.w),
              // 删除按钮
              GestureDetector(
                onTap: () {
                  setState(() {
                    _selectedDishes.removeAt(index);
                  });
                },
                child: Icon(Icons.close, size: 20.sp, color: Colors.grey[400]),
              ),
            ],
          ),
          SizedBox(height: 8.h),
          // 可选菜品列表
          Wrap(
            spacing: 8.w,
            runSpacing: 6.h,
            children: alternatives.map((alt) {
              return Container(
                padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(4),
                  border: Border.all(color: Colors.grey[300]!),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      alt['name'] ?? '',
                      style: TextStyle(fontSize: 12.sp, color: Colors.black87),
                    ),
                    SizedBox(width: 4.w),
                    Text(
                      '¥${alt['price'] ?? 0}',
                      style:
                          TextStyle(fontSize: 11.sp, color: Colors.grey[600]),
                    ),
                  ],
                ),
              );
            }).toList(),
          ),
          SizedBox(height: 6.h),
          // 价格说明
          Text(
            '顾客需从以上${alternatives.length}个菜品中选择$requiredSelections个',
            style: TextStyle(fontSize: 11.sp, color: Colors.grey[600]),
          ),
        ],
      ),
    );
  }

  /// 价格设置卡片
  Widget _buildPriceCard() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('价格设置'),
          SizedBox(height: 16.h),

          // 原价
          _buildPriceField(
            controller: _originalPriceController,
            label: '价格',
            hintText: '套餐内菜品单点总价',
            suffix: _calculatedOriginalPrice > 0
                ? TextButton(
                    onPressed: () {
                      setState(() {
                        _originalPriceController.text =
                            _calculatedOriginalPrice.toStringAsFixed(2);
                      });
                    },
                    child: Text(
                      '自动计算',
                      style: TextStyle(fontSize: 12.sp),
                    ),
                  )
                : null,
          ),
        ],
      ),
    );
  }

  /// 高级设置卡片
  Widget _buildAdvancedSettingsCard() {
    return Container(
      margin: EdgeInsets.symmetric(horizontal: 12.w),
      padding: EdgeInsets.all(16.w),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.03),
            blurRadius: 10,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _buildSectionTitle('高级设置'),
          SizedBox(height: 16.h),

          // 供应时间
          _buildTimeRangePicker(),

          Divider(height: 32.h),

          // 开关选项
          _buildSwitchItem(
            title: '立即启用',
            subtitle: '保存后套餐立即上架',
            value: _isActive,
            onChanged: (value) => setState(() => _isActive = value),
          ),

          SizedBox(height: 16.h),

          _buildSwitchItem(
            title: '推荐套餐',
            subtitle: '在首页推荐位展示',
            value: _isRecommended,
            onChanged: (value) => setState(() => _isRecommended = value),
          ),

          SizedBox(height: 16.h),

          _buildSwitchItem(
            title: '支持一键点餐',
            subtitle: '用户可快速下单此套餐',
            value: _isQuickOrder,
            onChanged: (value) => setState(() => _isQuickOrder = value),
          ),
        ],
      ),
    );
  }

  /// 时间范围选择器
  Widget _buildTimeRangePicker() {
    return Row(
      children: [
        Text(
          '供应时间',
          style: TextStyle(
            fontSize: 14.sp,
            color: Colors.black87,
            fontWeight: FontWeight.w500,
          ),
        ),
        const Spacer(),
        GestureDetector(
          onTap: () => _selectTime(true),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _startTime?.format(context) ?? '开始时间',
              style: TextStyle(
                fontSize: 14.sp,
                color: _startTime != null ? Colors.black87 : Colors.grey[500],
              ),
            ),
          ),
        ),
        Padding(
          padding: EdgeInsets.symmetric(horizontal: 8.w),
          child: Text(
            '至',
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[600],
            ),
          ),
        ),
        GestureDetector(
          onTap: () => _selectTime(false),
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
            decoration: BoxDecoration(
              color: Colors.grey[100],
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              _endTime?.format(context) ?? '结束时间',
              style: TextStyle(
                fontSize: 14.sp,
                color: _endTime != null ? Colors.black87 : Colors.grey[500],
              ),
            ),
          ),
        ),
      ],
    );
  }

  /// 底部栏
  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.fromLTRB(16.w, 16.h, 16.w, 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            // 预览价格
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        '套餐价 ',
                        style: TextStyle(
                          fontSize: 15.sp,
                          color: Colors.grey[700],
                          fontWeight: FontWeight.w500,
                        ),
                      ),
                      Text(
                        '¥${_originalPriceController.text.isNotEmpty ? _originalPriceController.text : '0'}',
                        style: TextStyle(
                          fontSize: 24.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            // 保存按钮
            Container(
              width: 130.w,
              height: 48.h,
              decoration: BoxDecoration(
                gradient: const LinearGradient(
                  colors: [Color(0xFFFF6B35), Color(0xFFFF8C5A)],
                  begin: Alignment.centerLeft,
                  end: Alignment.centerRight,
                ),
                borderRadius: BorderRadius.circular(24),
                boxShadow: [
                  BoxShadow(
                    color: const Color(0xFFFF6B35).withOpacity(0.4),
                    blurRadius: 12,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: ElevatedButton(
                onPressed: _saveMealSet,
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.transparent,
                  shadowColor: Colors.transparent,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                  ),
                  padding: EdgeInsets.zero,
                ),
                child: Text(
                  '保存套餐',
                  style: TextStyle(
                    fontSize: 16.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ==================== 辅助组件 ====================

  Widget _buildSectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4.w,
          height: 16.h,
          decoration: BoxDecoration(
            color: const Color(0xFFFF6B35),
            borderRadius: BorderRadius.circular(2),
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
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String label,
    String? hintText,
    int maxLines = 1,
    int? maxLength,
    bool required = false,
    bool readOnly = false,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Text(
              label,
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.black87,
                fontWeight: FontWeight.w500,
              ),
            ),
            if (required)
              Text(
                ' *',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.red,
                ),
              ),
          ],
        ),
        SizedBox(height: 8.h),
        TextField(
          controller: controller,
          maxLines: maxLines,
          maxLength: maxLength,
          readOnly: readOnly,
          decoration: InputDecoration(
            hintText: hintText,
            hintStyle: TextStyle(
              fontSize: 14.sp,
              color: Colors.grey[400],
            ),
            filled: true,
            fillColor: readOnly ? Colors.grey[100] : Colors.grey[50],
            contentPadding: EdgeInsets.symmetric(
              horizontal: 12.w,
              vertical: 12.h,
            ),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(8),
              borderSide: BorderSide.none,
            ),
            counterStyle: TextStyle(
              fontSize: 11.sp,
              color: Colors.grey[400],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildPriceField({
    required TextEditingController controller,
    required String label,
    String? hintText,
    Widget? suffix,
  }) {
    return Row(
      children: [
        SizedBox(
          width: 70.w,
          child: Text(
            label,
            style: TextStyle(
              fontSize: 14.sp,
              color: Colors.black87,
              fontWeight: FontWeight.w500,
            ),
          ),
        ),
        Text(
          '¥',
          style: TextStyle(
            fontSize: 18.sp,
            color: const Color(0xFFFF6B35),
            fontWeight: FontWeight.bold,
          ),
        ),
        SizedBox(width: 8.w),
        Expanded(
          child: TextField(
            controller: controller,
            keyboardType: TextInputType.number,
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
            onChanged: (_) => setState(() {}),
            decoration: InputDecoration(
              hintText: hintText,
              hintStyle: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[400],
                fontWeight: FontWeight.normal,
              ),
              contentPadding: EdgeInsets.symmetric(
                horizontal: 12.w,
                vertical: 8.h,
              ),
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(8),
                borderSide: BorderSide(color: Colors.grey[300]!),
              ),
            ),
          ),
        ),
        if (suffix != null) ...[
          SizedBox(width: 8.w),
          suffix,
        ],
      ],
    );
  }

  Widget _buildNumberStepper({
    required int value,
    required int min,
    required int max,
    required ValueChanged<int> onChanged,
  }) {
    return Container(
      decoration: BoxDecoration(
        border: Border.all(color: Colors.grey[300]!),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          GestureDetector(
            onTap: value > min ? () => onChanged(value - 1) : null,
            child: Container(
              padding: EdgeInsets.all(6.w),
              child: Icon(
                Icons.remove,
                size: 16.sp,
                color: value > min ? Colors.black87 : Colors.grey[300],
              ),
            ),
          ),
          Container(
            padding: EdgeInsets.symmetric(horizontal: 12.w),
            child: Text(
              value.toString(),
              style: TextStyle(
                fontSize: 14.sp,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
          GestureDetector(
            onTap: value < max ? () => onChanged(value + 1) : null,
            child: Container(
              padding: EdgeInsets.all(6.w),
              child: Icon(
                Icons.add,
                size: 16.sp,
                color: value < max ? Colors.black87 : Colors.grey[300],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSwitchItem({
    required String title,
    required String subtitle,
    required bool value,
    required ValueChanged<bool> onChanged,
  }) {
    return Row(
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                title,
                style: TextStyle(
                  fontSize: 14.sp,
                  color: Colors.black87,
                  fontWeight: FontWeight.w500,
                ),
              ),
              SizedBox(height: 2.h),
              Text(
                subtitle,
                style: TextStyle(
                  fontSize: 12.sp,
                  color: Colors.grey[500],
                ),
              ),
            ],
          ),
        ),
        Switch(
          value: value,
          onChanged: onChanged,
          activeColor: const Color(0xFFFF6B35),
        ),
      ],
    );
  }

  // ==================== 交互方法 ====================

  /// 显示图片选择选项（相机/相册）
  void _showImagePickerOptions() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return Container(
          decoration: const BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SafeArea(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // 拖拽条
                Container(
                  margin: EdgeInsets.symmetric(vertical: 12.h),
                  width: 40.w,
                  height: 4.h,
                  decoration: BoxDecoration(
                    color: Colors.grey[300],
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),

                // 标题
                Padding(
                  padding: EdgeInsets.only(bottom: 8.h),
                  child: Text(
                    '选择图片来源',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),

                // 拍照选项
                ListTile(
                  leading: Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: const Color(0xFFFF6B35).withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.camera_alt,
                      color: const Color(0xFFFF6B35),
                      size: 24.sp,
                    ),
                  ),
                  title: Text(
                    '拍照',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    '使用相机拍摄新照片',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.camera);
                  },
                ),

                Divider(height: 1, indent: 72.w),

                // 相册选项
                ListTile(
                  leading: Container(
                    padding: EdgeInsets.all(10.w),
                    decoration: BoxDecoration(
                      color: Colors.blue.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.photo_library,
                      color: Colors.blue,
                      size: 24.sp,
                    ),
                  ),
                  title: Text(
                    '从相册选择',
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    '从手机相册中选择图片',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () {
                    Navigator.pop(context);
                    _pickImage(ImageSource.gallery);
                  },
                ),

                SizedBox(height: 16.h),

                // 取消按钮
                Padding(
                  padding: EdgeInsets.symmetric(horizontal: 16.w),
                  child: SizedBox(
                    width: double.infinity,
                    child: TextButton(
                      onPressed: () => Navigator.pop(context),
                      style: TextButton.styleFrom(
                        padding: EdgeInsets.symmetric(vertical: 12.h),
                        backgroundColor: Colors.grey[100],
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(8),
                        ),
                      ),
                      child: Text(
                        '取消',
                        style: TextStyle(
                          fontSize: 16.sp,
                          color: Colors.grey[700],
                        ),
                      ),
                    ),
                  ),
                ),

                SizedBox(height: 16.h),
              ],
            ),
          ),
        );
      },
    );
  }

  /// 选择图片
  Future<void> _pickImage(ImageSource source) async {
    try {
      final XFile? image = await _picker.pickImage(
        source: source,
        maxWidth: 1920,
        maxHeight: 1080,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _coverImageFile = File(image.path);
        });
        Fluttertoast.showToast(msg: '图片已选择');
      }
    } catch (e) {
      Fluttertoast.showToast(msg: '选择图片失败：$e');
    }
  }

  /// 添加固定菜品
  void _addFixedDish() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _DishSelectorSheet(
          selectedDishIds: _selectedDishes
              .where((d) => d['dish_type'] == 'fixed')
              .map((d) => d['id'] as int?)
              .whereType<int>()
              .toList(),
          onDishesSelected: (dishes) {
            setState(() {
              for (var dish in dishes) {
                // 检查是否已存在
                final existIndex = _selectedDishes.indexWhere(
                    (d) => d['dish_type'] == 'fixed' && d['id'] == dish['id']);
                if (existIndex == -1) {
                  _selectedDishes.add({
                    'dish_type': 'fixed',
                    'id': dish['id'],
                    'name': dish['name'],
                    'price':
                        double.tryParse(dish['price']?.toString() ?? '0') ?? 0,
                    'image': dish['thumbnail_image'],
                    'quantity': 1,
                  });
                }
              }
            });
          },
        );
      },
    );
  }

  /// 添加几选几菜品组
  void _addChoiceDishGroup() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _ChoiceDishGroupSheet(
          onGroupCreated: (groupData) {
            setState(() {
              _selectedDishes.add({
                'dish_type': 'choice',
                'group_name': groupData['group_name'],
                'required_selections': groupData['required_selections'],
                'allow_duplicate': groupData['allow_duplicate'] ?? false,
                'alternatives': groupData['alternatives'],
              });
            });
          },
        );
      },
    );
  }

  /// 编辑几选几菜品组
  void _editChoiceDishGroup(int index) {
    final dish = _selectedDishes[index];
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (context) {
        return _ChoiceDishGroupSheet(
          initialData: dish,
          onGroupCreated: (groupData) {
            setState(() {
              _selectedDishes[index] = {
                'dish_type': 'choice',
                'group_name': groupData['group_name'],
                'required_selections': groupData['required_selections'],
                'allow_duplicate': groupData['allow_duplicate'] ?? false,
                'alternatives': groupData['alternatives'],
              };
            });
          },
        );
      },
    );
  }

  Future<void> _selectTime(bool isStart) async {
    final time = await showTimePicker(
      context: context,
      initialTime: isStart
          ? (_startTime ?? const TimeOfDay(hour: 9, minute: 0))
          : (_endTime ?? const TimeOfDay(hour: 21, minute: 0)),
    );

    if (time != null) {
      setState(() {
        if (isStart) {
          _startTime = time;
        } else {
          _endTime = time;
        }
      });
    }
  }

  void _saveMealSet() async {
    final servesCountVal = int.tryParse(_servesCountController.text) ?? 2;
    final categoryVal = _getSelectedCategoryCore();
    if (_getCreatedCount(categoryVal, servesCountVal) >= 3) {
      Fluttertoast.showToast(
          msg:
              '【${_getPeopleChinese(servesCountVal)}】$categoryVal配餐已达到 3 个数量上限，无法创建！');
      return;
    }

    if (_nameController.text.trim().isEmpty) {
      Fluttertoast.showToast(msg: '请输入套餐名称');
      return;
    }

    if (_setPriceController.text.trim().isEmpty) {
      Fluttertoast.showToast(msg: '请输入套餐价格');
      return;
    }

    if (_selectedDishes.isEmpty) {
      Fluttertoast.showToast(msg: '请添加套餐菜品');
      return;
    }

    // 显示加载中
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => const Center(
        child: CircularProgressIndicator(),
      ),
    );

    try {
      final setPrice = double.tryParse(_setPriceController.text) ?? 0;
      final originalPrice = double.tryParse(_originalPriceController.text);
      final servesCount = int.tryParse(_servesCountController.text) ?? 2;
      final dailyLimit = _dailyLimitController.text.isNotEmpty
          ? int.tryParse(_dailyLimitController.text)
          : null;

      if (_isEditMode && _mealSetId != null) {
        // 编辑模式：更新套餐
        await _dishService.updateMealSet(
          mealSetId: _mealSetId!,
          name: _nameController.text.trim(),
          setPrice: setPrice,
          dishes: _selectedDishes,
          description: _descriptionController.text.trim(),
          servesCount: servesCount,
          originalPrice: originalPrice,
          coverImage: PLACEHOLDER_MEALSET_COVER,
          tags: _tagsController.text.trim(),
          isRecommended: _isRecommended,
          isQuickOrder: _isQuickOrder,
          dailyLimit: dailyLimit,
        );

        Navigator.pop(context); // 关闭加载框

        // 显示成功提示
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 28.sp),
                SizedBox(width: 8.w),
                const Text('保存成功'),
              ],
            ),
            content: const Text('套餐已更新，修改后需重新提交审核。'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Get.back(result: true); // 返回上一页并刷新
                },
                child: const Text('确定'),
              ),
            ],
          ),
        );
      } else {
        // 新建模式：创建套餐
        await _dishService.createMealSet(
          name: _nameController.text.trim(),
          setPrice: setPrice,
          dishes: _selectedDishes,
          description: _descriptionController.text.trim(),
          servesCount: servesCount,
          originalPrice: originalPrice,
          coverImage: PLACEHOLDER_MEALSET_COVER,
          tags: _tagsController.text.trim(),
          isRecommended: _isRecommended,
          isQuickOrder: _isQuickOrder,
          dailyLimit: dailyLimit,
          isDraft: false, // 直接提交审核
        );

        Navigator.pop(context); // 关闭加载框

        // 显示成功提示
        showDialog(
          context: context,
          builder: (context) => AlertDialog(
            title: Row(
              children: [
                Icon(Icons.check_circle, color: Colors.green, size: 28.sp),
                SizedBox(width: 8.w),
                const Text('提交成功'),
              ],
            ),
            content: const Text('套餐已提交审核，请等待平台审核通过后即可上架销售。'),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(context);
                  Get.back(result: true); // 返回上一页并刷新
                },
                child: const Text('确定'),
              ),
            ],
          ),
        );
      }
    } catch (e) {
      Navigator.pop(context); // 关闭加载框
      Fluttertoast.showToast(msg: '保存失败：$e');
    }
  }

  /// 显示菜品类型选择底部弹窗
  void _showDishTypeBottomSheet() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(20.r)),
        ),
        padding: EdgeInsets.symmetric(vertical: 24.h),
        child: SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // 标题
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Text(
                  '选择菜品类型',
                  style: TextStyle(
                    fontSize: 18.sp,
                    fontWeight: FontWeight.bold,
                    color: Colors.black87,
                  ),
                ),
              ),
              SizedBox(height: 8.h),
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Text(
                  '请选择您要添加的菜品类型',
                  style: TextStyle(
                    fontSize: 13.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ),
              SizedBox(height: 20.h),

              // 固定菜品选项
              _buildDishTypeOption(
                icon: Icons.restaurant,
                iconColor: const Color(0xFFFF6B35),
                iconBgColor: const Color(0xFFFF6B35).withOpacity(0.1),
                title: '固定菜品',
                subtitle: '套餐中必选的菜品，数量固定',
                onTap: () {
                  Navigator.pop(context);
                  _addFixedDish();
                },
              ),

              SizedBox(height: 12.h),

              // 分隔线
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: Divider(height: 1, color: Colors.grey[200]),
              ),

              SizedBox(height: 12.h),

              // 多选菜品选项
              _buildDishTypeOption(
                icon: Icons.format_list_numbered,
                iconColor: Colors.blue,
                iconBgColor: Colors.blue.withOpacity(0.1),
                title: '多选菜品（几选几）',
                subtitle: '顾客可从多个菜品中选择指定数量',
                onTap: () {
                  Navigator.pop(context);
                  _addChoiceDishGroup();
                },
              ),

              SizedBox(height: 16.h),

              // 取消按钮
              Padding(
                padding: EdgeInsets.symmetric(horizontal: 20.w),
                child: TextButton(
                  onPressed: () => Navigator.pop(context),
                  style: TextButton.styleFrom(
                    minimumSize: Size(double.infinity, 48.h),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                      side: BorderSide(color: Colors.grey[300]!),
                    ),
                  ),
                  child: Text(
                    '取消',
                    style: TextStyle(
                      fontSize: 15.sp,
                      color: Colors.grey[700],
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 构建菜品类型选项
  Widget _buildDishTypeOption({
    required IconData icon,
    required Color iconColor,
    required Color iconBgColor,
    required String title,
    required String subtitle,
    required VoidCallback onTap,
  }) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: EdgeInsets.symmetric(horizontal: 20.w, vertical: 12.h),
        child: Row(
          children: [
            // 图标
            Container(
              width: 48.w,
              height: 48.w,
              decoration: BoxDecoration(
                color: iconBgColor,
                borderRadius: BorderRadius.circular(12.r),
              ),
              child: Icon(
                icon,
                size: 24.sp,
                color: iconColor,
              ),
            ),
            SizedBox(width: 16.w),
            // 文字信息
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: TextStyle(
                      fontSize: 16.sp,
                      fontWeight: FontWeight.w600,
                      color: Colors.black87,
                    ),
                  ),
                  SizedBox(height: 4.h),
                  Text(
                    subtitle,
                    style: TextStyle(
                      fontSize: 13.sp,
                      color: Colors.grey[600],
                    ),
                  ),
                ],
              ),
            ),
            // 箭头
            Icon(
              Icons.arrow_forward_ios,
              size: 16.sp,
              color: Colors.grey[400],
            ),
          ],
        ),
      ),
    );
  }
}

/// 菜品选择器底部弹窗
class _DishSelectorSheet extends StatefulWidget {
  final List<int> selectedDishIds;
  final Function(List<Map<String, dynamic>>) onDishesSelected;

  const _DishSelectorSheet({
    required this.selectedDishIds,
    required this.onDishesSelected,
  });

  @override
  State<_DishSelectorSheet> createState() => _DishSelectorSheetState();
}

class _DishSelectorSheetState extends State<_DishSelectorSheet> {
  final DishService _dishService = DishService();

  List<Map<String, dynamic>> _categories = [];
  List<Map<String, dynamic>> _allDishes = [];
  String? _selectedCategoryId;
  bool _isLoading = true;

  // 已选中的菜品（本次选择）
  Set<int> _tempSelectedIds = {};

  @override
  void initState() {
    super.initState();
    _tempSelectedIds = Set.from(widget.selectedDishIds);
    _loadData();
  }

  Future<void> _loadData() async {
    try {
      final data = await _dishService.getDishesWithCategories();
      setState(() {
        // 安全地转换类型
        final categoriesRaw = data['categories'] as List? ?? [];
        _categories = categoriesRaw.map((item) {
          if (item is Map<String, dynamic>) return item;
          if (item is Map) return Map<String, dynamic>.from(item);
          return <String, dynamic>{};
        }).toList();

        final dishesRaw = data['dishes'] as List? ?? [];
        _allDishes = dishesRaw.map((item) {
          if (item is Map<String, dynamic>) return item;
          if (item is Map) return Map<String, dynamic>.from(item);
          return <String, dynamic>{};
        }).toList();

        _isLoading = false;
      });
    } catch (e) {
      setState(() {
        _isLoading = false;
      });
      Fluttertoast.showToast(msg: '加载失败：$e');
    }
  }

  // 获取当前分类下的菜品（只显示已审核通过且正常销售的）
  List<Map<String, dynamic>> get _filteredDishes {
    // 先筛选出可用的菜品（审核通过且上架）
    final availableDishes = _allDishes.where((dish) {
      final auditStatus = dish['audit_status'];
      final saleStatus = dish['sale_status'];
      // 只有审核通过且上架的菜品才能选择
      return auditStatus == 'approved' && saleStatus == 'on_sale';
    }).toList();

    if (_selectedCategoryId == null || _selectedCategoryId == '0') {
      return availableDishes;
    }
    return availableDishes.where((dish) {
      return dish['category_id']?.toString() == _selectedCategoryId;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.75,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(
        children: [
          // 顶部标题栏
          _buildHeader(),

          // 主体内容
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : Row(
                    children: [
                      // 左侧分类列表
                      _buildCategoryList(),

                      // 右侧菜品列表
                      Expanded(child: _buildDishList()),
                    ],
                  ),
          ),

          // 底部确认栏
          _buildBottomBar(),
        ],
      ),
    );
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border(
          bottom: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            '选择菜品',
            style: TextStyle(
              fontSize: 18.sp,
              fontWeight: FontWeight.bold,
            ),
          ),
          Row(
            children: [
              if (_tempSelectedIds.isNotEmpty)
                Container(
                  padding: EdgeInsets.symmetric(horizontal: 8.w, vertical: 4.h),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFF6B35).withOpacity(0.1),
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    '已选 ${_tempSelectedIds.length}',
                    style: TextStyle(
                      fontSize: 12.sp,
                      color: const Color(0xFFFF6B35),
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              SizedBox(width: 8.w),
              IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
                padding: EdgeInsets.zero,
                constraints: const BoxConstraints(),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryList() {
    return Container(
      width: 100.w,
      decoration: BoxDecoration(
        color: Colors.grey[50],
        border: Border(
          right: BorderSide(color: Colors.grey[200]!),
        ),
      ),
      child: ListView.builder(
        padding: EdgeInsets.symmetric(vertical: 8.h),
        itemCount: _categories.length,
        itemBuilder: (context, index) {
          final category = _categories[index];
          final categoryId = category['id']?.toString();
          final isSelected = _selectedCategoryId == categoryId ||
              (_selectedCategoryId == null && index == 0);

          // 计算该分类下可用的菜品数量（审核通过且上架）
          final availableDishes = _allDishes.where((d) {
            final auditStatus = d['audit_status'];
            final saleStatus = d['sale_status'];
            return auditStatus == 'approved' && saleStatus == 'on_sale';
          });
          final dishCount = categoryId == '0' || categoryId == null
              ? availableDishes.length
              : availableDishes
                  .where((d) => d['category_id']?.toString() == categoryId)
                  .length;

          return GestureDetector(
            onTap: () {
              setState(() {
                _selectedCategoryId = categoryId;
              });
            },
            child: Container(
              padding: EdgeInsets.symmetric(horizontal: 12.w, vertical: 14.h),
              decoration: BoxDecoration(
                color: isSelected ? Colors.white : Colors.transparent,
                border: Border(
                  left: BorderSide(
                    color: isSelected
                        ? const Color(0xFFFF6B35)
                        : Colors.transparent,
                    width: 3,
                  ),
                ),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    category['name'] ?? '全部',
                    style: TextStyle(
                      fontSize: 14.sp,
                      color:
                          isSelected ? const Color(0xFFFF6B35) : Colors.black87,
                      fontWeight:
                          isSelected ? FontWeight.bold : FontWeight.normal,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  SizedBox(height: 2.h),
                  Text(
                    '$dishCount个',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: Colors.grey[500],
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildDishList() {
    final dishes = _filteredDishes;

    if (dishes.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              Icons.restaurant_menu,
              size: 48.sp,
              color: Colors.grey[300],
            ),
            SizedBox(height: 12.h),
            Text(
              '该分类下暂无菜品',
              style: TextStyle(
                fontSize: 14.sp,
                color: Colors.grey[500],
              ),
            ),
          ],
        ),
      );
    }

    return ListView.builder(
      padding: EdgeInsets.all(12.w),
      itemCount: dishes.length,
      itemBuilder: (context, index) {
        final dish = dishes[index];
        final dishId = dish['id'] as int?;
        final isSelected = dishId != null && _tempSelectedIds.contains(dishId);

        return GestureDetector(
          onTap: () {
            if (dishId != null) {
              setState(() {
                if (isSelected) {
                  _tempSelectedIds.remove(dishId);
                } else {
                  _tempSelectedIds.add(dishId);
                }
              });
            }
          },
          child: Container(
            margin: EdgeInsets.only(bottom: 10.h),
            padding: EdgeInsets.all(10.w),
            decoration: BoxDecoration(
              color: isSelected
                  ? const Color(0xFFFF6B35).withOpacity(0.05)
                  : Colors.white,
              borderRadius: BorderRadius.circular(8),
              border: Border.all(
                color: isSelected ? const Color(0xFFFF6B35) : Colors.grey[200]!,
                width: isSelected ? 1.5 : 1,
              ),
            ),
            child: Row(
              children: [
                // 选中状态
                Container(
                  width: 22.w,
                  height: 22.w,
                  decoration: BoxDecoration(
                    color: isSelected ? const Color(0xFFFF6B35) : Colors.white,
                    borderRadius: BorderRadius.circular(11),
                    border: Border.all(
                      color: isSelected
                          ? const Color(0xFFFF6B35)
                          : Colors.grey[300]!,
                      width: 1.5,
                    ),
                  ),
                  child: isSelected
                      ? Icon(
                          Icons.check,
                          size: 14.sp,
                          color: Colors.white,
                        )
                      : null,
                ),
                SizedBox(width: 10.w),

                // 菜品图片
                ClipRRect(
                  borderRadius: BorderRadius.circular(6),
                  child: Container(
                    width: 50.w,
                    height: 50.w,
                    color: Colors.grey[200],
                    child: dish['thumbnail_image'] != null
                        ? Image.network(
                            dish['thumbnail_image'],
                            fit: BoxFit.cover,
                            errorBuilder: (context, error, stackTrace) {
                              return Icon(
                                Icons.restaurant,
                                size: 24.sp,
                                color: Colors.grey[400],
                              );
                            },
                          )
                        : Icon(
                            Icons.restaurant,
                            size: 24.sp,
                            color: Colors.grey[400],
                          ),
                  ),
                ),
                SizedBox(width: 10.w),

                // 菜品信息
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        dish['name'] ?? '未知菜品',
                        style: TextStyle(
                          fontSize: 14.sp,
                          fontWeight: FontWeight.w500,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      SizedBox(height: 4.h),
                      Text(
                        '¥${dish['price'] ?? 0}',
                        style: TextStyle(
                          fontSize: 14.sp,
                          color: const Color(0xFFFF6B35),
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _buildBottomBar() {
    return Container(
      padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
      decoration: BoxDecoration(
        color: Colors.white,
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.05),
            blurRadius: 10,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        child: Row(
          children: [
            // 清空选择
            if (_tempSelectedIds.isNotEmpty)
              TextButton(
                onPressed: () {
                  setState(() {
                    _tempSelectedIds.clear();
                  });
                },
                child: Text(
                  '清空选择',
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: Colors.grey[600],
                  ),
                ),
              ),
            const Spacer(),

            // 确认按钮
            SizedBox(
              width: 120.w,
              height: 44.h,
              child: ElevatedButton(
                onPressed: _tempSelectedIds.isEmpty
                    ? null
                    : () {
                        // 获取选中的菜品数据
                        final selectedDishes = _allDishes.where((dish) {
                          final dishId = dish['id'] as int?;
                          return dishId != null &&
                              _tempSelectedIds.contains(dishId);
                        }).toList();

                        widget.onDishesSelected(selectedDishes);
                        Navigator.pop(context);
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6B35),
                  disabledBackgroundColor: Colors.grey[300],
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(22),
                  ),
                  elevation: 0,
                ),
                child: Text(
                  _tempSelectedIds.isEmpty
                      ? '请选择菜品'
                      : '确认添加(${_tempSelectedIds.length})',
                  style: TextStyle(
                    fontSize: 14.sp,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// 几选几菜品组创建/编辑弹窗
class _ChoiceDishGroupSheet extends StatefulWidget {
  final Map<String, dynamic>? initialData;
  final Function(Map<String, dynamic>) onGroupCreated;

  const _ChoiceDishGroupSheet({
    this.initialData,
    required this.onGroupCreated,
  });

  @override
  State<_ChoiceDishGroupSheet> createState() => _ChoiceDishGroupSheetState();
}

class _ChoiceDishGroupSheetState extends State<_ChoiceDishGroupSheet> {
  final DishService _dishService = DishService();
  final TextEditingController _groupNameController = TextEditingController();

  List<Map<String, dynamic>> _allDishes = [];
  List<Map<String, dynamic>> _selectedAlternatives = [];
  int _requiredSelections = 1;
  bool _allowDuplicate = false; // 是否允许重复选择
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    if (widget.initialData != null) {
      _groupNameController.text = widget.initialData!['group_name'] ?? '';
      _requiredSelections = widget.initialData!['required_selections'] ?? 1;
      _allowDuplicate = widget.initialData!['allow_duplicate'] ?? false;

      // 安全地转换 alternatives 列表
      final alternativesRaw =
          widget.initialData!['alternatives'] as List? ?? [];
      _selectedAlternatives = alternativesRaw.map((item) {
        if (item is Map<String, dynamic>) return item;
        if (item is Map) return Map<String, dynamic>.from(item);
        return <String, dynamic>{};
      }).toList();
    }
    _loadDishes();
  }

  @override
  void dispose() {
    _groupNameController.dispose();
    super.dispose();
  }

  Future<void> _loadDishes() async {
    try {
      final data = await _dishService.getDishesWithCategories();

      // 安全地转换菜品列表
      final dishesRaw = data['dishes'] as List? ?? [];
      final allDishes = dishesRaw.map((item) {
        if (item is Map<String, dynamic>) return item;
        if (item is Map) return Map<String, dynamic>.from(item);
        return <String, dynamic>{};
      }).toList();

      // 只显示审核通过且上架的菜品
      setState(() {
        _allDishes = allDishes.where((dish) {
          return dish['audit_status'] == 'approved' &&
              dish['sale_status'] == 'on_sale';
        }).toList();
        _isLoading = false;
      });
    } catch (e) {
      setState(() => _isLoading = false);
      Fluttertoast.showToast(msg: '加载菜品失败');
    }
  }

  bool _isDishSelected(int dishId) {
    return _selectedAlternatives.any((d) => d['id'] == dishId);
  }

  void _toggleDish(Map<String, dynamic> dish) {
    setState(() {
      final dishId = dish['id'];
      if (_isDishSelected(dishId)) {
        _selectedAlternatives.removeWhere((d) => d['id'] == dishId);
      } else {
        _selectedAlternatives.add({
          'id': dish['id'],
          'name': dish['name'],
          'price': double.tryParse(dish['price']?.toString() ?? '0') ?? 0,
          'image': dish['thumbnail_image'],
        });
      }
      // 确保需选数量不超过可选数量
      if (_requiredSelections > _selectedAlternatives.length &&
          _selectedAlternatives.isNotEmpty) {
        _requiredSelections = _selectedAlternatives.length;
      }
    });
  }

  void _confirm() {
    if (_groupNameController.text.trim().isEmpty) {
      Fluttertoast.showToast(msg: '请输入分组名称');
      return;
    }
    if (_selectedAlternatives.length < 2) {
      Fluttertoast.showToast(msg: '请至少选择2个菜品');
      return;
    }

    widget.onGroupCreated({
      'group_name': _groupNameController.text.trim(),
      'required_selections': _requiredSelections,
      'allow_duplicate': _allowDuplicate,
      'alternatives': _selectedAlternatives,
    });
    Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      height: MediaQuery.of(context).size.height * 0.85,
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      child: Column(
        children: [
          // 顶部标题栏
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: Colors.grey[200]!)),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  widget.initialData != null ? '编辑几选几' : '添加几选几',
                  style:
                      TextStyle(fontSize: 18.sp, fontWeight: FontWeight.bold),
                ),
                IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close),
                ),
              ],
            ),
          ),

          // 设置区域
          Container(
            padding: EdgeInsets.all(16.w),
            decoration: BoxDecoration(
              color: Colors.blue[50],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 分组名称
                TextField(
                  controller: _groupNameController,
                  decoration: InputDecoration(
                    labelText: '分组名称',
                    hintText: '例如：主食、饮品、小菜',
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(8),
                      borderSide: BorderSide.none,
                    ),
                    contentPadding:
                        EdgeInsets.symmetric(horizontal: 12.w, vertical: 12.h),
                  ),
                ),
                SizedBox(height: 12.h),
                // 需选数量
                Row(
                  children: [
                    Text(
                      '顾客需选择',
                      style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                    ),
                    SizedBox(width: 12.w),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        children: [
                          IconButton(
                            onPressed: _requiredSelections > 1
                                ? () => setState(() => _requiredSelections--)
                                : null,
                            icon: Icon(Icons.remove, size: 18.sp),
                            constraints: BoxConstraints(minWidth: 36.w),
                          ),
                          Container(
                            padding: EdgeInsets.symmetric(horizontal: 12.w),
                            child: Text(
                              '$_requiredSelections',
                              style: TextStyle(
                                  fontSize: 16.sp, fontWeight: FontWeight.bold),
                            ),
                          ),
                          IconButton(
                            onPressed: _requiredSelections <
                                    _selectedAlternatives.length
                                ? () => setState(() => _requiredSelections++)
                                : null,
                            icon: Icon(Icons.add, size: 18.sp),
                            constraints: BoxConstraints(minWidth: 36.w),
                          ),
                        ],
                      ),
                    ),
                    SizedBox(width: 8.w),
                    Text(
                      '个',
                      style: TextStyle(fontSize: 14.sp, color: Colors.black87),
                    ),
                    const Spacer(),
                    Container(
                      padding:
                          EdgeInsets.symmetric(horizontal: 10.w, vertical: 4.h),
                      decoration: BoxDecoration(
                        color: Colors.blue,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_selectedAlternatives.length}选$_requiredSelections',
                        style: TextStyle(
                            fontSize: 12.sp,
                            color: Colors.white,
                            fontWeight: FontWeight.bold),
                      ),
                    ),
                  ],
                ),
                SizedBox(height: 12.h),
                // 是否允许重复选择
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  padding:
                      EdgeInsets.symmetric(horizontal: 12.w, vertical: 8.h),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '允许重复选择',
                              style: TextStyle(
                                fontSize: 14.sp,
                                color: Colors.black87,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            SizedBox(height: 2.h),
                            Text(
                              '开启后，顾客可以多次选择同一菜品',
                              style: TextStyle(
                                fontSize: 12.sp,
                                color: Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      Switch(
                        value: _allowDuplicate,
                        onChanged: (value) {
                          setState(() {
                            _allowDuplicate = value;
                          });
                        },
                        activeColor: Colors.blue,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),

          // 已选菜品
          if (_selectedAlternatives.isNotEmpty)
            Container(
              padding: EdgeInsets.all(12.w),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    '已选菜品 (${_selectedAlternatives.length})',
                    style: TextStyle(fontSize: 13.sp, color: Colors.grey[600]),
                  ),
                  SizedBox(height: 8.h),
                  Wrap(
                    spacing: 8.w,
                    runSpacing: 6.h,
                    children: _selectedAlternatives.map((dish) {
                      return Container(
                        padding: EdgeInsets.symmetric(
                            horizontal: 10.w, vertical: 6.h),
                        decoration: BoxDecoration(
                          color: Colors.blue[100],
                          borderRadius: BorderRadius.circular(16),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Text(
                              dish['name'] ?? '',
                              style: TextStyle(
                                  fontSize: 12.sp, color: Colors.blue[800]),
                            ),
                            SizedBox(width: 4.w),
                            GestureDetector(
                              onTap: () => _toggleDish(dish),
                              child: Icon(Icons.close,
                                  size: 14.sp, color: Colors.blue[800]),
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                ],
              ),
            ),

          Divider(height: 1, color: Colors.grey[200]),

          // 菜品列表标题
          Padding(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 8.h),
            child: Row(
              children: [
                Text(
                  '选择可选菜品',
                  style:
                      TextStyle(fontSize: 14.sp, fontWeight: FontWeight.w500),
                ),
                const Spacer(),
                Text(
                  '已选 ${_selectedAlternatives.length} 个',
                  style: TextStyle(fontSize: 12.sp, color: Colors.grey[600]),
                ),
              ],
            ),
          ),

          // 菜品列表
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : ListView.builder(
                    padding: EdgeInsets.symmetric(horizontal: 12.w),
                    itemCount: _allDishes.length,
                    itemBuilder: (context, index) {
                      final dish = _allDishes[index];
                      final dishId = dish['id'] as int?;
                      final isSelected =
                          dishId != null && _isDishSelected(dishId);

                      return GestureDetector(
                        onTap: () => _toggleDish(dish),
                        child: Container(
                          margin: EdgeInsets.only(bottom: 8.h),
                          padding: EdgeInsets.all(10.w),
                          decoration: BoxDecoration(
                            color: isSelected ? Colors.blue[50] : Colors.white,
                            borderRadius: BorderRadius.circular(8),
                            border: Border.all(
                              color:
                                  isSelected ? Colors.blue : Colors.grey[200]!,
                              width: isSelected ? 1.5 : 1,
                            ),
                          ),
                          child: Row(
                            children: [
                              // 选择框
                              Container(
                                width: 22.w,
                                height: 22.w,
                                decoration: BoxDecoration(
                                  color:
                                      isSelected ? Colors.blue : Colors.white,
                                  borderRadius: BorderRadius.circular(11),
                                  border: Border.all(
                                    color: isSelected
                                        ? Colors.blue
                                        : Colors.grey[300]!,
                                  ),
                                ),
                                child: isSelected
                                    ? Icon(Icons.check,
                                        size: 14.sp, color: Colors.white)
                                    : null,
                              ),
                              SizedBox(width: 10.w),
                              // 菜品图片
                              ClipRRect(
                                borderRadius: BorderRadius.circular(6),
                                child: Container(
                                  width: 45.w,
                                  height: 45.w,
                                  color: Colors.grey[200],
                                  child: dish['thumbnail_image'] != null
                                      ? Image.network(dish['thumbnail_image'],
                                          fit: BoxFit.cover)
                                      : Icon(Icons.restaurant,
                                          size: 20.sp, color: Colors.grey[400]),
                                ),
                              ),
                              SizedBox(width: 10.w),
                              // 菜品信息
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      dish['name'] ?? '未知菜品',
                                      style: TextStyle(
                                          fontSize: 14.sp,
                                          fontWeight: FontWeight.w500),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                    SizedBox(height: 2.h),
                                    Text(
                                      '¥${dish['price'] ?? 0}',
                                      style: TextStyle(
                                          fontSize: 13.sp,
                                          color: const Color(0xFFFF6B35)),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),

          // 底部确认栏
          Container(
            padding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 12.h),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.05),
                  blurRadius: 10,
                  offset: const Offset(0, -2),
                ),
              ],
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 44.h,
                child: ElevatedButton(
                  onPressed:
                      _selectedAlternatives.length >= 2 ? _confirm : null,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.blue,
                    disabledBackgroundColor: Colors.grey[300],
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(22),
                    ),
                  ),
                  child: Text(
                    _selectedAlternatives.length >= 2
                        ? '确认 (${_selectedAlternatives.length}选$_requiredSelections)'
                        : '请至少选择2个菜品',
                    style:
                        TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

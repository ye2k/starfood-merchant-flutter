# 导入错误修复说明

## 问题原因
Flutter中使用相对路径导入（如 `../services/api_service.dart`）在某些情况下可能会失败。推荐使用 package 导入方式。

## 已修复的文件

### 1. `lib/pages/auth/shop_info_form_page.dart`
```dart
// 修改前
import '../services/api_service.dart';
import '../config/api_config.dart';

// 修改后
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/config/api_config.dart';
```

### 2. `lib/services/api_service.dart`
```dart
// 修改前
import '../config/api_config.dart';

// 修改后
import 'package:starfood_merchant/config/api_config.dart';
```

### 3. `lib/services/auth_service.dart`
```dart
// 修改前
import '../config/api_config.dart';
import 'api_service.dart';

// 修改后
import 'package:starfood_merchant/config/api_config.dart';
import 'package:starfood_merchant/services/api_service.dart';
```

## 修复步骤

### 1. 清理缓存
```bash
cd d:\work\starfood-merchant-flutter
flutter clean
```

### 2. 获取依赖
```bash
flutter pub get
```

### 3. 重新运行
```bash
flutter run
```

## 导入规则

### ✅ 推荐：使用 package 导入
```dart
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/config/api_config.dart';
```

### ⚠️ 避免：使用相对路径导入（在复杂项目中容易出错）
```dart
import '../services/api_service.dart';  // 不推荐
import '../../config/api_config.dart';   // 不推荐
```

## 如果还有其他文件报错

使用全局搜索替换：

1. 打开 VSCode/Android Studio
2. 全局搜索：`import '../config/api_config.dart';`
3. 替换为：`import 'package:starfood_merchant/config/api_config.dart';`
4. 全局搜索：`import '../services/api_service.dart';`
5. 替换为：`import 'package:starfood_merchant/services/api_service.dart';`

## 验证修复

运行以下命令验证没有编译错误：
```bash
flutter analyze
```

如果输出 `No issues found!`，说明修复成功。

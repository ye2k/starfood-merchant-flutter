# Dio Response 访问方式修复

## 🐛 问题描述

编译错误：
```
Error: The operator '[]' isn't defined for the class 'Response<dynamic>'.
```

## 📋 原因分析

`ApiService` 返回的是 Dio 库的 `Response<dynamic>` 对象，不能直接使用 `[]` 操作符访问。

**错误的写法**：
```dart
final response = await _apiService.get('/api/xxx');
if (response['code'] == 200) {  // ❌ 错误
  // ...
}
```

**正确的写法**：
```dart
final response = await _apiService.get('/api/xxx');
if (response.data['code'] == 200) {  // ✅ 正确
  // ...
}
```

---

## 🔧 修复内容

### 1. `application_pending_page.dart`

**位置**：第468行、第483行

**修复前**：
```dart
if (response['code'] == 200) {
  // ...
  Text(response['message'] ?? '撤回失败')
}
```

**修复后**：
```dart
if (response.data['code'] == 200) {
  // ...
  Text(response.data['message'] ?? '撤回失败')
}
```

---

### 2. `login_page.dart`

**位置**：第797行、第803行

**修复前**：
```dart
if (response['code'] != 200) {
  // ...
}
final data = response['data'];
```

**修复后**：
```dart
if (response.data['code'] != 200) {
  // ...
}
final data = response.data['data'];
```

---

### 3. `shop_info_form_page.dart`

**位置**：第2981行、第2988行、第2993行、第2997行

**修复前**：
```dart
if (response['code'] == 200) {
  _showSubmitSuccessDialog(
    message: response['message'] ?? '...',
  );
  Fluttertoast.showToast(
    msg: response['message'] ?? '...',
  );
} else {
  throw Exception(response['message'] ?? '提交失败');
}
```

**修复后**：
```dart
if (response.data['code'] == 200) {
  _showSubmitSuccessDialog(
    message: response.data['message'] ?? '...',
  );
  Fluttertoast.showToast(
    msg: response.data['message'] ?? '...',
  );
} else {
  throw Exception(response.data['message'] ?? '提交失败');
}
```

---

## ✅ 修复总结

### 修复的文件（3个）
1. ✅ `lib/pages/auth/application_pending_page.dart` - 2处
2. ✅ `lib/pages/auth/login_page.dart` - 2处
3. ✅ `lib/pages/auth/shop_info_form_page.dart` - 4处

### 总修复点数
- **8处** `response[...]` → `response.data[...]`

---

## 🎯 Dio Response 对象结构

```dart
Response<dynamic> {
  data: {              // ← 实际的响应数据在这里
    'code': 200,
    'message': '成功',
    'data': { ... }
  },
  statusCode: 200,     // HTTP状态码
  statusMessage: 'OK',
  headers: { ... },
  requestOptions: { ... },
}
```

---

## 📝 注意事项

### 访问响应数据的正确方式

```dart
// ✅ 正确
response.data['code']
response.data['message']
response.data['data']

// ❌ 错误
response['code']
response['message']
response['data']
```

### HTTP状态码 vs 业务状态码

```dart
// HTTP状态码（网络层）
response.statusCode  // 200, 404, 500等

// 业务状态码（业务层）
response.data['code']  // 后端自定义的业务状态码
```

---

## 🧪 测试验证

修复后运行：
```bash
cd d:\work\starfood-merchant-flutter
flutter clean
flutter pub get
flutter run
```

应该不再出现编译错误。

---

**修复时间**：2024-11-18 15:20  
**状态**：✅ 已修复  
**可立即编译**：是 🎉

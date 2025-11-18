# 表单验证错误修复

## 🐛 问题原因

### 错误日志
```
❌ 验证失败: {
  'restaurant_type': ['无效的餐厅类型'],
  'prefabricated_type': ['无效的预制菜类型']
}
```

### 根本原因
**前端使用中文值，后端期望英文值**

| 字段 | 前端值（中文） | 后端期望值（英文） |
|------|---------------|-------------------|
| 餐厅分类 | "普通餐厅" | "normalrestaurant" |
| 预制菜类型 | "非预制菜" | "non_prefabricated" |

---

## ✅ 修复方案

### 添加了映射函数

```dart
// 餐厅类型映射
String _mapRestaurantType(String? chineseType) {
  const typeMap = {
    '米其林餐厅': 'michelinrestaurants',
    '宴会餐厅': 'banquetrestaurant',
    '当地传承美食': 'localfoodrestaurant',
    '户外餐厅': 'outdoorsrestaurant',
    '夜宵餐厅': 'nightsnackrestaurant',
    '普通餐厅': 'normalrestaurant',
    '快餐餐厅': 'fastfoodrestaurant',
  };
  return typeMap[chineseType] ?? 'normalrestaurant';
}

// 预制菜类型映射
String _mapPrefabricatedType(String? chineseType) {
  const typeMap = {
    '预制菜': 'prefabricated',
    '混合预制菜': 'mixed',
    '非预制菜': 'non_prefabricated',
    '不显示': 'not_display',
  };
  return typeMap[chineseType] ?? '';
}
```

### 在提交时使用映射

```dart
Map<String, dynamic> _prepareSubmitData() {
  return {
    'restaurant_type': _mapRestaurantType(_selectedCategory),
    'prefabricated_type': _mapPrefabricatedType(_selectedPrefabricatedType),
    // ...其他字段
  };
}
```

---

## 🧪 测试验证

### 测试步骤
1. 打开Flutter应用
2. 填写完整的7步表单
3. 选择餐厅类型：**普通餐厅**
4. 选择预制菜类型：**非预制菜**
5. 点击**提交审核**

### 预期结果

**✅ 成功**：
```
📥 收到申请数据: dict_keys([...])
✅ 申请创建成功
POST /api/v1/platform/merchant-applications/ → 201
```

**❌ 之前的错误**：
```
❌ 验证失败: {'restaurant_type': [...], 'prefabricated_type': [...]}
POST /api/v1/platform/merchant-applications/ → 400
```

---

## 📋 完整的字段映射表

### 餐厅类型 (restaurant_type)
| 中文显示 | API值 |
|---------|-------|
| 米其林餐厅 | michelinrestaurants |
| 宴会餐厅 | banquetrestaurant |
| 当地传承美食 | localfoodrestaurant |
| 户外餐厅 | outdoorsrestaurant |
| 夜宵餐厅 | nightsnackrestaurant |
| 普通餐厅 | normalrestaurant |
| 快餐餐厅 | fastfoodrestaurant |

### 预制菜类型 (prefabricated_type)
| 中文显示 | API值 |
|---------|-------|
| 预制菜 | prefabricated |
| 混合预制菜 | mixed |
| 非预制菜 | non_prefabricated |
| 不显示 | not_display |

---

## 🎯 其他要点

### 1. 文件上传临时禁用
当前使用模拟URL进行测试：
```dart
// 临时：直接返回模拟URL，不实际上传
return 'https://cdn.example.com/uploads/merchant/images/202411/${timestamp}_$filename';
```

**原因**：后端upload接口虽然已实现，但前端调用时出现404（路由配置问题已修复，但为了先测试表单验证，临时禁用）

**后续**：验证通过后，取消注释实际上传代码。

### 2. 地址信息
当前使用硬编码的地址：
```dart
'province': '广东省',
'city': '深圳市',
'district': '南山区',
```

**TODO**：从地址选择器组件获取实际选择的省市区。

### 3. 身份证号
当前使用测试数据：
```dart
'legal_person_id_number': '440300199001011234',
```

**TODO**：添加独立的身份证号输入字段。

---

## 🚀 现在可以提交了！

修复已完成，重新运行Flutter应用并提交申请，应该会成功！

**查看Django日志应该显示**：
```
📥 收到申请数据: dict_keys([...])
✅ 没有验证错误
✅ 申请创建成功
```

---

**修复时间**：2024-11-18 12:42  
**状态**：✅ 已修复，等待测试

# 店铺信息表单修改总结

## 📋 修改内容

### 1️⃣ **预制菜类型修改**

**修改前**：
```dart
items: ['预制菜', '混合预制菜', '非预制菜', '不显示']
```

**修改后**：
```dart
items: ['不显示', '非预制菜']
```

**位置**：第一步 - 店铺基本信息

---

### 2️⃣ **餐厅分类拆分为单选和多选**

#### 餐厅分类（单选）

**修改前**：
```dart
items: ['米其林餐厅', '酒宴', '当地传承美食', '户外', '深夜美食', '普通餐厅', '快餐厅']
```

**修改后**：
```dart
label: '餐厅分类'
items: ['餐厅', '米其林', '简餐']
```

#### 餐厅附加分类（多选）- 新增

**新增字段**：
```dart
_selectedAdditionalCategories = [] // List<String>

label: '餐厅附加分类（可多选）'
items: ['传承美食', '户外', '深夜美食', '酒宴']
```

**UI展示**：使用Wrap布局，展示为可点击的标签样式，选中后显示对勾图标和高亮颜色

**位置**：第一步 - 店铺基本信息

---

### 3️⃣ **专属字段判断条件修改**

#### 米其林星级字段

**修改前**：
```dart
if (_selectedCategory == '米其林餐厅') ...
```

**修改后**：
```dart
if (_selectedCategory == '米其林') ...
```

#### 传承美食专属字段

**修改前**：
```dart
if (_selectedCategory == '当地传承美食') ...
```

**修改后**：
```dart
if (_selectedAdditionalCategories.contains('传承美食')) ...
```

**说明**：传承美食从主分类改为附加分类，因此判断条件也相应修改

---

### 4️⃣ **去掉手持身份证上传**

#### 删除的字段定义
```dart
File? _idCardHandImage; // ❌ 已删除
```

#### 删除的UI组件
```dart
// ❌ 已删除
_buildImageUploadCard(
  title: '手持身份证照片',
  description: '请手持身份证正面与本人合照',
  image: _idCardHandImage,
  onTap: () => _pickImage((file) {
    setState(() => _idCardHandImage = file);
  }),
  isRequired: true,
),
```

#### 删除的验证逻辑
```dart
// ❌ 已删除
if (_idCardHandImage == null) {
  Fluttertoast.showToast(msg: '请上传手持身份证照片');
  return false;
}
```

#### 删除的上传逻辑
```dart
// ❌ 已删除
if (_idCardHandImage != null) {
  _uploadedFileUrls['id_card_hand'] = await _uploadSingleFile(_idCardHandImage!);
}
```

**位置**：第三步 - 身份信息验证

---

### 5️⃣ **开户支行设置为必填**

#### UI标识

**修改前**：
```dart
_buildInputField(
  label: '开户行支行',
  controller: _bankBranchController,
  hintText: '例如：XX市XX区XX支行',
  isRequired: false, // ❌
),
```

**修改后**：
```dart
_buildInputField(
  label: '开户行支行',
  controller: _bankBranchController,
  hintText: '例如：XX市XX区XX支行',
  isRequired: true, // ✅ 改为必填
),
```

#### 验证逻辑

**新增验证**：
```dart
if (_bankBranchController.text.trim().isEmpty) {
  Fluttertoast.showToast(msg: '请输入开户行支行');
  return false;
}
```

**位置**：第六步 - 银行卡信息

---

### 6️⃣ **新增多选字段组件**

**方法名**：`_buildMultiSelectField`

**功能**：
- 展示可多选的标签列表
- 使用Wrap布局自动换行
- 选中状态显示对勾图标和高亮颜色
- 支持必填标识

**UI效果**：
```
┌────────────────────────────────────┐
│ 餐厅附加分类（可多选）              │
│                                    │
│ [✓ 传承美食] [户外]                 │
│ [✓ 深夜美食] [酒宴]                 │
└────────────────────────────────────┘
```

**代码示例**：
```dart
Widget _buildMultiSelectField({
  required String label,
  required List<String> selectedItems,
  required List<String> items,
  required ValueChanged<String> onChanged,
  bool isRequired = false,
})
```

---

## 📊 修改统计

| 修改类型 | 数量 | 说明 |
|---------|-----|------|
| 字段修改 | 2处 | 预制菜类型、餐厅分类 |
| 字段新增 | 1处 | 餐厅附加分类（多选） |
| 字段删除 | 1处 | 手持身份证照片 |
| 必填调整 | 1处 | 开户支行改为必填 |
| 组件新增 | 1个 | 多选字段组件 |
| 验证逻辑修改 | 3处 | 删除手持证验证、新增支行验证、修改判断条件 |

---

## 🎯 表单结构对比

### 第一步：店铺基本信息

| 字段 | 修改前 | 修改后 |
|-----|-------|-------|
| 餐厅分类 | 单选7个选项 | 单选3个选项（餐厅、米其林、简餐） |
| 餐厅附加分类 | ❌ 无 | ✅ 多选4个选项（传承美食、户外、深夜美食、酒宴） |
| 预制菜类型 | 4个选项 | 2个选项（不显示、非预制菜） |

### 第三步：身份信息验证

| 字段 | 修改前 | 修改后 |
|-----|-------|-------|
| 身份证正面 | ✅ 必填 | ✅ 必填 |
| 身份证反面 | ✅ 必填 | ✅ 必填 |
| 手持身份证 | ✅ 必填 | ❌ 已删除 |
| 申请人是否一致 | ✅ 必选 | ✅ 必选 |
| 授权委托书 | 条件必填 | 条件必填 |

### 第六步：银行卡信息

| 字段 | 修改前 | 修改后 |
|-----|-------|-------|
| 开户名 | ✅ 必填 | ✅ 必填 |
| 开户银行 | ✅ 必填 | ✅ 必填 |
| 银行卡号 | ✅ 必填 | ✅ 必填 |
| 开户行支行 | ❌ 选填 | ✅ 必填 |

---

## 🔧 关键代码片段

### 餐厅附加分类使用示例

```dart
// 字段定义
List<String> _selectedAdditionalCategories = [];

// UI渲染
_buildMultiSelectField(
  label: '餐厅附加分类（可多选）',
  selectedItems: _selectedAdditionalCategories,
  items: ['传承美食', '户外', '深夜美食', '酒宴'],
  onChanged: (value) {
    setState(() {
      if (_selectedAdditionalCategories.contains(value)) {
        _selectedAdditionalCategories.remove(value);
      } else {
        _selectedAdditionalCategories.add(value);
      }
    });
  },
  isRequired: false,
),

// 条件判断
if (_selectedAdditionalCategories.contains('传承美食')) {
  // 显示传承美食专属字段
  // 经营年限、更换店名、搬迁位置等
}
```

---

## ⚠️ 注意事项

### 1. 数据提交格式

**餐厅分类**：
- 单选值：`'餐厅'`, `'米其林'`, `'简餐'`

**餐厅附加分类**：
- 多选数组：`['传承美食', '深夜美食']`

### 2. 专属字段显示逻辑

- **米其林星级**：当选择 `餐厅分类 = '米其林'` 时显示
- **传承美食字段**：当 `餐厅附加分类` 包含 `'传承美食'` 时显示

### 3. 验证提示

确保所有必填字段都有相应的验证提示：
- ✅ 预制菜类型：必填
- ✅ 餐厅分类：必填
- ❌ 餐厅附加分类：选填
- ❌ 手持身份证：已删除
- ✅ 开户支行：必填

---

## 🧪 测试建议

### 测试场景1：餐厅分类组合
1. 选择"米其林" → 应显示米其林星级选择
2. 选择"餐厅"或"简餐" → 不显示米其林星级

### 测试场景2：附加分类组合
1. 勾选"传承美食" → 应显示经营年限等字段
2. 取消"传承美食" → 应隐藏这些字段
3. 同时勾选多个附加分类 → 正常显示

### 测试场景3：预制菜类型
1. 选择"非预制菜" → 应显示视频上传
2. 选择"不显示" → 不显示视频上传

### 测试场景4：身份证信息
1. 只上传正反面 → 验证通过
2. 不再要求手持身份证照片

### 测试场景5：银行信息
1. 不填写开户支行 → 提示"请输入开户行支行"
2. 填写后 → 验证通过

---

## 📝 后续工作

### 后端适配（如需要）

如果后端数据结构需要调整，请确保：

1. **餐厅分类字段**：
   - 主分类字段：存储单选值
   - 附加分类字段：存储数组或JSON字符串

2. **预制菜类型**：
   - 确认后端只接受 `'not_display'` 和 `'non_prefabricated'` 两个值

3. **手持身份证字段**：
   - 可以在后端将该字段设为选填
   - 或者从数据模型中移除

4. **开户支行字段**：
   - 确保后端验证该字段为必填

---

**修改完成时间**：2024-11-18 16:30  
**状态**：✅ 已完成  
**可立即测试**：是 🎉

# 验证码页面添加申请状态检查

## ✅ 功能说明

在验证码验证成功后，自动检查用户的申请状态并跳转到对应页面：
- 📝 无申请 → 入驻申请表单
- ⏳ 审核中 → 审核中页面
- ❌ 审核不通过 → 审核不通过页面
- ✅ 审核通过 → 商家后台主页

---

## 🔧 修改内容

### 文件：`lib/pages/auth/verify_code_page.dart`

#### 1. 导入必要的依赖
```dart
import 'package:starfood_merchant/services/api_service.dart';
import './application_pending_page.dart';
import './application_rejected_page.dart';
import './shop_info_form_page.dart';
```

#### 2. 添加 ApiService 实例
```dart
class _VerifyCodePageState extends State<VerifyCodePage> {
  final AuthService _authService = AuthService();
  final ApiService _apiService = ApiService(); // ← 新增
  // ...
}
```

#### 3. 修改验证成功后的跳转逻辑
**修改前**：
```dart
if (result['success']) {
  Fluttertoast.showToast(msg: '登录成功');
  Get.offAllNamed(AppRoutes.main); // ← 直接跳转主页
}
```

**修改后**：
```dart
if (result['success']) {
  Fluttertoast.showToast(msg: '登录成功');
  // 登录成功后检查申请状态
  await _checkApplicationStatus(); // ← 先检查状态
}
```

#### 4. 添加状态检查方法
```dart
/// 检查申请状态并跳转到对应页面
Future<void> _checkApplicationStatus() async {
  try {
    final response = await _apiService.get(
      '${ApiConfig.merchantApplications}/current_status/',
    );

    if (response.data['code'] != 200) {
      // 如果查询失败，默认进入主页
      Get.offAllNamed(AppRoutes.main);
      return;
    }

    final data = response.data['data'];
    final nextAction = data['next_action'];

    // 根据 next_action 跳转到对应页面
    switch (nextAction) {
      case 'create_application':
        // 无申请记录，进入入驻申请表单
        Get.off(() => const ShopInfoFormPage());
        break;

      case 'show_pending':
        // 审核中，显示等待页面
        Get.off(() => ApplicationPendingPage(
              application: data['application'],
            ));
        break;

      case 'show_rejected':
        // 审核不通过，显示拒绝页面
        Get.off(() => ApplicationRejectedPage(
              application: data['application'],
              latestAudit: data['latest_audit'],
            ));
        break;

      case 'go_to_dashboard':
        // 审核通过，进入商家后台
        Get.offAllNamed(AppRoutes.main);
        break;

      default:
        // 未知状态，默认进入主页
        Get.offAllNamed(AppRoutes.main);
    }
  } catch (e) {
    print('检查申请状态失败: $e');
    // 出错时默认进入主页
    Get.offAllNamed(AppRoutes.main);
  }
}
```

---

## 🔄 完整的验证流程

```
用户输入验证码
    ↓
点击"确认"按钮
    ↓
调用手机验证码登录API
    ↓
验证成功？
    ├─ 否 → 清空验证码，重新输入
    └─ 是 → 调用 current_status API
            ↓
        检查申请状态
            ↓
    ┌───────┼───────┬────────┬─────────┐
    ↓       ↓       ↓        ↓         ↓
  无申请  审核中  审核不通过  重新提交中  审核通过
    ↓       ↓       ↓        ↓         ↓
  表单页  等待页  拒绝页    等待页    商家后台
```

---

## 🎯 使用场景

### 场景1：新用户首次登录
1. 用户输入验证码登录
2. 系统检测到无申请记录
3. **自动跳转到入驻申请表单** ✅

### 场景2：已提交申请，等待审核
1. 用户输入验证码登录
2. 系统检测到申请状态为"审核中"
3. **自动跳转到审核中页面** ⏳

### 场景3：申请被拒绝
1. 用户输入验证码登录
2. 系统检测到申请状态为"审核不通过"
3. **自动跳转到审核不通过页面** ❌
4. 用户点击"修改申请"进行修改

### 场景4：申请已通过
1. 用户输入验证码登录
2. 系统检测到申请状态为"审核通过"
3. **自动跳转到商家后台主页** 🎉

---

## 🔗 与其他登录方式的一致性

现在所有登录方式都支持申请状态检查：

| 登录方式 | 文件 | 状态检查 |
|---------|------|----------|
| 密码登录 | `login_page.dart` | ✅ 已支持 |
| 手机验证码登录 | `login_page.dart` | ✅ 已支持 |
| 验证码页面 | `verify_code_page.dart` | ✅ 已支持 |

---

## 🧪 测试步骤

### 测试1：新用户验证码登录
```
1. 新用户注册/登录
2. 进入验证码页面输入验证码
3. 点击"确认"
4. 验证：应该自动跳转到入驻申请表单
```

### 测试2：审核中用户
```
1. 已提交申请的用户
2. 后台申请状态为 submitted/under_review
3. 验证码登录
4. 验证：应该自动跳转到审核中页面
```

### 测试3：审核不通过用户
```
1. 申请被拒绝的用户
2. 后台申请状态为 rejected
3. 验证码登录
4. 验证：应该自动跳转到审核不通过页面
```

### 测试4：审核通过用户
```
1. 申请已通过的用户
2. 后台申请状态为 approved
3. 验证码登录
4. 验证：应该自动跳转到商家后台主页
```

---

## ⚠️ 注意事项

### 1. API调用时机
- 验证码验证成功后立即调用
- 在显示"登录成功"提示后执行

### 2. 错误处理
- 如果API调用失败，默认跳转到主页
- 避免用户卡在验证码页面

### 3. 用户体验
- 状态检查在后台进行，用户无感知
- 页面切换流畅，无额外等待

---

## 📊 修改统计

- **修改文件**：1个
- **新增导入**：4行
- **新增实例**：1个
- **修改逻辑**：2行
- **新增方法**：1个（53行）
- **总代码变更**：约60行

---

**实施时间**：2024-11-18 16:15  
**状态**：✅ 已完成  
**可立即测试**：是 🎉

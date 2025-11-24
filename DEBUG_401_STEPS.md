# 401错误调试步骤

## 📱 当前问题
创建分类时报401错误：
```
HTTP POST /api/v1/merchant/menu-categories/ 401
```

---

## 🔍 现在请按以下步骤操作

### 步骤1：重新运行应用
```bash
# 停止当前应用（Ctrl+C）
# 重新启动
flutter run
```

### 步骤2：查看控制台日志

当你进入分类管理页面时，会看到：

```
==================================================
📱 当前登录信息：
Token: xxxxx
商户ID: xxxxx
手机号: xxxxx
==================================================
```

**请复制这部分信息并告诉我：**
- Token是否显示了具体内容，还是显示"未登录"？

### 步骤3：尝试创建分类

点击"+"按钮创建一个新分类，然后查看控制台输出：

```
📤 [创建分类] 准备发送请求...
📤 [创建分类] 分类名称: 测试分类
🔐 [API请求] POST /merchant/menu-categories/
🔑 [Token] 已找到Token: eyJ... 或 ❌ Token为空
```

**请复制完整的日志并告诉我看到了什么**

---

## 🎯 根据日志判断问题

### 情况A：Token为空
```
❌ [Token] Token为空
⚠️ [警告] 未找到Token，请求可能失败
```

**解决方法**：
1. 退出应用
2. 进入登录页面
3. 重新登录
4. 登录成功后再试

### 情况B：Token存在但401
```
🔑 [Token] 已找到Token: eyJ...
✅ [请求头] Authorization已添加
❌ [API错误] 401
```

**可能原因**：
1. Token已过期
2. 后端认证配置问题
3. Token格式错误

**解决方法**：
1. 先尝试重新登录
2. 如果还不行，需要检查后端

---

## 🔧 临时测试方法

### 测试1：使用curl验证Token

在你的电脑上打开命令行，运行：

```bash
# 1. 先从Flutter日志中复制Token
# 2. 替换下面的YOUR_TOKEN

curl -X POST "http://192.168.1.12:8002/api/v1/merchant/menu-categories/" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json" \
  -d '{"name":"测试分类","description":"","icon":"restaurant"}'
```

**如果返回200**：说明Token有效，问题在Flutter端
**如果返回401**：说明Token本身有问题

### 测试2：检查SharedPreferences

在分类管理页面的`initState`中临时添加：

```dart
@override
void initState() {
  super.initState();
  _debugPrintToken();  // 添加这行
  _checkLoginAndLoad();
}

Future<void> _debugPrintToken() async {
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('merchant_token');
  print('=' * 80);
  print('SharedPreferences中的Token:');
  print(token ?? '❌ 为空');
  print('=' * 80);
}
```

---

## 💡 最可能的原因

### 原因1：没有登录
**症状**：第一次进入页面就401
**解决**：先完成登录流程

### 原因2：Token过期
**症状**：之前能用，现在突然401
**解决**：重新登录

### 原因3：Token保存失败
**症状**：登录成功但立即401
**解决**：检查登录流程中的Token保存逻辑

---

## 🚨 紧急测试方法（仅用于调试）

如果你想快速测试接口是否正常，可以临时硬编码一个Token：

### 步骤1：从后端获取一个测试Token

在Django shell中运行：
```python
python manage.py shell

# 在shell中
from rest_framework_simplejwt.tokens import AccessToken
from django.contrib.auth import get_user_model

User = get_user_model()
user = User.objects.filter(phone='13800138000').first()  # 替换为实际手机号
if user:
    token = AccessToken.for_user(user)
    print(f"测试Token: {token}")
```

### 步骤2：临时修改ApiService

```dart
// lib/services/api_service.dart

onRequest: (options, handler) async {
  // 临时测试用，替换为上面获取的Token
  final testToken = 'eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...';
  options.headers['Authorization'] = 'Bearer $testToken';
  
  print('🧪 [测试模式] 使用硬编码Token');
  return handler.next(options);
},
```

**如果这样能成功**：说明问题出在Token的获取/保存上
**如果还是401**：说明后端有问题

---

## 📋 请提供以下信息

为了帮你更快地解决问题，请提供：

### 1. Flutter控制台完整日志
包括：
- Token信息
- API请求日志
- 错误信息

### 2. 是否能看到分类列表？
- 能：说明GET请求有Token
- 不能：说明一开始就没有Token

### 3. 登录后立即测试还是过一段时间？
- 立即：Token保存可能有问题
- 过一段时间：Token可能过期

### 4. 后端日志（可选）
如果能访问后端，提供Django控制台的输出

---

## ✅ 下一步

1. **重新运行应用**
2. **查看控制台日志**
3. **复制完整日志发给我**
4. **我会根据日志快速定位问题**

特别注意日志中的这几行：
```
🔐 [API请求] POST /merchant/menu-categories/
🔑 [Token] 已找到Token: xxx 或 ❌ Token为空
✅ [请求头] Authorization已添加
```

把这些信息告诉我，我能立即帮你解决！🎯

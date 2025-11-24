# 401 未授权错误排查指南

## 🔍 问题现象

```
WARNING Unauthorized: /api/v1/merchant/menu-categories/
HTTP GET /api/v1/merchant/menu-categories/ 401 [0.14, 192.168.1.5:40840]
```

---

## ✅ 已完成的修复

### 1. **增强API调试日志**
- 修改了 `lib/services/api_service.dart`
- 现在会在控制台输出详细的Token信息
- 可以看到Token是否正确获取和发送

### 2. **添加登录状态检查**
- 创建了 `lib/utils/auth_helper.dart`
- 在分类管理页面添加了登录检查
- 会在控制台显示当前登录信息

---

## 🔧 排查步骤

### 步骤1：查看控制台日志

重新运行应用，进入分类管理页面，查看控制台输出：

```
==================================================
📱 当前登录信息：
Token: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
商户ID: 123456
手机号: 13800138000
==================================================

🔐 [API请求] GET /merchant/menu-categories/
🔑 [Token] 已找到Token: eyJhbGciOiJIUzI1NiIsInR5...
✅ [请求头] Authorization已添加
```

### 步骤2：根据日志判断问题

#### 情况A：Token为空
```
❌ [Token] Token为空
⚠️ [警告] 未找到Token，请求可能失败
```

**解决方案**：需要先登录
1. 退出分类管理页面
2. 进入登录页面
3. 使用手机号+验证码登录
4. 登录成功后再次进入分类管理

#### 情况B：Token存在但401
```
🔑 [Token] 已找到Token: eyJhbGciOiJIUzI1NiIsInR5...
✅ [请求头] Authorization已添加
❌ [API错误] 401
🚫 [401未授权] Token可能已过期或无效
```

**解决方案**：Token已过期，需要重新登录
1. 退出当前账户
2. 重新登录
3. 获取新的Token

#### 情况C：Token格式错误
如果后端返回Token格式错误的提示。

**解决方案**：检查后端Token生成逻辑

---

## 🎯 快速解决方案

### 方案1：使用测试Token（临时）

如果需要快速测试接口，可以临时硬编码一个有效Token：

```dart
// lib/services/api_service.dart（仅用于测试）

// 在拦截器中临时添加
onRequest: (options, handler) async {
  // 临时测试Token
  final testToken = 'your_test_token_here'; // 从后端获取一个有效Token
  options.headers['Authorization'] = 'Bearer $testToken';
  
  print('🧪 [测试模式] 使用临时Token');
  return handler.next(options);
},
```

### 方案2：检查登录流程

确保登录流程正确保存Token：

```dart
// lib/services/auth_service.dart

// 检查 _saveUserData 方法
Future<void> _saveUserData(Map<String, dynamic> data) async {
  print('💾 保存用户数据: $data');
  
  final token = data['access'] ?? data['token'];
  
  if (token != null) {
    print('💾 保存Token: $token');
    await saveToken(token);
  } else {
    print('⚠️ 警告: Token为空，后端返回数据: $data');
  }
}
```

---

## 📋 后端检查清单

### 1. 检查后端登录接口返回

登录成功后应该返回：

```json
{
  "code": 200,
  "message": "登录成功",
  "data": {
    "access": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
    "refresh": "eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...",
    "user": {
      "public_id": "123456",
      "phone": "13800138000",
      ...
    }
  }
}
```

**关键字段**：
- `data.access` - 访问Token（必须）
- `data.user.public_id` - 用户ID

### 2. 检查Token有效期

```python
# settings.py

SIMPLE_JWT = {
    'ACCESS_TOKEN_LIFETIME': timedelta(minutes=120),  # 确保足够长
    'REFRESH_TOKEN_LIFETIME': timedelta(days=1),
}
```

### 3. 检查权限装饰器

```python
# merchant/views.py

@api_view(['GET', 'POST', 'PUT', 'DELETE'])
@permission_classes([IsAuthenticated])  # ✅ 确保有这个装饰器
def menu_categories(request):
    ...
```

---

## 🧪 测试Token有效性

### 使用curl测试

```bash
# 替换YOUR_TOKEN为实际的Token
curl -X GET "http://192.168.1.12:8002/api/v1/merchant/menu-categories/" \
  -H "Authorization: Bearer YOUR_TOKEN" \
  -H "Content-Type: application/json"
```

**预期结果**：
- 状态码 200：Token有效
- 状态码 401：Token无效或已过期
- 状态码 403：Token有效但权限不足

---

## 💡 调试技巧

### 1. 在Flutter中打印完整Token

```dart
// 在分类管理页面的initState中添加
@override
void initState() {
  super.initState();
  _printFullToken();  // 调试用
  _checkLoginAndLoad();
}

Future<void> _printFullToken() async {
  final prefs = await SharedPreferences.getInstance();
  final token = prefs.getString('merchant_token');
  print('=' * 80);
  print('完整Token: $token');
  print('=' * 80);
}
```

### 2. 在后端打印收到的Token

```python
# merchant/views.py

@api_view(['GET', 'POST', 'PUT', 'DELETE'])
@permission_classes([IsAuthenticated])
def menu_categories(request):
    # 打印请求头
    auth_header = request.META.get('HTTP_AUTHORIZATION', '')
    print(f"🔑 收到的Authorization: {auth_header}")
    print(f"👤 认证用户: {request.user}")
    print(f"✅ 是否已认证: {request.user.is_authenticated}")
    
    ...
```

---

## 📱 完整测试流程

### 1. 清除旧数据（可选）
```dart
// 在登录页面添加清除按钮
ElevatedButton(
  onPressed: () async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.clear();
    Fluttertoast.showToast(msg: '已清除所有数据');
  },
  child: Text('清除缓存'),
);
```

### 2. 重新登录
1. 输入手机号
2. 获取验证码
3. 登录

### 3. 查看登录成功日志
```
💾 保存用户数据: {access: eyJ..., user: {...}}
💾 保存Token: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
✅ 登录成功
```

### 4. 进入分类管理
```
📱 当前登录信息：
Token: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...
商户ID: 123456
手机号: 13800138000

🔐 [API请求] GET /merchant/menu-categories/
🔑 [Token] 已找到Token: eyJhbGciOiJIUzI1NiIsInR5...
✅ [请求头] Authorization已添加
✅ [响应成功] 200 /merchant/menu-categories/
```

---

## ⚠️ 常见错误原因

### 1. **未登录**
- 症状：Token为空
- 解决：先登录

### 2. **Token已过期**
- 症状：有Token但返回401
- 解决：重新登录

### 3. **Token格式错误**
- 症状：后端无法解析Token
- 解决：检查后端JWT配置

### 4. **权限不足**
- 症状：Token有效但返回403
- 解决：检查用户权限和角色

### 5. **跨域问题**
- 症状：OPTIONS请求失败
- 解决：后端配置CORS

---

## 📞 需要帮助？

如果以上方法都无法解决问题，请提供以下信息：

1. **Flutter控制台完整日志**
   - 包括Token信息
   - API请求日志
   - 错误信息

2. **后端日志**
   - Django控制台输出
   - 收到的Authorization头

3. **登录响应数据**
   - 登录接口返回的完整JSON

4. **测试curl结果**
   - 使用Token直接测试接口

---

## 🎉 成功标志

当一切正常时，你会看到：

```
✅ 已登录，Token: eyJhbGciOiJIUzI1NiIsInR5...
🔐 [API请求] GET /merchant/menu-categories/
🔑 [Token] 已找到Token: eyJhbGciOiJIUzI1NiIsInR5...
✅ [请求头] Authorization已添加
✅ [响应成功] 200 /merchant/menu-categories/
```

后端日志：
```
🔑 收到的Authorization: Bearer eyJhbGciOiJIUzI1NiIsInR5...
👤 认证用户: User(phone=13800138000)
✅ 是否已认证: True
[24/Nov/2025 10:53:03] "GET /api/v1/merchant/menu-categories/ HTTP/1.1" 200 ...
```

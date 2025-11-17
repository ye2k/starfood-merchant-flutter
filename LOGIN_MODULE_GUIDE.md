# 登录模块使用指南

## 📱 功能概览

商家端登录模块支持以下功能：

### ✅ 已实现功能

1. **手机验证码登录**
   - 手机号格式验证
   - 验证码倒计时（60秒）
   - 自动记住上次登录的手机号

2. **密码登录**
   - 用户名/手机号登录
   - 密码可见性切换
   - 记住登录状态

3. **商户注册**
   - 手机号 + 验证码
   - 餐厅名称必填
   - 联系人选填
   - 密码强度验证（至少6位）
   - 用户协议确认

4. **忘记密码**
   - 手机号验证
   - 验证码验证
   - 重置密码

5. **自动登录**
   - Token持久化存储
   - 启动页自动检测登录状态
   - 安全的Token管理（FlutterSecureStorage）

## 📂 文件结构

```
lib/
├── config/
│   └── api_config.dart           # API配置（含新增的认证接口）
├── services/
│   ├── api_service.dart          # 网络请求服务
│   └── auth_service.dart         # 认证服务（含所有登录相关方法）
├── pages/
│   └── auth/
│       ├── splash_page.dart      # 启动页（检测登录状态）
│       ├── login_page.dart       # 登录页（Tab切换双登录方式）
│       ├── register_page.dart    # 注册页
│       └── forgot_password_page.dart  # 忘记密码页
└── routes/
    └── app_routes.dart           # 路由配置
```

## 🎨 页面预览

### 1. 登录页面 (LoginPage)
- **验证码登录Tab**：手机号 + 验证码
- **密码登录Tab**：用户名/手机号 + 密码
- 底部提供"立即注册"入口

### 2. 注册页面 (RegisterPage)
- 手机号 + 验证码
- 餐厅名称（必填）
- 联系人（选填）
- 密码 + 确认密码
- 用户协议勾选

### 3. 忘记密码页面 (ForgotPasswordPage)
- 手机号 + 验证码
- 新密码 + 确认密码

### 4. 启动页 (SplashPage)
- 显示Logo和品牌信息
- 自动检测登录状态
- 2秒后跳转到主页或登录页

## 🔧 后端API接口要求

### 1. 密码登录
```http
POST /platform_admin/merchant/login/
Content-Type: application/json

{
  "username": "用户名或手机号",
  "password": "密码"
}

响应:
{
  "code": 200,
  "message": "登录成功",
  "data": {
    "token": "jwt_token_here",
    "merchant_id": 1,
    "username": "merchant_name",
    "phone": "13800138000",
    "restaurant_name": "餐厅名称"
  }
}
```

### 2. 手机验证码登录
```http
POST /platform_admin/merchant/phone-login/
Content-Type: application/json

{
  "phone": "13800138000",
  "code": "123456"
}

响应:
{
  "code": 200,
  "message": "登录成功",
  "data": {
    "token": "jwt_token_here",
    "merchant_id": 1,
    "username": "merchant_name",
    "phone": "13800138000",
    "restaurant_name": "餐厅名称"
  }
}
```

### 3. 发送短信验证码
```http
POST /platform_admin/merchant/send-sms/
Content-Type: application/json

{
  "phone": "13800138000",
  "type": "login"  // 类型: login | register | reset_password
}

响应:
{
  "code": 200,
  "message": "验证码已发送"
}
```

### 4. 商户注册
```http
POST /platform_admin/merchant/register/
Content-Type: application/json

{
  "phone": "13800138000",
  "code": "123456",
  "password": "password123",
  "restaurant_name": "美食餐厅",
  "contact_person": "张三"  // 可选
}

响应:
{
  "code": 200,
  "message": "注册成功，请登录"
}
```

### 5. 重置密码
```http
POST /platform_admin/merchant/reset-password/
Content-Type: application/json

{
  "phone": "13800138000",
  "code": "123456",
  "new_password": "new_password123"
}

响应:
{
  "code": 200,
  "message": "密码重置成功"
}
```

### 6. 获取商户信息（需要Token）
```http
GET /platform_admin/merchant/info/
Authorization: Bearer {token}

响应:
{
  "code": 200,
  "data": {
    "merchant_id": 1,
    "username": "merchant_name",
    "phone": "13800138000",
    "restaurant_name": "餐厅名称",
    "contact_person": "张三",
    "status": "active"
  }
}
```

## 🔐 安全特性

1. **Token管理**
   - 使用FlutterSecureStorage安全存储Token
   - 同时在SharedPreferences中存储副本（方便访问）
   - 自动在请求头添加Authorization

2. **密码安全**
   - 前端验证密码长度（至少6位）
   - 密码可见性切换
   - 密码二次确认

3. **手机号验证**
   - 正则表达式验证手机号格式
   - 仅支持中国大陆手机号（1开头，11位数字）

4. **验证码防刷**
   - 60秒倒计时
   - 倒计时期间禁用"获取验证码"按钮

## 📝 使用说明

### 运行项目
```bash
cd starfood_merchant_flutter
flutter pub get
flutter run
```

### 配置后端地址
编辑 `lib/config/api_config.dart`:
```dart
static const String baseUrl = 'http://你的后端地址:端口';
```

### 测试流程

1. **启动应用** → 看到Splash页面
2. **自动跳转登录页** → 选择登录方式
3. **验证码登录**：
   - 输入手机号 → 点击"获取" → 输入验证码 → 登录
4. **密码登录**：
   - 输入用户名/手机号 → 输入密码 → 登录
5. **注册新账号**：
   - 点击"立即注册" → 填写信息 → 注册
6. **忘记密码**：
   - 点击"忘记密码" → 验证手机号 → 重置密码

## 🔄 页面流转

```
SplashPage
    ├─ 已登录 → MainPage
    └─ 未登录 → LoginPage
                    ├─ 验证码登录 → MainPage
                    ├─ 密码登录 → MainPage
                    ├─ 点击注册 → RegisterPage → 登录成功 → LoginPage
                    └─ 忘记密码 → ForgotPasswordPage → 重置成功 → LoginPage
```

## ⚙️ 配置参数

在 `lib/config/api_config.dart` 中可配置：

```dart
// 验证码长度
static const int smsCodeLength = 6;

// 验证码过期时间（秒）
static const int smsCodeExpireSeconds = 60;

// 超时时间
static const int connectTimeout = 15000;
static const int receiveTimeout = 15000;
```

## 🐛 常见问题

### 1. 验证码收不到
- 检查后端短信服务是否配置正确
- 确认手机号格式正确
- 查看后端日志

### 2. 登录后立即跳转回登录页
- 检查Token是否正确保存
- 确认后端返回的Token格式
- 查看SplashPage的登录状态检测逻辑

### 3. 网络请求失败
- 检查baseUrl配置是否正确
- 确认后端服务已启动
- 检查网络权限配置（Android需要在AndroidManifest.xml中添加）

### 4. 密码强度提示
- 当前最小长度为6位
- 可在注册和重置密码时添加更多规则

## 🎯 下一步开发建议

1. **添加第三方登录**
   - 微信登录
   - 支付宝登录

2. **增强安全性**
   - 添加图形验证码
   - 密码加密传输
   - 登录失败次数限制

3. **优化用户体验**
   - 添加生物识别（指纹/面部识别）
   - 自动填充验证码（Android SMS Retriever API）
   - 记住账号功能

4. **完善错误处理**
   - 网络异常提示优化
   - 统一错误码处理
   - 友好的错误提示

## 📞 技术支持

如有问题，请联系开发团队。

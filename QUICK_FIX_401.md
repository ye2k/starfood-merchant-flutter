# 401错误快速修复指南

## 🚨 问题
```
HTTP GET /api/v1/merchant/menu-categories/ 401
```

## ✅ 已完成的修复

### 1. 增强了调试功能
- **文件**: `lib/services/api_service.dart`
- **改动**: 添加了详细的Token日志输出

### 2. 添加了登录检查
- **文件**: `lib/pages/dish/category_management_page.dart`
- **改动**: 在页面初始化时检查登录状态

### 3. 创建了辅助工具
- **文件**: `lib/utils/auth_helper.dart`
- **功能**: 提供登录状态检查和Token管理

---

## 🔧 立即解决方案

### 方案1：检查是否已登录

**重新运行应用**，然后查看控制台输出：

```
==================================================
📱 当前登录信息：
Token: eyJhbGciOiJIUzI1NiIsInR5cCI6IkpXVCJ9...  ← 有Token表示已登录
商户ID: 123456
手机号: 13800138000
==================================================
```

**如果显示**：
```
Token: 未登录  ← 需要登录
```

### 方案2：执行登录

1. **打开应用**
2. **进入登录页面**
3. **输入手机号**：例如 `13800138000`
4. **获取验证码**
5. **输入验证码登录**
6. **等待登录成功提示**
7. **再次进入分类管理页面**

---

## 📊 验证是否修复成功

### 成功的日志输出：

```
✅ 已登录，Token: eyJhbGciOiJIUzI1NiIsInR5...
🔐 [API请求] GET /merchant/menu-categories/
🔑 [Token] 已找到Token: eyJhbGciOiJIUzI1NiIsInR5...
✅ [请求头] Authorization已添加
✅ [响应成功] 200 /merchant/menu-categories/
```

### 后端成功日志：

```
[24/Nov/2025 10:53:03] "GET /api/v1/merchant/menu-categories/ HTTP/1.1" 200
```

---

## 🐛 如果仍然401

### 1. Token已过期
**解决方法**：
- 退出登录
- 重新登录获取新Token

### 2. 后端未启动
**检查后端**：
```bash
cd d:/work/project/starfoodbackend
python manage.py runserver 192.168.1.12:8002
```

### 3. Token未正确保存
**清除缓存重新登录**：
```dart
// 在登录页添加清除按钮（临时调试用）
final prefs = await SharedPreferences.getInstance();
await prefs.clear();
```

---

## 📞 下一步

1. **重新运行应用**
2. **查看控制台日志**
3. **根据日志输出确认问题**
4. **如需详细排查，查看** `401_ERROR_TROUBLESHOOTING.md`

---

## ⚡ 最快解决方案

**如果不想看日志，直接这样做**：

1. ✅ 确保后端运行中
2. ✅ 打开应用
3. ✅ 重新登录一次
4. ✅ 进入分类管理页面
5. ✅ 应该可以看到分类列表了

**就这么简单！** 🎉

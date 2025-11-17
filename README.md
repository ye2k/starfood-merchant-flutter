# StarFood商家端

StarFood平台的商家端管理应用，帮助商家轻松管理餐厅业务。

## 功能模块

### 📱 已实现
- ✅ 商户登录与认证
- ✅ 主页概览（营业状态、今日数据）
- ✅ 底部导航结构
- ✅ 网络请求封装
- ✅ 本地存储管理

### 🚧 待开发
- 🔲 订单管理（列表、详情、处理）
- 🔲 店铺信息管理
- 🔲 菜单商品管理
- 🔲 数据统计与报表
- 🔲 营销活动管理
- 🔲 评价管理与回复
- 🔲 消息通知中心
- 🔲 账号安全设置

## 项目结构

```
lib/
├── config/              # 配置文件
│   └── api_config.dart  # API配置
├── controllers/         # 控制器（状态管理）
├── models/             # 数据模型
├── pages/              # 页面
│   ├── auth/           # 认证相关（登录、启动页）
│   ├── home/           # 首页
│   ├── order/          # 订单管理
│   ├── shop/           # 店铺管理
│   ├── data/           # 数据统计
│   └── settings/       # 设置
├── routes/             # 路由配置
│   └── app_routes.dart
├── services/           # 服务层
│   ├── api_service.dart    # 网络请求
│   └── auth_service.dart   # 认证服务
├── utils/              # 工具类
├── widgets/            # 通用组件
└── main.dart           # 应用入口
```

## 技术栈

- **Flutter SDK**: 2.17.0+
- **状态管理**: GetX
- **网络请求**: Dio
- **本地存储**: SharedPreferences + FlutterSecureStorage
- **UI适配**: flutter_screenutil
- **图表**: fl_chart

## 开始使用

### 前置要求
- Flutter SDK 2.17.0 或更高版本
- Dart 2.17.0 或更高版本

### 安装依赖
```bash
flutter pub get
```

### 运行项目
```bash
flutter run
```

### 打包发布
```bash
# Android
flutter build apk --release

# iOS
flutter build ios --release
```

## API配置

在 `lib/config/api_config.dart` 中配置后端API地址：

```dart
static const String baseUrl = 'http://你的后端地址:端口';
```

## 后端API接口

商家端需要以下后端接口支持：

- POST `/platform_admin/merchant/login/` - 商户登录
- GET `/platform_admin/merchant/info/` - 获取商户信息
- GET `/platform_admin/orders/` - 订单列表
- GET `/platform_admin/shop/` - 店铺信息
- GET `/platform_admin/statistics/` - 数据统计

## 开发规范

- 遵循Flutter官方代码规范
- 使用GetX进行状态管理和路由
- 所有API请求通过ApiService统一处理
- 敏感数据使用FlutterSecureStorage存储
- 页面间导航使用命名路由

## 许可证

Copyright © 2025 StarFood

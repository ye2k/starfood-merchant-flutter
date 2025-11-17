# StarFood商家端项目结构说明

## 📁 目录结构详解

### lib/config/ - 配置文件
存放应用的配置信息，如API地址、常量等。

**文件**:
- `api_config.dart` - API配置（后端地址、端点、超时时间等）

### lib/services/ - 服务层
封装业务逻辑和数据请求。

**文件**:
- `api_service.dart` - 网络请求统一封装（GET、POST、PUT、DELETE）
- `auth_service.dart` - 认证服务（登录、登出、Token管理）

**待添加**:
- `order_service.dart` - 订单相关服务
- `shop_service.dart` - 店铺相关服务
- `statistics_service.dart` - 数据统计服务

### lib/models/ - 数据模型
定义数据结构和JSON序列化。

**待添加**:
- `merchant_model.dart` - 商户信息模型
- `order_model.dart` - 订单模型
- `shop_model.dart` - 店铺信息模型
- `statistics_model.dart` - 统计数据模型

### lib/controllers/ - 控制器
使用GetX管理页面状态和业务逻辑。

**待添加**:
- `auth_controller.dart` - 认证控制器
- `order_controller.dart` - 订单控制器
- `shop_controller.dart` - 店铺控制器
- `data_controller.dart` - 数据控制器

### lib/pages/ - 页面
应用的所有页面。

#### pages/auth/ - 认证相关
- `splash_page.dart` ✅ - 启动页
- `login_page.dart` ✅ - 登录页

#### pages/home/ - 首页
- `main_page.dart` ✅ - 主页面（底部导航）
- `home_tab_page.dart` ✅ - 首页Tab

#### pages/order/ - 订单管理
- `order_list_page.dart` 🚧 - 订单列表
- `order_detail_page.dart` 🔲 - 订单详情
- `order_process_page.dart` 🔲 - 订单处理

#### pages/shop/ - 店铺管理
- `shop_info_page.dart` 🚧 - 店铺信息
- `menu_manage_page.dart` 🔲 - 菜单管理
- `business_hours_page.dart` 🔲 - 营业时间设置

#### pages/data/ - 数据统计
- `data_page.dart` 🚧 - 数据中心
- `revenue_report_page.dart` 🔲 - 营收报表
- `visitor_statistics_page.dart` 🔲 - 访客统计

#### pages/settings/ - 设置
- `settings_page.dart` ✅ - 设置页面
- `account_security_page.dart` 🔲 - 账号安全
- `notification_settings_page.dart` 🔲 - 消息通知设置

### lib/routes/ - 路由
- `app_routes.dart` ✅ - 应用路由配置

### lib/widgets/ - 通用组件
可复用的UI组件。

**建议添加**:
- `custom_appbar.dart` - 自定义顶部导航栏
- `loading_widget.dart` - 加载组件
- `empty_widget.dart` - 空状态组件
- `order_card.dart` - 订单卡片组件
- `data_card.dart` - 数据卡片组件

### lib/utils/ - 工具类
通用工具方法。

**建议添加**:
- `date_utils.dart` - 日期工具
- `format_utils.dart` - 格式化工具
- `validator_utils.dart` - 验证工具
- `constants.dart` - 常量定义

### assets/ - 资源文件
- `assets/images/` - 图片资源
- `assets/icons/` - 图标资源

## 🔧 技术选型说明

### GetX 状态管理
- **优势**: 轻量、高性能、简单易用
- **用法**: 
  - 路由管理: `Get.to()`, `Get.offAll()`
  - 状态管理: `GetxController`
  - 依赖注入: `Get.put()`, `Get.find()`

### Dio 网络请求
- **特性**: 支持拦截器、请求取消、文件上传下载
- **封装**: 统一的错误处理、Token自动添加

### flutter_screenutil 屏幕适配
- **用法**: `100.w` (宽度), `50.h` (高度), `14.sp` (字体)
- **设计尺寸**: 375 x 812 (iPhone X)

## 📝 开发规范

### 命名规范
- 文件名: 小写下划线 `order_list_page.dart`
- 类名: 大驼峰 `OrderListPage`
- 变量/方法: 小驼峰 `userName`, `getUserInfo()`
- 常量: 大写下划线 `API_BASE_URL`

### 代码组织
1. import顺序: Flutter SDK → 第三方包 → 项目文件
2. 类成员顺序: 静态变量 → 实例变量 → 构造函数 → 生命周期 → 方法
3. 私有成员使用下划线前缀: `_privateMethod()`

### API调用流程
```
Page/Widget → Controller → Service → API
```

## 🚀 下一步开发建议

### 优先级 P0（核心功能）
1. 完善订单管理模块
2. 实现店铺信息编辑
3. 添加数据统计图表
4. 实现消息通知

### 优先级 P1（重要功能）
1. 菜单商品管理
2. 评价管理与回复
3. 营销活动管理
4. 账号安全设置

### 优先级 P2（增强功能）
1. 数据导出功能
2. 离线数据缓存
3. 推送通知
4. 多语言支持

## 📱 与后端对接说明

### 需要的API接口

#### 认证相关
- `POST /platform_admin/merchant/login/` - 商户登录
- `POST /platform_admin/merchant/logout/` - 商户登出
- `GET /platform_admin/merchant/info/` - 获取商户信息

#### 订单相关
- `GET /platform_admin/orders/` - 订单列表
- `GET /platform_admin/orders/{id}/` - 订单详情
- `PUT /platform_admin/orders/{id}/status/` - 更新订单状态

#### 店铺相关
- `GET /platform_admin/shop/` - 获取店铺信息
- `PUT /platform_admin/shop/` - 更新店铺信息
- `GET /platform_admin/shop/menu/` - 获取菜单
- `PUT /platform_admin/shop/menu/` - 更新菜单

#### 数据相关
- `GET /platform_admin/statistics/overview/` - 数据概览
- `GET /platform_admin/statistics/revenue/` - 营收统计
- `GET /platform_admin/statistics/visitor/` - 访客统计

### 请求格式
```json
{
  "code": 200,
  "message": "success",
  "data": {}
}
```

### 错误处理
- 401: Token过期，跳转登录页
- 403: 无权限
- 500: 服务器错误

## 📞 联系方式

遇到问题请联系开发团队。

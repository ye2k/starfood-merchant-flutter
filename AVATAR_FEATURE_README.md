# 店铺头像功能修改说明

## 功能概述

已成功实现店铺头像的查看和修改功能：

### 1. 点击头像图片 - 预览大图
- 用户点击头像图片本身时，会弹出全屏图片预览对话框
- 支持缩放和拖动查看
- 带有关闭按钮

### 2. 点击行其他区域 - 跳转到修改页面
- 用户点击"店铺头像"行的其他区域（标题、箭头等）时，会跳转到头像编辑页面
- 在新页面中显示当前头像
- 页面中有"从相册选择"按钮进行修改

### 3. 头像上传
- 在头像编辑页面点击"从相册选择"按钮选择图片
- 自动上传到服务器
- 上传成功后自动返回并刷新页面显示新头像
- 有加载状态、成功/失败提示

## 技术实现

### 新增文件
- `lib/pages/settings/avatar_edit_page.dart` - 头像编辑页面

### 修改文件
- `lib/pages/settings/account_info_page.dart` - 门店设置页面

### 新增导入（account_info_page.dart）
```dart
import 'package:cached_network_image/cached_network_image.dart';
import 'avatar_edit_page.dart';
```

### 头像编辑页面功能
1. 显示当前头像（可点击预览大图）
2. "从相册选择"按钮（只保留相册选择功能）
3. 上传进度显示
4. 温馨提示说明

### 修改的方法
- `_buildListTileInCard()` - 添加 `onImageTap` 参数，支持图片单独点击
- 点击行跳转到 `AvatarEditPage` 页面

## 使用的依赖包
- `image_picker: ^1.1.2` - 图片选择（仅相册）
- `cached_network_image: ^3.3.1` - 图片缓存和显示
- `dio: ^5.0.2` - 文件上传
- `get: ^4.6.5` - 页面导航

## 需要注意

### API 接口
上传头像的API接口路径为：`/merchant/api/merchant/update-avatar/`

请确保后端已经实现此接口，接口应该：
- 接受 FormData 格式的文件上传
- 字段名为 'avatar'
- 返回格式包含 `success` 字段

### 权限配置
确保在 `AndroidManifest.xml` 和 `Info.plist` 中添加了相机和相册权限：

**Android (AndroidManifest.xml):**
```xml
<uses-permission android:name="android.permission.CAMERA"/>
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE"/>
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE"/>
```

**iOS (Info.plist):**
```xml
<key>NSCameraUsageDescription</key>
<string>需要访问相机以拍摄头像</string>
<key>NSPhotoLibraryUsageDescription</key>
<string>需要访问相册以选择头像</string>
```

## 测试建议
1. 测试点击头像图片是否能正常预览
2. 测试点击行其他区域是否能打开修改对话框
3. 测试从相册选择图片上传
4. 测试拍照上传
5. 测试上传成功后是否自动刷新显示新头像

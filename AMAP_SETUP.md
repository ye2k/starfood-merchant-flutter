# 高德地图配置说明

## 1. 获取高德地图 API Key

### 注册高德开放平台账号
1. 访问 [高德开放平台](https://lbs.amap.com/)
2. 注册账号并登录
3. 进入控制台

### 创建应用
1. 在控制台中，点击「应用管理」-> 「我的应用」
2. 点击「创建新应用」
3. 填写应用名称（如：美食星球商家端）
4. 提交创建

### 添加 Key
1. 在应用列表中，找到刚创建的应用
2. 点击「添加」按钮
3. 选择平台类型：
   - **Android平台**：选择「Android平台」
   - **iOS平台**：选择「iOS平台」

#### Android Key 配置
1. **Key名称**：可以填写 `starfood-merchant-android`
2. **PackageName**：填写你的应用包名（如：`com.starfood.merchant`）
3. **SHA1**：
   - 调试版本 SHA1：运行命令获取
     ```bash
     keytool -list -v -keystore ~/.android/debug.keystore -alias androiddebugkey -storepass android -keypass android
     ```
   - 发布版本 SHA1：使用你的发布密钥库
     ```bash
     keytool -list -v -keystore your-release-key.jks
     ```
4. 提交，获取 Android Key

#### iOS Key 配置
1. **Key名称**：可以填写 `starfood-merchant-ios`
2. **Bundle ID**：填写你的 iOS Bundle ID（如：`com.starfood.merchant`）
3. 提交，获取 iOS Key

## 2. 配置项目

### 更新地图页面的 API Key
打开 `lib/pages/map/map_location_picker.dart` 文件，找到第 168-171 行：

```dart
apiKey: const AMapApiKey(
  androidKey: 'YOUR_ANDROID_KEY',  // 替换为你的 Android Key
  iosKey: 'YOUR_IOS_KEY',          // 替换为你的 iOS Key
),
```

将 `YOUR_ANDROID_KEY` 和 `YOUR_IOS_KEY` 替换为你在高德控制台获取的实际 Key。

### Android 平台配置

1. 打开 `android/app/src/main/AndroidManifest.xml`
2. 在 `<application>` 标签内添加：

```xml
<meta-data
    android:name="com.amap.api.v2.apikey"
    android:value="YOUR_ANDROID_KEY"/>
```

3. 在 `<manifest>` 标签内添加权限：

```xml
<!-- 地图相关权限 -->
<uses-permission android:name="android.permission.INTERNET" />
<uses-permission android:name="android.permission.ACCESS_NETWORK_STATE" />
<uses-permission android:name="android.permission.ACCESS_WIFI_STATE" />
<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />
<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />
<uses-permission android:name="android.permission.WRITE_EXTERNAL_STORAGE" />
<uses-permission android:name="android.permission.READ_EXTERNAL_STORAGE" />
```

### iOS 平台配置

1. 打开 `ios/Runner/AppDelegate.swift`
2. 在文件开头添加：

```swift
import AMapFoundationKit
```

3. 在 `application(_:didFinishLaunchingWithOptions:)` 方法中添加：

```swift
AMapServices.shared().apiKey = "YOUR_IOS_KEY"
```

4. 打开 `ios/Runner/Info.plist`，添加定位权限描述：

```xml
<key>NSLocationWhenInUseUsageDescription</key>
<string>需要访问您的位置以便选择店铺地址</string>
<key>NSLocationAlwaysUsageDescription</key>
<string>需要访问您的位置以便选择店铺地址</string>
<key>NSLocationAlwaysAndWhenInUseUsageDescription</key>
<string>需要访问您的位置以便选择店铺地址</string>
```

## 3. 安装依赖

运行以下命令安装依赖：

```bash
flutter pub get
```

## 4. 测试

### Android 测试
```bash
flutter run
```

### iOS 测试
```bash
cd ios
pod install
cd ..
flutter run
```

## 5. 注意事项

1. **调试模式**：确保使用调试版本的 SHA1 配置 Android Key
2. **发布模式**：发布应用前，需要使用发布密钥库的 SHA1 重新配置
3. **权限申请**：首次运行时，应用会请求定位权限，用户需要授权
4. **网络要求**：地图加载需要网络连接

## 6. 常见问题

### 地图显示空白
- 检查 API Key 是否正确配置
- 检查网络连接是否正常
- 检查权限是否已授权

### Android SHA1 不匹配
- 重新生成 SHA1 并在高德控制台更新
- 确保使用正确的密钥库文件

### iOS 地图不显示
- 检查 `Info.plist` 中的定位权限描述
- 确保 API Key 正确配置
- 检查 Bundle ID 是否与高德控制台配置一致

## 7. 官方文档

- [高德地图 Flutter 插件文档](https://lbs.amap.com/api/flutter/summary)
- [高德地图开发指南](https://lbs.amap.com/api/android-sdk/guide/create-project/get-key)

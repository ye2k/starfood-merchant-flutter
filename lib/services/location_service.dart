import 'dart:async';
import 'dart:io';

import 'package:amap_flutter_location/amap_flutter_location.dart';
import 'package:amap_flutter_location/amap_location_option.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:starfood_merchant/config/amap_config.dart';

/// 定位服务
class LocationService extends GetxController {
  // 定位相关变量
  var latitude = "".obs;
  var longitude = "".obs;
  var country = "".obs;
  var province = "".obs;
  var city = "".obs;
  var district = "".obs;
  var street = "".obs;
  var adCode = "".obs;
  var address = "".obs;
  var cityCode = "".obs;

  // 实例化定位插件
  late final AMapFlutterLocation locationPlugin = AMapFlutterLocation();

  // 定位更新标志
  final locationUpdated = false.obs;

  // 缓存的定位数据
  Map<String, dynamic>? _cachedLocation;

  // 定位是否已初始化
  bool _isInitialized = false;

  // 统一的定位监听（只创建一次）
  StreamSubscription? _locationSubscription;

  // 当前等待定位结果的 Completer
  Completer<Map<String, dynamic>>? _pendingCompleter;

  // 定位重试计数
  int _retryCount = 0;

  // 是否正在定位中
  bool _isLocating = false;

  @override
  void onInit() {
    super.onInit();
    _initLocationPlugin();
  }

  /// 初始化定位插件（预热）
  Future<void> _initLocationPlugin() async {
    if (_isInitialized) return;

    // 设置高德API Key
    AMapFlutterLocation.setApiKey(AMapConfig.androidKey, AMapConfig.iosKey);

    // 设置隐私政策
    AMapFlutterLocation.updatePrivacyAgree(true);
    AMapFlutterLocation.updatePrivacyShow(true, true);

    _isInitialized = true;

    // 设置统一的定位监听器（只设置一次）
    _setupLocationListener();

    // 预先获取一次定位（后台静默获取）
    _preloadLocation();
  }

  /// 设置统一的定位监听器
  void _setupLocationListener() {
    _locationSubscription?.cancel();
    _locationSubscription =
        locationPlugin.onLocationChanged().listen(_onLocationResult);
  }

  /// 处理定位结果的统一回调
  void _onLocationResult(Map<String, Object> result) {
    _retryCount++;
    print("========== 高德定位原始数据 (第$_retryCount次) ==========");
    print("latitude: ${result['latitude']}");
    print("longitude: ${result['longitude']}");
    print("country: ${result['country']}");
    print("province: ${result['province']}");
    print("city: ${result['city']}");
    print("district: ${result['district']}");
    print("errorCode: ${result['errorCode']}");
    print("=====================================");

    // 检查是否有错误
    final errorCode = result['errorCode']?.toString();
    if (errorCode != null && errorCode != '0') {
      print("定位错误: errorCode=$errorCode, errorInfo=${result['errorInfo']}");
      // 如果有错误且未超过重试次数，等待下一次定位结果
      if (_retryCount < 3 &&
          _pendingCompleter != null &&
          !_pendingCompleter!.isCompleted) {
        print("等待下一次定位结果...");
        return;
      }
    }

    // 获取原始经纬度
    final rawLat = double.tryParse(result['latitude'].toString());
    final rawLng = double.tryParse(result['longitude'].toString());

    print("解析后经纬度: lat=$rawLat, lng=$rawLng");

    // 判断定位是否有效
    bool isValidLocation = rawLat != null &&
        rawLng != null &&
        rawLat != 0.0 &&
        rawLng != 0.0 &&
        rawLat.abs() > 0.1 &&
        rawLng.abs() > 0.1 &&
        result['country'].toString().isNotEmpty;

    if (isValidLocation) {
      print("✅ 定位有效，使用真实位置");
      final locationData = {
        "latitude": rawLat,
        "longitude": rawLng,
        "country": result['country'].toString(),
        "province": result['province'].toString(),
        "city": result['city'].toString(),
        "district": result['district'].toString(),
        "street": result['street'].toString(),
        "streetNumber": result['streetNumber'].toString(),
        "cityCode": result['cityCode'].toString(),
        "adCode": result['adCode'].toString(),
        "address": result['address'].toString(),
        "notInChina": false
      };

      // 更新缓存
      _cachedLocation = locationData;
      locationUpdated.value = true;

      // 完成等待中的请求
      _completeLocationRequest(locationData);
    } else {
      print("❌ 定位无效 (第$_retryCount次)");
      // 如果未超过重试次数，继续等待
      if (_retryCount < 3) {
        print("继续等待有效定位结果...");
        return;
      }
      // 超过重试次数，使用缓存或默认位置
      print("超过重试次数，使用缓存或默认位置");
      _completeLocationRequest(_cachedLocation ?? _getDefaultLocation());
    }
  }

  /// 完成定位请求
  void _completeLocationRequest(Map<String, dynamic> locationData) {
    locationPlugin.stopLocation();
    _isLocating = false;

    if (_pendingCompleter != null && !_pendingCompleter!.isCompleted) {
      _pendingCompleter!.complete(locationData);
      _pendingCompleter = null;
    }
  }

  /// 预加载定位（静默获取，不阻塞UI）
  Future<void> _preloadLocation() async {
    bool hasPermission = await requestLocationPermission();
    if (!hasPermission) return;

    // 设置定位参数
    locationPlugin.setLocationOption(AMapLocationOption(
      needAddress: true,
      onceLocation: false, // 连续定位以便重试
      locationMode: AMapLocationMode.Hight_Accuracy,
      locationInterval: 1000,
    ));

    // iOS获取精度类型
    if (Platform.isIOS) {
      await _requestAccuracyAuthorization();
    }

    _retryCount = 0;
    _isLocating = true;

    // 启动定位
    locationPlugin.startLocation();

    // 5秒后停止预加载定位
    Future.delayed(const Duration(seconds: 5), () {
      if (_isLocating && _pendingCompleter == null) {
        locationPlugin.stopLocation();
        _isLocating = false;
      }
    });
  }

  /// 获取当前定位信息
  /// [forceRefresh] 是否强制刷新定位，默认false会优先使用缓存
  Future<Map<String, dynamic>> getLocationInfo(
      {bool forceRefresh = false}) async {
    // 确保定位插件已初始化
    if (!_isInitialized) {
      await _initLocationPlugin();
    }

    // 如果有缓存且不强制刷新，直接返回缓存（快速响应）
    if (_cachedLocation != null && !forceRefresh) {
      print("✅ 使用缓存的定位数据");
      // 异步更新缓存（不阻塞当前返回）
      _refreshLocationInBackground();
      return _cachedLocation!;
    }

    // 如果正在定位中且有等待的请求，直接返回该请求的 Future
    if (_isLocating &&
        _pendingCompleter != null &&
        !_pendingCompleter!.isCompleted) {
      print("⏳ 定位进行中，等待结果...");
      return _pendingCompleter!.future;
    }

    // 动态申请定位权限
    bool hasPermission = await requestLocationPermission();
    if (!hasPermission) {
      return _cachedLocation ?? _getDefaultLocation();
    }

    // 设置定位参数
    locationPlugin.setLocationOption(AMapLocationOption(
      needAddress: true,
      onceLocation: false, // 连续定位以便重试
      locationMode: AMapLocationMode.Hight_Accuracy,
      locationInterval: 1000,
    ));

    // iOS获取精度类型
    if (Platform.isIOS) {
      await _requestAccuracyAuthorization();
    }

    // 创建新的 Completer
    _pendingCompleter = Completer<Map<String, dynamic>>();
    _retryCount = 0;
    _isLocating = true;

    // 启动定位
    locationPlugin.startLocation();

    // 设置超时
    Future.delayed(const Duration(seconds: 5), () {
      if (_pendingCompleter != null && !_pendingCompleter!.isCompleted) {
        print("定位超时，使用缓存或默认位置");
        _completeLocationRequest(_cachedLocation ?? _getDefaultLocation());
      }
    });

    return _pendingCompleter!.future;
  }

  /// 后台刷新定位（不阻塞UI）
  void _refreshLocationInBackground() {
    // 如果正在定位中，不重复启动
    if (_isLocating) return;

    // 设置定位参数
    locationPlugin.setLocationOption(AMapLocationOption(
      needAddress: true,
      onceLocation: false,
      locationMode: AMapLocationMode.Hight_Accuracy,
      locationInterval: 1000,
    ));

    _retryCount = 0;
    _isLocating = true;

    // 启动定位（结果会通过 _onLocationResult 处理）
    locationPlugin.startLocation();

    // 5秒超时
    Future.delayed(const Duration(seconds: 5), () {
      if (_isLocating && _pendingCompleter == null) {
        locationPlugin.stopLocation();
        _isLocating = false;
      }
    });
  }

  /// 获取默认定位（广州天环广场）
  Map<String, dynamic> _getDefaultLocation() {
    print("⚠️ 使用默认位置（广州天环广场）");
    return {
      "latitude": 23.132257,
      "longitude": 113.324701,
      "country": "中国",
      "province": "广东省",
      "city": "广州市",
      "district": "天河区",
      "street": "天河路",
      "streetNumber": "218号",
      "cityCode": "020",
      "adCode": "440106",
      "address": "天环广场",
      "notInChina": false
    };
  }

  /// 申请定位权限
  Future<bool> requestLocationPermission() async {
    var status = await Permission.location.status;
    if (status == PermissionStatus.granted) {
      return true;
    } else {
      status = await Permission.location.request();
      if (status == PermissionStatus.granted) {
        return true;
      } else {
        // 显示提示
        if (Get.context != null) {
          ScaffoldMessenger.of(Get.context!).showSnackBar(
            SnackBar(
              content: const Text('定位失败,请到设置中打开定位权限'),
              action: SnackBarAction(
                textColor: Colors.redAccent,
                label: '前往开启',
                onPressed: () {
                  openAppSettings();
                },
              ),
            ),
          );
        }
        return false;
      }
    }
  }

  /// iOS获取精度授权类型
  Future<void> _requestAccuracyAuthorization() async {
    try {
      final currentAccuracyAuthorization =
          await locationPlugin.getSystemAccuracyAuthorization();
      print("定位精度类型: $currentAccuracyAuthorization");
    } catch (e) {
      print("获取定位精度类型失败: $e");
    }
  }

  @override
  void onClose() {
    _locationSubscription?.cancel();
    locationPlugin.stopLocation();
    locationPlugin.destroy();
    super.onClose();
  }
}

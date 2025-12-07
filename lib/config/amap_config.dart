import 'package:amap_flutter_base/amap_flutter_base.dart';

/// 高德地图配置
class AMapConfig {
  /// 安卓key (商家端专用)
  static const androidKey = '5464179d073c07e8eb32f9fec37be604';

  /// 苹果key (需要配置你的iOS key)
  static const iosKey = '设置你的苹果key';

  /// web服务key (用于POI搜索等)
  static const webKey = 'f2c7f950dc1ebe1b93e297dad6cda208';

  /// 构造AMapKeyConfig
  static const AMapApiKey amapApiKeys =
      AMapApiKey(iosKey: iosKey, androidKey: androidKey);

  /// 隐私政策声明
  /// 注意：这三个参数中有一个为false，高德SDK均不会工作
  static const AMapPrivacyStatement amapPrivacyStatement =
      AMapPrivacyStatement(hasContains: true, hasShow: true, hasAgree: true);
}

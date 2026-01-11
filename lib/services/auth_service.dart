import 'package:shared_preferences/shared_preferences.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:starfood_merchant/config/api_config.dart';
import 'package:starfood_merchant/services/api_service.dart';
import 'package:starfood_merchant/utils/permission_helper.dart';

class AuthService {
  static final AuthService _instance = AuthService._internal();
  factory AuthService() => _instance;

  final ApiService _apiService = ApiService();
  final FlutterSecureStorage _secureStorage = const FlutterSecureStorage();

  AuthService._internal();

  // 密码登录
  Future<Map<String, dynamic>> login(String username, String password) async {
    try {
      final response = await _apiService.post(
        ApiConfig.merchantLogin,
        data: {
          'username': username,
          'password': password,
          'identity': 'merchant', // 指定商家身份
        },
      );

      if (response.statusCode == 200 && response.data['code'] == 200) {
        final data = response.data['data'];
        await _saveUserData(data);

        return {
          'success': true,
          'data': data,
        };
      } else {
        return {
          'success': false,
          'message': response.data['message'] ?? '登录失败',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': '网络错误: ${e.toString()}',
      };
    }
  }

  // 手机验证码登录
  Future<Map<String, dynamic>> phoneLogin(String phone, String code) async {
    try {
      print('📞 调用登录接口: ${ApiConfig.merchantPhoneLogin}');
      print(
          '📤 请求参数: country_code=+86, phone=$phone, opt_code=$code, identity=merchant');

      final response = await _apiService.post(
        ApiConfig.merchantPhoneLogin,
        data: {
          'country_code': '+86', // 中国大陆
          'phone': phone,
          'opt_code': code, // 后端使用opt_code参数
          'identity': 'merchant', // 指定商家身份
        },
      );

      print('📥 响应状态码: ${response.statusCode}');
      print('📥 响应数据: ${response.data}');

      if (response.statusCode == 200 && response.data['code'] == 200) {
        final data = response.data['data'];
        print('✅ 登录成功，保存用户数据');
        await _saveUserData(data);
        await savePhone(phone);

        return {
          'success': true,
          'data': data,
        };
      } else {
        print('❌ 登录失败: ${response.data['message']}');
        return {
          'success': false,
          'message': response.data['message'] ?? '登录失败',
        };
      }
    } catch (e, stackTrace) {
      print('💥 登录接口异常: $e');
      print('📚 堆栈跟踪: $stackTrace');
      return {
        'success': false,
        'message': '网络错误: ${e.toString()}',
      };
    }
  }

  // 商户注册
  Future<Map<String, dynamic>> register({
    required String phone,
    required String code,
    required String password,
    required String restaurantName,
    String? contactPerson,
  }) async {
    try {
      final response = await _apiService.post(
        ApiConfig.merchantRegister,
        data: {
          'phone': phone,
          'code': code,
          'password': password,
          'restaurant_name': restaurantName,
          'contact_person': contactPerson,
        },
      );

      if (response.statusCode == 200 && response.data['code'] == 200) {
        return {
          'success': true,
          'message': response.data['message'] ?? '注册成功',
        };
      } else {
        return {
          'success': false,
          'message': response.data['message'] ?? '注册失败',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': '网络错误: ${e.toString()}',
      };
    }
  }

  // 发送验证码
  Future<Map<String, dynamic>> sendSmsCode(String phone, String type) async {
    // type: 'login' | 'register' | 'reset_password'

    // 映射前端类型到后端scene
    String scene;
    switch (type) {
      case 'register':
      case 'login':
        scene = 'login'; // 后端使用login场景处理登录和注册
        break;
      case 'reset_password':
        scene = 'forgot_password'; // 后端使用forgot_password场景
        break;
      default:
        scene = 'login';
    }

    try {
      final response = await _apiService.post(
        ApiConfig.sendSmsCode,
        data: {
          'country_code': '+86', // 中国大陆
          'phone': phone,
          'scene': scene, // 用户端使用scene参数
        },
      );

      if (response.statusCode == 200 && response.data['code'] == 200) {
        return {
          'success': true,
          'message': response.data['message'] ?? '验证码已发送',
        };
      } else {
        return {
          'success': false,
          'message': response.data['message'] ?? '发送失败',
        };
      }
    } catch (e) {
      // 🔧 处理 429 Too Many Requests 错误
      String errorMsg = '网络错误，请稍后再试';
      if (e.toString().contains('429') ||
          e.toString().contains('Too Many Requests')) {
        errorMsg = '操作过快，请稍后再试';
      }
      return {
        'success': false,
        'message': errorMsg,
      };
    }
  }

  // 重置密码
  Future<Map<String, dynamic>> resetPassword({
    required String phone,
    required String code,
    required String newPassword,
  }) async {
    try {
      final response = await _apiService.post(
        ApiConfig.resetPassword,
        data: {
          'phone': phone,
          'code': code,
          'new_password': newPassword,
        },
      );

      if (response.statusCode == 200 && response.data['code'] == 200) {
        return {
          'success': true,
          'message': response.data['message'] ?? '密码重置成功',
        };
      } else {
        return {
          'success': false,
          'message': response.data['message'] ?? '重置失败',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': '网络错误: ${e.toString()}',
      };
    }
  }

  // 保存用户数据
  Future<void> _saveUserData(Map<String, dynamic> data) async {
    print('💾 保存用户数据: $data');

    // 后端返回的数据结构: {user: {...}, refresh: xxx, access: xxx, detail: xxx}
    // 需要保存 access token
    final token = data['access'] ?? data['token'];
    final userId = data['user']?['public_id'] ?? data['merchant_id'];

    if (token != null) {
      print('💾 保存Token: $token');
      await saveToken(token);
    } else {
      print('⚠️ 警告: Token为空');
    }

    if (userId != null) {
      print('💾 保存用户ID: $userId');
      await saveMerchantId(userId.toString());
    } else {
      print('⚠️ 警告: 用户ID为空');
    }

    await saveMerchantInfo(data);
  }

  // 保存Token
  Future<void> saveToken(String token) async {
    await _secureStorage.write(key: ApiConfig.tokenKey, value: token);
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ApiConfig.tokenKey, token);
  }

  // 获取Token
  Future<String?> getToken() async {
    return await _secureStorage.read(key: ApiConfig.tokenKey);
  }

  // 保存商户ID
  Future<void> saveMerchantId(String merchantId) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ApiConfig.merchantIdKey, merchantId);
  }

  // 获取商户ID
  Future<String?> getMerchantId() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(ApiConfig.merchantIdKey);
  }

  // 保存商户信息
  Future<void> saveMerchantInfo(Map<String, dynamic> info) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ApiConfig.merchantInfoKey, info.toString());
  }

  // 保存手机号
  Future<void> savePhone(String phone) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(ApiConfig.phoneKey, phone);
  }

  // 获取手机号
  Future<String?> getPhone() async {
    final prefs = await SharedPreferences.getInstance();
    return prefs.getString(ApiConfig.phoneKey);
  }

  // 检查登录状态
  Future<bool> isLoggedIn() async {
    final token = await getToken();
    return token != null && token.isNotEmpty;
  }

  // 退出登录
  Future<void> logout() async {
    await _secureStorage.delete(key: ApiConfig.tokenKey);
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove(ApiConfig.tokenKey);
    await prefs.remove(ApiConfig.merchantIdKey);
    await prefs.remove(ApiConfig.merchantInfoKey);
    await prefs.remove(ApiConfig.phoneKey);

    // 清除权限状态
    await PermissionHelper.clearPermissions();
  }
}

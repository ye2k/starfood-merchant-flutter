import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:starfood_merchant/config/api_config.dart';

class ApiService {
  static final ApiService _instance = ApiService._internal();
  factory ApiService() => _instance;

  late Dio _dio;

  ApiService._internal() {
    _dio = Dio(BaseOptions(
      baseUrl: ApiConfig.baseUrl,
      connectTimeout: const Duration(milliseconds: ApiConfig.connectTimeout),
      receiveTimeout: const Duration(milliseconds: ApiConfig.receiveTimeout),
      headers: {
        'Content-Type': 'application/json',
      },
    ));

    // 添加拦截器
    _dio.interceptors.add(InterceptorsWrapper(
      onRequest: (options, handler) async {
        // 添加Token
        final prefs = await SharedPreferences.getInstance();
        final token = prefs.getString(ApiConfig.tokenKey);

        print('🔐 [API请求] ${options.method} ${options.path}');
        print(
            '🔑 [Token] ${token != null ? "已找到Token: ${token.substring(0, 20)}..." : "❌ Token为空"}');

        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
          print('✅ [请求头] Authorization已添加');
        } else {
          print('⚠️ [警告] 未找到Token，请求可能失败');
        }

        return handler.next(options);
      },
      onResponse: (response, handler) {
        print(
            '✅ [响应成功] ${response.statusCode} ${response.requestOptions.path}');
        return handler.next(response);
      },
      onError: (DioException error, handler) {
        // 统一错误处理
        print('❌ [API错误] ${error.response?.statusCode} ${error.message}');
        if (error.response?.statusCode == 401) {
          print('🚫 [401未授权] Token可能已过期或无效');
        }
        return handler.next(error);
      },
    ));
  }

  // GET请求
  Future<Response> get(String path, {Map<String, dynamic>? params}) async {
    try {
      return await _dio.get(path, queryParameters: params);
    } catch (e) {
      rethrow;
    }
  }

  // POST请求
  Future<Response> post(String path, {dynamic data}) async {
    try {
      return await _dio.post(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  // PUT请求
  Future<Response> put(String path, {dynamic data}) async {
    try {
      return await _dio.put(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  // PATCH请求
  Future<Response> patch(String path, {dynamic data}) async {
    try {
      return await _dio.patch(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  // DELETE请求
  Future<Response> delete(String path, {dynamic data}) async {
    try {
      return await _dio.delete(path, data: data);
    } catch (e) {
      rethrow;
    }
  }

  // 上传文件（路径方式）
  Future<Response> uploadFile(String path, String filePath) async {
    try {
      FormData formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(filePath),
      });
      return await _dio.post(path, data: formData);
    } catch (e) {
      rethrow;
    }
  }

  // 上传文件（字节方式，更兼容 Android content URI）
  Future<Response> uploadFileBytes(
      String path, List<int> bytes, String filename) async {
    try {
      FormData formData = FormData.fromMap({
        'file': MultipartFile.fromBytes(bytes, filename: filename),
      });
      return await _dio.post(path, data: formData);
    } catch (e) {
      rethrow;
    }
  }
}

# 文件上传最佳实践指南

## 📋 上传策略说明

### 推荐方案：**即选即传**

用户选择文件后 **立即上传** 到服务器，提交表单时只传递文件URL。

```
用户选择文件 → 立即上传到服务器 → 获取URL → 显示预览 → 提交表单时使用URL
```

---

## ✅ 推荐方案的优势

| 优势 | 说明 |
|------|------|
| **用户体验好** | 即时反馈上传进度，用户知道文件已安全保存 |
| **提交速度快** | 最终提交时只传URL字符串，秒级完成 |
| **支持草稿** | 文件已上传，用户可随时离开，不丢失进度 |
| **失败重试** | 单个文件上传失败可立即重试，不影响其他文件 |
| **预览功能** | 上传后可立即预览服务器上的文件 |
| **减轻服务器压力** | 分散上传压力，避免提交时大量并发 |

---

## 🎯 实现方案

### 方案一：即选即传（推荐）

#### 1. 修改选择图片的方法

```dart
// 选择并立即上传图片
Future<void> _pickAndUploadImage(Function(String url) onUploaded) async {
  try {
    final XFile? image = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1920,
      maxHeight: 1920,
      imageQuality: 85,
    );
    
    if (image != null) {
      // 立即上传
      Fluttertoast.showToast(msg: '正在上传图片...');
      
      final response = await _apiService.uploadFile(
        ApiConfig.uploadFile,
        image.path,
      );
      
      if (response.data['code'] == 200) {
        final url = response.data['data']['url'] as String;
        onUploaded(url);
        Fluttertoast.showToast(msg: '图片上传成功');
      } else {
        throw Exception(response.data['message'] ?? '上传失败');
      }
    }
  } catch (e) {
    Fluttertoast.showToast(msg: '上传失败：$e');
  }
}

// 使用示例
await _pickAndUploadImage((url) {
  setState(() {
    _businessLicenseImageUrl = url;
  });
});
```

#### 2. 修改状态管理

```dart
// 改用URL存储，而不是File对象
class _ShopInfoFormPageState extends State<ShopInfoFormPage> {
  // 第二步：营业执照
  String? _businessLicenseImageUrl; // 存储URL，不是File
  File? _businessLicenseImageLocal; // 仅用于预览
  
  // 第三步：身份证
  String? _idCardFrontUrl;
  String? _idCardBackUrl;
  File? _idCardFrontLocal;
  File? _idCardBackLocal;
  
  // 第五步：店铺实景图
  List<String> _storeFrontImageUrls = []; // URL列表
  List<File> _storeFrontImagesLocal = []; // 本地文件，仅用于预览
}
```

#### 3. 显示上传进度

```dart
bool _isUploading = false;
double _uploadProgress = 0.0;

Future<String> _uploadWithProgress(File file) async {
  setState(() {
    _isUploading = true;
    _uploadProgress = 0.0;
  });
  
  try {
    FormData formData = FormData.fromMap({
      'file': await MultipartFile.fromFile(
        file.path,
        onSendProgress: (sent, total) {
          setState(() {
            _uploadProgress = sent / total;
          });
        },
      ),
    });
    
    final response = await _apiService.post(
      ApiConfig.uploadFile,
      data: formData,
    );
    
    setState(() {
      _isUploading = false;
    });
    
    return response.data['data']['url'];
  } catch (e) {
    setState(() {
      _isUploading = false;
    });
    rethrow;
  }
}
```

---

### 方案二：批量上传（当前实现）

提交表单时批量上传所有文件。

**优点**：
- 实现简单，修改少

**缺点**：
- 提交时间长，用户体验差
- 失败后需重传所有文件
- 无法保存草稿
- 网络差时容易超时

---

## 🔧 后端文件上传接口实现

### Django REST Framework 实现

```python
# views.py
from rest_framework.views import APIView
from rest_framework.response import Response
from rest_framework.parsers import MultiPartParser
from django.core.files.storage import default_storage
import os
import uuid

class FileUploadView(APIView):
    parser_classes = [MultiPartParser]
    
    def post(self, request):
        """
        上传单个文件
        """
        file = request.FILES.get('file')
        
        if not file:
            return Response({
                'code': 400,
                'message': '请选择文件',
                'data': None
            }, status=400)
        
        # 验证文件大小（例如：最大100MB）
        if file.size > 100 * 1024 * 1024:
            return Response({
                'code': 400,
                'message': '文件过大，最大支持100MB',
                'data': None
            }, status=400)
        
        # 验证文件类型
        allowed_extensions = ['jpg', 'jpeg', 'png', 'gif', 'mp4', 'mov', 'avi']
        ext = file.name.split('.')[-1].lower()
        if ext not in allowed_extensions:
            return Response({
                'code': 400,
                'message': f'不支持的文件格式，仅支持：{", ".join(allowed_extensions)}',
                'data': None
            }, status=400)
        
        # 生成唯一文件名
        unique_filename = f"{uuid.uuid4().hex}_{file.name}"
        file_path = os.path.join('uploads', 'merchant', unique_filename)
        
        # 保存文件
        saved_path = default_storage.save(file_path, file)
        file_url = request.build_absolute_uri(default_storage.url(saved_path))
        
        return Response({
            'code': 200,
            'message': '上传成功',
            'data': {
                'url': file_url,
                'filename': file.name,
                'size': file.size,
                'type': file.content_type
            }
        })

# urls.py
from django.urls import path
from .views import FileUploadView

urlpatterns = [
    path('upload/file/', FileUploadView.as_view(), name='file-upload'),
]
```

---

## 📦 完整示例：优化后的图片上传组件

```dart
class ImageUploadWidget extends StatefulWidget {
  final String? initialUrl;
  final Function(String url) onUploaded;
  final String label;
  
  const ImageUploadWidget({
    Key? key,
    this.initialUrl,
    required this.onUploaded,
    required this.label,
  }) : super(key: key);

  @override
  State<ImageUploadWidget> createState() => _ImageUploadWidgetState();
}

class _ImageUploadWidgetState extends State<ImageUploadWidget> {
  String? _imageUrl;
  bool _isUploading = false;
  double _uploadProgress = 0.0;
  
  @override
  void initState() {
    super.initState();
    _imageUrl = widget.initialUrl;
  }
  
  Future<void> _pickAndUploadImage() async {
    final ImagePicker picker = ImagePicker();
    
    try {
      final XFile? image = await picker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1920,
        maxHeight: 1920,
        imageQuality: 85,
      );
      
      if (image == null) return;
      
      setState(() {
        _isUploading = true;
        _uploadProgress = 0.0;
      });
      
      // 创建FormData
      FormData formData = FormData.fromMap({
        'file': await MultipartFile.fromFile(
          image.path,
          filename: image.name,
          onSendProgress: (sent, total) {
            setState(() {
              _uploadProgress = sent / total;
            });
          },
        ),
      });
      
      // 上传文件
      final response = await ApiService().post(
        ApiConfig.uploadFile,
        data: formData,
      );
      
      if (response.data['code'] == 200) {
        final url = response.data['data']['url'] as String;
        
        setState(() {
          _imageUrl = url;
          _isUploading = false;
        });
        
        widget.onUploaded(url);
        Fluttertoast.showToast(msg: '上传成功');
      } else {
        throw Exception(response.data['message'] ?? '上传失败');
      }
      
    } catch (e) {
      setState(() {
        _isUploading = false;
      });
      Fluttertoast.showToast(msg: '上传失败：$e');
    }
  }
  
  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(widget.label, style: TextStyle(fontSize: 15.sp)),
        SizedBox(height: 8.h),
        
        GestureDetector(
          onTap: _isUploading ? null : _pickAndUploadImage,
          child: Container(
            width: double.infinity,
            height: 200.h,
            decoration: BoxDecoration(
              border: Border.all(color: Colors.grey[300]!),
              borderRadius: BorderRadius.circular(8.r),
            ),
            child: _buildContent(),
          ),
        ),
      ],
    );
  }
  
  Widget _buildContent() {
    if (_isUploading) {
      // 显示上传进度
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(value: _uploadProgress),
            SizedBox(height: 8.h),
            Text('上传中 ${(_uploadProgress * 100).toInt()}%'),
          ],
        ),
      );
    }
    
    if (_imageUrl != null) {
      // 显示已上传的图片
      return Stack(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(8.r),
            child: Image.network(
              _imageUrl!,
              fit: BoxFit.cover,
              width: double.infinity,
              height: double.infinity,
            ),
          ),
          Positioned(
            top: 8.h,
            right: 8.w,
            child: GestureDetector(
              onTap: () {
                setState(() {
                  _imageUrl = null;
                });
              },
              child: Container(
                padding: EdgeInsets.all(4.w),
                decoration: BoxDecoration(
                  color: Colors.black.withOpacity(0.6),
                  shape: BoxShape.circle,
                ),
                child: Icon(Icons.close, color: Colors.white, size: 20.sp),
              ),
            ),
          ),
        ],
      );
    }
    
    // 显示上传按钮
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.add_photo_alternate, size: 48.sp, color: Colors.grey),
          SizedBox(height: 8.h),
          Text('点击上传图片', style: TextStyle(color: Colors.grey)),
        ],
      ),
    );
  }
}

// 使用方式
ImageUploadWidget(
  label: '营业执照',
  initialUrl: _businessLicenseImageUrl,
  onUploaded: (url) {
    setState(() {
      _businessLicenseImageUrl = url;
    });
  },
)
```

---

## 🚀 推荐实施步骤

### 第一阶段：实现后端上传接口
1. 创建文件上传API (`/api/v1/upload/file/`)
2. 实现文件验证（大小、格式）
3. 配置文件存储（本地或云存储）
4. 返回文件URL

### 第二阶段：前端改造
1. 修改状态变量（File → URL）
2. 实现即选即传逻辑
3. 添加上传进度显示
4. 优化错误处理和重试

### 第三阶段：提交流程
1. 简化 `_submitForReview`（只传URL）
2. 移除批量上传逻辑
3. 优化提交速度

---

## 💡 注意事项

### 1. 文件安全
- ✅ 验证文件类型和大小
- ✅ 使用UUID重命名文件
- ✅ 限制上传频率
- ✅ 病毒扫描（生产环境）

### 2. 用户体验
- ✅ 显示上传进度
- ✅ 支持取消上传
- ✅ 失败后可重试
- ✅ 压缩大图片

### 3. 性能优化
- ✅ 图片压缩（客户端）
- ✅ CDN加速（服务端）
- ✅ 懒加载（列表页）
- ✅ 缓存策略

---

## 📝 当前实现 vs 推荐实现

| 特性 | 当前实现（批量上传） | 推荐实现（即选即传） |
|------|---------------------|---------------------|
| 上传时机 | 提交表单时 | 选择文件时 |
| 用户体验 | ❌ 提交慢，无进度 | ✅ 即时反馈，有进度 |
| 草稿支持 | ❌ 不支持 | ✅ 支持 |
| 失败重试 | ❌ 需重传全部 | ✅ 单文件重试 |
| 服务器压力 | ❌ 提交时集中 | ✅ 分散上传 |
| 实现难度 | ✅ 简单 | ⚠️ 中等 |

---

**建议**：优先实现后端文件上传接口，然后逐步迁移到即选即传模式。当前的批量上传可以作为临时方案使用。

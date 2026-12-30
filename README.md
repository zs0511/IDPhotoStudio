# 证件照工坊 · IDPhotoStudio

原生 iOS 证件照 App（Swift 5 + SwiftUI，零第三方依赖），支持中国常用全套尺寸、智能换底色与人脸构图引导，所有处理均在本机完成，不上传任何照片。

## 功能

- **拍照 / 相册选图**：前置相机带证件照比例取景引导框、自动镜像修正；相册导入自动降采样防止大图卡顿
- **中国常用全套尺寸**：一寸、二寸、小一寸、大一寸、小二寸、大二寸、居民身份证、社保卡/医保卡，以及自定义尺寸（毫米/像素 + DPI）；尺寸列表含真实比例缩略图
- **实时构图校验**：基于最终成片检测头顶留白、人脸占比、居中度与姿态，给出可操作调整建议并在预览上标注人脸框
- **智能换底色**：预览 fast / 导出 accurate 双路径 Vision 人像分割 + 边缘羽化，支持标准蓝底 / 渐变蓝 / 白底 / 红底；分割失败自动提示
- **裁剪交互**：拖动、双指缩放、90° 旋转、双击复位，叠加头顶线与肩线参考，触觉反馈
- **高清导出**：目标像素@300/350dpi 渲染并写入 DPI 元数据，JPEG 画质下限 0.45 保护、自动迭代压缩，按「规格_底色_像素」命名，支持保存相册与系统分享

## 尺寸规格

| 规格 | 尺寸 (mm) | 像素 | 常见用途 |
| --- | --- | --- | --- |
| 一寸 | 25 × 35 | 295 × 413 | 简历、报名、教师资格证 |
| 二寸 | 35 × 49 | 413 × 579 | 职称、职业资格 |
| 小一寸 | 22 × 32 | 260 × 378 | 驾驶证 |
| 大一寸 | 33 × 48 | 390 × 567 | 中国护照、港澳通行证 |
| 小二寸 | 35 × 45 | 413 × 531 | 签证、公务员/研究生考试 |
| 大二寸 | 35 × 53 | 413 × 626 | 毕业证、学位证、结婚证 |
| 居民身份证 | 26 × 32 | 358 × 441 (@350dpi) | 二代身份证制证 |
| 社保卡 / 医保卡 | 26 × 32 | 307 × 378 | 社保、医保 |

## 构建与云端编译

要求：Xcode 15+ / iOS 16+。

本地构建：

```bash
xcodebuild build -project IDPhotoStudio.xcodeproj -scheme IDPhotoStudio \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO
```

推送至 GitHub 后，`.github/workflows/ios-build.yml` 会自动在 `macos-15-intel` runner 上执行（无需 Apple 开发者账号）：

1. `xcodebuild build`（iOS Simulator，免签名）
2. 自动选择可用 iPhone Simulator
3. `xcodebuild test` 运行尺寸计算、渲染与导出单元测试
4. `xcodebuild archive`（Release / arm64 真机）+ 手工打包未签名 IPA，上传为 Artifact `IDPhotoStudio-unsigned-IPA`

### 自签安装

本地 `build/IDPhotoStudio-unsigned.ipa` 已备好（arm64、无 `_CodeSignature` / `embedded.mobileprovision`），可直接用全能签 / Sideloadly / AltStore 等重签侧载。也可从 Actions 运行页下载 Artifact `IDPhotoStudio-unsigned-IPA`（zip 包，解压即得 IPA）。仓库不含任何证书或描述文件，签名完全在本地完成。

## 已知限制

- 智能换底色依赖系统 Vision 人像分割，效果受原图光线、遮挡与背景复杂度影响；可手动拖动/缩放微调，或关闭「智能换底色」在纯色墙前拍摄。
- CI 产出的 IPA 未签名，需自行重签后安装到真机；个人 Apple ID 免费签名有效期通常为 7 天。

## 隐私

无网络请求、无埋点、无后端；照片全程在设备本地处理。

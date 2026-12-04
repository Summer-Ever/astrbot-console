# AstrBot 控制台（App）

AstrBot 的移动端控制台，使用 Flutter 构建，面向 Android 手机。通过 AstrBot 的 `/api/v1` 接口登录并管理插件、查看实时日志。

## 功能

- 连接任意 AstrBot 服务器（填写地址 / 用户名 / 密码，可选 TOTP）
- 插件列表：查看插件状态、启用 / 禁用、重载
- 插件详情与配置：根据插件配置 schema 自动生成表单（开关、下拉、文本、列表、JSON 等）
- 实时日志：SSE 流式拉取，支持级别过滤、断线自动重连、历史回放（Last-Event-ID）
- 登录态持久化：Token 存入系统安全存储，重启 App 自动恢复
- 主题跟随系统 / 明 / 暗

## 技术栈

- Flutter 3.41 / Dart 3.11，Material 3
- 状态管理：`provider`（ChangeNotifier）
- 网络：`http`（SSE 使用原始 `http.Request` 流式读取）
- 存储：`shared_preferences` + `flutter_secure_storage`

## 目录结构

```
lib/
  core/      API 客户端、SSE 解析、模型、本地存储
  state/     应用、插件、日志状态
  ui/        连接页、主页、插件页、插件设置页、日志页、设置页
tool/
  generate_icon.py   应用图标生成脚本（Pillow）
test/
  sse_parser_test.dart
```

## 构建

环境要求：Flutter 3.41+、Android SDK。

```bash
flutter pub get
flutter test
flutter build apk --release
```

产物位于 `build/app/outputs/flutter-apk/app-release.apk`。

调试安装：

```bash
adb install -r build/app/outputs/flutter-apk/app-release.apk
```

## 配置说明

首次打开在连接页填写服务器信息：

- 服务器：`http://<AstrBot 地址>:6185`（默认端口 6185）
- 用户名 / 密码：你的 AstrBot 控制台账号
- 如启用了两步验证，填入 TOTP 验证码

> 明文 HTTP 仅建议在可信局域网内使用；公网部署请配置 HTTPS 并反向代理。

## 应用图标

图标由 `tool/generate_icon.py` 用 Pillow 绘制生成，输出到 `android/app/src/main/res/mipmap-*`（含自适应图标、单色图标与深色启动屏）。

```bash
python tool/generate_icon.py
```

## License

MIT

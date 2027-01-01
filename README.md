# 增肌助手（muscletrainer）

由 [TA](https://techatlas.top/) 设计与开发，创建于 2026 年 12 月 28 日。

© 2026 TA 版权所有。原创内容的使用范围见[版权声明](COPYRIGHT)。第三方组件和素材适用其各自的许可条款。

离线优先的 Flutter 健身辅助应用（包名 `com.hiroshi.muscletrainer`），包含 53 个动作示范动画、训练/饮食每日记录、统计报表，以及 Android 应用内检查更新（GitHub Releases）。

## 目录结构

- `lib/`：Flutter 界面与业务逻辑（`update_config.dart`、`updater.dart`、`update_ui.dart` 为应用内更新模块）
- `assets/anatomy/`：动作解剖图集
- `android/`、`windows/`：平台工程
- `test/`：单元与组件测试
- `tool/publish_release.ps1`：发布 GitHub Release 并上传 APK 与 `latest.json`
- `tool/build_windows.ps1`：构建 Windows 桌面版

## AI 对话（0.4.0）

从“我的 → AI 对话”或每日记录右上角进入。使用右上角设置按钮填写可信供应商的 HTTPS 地址和 API Key，选择自动获取的模型，测试连接后保存。仅支持兼容 Chat Completions 的服务。模型接口不可用时允许手动输入。未配置时，原有离线功能可照常使用。

“发送本地健身数据”默认关闭。开启后，供应商可能收到所选日期、饮食、训练及相关备注，模型不支持工具时会收到精简汇总。退出聊天页、清空或保存配置会结束当前对话。配置经 Android Keystore 或 Windows 当前用户 DPAPI 保护，与健身数据库分开存放。删除 Windows 便携目录不会移除本机配置，请先在 AI 设置中清除。

实现见 `lib/ai_*.dart`，设计与验收要求见[评估与开发提示词](docs/AI对话-评估与开发提示词.md)。使用 `flutter test` 运行本地模拟测试，无需真实 API Key。

## 应用内更新配置

更新清单地址集中配置在 `lib/update_config.dart`：

```dart
const updateManifestUrl =
    'https://github.com/soldout-12/muscletrainer/releases/latest/download/latest.json';
```

如需切换到 Gitee Releases 或自建服务器，只需修改这一处地址并重新发版。

## 发布新版流程

1. 递增 `pubspec.yaml` 的 `version`（例如 `0.3.2+8`）。
2. 使用原有发布签名构建 ARM64 release APK（keystore 与密码绝不入库）。
3. 运行发布脚本（自动读取 `versionCode`、计算 SHA-256、生成 `latest.json`、创建 Release 并上传资产）：

```powershell
powershell -ExecutionPolicy Bypass -File tool/publish_release.ps1 -Version 0.3.2 -Notes "本次更新说明"
```

需要强制更新时加 `-Force`（仅用于数据格式不兼容的重大版本）。
脚本优先读取环境变量 `GITHUB_TOKEN`；未设置时通过本机 `git credential fill` 获取 Git Credential Manager 保存的凭证，不会将凭证写入任何文件或日志。

## 安全说明

- 发布 keystore、签名密码、个人令牌和本地数据库均已加入 `.gitignore`，严禁提交到仓库。

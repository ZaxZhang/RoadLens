# 构建与验证

[项目首页](../README.md) · [真机自签](GettingStarted.md) · [检查记录](Checks.txt)

## 在 Mac 上构建

选择包含 iOS SDK 的完整 Xcode，在项目根目录执行以下命令。

```sh
xcodebuild -version
bash Scripts/check.sh
bash Scripts/unsigned-ipa.sh
```

第一段脚本解析应用源码，编译并运行 Swift 核心测试，然后在 macOS 上编译模型，用一帧空白图像核对 Core ML 输出。还会将纯色合成帧通过实际录像代码写成 720p 和 1080p MOV，解码并检查左下角时间戳区域的字形和秒数变化。第二段脚本使用真机 Release 配置构建，核对可执行文件和编译后的模型，再输出 `.build/RoadLens-unsigned.ipa`。

IPA **没有签名**。导出成功也不能直接点开安装。个人测试可以跳过 IPA 打包，直接用 Xcode 的 Personal Team 签名运行。不要把证书、密码或描述文件提交到仓库。

## GitHub Actions

[构建工作流](../.github/workflows/build.yml)使用 GitHub 托管的 macOS 运行器，不需要 Apple 签名密钥。应用、测试或构建文件变更会触发构建。拉取请求只执行验证，不上传 IPA。

1. 打开 [iOS build](https://github.com/ZaxZhang/RoadLens/actions/workflows/build.yml) 并选择一次成功的主分支运行。若要自己触发，先 Fork 仓库，在自己的仓库启用 Actions，选择 **iOS build → Run workflow**。
2. 在运行页面的 Artifacts 下载 **RoadLens-unsigned**，解压得到 IPA。工作流设置的保存期限为 7 天。运行器额度和产物访问受 GitHub 账号及仓库设置影响。
3. 自己签名时仅使用可信来源的构建。不要把 Apple 登录信息交给第三方构建服务。

## 复查屏幕布局

在安装了 iOS 模拟器运行时的 Mac 运行 `bash Scripts/simulator.sh`，或手动运行 [iPhone layout checks](../.github/workflows/simulator.yml)。脚本使用 Debug 构建，依次新建 iPhone 17、SE（第 3 代）和 17 Pro Max 模拟器，在每台设备上截取日间竖横屏首页、夜间横屏首页、模拟跟车场景和夜间横屏专注模式。脚本仅对新建模拟器授予定位权限并设置上海陆家嘴附近的模拟位置，不使用真实用户的位置。脚本结束后只删除本次创建的设备。可以在工作流表单里单独选择机型，或切换 Apple Silicon 与 Intel 运行器。截图位于 `.build/screenshots` 或 Actions 的 RoadLens-simulator 压缩包中。

请检查状态标识、数字、按钮、灵动岛两侧边距与中文截断。演示启动参数只在模拟器 Debug 构建生效。模拟器检查不依赖摄像头。

## 如何理解结果

| 检查 | 证明的范围 |
| --- | --- |
| Linux 的 `bash Scripts/check.sh` | Swift 语法、核心算法和文件策略。不会链接 iOS 框架。 |
| macOS 的 `bash Scripts/check.sh` | 额外检查 Apple Core ML 编译及输出张量。 |
| iPhone Release 构建 | Xcode 编译和打包通过。 |
| [真机验证清单](GettingStarted.md#真机验收) | 用来手动检查相机朝向、定位、写盘、温度等硬件行为。 |

项目没有公开道路安全验证结果。模型样本分数不能用来估计车距误差或道路识别率。

## 发布未签名预览包

维护者可将已核对的 IPA 附加到相同提交的预发布版本。先确认主分支 iOS 构建成功，从 Artifacts 下载并解压产物，检查架构、最低系统版本和模型，再用 `shasum -a 256 RoadLens-unsigned.ipa` 计算文件摘要。摘要对应 IPA 本身，不能使用外层 ZIP 的摘要。

为构建所对应的提交创建版本标签和 GitHub 预发布草稿。在主分支手动运行 [Attach a verified IPA to a prerelease](../.github/workflows/attach-ipa.yml)，填入版本标签、构建运行 ID 和已核对的 IPA 摘要。工作流核对版本和来源后只追加文件，已有同名文件时停止。发布前检查附件、版本说明和校验值。签名证书始终留在使用者手中。

## 首页更新日志

每次发版时在 [CHANGELOG.md](../CHANGELOG.md) 顶部增加一节，沿用已有版本标题格式。标题下空一行，用 **摘要**　开头写一句说明，优先说明用户能体验到的变化、默认设置变动和升级注意事项。再列出功能、修复和验证范围。

[首页同步工作流](../.github/workflows/release-history.yml)在发布或修改 GitHub Release、更新主分支日志时刷新首页。首页按北京时间展示最近五个公开版本，包含预发布版，排除草稿。未写摘要时先使用发布标题。若使用仓库自带的 GITHUB_TOKEN 自动发布，GitHub 可能不会再触发发布事件，可在 Actions 中手动运行 Refresh homepage release history。

<h1 align="center">路眸 · RoadLens</h1>
<p align="center">把 iPhone 横装成行车仪表，集中使用导航、音乐、路况提醒与可选录像。</p>
<p align="center">
  <a href="README.en.md">English</a>　·　<a href="#更新日志">更新日志</a>　·　<a href="Guide/GettingStarted.md">安装与校准</a>　·　<a href="Guide/Engineering.md">实现原理</a>　·　<a href="CONTRIBUTING.md">参与贡献</a>
</p>
<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-15283d" alt="iOS 17+">
  <img src="https://img.shields.io/badge/SwiftUI-Core%20ML-097a73" alt="SwiftUI and Core ML">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-245881" alt="Apache 2.0"></a>
  <img src="https://img.shields.io/badge/status-alpha-af5b12" alt="Alpha">
</p>

<p align="center">
  <img src="Guide/Focus.png" alt="专注模式演示，时速 72 公里，前车估距 24 米，触发注意前车距离提醒" width="820">
  <br><sub>iPhone 17 模拟器 · 跟车演示使用模拟数据　<a href="Guide/Screens.md">查看三款机型的横竖屏截图</a></sub>
</p>

**RoadLens 是一个开源的 iPhone 行车记录与计算机视觉实验项目。** 下载工程即可使用随包提供的 Core ML 模型。想先看看提醒如何触发，可以在模拟器中选择「体验演示」，无需相机、定位或真实录像。

> [!WARNING]
> 仅用于停车或封闭场地测试。项目未经道路安全验证，可能误报或漏报，无法控制转向、油门或制动。不要依据识别结果判断能否通行或何时制动。

## 下载 iPhone 预览版

**[下载 0.3.0-alpha.2 未签名 IPA（约 10 MB）](https://github.com/ZaxZhang/RoadLens/releases/download/v0.3.0-alpha.2/RoadLens-0.3.0-alpha.2-unsigned.ipa)** · [版本说明与校验值](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.3.0-alpha.2) · [苹果账号自签、安装和支架校准](Guide/SE3.md)

最低系统 **iOS 17**，适用于 ARM64 iPhone。安装前请用自己的开发者身份签名。升级时先导出重要录像，尽量沿用原来的账号、团队和 App 标识符。

## 更新日志

<!-- release-history:start -->
| 发布时间（北京时间） | 版本 | 主要变化 |
| --- | --- | --- |
| 2026-12-29 16:36 | [v0.4.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.4.0-alpha.1) | 地图座舱与视觉估速 |
| 2026-12-29 15:11 | [v0.3.0-alpha.2](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.3.0-alpha.2) | 新增手机座舱和专注车速显示，支持高德搜索与网易云歌单。录像默认关闭，开启后视频带时间戳。 |
| 2026-12-29 08:44 | [v0.2.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.2.0-alpha.1) | 适配 iPhone 17 和左右横装，新增 1080p 录像、行程报告、CSV 导出与休息提醒。 |
| 2026-12-29 01:38 | [v0.1.0-alpha.2](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.1.0-alpha.2) | 首次提供可自签的 IPA，优化 SE 3 小屏仪表和校准界面，修复 Xcode 构建问题。 |
| 2026-12-29 00:43 | [v0.1.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.1.0-alpha.1) | 首次开源，支持 GPS 车速、前车估距、车道与信号灯提醒、循环录像和 Apple 地图路线比较。 |
<!-- release-history:end -->

[完整更新日志](CHANGELOG.md) · [所有版本与下载](https://github.com/ZaxZhang/RoadLens/releases)

## 手机上车后怎么用

1. **设置**　录像总开关默认关闭，包括从旧版升级。需要行车记录时，打开「允许行车录像」，再选自动或手动。新录像会在左下角写入日期和时间。
2. **网易云**　可打开网易云音乐，或保存一个常用歌单的分享链接。在外部 App 选好音乐后返回。
3. **导航**　选 Apple 地图可在路眸里规划路线。选高德地图可将关键词交给高德搜索，在高德确认目的地并开启语音导航。路眸记住上次选择。
4. **开始监测**　停车校准后开启相机与行车提醒。专注模式将车速固定在路面画面下方，提醒置顶。可在设置中将专注模式设为默认。

这是在 iPhone 上独立运行的界面，无需连接车机，不支持原车 CarPlay 投屏。高德路线和网易云播放器不会嵌入路眸。请先完成外部 App 的操作，**监测时切换到其他 App 或锁屏会结束行程和录像**。

### 从 iPhone SE 到 iPhone 17

- **手持时**，竖屏即可查看今日里程、历史报告、路线和录像库。点「体验演示」可选择巡航、跟车、偏离或路口，也可自动轮播。
- **装上支架后**，请关闭竖排方向锁定，左右横放都可以。实拍监测使用横屏，进入校准后固定方向。点「专注」可收起侧栏，保留车速与提醒。
- **画质选择**，可在设置中将默认 720p 改为 1080p。更高画质会增加耗电、发热和文件体积。SE 3 或长时间测试建议先使用 720p。摄像头无需激光雷达。

已在 [iOS 26.5 模拟器](https://github.com/ZaxZhang/RoadLens/actions/runs/52463459860)查看 iPhone 17、17 Pro Max 与 SE 3 的首页和演示布局。iPhone 17 和 SE 3 的相机、温度、定位以及 iOS 27 真机安装仍待实测。

## 前车估距和参考间距有什么区别？

[完整仪表](Guide/Dashboard.png)的模拟车速为 72 km/h，换算为每秒 20 米。选择 3 秒参考时距，仪表就会显示 **60 米**。场景把前车距离设成 **24 米**，按当前车速走完这段距离只需 **1.2 秒**，小于 3 秒，所以触发提示。

实测模式会根据相机高度、地平线和前车位置估算距离。看不清车道线或目标不稳定时，读数会显示「–」。这表示数据不足。参考间距不代表制动距离，也不能保证行车安全。

## 可以体验什么

| 功能 | 当前实现 |
| --- | --- |
| 行车记录 | 按需开启 720p / 1080p 无声录像，每分钟分段。支持锁定当前片段、缩略图、时长、保护筛选、回放和导出。 |
| 行程报告 | 显示监测时长、有效测速时长、估算里程、平均和最高速度、提醒次数。保留最近 60 次，可关闭、删除或导出 CSV。 |
| 休息提醒 | 可选每 30、60、90 或 120 分钟提示停车休息。按监测时长计时，无法检测疲劳。 |
| 速度与时距 | GPS 车速、可调参考时距、自定超速阈值。失去可靠定位时暂停驾驶提醒。 |
| 车道和前车 | 车道边界叠加、本车道前车估距、接近车道线与跟车过近的中文语音提示。 |
| 路口观察 | 估算信号灯颜色，尝试识别单一左转、直行或右转地面箭头。无法判断信号灯适用的车道。 |
| 路线比较 | Apple 地图按预计用时排列驾车路线，行程中显示近似剩余距离。没有逐路口导航或安全性排名。 |

## 在 Xcode 中启动

小屏机型可先查看 [iPhone SE 3 安装与调试](Guide/SE3.md)。使用支持目标设备的 Xcode 16 或更高版本。可[下载源码 ZIP](https://github.com/ZaxZhang/RoadLens/archive/refs/heads/main.zip)，或用支持 SHA-256 仓库的 Git 克隆。

```sh
git clone https://github.com/ZaxZhang/RoadLens.git
cd RoadLens
open RoadLens.xcodeproj
```

1. **模拟器体验**　选择 iOS 17 或更高版本的 iPhone 模拟器，按 ⌘R，点击「体验演示」。
2. **真机自签**　在 Signing & Capabilities 选择自己的 Team，设置唯一 Bundle Identifier，连接 iPhone 后按 ⌘R。
3. **停车校准**　实测前量取镜头离地高度，对准地平线与车道中心。详细步骤见[安装、自签和使用指南](Guide/GettingStarted.md)。

没有 Mac 时，可参考[未签名 IPA 构建说明](Guide/Build.md)。本项目不提供签名证书。

## 隐私与测试

相机画面在设备上处理，录像默认保存在 App 沙盒，不录音、不保存 GPS 轨迹。分享行程 CSV 会包含起始时间和速度统计。内置路线规划使用 Apple 地图服务。使用高德搜索会发送输入的关键词。歌单快捷方式只在设备上保存，打开后由系统交给外部 App 或网页处理。分享视频前请检查车牌、人脸和位置等信息。

在仓库根目录运行 `bash Scripts/check.sh`。Linux 和 macOS 可运行 Swift 核心测试，macOS 还会调用 Core ML 检查模型输出。请区分[算法检查记录](Guide/Checks.txt)、[应用构建](Guide/Build.md)和[真机验收](Guide/GettingStarted.md#真机验收)。

## 参与开发

- [代码结构和模型转换](Guide/Engineering.md)说明了如何从相机帧得到提醒。
- 用 iPhone 试过了？欢迎提交[真机测试记录](https://github.com/ZaxZhang/RoadLens/issues/new?template=device-test.md)，说明机型、iOS 版本和复现条件。
- [贡献指南](CONTRIBUTING.md)列出了适合首次参与的任务和测试要求。
- [反馈问题](https://github.com/ZaxZhang/RoadLens/issues/new/choose)前请移除私人录像和位置信息。涉及隐私或安全漏洞，请先看[安全报告说明](SECURITY.md)。

本项目使用 [Apache License 2.0](LICENSE)。车辆和信号灯检测模型改编自 Megvii 的 [YOLOX Tiny](https://github.com/Megvii-BaseDetection/YOLOX)，详见 [NOTICE](NOTICE) 和[上游许可证](RoadLens/Resources/YOLOX-LICENSE.txt)。

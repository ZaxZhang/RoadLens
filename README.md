<h1 align="center">路眸 · RoadLens</h1>
<p align="center">用 iPhone 记录行程，在本机识别车辆、车道线和信号灯。</p>
<p align="center">
  <a href="README.en.md">English</a>　·　<a href="Guide/GettingStarted.md">安装与校准</a>　·　<a href="Guide/Engineering.md">实现原理</a>　·　<a href="CONTRIBUTING.md">参与贡献</a>
</p>
<p align="center">
  <img src="https://img.shields.io/badge/iOS-17%2B-15283d" alt="iOS 17+">
  <img src="https://img.shields.io/badge/SwiftUI-Core%20ML-097a73" alt="SwiftUI and Core ML">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-Apache%202.0-245881" alt="Apache 2.0"></a>
  <img src="https://img.shields.io/badge/status-alpha-af5b12" alt="Alpha">
</p>

<p align="center">
  <img src="Guide/Dashboard.png" alt="模拟场景中，时速 72 公里，前车估距 24 米，3 秒参考间距 60 米，触发注意前车距离提醒" width="820">
  <br><sub>演示界面示意图，使用模拟数据。<a href="Guide/Preview.png">查看待机和演示两种状态</a></sub>
</p>

**RoadLens 是一个开源的 iPhone 行车记录与计算机视觉实验项目。** 下载工程即可使用随包提供的 Core ML 模型。想先看看提醒如何触发，可以在模拟器中选择「体验演示」，无需相机、定位或真实录像。

> [!WARNING]
> 仅用于停车或封闭场地测试。项目未经道路安全验证，可能误报或漏报，无法控制转向、油门或制动。不要依据识别结果判断能否通行或何时制动。

## 下载 iPhone 预览版

**[下载未签名 IPA（约 10 MB）](https://github.com/ZaxZhang/RoadLens/releases/download/v0.1.0-alpha.2/RoadLens-0.1.0-alpha.2-unsigned.ipa)** · [版本说明与校验值](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.1.0-alpha.2) · [SE 3 签名、安装和支架校准](Guide/SE3.md)

适用于 ARM64 iPhone，最低系统 iOS 17。请先使用自己的开发者身份签名，再安装到手机。构建与模型检查已经通过，尚未在 iPhone SE 3 和 iOS 27 上实机验证。

## 图里的 24 米和 60 米有什么区别？

图中模拟车速为 72 km/h，换算为每秒 20 米。选择 3 秒参考时距，仪表就会显示 **60 米**。场景把前车距离设成 **24 米**，因此触发提醒。

实测模式会根据相机高度、地平线和前车位置估算距离。看不清车道线或目标不稳定时，读数会显示「–」。这表示数据不足。参考间距不代表制动距离，也不能保证行车安全。

## 可以体验什么

| 功能 | 当前实现 |
| --- | --- |
| 行车记录 | 720p 无声录像，每分钟分段。可锁定当前片段，停车后回放、分享或删除。 |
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

相机画面在设备上处理，录像默认保存在 App 沙盒，不录音、不保存 GPS 轨迹。地图显示、地点搜索和路线请求使用 Apple 地图网络服务。分享视频前请检查车牌、人脸和位置等信息。

在仓库根目录运行 `bash Scripts/check.sh`。Linux 和 macOS 可运行 Swift 核心测试，macOS 还会调用 Core ML 检查模型输出。请区分[算法检查记录](Guide/Checks.txt)、[应用构建](Guide/Build.md)和[真机验收](Guide/GettingStarted.md#真机验收)。

## 参与开发

- [代码结构和模型转换](Guide/Engineering.md)说明了如何从相机帧得到提醒。
- 用 iPhone 试过了？欢迎提交[真机测试记录](https://github.com/ZaxZhang/RoadLens/issues/new?template=device-test.md)，说明机型、iOS 版本和复现条件。
- [贡献指南](CONTRIBUTING.md)列出了适合首次参与的任务和测试要求。
- [反馈问题](https://github.com/ZaxZhang/RoadLens/issues/new/choose)前请移除私人录像和位置信息。涉及隐私或安全漏洞，请先看[安全报告说明](SECURITY.md)。

本项目使用 [Apache License 2.0](LICENSE)。车辆和信号灯检测模型改编自 Megvii 的 [YOLOX Tiny](https://github.com/Megvii-BaseDetection/YOLOX)，详见 [NOTICE](NOTICE) 和[上游许可证](RoadLens/Resources/YOLOX-LICENSE.txt)。

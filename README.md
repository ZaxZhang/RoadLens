<h1 align="center">路眸 · RoadLens</h1>
<p align="center">在 iPhone 上查看当前位置、规划路线、观察路况，按需记录行程。</p>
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
  <img src="Guide/WideHome.png" alt="日间手机座舱，Apple 地图、导航、音乐与行车监测" width="820">
  <br><sub>iPhone 17 模拟器 · 使用模拟定位　<a href="Guide/Screens.md">查看日间、夜间与仪表截图</a></sub>
</p>

**RoadLens 是一个开源的 iPhone 行车记录与计算机视觉实验项目。** 下载工程即可使用随包提供的 Core ML 模型。想先看看提醒如何触发，可以在手机或模拟器上点时钟旁的「… → 体验演示」，无需相机、定位或真实录像。

> [!WARNING]
> 仅用于停车或封闭场地测试。项目未经道路安全验证，可能误报或漏报，无法控制转向、油门或制动。不要依据识别结果判断能否通行或何时制动。

## 下载 iPhone 预览版

**[下载 1.2.0-alpha.1 未签名 IPA（约 10 MB）](https://github.com/ZaxZhang/RoadLens/releases/download/v1.2.0-alpha.1/RoadLens-1.2.0-alpha.1-unsigned.ipa)** · [版本说明与校验值](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.2.0-alpha.1) · [苹果账号自签、安装和支架校准](Guide/SE3.md)

最低系统 **iOS 17**，适用于 ARM64 iPhone。安装前请用自己的开发者身份签名。升级时先导出重要录像，尽量沿用原来的账号、团队和 App 标识符。

**硬件原型 Lite**　[双面胶横屏支架 · 三件打印包](Hardware/OrbitLite/README.md)　净体积约 52.14 cm³，较原胶贴版减少约 61%。仅供试装。

**硬件原型 R1**　[Orbit 80 横屏支架 · 打印文件与装配图](Hardware/Orbit80/README.md)　圆盘底座可选胶贴或 M6 吸盘，支持俯仰调节。尚未实打或路试。

## 更新日志

<!-- release-history:start -->
| 发布时间（北京时间） | 版本 | 主要变化 |
| --- | --- | --- |
| 2026-12-30 01:09 | [v1.2.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.2.0-alpha.1) | 实时和离线分析跳过无效画面推理，加速模型输出解码并复用车辆检测框。 |
| 2026-12-29 22:50 | [v1.1.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.1.0-alpha.1) | 新增可选的车辆切入与快速接近提醒、3D 目标高亮和切入演示。 |
| 2026-12-29 22:38 | [v1.0.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.0.0-alpha.1) | 新增可选的排队前车移动提醒和模拟排队场景。专注模式在车速旁显示估算跟车时距。 |
| 2026-12-29 22:17 | [v0.9.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.9.0-alpha.1) | 新增行车事件报告、疑似急刹与可选强冲击检测，支持自动保护录像和按事件回放。 |
| 2026-12-29 21:55 | [v0.8.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.8.0-alpha.1) | 新增支架姿态、画面质量和校准稳定性检查。异常时暂停视觉提示，按温度和低电量状态调整分析频率。 |
<!-- release-history:end -->

[完整更新日志](CHANGELOG.md) · [所有版本与下载](https://github.com/ZaxZhang/RoadLens/releases)

## 3D 道路视图

点「… → 体验演示」查看模拟车辆、车道和前车距离。离线视频可对照原画、识别标注与 3D 估算。实拍监测需要在「设置 → 道路视图」单独开启。只重建部分可见目标，无法确认空白处没有障碍。

![iPhone 17 横屏 3D 跟车演示，模拟数据](Guide/World.png)

## 没有车也能测试

从「… → 离线视频分析」选择录像或从「文件」导入视频。可以连续分析、暂停、逐帧前进和拖动时间轴。彩色标注显示车道线和车辆编号。默认不估距，只有已知拍摄参数时才应开启[实验测量](Guide/GettingStarted.md#离线视频分析)。新指标仅用于回放。

**事件回看**　离线连续分析后暂停，点事件卡片即可回看前约一秒。支持疑似行人、车辆切入、红圈限速数字、红灯等候选。紫框表示疑似行人。只处理已分析的画面，不会新增实车预警。

**相机自检**　[下载 14 秒合成样片 ZIP](https://raw.githubusercontent.com/ZaxZhang/RoadLens/main/Guide/RoadLens-Check.zip)，解压后导入「离线视频分析」并连续分析。查看暗场、过曝、疑似遮挡和模糊事件。实拍时还可在「设置 → 相机自检」控制支架姿态检测。[操作说明与样片时间表](Guide/GettingStarted.md#相机自检)

## 视觉识别性能

实时监测和离线回看会先检查画面质量。画面过暗、过曝、疑似遮挡、模糊或正在恢复时会跳过车辆与信号灯模型推理，清空跟踪结果。录像仍按原设置运行，无需打开新开关。[测试方法与结果](Guide/Engineering.md#识别性能测试)

## 体验车辆切入

选择「… → 体验演示 → 切入」。在 3D 视图中，左侧车辆驶入本车道并变为橙色，随后模拟车距快速缩短。专注模式下可从「场景」进入。演示使用预设数据。

实时提醒需在设置中开启「车辆切入与快速接近（实验）」。单目估距和目标跟踪会出错，不能依靠提示决定制动或变道。

## 体验排队提醒

点「… → 体验演示 → 排队」，约 3 秒后模拟前车拉开距离，本车保持静止。专注模式下从「场景」选择「排队」。切换到「跟车」可在车速旁查看估算时距。

实拍时需在设置中开启「排队前车移动提醒（实验）」。提醒只描述前车动向，无法判断通行权。请自行观察信号灯、行人和周围车辆。

## 停车后回看行车事件

在「今日行程」选择一段行程，打开「事件回看」查看提醒时间和当时的速度。切到「急刹与冲击」可以快速找到需要复盘的片段。没有实车时，点「示例报告」体验筛选，示例不含录像。

「设置 → 行车事件」可单独开启强冲击检测。允许行车录像后，还可开启事件自动保护。两项默认关闭。手机松动、路面颠簸或定位误差都可能影响判断。

## 怎么使用手机座舱

首页使用 Apple 地图。首次点「显示我的位置」并授权后，蓝点标出当前位置。拖动地图可浏览周边，点定位箭头回到当前位置。点「外观」可快速切换日夜模式，也可以在设置里选择跟随系统。

1. **设置**　新装时录像默认关闭，从 0.3 升级会保留你的开关选择。需要行车记录时，打开「允许行车录像」，再选自动或手动。新录像会在左下角写入日期和时间。
2. **网易云**　可打开网易云音乐，或保存一个常用歌单的分享链接。在外部 App 选好音乐后返回。
3. **导航**　选 Apple 地图可在路眸里规划路线。选高德地图可将关键词交给高德搜索，在高德确认目的地并开启语音导航。路眸记住上次选择。
4. **开始监测**　停车校准后开启相机与行车提醒。专注模式将车速固定在路面画面下方，提醒置顶。可在设置中将专注模式设为默认。

这是在 iPhone 上独立运行的界面，无需连接车机，不支持原车 CarPlay 投屏。高德路线和网易云播放器不会嵌入路眸。请先完成外部 App 的操作，**监测时切换到其他 App 或锁屏会结束行程和录像**。

**车型选择**　在「设置 → 我的车辆 → 车型」选常用车型，或添加具体车款。每款车分别记住镜头高度与地平线。旧版校准保留在「通用」。换车后请停车实测并核对。

**行程统计与快捷搜索**　点「今日行程」按今天、近 7 天、近 30 天或全部查看汇总、GPS 覆盖率并导出所选 CSV。导航新增停车场、充电站、加油站、高速服务区、汽车维修和洗车搜索。

### 从 iPhone SE 到 iPhone 17

- **手持时**，竖屏即可查看今日里程、历史报告、路线和录像库。点「… → 体验演示」可选择巡航、跟车、偏离、路口、排队或切入，也可自动轮播。
- **装上支架后**，请关闭竖排方向锁定，左右横放都可以。实拍监测使用横屏，进入校准后固定方向。点「专注」可收起侧栏，保留车速与提醒。
- **画质选择**，可在设置中将默认 720p 改为 1080p。更高画质会增加耗电、发热和文件体积。SE 3 或长时间测试建议先使用 720p。摄像头无需激光雷达。

**真机反馈**　已有用户在 iPhone 17、iOS 27.2.1 上成功安装并使用升级前的版本，尚未测试巡航辅助。新版的视觉估算、相机方向、温度和实车表现仍待验证。

## 视觉校准与估速

停车校准时，按实际车道宽度设置参照值。左右车道线稳定后，应用会建议镜头高度与地平线。请对照实测值，确认后才应用。也可使用手动滑块。默认车道宽度 3.50 米，实际宽度不同会带来系统误差。

完整仪表优先显示 GPS，另列视觉估速。只有视觉值可用时会标明「视觉估算」，数据不足显示横线。**视觉估速不触发驾驶警报，不计入里程或行程速度统计。** 详见[测量原理与限制](Guide/Engineering.md)。

## 前车估距和参考间距有什么区别？

[完整仪表](Guide/Dashboard.png)的模拟车速为 72 km/h，换算为每秒 20 米。选择 3 秒参考时距，仪表就会显示 **60 米**。场景把前车距离设成 **24 米**，按当前车速走完这段距离只需 **1.2 秒**，小于 3 秒，所以触发提示。

实测模式会根据相机高度、地平线和前车位置估算距离。看不清车道线或目标不稳定时，读数会显示「–」。这表示数据不足。参考间距不代表制动距离，也不能保证行车安全。

## 可以体验什么

| 功能 | 当前实现 |
| --- | --- |
| 行车记录 | 按需开启 720p / 1080p 无声录像，每分钟分段。支持锁定当前片段、缩略图、时长、保护筛选、回放和导出。 |
| 行程报告 | 显示监测时长、有效测速时长、估算里程、平均和最高速度、提醒次数。保留最近 60 次，可关闭、删除或导出 CSV。 |
| 休息提醒 | 可选每 30、60、90 或 120 分钟提示停车休息。按监测时长计时，无法检测疲劳。 |
| 速度与时距 | GPS 车速、实验性视觉估速、可调参考时距和超速阈值。失去可靠定位时暂停驾驶提醒。 |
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

1. **模拟器体验**　选择 iOS 17 或更高版本的 iPhone 模拟器，按 ⌘R，点击「… → 体验演示」。
2. **真机自签**　在 Signing & Capabilities 选择自己的 Team，设置唯一 Bundle Identifier，连接 iPhone 后按 ⌘R。
3. **停车校准**　实测前量取镜头离地高度，对准地平线与车道中心。详细步骤见[安装、自签和使用指南](Guide/GettingStarted.md)。

没有 Mac 时，可参考[未签名 IPA 构建说明](Guide/Build.md)。本项目不提供签名证书。

## 隐私与测试

相机画面在设备上处理，录像默认保存在 App 沙盒，不录音、不保存 GPS 轨迹。分享行程 CSV 会包含起始时间和速度统计。首页地图、搜索和内置路线规划使用 Apple 地图服务。使用高德搜索会发送输入的关键词。歌单快捷方式只在设备上保存，打开后由系统交给外部 App 或网页处理。分享视频前请检查车牌、人脸和位置等信息。

在仓库根目录运行 `bash Scripts/check.sh`。Linux 和 macOS 可运行 Swift 核心测试，macOS 还会调用 Core ML 检查模型输出。请区分[算法检查记录](Guide/Checks.txt)、[应用构建](Guide/Build.md)和[真机验收](Guide/GettingStarted.md#真机验收)。

## 参与开发

- [代码结构和模型转换](Guide/Engineering.md)说明了如何从相机帧得到提醒。
- 用 iPhone 试过了？欢迎提交[真机测试记录](https://github.com/ZaxZhang/RoadLens/issues/new?template=device-test.md)，说明机型、iOS 版本和复现条件。
- [贡献指南](CONTRIBUTING.md)列出了适合首次参与的任务和测试要求。
- [反馈问题](https://github.com/ZaxZhang/RoadLens/issues/new/choose)前请移除私人录像和位置信息。涉及隐私或安全漏洞，请先看[安全报告说明](SECURITY.md)。

本项目使用 [Apache License 2.0](LICENSE)。车辆和信号灯检测模型改编自 Megvii 的 [YOLOX Tiny](https://github.com/Megvii-BaseDetection/YOLOX)，详见 [NOTICE](NOTICE) 和[上游许可证](RoadLens/Resources/YOLOX-LICENSE.txt)。

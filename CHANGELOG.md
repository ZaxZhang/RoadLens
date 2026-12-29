# 版本记录 · Changelog

## [0.2.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.2.0-alpha.1)

- 首页增加今日统计、竖屏布局和横屏双栏。仪表新增速度弧线、跟车时距和专注模式。演示可选巡航、跟车、偏离和路口。
- 支持两种横装方向，校准与监测期间固定预览、识别和录像朝向。保留 iOS 17 最低版本。
- 默认采用 720p，无声录像新增 1080p 选项。录像库增加缩略图、时长、保护筛选和容量进度。
- 支持行程报告、最近 60 次汇总、CSV 导出和定时休息提醒。GPS 中断时，间隔不计入里程和有效测速时长。
- [Xcode 26.6 构建](https://github.com/ZaxZhang/RoadLens/actions/runs/52416857587)通过 54 项核心检查和 Core ML 输出检查。构建号 3。[三款 iPhone 模拟器截图](Guide/Screens.md)来自 iOS 26.5。Swift 5 模式下相机缓冲区跨队列传递仍有 Swift 6 并发迁移警告。相机、定位、发热及 iOS 27 真机安装尚待实测。

## [0.1.0-alpha.2](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.1.0-alpha.2)

- 提供 ARM64 iPhone 未签名 IPA，构建号 2。安装前需自行签名。
- 缩减小屏横屏的校准间距，调整速度仪表，并增加 [SE 3 调试指南](Guide/SE3.md)。
- 修复 Xcode 资源组与资源构建阶段的标识符冲突，加入重复标识符检查。补全 Apple 平台的 CoreGraphics 导入。
- [Xcode 26.6](https://github.com/ZaxZhang/RoadLens/actions/runs/52346093175) 和 [Xcode 16.4](https://github.com/ZaxZhang/RoadLens/actions/runs/52343199237) 均成功构建同一份应用源码，42 项核心检查与 Core ML 输出检查通过。发布的 IPA 来自 Xcode 26.6。
- 工程当前使用 Swift 5 语言模式。定位委托和相机帧跨队列传递仍有 Swift 6 并发迁移警告。尚未验证 iOS 27 真机安装、持续发热与道路识别精度。

## 0.1.0-alpha.1

第一个公开源码预览版。支持 iOS 17 及以上版本的 iPhone，使用中文横屏界面。

- 随包提供转换后的 YOLOX Tiny 模型、相机校准、车道覆盖层和连续帧估距。
- 提供 GPS 速度、参考时距、中文语音提醒、路面箭头与疑似信号灯颜色显示。
- 支持一分钟分段的无声录像、循环清理、手动保护、分享与回放。
- 支持 Apple 地图路线比较，以及无需相机权限的模拟演示。
- 随附 Swift 核心测试、本地 IPA 打包脚本和第三方模型复现说明。

当前尚无道路安全或真机识别率验证。本版本仅供研究与受控测试。安装需要自行签名。

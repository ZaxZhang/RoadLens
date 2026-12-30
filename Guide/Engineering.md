# 从相机帧到仪表

[项目首页](../README.md) · [测试记录](Checks.txt) · [自签和校准](GettingStarted.md)

```mermaid
flowchart LR
    A[后置广角相机] --> B[视频帧队列]
    B --> C[AVAssetWriter 分段录像]
    B --> D[限频取样]
    D --> E[Core ML 目标框]
    D --> F[车道线与地面箭头]
    E --> G[连续帧确认与距离估算]
    F --> G
    H[GPS 速度] --> I[提醒规则]
    G --> I
    I --> J[SwiftUI 仪表与中文语音]
    F --> K[停车校准建议]
    F --> L[路面纹理匹配]
    L --> M[视觉估速仅供显示]
```

## 从哪里开始读代码

| 要查看的行为 | 入口 |
| --- | --- |
| 预览方向、采集画质、发热降频 | [Camera.swift](../RoadLens/Services/Camera.swift) |
| 录像写入、锁定、分段 | [Recorder.swift](../RoadLens/Services/Recorder.swift) 、[VideoStamp.swift](../RoadLens/Services/VideoStamp.swift) 和 [Storage.swift](../RoadLens/Core/Storage.swift) |
| 图像缩放、模型加载及输出检查 | [Detector.swift](../RoadLens/Services/Detector.swift) |
| 候选框、车距、GPS 和提醒优先级 | [RoadMath.swift](../RoadLens/Core/RoadMath.swift) |
| 车道线、箭头、信号灯颜色与时序 | [RoadVision.swift](../RoadLens/Core/RoadVision.swift) |
| 镜头高度建议、地平线和视觉估速 | [VisualMotion.swift](../RoadLens/Core/VisualMotion.swift) |
| 汇总、GPS 速度积分与 CSV | [Trip.swift](../RoadLens/Core/Trip.swift) |
| 自适应首页、仪表和历史 | [Home.swift](../RoadLens/Views/Home.swift)、[Instruments.swift](../RoadLens/Views/Instruments.swift)、[History.swift](../RoadLens/Views/History.swift) |
| 模拟数据、实测状态、中文语音 | [Drive.swift](../RoadLens/Services/Drive.swift) |
| 目的地搜索、路线与剩余里程 | [Route.swift](../RoadLens/Services/Route.swift) |
| 合成像素、模型输出样本、临时文件测试 | [Tests/main.swift](../Tests/main.swift) |

校准前读取窗口横屏方向，预览和采集连接应用相同的 0° 或 180° 旋转。录像和识别使用同一份正立帧。切换 720p 与 1080p 不改变模型输入尺寸。检测队列一次只处理一帧。忙碌时跳过新的分析请求，避免累积旧图像。模型不可用时可以保留车道线识别，仪表会提示车辆和信号灯检测不可用。

## 由车道几何和路面纹理估算

[VisualMotion.swift](../RoadLens/Core/VisualMotion.swift) 包含两套独立估算。单目图像没有绝对尺度，必须提供车道宽度或镜头高度等参照。目标机型无需激光雷达。

- 停车校准时，用左右边界交点估计地平线。设车道宽度为 W，画面归一化横坐标对纵坐标的左右斜率差为 D，近似高度为 W × (9/16) × cos(俯角) ÷ D。假定相机居中朝前、车道等宽、地面水平。12 帧内高度极差需小于 9 厘米、地平线极差小于画面高度的 1.4%。中断或丢线重新开始。稳定只能说明读数一致，无法排除错误的车道宽度。
- 视觉估速将路面投影到八条纵向采样带，间隔 12.5 厘米。对相邻分析帧进行亮度归一化相关匹配，屏蔽车辆区域，排除纹理过弱、重复峰或过长帧间隔。至少五条带的位移需相符，再对连续三组估计取中位数。时间差来自相机帧的显示时间戳。候选速度限 5 至 135 km/h，实际可用范围取决于帧率、视场与路面条件。
- 只保留上次采样的灰度值和近期估算结果。没有用于修正预警或行程记录的视觉速度回填。合成测试包括已知投影下每 0.2 秒平移 3 米的纹理，目标速度为 54 km/h，不能推断真实道路精度。

## 画面与支架自检

[CameraHealth.swift](../RoadLens/Core/CameraHealth.swift) 在中央区域稀疏采样亮度、方差、明暗截断比例和局部梯度。极暗、强过曝、低方差或边缘稀少时清除识别状态。连续可用画面至少 0.5 秒后恢复。暗光但纹理足够时仅提示。它不能精确区分污渍、失焦和场景本身缺少纹理。

[Drive.swift](../RoadLens/Services/Drive.swift) 仅读取校准和监测期间的 Core Motion 重力方向及旋转速率。以开始监测时的姿态为基准。偏差超过 4° 或车道消失点与标定地平线相差超过画面高度 4% 时暂时抑制视觉输出。偏差超过 9°，或超过 4° 且地平线同时不符，持续至少两秒会锁定暂停。阈值为实验参数，没有经过道路验证。

相机分析最小间隔通常为 160 毫秒，系统热状态为 fair 时 220 毫秒，低电量模式下 300 毫秒，serious 时 400 毫秒。相机录像独立写入。

## 实时分析调度

相机采样的最小间隔为高性能 95 ms、均衡 160 ms、省电 260 ms。温热时至少 220 ms，低电量时至少 300 ms，严重发热时至少 400 ms，危急时停止相机。单帧处理忙时直接跳过。面板取最近两秒有效结果，跨度不足 0.5 秒或画面失效时隐藏数值。

镜头右偏记为正。车身相对车道的偏移比例等于相机偏移比例减去镜头横移量与车道宽度之比。投影时为车道与车辆横坐标加上镜头横移量，纵向车距不变。

## 缓弯与相邻标线

PaintTrace 在已找到的左右直线及各向外一个估算车道宽的位置采样，每条候选线使用 65 个高度。按三组支持点估算二次残差，检查跨度、局部误差、左右弯曲一致性与连续两帧稳定性。两次以上分离的缺口才考虑虚线，遮挡区域不计作虚线依据。帧间隔超过 0.5 秒或画面失效时清除历史。

相机和道路坐标显示共用采样曲线。投影只保留合理距离范围内的点。没有本车道两侧支持时退回原直线视图。这不是完整的车道拓扑重建，不能识别分合流、推断车道数量或输出转向轨迹。新增合成测试覆盖正反缓弯、实虚线、遮挡、外侧标线、时序和投影，尚未量化实拍准确率。

## 行人与两轮车

[ExtendModel.py](../Scripts/ExtendModel.py) 接受 v1.4 原模型和目标文件路径两个参数。它核对原模型摘要，从已有输出张量提取 COCO 类别 0、1、3 的分数与目标存在概率相乘，追加到原八个字段之后。没有新增网络或重新训练。车辆与信号灯沿用原解码路径。

新类别按 0.50 最低分数预筛，同类框按 IoU 0.45 去重，再按连续两帧、同类别且唯一匹配确认。四帧以上且从车道外向内移动并连续两帧进入车道才考虑横穿。帧间隔超过 0.45 秒时重置。单目位置取自检测框底边，遮挡、弯道、镜头振动和本车变道均会干扰结果。

在 Linux CPU 上对 [COCO128](https://github.com/ultralytics/assets/releases/download/v0.0.0/coco128.zip) 的 128 张图片进行单帧检查，逐图对比 v1.4 原八个字段，结果一致。按同类 IoU ≥ 0.5 一对一匹配，行人 143 个预测框匹配 254 个标注中的 128 个，自行车 2 个预测框匹配 6 个标注中的 1 个，摩托车 7 个预测框匹配 5 个标注中的 5 个。未应用后续多帧确认，未测量横穿提醒。这是小规模训练集样本检查，不能代表真实道路准确率，自行车漏检尤其明显。

## 识别性能测试

使用 Scripts/DecoderBench.swift 文件头的命令运行。Swift 6.1.2，Linux x86_64，-O。合成输入包含 4620 行及 24 个高分候选。两条路径使用相同数据，每轮各执行 1000 次，交替顺序取 11 轮中位数。两次独立运行中，标量解码为 99.72、88.77 微秒/帧，SIMD 路径为 10.18、10.05 微秒/帧。非连续列使用标量回退，核心测试按顺序比对类别、置信度和检测框。

这些数值仅计模型输出解码，不含缩放、Core ML 推理、车道识别、界面和录像。新流程在有效帧上增加一次像素缓冲区读锁与释放，实际端到端收益需要真机测量。未修改权重或判定阈值。macOS 检查用连续灰帧和棋盘格验证跳过与恢复逻辑。

## 实时车辆动态提醒

TrafficWatch 复用 CarTracker、EntryWatch 和 RangeHistory。同一目标需从车道外移动至车道内，画面位置也要向内变化。前车估距在最多 1.5 秒窗口内拟合，至少 5 个样本且跨度至少 0.8 秒。估算接近速度达到 4 m/s、当前间距除以接近速度不超过 3 秒并持续至少 0.25 秒才提示。该比值假定相对速度恒定，不能预测实际碰撞。

定位过期、画面异常、车道丢失或帧间隔超过 0.45 秒时清空跟踪。同类事件记录与语音冷却 8 秒。3D 投影按当帧检测框关联目标。

## 排队前车移动

QueueWatch 要求 GPS 速度不超过 0.3 m/s、速度精度误差不超过 1 m/s、定位年龄不超过 1.6 秒。初始估距为 3 至 16 米，稳定至少 3 秒后，距离增加至少 2 米且至少 20%，检测框宽度缩小至少 10%，持续 0.5 秒后提示。相邻帧中断超过 0.55 秒或框重叠率低于 0.60 时重新建立基线。连续静止期间仅提示一次，冷却 20 秒。GPS 丢失可中断静止状态。相邻车辆替换、支架移动和漏检仍可造成误报。

## 行车事件判定

疑似急刹要求 GPS 速度精度误差不超过 1.5 m/s，起速至少 25 km/h，0.5 至 2.5 秒内降速至少 14 km/h，平均减速度至少 4 m/s²。可选强冲击检测以 40 Hz 读取含重力的加速度模长，单次达到 2.6 g 或 90 ms 内两次达到 1.8 g 触发。同类事件冷却 10 秒。阈值尚未实车标定。

报告通过片段 UUID 关联录像，使用单调时钟估算片内偏移。保护改名后仍可查找原片段。跨段测试分别覆盖 720p 分段前触发和 1080p 分段后触发。

## 道路投影

[RoadSpace](../RoadLens/Core/RoadSpace.swift) 用安装高度、水平视场角和地平线将车辆框底边投到地面，按车道线斜率估计左右边界。只接受消失点接近标定地平线、横向尺度合理的局部直线车道。对截断框、接近地平线或宽度不合理的目标隐藏模型。侧车以单帧位置显示，可能跳变。前车采用已有的连续帧估距。

[RoadWorld](../RoadLens/Views/RoadWorld.swift) 使用 SwiftUI Canvas 将三维车辆网格按深度从远到近投影到屏幕。演示用独立的合成场景和滚动标记。视图没有接入底盘传感器，坡道、弯道和不正确的标定会产生系统性误差。

## 离线事件识别

[StreetVision](../RoadLens/Services/StreetVision.swift) 以至少 0.18 秒的视频时间间隔采样，使用 Apple Vision 全身人体框和快速文字识别。人体框需连续两次重叠，限速候选需通过数字格式、红圈扇区和两次位置匹配。采样之间沿用上次结果，快速移动会使框偏离。识别失败时显示不可用。

[Observations](../RoadLens/Core/Observations.swift) 以框底中心相对车道宽度的位置判断切入。要求同一轨迹先位于边界外再进入车道，且图像横向移动方向相符。时间断开、丢线或编号变化时重置。事件时间使用视频帧时间戳，同类连续结果合并，仅存于本次回放的内存中。

## 离线回放

[VideoReview](../RoadLens/Services/VideoReview.swift) 用 AVAssetReader 按帧读取，应用原视频方向，以显示时间戳计算间隔。回放与实时相机使用不同的 Detector 实例。[Tracking](../RoadLens/Core/Tracking.swift) 以相邻帧框的 IoU 做一对一关联，重叠竞争、丢失或长间断后放弃旧编号。不能保证跨遮挡保持身份。

对同一前车最多保留 1.5 秒估距，至少 5 个样本且覆盖 0.8 秒后，按时间做线性拟合，斜率取负得到接近速度。突跳、残差过大或前车变化时停止输出。前车起步检测需人工指定本车静止，观察到近处稳定前车后才判断持续远离。算法没有车辆总线数据，无法自行确认本车静止。

## 时间戳与第三方应用

开启录像时，按每段首帧的系统时间加视频帧时间差，生成本地日期和时间。每秒更新一次 Core Text 字形缓存，由 Core Image 合成到独立的像素缓冲区，再交给 H.264 编码器。原始相机缓冲区由分析队列只读使用。录像关闭时不创建合成器，不会把标注帧送入检测模型。

[Companions.swift](../RoadLens/Core/Companions.swift)负责生成高德搜索 URI、检查网易云分享域名并区分三种录像状态。[CompanionViews.swift](../RoadLens/Views/CompanionViews.swift)处理用户主动发起的外部跳转。外部地图与音乐仅在停车首页提供，切回应用后由使用者主动开始监测。

## 四个容易混淆的数值

1. **前车估距**。以车框下边缘为接地点，根据镜头高度、地平线位置和水平视场角求地面交点。先用车道线排除邻道目标和明显不合理的宽度，再对同一候选的连续三帧取中位数。目标消失时清空估距。坡道、颠簸和镜头移动会破坏假设。
2. **参考间距**。将 km/h 除以 3.6 得到 m/s，再乘以所选时距。显示值向上取整，跟车提醒使用取整前的阈值。系统不估计相对速度或制动性能。
3. **车道偏移**。在归一化画面底部计算镜头中心到车道中心的水平差，再除以车道宽度。左侧为负，右侧为正。三帧同向达到阈值后才产生候选提醒。相机必须靠近车辆中心。
4. **跟车时距**。用前车估距除以本车速度，低于 5 km/h 或任一输入无效时不显示。它无法预测碰撞时间。

模型不直接判断信号灯颜色。程序统计灯框内符合条件的彩色像素，若多个灯框结果冲突或有框无法判定，则隐藏灯色。即使颜色一致，也无法确定该灯是否适用于本车道。

## 模型来源与复现

[RoadObjects.mlmodel](../RoadLens/Resources/RoadObjects.mlmodel) 来自 Megvii 的 [YOLOX 0.3.0](https://github.com/Megvii-BaseDetection/YOLOX/tree/0.3.0) 和官方 [YOLOX Tiny 权重](https://github.com/Megvii-BaseDetection/YOLOX/releases/download/0.1.1rc0/yolox_tiny.pth)。RoadLens 没有重新训练模型。转换保留四个框参数与小汽车、公交车、卡车、信号灯、行人、自行车、摩托车七类分数，权重以半精度存储。请保留 [NOTICE](../NOTICE) 和[原始许可证](../RoadLens/Resources/YOLOX-LICENSE.txt)。

| 接口 | 格式 |
| --- | --- |
| 输入 `image` | 640 × 352，BGR，通道值 0 至 255 |
| 输出 `predictions` | Float32，形状 1 × 4620 × 11 |
| 解码 | 步幅 8、16、32，非极大值抑制的 IoU 阈值为 0.45 |

仅在需要复现转换时准备以下文件。将上游源码解压为 `YOLOX-0.3.0/`，把权重改名为 `model.pth`，再将 [export.py](../Scripts/export.py) 和 [verify_model.py](../Scripts/verify_model.py) 放到同一工作目录。先核对权重摘要，勿加载来历不明的文件。

```text
model.pth              9de513de589ac98bb92d3bca53b5af7b9acfa9b0bacb831f7999d0f7afaee8f0
RoadObjects.mlmodel    fb4861bf912b7416f0dab513d90f2fb4fce731bb17630bbce8f4cd12508675ed
```

在 Linux 上使用 Python 3.12 和 CPU 版 PyTorch 的示例环境如下。

```sh
python3.12 -m venv .venv
. .venv/bin/activate
python -m pip install torch==2.5.1 --index-url https://download.pytorch.org/whl/cpu
python -m pip install coremltools==8.3.0 numpy==1.26.4 Pillow
python export.py
python verify_model.py RoadObjects.mlmodel
```

验证脚本读取转换后的模型结构和权重，用 PyTorch 对上游示例图进行一次计算，核对输出形状和样例车辆的峰值分数。它不能代替 Apple 运行时测试。不同转换环境可能产生不同的文件摘要。

## 资源与隐私

原始矢量素材在 [Scripts](../Scripts)。应用直接使用预渲染的 [Assets.xcassets](../RoadLens/Resources/Assets.xcassets)，常规构建无需 Node.js 或 Python。测试和演示均可使用合成数据，请勿在公开仓库中加入真实行车影像、GPS 轨迹、证书或个人签名配置。

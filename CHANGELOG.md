# 版本记录 · Changelog

## [1.45.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.45.0-alpha.1) · 2027-01-01 18:56（北京时间）

**摘要**　在离线视频的识别与标定中新增局部标线模型开关，默认关闭。

- 复核画面用紫色虚线标出实验曲线，可按住对比原画。需要基础车道初值。独立于估距、实时提醒及原有统计，不代表道路验证。
- [构建 71](https://github.com/ZaxZhang/RoadLens/actions/runs/53126746513)通过 463 项核心检查。未实车验证。

## [1.44.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.44.0-alpha.1) · 2027-01-01 18:56（北京时间）

**摘要**　模型曲线需连续两帧吻合并通过左右几何校验。

- 画面质量异常、时间跳变或相邻帧不一致时不保留候选。仅供后续回放复核。
- [构建 70](https://github.com/ZaxZhang/RoadLens/actions/runs/53126697812)通过 459 项核心检查。未实车验证。

## [1.43.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.43.0-alpha.1) · 2027-01-01 18:52（北京时间）

**摘要**　对局部标线候选做二次拟合，检查覆盖范围、离群点和缺口。

- 只在有证据的区间拟合，不外推遮挡路段。未接入实时提醒。
- [构建 69](https://github.com/ZaxZhang/RoadLens/actions/runs/53126656232)通过 455 项核心检查。未实车验证。

## [1.42.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.42.0-alpha.1) · 2027-01-01 18:51（北京时间）

**摘要**　沿车道方向提取局部图块，在车辆、行人及机盖区域之外寻找亮纹。

- 加入图像边界和遮罩检查，多个竞争峰值时保留空白。仅算法测试。
- [构建 68](https://github.com/ZaxZhang/RoadLens/actions/runs/53126562982)通过 452 项核心检查。未实车验证。

## [1.41.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.41.0-alpha.1) · 2027-01-01 18:49（北京时间）

**摘要**　增加可复现的二维标线图块训练脚本与 Swift 推理。

- 训练只使用合成图块，独立随机种子的 10000 个合成样本中命中 4831、漏检 199、误报 7、正确拒绝 4963。尚未接入画面。
- [构建 67](https://github.com/ZaxZhang/RoadLens/actions/runs/53126522766)通过 450 项核心检查。未实车验证。

## [1.40.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.40.0-alpha.1) · 2027-01-01 18:48（北京时间）

**摘要**　新增离线事件对照脚本，比较人工标注与预测时间。

- 按片段和类别一对一匹配，重复提示计入误报。合成测试不等于道路验证。
- [构建 66](https://github.com/ZaxZhang/RoadLens/actions/runs/53126478613)通过 447 项核心检查。未实车验证。

## [1.39.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.39.0-alpha.1) · 2027-01-01 18:48（北京时间）

**摘要**　支持手动分享当前片段的汇总数据。

- 仅包含统计数字和分析时间范围，不包含视频、位置、文件名或画面。
- [构建 65](https://github.com/ZaxZhang/RoadLens/actions/runs/53126434500)通过 447 项核心检查。未实车验证。

## [1.38.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.38.0-alpha.1) · 2027-01-01 18:47（北京时间）

**摘要**　统计视觉暂停帧数和最长连续暂停帧数。

- 按分析帧计算，时间跳变时断开连续计数。
- [构建 64](https://github.com/ZaxZhang/RoadLens/actions/runs/53126386493)通过 445 项核心检查。未实车验证。

## [1.37.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.37.0-alpha.1) · 2027-01-01 18:47（北京时间）

**摘要**　同一时刻同时触发跟车过近和快速接近时只保留较高级别的提醒。

- 减少同一目标语音与事件重复，保留其他类别的独立提示。
- [构建 63](https://github.com/ZaxZhang/RoadLens/actions/runs/53126343837)通过 443 项核心检查。未实车验证。

## [1.36.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.36.0-alpha.1) · 2027-01-01 18:42（北京时间）

**摘要**　前车横向漂移或测距失效时撤销排队起步提示。

- 逐帧检查前车中心、姿态及距离，关闭开关同时重置历史。
- [构建 62](https://github.com/ZaxZhang/RoadLens/actions/runs/53126296709)通过 441 项核心检查。未实车验证。

## [1.35.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.35.0-alpha.1) · 2027-01-01 18:41（北京时间）

**摘要**　实时监测忽略重复或倒序的定位采样。

- 避免旧定位覆盖更新的车速或重复写入行程。超过有效期的定位仍会失效。
- [构建 61](https://github.com/ZaxZhang/RoadLens/actions/runs/53126253025)通过 439 项核心检查。未实车验证。

## [1.34.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.34.0-alpha.1) · 2027-01-01 18:41（北京时间）

**摘要**　画面受限、模型不可用或姿态异常时，拦截残留的视觉提醒。

- 有效 GPS 超速提醒单独保留，未确认的负距离和无效速度不能触发提醒。
- [构建 60](https://github.com/ZaxZhang/RoadLens/actions/runs/53126209393)通过 436 项核心检查。未实车验证。

## [1.33.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.33.0-alpha.1) · 2027-01-01 18:41（北京时间）

**摘要**　无效时间或异常姿态读数不再参与连续稳定判定。

- 缺少传感器时仍允许原有地平线复核。异常数值会打断恢复过程。
- [构建 59](https://github.com/ZaxZhang/RoadLens/actions/runs/53126168539)通过 432 项核心检查。未实车验证。

## [1.32.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.32.0-alpha.1) · 2027-01-01 18:40（北京时间）

**摘要**　区分中央近黑遮挡与正常暗光纹理。

- 中央区域几乎全黑时暂停识别，避免两侧亮景掩盖镜头遮挡。
- [构建 58](https://github.com/ZaxZhang/RoadLens/actions/runs/53126126195)通过 428 项核心检查。未实车验证。

## [1.31.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.31.0-alpha.1) · 2027-01-01 18:38（北京时间）

**摘要**　道路中央持续大面积过曝时暂停视觉分析。

- 中央采样区超过九成像素饱和时立即拦截，沿用原有恢复等待。边缘小块亮光不单独触发。
- [构建 57](https://github.com/ZaxZhang/RoadLens/actions/runs/53126084568)通过 426 项核心检查。未实车验证。

## [1.30.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.30.0-alpha.1) · 2027-01-01 03:22（北京时间）

**摘要**　离线复核新增本段分析帧数、双侧拟合帧数、低光帧数和有效估距帧数。

- 仅统计连续分析的帧，跳转或重新开始后重置。覆盖帧数不代表识别准确率。
- [构建 56](https://github.com/ZaxZhang/RoadLens/actions/runs/53022754075)通过 424 项核心检查。未实车验证。

## [1.29.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.29.0-alpha.1) · 2027-01-01 03:21（北京时间）

**摘要**　离线复核区分基础直线、单侧拟合、双侧拟合和几何冲突。

- 只描述当前帧的标线证据，不表示已确认安全路线。
- [构建 55](https://github.com/ZaxZhang/RoadLens/actions/runs/53022669755)通过 421 项核心检查。未实车验证。

## [1.28.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.28.0-alpha.1) · 2027-01-01 03:17（北京时间）

**摘要**　曲线显示前检查共同区间的宽度、交叉和收窄情况。

- 几何冲突时不显示该对曲线。基础车道线仍可能显示为直线。
- [构建 54](https://github.com/ZaxZhang/RoadLens/actions/runs/53022609200)通过 416 项核心检查。未实车验证。

## [1.27.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.27.0-alpha.1) · 2027-01-01 03:16（北京时间）

**摘要**　单侧曲线复核改用顺序扫描，减少重复寻找同一高度的采样点。

- 保留原有连续帧、重叠长度和横向偏差要求，拒绝采样顺序异常的曲线。
- [构建 53](https://github.com/ZaxZhang/RoadLens/actions/runs/53022545400)通过 412 项核心检查。未实车验证。

## [1.26.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.26.0-alpha.1) · 2027-01-01 03:15（北京时间）

**摘要**　用近期多个距离样本复核接近速度，减少单帧距离波动导致的旧碰撞时间残留。

- 近期窗口内有足够样本时比较前后两组中位数。测距噪声大时会暂时隐藏结果。
- [构建 52](https://github.com/ZaxZhang/RoadLens/actions/runs/53022476822)通过 409 项核心检查。未实车验证。

## [1.25.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.25.0-alpha.1) · 2027-01-01 03:14（北京时间）

**摘要**　车辆中心退出本车道或相机姿态不符时，清除实时切入标记。

- 连续跟踪期间复核车道位置。提示消失不代表可以变道。
- [构建 51](https://github.com/ZaxZhang/RoadLens/actions/runs/53022415035)通过 407 项核心检查。未实车验证。

## [1.24.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.24.0-alpha.1) · 2027-01-01 03:13（北京时间）

**摘要**　切入提示增加轨迹反向检查，减少来回摆动触发的误报。

- 同时检查车辆相对车道位置及画面位置。急弯和相机抖动仍可能干扰判断。
- [构建 50](https://github.com/ZaxZhang/RoadLens/actions/runs/53022356900)通过 404 项核心检查。未实车验证。

## [1.23.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.23.0-alpha.1) · 2027-01-01 03:13（北京时间）

**摘要**　夜间回放过滤增强画面里嵌套在同一车辆内的重复候选。

- 优先保留原图中的车辆和得分更高的增强候选。严重遮挡时仍可能漏掉远车。
- [构建 49](https://github.com/ZaxZhang/RoadLens/actions/runs/53022300369)通过 402 项核心检查。未实车验证。

## [1.22.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.22.0-alpha.1) · 2027-01-01 03:11（北京时间）

**摘要**　识别机盖前复核暗区深度，避免窄阴影被当作机盖。

- 要求边缘下方不同深度都有亮度落差。反光强烈时仍可能无法定位机盖。
- [构建 48](https://github.com/ZaxZhang/RoadLens/actions/runs/53022241521)通过 399 项核心检查。未实车验证。

## [1.21.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.21.0-alpha.1) · 2026-12-31 12:38（北京时间）

**摘要**　实时画面在单侧标线连续稳定时显示该侧虚线，另一侧留空，暂停车道填色。

- 打开「设置 → 道路视图 → 缓弯与相邻标线（实验）」。单侧曲线只用于相机画面，不参与估距、偏离提醒或 3D 投影。在同一段 45 帧视频上复用缓存检测结果，双侧稳定仍为 2 帧，另有 13 帧通过单侧校验。其余 30 帧未通过曲线校验，可能仍显示直线。样片未标注真实边界，无法由此计算准确率。
- [构建 47](https://github.com/ZaxZhang/RoadLens/actions/runs/52901743624)通过 397 项核心检查。未实车验证。

## [1.20.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.20.0-alpha.1) · 2026-12-31 11:18（北京时间）

**摘要**　实时画面新增可选的前车左右横移标记，优先显示已有切入和接近提示。

- 设置中打开「前车横移标记（仅画面，实验）」。默认关闭，需有效定位、时速至少 15 公里、车道和车辆连续可见。仅作画面标记，不触发语音。回放在同一段 87 帧样片中模拟 11 个起点，各删除 1 或 2 帧目标框，22 次均恢复编号及左移提示。删除 3 帧时均未恢复。该结果不代表道路准确率。

- [构建 46](https://github.com/ZaxZhang/RoadLens/actions/runs/52891610883)通过 392 项核心检查。未实车验证。

## [1.19.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.19.0-alpha.1) · 2026-12-31 11:17（北京时间）

**摘要**　前车距离近期停止缩短时，暂时隐藏旧趋势推算的接近速度和碰撞时间。

- 长窗口估计接近速度超过 1.5 米每秒时，用最近 0.30 至 0.55 秒内的距离变化复核。测距噪声仍可能导致显示中断。

- [构建 45](https://github.com/ZaxZhang/RoadLens/actions/runs/52891497328)通过 388 项核心检查。未实车验证。

## [1.18.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.18.0-alpha.1) · 2026-12-31 11:15（北京时间）

**摘要**　地平线候选相互冲突或安装参数持续漂移时，暂停给出标定建议。

- 检查连续 12 帧的变化，回放失去有效证据时清除旧建议。仍需核对镜头高度和视场角。

- [构建 44](https://github.com/ZaxZhang/RoadLens/actions/runs/52891245794)通过 385 项核心检查。未实车验证。

## [1.17.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.17.0-alpha.1) · 2026-12-31 11:14（北京时间）

**摘要**　实时缓弯显示增加密集采样补查，恢复相邻标线的淡色显示。

- 可在设置中打开「缓弯与相邻标线（实验）」。补查结果经过遮罩和连续帧校验，仅用于显示，不改变估距。
- 在一段 3 秒弯道视频的 45 帧图像上复用缓存的模型输出，38 帧具有车道初值且画质正常。通过双侧连续显示校验的帧数从 0 增至 2，仍频繁断线。未标注真实边界，无法据此计算准确率。
- [构建 43](https://github.com/ZaxZhang/RoadLens/actions/runs/52891121247)通过 381 项核心检查。未实车验证。

## [1.16.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.16.0-alpha.1) · 2026-12-31 11:13（北京时间）

**摘要**　回放遇到单帧标线丢失时短暂保留横移历史，前车回正后清除提示。

- 仅在画质正常、车辆持续可见且间隔不超过 150 毫秒时保留历史。车道缺失期间不产生新提示。

- [构建 42](https://github.com/ZaxZhang/RoadLens/actions/runs/52891001806)通过 378 项核心检查。未实车验证。

## [1.15.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.15.0-alpha.1) · 2026-12-31 11:12（北京时间）

**摘要**　回放恢复车辆编号前，检查运动方向和附近车辆的预测位置，减少串车。

- 目标运动反向或多个预测位置相近时放弃恢复。短时漏检期间不画预测框，也不拿预测位置估距。

- [构建 41](https://github.com/ZaxZhang/RoadLens/actions/runs/52890900410)通过 374 项核心检查。未实车验证。

## [1.14.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.14.0-alpha.1) · 2026-12-31 10:17（北京时间）

**摘要**　回放在短暂漏检后尝试恢复车辆编号和横移历史，漏检时不画预测框。

- [构建 40](https://github.com/ZaxZhang/RoadLens/actions/runs/52884515191)通过 371 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.13.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.13.0-alpha.1) · 2026-12-31 09:40（北京时间）

**摘要**　离线回放支持 A–B 循环分析，暂停后按住看同帧原画，松手恢复。

- [构建 39](https://github.com/ZaxZhang/RoadLens/actions/runs/52800944135)通过 361 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.12.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.12.0-alpha.1) · 2026-12-31 01:16（北京时间）

**摘要**　点击回放事件，从前 2 秒重建追踪并自动停在记录帧，提示是否再次识别。

- [构建 38](https://github.com/ZaxZhang/RoadLens/actions/runs/52797713141)通过 352 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.11.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.11.0-alpha.1) · 2026-12-31 00:46（北京时间）

**摘要**　实时与回放改用车底短弧和半透明车道，回放新增全屏，检测框移至「复核」。

- [构建 37](https://github.com/ZaxZhang/RoadLens/actions/runs/52790654857)通过 346 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.10.1-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.10.1-alpha.1) · 2026-12-31 00:12（北京时间）

**摘要**　回放支持单侧标线独立拟合，加密采样并用多点复核双排虚线。

- [构建 36](https://github.com/ZaxZhang/RoadLens/actions/runs/52787451514)通过 340 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.10.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.10.0-alpha.1) · 2026-12-30 23:20（北京时间）

**摘要**　回放新增前车横移提示与弯道标线拟合，实时巡航增加机盖误框复核。

- [构建 35](https://github.com/ZaxZhang/RoadLens/actions/runs/52777484604)通过 333 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.9.2-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.9.2-alpha.1) · 2026-12-30 22:28（北京时间）

**摘要**　回放连续检查机盖边界，过滤部分将路面和机盖一起框成车辆的误报。

- [构建 33](https://github.com/ZaxZhang/RoadLens/actions/runs/52768851753)通过 318 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.9.1-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.9.1-alpha.1) · 2026-12-30 21:56（北京时间）

**摘要**　未标定回放增加车道线位置复核，减少并排车辆经过时的标线跳动。

- [构建 32](https://github.com/ZaxZhang/RoadLens/actions/runs/52763447330)通过 309 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.9.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.9.0-alpha.1) · 2026-12-30 21:29（北京时间）

**摘要**　实时巡航可选 YOLOX M，性能面板显示当前模型，持续延迟或过热时退回 Tiny。

- [构建 31](https://github.com/ZaxZhang/RoadLens/actions/runs/52758634661)通过 304 项核心检查。夜间仍有连续漏检，未实车验证。

## [1.8.5-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.8.5-alpha.1) · 2026-12-30 21:12（北京时间）

**摘要**　接收 GPS 速度时拒绝采集时间超过 1.6 秒的数据。

- [构建 30](https://github.com/ZaxZhang/RoadLens/actions/runs/52754230132)通过 296 项核心检查。

## [1.8.4-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.8.4-alpha.1) · 2026-12-30 18:17（北京时间）

**摘要**　实时结果过期检查包含相机排队时间，行程总结和 CSV 增加三项视觉时长。

- [构建 29](https://github.com/ZaxZhang/RoadLens/actions/runs/52728432543)通过 292 项核心检查。未实车验证，时长不代表识别准确率。

## [1.8.3-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.8.3-alpha.1) · 2026-12-30 18:02（北京时间）

**摘要**　增强回放可选大车漏检复核，蓝色虚框仅供人工查看。

- [构建 28](https://github.com/ZaxZhang/RoadLens/actions/runs/52725961497)通过 284 项核心检查。实时识别与预警门槛未变，未实车验证。

## [1.8.2-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.8.2-alpha.1) · 2026-12-30 17:47（北京时间）

**摘要**　视频回放新增局部标线候选和前车估距像素敏感度。

- [构建 27](https://github.com/ZaxZhang/RoadLens/actions/runs/52722938066)通过 275 项核心检查。未改变实时预警，未实车验证。

## [1.8.1-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.8.1-alpha.1) · 2026-12-30 17:18（北京时间）

**摘要**　前车切换时重建测距记录，回放显示确认进度，接近趋势失效时撤销旧提醒。

- [构建 26](https://github.com/ZaxZhang/RoadLens/actions/runs/52718440651)通过 268 项核心检查。重新确认可能延迟提醒，未实车验证。

## [1.8.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.8.0-alpha.1) · 2026-12-30 17:05（北京时间）

**摘要**　回放默认切换到 YOLOX M，实时保留 Tiny，增加过期和异常视觉数据清理。

- 回放可手动切换模型。暗光时暂停实时视觉估算和提醒，独立 GPS 功能保留。
- [构建 25](https://github.com/ZaxZhang/RoadLens/actions/runs/52716932268)通过 260 项核心检查。未实车验证，仍会误检和漏检。

## [1.7.3-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.7.3-alpha.1) · 2026-12-30 16:52（北京时间）

**摘要**　回放增加多帧地平线建议和可选的侧方成排亮点标注。

- 采用建议需要手动确认，不自动开启估距。夜间货车仍可能漏检。
- [构建 24](https://github.com/ZaxZhang/RoadLens/actions/runs/52715023196)通过 251 项核心检查。未实车验证。

## [1.7.2-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.7.2-alpha.1) · 2026-12-30 16:27（北京时间）

**摘要**　增加回放弱光车辆复检、弱对比标线网络、机位一致性检查和有效片段位移。

- 黄色虚框只供复核。视觉测速增加双时间间隔校验。车辆模型权重未变。
- [构建 23](https://github.com/ZaxZhang/RoadLens/actions/runs/52710969445)通过 245 项核心检查。未实车验证。

## [1.7.1-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.7.1-alpha.1) · 2026-12-30 15:20（北京时间）

**摘要**　过滤疑似引擎盖宽框，增加回放道路下沿、单侧标线候选、标定建议和本车视觉估速。

- 修正高帧率回放测速的采样间隔。单侧标线不参与估距。
- [构建 22](https://github.com/ZaxZhang/RoadLens/actions/runs/52701167596)通过 239 项核心检查。未实车验证，近车可能漏检。

## [1.7.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.7.0-alpha.1) · 2026-12-30 14:13（北京时间）

**摘要**　新增三级风险提醒、持续快速接近时的 TTC 估算、语音优先级和风险时间轴。

- 支持无车风险演示与示例报告，旧行程保留原有事件。
- [构建 21](https://github.com/ZaxZhang/RoadLens/actions/runs/52691853412)通过 233 项核心检查。分级阈值未实车验证。

## [1.6.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.6.0-alpha.1) · 2026-12-30 12:37（北京时间）

**摘要**　新增缓弯、相邻标线和虚实线实验显示，以及 3D 弯道演示。

- 调整小屏演示菜单，车距标签避开行人和两轮车图标。原有提醒算法保持不变。
- [构建 20](https://github.com/ZaxZhang/RoadLens/actions/runs/52679483654)通过 221 项核心检查。未实车验证。

## [1.5.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.5.0-alpha.1) · 2026-12-30 12:26（北京时间）

**摘要**　新增可选的行人、自行车和摩托车标记，以及疑似横穿提醒和 3D 演示。

- 使用原有模型权重，实拍功能默认关闭。不能判断动力类型和通行权。
- [构建 19](https://github.com/ZaxZhang/RoadLens/actions/runs/52677888400)通过 211 项核心检查。未实车验证。

## [1.4.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.4.0-alpha.1) · 2026-12-30 10:28（北京时间）

**摘要**　首页新增大地图、路线预计到达时刻和歌单直达。专注模式支持收起控制栏。

- 布局选择保存在本机。网易云播放仍由外部应用或网页处理。
- [构建 18](https://github.com/ZaxZhang/RoadLens/actions/runs/52654802551)通过 202 项核心检查。[模拟器检查](https://github.com/ZaxZhang/RoadLens/actions/runs/52655959773)。未实车验证。

## [1.3.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.3.0-alpha.1) · 2026-12-30 08:24（北京时间）

**摘要**　新增分析性能档位、帧率与延迟面板、分车型镜头横移补偿，细化近处 3D 车辆。

- 首页菜单可切换档位，系统热状态和低电量限制优先。性能面板默认隐藏。
- [构建 17](https://github.com/ZaxZhang/RoadLens/actions/runs/52644375706)通过 202 项核心检查。未真机测速或实车验证。

## [1.2.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.2.0-alpha.1) · 2026-12-30 01:09（北京时间）

**摘要**　实时和离线分析跳过无效画面推理，加速模型输出解码并复用车辆检测框。

- 保留模型权重和识别阈值。新增可重复的合成解码基准，尚未测量真机帧率或功耗。
- [构建 16](https://github.com/ZaxZhang/RoadLens/actions/runs/52570203244)通过 187 项核心检查。未实车验证。

## [1.1.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.1.0-alpha.1) · 2026-12-29 22:50（北京时间）

**摘要**　新增可选的车辆切入与快速接近提醒、3D 目标高亮和切入演示。

- 支持中文语音和行程事件记录。实时提醒默认关闭。
- [构建 15](https://github.com/ZaxZhang/RoadLens/actions/runs/52544092118)通过 184 项核心检查。未实车验证。

## [1.0.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.0.0-alpha.1) · 2026-12-29 22:38（北京时间）

**摘要**　新增可选的排队前车移动提醒和模拟排队场景。专注模式在车速旁显示估算跟车时距。

- 支持中文播报和行程事件记录。默认关闭，检测到信号灯时暂停。提示不代表可以通行。
- [构建 14](https://github.com/ZaxZhang/RoadLens/actions/runs/52542126389)通过 175 项核心检查。未实车验证。

## [0.9.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.9.0-alpha.1) · 2026-12-29 22:17（北京时间）

**摘要**　新增行车事件报告、疑似急刹与可选强冲击检测，支持自动保护录像和按事件回放。

- 新增示例报告和事件筛选。强冲击检测与录像自动保护默认关闭。
- [构建 13](https://github.com/ZaxZhang/RoadLens/actions/runs/52537752184)通过 166 项核心检查和录像分段测试。未实车验证。

## [0.8.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.8.0-alpha.1) · 2026-12-29 21:55（北京时间）

**摘要**　新增支架姿态、画面质量和校准稳定性检查。异常时暂停视觉提示，按温度和低电量状态调整分析频率。

- 停车校准显示倾角和双线稳定情况。持续姿态异常可触发停车复核。姿态检测可在设置关闭。
- 离线视频支持暗场、过曝、遮挡和模糊事件。[合成测试样片](Guide/RoadLens-Check.zip)可用于检查界面和恢复流程。
- [构建 12](https://github.com/ZaxZhang/RoadLens/actions/runs/52534685836)通过 153 项核心检查。未实车验证。

## [0.7.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.7.0-alpha.1) · 2026-12-29 21:46（北京时间）

**摘要**　离线分析新增疑似行人、车辆切入和红圈限速牌识别。可点事件卡片回看前一秒，3D 距离标签自动避让。

- 事件列表最多保留最近 100 条，仅供本次复盘，不触发实时驾驶警报。
- [构建 11](https://github.com/ZaxZhang/RoadLens/actions/runs/52532954595)通过 131 项核心检查。未实车验证。

## [0.6.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.6.0-alpha.1) · 2026-12-29 21:31（北京时间）

**摘要**　新增 3D 道路视图。演示默认开启，离线分析可切换原画、标注与 3D，实拍监测可在设置中单独开启。

- 仪表与专注模式支持日夜配色、车辆位置、车道线和前车距离显示。投影条件不足时回到原画或标注。未增加车辆控制功能。
- [构建 10](https://github.com/ZaxZhang/RoadLens/actions/runs/52529637869)通过 119 项核心检查。[界面示例](Guide/Screens.md)使用模拟数据。未实车验证。

## [0.5.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.5.0-alpha.1) · 2026-12-29 21:17（北京时间）

**摘要**　支持导入行车视频逐帧分析，显示车辆追踪编号、车道线和实验性接近速度、预计碰撞时间。

- 从「…」或录像库进入，支持暂停、跳转、连续分析与隐藏标注。视频在本机处理。
- 已标定的 16:9 横屏视频可查看运动趋势。本车静止片段可检查疑似前车起步。仅限回放，未用于实时预警。
- [构建 9](https://github.com/ZaxZhang/RoadLens/actions/runs/52528211109)通过 111 项核心检查。未实车验证。

## [0.4.0-alpha.3](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.4.0-alpha.3) · 2026-12-29 20:09（北京时间）

**摘要**　新增行程分时段统计、GPS 覆盖率、按范围导出 CSV 和六个导航快捷搜索。

- 点「今日行程」可查看今天、近 7 天、近 30 天或全部已保存记录。清空历史仅在全部视图提供。
- Apple 地图与高德均支持搜索停车场、充电站、加油站、高速服务区、汽车维修和洗车。
- [构建 8](https://github.com/ZaxZhang/RoadLens/actions/runs/52516428535)通过 103 项核心检查。未实车验证。

## [0.4.0-alpha.2](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.4.0-alpha.2) · 2026-12-29 19:47（北京时间）

**摘要**　设置新增车型选择，可添加具体车款，每款车分别保存镜头高度与地平线。

- 在「设置 → 我的车辆 → 车型」选择常用车型或添加车款。停车校准页显示当前选择。旧版校准保留在「通用」。
- 换车请停车核对实际安装位置。车道宽度、预警和录像设置仍然共用。
- [构建 7](https://github.com/ZaxZhang/RoadLens/actions/runs/52513074033)通过 95 项核心检查，含旧版升级、车型切换与删除。尚未实车验证。

## [0.4.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.4.0-alpha.1) · 2026-12-29 16:36（北京时间）

**摘要**　首页改为 Apple 地图和当前位置，演示移入「…」。新增日夜主题、镜头高度校准建议和实验性视觉估速。

- 重排横竖屏座舱、应用快捷栏和行车仪表。支持跟随系统，日间与夜间可一键切换。首次点「显示我的位置」授权，定位箭头可重新居中。
- 调整车道宽度后，停车校准可根据连续稳定的车道线给出镜头高度和地平线建议。使用前需手动核对。视觉估速采用路面纹理位移，仅用于显示。GPS 不可靠时继续暂停驾驶警报，不用视觉值回填里程。
- [构建号 6](https://github.com/ZaxZhang/RoadLens/actions/runs/52482479313)通过 87 项核心检查、Core ML 和两种画质的时间戳录像检查。[界面示例](Guide/Screens.md)。
- 收到升级前版本在 iPhone 17、iOS 27.2.1 上安装成功并可使用基本功能的反馈。未测试巡航辅助。新版实机兼容性与视觉精度仍待验证。

## [0.3.0-alpha.2](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.3.0-alpha.2) · 2026-12-29 15:11（北京时间）

**摘要**　新增手机座舱和专注车速显示，支持高德搜索与网易云歌单。录像默认关闭，开启后视频带时间戳。

- 新增手机座舱首页和默认专注模式选项。专注界面把车速放在路面下方，顶部保留提醒，可在演示中切换。
- 导航支持 Apple 地图内置规划或外部高德关键词搜索。新增网易云音乐入口和本机保存的歌单快捷方式。第三方 App 的路线或播放状态不会被读取。
- **录像默认关闭，包括从旧版本升级。** 开启后可以选自动或手动。新录像将本地时间写入画面，位于左下角，分享后仍然可见。
- 增加高德 URI、网易云分享链接和录像策略测试，以及在 macOS 实际编码和解码 720p、1080p 时间戳录像的测试。构建号 5。修正时钟的分钟补零，覆盖 07:02 和午夜两个测试用例。
- [真机包构建](https://github.com/ZaxZhang/RoadLens/actions/runs/52469782286) · [模拟器检查](https://github.com/ZaxZhang/RoadLens/actions/runs/52463459860) · [界面截图](Guide/Screens.md)。iOS 27 实机安装、第三方应用联动和长时间录像仍待验证。

## [0.2.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.2.0-alpha.1) · 2026-12-29 08:44（北京时间）

**摘要**　适配 iPhone 17 和左右横装，新增 1080p 录像、行程报告、CSV 导出与休息提醒。

- 首页增加今日统计、竖屏布局和横屏双栏。仪表新增速度弧线、跟车时距和专注模式。演示可选巡航、跟车、偏离和路口。
- 支持两种横装方向，校准与监测期间固定预览、识别和录像朝向。保留 iOS 17 最低版本。
- 默认采用 720p，无声录像新增 1080p 选项。录像库增加缩略图、时长、保护筛选和容量进度。
- 支持行程报告、最近 60 次汇总、CSV 导出和定时休息提醒。GPS 中断时，间隔不计入里程和有效测速时长。
- [Xcode 26.6 构建](https://github.com/ZaxZhang/RoadLens/actions/runs/52416857587)通过 54 项核心检查和 Core ML 输出检查。构建号 3。[三款 iPhone 模拟器截图](Guide/Screens.md)来自 iOS 26.5。Swift 5 模式下相机缓冲区跨队列传递仍有 Swift 6 并发迁移警告。相机、定位、发热及 iOS 27 真机安装尚待实测。

## [0.1.0-alpha.2](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.1.0-alpha.2) · 2026-12-29 01:38（北京时间）

**摘要**　首次提供可自签的 IPA，优化 SE 3 小屏仪表和校准界面，修复 Xcode 构建问题。

- 提供 ARM64 iPhone 未签名 IPA，构建号 2。安装前需自行签名。
- 缩减小屏横屏的校准间距，调整速度仪表，并增加 [SE 3 调试指南](Guide/SE3.md)。
- 修复 Xcode 资源组与资源构建阶段的标识符冲突，加入重复标识符检查。补全 Apple 平台的 CoreGraphics 导入。
- [Xcode 26.6](https://github.com/ZaxZhang/RoadLens/actions/runs/52346093175) 和 [Xcode 16.4](https://github.com/ZaxZhang/RoadLens/actions/runs/52343199237) 均成功构建同一份应用源码，42 项核心检查与 Core ML 输出检查通过。发布的 IPA 来自 Xcode 26.6。
- 工程当前使用 Swift 5 语言模式。定位委托和相机帧跨队列传递仍有 Swift 6 并发迁移警告。尚未验证 iOS 27 真机安装、持续发热与道路识别精度。

## [0.1.0-alpha.1](https://github.com/ZaxZhang/RoadLens/releases/tag/v0.1.0-alpha.1) · 2026-12-29 00:43（北京时间）

**摘要**　首次开源，支持 GPS 车速、前车估距、车道与信号灯提醒、循环录像和 Apple 地图路线比较。

第一个公开源码预览版。支持 iOS 17 及以上版本的 iPhone，使用中文横屏界面。

- 随包提供转换后的 YOLOX Tiny 模型、相机校准、车道覆盖层和连续帧估距。
- 提供 GPS 速度、参考时距、中文语音提醒、路面箭头与疑似信号灯颜色显示。
- 支持一分钟分段的无声录像、循环清理、手动保护、分享与回放。
- 支持 Apple 地图路线比较，以及无需相机权限的模拟演示。
- 随附 Swift 核心测试、本地 IPA 打包脚本和第三方模型复现说明。

当前尚无道路安全或真机识别率验证。本版本仅供研究与受控测试。安装需要自行签名。

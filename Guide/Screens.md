# 路眸 1.4 · 道路视图与地图座舱

[下载预览版](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.12.0-alpha.1) · [自签与安装](SE3.md) · [查看使用指南](GettingStarted.md)

## 1.4 座舱

来自[构建 18 模拟器任务](https://github.com/ZaxZhang/RoadLens/actions/runs/52655959773)的 iPhone 17。使用模拟位置、示例歌单和演示车速。三款设备共生成 24 张截图，任务上传截图后超时，GitHub 显示已取消。

![歌单快捷入口](Cockpit-landscape.jpg)

![展开地图](Cockpit-expanded.jpg)

![收起控制栏后的专注模式](Cockpit-minimal.jpg)

## 3D 模拟跟车

来自[构建 10 的 iPhone 17 模拟器](https://github.com/ZaxZhang/RoadLens/actions/runs/52529638284)。以下两图均使用模拟数据。

![日间仪表](World.png)

![夜间专注](WorldFocus.png)

## 旧版界面对照

截图来自构建 6 的 [iPhone 17 模拟器](https://github.com/ZaxZhang/RoadLens/actions/runs/52479421430)。地图使用上海陆家嘴附近的模拟位置。仪表中的车速、距离和提醒均为模拟数据，截图仅展示界面。

## 日间首页

导航、录像、外观和设置分列在左侧快捷栏。点搜索框可以选目的地，拖动地图后点右上角的定位箭头回到当前位置。点右侧的今日行程可查看历史记录。

![iPhone 17 日间地图首页](WideHome.png)

## 夜间首页

点快捷栏里的「外观」可立即切换日夜主题。若希望每天随手机自动切换，在时钟旁的「…」中选「跟随系统」。

![iPhone 17 夜间地图首页](NightHome.png)

## 竖屏与演示入口

无需支架或汽车。点时钟旁的「… → 体验演示」，再选「跟车」即可查看右图。演示无需相机或定位权限，退出后不会写入行程记录。

<p align="center">
  <img src="Preview.png" width="43%" alt="iPhone 17 竖屏首页与底部快捷栏">
  <img src="PortraitDemo.png" width="43%" alt="iPhone 17 竖屏模拟跟车，车速与距离显示在上方">
</p>

## 完整仪表

模拟车速 72 km/h，等于每秒 20 米。前车相距 24 米，跟车时距约为 1.2 秒，低于设定的 3 秒，仪表会显示提醒。

![iPhone 17 横屏跟车演示](Dashboard.png)

## 夜间专注模式

车速固定在道路画面下方，顶部保留提醒。左下角可以切回仪表，演示中还可切换模拟场景。进入「设置 → 座舱与外观」可将专注模式设为默认。

![iPhone 17 专注模式模拟跟车](Focus.png)

## iPhone SE（第 3 代）

[小屏模拟器检查](https://github.com/ZaxZhang/RoadLens/actions/runs/52482479408)包含横竖屏首页、演示和专注模式。

![iPhone SE 3 地图首页](SE3-Home.png)

![iPhone SE 3 专注模式](SE3-Demo.png)

<details>
<summary>旧版对照 · iPhone 17 Pro Max</summary>

下图来自 [0.3 系列构建 4](https://github.com/ZaxZhang/RoadLens/actions/runs/52463459860)，仅用于对比之前的仪表排版。

![0.3 系列 iPhone 17 Pro Max 横屏仪表](MaxDemo.png)
</details>

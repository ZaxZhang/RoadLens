<h1 align="center">RoadLens · 路眸</h1>
<p align="center">An open source iPhone dashcam with on-device vehicle, lane and signal detection.</p>
<p align="center"><a href="README.md">简体中文</a> · <a href="README.md#更新日志">Release history</a> · <a href="Guide/Build.md">Build guide (中文)</a> · <a href="CONTRIBUTING.md">Contributing</a> · <a href="LICENSE">Apache 2.0</a></p>

<p align="center">
  <img src="Guide/Cockpit-landscape.jpg" width="820" alt="Apple Maps home screen in day mode with simulated location">
  <br><sub>iPhone 17 simulator with a simulated location · <a href="Guide/Screens.md">Portrait and landscape screenshots</a> · Simplified Chinese UI and voice</sub>
</p>

> [!WARNING]
> Use only while parked or in a controlled test area. RoadLens has no vehicle controls and has not been validated for road safety. Detections can be wrong or missing. Never use the app to decide whether to proceed or brake.

## Download

**[Unsigned iPhone IPA](https://github.com/ZaxZhang/RoadLens/releases/download/v1.45.0-alpha.1/RoadLens-1.45.0-alpha.1-unsigned.ipa)** · [Release notes and checksum](https://github.com/ZaxZhang/RoadLens/releases/tag/v1.45.0-alpha.1)

Open the analysis details during offline review to inspect the lane evidence and counts of processed, paired, dim and ranged frames. Seeking or looping resets these counts. Coverage does not measure accuracy.

Offline review now offers an optional local paint classifier. Purple dashed curves require a baseline lane estimate and consecutive matching frames. The model was trained on synthetic patches only. It never feeds live warnings, ranging or steering.

Optional live lateral markers require fresh location data, at least 15 km/h and continuous vehicle and lane observations. They do not trigger audio alerts. Curved paint is a separate display option. A single confirmed curve appears dashed without lane shading. This visual cue does not indicate permission to change lanes. Neither feature has been validated on the road.

The arm64 build targets iOS 17 or later. Sign it with your own developer identity before installation. The dashboard adapts to available screen space, including devices with a Dynamic Island and smaller iPhones. Camera operation, GPS, thermal behavior and iOS 27 installation still need physical device testing.

Version 1.7 alpha supports portrait and landscape for the home screen, routes, recordings and demo. Monitoring requires landscape. Disable Portrait Orientation Lock before mounting, then choose either side. Orientation stays fixed during calibration and monitoring.

A user reported successful installation of an earlier build on iPhone 17 with iOS 27.2.1. They have not tested the monitoring features in a vehicle. The new build needs separate hardware testing.

## Phone dashboard

The home screen uses Apple Maps. Tap **显示我的位置** to grant foreground location access, then use the arrow to recenter. Select a day, night or system appearance under **设置**. The demo now lives under **… → 体验演示**.

The calibration screen suggests camera height and horizon from stable lane markings and a supplied lane width (default 3.50 m). Verify the values while parked. Visual speed uses ground texture shifts between frames. Its estimate is for display only. Alerts, distance traveled and logged speeds still require GPS.

The iPhone screen hosts the dashboard. It does not project to a CarPlay head unit. Choose **专注** to put the speed readout below the road view and alerts at the top. **仪表** restores the instrument panel.

Apple Maps supports in-app routing. AMap opens a keyword search in the separate AMap app. The NetEase Cloud Music shortcut opens the app or a saved share link. Choose music and start external voice navigation before monitoring. Leaving RoadLens during monitoring ends the session. No external playback controls or route data are imported.

Under **设置 → 我的车辆 → 车型**, select a body style or add a named car. Camera height and horizon are stored separately for each selection. Previous settings stay under 通用. Check the mount while parked before every use.

Tap 今日行程 to filter saved trips by local start date and export matching CSV rows. The navigation screen offers six shortcuts for parking, charging, fuel, highway rest areas, repair and car washes.

## 3D road view

Try **… → 体验演示** for simulated traffic. Use the full-screen control in offline review. Switch between raw video, cockpit, calibrated 3D and inspection with numbered boxes. Experimental live 3D is off by default under 设置 → 道路视图. Unreliable lane geometry triggers a camera fallback. The visualization approximates a flat, straight road with partial detections. Empty space does not imply clearance.

## Offline video review

Select **… → 离线视频分析** to review a local recording or import a video from Files. Step through decoded frames, seek or run continuous inference. Track IDs are temporary. Experimental closing speed and TTC require calibrated 16:9 footage. These estimates are confined to offline review and never trigger live alerts.

### Short detection gaps in replay

Replay can reconnect a unique vehicle match after one or two missed frames within 150 ms. No box or lateral cue is synthesized while the car is missing. Identity can still be wrong. Live tracking is unchanged.

### A–B review

Pause and hold the picture to compare the original frame with its overlay. Set A, move forward, pause at B and choose loop. Each pass rebuilds tracking. Exit the loop to resume normal event logging.

### Offline event review

Pause analysis and tap an event to rebuild tracking from two seconds earlier and pause at the first frame at or after the recorded timestamp. The local timeline retains up to 100 recent observations until the session ends. Purple boxes indicate possible pedestrians. Cut-ins and red-ring sign numbers are tentative. These offline observations do not set a speed limit or trigger live alerts.

### Camera checks

Extract the [synthetic test clip](Guide/RoadLens-Check.zip) and import it into offline review. It covers darkness, overexposure, a flat field, lack of detail and recovery. During camera use the app compares gravity and rotation with lane geometry. This is an experimental check, sensitive to road grade and unable to reliably detect translation or yaw. Motion samples stay in memory. Disable motion checks under 设置 → 相机自检.

## Expanded map and minimal focus

Tap the diagonal arrows to expand or restore the map. The home music card opens a saved NetEase playlist externally. The list icon manages the shortcut. Collapse the Focus controls with the down arrow and restore them with the ellipsis. Warnings, speed, exit and clip protection during recording remain available.

## Analysis modes and camera position

Choose Auto, Performance, Balanced or Economy from the home menu. Settings can show live analysis throughput, average latency and iOS thermal state. These readings exclude demo scenes and recording FPS. Enter the measured lateral lens displacement per vehicle to adjust lane-edge cues and the 3D projection. Positive values mean right when facing forward.

## Trip vision coverage

Trip details now show time with usable visual results, paired lanes and a confirmed lead range. These durations overlap. They do not measure accuracy. CSV exports append vision_s, paired_lanes_s and lead_range_s in seconds, blank for older trips.

## Large vehicle inspection

In annotated replay with YOLOX M, optionally enable large vehicle inspection. Start before the pass. Dashed blue boxes show weak current detections that overlap a recent large vehicle. They can be wrong. They never count as vehicles or feed measurements, projection or alerts. Seeking resets history. Off by default.

## Short markings and range sensitivity

Calibrated replay can highlight short mint segments for up to 250 ms after a full fit. These require current pixels and are excluded from measurements and alerts. The two-pixel sensitivity check shows how much a vertical box shift affects the current single-frame estimate. Actual errors can be larger.

## Lead changes

Both live and replay require three consecutive usable ranges on one track. A track change, loss, long gap or abrupt jump restarts the window. Replay shows progress. Rapid closing cues clear when the trend breaks. Reconfirmation may delay warnings and overlapping vehicles can still be misassociated.

## Replay and live detection

Replay defaults to YOLOX M. Turn enhanced detection off to use Tiny and reduce compute. Live defaults to Tiny. Enable experimental live detection in performance settings to try M. Frame stats show the active model. Heat, Low Power Mode, sustained latency or inference failure can switch the session back to Tiny. Live mode clears visual readings in dim light, on model failure or when camera geometry is inconsistent. The 550 ms expiry starts at the sample timestamp and UI scheduling can delay clearing. GPS speed is independent. Missed vehicles remain possible. Silence never indicates a clear road.

## Replay horizon

With ranging off, align the lower limit to the hood and analyze a straight section. Verify the last orange dashed horizon against the vanishing point before applying. Seek after scene changes. Optional pink dashed boxes indicate rows of lights, including reflections. They are excluded from vehicle counts and ranging. Trucks can still be missed.

## Dim frame review

Replay runs a second exposure pass on dim frames. Dashed yellow candidates are for inspection only. They do not feed tracking or range. A small learned scanline classifier assists faint paint detection. Inconsistent camera geometry suspends measurements. Integrated displacement covers valid intervals only and resets on seek.

## Offline replay

Pause and align the yellow lower limit with the top of the hood. Wide box rejection can also hide close vehicles. Orange single-sided candidates cannot enable ranging. Cyan fits can be wrong. Verify lane width, horizontal field of view, camera height and horizon before using experimental estimates on unedited 16:9 footage. Ego speed and relative closing speed are separate. A dash means unavailable.

## Risk levels and timeline

Choose 风险 in the silent demo to preview three levels of urgency. Open the sample report to filter driving events by time. Live time-to-collision estimates require the optional rapid closure feature. TTC assumes constant relative speed. The thresholds have not been road-tested and must not guide braking or steering.

## Gentle curves and neighboring markings

Select 弯道 in the demo to view a simulated curve. The optional live overlay follows visible paint around the existing straight-line fit and estimates solid or broken markings. It can show up to two additional boundaries. These display estimates do not change alerts or vehicle ranging and cannot determine whether a lane change is permitted.

## People and two-wheelers

Select 横穿 in the demo for a simulated crossing. Live pedestrian, bicycle and motorcycle markers are opt-in. This model cannot determine propulsion type or rider presence. It can miss nearby people and vehicles. No road validation has been performed.

## Vision performance

Live and offline analysis now check image quality before object detection. Blocked and recovering frames skip prediction and clear tracking. Recording remains independent. The decoder benchmark measures synthetic output processing only. Device throughput and power consumption have not been measured.

## Try the merge demo

Choose 切入 in the demo to watch a simulated left merge and rapid closing gap. The projected target turns orange. Live detection is opt-in and requires GPS speed of at least 15 km/h, usable lane markings and continuous tracking. These cues have not been road-tested and cannot determine safe braking or lane changes.

## Try the queue demo

Choose 排队 in the demo to see a simulated lead vehicle move away after three seconds. The optional live cue is off by default. It cannot determine right of way. In Focus mode, the following demo also shows estimated time headway beside speed.

## Review driving events

After parking, open a trip and filter for suspected hard braking and impacts. Tap an available clip to start up to five seconds before the event. The sample report uses simulated events without video.

Impact detection and automatic clip protection are opt-in. Protection requires active recording. Road bumps, mount movement and GPS errors can cause false or missed events. These features have not been road-tested.

## Try the demo

Download the [source archive](https://github.com/ZaxZhang/RoadLens/archive/refs/heads/main.zip) or clone with a recent Git version that supports SHA-256 repositories. The project includes the Core ML model and requires no external runtime packages or inference keys.

```sh
git clone https://github.com/ZaxZhang/RoadLens.git
cd RoadLens
open RoadLens.xcodeproj
```

1. In Xcode 16 or later, select an iPhone simulator with iOS 17 or later. Press **⌘R** and choose **… → 体验演示** to explore the simulated dashboard without granting camera or location access.
2. For a physical iPhone, select your team under **Signing & Capabilities** and set a unique bundle identifier. Connect and trust the device, enable Developer Mode if prompted and press **⌘R**.
3. While parked on flat ground with clear, straight lane lines, select **开始监测**. Mount the phone securely in landscape, align the crosshair with the vanishing point and set the measured camera height. Press **已校准，开始监测** only after confirming alignment.

## What to expect

- **Dashcam.** Silent 720p or 1080p MOV files are split into one-minute segments. Recording is off on a fresh install. Upgrading from 0.3 preserves the recording switch. Enable **允许行车录像** to record automatically or manually. New recordings have the local date and time burned into the lower left. The default quota is 4 GB. 720p is the default to reduce heat and storage use. **保护** protects the current segment from automatic deletion. **结束行程** stops capture. Open **录像库** while parked to review thumbnails, filter protected clips or export a recording. Backgrounding or locking the phone ends the session.
- **Trip reports** show elapsed time, estimated distance, peak and average speeds, GPS coverage and reminder counts. Export up to 60 summaries as CSV, delete entries or disable history. Optional timed breaks use elapsed session time.
- **Speed and distance.** GPS speed and a configurable time gap determine the reference distance. At 72 km/h, three seconds corresponds to 60 metres. Actual distance is a monocular estimate on an assumed flat road. A dash means data is unavailable. Neither number predicts stopping distance.
- **Road observations.** YOLOX Tiny or M detects vehicles and traffic lights. Separate image processing estimates lane boundaries, single painted arrows and signal colors. It cannot determine which signal governs your lane. No green-light or driving instructions are provided.
- **Privacy.** Camera analysis and recordings stay on the device unless you share a clip. There is no microphone recording or GPS track log. In-app map, search and route requests use Apple Maps. External searches share the entered words with AMap. Playlist shortcuts are stored locally. Routes are ordered by estimated travel time.

## Development

Run `bash Scripts/check.sh` with Swift on Linux or macOS. It checks the core logic using synthetic inputs and temporary files. On macOS it also compiles the model and checks its output on a blank frame, then tests timestamps in decoded 720p and 1080p recordings. Use `bash Scripts/unsigned-ipa.sh` on a Mac with Xcode to create `.build/RoadLens-unsigned.ipa`. Installation requires your own valid signing credentials.

Run `bash Scripts/simulator.sh` with the relevant Xcode runtimes to capture home and demo screens on iPhone 17, 17 Pro Max and SE (3rd generation) simulators.

See the [test record](Guide/Checks.txt), [engineering notes](Guide/Engineering.md), [privacy and security policy](SECURITY.md) and [upstream notices](NOTICE). Please keep personal footage, location data and signing credentials out of issues and pull requests.

import SwiftUI

struct Preferences: View {
    @EnvironmentObject var drive: Drive
    @AppStorage("appearance") private var appearance = 0
    @AppStorage("showAnalysisStats") private var showStats = false
    @AppStorage("minimalFocus") private var minimalFocus = false
    @AppStorage("demo3D") private var demo3D = true
    @AppStorage("monitor3D") private var monitor3D = false
    var body: some View {
        Form {
            Section("我的车辆") {
                NavigationLink {
                    VehiclePicker()
                } label: {
                    LabeledContent {
                        Text(drive.settings.vehicles.selected.title).lineLimit(1)
                    } label: {
                        Label("车型", systemImage: "car.fill").fixedSize()
                    }
                }
            }
            Section {
                Picker("分析模式", selection: $drive.analysisMode) {
                    ForEach(AnalysisMode.allCases, id: \.self) { mode in Text(mode.title).tag(mode) }
                }.pickerStyle(.segmented)
                Toggle("实时增强车辆识别（实验）", isOn: $drive.enhancedLive).disabled(drive.active)
                Toggle("显示分析帧率与延迟", isOn: $showStats)
            } header: { Text("识别性能") }
            footer: {
                Text("当前档位 · " + drive.effectiveMode.title + "。自动按内存选择。温度升高或低电量时优先降频。省电模式可能漏掉短暂事件。录像帧率独立。增强模型 M 耗电较高，过热、低电量模式、加载失败或持续延迟时本次巡航切回 Tiny。暗光仍可能暂停识别。")
            }
            Section("座舱与外观") {
                Picker("外观", selection: $appearance) {
                    Text("跟随系统").tag(0)
                    Text("日间").tag(1)
                    Text("夜间").tag(2)
                }.pickerStyle(.segmented)
                Toggle("默认进入专注模式", isOn: $drive.preferFocus)
                Toggle("专注模式收起控制栏", isOn: $minimalFocus)
            }
            Section {
                Toggle("缓弯与相邻标线（实验）", isOn: $drive.detailedPaint)
                Text("实拍时在普通拟合缺线的一侧加密取点，连续两帧确认后显示曲线。相邻标线用淡色显示。证据不足时恢复基础直线。仅供观察，不能据此变道。").font(.caption).foregroundStyle(.secondary)
                Toggle("演示使用 3D 道路", isOn: $demo3D)
                Toggle("监测使用 3D 道路（实验）", isOn: $monitor3D)
            } header: { Text("道路视图") }
            footer: {
                Text("蓝色为本车。仅显示部分已识别车辆和车道线，空白区域仍可能有障碍。标定异常或丢线时回到相机画面。仅限封闭场地测试。")
            }
            Section {
                Stepper("镜头横向位置 · " + drive.settings.lensLabel, value: $drive.settings.lensPosition, in: -40...40)
                Text("面向前方，测量后摄镜头相对车身中线的左右距离。按车型保存，影响压线提示与 3D 位置。请同时核对下方车道宽度。").font(.caption).foregroundStyle(.secondary)
                Toggle("支架姿态检测", isOn: $drive.monitorMount)
            } header: { Text("相机自检") }
            footer: {
                Text("使用手机姿态和车道线检查支架偏移。坡道与颠簸可能触发暂停。持续偏移请停车结束行程后重新校准。关闭此项仍检查画面质量和地平线。")
            }
            Section {
                Toggle("视觉估速（实验）", isOn: $drive.visualEnabled)
                Stepper(String(format: "校准车道宽度  %.2f m", drive.laneWidth), value: $drive.laneWidth, in: 2.8...4.2, step: 0.05)
            } header: { Text("视觉辅助") }
            footer: {
                Text("在平直标线之间停车。请按实际车道宽度设置，默认 3.50 米。校准建议需核对后采用。运动估算只作显示，计算预警和里程仍需 GPS。")
            }
            Section {
                Toggle("允许行车录像", isOn: $drive.allowRecording)
                if drive.allowRecording {
                    Toggle("开始行程时自动录像", isOn: $drive.settings.autoRecord)
                    Picker("录像画质", selection: $drive.fullHD) {
                        Text("720p · 标准").tag(false)
                        Text("1080p · 高清").tag(true)
                    }
                    Picker("循环录像空间", selection: $drive.settings.quotaGB) {
                        ForEach([1, 2, 4, 8, 16, 32], id: \.self) { Text("\($0) GB").tag($0) }
                    }
                }
            } header: { Text("行车记录") }
            footer: {
                Text(drive.allowRecording ? "录像左下角永久写入手机本地日期和时间。无声录像每分钟分段，720p 约 38 MB，1080p 约 60 MB。空间不足时清理最旧的未保护片段。锁屏或退到后台将结束行程。" : "关闭后仅在内存中分析相机画面，隐藏录像和保护按钮。已保存的视频仍在录像库。")
            }
            Section {
                Toggle("强冲击检测（实验）", isOn: $drive.detectImpact)
                if drive.allowRecording {
                    Toggle("事件自动保护录像", isOn: $drive.autoProtect)
                }
            } header: { Text("行车事件") }
            footer: {
                Text("监测时根据 GPS 急剧降速标记疑似急刹。强冲击使用加速度计，颠簸或移动手机也可能触发。自动保护仅锁定正在录制的急刹或冲击片段，距分段点 12 秒内也尝试保护相邻片段。不会启动录像、确认事故或呼叫救援。")
            }
            Section {
                Toggle("行人和两轮车（实验）", isOn: $drive.detectUsers)
                Text("画面正常时标记疑似行人、自行车和摩托车。横穿提醒依赖车道线与 GPS。不能判断动力类型、是否有人骑行或通行权。").font(.caption).foregroundStyle(.secondary)
                Toggle("车辆切入与快速接近（实验）", isOn: $drive.trafficEnabled)
                Toggle("前车横移标记（仅画面，实验）", isOn: $drive.lateralEnabled)
                Text("时速达到 15 km/h 后尝试追踪车辆。TTC 假定当前接近速度不变，无法预测实际碰撞。弯道和估距误差可能导致误报或漏报。").font(.caption).foregroundStyle(.secondary)
                Toggle("排队前车移动提醒（实验）", isOn: $drive.queueEnabled)
                Text("本车静止且前车稳定后，尝试提醒前车移动。识别到信号灯时暂停。可能误报，请自行确认路况和信号。").font(.caption).foregroundStyle(.secondary)
                Toggle("中文语音提醒", isOn: $drive.settings.speak)
                Toggle("接近车道线提醒", isOn: $drive.settings.laneWarning)
                Toggle("跟车过近提醒", isOn: $drive.settings.gapWarning)
                Toggle("疑似红灯提醒", isOn: $drive.settings.redWarning)
                Stepper(String(format: "参考时距    %.1f 秒", drive.settings.seconds),
                        value: $drive.settings.seconds, in: 2...6, step: 0.5)
                Picker("自定超速提醒", selection: $drive.settings.speedLimit) {
                    Text("关闭").tag(0)
                    ForEach(Array(stride(from: 30, through: 130, by: 10)), id: \.self) { Text("\($0) km/h").tag($0) }
                }
            } header: { Text("辅助提醒") }
            footer: {
                Text("定位有效时，车速达 50 km/h 开启车道接近提醒，达 15 km/h 开启跟车提醒。参考间距按车速乘以时距计算，并非制动距离。请结合天气、路面和法规留足车距。")
            }
            Section {
                Picker("定时休息提醒", selection: $drive.restMinutes) {
                    Text("关闭").tag(0)
                    ForEach([30, 60, 90, 120], id: \.self) { Text("每 \($0) 分钟").tag($0) }
                }
                Toggle("保存行程历史", isOn: $drive.saveHistory)
            } header: { Text("行程") }
            footer: {
                Text("按本次监测时间定时提醒，无法判断疲劳状态。保留最近 60 次行程汇总，不保存轨迹。关闭后，已存数据仍可在历史中删除。")
            }
            Section("使用与隐私") {
                Text("请在停车时操作。单目视觉只提供实验性提示，不能转向、加减速或制动。弯道、坡道、逆光、雨雾、夜间和标线不清均会影响估算。无法确认信号灯适用的车道，不提供通行指令。")
                Text("相机画面在手机上处理。路线查询由 Apple 地图服务处理，需要联网。请遵守当地录影和隐私法规。")
                Button("打开系统权限设置") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
                NavigationLink("开源许可 · YOLOX Tiny") {
                    ScrollView {
                        Text(license).font(.caption.monospaced()).textSelection(.enabled).padding()
                    }.navigationTitle("Apache 2.0")
                }
                HStack { Text("路眸 RoadLens"); Spacer(); Text("0.9 · 构建 13").foregroundStyle(Color.mist) }
            }
        }.navigationTitle("行车设置")
    }
    var license: String {
        guard let url = Bundle.main.url(forResource: "YOLOX-LICENSE", withExtension: "txt"),
              let content = try? String(contentsOf: url, encoding: .utf8) else { return "YOLOX Tiny · Apache 2.0" }
        return "YOLOX · Copyright (c) Megvii Inc.\nhttps://github.com/Megvii-BaseDetection/YOLOX\n已转换为 Core ML，调整输入尺寸、输出类别与权重精度。\n\n" + content
    }
}

private struct VehiclePicker: View {
    @EnvironmentObject private var drive: Drive
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var removing: Vehicle?
    @FocusState private var enteringName: Bool
    private var vehicles: Vehicles { drive.settings.vehicles }

    var body: some View {
        List {
            Section {
                ForEach(vehicles.custom) { car in
                    row(car)
                        .swipeActions {
                            Button("删除", role: .destructive) { removing = car }
                        }
                }
                HStack {
                    TextField("品牌和车款，如 蔚来 ES6", text: $name)
                        .focused($enteringName).submitLabel(.done)
                        .autocorrectionDisabled()
                        .onSubmit { add() }
                    Button("添加", action: add)
                        .buttonStyle(.borderless)
                        .disabled(vehicles.validName(name) == nil)
                }
            } header: { Text("我的车款") }
            footer: {
                if !name.isEmpty && vehicles.validName(name) == nil {
                    Text("请填写 1 至 24 个字符，名称不能重复。").foregroundStyle(Color.caution)
                } else {
                    Text("添加后自动选中。左滑可删除自定义车款。")
                }
            }

            Section {
                ForEach(Vehicles.styles) { car in row(car) }
            } header: { Text("常用车型") }
            footer: {
                Text("各车型分别记住镜头高度和地平线。首次使用请实测，换车或调整支架后请停车重新校准。")
            }
        }
        .navigationTitle("选择车型")
        .scrollDismissesKeyboard(.interactively)
        .alert("删除车款？", isPresented: Binding(get: { removing != nil }, set: { if !$0 { removing = nil } }),
               presenting: removing) { car in
            Button("删除", role: .destructive) { drive.settings.removeVehicle(car.id) }
            Button("取消", role: .cancel) {}
        } message: { car in
            Text("将移除「\(car.title)」和它的校准值。删除当前车款会切回通用。")
        }
    }

    private func row(_ car: Vehicle) -> some View {
        let selected = car.id == vehicles.selected.id
        return Button {
            drive.settings.selectVehicle(car.id)
            dismiss()
        } label: {
            HStack {
                Text(car.title).foregroundStyle(.primary)
                Spacer()
                if selected { Image(systemName: "checkmark").fontWeight(.semibold).foregroundStyle(Color.ocean) }
            }.frame(minHeight: 32).contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private func add() {
        guard drive.settings.addVehicle(name) else { return }
        enteringName = false
        dismiss()
    }
}

import SwiftUI

struct Preferences: View {
    @EnvironmentObject var drive: Drive
    @AppStorage("appearance") private var appearance = 0
    var body: some View {
        Form {
            Section("座舱与外观") {
                Picker("外观", selection: $appearance) {
                    Text("跟随系统").tag(0)
                    Text("日间").tag(1)
                    Text("夜间").tag(2)
                }.pickerStyle(.segmented)
                Toggle("默认进入专注模式", isOn: $drive.preferFocus)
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
                HStack { Text("路眸 RoadLens"); Spacer(); Text("0.4 · 实验版").foregroundStyle(Color.mist) }
            }
        }.navigationTitle("行车设置")
    }
    var license: String {
        guard let url = Bundle.main.url(forResource: "YOLOX-LICENSE", withExtension: "txt"),
              let content = try? String(contentsOf: url, encoding: .utf8) else { return "YOLOX Tiny · Apache 2.0" }
        return "YOLOX · Copyright (c) Megvii Inc.\nhttps://github.com/Megvii-BaseDetection/YOLOX\n已转换为 Core ML，调整输入尺寸、输出类别与权重精度。\n\n" + content
    }
}

import SwiftUI

struct Preferences: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        Form {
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
            Section {
                Picker("录像画质", selection: $drive.fullHD) {
                    Text("720p · 标准").tag(false)
                    Text("1080p · 高清").tag(true)
                }
                Toggle("开始行程时自动录像", isOn: $drive.settings.autoRecord)
                Picker("循环录像空间", selection: $drive.settings.quotaGB) {
                    ForEach([1, 2, 4, 8, 16, 32], id: \.self) { Text("\($0) GB").tag($0) }
                }
            } header: { Text("本机录像") }
            footer: {
                Text("无声录像每分钟分段，720p 约 38 MB，1080p 约 60 MB。高清模式发热和耗电更高，不支持时回退至 720p。空间不足时按时间从旧到新删除未保护片段。已保护片段计入空间，无法腾出空间时停录。锁屏或退到后台将结束行程。")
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
                HStack { Text("路眸 RoadLens"); Spacer(); Text("0.2 · 实验版").foregroundStyle(Color.mist) }
            }
        }.navigationTitle("行车设置")
    }
    var license: String {
        guard let url = Bundle.main.url(forResource: "YOLOX-LICENSE", withExtension: "txt"),
              let content = try? String(contentsOf: url, encoding: .utf8) else { return "YOLOX Tiny · Apache 2.0" }
        return "YOLOX · Copyright (c) Megvii Inc.\nhttps://github.com/Megvii-BaseDetection/YOLOX\n已转换为 Core ML，调整输入尺寸、输出类别与权重精度。\n\n" + content
    }
}

import AVFoundation
import SwiftUI
import Combine

@main
struct RoadLensApp: App {
    @StateObject private var drive = Drive()
    var body: some Scene {
        WindowGroup {
            Dashboard()
                .environmentObject(drive)
                .tint(Color.aqua)
                .preferredColorScheme(.dark)
                .environment(\.locale, Locale(identifier: "zh_CN"))
        }
    }
}

struct Dashboard: View {
    @EnvironmentObject var drive: Drive
    @Environment(\.scenePhase) private var phase
    private let pulse = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()
    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let height = geo.size.height
            let left = min(238, max(184, width * 0.267))
            ZStack {
                Color.ink.ignoresSafeArea()
                if drive.mode == .aligning {
                    AlignmentScreen()
                } else {
                    HStack(spacing: 0) {
                        Instruments().frame(width: left)
                        RoadPanel()
                            .frame(width: width - left, height: height)
                    }
                }
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onReceive(pulse) { _ in drive.tick() }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.wasInterruptedNotification, object: drive.camera.session)) { _ in
            if drive.mode == .live || drive.mode == .aligning {
                drive.finish()
                drive.notice = "相机被中断，行程已停止。"
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: AVCaptureSession.runtimeErrorNotification, object: drive.camera.session)) { _ in
            if drive.mode == .live || drive.mode == .aligning {
                drive.finish()
                drive.notice = "相机运行异常，请停车检查设备。"
            }
        }
        .onChange(of: phase) { _, next in
            if next == .background {
                drive.finish()
                drive.stopLocation()
            } else if next == .active && drive.sheet == .routes { drive.requestLocation() }
        }
        .sheet(item: $drive.sheet) { page in
            NavigationStack {
                Group {
                    switch page {
                    case .settings: Preferences()
                    case .routes: Routes()
                    case .library: Library()
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("完成") { drive.sheet = nil } }
                }
            }
            .tint(Color.aqua)
            .modifier(ProblemNotice())
        }
        .modifier(ProblemNotice(inSheet: false))
    }
}

struct ProblemNotice: ViewModifier {
    @EnvironmentObject var drive: Drive
    var inSheet = true
    func body(content: Content) -> some View {
        content.alert("路眸提示", isPresented: Binding(get: {
            drive.notice != nil && (drive.sheet != nil) == inSheet
        }, set: { if !$0 { drive.notice = nil } })) {
            if drive.cameraDenied {
                Button("系统设置") { UIApplication.shared.open(URL(string: UIApplication.openSettingsURLString)!) }
            }
            Button("知道了", role: .cancel) { drive.notice = nil; drive.cameraDenied = false }
        } message: { Text(drive.notice ?? "") }
    }
}

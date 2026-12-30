import AVFoundation
import SwiftUI
import Combine

/// Freeze capture at the interface orientation selected during calibration.
@MainActor
final class OrientationPolicy: NSObject, UIApplicationDelegate {
    private static var held: UIInterfaceOrientationMask?
    private static var scene: UIWindowScene? {
        UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            .first { $0.activationState == .foregroundActive || $0.activationState == .foregroundInactive }
    }
    static var current: UIInterfaceOrientation { scene?.interfaceOrientation ?? .unknown }
    static func lock(_ orientation: UIInterfaceOrientation) {
        held = orientation == .landscapeLeft ? .landscapeLeft : .landscapeRight
        scene?.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
    }
    static func unlock() {
        guard held != nil else { return }
        held = nil
        scene?.keyWindow?.rootViewController?.setNeedsUpdateOfSupportedInterfaceOrientations()
    }
    func application(_ application: UIApplication, supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        #if DEBUG && targetEnvironment(simulator)
        if UserDefaults.standard.bool(forKey: "PreviewWide") { return .landscapeRight }
        #endif
        return Self.held ?? .allButUpsideDown
    }
}

@main
struct RoadLensApp: App {
    @UIApplicationDelegateAdaptor(OrientationPolicy.self) var policy
    @StateObject private var drive = Drive()
    @AppStorage("appearance") private var appearance = 0
    var body: some Scene {
        WindowGroup {
            Dashboard()
                .environmentObject(drive)
                .tint(Color.ocean)
                .preferredColorScheme(appearance == 1 ? .light : (appearance == 2 ? .dark : nil))
                .environment(\.locale, Locale(identifier: "zh_CN"))
        }
    }
}

struct Dashboard: View {
    @EnvironmentObject var drive: Drive
    @Environment(\.scenePhase) private var phase
    private let pulse = Timer.publish(every: 0.4, on: .main, in: .common).autoconnect()

    var body: some View {
        ZStack {
            Color.ink.ignoresSafeArea()
            GeometryReader { geo in
                let tall = geo.size.width < geo.size.height
                Group {
                    switch drive.mode {
                    case .parked:
                        #if DEBUG && targetEnvironment(simulator)
                        if UserDefaults.standard.bool(forKey:"PreviewRecognition") { RecognitionPreview() }
                        else { StartScreen() }
                        #else
                        StartScreen()
                        #endif
                    case .aligning: AlignmentScreen()
                    case .live, .demo: Cockpit()
                    }
                }
                .frame(width: geo.size.width, height: geo.size.height)
                .overlay {
                    if drive.waitingForMount {
                        MountPrompt().transition(.opacity)
                    }
                }
                .task(id: tall) {
                    guard !tall, drive.waitingForMount else { return }
                    try? await Task.sleep(for: .milliseconds(450))
                    if !Task.isCancelled && drive.waitingForMount { drive.align() }
                }
            }
        }
        .statusBarHidden()
        .persistentSystemOverlays(.hidden)
        .onReceive(pulse) { _ in drive.tick() }
        #if DEBUG && targetEnvironment(simulator)
        .task {
            let defaults = UserDefaults.standard
            if defaults.bool(forKey: "PreviewDemo") {
                drive.demo()
                drive.chooseScene(1)
            }
        }
        #endif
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
            } else if next == .active && drive.sheet == .routes && !UserDefaults.standard.bool(forKey: "preferAmap") { drive.requestLocation() }
        }
        .sheet(item: $drive.sheet) { page in
            NavigationStack {
                Group {
                    switch page {
                    case .settings: Preferences()
                    case .routes: NavigationHub()
                    case .music: MusicHub()
                    case .library: Library()
                    case .review: Review()
                    case .history: TripHistory()
                    case .summary:
                        if let trip = drive.lastTrip { TripDetails(trip: trip) }
                    }
                }
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .confirmationAction) { Button("完成") { drive.sheet = nil } }
                }
            }
            .tint(Color.ocean)
            .modifier(ProblemNotice())
        }
        .modifier(ProblemNotice(inSheet: false))
    }
}

private struct MountPrompt: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        ZStack {
            Color.ink.opacity(0.96).ignoresSafeArea()
            VStack(spacing: 18) {
                Image(systemName: "rotate.right").font(.system(size: 41, weight: .light)).foregroundStyle(Color.ocean)
                Text("停车后，将手机横放").font(.title2.bold())
                Text("关闭系统竖排方向锁定，左右横放均可。\n校准后方向会固定，直到结束行程。")
                    .font(.subheadline).foregroundStyle(Color.mist).multilineTextAlignment(.center)
                Button("返回首页") { drive.waitingForMount = false }
                    .buttonStyle(PrimaryStyle()).frame(maxWidth: 200)
            }
        }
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

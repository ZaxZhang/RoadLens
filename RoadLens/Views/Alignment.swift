import SwiftUI

struct AlignmentScreen: View {
    @EnvironmentObject var drive: Drive
    @State private var accepted: MountSuggestion?
    var body: some View {
        GeometryReader { geo in
            let compact = geo.size.height <= 380
            let width = min(290, geo.size.width * (compact ? 0.39 : 0.37))
            HStack(spacing: 14) {
                VStack(alignment: .leading, spacing: compact ? 4 : 8) {
                    HStack {
                        Text("停车校准").font(.system(size: 21, weight: .bold)).fixedSize()
                        Spacer()
                        Button("返回") { drive.finish() }
                    }
                    Text("车身停正，横线对准消失点。")
                        .font(.system(size: 12)).foregroundStyle(Color.mist)
                    Text(drive.alignmentStatus)
                        .lineLimit(1).minimumScaleFactor(0.7)
                        .foregroundColor(drive.road.condition.blocksVision ? Color.caution : Color.ocean)
                        .font(.system(size: 13))
                    Spacer(minLength: 0)
                    HStack {
                        Text("后摄镜头离地")
                        Spacer()
                        Text(String(format: "%.2f m", drive.settings.height)).foregroundStyle(Color.ocean).monospacedDigit()
                    }.font(.system(size: 14, weight: .medium))
                    Slider(value: $drive.settings.height, in: 0.8...2.4, step: 0.05)
                    HStack {
                        Text("地平线位置")
                        Spacer()
                        Text("\(Int((drive.settings.horizon * 100).rounded()))%").foregroundStyle(Color.ocean).monospacedDigit()
                    }.font(.system(size: 14, weight: .medium))
                    Slider(value: $drive.settings.horizon, in: 0.32...0.59, step: 0.005)
                    Spacer(minLength: 0)
                    Text("仅供测试，可能误判，不能控制车辆。")
                        .font(.system(size: 12, weight: .medium)).foregroundStyle(Color.caution)
                    Button(drive.canStart ? "已校准，开始监测" : drive.ready ? "请检查画面与支架" : "正在打开相机") { drive.startLive() }
                        .buttonStyle(PrimaryStyle()).disabled(!drive.canStart)
                }
                .padding(.vertical, 8).padding(.leading, 10).frame(width: width)
                VStack(spacing: 8) {
                    HStack(spacing: 6) {
                        Label(drive.settings.vehicles.selected.title, systemImage: "car.fill")
                            .foregroundStyle(Color.ocean).lineLimit(1)
                        Text("· \(drive.captureHeight)p · 镜头\(drive.settings.lensLabel) · 朝正前方").fixedSize()
                    }
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(Color.mist)
                    CameraSurface(session: drive.camera.session, angle: drive.rotation, ready: drive.ready)
                        .aspectRatio(16/9, contentMode: .fit)
                        .overlay(alignment: .topLeading) { PerformanceBadge().padding(6) }
                        .overlay {
                            GeometryReader { frame in
                                let w = frame.size.width, h = frame.size.height
                                Path { path in
                                    let y = h * drive.settings.horizon
                                    path.move(to: CGPoint(x: 0, y: y))
                                    path.addLine(to: CGPoint(x: w, y: y))
                                    path.move(to: CGPoint(x: w / 2, y: 0))
                                    path.addLine(to: CGPoint(x: w / 2, y: h))
                                }.stroke(Color.ocean, style: StrokeStyle(lineWidth: 2, dash: [7, 3]))
                                Circle().stroke(.white, lineWidth: 2).frame(width: 17, height: 17)
                                    .position(x: w / 2, y: h * drive.settings.horizon)
                            }
                        }
                        .background(.black)
                        .clipShape(RoundedRectangle(cornerRadius: 16))
                    if let fit = drive.road.suggestion {
                        Button {
                            drive.settings.height = (fit.height * 100).rounded() / 100
                            drive.settings.horizon = fit.horizon
                            accepted = fit
                        } label: {
                            Text(String(format: "%@ · %.2f m / %.0f%% · 车道 %.2f m", accepted == nil ? "应用视觉建议" : "重新估算并应用", fit.height, fit.horizon * 100, drive.laneWidth))
                                .font(.system(size: 13, weight: .semibold)).lineLimit(1).minimumScaleFactor(0.75)
                                .padding(.horizontal, 10).frame(height: 44)
                                .background(Color.ocean.opacity(0.12), in: Capsule())
                        }
                    } else {
                        Text(String(format: "按 %.2f m 车道估算 · 保持水平并核对高度", drive.laneWidth))
                            .font(.system(size: 12)).foregroundStyle(Color.mist).frame(height: 44)
                    }
                    Text(drive.denied ? "无定位权限，行车预警暂停" :
                            (!drive.allowRecording ? "仅监测 · 不保存视频" : drive.settings.autoRecord ? "开始后自动循环录像 · 仅保存到本机" : "自动录像关闭 · 可在行程中手动开启"))
                        .font(.system(size: 12)).foregroundStyle(Color.mist)
                }.padding(.trailing, 10)
            }
        }
    }
}

struct RoadOverlay: View {
    @EnvironmentObject var drive: Drive
    var body: some View {
        if !drive.stale {
            CockpitOverlay(road: drive.road, near: drive.alert == .near, movements: drive.currentTrafficMarker)
        }
    }
}

/// Use the same visual language for camera monitoring and local video review.
struct CockpitOverlay: View {
    let road: RoadState
    var near = false
    var people: [CGRect] = []
    var movements: [(CGRect, String)] = []

    private let ice = Color(red: 0.32, green: 0.94, blue: 1)
    private let amber = Color(red: 1, green: 0.68, blue: 0.21)

    var body: some View {
        Canvas { context, size in
            guard !road.condition.blocksVision else { return }
            drawRoad(&context, size)
            drawTraffic(&context, size)
        }.clipped().allowsHitTesting(false)
    }

    private func drawRoad(_ context: inout GraphicsContext, _ size: CGSize) {
        let ribbon = RoadRibbon(road)
        func point(_ p: CGPoint) -> CGPoint { CGPoint(x:p.x*size.width, y:p.y*size.height) }
        var layer = context
        for rect in road.boxes + people + road.users.map(\.rect) {
            let area = CGRect(x: rect.minX*size.width, y: rect.minY*size.height,
                              width: rect.width*size.width, height: rect.height*size.height)
            layer.clip(to: Path(area), options: .inverse)
        }
        if let first = ribbon.fill.first {
            var path = Path()
            path.addLines(ribbon.fill.map(point))
            path.closeSubpath()
            let gradient = Gradient(colors: [ice.opacity(0.04), ice.opacity(0.23), Color.blue.opacity(0.06)])
            layer.fill(path, with: .linearGradient(gradient, startPoint: point(first), endPoint: point(ribbon.fill[24])))
        }
        for trace in road.traces where trace.outer {
            let points = trace.points.filter { $0.y <= road.visibleBottom }
            guard points.count > 1 else { continue }
            var path = Path()
            path.addLines(points.map(point))
            layer.stroke(path, with: .color(.white.opacity(0.6)), style: StrokeStyle(
                lineWidth: 1.5, lineCap: .round, dash: trace.style == .broken ? [7,5] : []))
        }
        for (side,points) in [ribbon.left,ribbon.right].enumerated() where points.count > 1 {
            let warning = road.edge == (side == 0 ? RoadAlert.left : RoadAlert.right)
            let tint = warning ? amber : (road.lanes == nil ? Color.white : ice)
            var path = Path()
            path.addLines(points.map(point))
            let style = StrokeStyle(lineWidth: warning ? 3.5 : 2, lineCap: .round, lineJoin: .round,
                                    dash: road.lanes == nil || road.singlePaint != nil ? [5,6] : [])
            var shadow = style
            shadow.lineWidth += 1.5
            layer.stroke(path, with: .color(.black.opacity(0.35)), style: shadow)
            layer.stroke(path, with: .color(tint.opacity(0.95)), style: style)
        }
    }

    private func drawTraffic(_ context: inout GraphicsContext, _ size: CGSize) {
        let w = size.width, h = size.height
        func anchor(_ box: CGRect) -> CGPoint {
            CGPoint(x: box.midX*w, y: min(h-5,box.maxY*h+3))
        }
        for box in road.boxes where box.width > 0.018 && box.midX >= 0 && box.midX <= 1 {
            let active = movements.contains { $0.0 == box }
            let lead = box == road.vehicle
            let tint = active || (near && lead) ? amber : (lead ? ice : Color.white)
            let p = anchor(box)
            let radius = min(w*0.075,max(5,box.width*w*0.36))
            var arc = Path()
            arc.move(to: CGPoint(x:p.x-radius,y:p.y))
            arc.addQuadCurve(to: CGPoint(x:p.x+radius,y:p.y), control: CGPoint(x:p.x,y:p.y+(lead || active ? 8 : 3)))
            context.stroke(arc, with:.color(.black.opacity(0.55)), style:StrokeStyle(lineWidth:lead || active ? 5 : 3.5,lineCap:.round))
            context.stroke(arc, with:.color(tint), style:StrokeStyle(lineWidth:lead || active ? 3 : 1.5,lineCap:.round))
        }
        if let event = movements.first, !near {
            let title = event.1
            let arrow = title.contains("左侧切入") || title.contains("右移") ? "→" :
                (title.contains("右侧切入") || title.contains("左移") ? "←" : "")
            badge(arrow + " " + title, box:event.0, color:amber, size:size, context:&context)
        } else if let box = road.vehicle, let distance = road.distance, distance.isFinite {
            badge(String(format:"约 %.0f m",distance), box:box, color:near ? amber : ice, size:size, context:&context)
        }
        for box in people {
            symbol("figure.walk", box:box, color:.purple, size:size, context:&context)
        }
        for user in road.users {
            symbol(user.icon,box:user.rect,color:user.crossing ? amber : ice,size:size,context:&context)
        }
    }

    private func badge(_ text: String, box: CGRect, color: Color, size: CGSize, context: inout GraphicsContext) {
        let label = context.resolve(Text(text).font(.system(size:13,weight:.bold,design:.rounded)).foregroundColor(color))
        let width = min(size.width, label.measure(in:size).width + 20)
        let x = min(size.width-width/2-3,max(width/2+3,box.midX*size.width))
        let y = max(15,box.minY*size.height-18)
        let rect = CGRect(x:x-width/2,y:y-12,width:width,height:24)
        context.fill(Path(roundedRect:rect,cornerRadius:12),with:.color(.black.opacity(0.82)))
        context.draw(label,at:CGPoint(x:x,y:y))
    }

    private func symbol(_ name: String, box: CGRect, color: Color, size: CGSize, context: inout GraphicsContext) {
        let x = min(size.width-12,max(12,box.midX*size.width))
        let y = min(size.height-12,max(12,box.maxY*size.height+12))
        context.fill(Path(ellipseIn:CGRect(x:x-11,y:y-11,width:22,height:22)),with:.color(.black.opacity(0.8)))
        context.draw(Text(Image(systemName:name)).font(.system(size:13,weight:.bold)).foregroundColor(color),at:CGPoint(x:x,y:y))
    }
}

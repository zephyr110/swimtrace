import MetalKit
import SwiftUI

/// Metal 版可翻转徽章：MTKView 里渲染 3D 币坯，横拖改角度 + 松手带衰减惯性停到最近一面。
/// 角度经 Binding 与 SwiftUI 同步：拖拽/惯性由 Coordinator 写回，翻转按钮改 Binding 再由它动画过去
struct MetalBadgeView: UIViewRepresentable {
    let badge: AchievementBadge
    /// 赢得日期；nil 为未解锁（灰章 + 灰色背板）
    let earnedDate: Date?
    /// 绕 Y 轴角度（度）：0 = 正面，180 = 背面
    @Binding var yaw: Double
    let size: CGFloat

    /// 无 Metal 设备时调用方退回 SwiftUI 切片立体
    static let isSupported = MTLCreateSystemDefaultDevice() != nil

    func makeCoordinator() -> Coordinator {
        Coordinator(yaw: $yaw)
    }

    func makeUIView(context: Context) -> MTKView {
        context.coordinator.makeView(size: size, badge: badge, earnedDate: earnedDate, initialYaw: yaw)
    }

    func updateUIView(_ uiView: MTKView, context: Context) {
        context.coordinator.externalYaw(yaw)
    }

    static func dismantleUIView(_ uiView: MTKView, coordinator: Coordinator) {
        coordinator.stop()
    }
}

extension MetalBadgeView {
    @MainActor
    final class Coordinator: NSObject {
        /// 与旧 SwiftUI 拖拽一致的灵敏度：水平每点 0.8°
        private static let degreesPerPoint: Double = 0.8

        private let yawBinding: Binding<Double>
        private weak var view: MTKView?
        private var renderer: BadgeMetalRenderer?
        private var displayLink: CADisplayLink?

        /// 当前显示角度（度）与角速度（度/秒）
        private var angle: Double = 0
        private var velocity: Double = 0
        private var motion: Motion = .idle
        private var dragStartAngle: Double = 0
        private var lastFrameTime: CFTimeInterval = 0
        /// 最近一次自己写回 Binding 的值，用来识别 updateUIView 里的回声
        private var lastPublished: Double?

        private enum Motion {
            case idle
            case drag
            case inertia
            case settle(target: Double)
        }

        init(yaw: Binding<Double>) {
            yawBinding = yaw
            super.init()
        }

        func makeView(size: CGFloat, badge: AchievementBadge, earnedDate: Date?, initialYaw: Double) -> MTKView {
            let view = MTKView(frame: CGRect(x: 0, y: 0, width: size, height: size), device: MTLCreateSystemDefaultDevice())
            view.colorPixelFormat = .bgra8Unorm
            view.depthStencilPixelFormat = .depth32Float
            view.clearColor = MTLClearColor(red: 0, green: 0, blue: 0, alpha: 0)
            view.isOpaque = false
            view.backgroundColor = .clear
            view.layer.isOpaque = false
            view.isPaused = true
            view.enableSetNeedsDisplay = false
            if let device = view.device {
                let sampleCount = device.supportsTextureSampleCount(4) ? 4 : 1
                view.sampleCount = sampleCount
                let renderer = BadgeMetalRenderer(
                    device: device,
                    badge: badge,
                    earnedDate: earnedDate,
                    pixelFormat: view.colorPixelFormat,
                    sampleCount: sampleCount
                )
                renderer?.setAngle(initialYaw)
                view.delegate = renderer
                self.renderer = renderer
            }
            angle = initialYaw
            let pan = UIPanGestureRecognizer(target: self, action: #selector(handlePan(_:)))
            pan.maximumNumberOfTouches = 1
            view.addGestureRecognizer(pan)
            self.view = view
            return view
        }

        func stop() {
            stopLink()
            motion = .idle
        }

        /// SwiftUI 侧改了 yaw（翻转按钮、-badgeYaw 启动参数）：从当前角走最短方向过去
        func externalYaw(_ newValue: Double) {
            if let lastPublished, abs(newValue - lastPublished) < 0.01 { return }
            guard abs(newValue - angle) > 0.01 else { return }
            let delta = BadgeSpin.normalized(newValue - angle)
            lastPublished = newValue
            startSettle(angle + delta)
        }

        // MARK: 手势与惯性

        @objc private func handlePan(_ gesture: UIPanGestureRecognizer) {
            switch gesture.state {
            case .began:
                stopLink()
                dragStartAngle = angle
                motion = .drag
            case .changed:
                angle = dragStartAngle + Double(gesture.translation(in: gesture.view).x) * Self.degreesPerPoint
                publish(angle)
                render()
            case .ended:
                velocity = Double(gesture.velocity(in: gesture.view).x) * Self.degreesPerPoint
                if abs(velocity) < 30 {
                    startSettle(nearestFace())
                } else {
                    motion = .inertia
                    lastFrameTime = 0
                    startLink()
                }
            case .cancelled, .failed:
                startSettle(nearestFace())
            default:
                break
            }
        }

        @objc private func tick(_ link: CADisplayLink) {
            let now = link.timestamp
            let dt = lastFrameTime == 0 ? 1.0 / 60.0 : now - lastFrameTime
            lastFrameTime = now
            let h = min(max(dt, 1.0 / 240.0), 1.0 / 15.0)
            switch motion {
            case .inertia:
                angle += velocity * h
                velocity *= exp(-h * 3.0)
                if abs(velocity) < 40 {
                    startSettle(nearestFace())
                }
                render()
            case .settle(let target):
                // 指数逼近，收敛到最后 0.2° 内直接吸附
                angle += (target - angle) * (1 - exp(-h * 11))
                if abs(target - angle) < 0.2 {
                    angle = target
                    finishMotion()
                }
                render()
            default:
                break
            }
        }

        private func nearestFace() -> Double {
            (angle / 180).rounded() * 180
        }

        private func startSettle(_ target: Double) {
            motion = .settle(target: target)
            velocity = 0
            lastFrameTime = 0
            startLink()
        }

        private func finishMotion() {
            motion = .idle
            stopLink()
            render()
            publish(angle)
        }

        private func startLink() {
            guard displayLink == nil else { return }
            let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
            link.add(to: .main, forMode: .common)
            displayLink = link
        }

        private func stopLink() {
            displayLink?.invalidate()
            displayLink = nil
            lastFrameTime = 0
        }

        private func render() {
            renderer?.setAngle(angle)
            view?.draw()
        }

        private func publish(_ value: Double) {
            lastPublished = value
            if abs(yawBinding.wrappedValue - value) > 0.001 {
                yawBinding.wrappedValue = value
            }
        }
    }
}

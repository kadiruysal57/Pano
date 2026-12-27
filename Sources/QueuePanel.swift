import AppKit
import SwiftUI

/// The header stays under the pointer even when the list opens above it.
final class QueuePanel: NSPanel {
    static let headerSize = CGSize(width: 246, height: 48)
    var togglePreview: () -> Void = {}
    var reposition: () -> Void = {}
    override var canBecomeKey: Bool { false }

    struct Position: Codable {
        let display: UInt32
        let x, y: CGFloat

        @MainActor init(display: UInt32, origin: CGPoint, area: CGRect) {
            self.display = display
            let size = QueuePanel.headerSize
            x = min(1, max(0, (origin.x - area.minX) / max(1, area.width - size.width)))
            y = min(1, max(0, (origin.y - area.minY) / max(1, area.height - size.height)))
        }
    }

    private let positionKey = "quickQueueHUDPosition"
    private lazy var saved = UserDefaults.standard.data(forKey: positionKey)
        .flatMap { try? JSONDecoder().decode(Position.self, from: $0) }
    private var header = CGRect.zero
    private var press: (point: CGPoint, origin: CGPoint)?
    private var dragging = false

    private func displayID(_ screen: NSScreen) -> UInt32 {
        (screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber)?.uint32Value ?? 0
    }

    func place(model: AppModel, fallback: NSScreen) {
        let position = model.quick == nil ? nil : saved
        let screen = NSScreen.screens.first { displayID($0) == position?.display } ?? fallback
        let count = model.previewEdge == nil ? nil : model.quick?.steps.count
        let layout = Self.layout(in: screen.visibleFrame, position: position, count: count)
        header = layout.header
        if model.previewEdge != layout.edge { model.previewEdge = layout.edge }
        setFrame(layout.frame, display: true)
    }

    static func layout(in area: CGRect, position: Position?, count: Int?) -> (header: CGRect, frame: CGRect, edge: Edge?) {
        let size = Self.headerSize
        let width = max(0, area.width - size.width)
        let height = max(0, area.height - size.height)
        let x = position.map { round($0.x * width) } ?? max(0, width - 16)
        let y = position.map { round($0.y * height) } ?? max(0, height - 12)
        let header = CGRect(origin: CGPoint(x: area.minX + x, y: area.minY + y), size: size)

        var bounds = header
        if let count {
            let rows = min(6, max(1, count))
            let below = header.minY - area.minY
            let above = area.maxY - header.maxY
            let extra = min(CGFloat(rows * 26 + 12), max(above, below))
            let edge: Edge = below >= extra ? .bottom : .top
            bounds.size.height += extra
            if edge == .bottom { bounds.origin.y -= extra }
            return (header, bounds, edge)
        }
        return (header, header, nil)
    }

    func cancelDrag() {
        press = nil
        dragging = false
    }

    override func sendEvent(_ event: NSEvent) {
        let point = NSEvent.mouseLocation
        switch event.type {
        case .leftMouseDown where header.contains(point):
            press = (point, header.origin)
        case .leftMouseDragged, .leftMouseUp:
            guard let press else { super.sendEvent(event); return }
            let dx = point.x - press.point.x
            let dy = point.y - press.point.y
            if dragging || dx * dx + dy * dy >= 16 {
                dragging = true
                if let screen = NSScreen.screens.first(where: { $0.frame.contains(point) }) {
                    let origin = CGPoint(x: press.origin.x + dx, y: press.origin.y + dy)
                    saved = Position(display: displayID(screen), origin: origin, area: screen.visibleFrame)
                    reposition()
                }
            }
            if event.type == .leftMouseUp {
                if dragging, let saved, let data = try? JSONEncoder().encode(saved) {
                    UserDefaults.standard.set(data, forKey: positionKey)
                } else if !dragging {
                    togglePreview()
                }
                cancelDrag()
            }
        default:
            super.sendEvent(event)
        }
    }
}

import Foundation

enum Handedness: String, CaseIterable, Identifiable {
    case right
    case left

    var id: String { rawValue }

    var boolValue: Bool { self == .left }

    init(boolValue: Bool) {
        self = boolValue ? .left : .right
    }

    var label: String {
        switch self {
        case .right: return "Right"
        case .left: return "Left"
        }
    }
}

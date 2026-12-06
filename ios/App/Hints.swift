import Foundation

/// First-time hints. Each hint shows once per launch, one at a time.
final class Hints {
    static let showSeconds = 5.0
    /// Target this far away (manhattan) triggers the shortcut tip.
    static let shortcutDistance = 12

    private(set) var seen = Set<String>()
    private var queue: [String] = []
    private(set) var current: String?
    private(set) var timer = 0.0

    /// Queue a hint the first time its key fires; later calls are ignored.
    func trigger(_ key: String, _ text: String) {
        if seen.contains(key) { return }
        seen.insert(key)
        queue.append(text)
    }

    func hasSeen(_ key: String) -> Bool { seen.contains(key) }

    func update(_ dt: Double) {
        if current != nil {
            timer -= dt
            if timer <= 0 { current = nil }
        }
        if current == nil, !queue.isEmpty {
            current = queue.removeFirst()
            timer = Hints.showSeconds
        }
    }

    func dismiss() { current = nil }
}

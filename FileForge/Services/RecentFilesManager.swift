import Foundation
import Combine

class RecentFilesManager: ObservableObject {
    @Published var recentActions: [RecentAction] = []

    private let maxItems = 20
    private let storageKey = "recentActions"

    init() {
        load()
    }

    func add(toolName: String, toolIcon: String, filesCount: Int, outputFolder: String) {
        let action = RecentAction(
            toolName: toolName,
            toolIcon: toolIcon,
            filesCount: filesCount,
            outputFolder: outputFolder
        )
        recentActions.insert(action, at: 0)
        if recentActions.count > maxItems {
            recentActions = Array(recentActions.prefix(maxItems))
        }
        save()
    }

    func clear() {
        recentActions.removeAll()
        save()
    }

    private func save() {
        if let data = try? JSONEncoder().encode(recentActions) {
            UserDefaults.standard.set(data, forKey: storageKey)
        }
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: storageKey),
              let actions = try? JSONDecoder().decode([RecentAction].self, from: data) else { return }
        recentActions = actions
    }
}

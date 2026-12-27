import Foundation

final class LocalStore {
    private let defaults = UserDefaults.standard
    private let key = "classic-solitaire.app-data.v1"

    func load() -> StoredAppData {
        guard let data = defaults.data(forKey: key),
              let saved = try? JSONDecoder().decode(StoredAppData.self, from: data) else {
            return StoredAppData()
        }
        return saved
    }

    func save(_ value: StoredAppData) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }
}

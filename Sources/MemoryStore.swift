import Foundation

struct Encounter: Codable {
    let resident: String
    let date: Date
}
struct WorldSave: Codable {
    let id: Int
    let created: Date
    var x: Int = 5
    var y: Int = 8
    var room: Int? = nil // absent in R01 saves means town
    var visits: Int = 0
    var encounters: [Encounter] = []
}
struct ArchiveNote: Codable {
    let text: String
    let date: Date
}
struct SaveBook: Codable {
    var schema: Int = 1
    var current: WorldSave?
    var archived: [WorldSave] = []
    var notes: [ArchiveNote] = []
}
final class MemoryStore {
    static let shared = MemoryStore()
    private let defaults: UserDefaults
    private let key = "defacto.memory.v1"
    private(set) var book = SaveBook()
    private(set) var problem: String?
    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        if let raw = defaults.object(forKey: key) {
            guard let bytes = raw as? Data, let saved = try? JSONDecoder().decode(SaveBook.self, from: bytes), saved.schema == 1 else {
                problem = "Save cannot be read. Original data retained; writing disabled."
                return
            }
            book = saved
        } else if defaults.object(forKey: "oil.player.x") != nil || defaults.object(forKey: "oil.visits") != nil {
            var world = WorldSave(id: 1, created: Date())
            if defaults.object(forKey: "oil.player.x") != nil {
                world.x = defaults.integer(forKey: "oil.player.x")
                world.y = defaults.integer(forKey: "oil.player.y")
            }
            world.visits = max(0, defaults.integer(forKey: "oil.visits"))
            var migrated = book
            migrated.current = world
            _ = commit(migrated)
        }
    }
    @discardableResult private func commit(_ candidate: SaveBook) -> Bool {
        guard problem == nil else { return false }
        guard let bytes = try? JSONEncoder().encode(candidate) else { return false }
        defaults.set(bytes, forKey: key)
        book = candidate
        return true
    }
    @discardableResult func newWorld() -> Bool {
        guard problem == nil else { return false }
        var candidate = book
        if let old = candidate.current {
            guard candidate.archived.count < 20 else { return false }
            candidate.archived.append(old)
        }
        let id = (candidate.archived.map { $0.id }.max() ?? 0) + 1
        candidate.current = WorldSave(id: id, created: Date())
        return commit(candidate)
    }
    @discardableResult func position(_ x: Int, _ y: Int) -> Bool {
        location(room: book.current?.room ?? 0,x:x,y:y)
    }
    @discardableResult func location(room: Int,x: Int,y: Int) -> Bool {
        guard (0...2).contains(room) else { return false }
        let limit = room == 0 ? 12 : 6
        guard (0..<limit).contains(x), (0..<limit).contains(y), var current = book.current else { return false }
        if current.x == x && current.y == y && (current.room ?? 0) == room { return true }
        current.x = x; current.y = y; current.room = room == 0 ? nil : room
        var candidate = book; candidate.current = current
        return commit(candidate)
    }
    @discardableResult func encounter(_ resident: String) -> Bool {
        guard ["OP","SAELIS","FORM"].contains(resident), var current = book.current else { return false }
        current.visits += 1
        current.encounters.append(Encounter(resident: resident, date: Date()))
        if current.encounters.count > 100 { current.encounters.removeFirst(current.encounters.count - 100) }
        var candidate = book; candidate.current = current
        return commit(candidate)
    }
    @discardableResult func addNote(_ input: String) -> Bool {
        let value = input.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !value.isEmpty, value.count <= 500, book.notes.count < 200 else { return false }
        var candidate = book
        candidate.notes.append(ArchiveNote(text: value, date: Date()))
        return commit(candidate)
    }
}

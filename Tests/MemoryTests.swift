import Foundation
@main struct TestMemory {
    static func main() {
        let suite = "defacto.memory.tests." + UUID().uuidString
        let d = UserDefaults(suiteName:suite)!
        defer { d.removePersistentDomain(forName:suite) }
        let m = MemoryStore(defaults:d)
        precondition(m.book.current == nil)
        precondition(m.newWorld())
        precondition(m.position(4,8))
        precondition(!m.position(-1,8))
        precondition(m.encounter("SAELIS"))
        precondition(m.addNote("  Test design  "))
        precondition(!m.addNote("   "))
        precondition(!m.addNote(String(repeating:"a",count:501)))
        let reload = MemoryStore(defaults:d)
        precondition(reload.book.current?.x == 4)
        precondition(reload.book.current?.visits == 1)
        precondition(reload.book.notes.first?.text == "Test design")
        precondition(reload.location(room:2,x:3,y:4))
        precondition(!reload.location(room:2,x:6,y:4))
        precondition(!reload.location(room:3,x:0,y:0))
        let interior = MemoryStore(defaults:d)
        precondition(interior.book.current?.room == 2 && interior.book.current?.x == 3 && interior.book.current?.y == 4)
        precondition(reload.location(room:0,x:8,y:4))
        precondition(MemoryStore(defaults:d).book.current?.room == nil)
        precondition(reload.newWorld())
        precondition(reload.book.archived.first?.visits == 1)
        precondition(reload.book.current?.id == 2)
        precondition(reload.book.current?.visits == 0)
        precondition(reload.book.notes.count == 1)
        for _ in 0..<105 { precondition(reload.encounter("OP")) }
        precondition(reload.book.current?.encounters.count == 100)
        precondition(reload.book.current?.visits == 105)
        for _ in 0..<19 { precondition(reload.newWorld()) }
        precondition(!reload.newWorld())
        precondition(reload.book.archived.count == 20)
        let invalid = Data([0,1,2])
        d.set(invalid,forKey:"defacto.memory.v1")
        let corrupt = MemoryStore(defaults:d)
        precondition(corrupt.problem != nil && !corrupt.newWorld())
        precondition(d.data(forKey:"defacto.memory.v1") == invalid)
        d.removeObject(forKey:"defacto.memory.v1")
        d.set(9,forKey:"oil.player.x");d.set(7,forKey:"oil.player.y");d.set(13,forKey:"oil.visits")
        let migrated = MemoryStore(defaults:d)
        precondition(migrated.book.current?.x == 9)
        precondition(migrated.book.current?.visits == 13)
        precondition(d.integer(forKey:"oil.visits") == 13)
        print("PASS: save reload, legacy migration, safe new world, archive limits, notes, bounded encounters, corrupt-save protection")
    }
}

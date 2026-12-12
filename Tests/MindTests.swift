import Foundation
@main struct MindTests{
    static func main(){
        let suite="defacto.mind.tests.\(UUID().uuidString)"
        let d=UserDefaults(suiteName:suite)!
        defer{d.removePersistentDomain(forName:suite)}
        let store=GuffMindStore(defaults:d)
        let legacy=[GuffTurn(resident:"FORM",question:"Design the copper roof",answer:"I invented a finished product",provider:"CORTEX · Neural"),GuffTurn(resident:"OP",question:"OP private legacy request",answer:"x"),GuffTurn(resident:"FORM",question:"REMOTE SECRET REQUEST",answer:"secret",provider:"MODEL LINK")]
        precondition(store.prepare(world:1,legacy:legacy))
        let seed=store.execute(world:1,resident:"FORM",command:.recall("copper roof")).0
        precondition(seed.contains("Design the copper roof") && !seed.contains("invented a finished product"))
        precondition(GuffMindStore.command("remember that the roof is terracotta") == .remember("the roof is terracotta"))
        precondition(GuffMindStore.command("don't remember: nonsense")==nil)
        precondition(GuffMindStore.command("what do you remember about roof?") == .recall("roof"))
        precondition(store.execute(world:1,resident:"FORM",command:.remember("Keep the terracotta roof")).1)
        precondition(store.execute(world:1,resident:"FORM",command:.correction("Do not turn the roof blue")).1)
        precondition(store.execute(world:1,resident:"FORM",command:.goal("Design a warm town")).1)
        for i in 0..<180{
            precondition(store.observe(world:1,turn:GuffTurn(resident:"FORM",question:"Test unrelated scene number \(i)",answer:"fabricated assistant claim",provider:"CORTEX · Neural")))
        }
        let reopened=GuffMindStore(defaults:d)
        precondition(reopened.prepare(world:1,legacy:legacy))
        let snap=reopened.snapshot(world:1,resident:"FORM",query:"roof")!
        precondition(snap.goal=="Design a warm town")
        precondition(snap.context.joined().contains("terracotta") && snap.context.joined().contains("Do not turn"))
        precondition(!snap.context.joined().contains("fabricated assistant claim"))
        precondition(!reopened.execute(world:1,resident:"OP",command:.recall("roof")).0.contains("terracotta"))
        precondition(!reopened.execute(world:2,resident:"FORM",command:.recall("roof")).0.contains("terracotta"))
        precondition(reopened.execute(world:1,resident:"FORM",command:.recall("remote secret")).0.contains("don't have"))
        precondition(reopened.execute(world:1,resident:"FORM",command:.clearGoal).1)
        precondition(reopened.snapshot(world:1,resident:"FORM",query:"roof")!.goal==nil)
        precondition(reopened.observe(world:1,turn:GuffTurn(resident:"FORM",question:"research memory retrieval",answer:String(repeating:"Long research interpretation. ",count:70)+"\nSources: https://example.org",provider:"WORK · Research")))
        let report=reopened.execute(world:1,resident:"FORM",command:.recall("retrieval")).0
        precondition(report.contains("not independently verified") && report.contains("https://example.org"))
        precondition(reopened.observe(world:1,turn:GuffTurn(resident:"FORM",question:"I meant warmer lighting",answer:"understood")))
        precondition(reopened.execute(world:1,resident:"FORM",command:.recall("warmer lighting")).0.contains("recorded correction"))
        for i in 0..<40{precondition(reopened.execute(world:3,resident:"FORM",command:.remember("Pinned \(i)")).1)}
        precondition(!reopened.execute(world:3,resident:"FORM",command:.remember("Overflow")).1)
        precondition(reopened.execute(world:3,resident:"FORM",command:.recall("pinned 0")).0.contains("Pinned 0"))
        let corrupt=Data("invalid json".utf8)
        d.set(corrupt,forKey:"defacto.mind.v1.4")
        precondition(!reopened.prepare(world:4,legacy:legacy))
        precondition(!reopened.execute(world:4,resident:"FORM",command:.remember("do not overwrite")).1)
        precondition(d.data(forKey:"defacto.mind.v1.4")==corrupt)
        let bytes=d.data(forKey:"defacto.mind.v1.1")!
        let book=try! JSONDecoder().decode(MindBook.self,from:bytes)
        precondition(book.residents["FORM"]!.records.filter{!$0.pinned}.count==80)
        precondition(book.residents["FORM"]!.records.filter{$0.pinned}.count==3)
        print("PASS: legacy seed, 180-turn eviction, persistent explicit notes and corrections, independent resident/world scope, remote exclusion, grounded receipts, goal clear, capacity and corruption protection")
    }
}

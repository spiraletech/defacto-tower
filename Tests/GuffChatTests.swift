import Foundation
@main struct GuffChatTests {
    static func main(){
        let suite="guff.chat.test."+UUID().uuidString
        let defaults=UserDefaults(suiteName:suite)!
        defer{defaults.removePersistentDomain(forName:suite)}
        let store=GuffChatStore(defaults:defaults), mock=GuffMock()
        let ctx=GuffContext(room:1,x:2,y:5,visits:3,notes:["Keep floorplan"],recent:[])
        precondition(GuffDirectory.names.count==32 && Set(GuffDirectory.names).count==32)
        precondition(mock.respond(resident:"OP",message:"where are we",context:ctx).contains("EtherTech"))
        precondition(!mock.respond(resident:"FORM",message:"Yoo",context:ctx).contains("I received your message"))
        precondition(mock.respond(resident:"SAELIS",message:"memory",context:ctx).contains("Keep floorplan"))
        precondition(mock.respond(resident:"OP",message:"repo list",context:ctx).contains("scalpeleq"))
        precondition(mock.respond(resident:"OP",message:"guff",context:ctx).contains("No live inference"))
        precondition(mock.respond(resident:"OP",message:"what next",context:ctx) != mock.respond(resident:"FORM",message:"what next",context:ctx))
        for i in 0..<1000 {
            let t=GuffTurn(resident:"OP",question:"question \(i)",answer:"mock")
            precondition(store.append(world:1,turn:t))
        }
        let reopened=GuffChatStore(defaults:defaults)
        precondition(reopened.history(world:1).count==60)
        precondition(reopened.history(world:1).last?.question=="question 999")
        precondition(reopened.history(world:2).isEmpty)
        precondition(!store.append(world:1,turn:GuffTurn(resident:"OP",question:String(repeating:"x",count:2049),answer:"mock")))
        let corrupt=Data([0,1,2]);defaults.set(corrupt,forKey:"defacto.chat.v1.3")
        precondition(!store.append(world:3,turn:GuffTurn(resident:"OP",question:"hi",answer:"mock")))
        precondition(defaults.data(forKey:"defacto.chat.v1.3")==corrupt)
        let legacy = try! JSONDecoder().decode(GuffTurn.self,from:Data(#"{"resident":"FORM","question":"u there?","answer":"🎨"}"#.utf8))
        let fresh = GuffTurn(resident:"FORM",question:"typos",answer:"line 1\nline 2",provider:"DEV · 001",entryID:"XYZ",recordedAt:"now",recordedBuild:"26")
        precondition(store.append(world:4,turn:fresh))
        let saved = reopened.history(world:4)
        precondition(saved == [fresh])
        let log = SeshLog.render(world:4,resident:"FORM",rows:[legacy]+saved+[GuffTurn(resident:"OP",question:"secret",answer:"private")],pending:fresh)!
        for word in ["Dev Log 001","legacy","🎨","XYZ","UNSAVED","line 1\nline 2","DEV · 001"] { precondition(log.contains(word)) }
        precondition(!log.contains("secret") && SeshLog.render(world:4,resident:"OP",rows:saved,pending:fresh) == nil)
        print("PASS: mock context, 32 public repository names, role proposals, 1000 bounded turns, persistence, invalid input and corrupt-save protection")
    }
}

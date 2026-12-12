import Foundation
@main struct GuffLinkTests {
    static func main() throws {
        let endpoint="https://example.com/v1/chat/completions"
        let c=GuffLinkConfig(endpoint:endpoint,model:"local-model")!
        for bad in ["http://example.com/v1/chat/completions","https://user:secret@example.com/v1/chat/completions","https://example.com/v1/chat/completions?key=secret","https://example.com/foo","https://example.com/v1/chat/completions#x"] {
            precondition(GuffLinkConfig(endpoint:bad,model:"local-model")==nil)
        }
        let ctx=GuffContext(room:1,x:2,y:5,visits:3,notes:["DO_NOT_SEND_PRIVATE_NOTE"],recent:[GuffTurn(resident:"OP",question:"hi",answer:"hello",provider:"MODEL LINK"),GuffTurn(resident:"OP",question:"local",answer:"LOCAL_HISTORY_SECRET",provider:"GUFF LEXICON"),GuffTurn(resident:"FORM",question:"OTHER_NPC_SECRET",answer:"hidden",provider:"MODEL LINK")],residentObjective:"PRIVATE_MIND_GOAL",residentMemory:["PRIVATE_MIND_RECORD"])
        let req=try GuffModelLink.request(config:c,token:"test-token",resident:"OP",message:"What next?",context:ctx)
        let body=String(data:req.httpBody!,encoding:.utf8)!
        precondition(req.httpMethod=="POST" && req.value(forHTTPHeaderField:"Authorization")=="Bearer test-token")
        precondition(body.contains("EtherTech") && body.contains("What next?") && body.contains("scalpeleq") && body.contains("hello"))
        precondition(!body.contains("DO_NOT_SEND_PRIVATE_NOTE") && !body.contains("OTHER_NPC_SECRET") && !body.contains("LOCAL_HISTORY_SECRET") && !body.contains("test-token") && !body.contains("PRIVATE_MIND_GOAL") && !body.contains("PRIVATE_MIND_RECORD"))
        let ok=Data(#"{"choices":[{"message":{"role":"assistant","content":"  Hello Director  "}}]}"#.utf8)
        let answer=try GuffModelLink.decode(ok)
        precondition(answer=="Hello Director")
        for invalid in [Data(),Data(#"{"choices":[]}"#.utf8),Data(#"{"choices":[{"message":{"role":"assistant","content":" "}}]}"#.utf8),Data(repeating:65,count:65_537)]{
            do{_ = try GuffModelLink.decode(invalid);preconditionFailure("invalid accepted")}catch{}
        }
        let old=Data(#"{"resident":"OP","question":"hi","answer":"hello"}"#.utf8)
        let decoded=try JSONDecoder().decode(GuffTurn.self,from:old)
        precondition(decoded.provider==nil)
        print("PASS: HTTPS configuration, bounded model request, private context exclusion, response validation, legacy turn decoding")
    }
}

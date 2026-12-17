import Foundation
@main struct BanterTests{
    static func main(){
        let ctx=GuffContext(room:0,x:0,y:0,visits:0,notes:[],recent:[])
        for q in ["LMAO","LMFAO bro","hahaha"]{precondition(GuffBanter.kind(q) == .laugh)}
        precondition(GuffBanter.kind("yo bro") == .greeting)
        precondition(GuffBanter.kind("how u doing?") == .checkIn)
        precondition(GuffBanter.kind("you funny as fuck") == .praise)
        precondition(GuffBanter.kind("fuck you lol") == .ribbing)
        precondition(GuffBanter.kind("roast me") == .joke)
        for q in ["fix this fucking build lol","why the fuck did it crash","research fucking language models","remember that the roof is red","correction: your memory is wrong","fuck you","no that is wrong","what bugs lol","save note: lmao","preview dusk lighting"]{
            precondition(GuffBanter.kind(q)==nil)
        }
        let residents=["OP","SAELIS","FORM"]
        let replies=residents.map{GuffBanter.fallback(resident:$0,kind:.laugh,context:ctx)}
        precondition(Set(replies).count==3)
        for name in residents{
            var c=ctx
            let first=GuffBanter.fallback(resident:name,kind:.ribbing,context:c)
            c=GuffContext(room:0,x:0,y:0,visits:0,notes:[],recent:[GuffTurn(resident:name,question:"fuck you lol",answer:first)])
            precondition(GuffBanter.fallback(resident:name,kind:.ribbing,context:c) != first)
            precondition(GuffBanter.style(name).contains("serious requests"))
        }
        func response(_ name:String,_ q:String,_ turns:[GuffTurn]) -> String? {
            GuffSocial.reply(name,q,GuffContext(room:2,x:0,y:0,visits:1,notes:[],recent:turns,lighting:"dusk"))
        }
        func turn(_ q:String) -> GuffTurn { GuffTurn(resident:"OP",question:q,answer:"private text") }
        let roast = turn("fuck you lol"), fight = turn("fuck you"), fries = turn("i owe you fries")
        precondition(response("OP","yo",[roast]) != response("OP","yo",[fight]))
        precondition(response("OP","yo",[fight,turn("my bad")]) == nil)
        precondition(response("FORM","yo",[roast]) == nil)
        precondition(response("OP","yo",[fries])?.contains("fries") == true)
        precondition(response("OP","yo",[fries,turn("here's your fries")])?.contains("fries") != true)
        let peer = response("FORM","how's OP?",[roast])
        precondition(peer != nil && peer != response("FORM","how's OP?",[]) && peer?.contains("private") == false)
        precondition(response("OP","where the fuck are we?",[])?.contains("SafeHouse") == true)
        for q in ["fix this fucking bug lol","fuck you why did it crash","research fries","remember my promise","I need help"] {
            precondition(response("OP",q,[fight,fries]) == nil)
        }
        for name in residents {
            var rows = [GuffTurn]()
            for _ in 0..<20 {
                let c = GuffContext(room:0,x:0,y:0,visits:1,notes:[],recent:rows)
                let answer = GuffBanter.fallback(resident:name,kind:.joke,context:c)
                precondition(answer != rows.last?.answer)
                rows.append(GuffTurn(resident:name,question:"roast me",answer:answer))
            }
        }
        print("PASS: slang and profanity recognition, playful versus technical routing, role-specific voices, nonrepeating offline banter")
    }
}

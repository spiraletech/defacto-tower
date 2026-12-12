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
        print("PASS: slang and profanity recognition, playful versus technical routing, role-specific voices, nonrepeating offline banter")
    }
}

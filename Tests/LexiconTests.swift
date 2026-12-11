import Foundation
@main struct LexiconTests {
    static func main(){
        let engine=GuffLexicon()
        func ctx(_ recent:[GuffTurn]=[])->GuffContext{GuffContext(room:1,x:2,y:5,visits:4,notes:["Keep floorplan"],recent:recent)}
        precondition(LexiconUnits.split("Hi, Ether!")==["Hi",",","Ether","!"])
        precondition(LexiconUnits.split("a  b\nc").count==3)
        let fixtures:[(String,String)]=[("Yoo","greeting"),("what next","engineering"),("where are we","location"),("memory","memory"),("repo list","directory"),("generate text","intelligence"),("design a sprite","design"),("do u love this game","game"),("quasar","unknown"),("address","unknown")]
        for (q,topic) in fixtures{
            let r=engine.generate(resident:"OP",message:q,context:ctx())
            precondition(r.topic==topic,"wrong topic: \(q) -> \(r.topic)")
            precondition(r.units==LexiconUnits.split(r.text).count && r.units<=GuffLexicon.maxUnits)
            if topic=="unknown"{precondition(r.score<GuffLexicon.threshold)}
        }
        let directory=engine.generate(resident:"OP",message:"repo list",context:ctx())
        precondition(directory.text.contains("scalpeleq") && directory.text.contains("DATAMININGAI"))
        let a=engine.generate(resident:"OP",message:"what next",context:ctx())
        let b=engine.generate(resident:"FORM",message:"what next",context:ctx())
        precondition(a.text != b.text)
        let follow=engine.generate(resident:"OP",message:"continue",context:ctx([GuffTurn(resident:"OP",question:"what next",answer:a.text)]))
        precondition(follow.topic=="engineering" && follow.text != a.text)
        let repeatResult=engine.generate(resident:"OP",message:"what next",context:ctx([GuffTurn(resident:"OP",question:"what next",answer:a.text)]))
        precondition(repeatResult.text != a.text)
        let recall=engine.generate(resident:"SAELIS",message:"memory",context:ctx())
        precondition(recall.text.contains("Keep floorplan"))
        let started=Date()
        for i in 0..<1000{
            let r=engine.generate(resident:["OP","SAELIS","FORM"][i%3],message:fixtures[i%fixtures.count].0,context:ctx())
            precondition(!r.text.isEmpty && r.units<=192 && r.text.utf8.count<=4096)
        }
        print("PASS: lexical units, topic thresholds, unknown handling, directory, persona divergence, follow-up, non-repetition, 1000 bounded generations; elapsed \(Date().timeIntervalSince(started)) seconds on CI host")
    }
}

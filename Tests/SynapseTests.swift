import Foundation
@main struct SynapseTests {
    static func main(){
        let e=GuffSynapse()
        let notes=["Approved terracotta roof","Keep the 6x6 floorplan","Unrelated music session"]
        func ctx(_ history:[GuffTurn]=[],_ n:[String]=notes)->GuffContext{
            GuffContext(room:1,x:2,y:5,visits:4,notes:n,recent:history)
        }
        let ranked=SynapseLeech.retrieve(query:"remember roof",notes:notes)
        precondition(ranked==0)
        precondition(SynapseLeech.retrieve(query:"recall quasar",notes:notes)==nil)
        let multi=e.generate(resident:"OP",message:"where are we and repo list",context:ctx())
        precondition(Set(multi.evidence.map{$0.topic})==Set(["location","directory"]))
        precondition(multi.text.contains("EtherTech") && multi.text.contains("scalpeleq"))
        let recall=e.generate(resident:"SAELIS",message:"remember roof",context:ctx())
        precondition(recall.text.contains(notes[0]) && !recall.text.contains(notes[2]))
        precondition(recall.evidence.first(where:{$0.topic=="memory"})?.noteIndex==0)
        let miss=e.generate(resident:"SAELIS",message:"recall quasar",context:ctx())
        precondition(miss.text.contains("no relevant note") && !miss.text.contains(notes[2]))
        let unknown=e.generate(resident:"OP",message:"quasar",context:ctx())
        precondition(unknown.evidence.isEmpty)
        let a=e.generate(resident:"OP",message:"what next",context:ctx())
        let history=[GuffTurn(resident:"OP",question:"what next",answer:a.text),GuffTurn(resident:"FORM",question:"design sprite",answer:"unrelated")]
        let follow=e.generate(resident:"OP",message:"continue!",context:ctx(history))
        precondition(follow.evidence.first?.topic=="engineering" && follow.text != a.text)
        let repeatResult=e.generate(resident:"OP",message:"what next",context:ctx(history))
        precondition(repeatResult.text != a.text && repeatResult.attempts<=3)
        precondition(!SynapseZenkai.valid(String(repeating:"x ",count:193)))
        precondition(!SynapseZenkai.valid(String(repeating:"x",count:4097)))
        precondition(SynapseZenkai.compose(["same","same"])=="same")
        let prompts=["yoo","what next","remember roof","recall quasar","where are we and repo list","design sprite and test code","generate text and memory","quasar","continue!","do u love this game","repo list and memory and design and code"]
        let start=Date()
        for i in 0..<1000{
            let r=e.generate(resident:["OP","SAELIS","FORM"][i%3],message:prompts[i%prompts.count],context:ctx(history))
            precondition(r.verified && r.units==LexiconUnits.split(r.text).count && r.units<=192 && r.attempts<=3 && r.evidence.count<=3)
        }
        print("PASS: ranked note retrieval, missing evidence, multi-topic composition, resident-specific follow-up, duplicate rejection, bounded repair, 1000 generations in \(Date().timeIntervalSince(start))s (CI host)")
    }
}

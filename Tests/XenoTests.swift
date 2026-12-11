import Foundation
@main struct XenoTests {
    static func main(){
        let x=GuffXeno()
        let notes=["Keep the roof terracotta","Private unrelated note"]
        func ctx(_ recent:[GuffTurn]=[])->GuffContext{
            GuffContext(room:0,x:3,y:4,visits:5,notes:notes,recent:recent)
        }
        for q in ["Ey","ey!","Yo","Yooo","hey","Ayy"]{
            let p=x.program(q)
            precondition(p.intent == .greeting && p.word==0x1000)
            let r=x.local(resident:"FORM",message:q,context:ctx(),neuralReady:false)
            precondition(r.text.contains("Ether") && r.units<20)
        }
        for q in ["Ok hows the system then","okay how's the system?","How is the system","system status","is the engine working?"]{
            let p=x.program(q)
            precondition(p.intent == .status,"status miss: \(q)")
            let r=x.local(resident:"FORM",message:q,context:ctx(),neuralReady:false)
            precondition(r.text.contains("XENO R08") && r.text.contains("isn't ready"))
        }
        precondition(x.program("how are u").intent == .social)
        precondition(x.program("wym").intent == .continuation)
        precondition(x.program("thanks").intent == .gratitude)
        precondition(x.program("I meant the roof").intent == .correction)
        precondition(x.program("who are you").intent == .identity)
        precondition(x.program("quasar").intent == .clarification)
        precondition(x.program("where are we and repo list").topics.count==2)
        let multi=x.local(resident:"OP",message:"where are we and repo list",context:ctx(),neuralReady:false)
        precondition(multi.text.contains("Main Avenue") && multi.text.contains("scalpeleq"))
        let history=[GuffTurn(resident:"FORM",question:"LOCAL_FORM_HISTORY",answer:"form reply"),GuffTurn(resident:"OP",question:"OTHER_RESIDENT_SECRET",answer:"secret"),GuffTurn(resident:"FORM",question:"REMOTE_HISTORY_SECRET",answer:"remote",provider:"MODEL LINK")]
        let prompt=x.neuralPrompt(resident:"FORM",message:"remember roof",context:ctx(history))
        precondition(prompt.contains("Keep the roof terracotta") && prompt.contains("LOCAL_FORM_HISTORY"))
        precondition(!prompt.contains("Private unrelated note") && !prompt.contains("OTHER_RESIDENT_SECRET") && !prompt.contains("REMOTE_HISTORY_SECRET"))
        precondition(GuffXeno.validatedNeural("")==nil)
        precondition(GuffXeno.validatedNeural("Hello, Ether.")=="Hello, Ether.")
        precondition(GuffXeno.validatedNeural(String(repeating:"z",count:5000))==nil)
        let questions=["Ey","Ok hows the system then","how are u","wym","thanks","I meant the roof","who are you","quasar","where are we and repo list","remember roof","design a sprite","what next","lol"]
        for i in 0..<1000 {
            let r=x.local(resident:["FORM","OP","SAELIS"][i%3],message:questions[i%questions.count],context:ctx(history),neuralReady:false)
            precondition(SynapseZenkai.valid(r.text) && !r.text.contains("I don't have enough local knowledge for that question"))
        }
        print("PASS: exact R07.1 device failure inputs, paraphrase opcode equivalence, social/correction/continuation routes, context isolation, output bounds, 1000 local turns")
    }
}

import Foundation
@main struct GroundingTests {
    static func main(){
        let ctx=GuffContext(room:0,x:3,y:4,visits:2,notes:[],recent:[
            GuffTurn(resident:"OP",question:"OTHER_NPC_SECRET",answer:"other"),
            GuffTurn(resident:"FORM",question:"Mwahahha yes",answer:"That's great to hear!"),
            GuffTurn(resident:"FORM",question:"What did we decide?",answer:"Keep the floorplans.",provider:"PRISM · Neural")
        ])
        for resident in ["OP","SAELIS","FORM"]{
            for q in ["Are u happy u can talk now","Are you glad you can speak now?","How do you feel about being able to talk?"]{
                let f=GuffGrounding.frame(resident:resident,message:q,context:ctx)
                precondition(f.speaker=="Ether" && f.listener==resident && f.act == .social && f.subject=="the ability to converse")
                let text=GuffGrounding.fallback(frame:f,context:ctx,neuralReady:true)
                precondition(text.contains("Ether") && text.contains("talk") && GuffGrounding.rejection(text,frame:f,context:ctx)==nil)
            }
        }
        let f=GuffGrounding.frame(resident:"FORM",message:"Are u happy u can talk now",context:ctx)
        precondition(GuffGrounding.rejection("I'm here to help, OP! If there's anything you need assistance with, feel free to ask.",frame:f,context:ctx)=="participant mismatch")
        precondition(GuffGrounding.rejection("I'm here to help, Ether! Feel free to ask.",frame:f,context:ctx)=="generic offer instead of answer")
        precondition(GuffGrounding.identityDrift("I'm OP. What are we doing?",resident:"FORM"))
        precondition(!GuffGrounding.identityDrift("We can ask OP to check the code.",resident:"FORM"))
        precondition(!GuffGrounding.identityDrift("I'm FORM. Hey, Ether!",resident:"FORM"))
        let prompt=GuffGrounding.prompt(frame:f,context:ctx)
        precondition(prompt.contains("Speaker: Ether. Addressee: FORM.") && prompt.contains(f.original) && !prompt.contains("OTHER_NPC_SECRET") && prompt.contains("Keep the floorplans.") && !prompt.contains("That's great to hear!"))
        precondition(GuffGrounding.preview("can you preview dusk lighting?") == .dusk)
        precondition(GuffGrounding.preview("preview lighting moonlight") == .moonlight)
        precondition(GuffGrounding.preview("restore original lighting") == .original)
        precondition(GuffGrounding.preview("don't preview dusk lighting")==nil)
        precondition(GuffGrounding.preview("what is dusk lighting")==nil)
        precondition(GuffGrounding.preview("preview lighting delete")==nil)
        print("PASS: exact R09 device failure, participant binding, pragmatic social paraphrases, generic-offer rejection, resident context isolation, reversible preview intent boundaries")
    }
}

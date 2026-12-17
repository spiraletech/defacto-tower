import Foundation
@main struct CortexTests {
    static func main(){
        let bad="I've been working on the system and it's getting more fluid, but there are still some bugs that need to be fixed. I'll keep you updated as soon as I have a solution."
        let recent=[GuffTurn(resident:"FORM",question:"Updates about the system",answer:bad,provider:"PRISM · Neural"),
                    GuffTurn(resident:"OP",question:"PRIVATE OTHER FOCUS",answer:"other"),
                    GuffTurn(resident:"FORM",question:"Design a warmer town palette",answer:"Try warm light",provider:"PRISM · Neural"),
                    GuffTurn(resident:"FORM",question:"preview dusk lighting",answer:"Applied temporary dusk preview.",provider:"WORK · World preview")]
        let ctx=GuffContext(room:0,x:3,y:4,visits:2,notes:[],recent:recent,lighting:"dusk")
        precondition(GuffCortex.direct(resident:"OP",message:"Updates about the system",context:ctx)?.hasPrefix("R14 ") == true)
        precondition(GuffCortex.request("Updates about the system",context:ctx) == .status)
        for q in ["What bugs","Which issues are left?","Any defects?","What is broken?"]{
            let answer=GuffCortex.direct(resident:"FORM",message:q,context:ctx)
            precondition(answer != nil && answer!.contains("truncated") && answer!.contains("repeated"))
        }
        let frame=GuffGrounding.frame(resident:"FORM",message:"What bugs",context:ctx)
        precondition(GuffCortex.unsupportedWork(bad))
        precondition(GuffCortex.rejection("Well, "+bad,frame:frame,context:ctx) != nil)
        precondition(GuffCortex.similarity("Well, "+bad,bad)>0.9)
        let repeated="The roof should use a muted warm terracotta color and the door should stay aligned with the existing floorplan."
        let duplicateContext=GuffContext(room:0,x:0,y:0,visits:0,notes:[],recent:[GuffTurn(resident:"FORM",question:"design the roof",answer:repeated)])
        let duplicateFrame=GuffGrounding.frame(resident:"FORM",message:"what about the windows",context:duplicateContext)
        precondition(GuffCortex.rejection("Well, "+repeated,frame:duplicateFrame,context:duplicateContext)=="near-duplicate of a recent response")
        precondition(!GuffCortex.unsupportedWork("I could propose a test for the renderer."))
        precondition(GuffCortex.request("research bugs in transformers",context:ctx) == .dialogue)
        let state=GuffCortex.state(resident:"FORM",context:ctx)
        precondition(state.objective=="Design a warmer town palette" && state.lighting=="dusk" && state.receipts.count==1)
        var memoryContext=ctx
        memoryContext.residentObjective="Preserve the roof"
        memoryContext.residentMemory=["#1 Ether correction: Keep terracotta"]
        let memoryPrompt=GuffCortex.prompt(frame:frame,context:memoryContext)
        precondition(memoryPrompt.contains("Preserve the roof") && memoryPrompt.contains("Keep terracotta"))
        let prompt=GuffCortex.prompt(frame:frame,context:ctx)
        precondition(!prompt.contains("PRIVATE OTHER FOCUS") && !prompt.contains(bad))
        precondition(GuffCortex.direct(resident:"FORM",message:"what have you done",context:ctx)!.contains("dusk"))
        precondition(GuffCortex.direct(resident:"SAELIS",message:"what have you done",context:ctx)!.contains("haven't completed"))
        precondition(GuffCortex.validReply(String(repeating:"word ",count:300)))
        precondition(!GuffCortex.validReply(String(repeating:"word ",count:385)))
        let examples=["Short.","One long message without any lost words. "+String(repeating:"🎨 café\n  ",count:100),String(repeating:"x",count:4096),"\n\n  whitespace  "]
        for sample in examples{
            for limit in [1,12,64,200]{
                let pages=SpeechPages.split(sample){$0.count<=limit}
                precondition(pages.joined()==sample && pages.allSatisfy{!$0.isEmpty && $0.count<=limit})
            }
        }
        print("PASS: R10 device regression, near-duplicate detection, unsupported work, role-specific objectives and receipts, lossless Unicode speech pagination")
    }
}

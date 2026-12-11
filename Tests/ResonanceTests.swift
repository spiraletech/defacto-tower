import Foundation
@main struct ResonanceTests {
    static func main()async throws{
        let ctx=GuffContext(room:0,x:3,y:4,visits:2,notes:[],recent:[])
        precondition(GuffResonance.immediate(resident:"FORM",message:"Eyy",context:ctx)=="Ey, Ether!")
        for q in ["Hahaha nice u working better eh?","Dont repeat me","Bruh what","Explain urself"] {
            let r=GuffResonance.immediate(resident:"FORM",message:q,context:ctx)
            precondition(r != nil && !GuffResonance.bad(r!,message:q,recent:[],resident:"FORM"))
        }
        precondition(GuffResonance.bad("Bruh, what?",message:"Bruh what",recent:[],resident:"FORM"))
        precondition(GuffResonance.bad("Hey there! What's up?",message:"Explain urself",recent:[],resident:"FORM"))
        let prior=[GuffTurn(resident:"FORM",question:"hello",answer:"Hey there! What's up?")]
        precondition(GuffResonance.bad("Hey there! What's up?",message:"Eyy",recent:prior,resident:"FORM"))
        precondition(GuffResonance.action("research chat templates") == .research("chat templates"))
        precondition(GuffResonance.action("check repo GOLF-GUFF") == .repository("GOLF-GUFF"))
        precondition(GuffResonance.action("save note: Preserve canon") == .saveNote("Preserve canon"))
        precondition(GuffResonance.action("don't research this") == .chat)
        let url=try GuffResearch.wikiURL("AI & research")
        let query=URLComponents(url:url,resolvingAgainstBaseURL:false)!.queryItems!
        precondition(url.host=="en.wikipedia.org" && query.contains(URLQueryItem(name:"srsearch",value:"AI & research")))
        do{_ = try GuffResearch.repoURL("../private");preconditionFailure("invalid repo accepted")}catch{}
        let id=try GuffResearch.decodeSearch(Data(#"{"query":{"search":[{"title":"Test","pageid":123}]}}"#.utf8))
        precondition(id==123)
        let rec=try GuffResearch.decodeExtract(Data(#"{"query":{"pages":[{"title":"Test","pageid":123,"extract":"Actual source fixture."}]}}"#.utf8),expectedID:id)
        precondition(rec.reply.contains("Actual source fixture.") && rec.source=="https://en.wikipedia.org/?curid=123")
        let repo=try GuffResearch.decodeRepo(Data(#"{"full_name":"spiraletech/GOLF-GUFF","description":"Kernel","html_url":"https://github.com/spiraletech/GOLF-GUFF","default_branch":"main","pushed_at":"2026-12-01","archived":false,"private":false}"#.utf8),expectedName:"GOLF-GUFF")
        precondition(repo.reply.contains("main") && repo.reply.contains("not a code audit"))
        precondition(GuffResonance.action("can you research chat templates") == .research("chat templates"))
        precondition(GuffResonance.action("search hugging face for Qwen") == .modelSearch("Qwen"))
        let modelURL=try GuffResearch.modelURL("Qwen")
        precondition(modelURL.host=="huggingface.co")
        let model=try GuffResearch.decodeModels(Data(#"[{"id":"Qwen/test","pipeline_tag":"text-generation","private":false}]"#.utf8),topic:"Qwen")
        precondition(model.reply.contains("Qwen/test") && model.source.hasPrefix("https://huggingface.co/models?"))
        if CommandLine.arguments.contains("--live"){
            let repo=try await GuffResearch.run(.repository("GOLF-GUFF"))
            precondition(repo.title.lowercased()=="spiraletech/golf-guff")
            let wiki=try await GuffResearch.run(.research("Retrieval augmented generation"))
            precondition(wiki.source.hasPrefix("https://en.wikipedia.org/") && !wiki.excerpt.isEmpty)
            let models=try await GuffResearch.run(.modelSearch("Qwen"))
            precondition(models.source.hasPrefix("https://huggingface.co/") && !models.excerpt.isEmpty)
            print("PASS: live HTTPS public research, GitHub and Hugging Face sources returned")
        }
        print("PASS: device failure turns, echo and greeting rejection, explicit task routing, encoded public queries, repo allowlist, source receipt decoding")
    }
}

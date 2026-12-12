import Foundation
@main struct ResearchPlanTests{
    static func main()async throws{
        let c=GuffContext(room:0,x:0,y:0,visits:0,notes:["PRIVATE_NOTE"],recent:[])
        let action=GuffResonance.action("Look up research how to better the system then")
        guard case .research(let topic)=action else{preconditionFailure("routing")}
        let p=try ResearchPlan.resolve(topic,context:c)
        precondition(p.projectScoped && p.background=="Retrieval augmented generation" && !p.scholarly.contains("PRIVATE_NOTE"))
        let ordinary=try ResearchPlan.resolve("improve the immune system",context:c)
        precondition(!ordinary.projectScoped)
        do{_ = try ResearchPlan.resolve("this",context:c);preconditionFailure("ambiguous accepted")}catch{}
        let search=Data(#"{"query":{"search":[{"title":"Sensory processing","pageid":1},{"title":"Retrieval-augmented generation","pageid":2}]}}"#.utf8)
        let id=try GuffResearch.rankedSearch(search,topic:p.background)
        precondition(id==2)
        let invalid=Data(#"{"query":{"search":[{"title":"Sensory processing","pageid":1}]}}"#.utf8)
        do{_ = try GuffResearch.rankedSearch(invalid,topic:p.background);preconditionFailure("irrelevant accepted")}catch{}
        let data=Data(#"{"message":{"items":[{"DOI":"10.1234/a","title":["Sensory processing"]},{"DOI":"10.1234/b","title":["Generative agents: interactive simulacra of human behavior"],"abstract":"<p>Agents use memory.</p>"},{"DOI":"10.1234/b","title":["Generative agents interactive simulacra"]}]}}"#.utf8)
        let papers=try GuffResearch.decodeScholarly(data,topic:p.scholarly)
        precondition(papers.count==1 && papers[0].source=="https://doi.org/10.1234/b" && !papers[0].excerpt.contains("<p>"))
        precondition(GuffResearch.completeExcerpt("A complete sentence. "+String(repeating:"next ",count:30),limit:40)=="A complete sentence.")
        let bundle=ResearchBundle(plan:p,sources:papers,limitations:["Fixture limitation"])
        let report=bundle.report(synthesis:nil)
        precondition(report.contains("https://doi.org/10.1234/b") && report.contains("Fixture limitation") && report.contains("proposed experiment"))
        if CommandLine.arguments.contains("--live"){
            let live=try await GuffResearch.investigate(p)
            precondition(!live.sources.isEmpty)
            print("LIVE R12: \(live.sources.count) sources; limitations: \(live.limitations)")
            for source in live.sources{print(source.title+" "+source.source)}
        }
        print("PASS: screenshot query resolution, unrelated subject preservation, relevance, scholarly metadata, duplicate rejection, sentence boundaries and evidence fallback")
    }
}

import Foundation

enum GuffResearchError:LocalizedError{
    case invalidQuery, response, http(Int), tooLarge, noResults, ambiguous
    var errorDescription:String?{
        switch self{
        case .invalidQuery:return "Enter a public research topic of 1–200 characters."
        case .response:return "Unexpected source response."
        case .http(let code):return "Source returned HTTP \(code)."
        case .tooLarge:return "Source exceeded the research download limit."
        case .noResults:return "No sufficiently relevant source found."
        case .ambiguous:return "Which system or topic should I research?"
        }
    }
}
struct GuffResearch {
    struct Receipt {
        let title:String
        let excerpt:String
        let source:String
        var reply:String {"\(title)\n\(excerpt)\nSource: \(source)"}
    }
    private struct SearchEnvelope:Decodable {
        struct Query:Decodable {
            struct Hit:Decodable{let title:String;let pageid:Int}
            let search:[Hit]
        }
        let query:Query
    }
    private struct ExtractEnvelope:Decodable{
        struct Query:Decodable{
            struct Page:Decodable{let title:String;let pageid:Int?;let extract:String?}
            let pages:[Page]
        }
        let query:Query
    }
    private struct Repo:Decodable{
        let full_name:String
        let description:String?
        let html_url:String
        let default_branch:String
        let pushed_at:String?
        let archived:Bool
        let privateFlag:Bool
        enum CodingKeys:String,CodingKey{case full_name,description,html_url,default_branch,pushed_at,archived;case privateFlag="private"}
    }
    private struct ModelRow:Decodable {
        let id:String
        let pipeline_tag:String?
        let downloads:Int?
        let privateFlag:Bool?
        enum CodingKeys:String,CodingKey{case id,pipeline_tag,downloads;case privateFlag="private"}
    }
    static func modelURL(_ topic:String)throws->URL{
        let q=topic.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !q.isEmpty,q.count<=200 else{throw GuffResearchError.invalidQuery}
        var c=URLComponents()
        c.scheme="https";c.host="huggingface.co";c.path="/api/models"
        c.queryItems=[URLQueryItem(name:"search",value:q),URLQueryItem(name:"limit",value:"3")]
        guard let u=c.url else{throw GuffResearchError.invalidQuery}
        return u
    }
    static func decodeModels(_ data:Data,topic:String)throws->Receipt{
        guard let rows=try? JSONDecoder().decode([ModelRow].self,from:data) else{throw GuffResearchError.response}
        let publicRows=rows.filter{$0.privateFlag != true}.prefix(3)
        guard !publicRows.isEmpty else{throw GuffResearchError.noResults}
        var lines=[String]()
        for row in publicRows{
            let id=String(row.id.prefix(120))
            let task=String((row.pipeline_tag ?? "Unspecified").prefix(60))
            lines.append(id+" · "+task)
        }
        guard let search=URLComponents(url:try modelURL(topic),resolvingAgainstBaseURL:false)?.percentEncodedQuery else{throw GuffResearchError.response}
        return Receipt(title:"Hugging Face model catalog",excerpt:lines.joined(separator:"\n")+"\nCatalog matches only; quality, license and hardware requirements need separate verification.",source:"https://huggingface.co/models?"+search)
    }
    static func wikiURL(_ topic:String, pageID:Int?=nil)throws->URL{
        let q=topic.trimmingCharacters(in:.whitespacesAndNewlines)
        guard !q.isEmpty,q.count<=200 else{throw GuffResearchError.invalidQuery}
        var c=URLComponents()
        c.scheme="https";c.host="en.wikipedia.org";c.path="/w/api.php"
        var items=[URLQueryItem(name:"action",value:"query"),URLQueryItem(name:"format",value:"json"),URLQueryItem(name:"formatversion",value:"2")]
        if let id=pageID {
            guard id>0 else{throw GuffResearchError.response}
            items += [URLQueryItem(name:"pageids",value:String(id)),URLQueryItem(name:"prop",value:"extracts"),URLQueryItem(name:"exintro",value:"1"),URLQueryItem(name:"explaintext",value:"1"),URLQueryItem(name:"exsentences",value:"3")]
        }else{
            items += [URLQueryItem(name:"list",value:"search"),URLQueryItem(name:"srsearch",value:q),URLQueryItem(name:"srlimit",value:"5")]
        }
        c.queryItems=items
        guard let u=c.url else{throw GuffResearchError.invalidQuery};return u
    }
    static func repoURL(_ name:String)throws->URL{
        guard GuffDirectory.names.contains(name),let url=URL(string:"https://api.github.com/repos/spiraletech/"+name) else{throw GuffResearchError.invalidQuery}
        return url
    }
    static func decodeSearch(_ data:Data)throws->Int{
        guard let result=try? JSONDecoder().decode(SearchEnvelope.self,from:data) else{throw GuffResearchError.response}
        guard let hit=result.query.search.first,hit.pageid>0 else{throw GuffResearchError.noResults}
        return hit.pageid
    }
    static func decodeExtract(_ data:Data,expectedID:Int)throws->Receipt{
        guard let result=try? JSONDecoder().decode(ExtractEnvelope.self,from:data),
              let page=result.query.pages.first(where:{$0.pageid==expectedID}),
              let raw=page.extract,!raw.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty else{throw GuffResearchError.noResults}
        return Receipt(title:String(page.title.prefix(120)),excerpt:completeExcerpt(raw),source:"https://en.wikipedia.org/?curid=\(expectedID)")
    }
    static func decodeRepo(_ data:Data,expectedName:String)throws->Receipt{
        guard let row=try? JSONDecoder().decode(Repo.self,from:data),!row.privateFlag,
              row.full_name.lowercased()==("spiraletech/"+expectedName).lowercased() else{throw GuffResearchError.response}
        let text="\(String((row.description ?? "No public description.").prefix(240)))\nDefault branch: \(String(row.default_branch.prefix(100)))\nLast push: \(String((row.pushed_at ?? "Unknown").prefix(40)))\nArchived: \(row.archived ? "yes":"no"). This is repository metadata, not a code audit or build result."
        return Receipt(title:row.full_name,excerpt:text,source:"https://github.com/spiraletech/"+expectedName)
    }
    private final class NoRedirect:NSObject,URLSessionTaskDelegate,@unchecked Sendable{
        func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping(URLRequest?)->Void){completionHandler(nil)}
    }
    fileprivate static func get(_ url:URL)async throws->Data{
        let config=URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest=15;config.timeoutIntervalForResource=20;config.httpShouldSetCookies=false;config.urlCache=nil
        let session=URLSession(configuration:config,delegate:NoRedirect(),delegateQueue:nil)
        defer{session.invalidateAndCancel()}
        var request=URLRequest(url:url)
        request.setValue("myetechxo/1.16 (public research; https://github.com/spiraletech/defacto-tower)",forHTTPHeaderField:"User-Agent")
        request.setValue("application/json",forHTTPHeaderField:"Accept")
        let (bytes,response)=try await session.bytes(for:request)
        guard let http=response as? HTTPURLResponse else{throw GuffResearchError.response}
        guard (200..<300).contains(http.statusCode) else{throw GuffResearchError.http(http.statusCode)}
        var data=Data()
        for try await byte in bytes{
            try Task.checkCancellation()
            guard data.count<65_536 else{throw GuffResearchError.tooLarge}
            data.append(byte)
        }
        return data
    }

    // Prefer sentence boundaries over a partial trailing word.
    static func completeExcerpt(_ text:String,limit:Int=1000)->String{
        let clean=text.split(whereSeparator:{$0.isWhitespace}).joined(separator:" ")
        if clean.count<=limit && [".","!","?"].contains(String(clean.last ?? " ")){return clean}
        let head=String(clean.prefix(limit))
        if let end=head.lastIndex(where:{".!?".contains($0)}){
            return String(head[...end])
        }
        let words=head.split(separator:" ")
        return (clean.count>limit ? words.dropLast().joined(separator:" ") : head)+" [excerpt]"
    }
    static func rankedSearch(_ data:Data,topic:String)throws->Int{
        guard let result=try? JSONDecoder().decode(SearchEnvelope.self,from:data) else{throw GuffResearchError.response}
        let terms=ResearchPlan.terms(topic)
        var best:Int?;var score=0
        for hit in result.query.search where hit.pageid>0{
            let match=ResearchPlan.terms(hit.title).intersection(terms).count
            if match>score {score=match;best=hit.pageid}
        }
        guard let id=best,score>=max(1,min(2,terms.count)) else{throw GuffResearchError.noResults}
        return id
    }
    private struct ScholarlyEnvelope:Decodable{
        struct Message:Decodable{
            struct Item:Decodable{
                let DOI:String
                let title:[String]?
                let abstract:String?
            }
            let items:[Item]
        }
        let message:Message
    }
    static func scholarlyURL(_ topic:String)throws->URL{
        guard !topic.isEmpty,topic.count<=200 else{throw GuffResearchError.invalidQuery}
        var c=URLComponents();c.scheme="https";c.host="api.crossref.org";c.path="/works"
        c.queryItems=[URLQueryItem(name:"query.bibliographic",value:topic),URLQueryItem(name:"rows",value:"5"),URLQueryItem(name:"select",value:"DOI,title,abstract")]
        guard let u=c.url else{throw GuffResearchError.invalidQuery};return u
    }
    static func decodeScholarly(_ data:Data,topic:String)throws->[Receipt]{
        guard let result=try? JSONDecoder().decode(ScholarlyEnvelope.self,from:data) else{throw GuffResearchError.response}
        let terms=ResearchPlan.terms(topic)
        var out=[(score:Int,receipt:Receipt)]()
        var seen=Set<String>()
        for item in result.message.items {
            guard let title=item.title?.first,!title.isEmpty,
                  item.DOI.range(of:#"^10\.[0-9]{4,9}/[A-Za-z0-9._;()/:\-]+$"#,options:.regularExpression) != nil,
                  seen.insert(item.DOI.lowercased()).inserted else{continue}
            let score=ResearchPlan.terms(title).intersection(terms).count
            guard score>=max(1,min(2,terms.count)) else{continue}
            // Abstracts are optional. Strip markup; do not treat metadata as full-text findings.
            let raw=(item.abstract ?? "").replacingOccurrences(of:"<[^>]*>",with:" ",options:.regularExpression)
            let excerpt=raw.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty ? "Bibliographic match only; abstract not retrieved." : "Abstract excerpt: "+completeExcerpt(raw,limit:850)
            out.append((score,Receipt(title:String(title.prefix(180)),excerpt:excerpt,source:"https://doi.org/"+item.DOI)))
        }
        out.sort{a,b in a.score==b.score ? a.receipt.source<b.receipt.source : a.score>b.score}
        return Array(out.prefix(2).map{$0.receipt})
    }
    static func investigate(_ plan:ResearchPlan)async throws->ResearchBundle{
        var sources=[Receipt](),failures=[String]()
        do{
            let data=try await get(wikiURL(plan.background))
            let id=try rankedSearch(data,topic:plan.background)
            let receipt=try decodeExtract(await get(wikiURL(plan.background,pageID:id)),expectedID:id)
            sources.append(receipt)
        }catch{try Task.checkCancellation();failures.append("Background lookup unavailable or irrelevant.")}
        do{
            let data=try await get(scholarlyURL(plan.scholarly))
            let papers=try decodeScholarly(data,topic:plan.scholarly)
            sources.append(contentsOf:papers)
            if papers.isEmpty{failures.append("No relevant scholarly metadata returned.")}
        }catch{try Task.checkCancellation();failures.append("Scholarly lookup unavailable.")}
        guard !sources.isEmpty else{throw GuffResearchError.noResults}
        return ResearchBundle(plan:plan,sources:sources,limitations:failures)
    }

    static func run(_ action:ResonanceAction)async throws->Receipt{
        switch action{
        case .research(let topic):
            let first=try await get(wikiURL(topic))
            let id=try rankedSearch(first,topic:topic)
            let second=try await get(wikiURL(topic,pageID:id))
            return try decodeExtract(second,expectedID:id)
        case .repository(let name):
            return try decodeRepo(await get(repoURL(name)),expectedName:name)
        case .modelSearch(let topic):
            return try decodeModels(await get(modelURL(topic)),topic:topic)
        default:throw GuffResearchError.invalidQuery
        }
    }
}


// PRISM PARSER: resolve the public research goal before network access.
// Never append private notes, chat history, or generated model text to a public query.
struct ResearchPlan {
    let subject:String
    let background:String
    let scholarly:String
    let projectScoped:Bool
    static func terms(_ text:String)->Set<String>{
        let stop:Set<String>=["the","a","an","of","to","for","in","on","and","or","with","how","what","is","are","then","research","look","up","about","better","improve","our","this","that","please","system","it","more"]
        return Set(text.lowercased().components(separatedBy:CharacterSet.alphanumerics.inverted).filter{$0.count>1 && !stop.contains($0)})
    }
    static func resolve(_ topic:String,context:GuffContext)throws->ResearchPlan{
        let n=topic.lowercased().trimmingCharacters(in:.whitespacesAndNewlines)
        guard !n.isEmpty,n.count<=200 else{throw GuffResearchError.invalidQuery}
        let w=Set(n.components(separatedBy:CharacterSet.alphanumerics.inverted))
        let project = !w.isDisjoint(with:["system","engine","game","myetechxo","spiralos","npc","npcs","dialogue","conversation"])
        let priorProject=context.recent.suffix(4).contains{turn in
            let prior=terms(turn.question)
            return !prior.isDisjoint(with:["engine","game","myetechxo","spiralos","npc","npcs","dialogue","conversation"])
        }
        let improve = !w.isDisjoint(with:["better","improve","improvement","improvements","fix","upgrade","develop","enhance"])
        // Explicit project references resolve to a public, non-private technical question.
        // Do not hijack explicit unrelated subjects such as "improve the immune system".
        let specific=terms(n).subtracting(["engine","game","myetechxo","spiralos","npc","npcs","dialogue","conversation","improvement","improvements","fix","upgrade","develop","enhance","ai","chat","assistant","language","model","models"])
        if (project || priorProject) && improve && specific.isEmpty{
            return ResearchPlan(subject:"Improve the town's conversational AI",background:"Retrieval augmented generation",scholarly:"Generative agents interactive simulacra human behavior",projectScoped:true)
        }
        if terms(n).isEmpty || ["this","that","it","more","the system","the engine"].contains(n){throw GuffResearchError.ambiguous}
        return ResearchPlan(subject:topic,background:topic,scholarly:topic,projectScoped:false)
    }
}
struct ResearchBundle {
    let plan:ResearchPlan
    let sources:[GuffResearch.Receipt]
    let limitations:[String]
    var evidence:String{
        sources.enumerated().map{"[\($0.offset+1)] \($0.element.title)\n\($0.element.excerpt)"}.joined(separator:"\n\n")
    }
    var links:String{
        sources.enumerated().map{"[\($0.offset+1)] \($0.element.title): \($0.element.source)"}.joined(separator:"\n")
    }
    func report(synthesis:String?)->String{
        let conclusion=synthesis.map{"Research interpretation (proposal, not verified implementation):\n"+$0} ?? (plan.projectScoped ? "I found candidate material about memory retrieval and agent behavior. Next I'd test context-aware research planning and persistent resident memory against our failed conversations. This is a proposed experiment, not a validated finding." : "I found candidate references. I couldn't produce a reliable synthesis; use the sources below to investigate further.")
        let limits=limitations.isEmpty ? "" : "\n"+limitations.joined(separator:" ")
        return "Research goal: \(plan.subject)\n\(conclusion)\n\nSources:\n\(links)\(limits)\nSource coverage: abstracts or introductory excerpts, not full-paper verification."
    }
}

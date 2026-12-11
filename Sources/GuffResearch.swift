import Foundation

enum GuffResearchError:LocalizedError{
    case invalidQuery, response, http(Int), tooLarge, noResults
    var errorDescription:String?{
        switch self{
        case .invalidQuery:return "Enter a public research topic of 1–200 characters."
        case .response:return "Unexpected source response."
        case .http(let code):return "Source returned HTTP \(code)."
        case .tooLarge:return "Source exceeded the research download limit."
        case .noResults:return "No matching source found."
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
            items += [URLQueryItem(name:"pageids",value:String(id)),URLQueryItem(name:"prop",value:"extracts"),URLQueryItem(name:"exintro",value:"1"),URLQueryItem(name:"explaintext",value:"1"),URLQueryItem(name:"exchars",value:"650")]
        }else{
            items += [URLQueryItem(name:"list",value:"search"),URLQueryItem(name:"srsearch",value:q),URLQueryItem(name:"srlimit",value:"1")]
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
        return Receipt(title:String(page.title.prefix(120)),excerpt:String(raw.prefix(650)),source:"https://en.wikipedia.org/?curid=\(expectedID)")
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
    private static func get(_ url:URL)async throws->Data{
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
    static func run(_ action:ResonanceAction)async throws->Receipt{
        switch action{
        case .research(let topic):
            let first=try await get(wikiURL(topic))
            let id=try decodeSearch(first)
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

import Foundation
import Security

struct GuffLinkConfig: Codable, Equatable {
    let endpoint: URL
    let model: String
    init?(endpoint: String, model: String) {
        let text=endpoint.trimmingCharacters(in:.whitespacesAndNewlines)
        let m=model.trimmingCharacters(in:.whitespacesAndNewlines)
        guard let c=URLComponents(string:text), c.scheme?.lowercased()=="https",
              let host=c.host,!host.isEmpty,c.user==nil,c.password==nil,c.query==nil,c.fragment==nil,
              c.path.hasSuffix("/chat/completions"),let url=c.url,
              !m.isEmpty,m.utf8.count<=160,text.utf8.count<=1024 else{return nil}
        self.endpoint=url;self.model=m
    }
}
enum GuffLinkError: LocalizedError {
    case configuration, credential, response, http(Int), oversized, empty
    var errorDescription:String? {
        switch self{
        case .configuration:return "Invalid HTTPS model endpoint or model name."
        case .credential:return "Could not save or read the device credential."
        case .response:return "Invalid model response."
        case .http(let code):return "Model endpoint returned HTTP \(code)."
        case .oversized:return "Model response exceeded the cartridge limit."
        case .empty:return "Model returned no text."
        }
    }
}
final class GuffLinkSettings {
    static let shared=GuffLinkSettings()
    private let defaults:UserDefaults
    private let key="defacto.link.v1", service="com.ethertech.defactotown.link", account="model-token"
    init(defaults:UserDefaults = .standard){self.defaults=defaults}
    var config:GuffLinkConfig? {
        guard let data=defaults.data(forKey:key),let c=try? JSONDecoder().decode(GuffLinkConfig.self,from:data) else{return nil}
        return GuffLinkConfig(endpoint:c.endpoint.absoluteString,model:c.model)
    }
    private var query:[String:Any]{[kSecClass as String:kSecClassGenericPassword,kSecAttrService as String:service,kSecAttrAccount as String:account]}
    func token() throws -> String {
        var q=query;q[kSecReturnData as String]=true;q[kSecMatchLimit as String]=kSecMatchLimitOne
        var result:CFTypeRef?
        let code=SecItemCopyMatching(q as CFDictionary,&result)
        if code==errSecItemNotFound{return ""}
        guard code==errSecSuccess,let data=result as? Data,let token=String(data:data,encoding:.utf8) else{throw GuffLinkError.credential}
        return token
    }
    func save(_ config:GuffLinkConfig, token:String) throws {
        guard token.utf8.count<=4096,token.rangeOfCharacter(from:.controlCharacters)==nil else{throw GuffLinkError.credential}
        let encoded=try JSONEncoder().encode(config)
        if token.isEmpty {
            let status=SecItemDelete(query as CFDictionary)
            guard status==errSecSuccess || status==errSecItemNotFound else{throw GuffLinkError.credential}
        } else {
            let data=Data(token.utf8)
            let status=SecItemUpdate(query as CFDictionary,[kSecValueData as String:data] as CFDictionary)
            if status==errSecItemNotFound {
                var q=query;q[kSecValueData as String]=data;q[kSecAttrAccessible as String]=kSecAttrAccessibleWhenUnlockedThisDeviceOnly
                guard SecItemAdd(q as CFDictionary,nil)==errSecSuccess else{throw GuffLinkError.credential}
            }else if status != errSecSuccess {throw GuffLinkError.credential}
        }
        defaults.set(encoded,forKey:key)
    }
    func disable() throws {
        let status=SecItemDelete(query as CFDictionary)
        guard status==errSecSuccess || status==errSecItemNotFound else{throw GuffLinkError.credential}
        defaults.removeObject(forKey:key)
    }
}
private final class NoRedirect: NSObject, URLSessionTaskDelegate, @unchecked Sendable {
    func urlSession(_ session:URLSession,task:URLSessionTask,willPerformHTTPRedirection response:HTTPURLResponse,newRequest request:URLRequest,completionHandler:@escaping (URLRequest?)->Void){completionHandler(nil)}
}
struct GuffModelLink {
    struct Message:Codable {let role:String;let content:String}
    struct Payload:Encodable {let model:String;let messages:[Message];let max_tokens:Int;let stream:Bool}
    private struct Response:Decodable {
        struct Choice:Decodable {let message:Message}
        let choices:[Choice]
    }
    static func request(config:GuffLinkConfig,token:String,resident:String,message:String,context:GuffContext)throws->URLRequest {
        guard ["OP","SAELIS","FORM"].contains(resident),!message.isEmpty,message.utf8.count<=2048 else{throw GuffLinkError.configuration}
        let role=resident=="OP" ? "engineering" : resident=="SAELIS" ? "memory and canon" : "art direction"
        let room=context.room==1 ? "EtherTech" : context.room==2 ? "SafeHouse" : "Main Avenue"
        let instruction="You portray \(resident), the \(role) NPC in DeFacto 32. Answer the newest question first. Interpret spelling mistakes and shorthand. Never promise future fixes or claim kernel access. Use original adult open-world comedy banter when appropriate: OP is dry and sarcastic, SAELIS is deadpan, FORM is playful and creatively irreverent. Understand ordinary slang and profanity; occasional swearing and light teasing are welcome when natural. Never derail serious technical requests with jokes. Give concise, natural, useful replies and proposals; do not pretend to execute tasks, access files, or browse. The current room is \(room). OP and SAELIS inhabit EtherTech; FORM is outside. Existing rooms are unfurnished. The following public repository names are a snapshot, not live file access: "+GuffDirectory.names.joined(separator:", ")
        var messages=[Message(role:"system",content:instruction)]
        for turn in context.recent.filter({$0.resident==resident && $0.provider=="MODEL LINK"}).suffix(4){
            messages.append(Message(role:"user",content:String(turn.question.prefix(500))))
            messages.append(Message(role:"assistant",content:String(turn.answer.prefix(500))))
        }
        messages.append(Message(role:"user",content:message))
        // Project notes, other NPC chats, credentials and private repository names are not context.
        let body=try JSONEncoder().encode(Payload(model:config.model,messages:messages,max_tokens:500,stream:false))
        guard body.count<=32_768 else{throw GuffLinkError.oversized}
        var req=URLRequest(url:config.endpoint,cachePolicy:.reloadIgnoringLocalCacheData,timeoutInterval:45)
        req.httpMethod="POST";req.setValue("application/json",forHTTPHeaderField:"Content-Type")
        if !token.isEmpty {req.setValue("Bearer "+token,forHTTPHeaderField:"Authorization")}
        req.httpBody=body;return req
    }
    static func decode(_ data:Data)throws->String {
        guard data.count<=65_536 else{throw GuffLinkError.oversized}
        guard let result=try? JSONDecoder().decode(Response.self,from:data),
              let text=result.choices.first?.message.content.trimmingCharacters(in:.whitespacesAndNewlines) else{throw GuffLinkError.response}
        guard !text.isEmpty else{throw GuffLinkError.empty}
        guard text.utf8.count<=4096 else{throw GuffLinkError.oversized}
        return text
    }
    static func respond(config:GuffLinkConfig,token:String,resident:String,message:String,context:GuffContext)async throws->String{
        let req=try request(config:config,token:token,resident:resident,message:message,context:context)
        let settings=URLSessionConfiguration.ephemeral
        settings.timeoutIntervalForRequest=45;settings.timeoutIntervalForResource=60
        settings.httpShouldSetCookies=false;settings.urlCache=nil
        let session=URLSession(configuration:settings,delegate:NoRedirect(),delegateQueue:nil)
        defer{session.invalidateAndCancel()}
        let (bytes,response)=try await session.bytes(for:req)
        guard let http=response as? HTTPURLResponse else{throw GuffLinkError.response}
        guard (200..<300).contains(http.statusCode) else{throw GuffLinkError.http(http.statusCode)}
        var data=Data()
        for try await byte in bytes{
            try Task.checkCancellation()
            guard data.count<65_536 else{throw GuffLinkError.oversized}
            data.append(byte)
        }
        return try decode(data)
    }
}

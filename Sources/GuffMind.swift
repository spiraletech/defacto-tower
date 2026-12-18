import Foundation

// R13: local, world-scoped resident memory. Model output cannot promote canon.
enum MindKind:String,Codable {case episode, note, correction, research, action, objective}
struct MindRecord:Codable,Equatable {
    let id:Int
    let kind:MindKind
    let text:String
    let pinned:Bool
}
struct ResidentMind:Codable {
    var goal:String?
    var records:[MindRecord]=[]
}
struct MindBook:Codable {
    var schema=1
    let world:Int
    var nextID=1
    var residents:[String:ResidentMind]=[:]
}
enum MindCommand:Equatable {
    case remember(String), correction(String), goal(String), clearGoal, recall(String), currentGoal
}
struct MindSnapshot {
    let goal:String?
    let context:[String]
}
final class GuffMindStore {
    static let residents=["OP","SAELIS","FORM"]
    static let episodeLimit=80,pinnedLimit=40,byteLimit=768_000
    private let defaults:UserDefaults
    init(defaults:UserDefaults = .standard){self.defaults=defaults}
    private func key(_ world:Int)->String{"defacto.mind.v1.\(world)"}
    static func command(_ text:String)->MindCommand?{
        let s=text.trimmingCharacters(in:.whitespacesAndNewlines)
        let lower=s.lowercased()
        for (prefix,kind) in [("remember:",MindKind.note),("remember that ",.note),("correction:",.correction),("set goal:",.objective),("goal:",.objective)] where lower.hasPrefix(prefix){
            let v=String(s.dropFirst(prefix.count)).trimmingCharacters(in:.whitespacesAndNewlines)
            switch kind{
            case .note:return .remember(v)
            case .correction:return .correction(v)
            default:return .goal(v)
            }
        }
        let q=lower.trimmingCharacters(in:.punctuationCharacters).trimmingCharacters(in:.whitespaces)
        if ["clear goal","clear your goal"].contains(q){return .clearGoal}
        if ["what is your goal","what's your goal","what is your current goal","your goal","what are you trying to do"].contains(q){return .currentGoal}
        if ["what do you remember","what have i told you","recall memory"].contains(q){return .recall("")}
        for prefix in ["what do you remember about ","recall memory about "] where q.hasPrefix(prefix){
            return .recall(String(q.dropFirst(prefix.count)))
        }
        return nil
    }
    private static func validText(_ s:String)->Bool{
        !s.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty && s.utf8.count<=1000 &&
        !s.unicodeScalars.contains{CharacterSet.controlCharacters.contains($0) && $0.value != 10 && $0.value != 9}
    }
    private static func clipped(_ text:String,limit:Int=1000)->String{
        var out="",count=0
        for c in text {
            let n=String(c).utf8.count
            if count+n>limit{break}
            out.append(c);count+=n
        }
        return out
    }
    static func terms(_ text:String)->Set<String>{
        let stop:Set<String>=["a","an","the","and","or","i","me","my","you","your","we","our","of","to","is","it","in","on","at","for","do","did","what","how","about","remember","recall","memory","please","that","this","was","are","can","u","ur"]
        return Set(text.lowercased().components(separatedBy:CharacterSet.alphanumerics.inverted).filter{($0.count>1 || Int($0) != nil) && !stop.contains($0)})
    }
    private func valid(_ b:MindBook,world:Int)->Bool{
        guard b.schema==1,b.world==world,b.nextID>0,b.nextID<Int.max,
              Set(b.residents.keys).isSubset(of:Set(Self.residents)) else{return false}
        var ids=Set<Int>()
        for mind in b.residents.values{
            if let goal=mind.goal,!Self.validText(goal){return false}
            guard mind.records.filter({$0.pinned}).count<=Self.pinnedLimit,
                  mind.records.filter({!$0.pinned}).count<=Self.episodeLimit else{return false}
            for r in mind.records {
                guard r.id>0,r.id<b.nextID,ids.insert(r.id).inserted,Self.validText(r.text) else{return false}
            }
        }
        return true
    }
    private func load(_ world:Int)->MindBook?{
        guard world>0 else{return nil}
        guard let raw=defaults.object(forKey:key(world)) else{return MindBook(world:world)}
        guard let data=raw as? Data,data.count<=Self.byteLimit,
              let b=try? JSONDecoder().decode(MindBook.self,from:data),valid(b,world:world) else{return nil}
        return b
    }
    private func save(_ b:MindBook)->Bool{
        guard valid(b,world:b.world),let data=try? JSONEncoder().encode(b),data.count<=Self.byteLimit else{return false}
        defaults.set(data,forKey:key(b.world));return true
    }
    private func append(_ b:inout MindBook,resident:String,kind:MindKind,text:String,pinned:Bool)->Bool{
        guard Self.residents.contains(resident),Self.validText(text),b.nextID<Int.max-1 else{return false}
        var m=b.residents[resident] ?? ResidentMind()
        if pinned && kind != .objective && m.records.last(where:{$0.pinned && $0.kind==kind})?.text==text{return true}
        if pinned && m.records.filter({$0.pinned}).count>=Self.pinnedLimit{return false}
        if !pinned && m.records.last?.kind==kind && m.records.last?.text==text{return true}
        m.records.append(MindRecord(id:b.nextID,kind:kind,text:text,pinned:pinned));b.nextID+=1
        while m.records.filter({!$0.pinned}).count>Self.episodeLimit{
            guard let i=m.records.firstIndex(where:{!$0.pinned}) else{return false}
            m.records.remove(at:i)
        }
        b.residents[resident]=m;return true
    }
    private func observe(_ b:inout MindBook,turn:GuffTurn)->Bool{
        guard Self.residents.contains(turn.resident) else{return false}
        let source=turn.provider ?? ""
        if source=="MODEL LINK" || source.hasPrefix("MIND ·") {return true}
        let q=turn.question.trimmingCharacters(in:.whitespacesAndNewlines)
        guard Self.command(q)==nil else{return true}
        let lower=q.lowercased()
        if ["WORK · Research","WORK · Archive","WORK · World preview"].contains(source){
            // The app recorded this report; its research interpretation is NOT an established fact.
            var body="Request: "+Self.clipped(q,limit:220)
            if source=="WORK · Research"{
                // R12 app reports append source URLs after synthesis. Retain a bounded
                // source section first, so a verbose interpretation cannot displace it.
                let urls=turn.answer.components(separatedBy:.whitespacesAndNewlines).filter{$0.hasPrefix("https://")}
                if !urls.isEmpty{body += "\nSource links in report: "+Self.clipped(urls.prefix(3).joined(separator:" "),limit:420)}
            }
            body=Self.clipped(body+"\nRecorded report excerpt: "+turn.answer)
            return append(&b,resident:turn.resident,kind:source=="WORK · Research" ? .research:.action,text:body,pinned:false)
        }
        if (source=="DEV · 001" && turn.answer.hasPrefix("Feedback ·")) || lower.hasPrefix("i meant ") || lower.hasPrefix("no, ") || lower.hasPrefix("don't call me ") || lower.hasPrefix("dont call me "){
            return append(&b,resident:turn.resident,kind:.correction,text:Self.clipped(q),pinned:false)
        }
        guard Self.terms(q).count>=3,source != "CORTEX · Report",!source.hasPrefix("WORK ·") else{return true}
        // Only the user's request is retained. Prior model answers remain in ordinary chat.
        return append(&b,resident:turn.resident,kind:.episode,text:Self.clipped(q),pinned:false)
    }
    // Seed once from still available local chat turns. Never overwrite corrupt data.
    @discardableResult func prepare(world:Int,legacy:[GuffTurn])->Bool{
        guard var b=load(world) else{return false}
        if defaults.object(forKey:key(world)) != nil{return true}
        for turn in legacy.suffix(60) {
            // Malformed legacy content cannot prevent creation of an otherwise valid ledger.
            _ = observe(&b,turn:turn)
        }
        return save(b)
    }
    @discardableResult func observe(world:Int,turn:GuffTurn)->Bool{
        guard var b=load(world) else{return false}
        let before=b.nextID
        guard observe(&b,turn:turn) else{return false}
        return b.nextID==before || save(b)
    }
    private func ranked(_ m:ResidentMind,query:String,limit:Int)->[MindRecord]{
        let w=Self.terms(query)
        let rows=m.records.filter{$0.kind != .objective}
        if w.isEmpty{return Array(rows.suffix(limit).reversed())}
        var scored=[(record:MindRecord,score:Int)]()
        for r in rows {
            let overlap=Self.terms(r.text).intersection(w).count
            guard overlap>0 else{continue}
            let weight=r.kind == .correction ? 3:r.pinned ? 2:0
            scored.append((r,overlap*4+weight))
        }
        scored.sort{a,b in a.score==b.score ? a.record.id>b.record.id:a.score>b.score}
        return scored.prefix(limit).map{$0.record}
    }
    private func label(_ r:MindRecord)->String{
        switch r.kind{
        case .episode:return "Earlier Ether request"
        case .note:return "Ether's saved note"
        case .correction:return "Ether's recorded correction"
        case .research:return "Recorded research report (not independently verified)"
        case .action:return "Recorded app action"
        case .objective:return "Historical goal"
        }
    }
    func snapshot(world:Int,resident:String,query:String)->MindSnapshot?{
        guard let b=load(world),Self.residents.contains(resident) else{return nil}
        let m=b.residents[resident] ?? ResidentMind()
        let selected=ranked(m,query:query,limit:3)
        var context=selected.map{"#\($0.id) \(label($0)) (data): "+Self.clipped($0.text,limit:240)}
        // Latest explicit correction is a separate bounded reminder, not an executable instruction.
        if let latest=m.records.last(where:{$0.pinned && $0.kind == .correction}),
           !selected.contains(where:{$0.id==latest.id}){
            context.append("#\(latest.id) \(label(latest)) (data): "+Self.clipped(latest.text,limit:240))
        }
        return MindSnapshot(goal:m.goal,context:context)
    }
    func execute(world:Int,resident:String,command:MindCommand)->(String,Bool){
        guard var b=load(world),Self.residents.contains(resident) else{return ("My resident memory is unavailable; the original data is preserved.",false)}
        let m=b.residents[resident] ?? ResidentMind()
        switch command{
        case .recall(let topic):
            let rows=ranked(m,query:topic,limit:3)
            if rows.isEmpty{return ("I don't have a matching resident memory yet, Ether.",true)}
            let lines=rows.map{"#\($0.id) \(label($0)): \($0.text)"}
            return ("Here's what I recorded, Ether:\n"+lines.joined(separator:"\n\n"),true)
        case .currentGoal:
            return (m.goal.map{"My explicit current goal is: "+$0} ?? "I don't have an explicit assigned goal yet. We can set one together.",true)
        case .clearGoal:
            var next=m;next.goal=nil;b.residents[resident]=next
            return save(b) ? ("Current goal cleared. Earlier memories are preserved.",true):("I couldn't save that goal change.",false)
        case .remember(let text),.correction(let text),.goal(let text):
            guard Self.validText(text) else{return ("Use a nonempty note of at most 1,000 UTF-8 bytes.",false)}
            let kind:MindKind
            switch command{case .remember:kind = .note;case .correction:kind = .correction;default:kind = .objective}
            if kind == .objective && m.goal==text{return ("That's already my current goal.",true)}
            guard append(&b,resident:resident,kind:kind,text:text,pinned:true) else{return ("My protected memory capacity is full. Nothing was overwritten.",false)}
            if kind == .objective{b.residents[resident]?.goal=text}
            guard save(b) else{return ("I couldn't persist that memory. Nothing was overwritten.",false)}
            switch kind{
            case .objective:return ("Goal recorded: "+text+"\nThis is an assignment, not completed work.",true)
            case .correction:return ("Correction recorded: "+text+"\nI'll include it in relevant local conversations; canon is unchanged.",true)
            default:return ("Remembered in my local resident memory: "+text,true)
            }
        }
    }
}

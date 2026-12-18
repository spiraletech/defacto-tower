import Foundation

// Local deterministic adapter. It is not a language model or a live GUFF session.
struct GuffTurn: Codable, Equatable {
    let resident: String
    let question: String
    let answer: String
    var provider: String? = nil
    var entryID:String? = nil
    var recordedAt:String? = nil
    var recordedBuild:String? = nil
}
struct GuffContext {
    let room: Int
    let x: Int
    let y: Int
    let visits: Int
    let notes: [String]
    let recent: [GuffTurn]
    var lighting: String = "original"
    // Local resident context. Remote transport deliberately does not serialize these fields.
    var residentObjective: String? = nil
    var residentMemory: [String] = []
}
protocol GuffResponseProvider {
    var label: String { get }
    func respond(resident: String, message: String, context: GuffContext) -> String
}
enum GuffDirectory {
    static let owner = "spiraletech"
    // Public GitHub connector snapshot, retrieved 2026-12-10. Names only; not source contents.
    static let names = ["spiral-ether-tech","etherplayer","ether-beat-ai","hakui-main-repos","defacto-tower","defacto32bit","tidesofthelight","xenon","hakui","GOLF-GUFF","INOKUI","ENTROKOI","SPIRAL-OS-HOME","prismanalysis","prismvst","OpalVST3","PHASEVST3","EMFTIMECONVOS","saelis-research-lab","spiral-core-sdk","hakui-sim-core","ethertech-dsp-core","spiral-asset-forge","HAKUI-Social-Simulation-Runtime","KATA3","GEMINIHAKUI","scalpeleq","sladeship_visuals_substrate","clonexhakui","etherprinter","ETHERSMOCKS111","DATAMININGAI"]
}
struct GuffMock: GuffResponseProvider {
    let label = "GUFF MOCK · OFFLINE"
    func respond(resident: String, message: String, context: GuffContext) -> String {
        let q = message.lowercased()
        let room = context.room == 1 ? "EtherTech" : context.room == 2 ? "SafeHouse" : "Main Avenue"
        let prior = context.recent.last(where: {$0.resident == resident})
        let follow = ["continue","go on","more","why","why?"].contains(q)
        let topic = follow ? (prior?.question.lowercased() ?? q) : q
        if topic.contains("repository") || topic.contains("repositories") || topic.contains("repo") || topic.contains("directory") {
            let match = GuffDirectory.names.sorted(by:{$0.count > $1.count}).first(where:{topic.contains($0.lowercased())})
            if let name=match { return "\(GuffDirectory.owner)/\(name) is in my directory snapshot. I have its name, not its current source or build status. Live retrieval needs the GUFF host." }
            if topic.contains("list") || topic.contains("all") || topic.contains("directory") {
                return "Public directory snapshot: \(GuffDirectory.names.count) repositories under \(GuffDirectory.owner).\n" + GuffDirectory.names.joined(separator:", ")
            }
            return "I have \(GuffDirectory.names.count) public repository names in a local snapshot. Ask for the directory or name a repository. I cannot inspect live files in mock mode."
        }
        if topic.contains("guff") || topic.contains("model") || topic.contains("internet") || topic.contains("gpt") || topic.contains("online") {
            return "I'm using the offline GUFF mock adapter. The real L28 kernel runs on a configured host with verified models, bounded context and a task proof. No live inference or internet retrieval has occurred."
        }
        if topic.contains("where") || topic.contains("room") || topic.contains("location") {
            return "We're in \(room), at tile \(context.x),\(context.y). OP and SAELIS work inside EtherTech; FORM remains outside. SafeHouse is an empty room."
        }
        if topic.contains("remember") || topic.contains("memory") || topic.contains("canon") || topic.contains("notes") {
            if let note=context.notes.last {return "There are \(context.notes.count) recent notes in my working context and \(context.visits) encounters in this world. Latest supplied note: \(String(note.prefix(300))). I won't promote this conversation to canon automatically."}
            return "I have \(context.visits) encounters in this world and no recent project notes in my working context. The existing archive remains separate from our conversation history."
        }
        if topic.contains("build") || topic.contains("add") || topic.contains("design") || topic.contains("idea") || topic.contains("next") || topic.contains("improve") {
            switch resident {
            case "OP": return "My proposal: make the GUFF host connection a separate milestone, with timeout, invalid-response and offline tests. Preserve both room transitions and the 1 MiB FEATHER budget."
            case "SAELIS": return "My proposal: add a revision ledger for design decisions, with evidence, approval and rollback. Keep experimental conversation separate from approved canon."
            default: return "My proposal: design a compact asset-preview workflow before furnishing either building. Preserve the floorplan and autumn palette, and review specimens separately."
            }
        }
        if follow, let p=prior {return "Our previous question was “\(String(p.question.prefix(160)))”. This mock can retain it, but cannot reason beyond its predefined topic rules. A live model is the next integration."}
        if ["hi","hey","hello","yo","yoo","yooo","sup","hiya","heyy"].contains(topic.trimmingCharacters(in:.punctuationCharacters)) || topic.contains("hello") {
            return "Hello, Director. We're in \(room). Ask me about the repository directory, memory, GUFF or what to build next."
        }
        return "I received your message. My offline mock supports repository names, room state, memory and development proposals. A live inference provider is required for an open-ended answer."
    }
}
final class GuffChatStore {
    static let limit = 60
    private let defaults: UserDefaults
    private func key(_ world:Int)->String { "defacto.chat.v1.\(world)" }
    init(defaults:UserDefaults = .standard){self.defaults=defaults}
    func history(world:Int)->[GuffTurn] {
        guard world>0,let data=defaults.data(forKey:key(world)),data.count<=256_000,
              let rows=try? JSONDecoder().decode([GuffTurn].self,from:data) else{return []}
        return Array(rows.suffix(Self.limit))
    }
    @discardableResult func append(world:Int,turn:GuffTurn)->Bool {
        guard world>0,["OP","SAELIS","FORM"].contains(turn.resident),!turn.question.isEmpty,
              turn.question.utf8.count<=2048,turn.answer.utf8.count<=4096 else{return false}
        let k=key(world)
        if let raw=defaults.object(forKey:k) {
            guard let data=raw as? Data,data.count<=256_000,
                  (try? JSONDecoder().decode([GuffTurn].self,from:data)) != nil else{return false}
        }
        var rows=history(world:world);rows.append(turn)
        rows=Array(rows.suffix(Self.limit))
        guard let data=try? JSONEncoder().encode(rows),data.count<=256_000 else{return false}
        defaults.set(data,forKey:k);return true
    }
}

enum SeshLog {
    static let version="DeFacto 32 v1.0.1"
    static let number="001"
    static var build:String {
        let code=Bundle.main.object(forInfoDictionaryKey:"CFBundleVersion") as? String ?? "test"
        return "\(version) · build \(code)"
    }
    static func render(world:Int,resident:String,rows:[GuffTurn],pending:GuffTurn?)->String? {
        var entries=rows.filter{$0.resident==resident}
        let saved=entries.count
        if let t=pending,t.resident==resident { entries.append(t) }
        guard !entries.isEmpty else{return nil}
        var blocks=["\(build) · Dev Log \(number)\nWorld \(world) · \(resident) · \(entries.count) exchanges\nExported \(ISO8601DateFormatter().string(from:Date())) · last \(GuffChatStore.limit) saved turns across this world"]
        for (i,t) in entries.enumerated(){
            let stamp=[t.recordedAt,t.recordedBuild,t.entryID].compactMap{$0}.joined(separator:" · ")
            let state=i>=saved ? " · UNSAVED":""
            let source=t.provider ?? "unknown source"
            blocks.append("[\(i+1)] \(stamp.isEmpty ? "legacy" : stamp) · \(source)\(state)\nETHER: \(t.question)\n\(resident): \(t.answer)")
        }
        return blocks.joined(separator:"\n\n")
    }
}

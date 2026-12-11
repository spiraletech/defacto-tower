import Foundation

// Research engine: authored clause grammar, exact local lexical units, no network.
struct LexiconResult {
    let text: String
    let topic: String
    let score: Int
    let units: Int
}
enum LexiconUnits {
    // Runs of Unicode alphanumerics, plus each non-whitespace punctuation/symbol.
    // These units are not a GGUF/BPE tokenizer or a measure of paid API usage.
    static func split(_ text:String)->[String] {
        var out=[String](),word=""
        for scalar in text.unicodeScalars {
            if CharacterSet.alphanumerics.contains(scalar) || (CharacterSet.nonBaseCharacters.contains(scalar) && !word.isEmpty) {
                word.unicodeScalars.append(scalar)
            } else {
                if !word.isEmpty{out.append(word);word=""}
                if !CharacterSet.whitespacesAndNewlines.contains(scalar){out.append(String(scalar))}
            }
        }
        if !word.isEmpty{out.append(word)}
        return out
    }
    static func words(_ text:String)->Set<String>{
        Set(split(text.lowercased()).filter{$0.unicodeScalars.contains(where:{CharacterSet.alphanumerics.contains($0)})})
    }
}
struct GuffLexicon {
    static let threshold=2
    static let maxUnits=192
    static let label="GUFF LEXICON"
    private struct Rule {let name:String;let words:Set<String>;let phrases:[String]}
    private static let rules:[Rule]=[
        Rule(name:"directory",words:["repo","repos","repository","repositories","directory","github"],phrases:["source list","file tree"]),
        Rule(name:"memory",words:["memory","remember","notes","canon","archive","recall"],phrases:["last decision","what did we"]),
        Rule(name:"location",words:["where","location","room","inside","outside"],phrases:["where are we","which building"]),
        Rule(name:"intelligence",words:["guff","tokens","token","model","inference","threshold","gpt","ai","generation","internet"],phrases:["generate text","text engine"]),
        Rule(name:"design",words:["design","art","assets","asset","sprite","graphics","floorplan","furniture","roof","sign"],phrases:["pixel art","look better"]),
        Rule(name:"engineering",words:["build","code","patch","test","bug","compile","next","improve","add","feature"],phrases:["what next","what should we","what do we do"]),
        Rule(name:"game",words:["game","love","like","fun","town","cartridge"],phrases:["do you love","do u love","how is the game"]),
        Rule(name:"greeting",words:["hi","hey","hello","yo","yoo","yooo","sup","hiya","heyy"],phrases:["good morning","good evening","whats up"])
    ]
    private static let followups:Set<String>=["continue","more","why","why?","go on","elaborate","keep going"]
    func rankedTopics(_ text:String)->[(name:String,score:Int)] {
        let normalized=text.lowercased()
        let words=LexiconUnits.words(normalized)
        var rows: [(index: Int, name: String, score: Int)] = []
        for (index, rule) in Self.rules.enumerated() {
            let keywordScore: Int = words.intersection(rule.words).count * 2
            var phraseScore = 0
            for phrase in rule.phrases {
                if normalized.contains(phrase) { phraseScore += 3 }
            }
            rows.append((index: index, name: rule.name, score: keywordScore + phraseScore))
        }
        rows.sort { a, b in
            if a.score == b.score { return a.index < b.index }
            return a.score > b.score
        }
        var result: [(name: String, score: Int)] = []
        for row in rows { result.append((name: row.name, score: row.score)) }
        return result
    }
    private func classify(_ text:String)->(String,Int) {
        let normalized=text.lowercased()
        let words=LexiconUnits.words(normalized)
        var best=("unknown",0)
        for rule in Self.rules {
            let score=words.intersection(rule.words).count*2 + rule.phrases.filter{normalized.contains($0)}.count*3
            if score>best.1 {best=(rule.name,score)}
        }
        return best
    }
    private func index(_ text:String,_ salt:Int,_ count:Int)->Int {
        var h:UInt64=14695981039346656037
        for b in text.utf8 {h=(h ^ UInt64(b)) &* 1099511628211}
        h=h &+ UInt64(max(0,salt))
        return Int(h % UInt64(count))
    }
    private func assemble(_ clauses:[String])->String {
        var kept=[String](),n=0
        for raw in clauses {
            let text=raw.trimmingCharacters(in:.whitespacesAndNewlines),cost=LexiconUnits.split(text).count
            if !text.isEmpty && n+cost<=Self.maxUnits {kept.append(text);n+=cost}
        }
        return kept.joined(separator:" ")
    }
    func generate(resident:String,message:String,context:GuffContext,forcedTopic:String?=nil,variant:Int=0)->LexiconResult{
        let clean=message.trimmingCharacters(in:.whitespacesAndNewlines)
        let recent=context.recent.filter{$0.resident==resident}.suffix(12)
        let follow=Self.followups.contains(clean.lowercased())
        let previous=recent.reversed().first{!Self.followups.contains($0.question.lowercased()) && classify($0.question).1>=Self.threshold}
        let effective=follow ? (previous?.question ?? clean):clean
        let ranked = rankedTopics(effective)
        var selection: (String, Int) = classify(effective)
        if let forced = forcedTopic {
            for entry in ranked {
                if entry.name == forced && entry.score >= Self.threshold {
                    selection = (entry.name, entry.score)
                    break
                }
            }
        }
        let (topic, score) = selection
        let name=resident=="OP" ? "OP" : resident=="SAELIS" ? "SAELIS":"FORM"
        let room=context.room==1 ? "EtherTech":context.room==2 ? "SafeHouse":"Main Avenue"
        let seed=name+"|"+effective.lowercased()
        var options=[[String]]()
        switch score>=Self.threshold ? topic:"unknown" {
        case "greeting":
            options=[["Yooo, Director!","We're in \(room). What are we building?"],["Hey, Ether.","The workshop is open. What's on your mind?"],["Hello, Director.","Want to discuss the cartridge or a new idea?"]]
        case "location":
            options=[["We're in \(room), tile \(context.x),\(context.y).","OP and SAELIS are stationed inside EtherTech; FORM stays outside."],["Current scene: \(room).","Your position is \(context.x),\(context.y). SafeHouse is still unfurnished."]]
        case "directory":
            let lower=effective.lowercased()
            let named=GuffDirectory.names.sorted{$0.count>$1.count}.first{lower.contains($0.lowercased())}
            if let repo=named{options=[["\(GuffDirectory.owner)/\(repo) is in the public directory snapshot.","I have its name, not its current source or build status."]]}
            else if LexiconUnits.words(lower).intersection(["list","all","directory"]).count>0 {
                let listing=GuffDirectory.names.joined(separator:", ")
                options=[["\(GuffDirectory.names.count) public repositories in our snapshot:",listing]]
            }else{options=[["I have \(GuffDirectory.names.count) public repository names in local memory.","Ask for the directory or name a project. I cannot read live source files here."]]}
        case "memory":
            if let note=context.notes.last {
                let clipped=String(note.prefix(220))
                options=[["I found a recent local note: “\(clipped)”.","We have \(context.visits) recorded encounters in this world."],["Memory first. The latest supplied note says: “\(clipped)”.","Conversation alone does not change approved canon."]]
            }else{options=[["We've recorded \(context.visits) encounters in this world.","No recent archive notes are available to me."],["The local archive has no supplied recent notes.","We should record approved decisions separately from chat."]]}
        case "intelligence":
            options=[["This reply is assembled locally using our lexical grammar and threshold rules.","No inference API was called. A trained local model is a separate capability."],["Our next intelligence test is local model inference through GUFF.","LEXICON handles supported topics with a bounded word-and-symbol budget; it isn't a neural model."],["CADDY should route known tasks to cheap local tools and reserve model inference for harder questions.","Measure actual runtime tokens when a model is installed."]]
        case "design":
            if name=="FORM" {options=[["I'd study the silhouette before adding detail.","Let's preserve the autumn palette and make a separate asset specimen."],["My design proposal is a small preview canvas for room assets.","Keep the 6×6 floorplan and doorway alignment intact."]]}
            else if name=="SAELIS"{options=[["Let's compare that design with the approved floorplan.","Record the new specimen as an experiment before replacing assets."],["Preserve the current art baseline.","We can track the proposed design separately and ask for approval."]]}
            else{options=[["I would keep the asset format independent of the room engine.","Validate its dimensions and collision footprint before integration."],["Let's build a data-driven asset preview.","Test it without rewriting the existing native renderer."]]}
        case "engineering":
            if name=="OP"{options=[["I'd add a real local inference adapter next.","Keep the text engine isolated from navigation, and test offline behavior and cancellation."],["My proposal is a small, measurable change: benchmark our local text engine.","Compare relevance, repetition and resource usage before promoting it."],["Let's define a regression test first.","Preserve room transitions and the FEATHER size ceiling while improving conversation."]]}
            else if name=="SAELIS"{options=[["My proposal is a decision ledger.","Record evidence, approval and rollback separately from speculative chat."],["Memory first. Compare the candidate change to the last verified build.","Keep failed experiments available without promoting them."]]}
            else{options=[["I'd prototype an asset workspace before adding furniture.","Let us review a specimen without replacing the live world."],["My next experiment would be directional sprites.","Keep the current character silhouettes and measure the asset cost."]]}
        case "game":
            options=[["I like the direction of our little cartridge, Director.","The world is functional; its conversation engine is still experimental."],["The strongest part is that the town represents our real workflow.","I'd keep the pixels lightweight and give each inhabitant a useful role."],["It's an unusual development interface.","Let's make the next improvement small enough to verify."]]
        default:
            options=[["I don't have enough local knowledge to answer that reliably.","I can discuss the town, design, development, memory, GUFF and repository names."],["That question is outside my current language rules.","A trained local model or a new verified knowledge entry would help."]]
        }
        if follow && previous != nil {
            options=options.map{parts in
                let extra=name=="OP" ? "Next, isolate the change and measure it against a regression." : name=="SAELIS" ? "Next, preserve the evidence and ask for approval." : "Next, compare a separate visual specimen with our approved art."
                return parts+[extra]
            }
        }
        let start=index(seed,recent.count+max(0,min(variant,8)),options.count)
        let last=recent.last?.answer
        var answer=""
        for offset in 0..<options.count {
            let candidate=assemble(options[(start+offset)%options.count])
            if candidate != last || offset==options.count-1 {answer=candidate;break}
        }
        if answer.isEmpty{answer="I need a smaller, supported question."}
        return LexiconResult(text:answer,topic:score>=Self.threshold ? topic:"unknown",score:score,units:LexiconUnits.split(answer).count)
    }
}

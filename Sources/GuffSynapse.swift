import Foundation

// Application-local research adapter. Not the production GUFF DATA LEECH/ZENKAI kernel.
struct SynapseEvidence {
    let topic: String
    let score: Int
    let noteIndex: Int?
}
struct SynapseResult {
    let text: String
    let units: Int
    let evidence: [SynapseEvidence]
    let attempts: Int
    let verified: Bool // structural invariants only, not semantic truth
}
struct SynapseLeech {
    private static let stop:Set<String>=["a","an","the","i","we","you","me","my","our","it","is","are","was","to","of","for","and","or","what","which","how","can","do","did","about","remember","recall","memory","notes","note","canon","archive","please","tell"]
    static func content(_ text:String)->Set<String>{LexiconUnits.words(text).subtracting(stop)}
    static func retrieve(query:String,notes:[String])->Int? {
        let words=content(query)
        let pool=Array(notes.suffix(200))
        let offset=notes.count-pool.count
        var bestIndex: Int? = nil
        var bestScore = 0
        for (i, note) in pool.enumerated() {
            let score = content(note).intersection(words).count
            if score > 0 && score >= bestScore {
                bestScore = score
                bestIndex = i + offset
            }
        }
        return bestIndex
    }
    static func prior(resident:String,turns:[GuffTurn],lexicon:GuffLexicon)->String? {
        let follow:Set<String>=["continue","more","why","go on","elaborate","keep going"]
        return turns.suffix(60).reversed().first{
            $0.resident==resident && !follow.contains(normalize($0.question)) &&
            (lexicon.rankedTopics($0.question).first?.score ?? 0)>=GuffLexicon.threshold
        }?.question
    }
    static func normalize(_ value:String)->String{
        value.lowercased().trimmingCharacters(in:.whitespacesAndNewlines.union(.punctuationCharacters))
    }
}
enum SynapseZenkai {
    static let maxAttempts=3
    static func valid(_ text:String)->Bool{
        !text.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty &&
        text.utf8.count<=4096 && LexiconUnits.split(text).count<=GuffLexicon.maxUnits
    }
    static func compose(_ parts:[String])->String{
        var accepted=[String]()
        for part in parts where !accepted.contains(part){
            let next=(accepted+[part]).joined(separator:"\n\n")
            if valid(next){accepted.append(part)}
        }
        return accepted.joined(separator:"\n\n")
    }
}
struct GuffSynapse {
    static let label="GUFF SYNAPSE"
    private let lexicon=GuffLexicon()
    func generate(resident:String,message:String,context:GuffContext)->SynapseResult{
        let clean=message.trimmingCharacters(in:.whitespacesAndNewlines)
        let follow:Set<String>=["continue","more","why","go on","elaborate","keep going"]
        let isFollow=follow.contains(SynapseLeech.normalize(clean))
        let prior=isFollow ? SynapseLeech.prior(resident:resident,turns:context.recent,lexicon:lexicon):nil
        let query=prior ?? clean
        let ranking=lexicon.rankedTopics(query).filter{$0.score>=GuffLexicon.threshold}
        // Greeting is a social preface, not an engineering topic when a substantive request exists.
        let substantive=ranking.filter{$0.name != "greeting"}
        let active=Array((substantive.isEmpty ? ranking:substantive).prefix(3))
        let recent=Array(context.recent.filter{$0.resident==resident}.suffix(12))
        let last=recent.last?.answer
        let noteIndex=SynapseLeech.retrieve(query:query,notes:context.notes)
        let genericMemory=SynapseLeech.content(query).isEmpty
        var selectedNote:Int?=noteIndex
        if selectedNote==nil && genericMemory && !context.notes.isEmpty{selectedNote=context.notes.count-1}
        let scoped=GuffContext(room:context.room,x:context.x,y:context.y,visits:context.visits,
            notes:selectedNote.map{[context.notes[$0]]} ?? [],recent:recent)
        var lastValid:SynapseResult?
        for attempt in 0..<SynapseZenkai.maxAttempts{
            var parts=[String](),evidence=[SynapseEvidence]()
            if active.isEmpty {
                parts=["I don't have enough local knowledge for that question, Director. I can discuss the town, memory, GUFF, design, engineering and the public repository directory."]
            }else{
                for topic in active {
                    let text:String
                    if topic.name=="memory" && selectedNote==nil && !genericMemory {
                        text="I found no relevant note in the local archive. I won't substitute an unrelated memory."
                    }else{
                        text=lexicon.generate(resident:resident,message:query,context:scoped,forcedTopic:topic.name,variant:attempt).text
                    }
                    let candidate=SynapseZenkai.compose(parts+[text])
                    if !parts.contains(text) && candidate == (parts+[text]).joined(separator:"\n\n"){
                        parts.append(text)
                        evidence.append(SynapseEvidence(topic:topic.name,score:topic.score,noteIndex:topic.name=="memory" ? selectedNote:nil))
                    }
                }
                if evidence.count<active.count{
                    let omitted=active.filter{t in !evidence.contains(where:{$0.topic==t.name})}.map{$0.name}.joined(separator:", ")
                    let notice="Additional topics exceeded the local response budget: \(omitted). Ask separately."
                    if SynapseZenkai.valid((parts+[notice]).joined(separator:"\n\n")){parts.append(notice)}
                }
                if isFollow && prior != nil {
                    let line=resident=="OP" ? "Next, isolate a regression and measure it." : resident=="SAELIS" ? "Next, preserve the evidence for review." : "Next, compare an independent visual specimen."
                    if SynapseZenkai.valid((parts+[line]).joined(separator:"\n\n")){parts.append(line)}
                }
            }
            let text=SynapseZenkai.compose(parts)
            guard SynapseZenkai.valid(text) else{continue}
            let r=SynapseResult(text:text,units:LexiconUnits.split(text).count,evidence:evidence,attempts:attempt+1,verified:true)
            lastValid=r
            if text != last{return r}
        }
        if let r=lastValid{return SynapseResult(text:r.text,units:r.units,evidence:r.evidence,attempts:SynapseZenkai.maxAttempts,verified:true)}
        let text="Local composition could not be verified. Try a smaller question."
        return SynapseResult(text:text,units:LexiconUnits.split(text).count,evidence:[],attempts:SynapseZenkai.maxAttempts,verified:false)
    }
}

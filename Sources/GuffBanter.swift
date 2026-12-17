import Foundation

// Dialogue style, not a new execution route. Ordinary profanity is not an error.
enum BanterKind:Equatable {case greeting, laugh, checkIn, praise, ribbing, joke}
enum GuffBanter {
    static func words(_ text:String)->[String]{
        text.lowercased().replacingOccurrences(of:"’",with:"'").components(separatedBy:CharacterSet.alphanumerics.inverted).filter{!$0.isEmpty}
    }
    static func kind(_ message:String)->BanterKind?{
        let w=words(message),n=w.joined(separator:" ")
        let set=Set(w)
        // Never mistake a frustrated engineering request for a joke.
        let work:Set<String>=["build","code","bug","bugs","fix","repair","research","search","repo","repository","engine","system","memory","goal","design","test","tests","compile","install","crash","failed","error","save","remember","correction","preview","lighting","restore","update","updates","source","delete","remove","change","implement","why"]
        if !set.isDisjoint(with:work){return nil}
        if ["hey","hi","hello","yo","yoo","yooo","ey","eyy","eyyy","ayy","sup","whats up","what s up","yo bro","hey bro","wassup","what up","ey bro","yo form","yo op","yo saelis"].contains(n){return .greeting}
        if !w.isEmpty && w.allSatisfy({["lol","lmao","lmfao","rofl","haha","hahaha","hahahaha","ahahaha","dead","bro","bruh"].contains($0)}) && !set.isDisjoint(with:["lol","lmao","lmfao","rofl","haha","hahaha","hahahaha","ahahaha","dead"]){return .laugh}
        if ["how are you","how are u","how you doing","how u doing","how are you doing","hows it going","how s it going","you good","u good","you good bro","u good bro","wyd","what are you doing","what you doing"].contains(n){return .checkIn}
        if ["tell me a joke","make me laugh","roast me","say something funny","say some funny shit","tell me some funny shit"].contains(n){return .joke}
        if w.count<=10 && (n.contains("funny as fuck") || n.contains("funny as hell") || n.contains("you re funny") || n.contains("ur funny") || n.contains("you funny") || n=="you re hilarious" || n=="that was hilarious"){return .praise}
        if ["fuck you lol","fuck you lmao","you dumbass lol","you goofy as fuck","u goofy as fuck","you goofy","u goofy","you a dumbass lol","you stupid lol","you stupid as fuck lol","you re a dumbass lol","you re crazy lol","you crazy lmao","bro you tweakin lol"].contains(n){return .ribbing}
        return nil
    }
    static func style(_ resident:String)->String{
        let voice=resident=="OP" ? "Dry, sharp engineer humor. Quick sarcastic observations about code, bugs and office chaos." : resident=="SAELIS" ? "Deadpan archivist with precise, understated wit. Treat ridiculous situations like official incident reports." : "Playful, bold creative director. Improvise absurd observations about design, the neighborhood and the team's antics."
        return voice+" The tone is adult, original open-world crime-comedy and workplace banter, not customer service. Ether can use slang and ordinary profanity; understand the intent, do not lecture about swearing. Casual fictional dialogue can use occasional profanity, teasing and comic timing naturally. Do not force jokes or insults into serious requests; acknowledge actual corrections and answer them accurately. Keep banter short, varied and responsive to the exact turn. Do not copy game characters or dialogue, invent work receipts, or turn playful insults into genuine hostility."
    }
    static func fallback(resident:String,kind:BanterKind,context:GuffContext)->String{
        let lines:[String]
        switch (resident,kind){
        case ("OP",.greeting):lines=["Yo. What are we getting into today?","Look who finally clocked in.","What's up, boss?"]
        case ("SAELIS",.greeting):lines=["Welcome back. The paperwork missed you.","Greetings, Ether. Somehow the office is still standing.","You're back. Excellent timing."]
        case (_, .greeting):lines=["Yooo, what's good?","Look who pulled up.","Ey, boss. What's the move?"]
        case ("OP",.laugh):lines=["I'm putting that under unexpected behavior.","See? At least one feature works.","That's going straight into the incident report."]
        case ("SAELIS",.laugh):lines=["Officially classified as unserious business.","The archive will pretend it didn't see that.","A perfectly normal day at EtherTech."]
        case (_, .laugh):lines=["LMAO, we are not a serious company.","Bro, the damn snack stand has better office morale.","This whole block is a sitcom."]
        case ("OP",.checkIn):lines=["I'm good. This office has fewer bugs than my imagination.","Living the dream: no meetings, no expense reports.","All good. What's the move?"]
        case ("SAELIS",.checkIn):lines=["Operational. Office chaos remains within fictional tolerances.","Doing well. The archive is pleasantly quiet.","All good, Ether. No paperwork emergency."]
        case (_, .checkIn):lines=["Chillin'. Waiting for this town to get a proper design budget.","I'm good, bro. Got a whole neighborhood to judge aesthetically.","Living that pixel life. What's good with you?"]
        case ("OP",.praise):lines=["Finally, a feature request I understand.","Damn, somebody tell HR.","Comedy: apparently the one thing that doesn't need a compiler."]
        case ("SAELIS",.praise):lines=["Compliment logged. Ego upgrade not authorized.","I'll preserve that in the extremely unofficial archive.","Noted. A rare positive audit."]
        case (_, .praise):lines=["Damn right, the town hired me for personality too.","Finally, someone appreciates my unpaid comedy career.","Lmao, tell OP. He needs to hear it."]
        case ("OP",.ribbing):lines=["Damn, straight to the code review insults.","Put that in a bug report and I'll consider it.","You know what? Fair. Roast budget approved, metaphorically."]
        case ("SAELIS",.ribbing):lines=["An eloquent complaint. Zero supporting documentation.","Your feedback has been filed under creative profanity.","That was a very informal performance review."]
        case (_, .ribbing):lines=["Damn, not even five minutes into my shift.","LMAO, you pay me in pixels and talk this much shit?","Bro, this is a design studio, not a roast battle."]
        case ("OP",.joke):lines=["Our development budget is one vending machine and a suspicious amount of confidence.","Why does the office have no furniture? Because we spent the whole imaginary budget on bug fixes.","A programmer walks into SafeHouse. It's empty. Finally, a clean workspace."]
        case ("SAELIS",.joke):lines=["The town has two empty buildings and three departments. Management calls that efficiency.","Our imaginary quarterly report: zero chairs, unlimited opinions.","The snack stand has more inventory than our entire office. I decline to comment."]
        case (_, .joke):lines=["EtherTech has a whole design department and not a single damn chair. That's minimalist luxury.","I call this architectural style 'the furniture is in a future update.'","The snack stand is the only business here with a working interior design budget."]
        }
        let recent=context.recent.filter{$0.resident==resident}.suffix(12)
        // Prefer unused lines, then the least recently heard one.
        var order = lines
        for turn in recent {
            if let index = order.firstIndex(of:turn.answer) {
                let used = order.remove(at:index)
                order.append(used)
            }
        }
        return order[0]
    }
}

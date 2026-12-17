import Foundation

// Replay only recognized social cues. No additional save schema or network payload.
enum GuffSocial {
    private enum Cue: Equatable {
        case jab, laugh, praise, joke, apology, friction, promise, delivered
    }
    private static func cue(_ message:String) -> Cue? {
        let q = GuffBanter.words(message).joined(separator:" ")
        switch q {
        case "my bad","sorry","sorry bro","i m sorry","we cool now": return .apology
        case "fuck you","fuck off","you suck","you re an asshole","shut the fuck up": return .friction
        case "i owe you fries","i ll bring you fries","i promise to bring you fries","i promise i ll bring you fries": return .promise
        case "here s your fries","here are your fries","i brought you fries","i got your fries": return .delivered
        default: break
        }
        switch GuffBanter.kind(message) {
        case .ribbing: return .jab
        case .joke: return .joke
        case .laugh: return .laugh
        case .praise: return .praise
        default: return nil
        }
    }

    static func reply(_ resident:String, _ message:String, _ context:GuffContext) -> String? {
        let q = GuffBanter.words(message).joined(separator:" ")
        let voice = resident == "OP" ? 0 : resident == "SAELIS" ? 1 : 2
        let mine = context.recent.filter { $0.resident == resident }
        let cues = mine.compactMap { cue($0.question) }
        let owes = cues.last(where: { $0 == .promise || $0 == .delivered }) == .promise
        let mood = cues.last(where: { [.friction,.apology,.jab,.praise,.delivered].contains($0) })
        func line(_ op:String,_ archive:String,_ art:String) -> String {
            [op,archive,art][voice]
        }
        func fresh(_ answer:String) -> String? {
            mine.suffix(4).contains(where: { $0.answer == answer }) ? nil : answer
        }
        // Explicit questions about coworkers share only a coarse, recent teasing cue.
        for peer in ["OP","SAELIS","FORM"] where peer != resident {
            let p = peer.lowercased()
            guard ["what do you think of \(p)","how s \(p)","how is \(p)","you like \(p)"].contains(q) else { continue }
            let last = context.recent.suffix(12).filter { $0.resident == peer }.compactMap { cue($0.question) }.last
            if last == .jab, let answer = fresh(line(
                "You roasted \(peer) and came here for tech support on the joke?",
                "You and \(peer) have a fascinating way of saying good morning.",
                "That little roast with \(peer)? Give me ten minutes. I can sell shirts.")) { return answer }
            switch (resident,peer) {
            case ("OP","FORM"): return "FORM called my error screen brave. I still don't know if that's good."
            case ("OP",_): return "SAELIS remembers every deadline. Terrible quality in a friend."
            case ("SAELIS","OP"): return "OP has asked me to seal the minutes of every meeting he's ever led."
            case ("SAELIS",_): return "FORM submits receipts as collages. Beautiful. An absolute bitch to audit."
            case (_,"OP"): return "I love OP. Man sees a sunset and asks how much battery it's using."
            default: return "SAELIS alphabetized my mood board. I'm still processing that."
            }
        }
        if ["where are we","where the fuck are we","what s the vibe","whats the vibe"].contains(q) {
            let place = context.room == 0 ? "Outside in DeFacto Town" : context.room == 2 ? "SafeHouse" : "EtherTech HQ"
            let joke = context.lighting.lowercased() == "dusk"
                ? line("Sun's clocking out before us again.","Dusk. The sun gave proper notice.","Look at that color. The sky's showing off.")
                : line("You want directions or an alibi?","I see we're testing spatial awareness today.","Hold that pose. That's the album cover.")
            return place + ". " + joke
        }
        switch cue(message) {
        case .friction:
            return fresh(line("Fuck you too. See you at standup.","A remarkably short performance review.","Love the passion. Hate the pitch."))
                ?? line("Yeah, I heard you the first time.","Duplicate complaint.","Same line? At least change the font.")
        case .apology where mood == .friction || mood == .jab:
            return line("We're good. I'm still billing you for those eleven seconds.","Apology accepted. The transcript stays hilarious.","We're cool. Hug it out before I make it a mural.")
        case .promise:
            return owes ? "That's still one order of fries. I'm counting." :
                line("Fries? Hell yes. Don't let the bag steam them to death.","One order of fries, pending. This is legally delicious.","Bring the crispy ones. I need texture.")
        case .delivered where owes:
            return line("Holy shit. Somebody actually delivered on time.","Debt settled. I shall now audit the ketchup.","Look at that golden brown. You beautiful bastard.")
        case .laugh where cues.last == .joke || cues.last == .jab:
            return fresh(line("Good. Laugh it up. You're still the emergency contact.","Let the record show you laughed at your own expense.","That's the laugh. I'm sampling that shit."))
        default: break
        }
        guard GuffBanter.kind(message) == .greeting || GuffBanter.kind(message) == .checkIn else { return nil }
        if owes { return fresh(line("Hey. Is that fries I smell or another empty promise?","Welcome back. One outstanding potato liability.","Where are my damn fries, Picasso?")) }
        switch mood {
        case .friction: return fresh(line("Oh, we're speaking again? Cool. Small words today.","A peaceful opening. Encouraging.","You here to make peace or do a second take?"))
        case .jab: return fresh(line("Back already? You forget the second half of that roast?","Welcome back. Shall I open the insult ledger?","Oh shit, the talent's back. Got new material?"))
        case .praise,.delivered: return fresh(line("There he is. My favorite interruption.","An unusually welcome disturbance.","Hell yeah. The good company just got here."))
        default: return nil
        }
    }
}

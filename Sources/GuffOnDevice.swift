import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum GuffOnDeviceError:LocalizedError{
    case unavailable, invalidOutput
    var errorDescription:String?{
        switch self{
        case .unavailable:return "Neural backend unavailable"
        case .invalidOutput:return "Neural reply failed dialogue validation"
        }
    }
}
#if canImport(FoundationModels)
@available(iOS 26.0, macOS 26.0, *)
@Generable
struct GroundedDraft {
    @Guide(description:"One short paraphrase of what Ether is asking, not a reply or hidden reasoning.")
    var meaning:String
    @Guide(description:"Direct natural response from the selected character to Ether.")
    var reply:String
}
#endif
@MainActor enum GuffOnDevice {
    static var available:Bool{
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *){
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }
    // R10 reconstructs bounded dialogue state from app-owned records on every turn.
    // Retain the reset interface for existing work dispatchers; no cached session survives.
    static func reset(world:Int,resident:String){}
    static func respond(world:Int,resident:String,message:String,context:GuffContext)async throws->String{
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *){
            guard SystemLanguageModel.default.isAvailable else{throw GuffOnDeviceError.unavailable}
            let frame=GuffGrounding.frame(resident:resident,message:message,context:context)
            let settings=GenerationOptions(temperature:0.45,maximumResponseTokens:256)
            var repair:String?
            for attempt in 0..<2{
                // Current participant identity is authoritative. Old contaminated replies are not replayed.
                let session=LanguageModelSession(model:SystemLanguageModel.default,instructions:GuffGrounding.profile(resident))
                let prompt=GuffGrounding.prompt(frame:frame,context:context,repair:repair)
                do{
                    let response=try await session.respond(to:prompt,generating:GroundedDraft.self,options:settings)
                    try Task.checkCancellation()
                    let draft=response.content
                    guard !draft.meaning.trimmingCharacters(in:.whitespacesAndNewlines).isEmpty,
                          draft.meaning.utf8.count<=1024,
                          let answer=GuffXeno.validatedNeural(draft.reply) else{
                        repair="Interpretation or response was invalid.";continue
                    }
                    if let reason=GuffGrounding.rejection(answer,frame:frame,context:context){
                        repair=reason;continue
                    }
                    // Only the final validated reply is displayed; semantic paraphrase never executes tools.
                    return answer
                }catch{
                    try Task.checkCancellation()
                    if attempt==1{throw error}
                    repair="Generation failed; answer briefly and directly."
                }
            }
            throw GuffOnDeviceError.invalidOutput
        }
        #endif
        throw GuffOnDeviceError.unavailable
    }
}

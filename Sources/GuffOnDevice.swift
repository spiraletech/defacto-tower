import Foundation
#if canImport(FoundationModels)
import FoundationModels
#endif

enum GuffOnDeviceError:LocalizedError{
    case unavailable, invalidOutput
    var errorDescription:String?{
        switch self{
        case .unavailable:return "On-device model unavailable"
        case .invalidOutput:return "On-device output exceeded the local response contract"
        }
    }
}
enum GuffOnDevice {
    static var available:Bool{
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *){
            return SystemLanguageModel.default.isAvailable
        }
        #endif
        return false
    }
    // Explicit system on-device model. No cloud provider, key, tools or HTTP.
    static func respond(resident:String,message:String,context:GuffContext)async throws->String{
        #if canImport(FoundationModels)
        if #available(iOS 26.0, macOS 26.0, *){
            guard SystemLanguageModel.default.isAvailable else{throw GuffOnDeviceError.unavailable}
            let session=LanguageModelSession(model:SystemLanguageModel.default,instructions:GuffXeno.instructions(resident))
            let prompt=GuffXeno().neuralPrompt(resident:resident,message:message,context:context)
            let options=GenerationOptions(temperature:0.65,maximumResponseTokens:192)
            let response=try await session.respond(to:prompt,options:options)
            try Task.checkCancellation()
            guard let text=GuffXeno.validatedNeural(response.content) else{throw GuffOnDeviceError.invalidOutput}
            return text
        }
        #endif
        throw GuffOnDeviceError.unavailable
    }
}

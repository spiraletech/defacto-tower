import Foundation

// Lossless pagination: the renderer supplies a measured fit predicate.
// Split on grapheme clusters; prefer whitespace without dropping it.
enum SpeechPages {
    static func split(_ text:String,fits:(String)->Bool)->[String] {
        guard !text.isEmpty else{return []}
        let chars=Array(text)
        var pages=[String](),start=0
        while start<chars.count {
            var lo=1,hi=chars.count-start,best=0
            while lo<=hi {
                let mid=lo+(hi-lo)/2
                if fits(String(chars[start..<start+mid])){best=mid;lo=mid+1}
                else{hi=mid-1}
            }
            // On extremely tiny viewports progress by one grapheme. The renderer
            // can reflow when the keyboard closes; the text remains intact.
            var length=max(1,best)
            if start+length<chars.count && length>8 {
                let lower=max(1,length/2)
                for k in stride(from:length,through:lower,by:-1) {
                    if chars[start+k-1].isWhitespace {length=k;break}
                }
            }
            pages.append(String(chars[start..<start+length]));start+=length
        }
        return pages
    }
}

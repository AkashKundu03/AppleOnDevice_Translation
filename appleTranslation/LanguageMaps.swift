import Foundation

enum LanguageMaps {
    static let uiToTag: [String: String] = [
        "English":"en","Dutch":"nl","French":"fr","German":"de","Italian":"it","Polish":"pl",
        "Spanish":"es","Swedish":"sv","Danish":"da","Russian":"ru","Japanese":"ja","Portuguese":"pt"
    ]
    static let tagToUI: [String:String] = {
        var m: [String:String] = [:]
        uiToTag.forEach { m[$1] = $0 }
        return m
    }()
    static let supportedTags: Set<String> = ["en","nl","fr","de","it","pl","es","sv","da","ru","ja","pt"]
    
    static func tag(forDisplay ui: String) -> String? { uiToTag[ui] }
    static func display(forTag tag: String) -> String? { tagToUI[tag] }
    static func isSupported(tag: String) -> Bool { supportedTags.contains(tag) }
}

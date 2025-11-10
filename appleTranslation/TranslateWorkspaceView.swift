import SwiftUI
import UIKit

struct TranslateWorkspaceView: View {
    private let pillHeight: CGFloat = 28
    private let editorHeight: CGFloat = 260
    
    private let allLangs = [
        "Auto-detect",
        "English","Dutch","French","German","Italian","Polish",
        "Spanish","Swedish","Danish","Russian","Japanese","Portuguese"
    ]
    
    private let quickLangs = [
        "Spanish","French","German","Italian","Portuguese","Russian","Japanese","Danish"
    ]
    
    private let initialText: String
    
    @State private var fromLangSelection: String = "Auto-detect"
    @State private var fromLangDisplay: String   = "Auto-detect"
    @State private var toLang: String = "French"
    
    @State private var originalText: String
    @State private var translatedText: String = ""
    
    @State private var mode: Mode = .original
    @State private var isTranslating = false
    
    @State private var lastDetectedSupported: Bool = true
    
    private let translator = TranslatorService()
    
    init(initialText: String = DemoText.combined) {
        self.initialText = initialText
        _originalText = State(initialValue: initialText)
    }
    
    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 16) {
                    
                    HStack(spacing: 10) {
                        LangMenu(
                            title: "From",
                            selection: $fromLangSelection,
                            langs: allLangs,
                            displayTextOverride: fromLangDisplay
                        )
                        
                        SwapButton {
                            swap(&fromLangSelection, &toLang)
                            swap(&fromLangDisplay, &toLang)
                        }
                        
                        LangMenu(
                            title: "To",
                            selection: $toLang,
                            langs: allLangs.filter { $0 != "Auto-detect" }
                        )
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 8)
                    
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(quickLangs, id: \.self) { l in
                                Chip(title: l, isSelected: l == toLang) { toLang = l }
                            }
                        }
                        .padding(.horizontal, 20)
                    }
                    
                    HStack(spacing: 10) {
                        Text(mode == .original ? "CONTENT" : "TRANSLATED (\(toLang))")
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.secondary)
                        
                        Spacer()
                        
                        if !translatedText.isEmpty {
                            ModePill(mode: $mode, fixedHeight: pillHeight)
                                .frame(height: pillHeight)
                        }
                        
                        if mode == .translated && !translatedText.isEmpty {
                            Button {
                                UIPasteboard.general.string = translatedText
                            } label: {
                                Image(systemName: "doc.on.doc")
                                    .font(.system(size: 16, weight: .semibold))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Copy translated")
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    Card {
                        if mode == .original {
                            TextEditor(text: $originalText)
                                .frame(height: editorHeight)
                                .scrollContentBackground(.hidden)
                                .textInputAutocapitalization(.sentences)
                                .disableAutocorrection(false)
                                .onChange(of: originalText) { newValue in
                                    handleTextChanged(newValue)
                                }
                        } else {
                            TextEditor(text: $translatedText)
                                .frame(height: editorHeight)
                                .scrollContentBackground(.hidden)
                                .textInputAutocapitalization(.sentences)
                                .disableAutocorrection(false)
                        }
                    }
                    .padding(.horizontal, 20)
                    
                    if fromLangSelection == "Auto-detect" && lastDetectedSupported == false {
                        Text("This language is not supported for translation.")
                            .font(.footnote.weight(.semibold))
                            .foregroundColor(.red)
                            .padding(.horizontal, 20)
                    }
                    
                    Button { translateNow() } label: {
                        Text(isTranslating ? "Translating…" : "Translate")
                            .font(.headline)
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 14)
                            .background(RoundedRectangle(cornerRadius: 14).fill(Color.accentColor))
                            .foregroundStyle(.white)
                    }
                    .disabled(
                        originalText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                        || isTranslating
                        || (fromLangSelection == "Auto-detect" && lastDetectedSupported == false)
                    )
                    .padding(.horizontal, 20)
                }
                .padding(.bottom, 24)
            }
            .navigationTitle("Translate")
        }
    }
    
    // MARK: - Actions
    
    private func handleTextChanged(_ newValue: String) {
        guard fromLangSelection == "Auto-detect" else { return }
        
        let trimmed = newValue.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            fromLangDisplay = "Auto-detect"
            lastDetectedSupported = true
            return
        }
        
        translator.identifySourceUI(for: trimmed) { detectedUI in
            DispatchQueue.main.async {
                if detectedUI == "Unsupported" {
                    fromLangDisplay = "Unsupported"
                    lastDetectedSupported = false
                } else {
                    fromLangDisplay = detectedUI
                    lastDetectedSupported = true
                }
            }
        }
    }
    
    private func translateNow() {
        isTranslating = true
        
        let src = originalText.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if fromLangSelection == "Auto-detect", lastDetectedSupported == false {
            isTranslating = false
            translatedText = "This language is not supported for translation."
            mode = .translated
            return
        }
        
        // Same-language guard: convert UI names → tags via LanguageMaps
        let fromUI = (fromLangSelection == "Auto-detect" ? fromLangDisplay : fromLangSelection)
        if let fromTag = LanguageMaps.tag(forDisplay: fromUI),
           let toTag = LanguageMaps.tag(forDisplay: toLang),
           fromTag == toTag {
            isTranslating = false
            translatedText = "Source and target languages are the same."
            mode = .translated
            return
        }
        
        translator.translate(text: src, from: fromLangSelection, to: toLang) { result in
            DispatchQueue.main.async {
                isTranslating = false
                switch result {
                case .success(let tr):
                    translatedText = tr.text
                    mode = .translated
                    if fromLangSelection == "Auto-detect" {
                        fromLangDisplay = tr.resolvedSourceUI
                    } else {
                        fromLangDisplay = fromLangSelection
                    }
                case .failure(let err):
                    translatedText =
                    """
                    Unable to translate right now.
                    
                    \(err.localizedDescription)
                    
                    Keep your device on Wi-Fi so language packs can finish installing, \
                    then try again.
                    """
                    mode = .translated
                }
            }
        }
    }
    
    // MARK: - Small types/components
    
    enum Mode { case original, translated }
    
    private struct ModePill: View {
        @Binding var mode: Mode
        var fixedHeight: CGFloat
        var body: some View {
            HStack(spacing: 0) {
                Button("Original") { mode = .original }
                    .font(.caption.weight(.semibold))
                    .frame(height: fixedHeight - 4)
                    .padding(.horizontal, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(mode == .original ? Color.white : .clear))
                Button("Translated") { mode = .translated }
                    .font(.caption.weight(.semibold))
                    .frame(height: fixedHeight - 4)
                    .padding(.horizontal, 10)
                    .background(RoundedRectangle(cornerRadius: 10).fill(mode == .translated ? Color.white : .clear))
            }
            .padding(2)
            .background(Color(.systemGray6))
            .clipShape(RoundedRectangle(cornerRadius: 12))
        }
    }
    
    private struct LangMenu: View {
        let title: String
        @Binding var selection: String
        let langs: [String]
        var displayTextOverride: String? = nil
        var body: some View {
            Menu {
                ForEach(langs, id: \.self) { lang in
                    Button(lang) { selection = lang }
                }
            } label: {
                HStack(spacing: 8) {
                    Text(title).font(.caption).foregroundStyle(.secondary)
                    Text(displayTextOverride ?? selection).font(.subheadline.weight(.semibold)).lineLimit(1)
                    Image(systemName: "chevron.down").font(.caption2)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(RoundedRectangle(cornerRadius: 12).fill(Color(.systemGray6)))
            }
        }
    }
    
    private struct SwapButton: View {
        let action: () -> Void
        var body: some View {
            Button(action: action) {
                Image(systemName: "arrow.left.arrow.right")
                    .font(.system(size: 16, weight: .semibold))
                    .frame(width: 36, height: 36)
                    .background(.ultraThinMaterial, in: Circle())
            }.buttonStyle(.plain)
        }
    }
    
    private struct Chip: View {
        let title: String
        var isSelected: Bool = false
        var tap: () -> Void
        var body: some View {
            Button(action: tap) {
                Text(title)
                    .font(.subheadline.weight(.semibold))
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Capsule(style: .continuous).fill(isSelected ? Color.accentColor.opacity(0.15) : Color(.systemGray6)))
                    .foregroundStyle(isSelected ? Color.accentColor : .primary)
            }.buttonStyle(.plain)
        }
    }
    
    private struct Card<Content: View>: View {
        @ViewBuilder var content: Content
        var body: some View {
            VStack(alignment: .leading, spacing: 0) { content }
                .padding(14)
                .background(RoundedRectangle(cornerRadius: 16).fill(Color(.systemGray6)))
        }
    }
    
    private enum DemoText {
        static let combined = """
SUMMARY
I am discussing the issue with the timing of new delivery, which is causing problems now.

KEY POINTS
• There is a problem related to the timing of Prata delivery.
• The issue concerns delivery from top to bottom.
• The problem is current and ongoing.
"""
    }
}

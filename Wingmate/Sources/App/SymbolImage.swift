import AppKit
import SwiftUI

/// SF Symbols and Wingmate's own symbols (asset catalog, names starting "wingmate.") under one
/// name, so a custom symbol sizes and tints like the system ones (spec M-29).
enum SymbolImage {
    nonisolated static func isCustom(_ name: String) -> Bool { name.hasPrefix("wingmate.") }

    static func nsImage(_ name: String, description: String? = nil) -> NSImage? {
        if isCustom(name) {
            let image = NSImage(symbolName: name, bundle: .main, variableValue: 1)
            image?.accessibilityDescription = description
            return image
        }
        return NSImage(systemSymbolName: name, accessibilityDescription: description)
    }
}

extension Image {
    /// An SF Symbol, or Wingmate's own symbol by its asset name (spec M-29).
    init(symbol name: String) {
        if SymbolImage.isCustom(name) {
            self.init(name)
        } else {
            self.init(systemName: name)
        }
    }
}

extension Label where Title == Text, Icon == Image {
    /// A label with an SF Symbol or one of Wingmate's own symbols (spec M-29).
    init(_ title: String, symbol name: String) {
        self.init { Text(title) } icon: { Image(symbol: name) }
    }
}

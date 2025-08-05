//
//  Extensions.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//
import SwiftUI

extension Color {
    init(hex: String) {
        let hex = hex.trimmingCharacters(in: CharacterSet.alphanumerics.inverted)
        var int: UInt64 = 0
        Scanner(string: hex).scanHexInt64(&int)
        let a, r, g, b: UInt64
        switch hex.count {
        case 3: // RGB (12-bit)
            (a, r, g, b) = (255, (int >> 8) * 17, (int >> 4 & 0xF) * 17, (int & 0xF) * 17)
        case 6: // RGB (24-bit)
            (a, r, g, b) = (255, int >> 16, int >> 8 & 0xFF, int & 0xFF)
        case 8: // ARGB (32-bit)
            (a, r, g, b) = (int >> 24, int >> 16 & 0xFF, int >> 8 & 0xFF, int & 0xFF)
        default:
            (a, r, g, b) = (1, 1, 1, 0)
        }
        self.init(
            .sRGB,
            red: Double(r) / 255,
            green: Double(g) / 255,
            blue:  Double(b) / 255,
            opacity: Double(a) / 255
        )
    }
}

extension ContentBlock {
    /// Converts HTML text to plain text by stripping HTML tags
    var plainText: String {
        guard let text = properties.text, !text.isEmpty else {
            return properties.title ?? ""
        }
        
        return text.htmlToPlainText()
    }
    
    /// Converts HTML text to NSAttributedString for rich text display
    var attributedText: NSAttributedString {
        guard let text = properties.text, !text.isEmpty else {
            return NSAttributedString(string: properties.title ?? "")
        }
        
        return text.htmlToAttributedString()
    }
}

extension String {
    /// Converts HTML string to plain text by removing all HTML tags
    func htmlToPlainText() -> String {
        // Remove HTML tags using regex
        let htmlTagPattern = "<[^>]+>"
        let plainText = self.replacingOccurrences(
            of: htmlTagPattern,
            with: "",
            options: .regularExpression
        )
        
        // Decode HTML entities
        return plainText.htmlDecoded()
    }
    
    /// Converts HTML string to NSAttributedString while preserving formatting
    func htmlToAttributedString() -> NSAttributedString {
        guard let data = self.data(using: .utf8) else {
            return NSAttributedString(string: self)
        }
        
        do {
            let attributedString = try NSAttributedString(
                data: data,
                options: [
                    .documentType: NSAttributedString.DocumentType.html,
                    .characterEncoding: String.Encoding.utf8.rawValue
                ],
                documentAttributes: nil
            )
            return attributedString
        } catch {
            print("Error converting HTML to attributed string: \(error)")
            return NSAttributedString(string: self.htmlToPlainText())
        }
    }
    
    /// Decodes common HTML entities
    func htmlDecoded() -> String {
        // First handle numeric entities
        var result = self
        
        // Handle numeric character references like &#160; (non-breaking space)
        let numericPattern = "&#(\\d+);"
        if let regex = try? NSRegularExpression(pattern: numericPattern) {
            let nsString = result as NSString
            let matches = regex.matches(in: result, range: NSRange(location: 0, length: nsString.length))
            
            // Process matches in reverse order to avoid range issues
            for match in matches.reversed() {
                if let numberRange = Range(match.range(at: 1), in: result),
                   let number = Int(result[numberRange]) {
                    let character = Character(UnicodeScalar(number) ?? UnicodeScalar(32)!) // Default to space
                    let fullRange = Range(match.range(at: 0), in: result)!
                    result.replaceSubrange(fullRange, with: String(character))
                }
            }
        }
        
        // Handle named entities
        let entities = [
            "&amp;": "&",
            "&lt;": "<",
            "&gt;": ">",
            "&quot;": "\"",
            "&apos;": "'",
            "&#39;": "'",
            "&nbsp;": " ",       // Non-breaking space
            "&#160;": " ",       // Non-breaking space (numeric)
            "&#8203;": "",       // Zero-width space from your editor
            "&mdash;": "—",      // Em dash
            "&ndash;": "–",      // En dash
            "&hellip;": "…",     // Ellipsis
            "&copy;": "©",       // Copyright
            "&reg;": "®",        // Registered trademark
            "&trade;": "™"       // Trademark
        ]
        
        for (entity, replacement) in entities {
            result = result.replacingOccurrences(of: entity, with: replacement)
        }
        
        return result
    }
}

// MARK: - SwiftUI Text Extensions
extension Text {
    /// Creates a Text view from HTML content, stripping formatting for preview
    init(htmlContent: String) {
        self.init(htmlContent.htmlToPlainText())
    }
}

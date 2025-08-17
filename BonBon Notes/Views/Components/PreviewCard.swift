//
//  PreviewCard.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//
import SwiftUI
import PencilKit

struct PreviewCard<T: PreviewableItem>: View {
    let item: T
    let onToggleStar: (T) -> Void
    let onToggleArchive: (T) -> Void
    let onDelete: (T) -> Void
    
    var body: some View {
        GeometryReader{ geometry in
            VStack(alignment: .leading, spacing: 8) {
                if let note = item as? Note, let drawingData = note.drawingData {
                    DrawingPreviewView(drawingData: drawingData, paperType: note.theme.paperType)
                        .frame(height: geometry.size.width * sqrt(2))
                        .cornerRadius(10)
                } else if let workspace = item as? Workspace {
                    WorkspacePreview(workspace: workspace)
                        .cornerRadius(10)
                        .padding(.top, 20)
                        .padding(.bottom, 20)
                }
                
                HStack {
                    if let note = item as? Note, ((note.drawingData?.isEmpty) == false) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text(item.title)
                                .font(.headline)
                                .foregroundStyle(.primary)
                        }
                    }
                    
                    Spacer()
                    
                    //date modified
                    Text("\(item.modifiedDate.formatted(date: .abbreviated, time: .omitted))")
                        .foregroundColor(.secondary)
                    
                    // Star button
                    Button(action: {
                        onToggleStar(item)
                    }) {
                        Image(systemName: item.isStarred ? "star.fill" : "star")
                            .foregroundColor(item.isStarred ? .yellow : .gray)
                            .font(.system(size: 16))
                    }
                    .buttonStyle(PlainButtonStyle())
                }
            }
            .padding()
            .background(Color(.pageColour))
            .cornerRadius(16)
            .shadow(color: .primary.opacity(0.05), radius: 10)
            .contextMenu {
                Button(action: {
                    onToggleStar(item)
                }) {
                    Label(item.isStarred ? "Remove Star" : "Star", systemImage: item.isStarred ? "star.slash" : "star")
                }
                
                Button(action: {
                    onToggleArchive(item)
                }) {
                    Label(item.isArchived ? "Unarchive" : "Archive", systemImage: item.isArchived ? "tray.and.arrow.up" : "tray.and.arrow.down")
                }
                
                Button(role: .destructive, action: {
                    onDelete(item)
                }) {
                    Label("Delete", systemImage: "trash")
                }
            }
        }
    }
}

struct WorkspacePreview: View {
    let workspace: Workspace
    
    @State private var headingLevel: Int?
    
    var body: some View {
        ZStack {
            Text("\(workspace.title)")
                .font(.system(size: 30, weight: .bold))
        }
          
        VStack {
            if !(workspace.contentBlocks.isEmpty) {
                ForEach(workspace.contentBlocks.prefix(15)) { block in
                    HStack {
                        switch block.type {
                        case .heading:
                            // Use plain text for headings
                            Text(block.plainText)
                                .font(.system(size: 30-2*(CGFloat(block.properties.level ?? 1)), weight: .bold))
                        case .paragraph:
                            // Use rich text preview for paragraphs
                            if let htmlText = block.properties.text, !htmlText.isEmpty {
                                RichTextPreview(htmlContent: htmlText)
                            } else {
                                Text(block.properties.title ?? "")
                            }
                        case .bulletedList:
                            HStack {
                                Text("•")
                                if let htmlText = block.properties.text, !htmlText.isEmpty {
                                    RichTextPreview(htmlContent: htmlText)
                                } else {
                                    Text(block.properties.title ?? "")
                                }
                            }
                        case .numberedList:
                            HStack {
                                Text("\(block.properties.level ?? 1).")
                                if let htmlText = block.properties.text, !htmlText.isEmpty {
                                    RichTextPreview(htmlContent: htmlText)
                                } else {
                                    Text(block.properties.title ?? "")
                                }
                            }
                        case .todoList:
                            HStack {
                                Image(systemName: block.properties.checked == true ? "checkmark.square" : "square")
                                    .foregroundColor(.secondary)
                                if let htmlText = block.properties.text, !htmlText.isEmpty {
                                    RichTextPreview(htmlContent: htmlText)
                                } else {
                                    Text(block.properties.title ?? "")
                                }
                            }
                        case .note:
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(.systemGray6))
                                    .frame(width: 100, height: 141)
                            }
                        case .table:
                            ZStack {
                                RoundedRectangle(cornerRadius: 8)
                                    .fill(Color(.systemGray6))
                                    .frame(width: 120, height: 50)
                            }
                        }
                        Spacer()
                    }
                    .padding(.vertical, 1)
                }
            } else {
                Text("No Content Available")
            }
        }
    }
}

struct HTMLParser {
    /// Parse HTML and extract text with basic formatting information
    static func parseHTML(_ html: String) -> [(text: String, isBold: Bool, isItalic: Bool, isUnderlined: Bool)] {
        var result: [(text: String, isBold: Bool, isItalic: Bool, isUnderlined: Bool)] = []
        
        // Simple regex-based parser for your specific use case
        let pattern = #"(?:<span[^>]*style="([^"]*)"[^>]*>([^<]*)</span>|([^<]+))"#
        
        do {
            let regex = try NSRegularExpression(pattern: pattern)
            let nsString = html as NSString
            let matches = regex.matches(in: html, range: NSRange(location: 0, length: nsString.length))
            
            for match in matches {
                if match.range(at: 1).location != NSNotFound && match.range(at: 2).location != NSNotFound {
                    // Styled span
                    let style = nsString.substring(with: match.range(at: 1))
                    let rawText = nsString.substring(with: match.range(at: 2))
                    let text = rawText.htmlDecoded() // Decode HTML entities
                    
                    let isBold = style.contains("font-weight: bold") || style.contains("font-weight:bold")
                    let isItalic = style.contains("font-style: italic") || style.contains("font-style:italic")
                    let isUnderlined = style.contains("text-decoration: underline") || style.contains("text-decoration:underline")
                    
                    if !text.isEmpty && text != "​" { // Ignore zero-width spaces
                        result.append((text: text, isBold: isBold, isItalic: isItalic, isUnderlined: isUnderlined))
                    }
                } else if match.range(at: 3).location != NSNotFound {
                    // Plain text
                    let rawText = nsString.substring(with: match.range(at: 3))
                    let text = rawText.htmlDecoded() // Decode HTML entities
                    if !text.isEmpty && text != "​" { // Ignore zero-width spaces
                        result.append((text: text, isBold: false, isItalic: false, isUnderlined: false))
                    }
                }
            }
        } catch {
            print("Regex error: \(error)")
            // Fallback to plain text
            result.append((text: html.htmlToPlainText(), isBold: false, isItalic: false, isUnderlined: false))
        }
        
        // If no matches found, fallback to decoded plain text
        if result.isEmpty {
            let plainText = html.htmlToPlainText()
            if !plainText.isEmpty {
                result.append((text: plainText, isBold: false, isItalic: false, isUnderlined: false))
            }
        }
        
        return result
    }
}

struct RichTextPreview: View {
    let htmlContent: String
    let maxLines: Int = 3
    
    var body: some View {
        let parsedContent = HTMLParser.parseHTML(htmlContent)
        
        Text(attributedText(from: parsedContent))
            .lineLimit(maxLines)
    }
    
    private func attributedText(from parsedContent: [(text: String, isBold: Bool, isItalic: Bool, isUnderlined: Bool)]) -> AttributedString {
        var result = AttributedString()
        
        for item in parsedContent {
            var attributedText = AttributedString(item.text)
            
            if item.isBold {
                attributedText.font = .system(.body, design: .default, weight: .bold)
            }
            
            if item.isItalic {
                attributedText.font = attributedText.font?.italic() ?? .system(.body).italic()
            }
            
            if item.isUnderlined {
                attributedText.underlineStyle = .single
            }
            
            result.append(attributedText)
        }
        
        return result
    }
}

struct DrawingPreviewView: View {
    let drawingData: Data
    let paperType: PaperType
    @State private var drawing: PKDrawing?
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(.pageColour)
                        .shadow(color: .black.opacity(0.1), radius: 4, x: 0, y: 2)
                        .frame(width: geometry.size.width,
                               height: geometry.size.width * sqrt(2))
                    
                    PageTexture(
                        paperType: paperType,
                        pageWidth: geometry.size.width,
                        pageHeight: geometry.size.width * sqrt(2),
                        zoomScale: 1.0,
                        anchor: UnitPoint(x: 0.5, y: 0.5)
                    )
                    .background(.red)
                    
                    if let drawing = drawing {
                        PageDrawingPreview(
                            drawing: drawing,
                            pageWidth: geometry.size.width
                        )
                        .frame(
                            width: geometry.size.width,
                            height: geometry.size.width * sqrt(2)
                        )
                        .clipped()
                    }
                }
                .frame(width: geometry.size.width,
                       height: geometry.size.width * sqrt(2))
                .clipShape(RoundedRectangle(cornerRadius: 8))
            }
            .frame(width: geometry.size.width,
                   height: geometry.size.width * sqrt(2))
        }
        .onAppear {
            loadDrawing()
        }
    }
    
    private func loadDrawing() {
        do {
            if let pagesData = try? JSONDecoder().decode([Data].self, from: drawingData),
               let firstPageData = pagesData.first {
                drawing = try PKDrawing(data: firstPageData)
            } else {
                drawing = try PKDrawing(data: drawingData)
            }
        } catch {
            print("Failed to load drawing preview: \(error)")
            drawing = PKDrawing()
        }
    }
}

struct PageDrawingPreview: UIViewRepresentable {
    let drawing: PKDrawing
    let pageWidth: CGFloat
    
    func makeUIView(context: Context) -> PKCanvasView {
        let canvasView = PKCanvasView()
        canvasView.backgroundColor = .clear
        canvasView.isOpaque = false
        canvasView.isUserInteractionEnabled = false
        
        // Validate pageWidth to prevent NaN
        guard pageWidth > 0 && pageWidth.isFinite else {
            print("Invalid pageWidth: \(pageWidth)")
            return canvasView
        }
        
        // Calculate zoom scale with safety checks
        let standardPageWidth: CGFloat = UIScreen.main.bounds.width
        let currentZoomScale: CGFloat = max(0.1, min(pageWidth / standardPageWidth, 10.0))
        
        // Ensure zoom scale is valid
        guard currentZoomScale > 0 && currentZoomScale.isFinite else {
            print("Invalid zoom scale calculated: \(currentZoomScale)")
            canvasView.drawing = drawing
            return canvasView
        }
        
        print("Setting zoom scale: \(currentZoomScale)")
        
        canvasView.minimumZoomScale = currentZoomScale
        canvasView.maximumZoomScale = currentZoomScale
        canvasView.zoomScale = currentZoomScale
        
        // Set initial drawing
        canvasView.drawing = drawing
        adjustCanvasBounds(canvasView)
        return canvasView
    }
    
    func updateUIView(_ canvasView: PKCanvasView, context: Context) {
        // Only update if drawing has changed
        if canvasView.drawing != drawing {
            canvasView.drawing = drawing
            adjustCanvasBounds(canvasView)
        }
    }
    
    private func adjustCanvasBounds(_ canvasView: PKCanvasView) {
        let drawingBounds = drawing.bounds
        
        // Validate drawing bounds
        guard drawingBounds.width.isFinite && drawingBounds.height.isFinite &&
              drawingBounds.maxX.isFinite && drawingBounds.maxY.isFinite else {
            print("Invalid drawing bounds: \(drawingBounds)")
            // Set reasonable default content size
            canvasView.contentSize = CGSize(width: UIScreen.main.bounds.width, height: (UIScreen.main.bounds.width) * sqrt(2))
            canvasView.setContentOffset(.zero, animated: false)
            return
        }
        
        // Ensure minimum content size
        let contentWidth = max(drawingBounds.maxX, 100)
        let contentHeight = max(drawingBounds.maxY, 100)
        
        canvasView.contentSize = CGSize(
            width: contentWidth,
            height: contentHeight
        )

        canvasView.setContentOffset(.zero, animated: false)
        canvasView.setNeedsDisplay()
    }
}

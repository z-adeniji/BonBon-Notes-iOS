//
//  PageTexture.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 24/07/2025.
//

import SwiftUI

struct PageTexture: View {
    let smallSize = 15
    let mediumSize = 25
    let largeSize = 35
    let paperType: PaperType
    let pageWidth: CGFloat
    let pageHeight: CGFloat
    let lineColor: Color
    let magnifyBy: CGFloat
    let zoomScale: CGFloat
    
    init(paperType: PaperType, pageWidth: CGFloat, pageHeight: CGFloat, lineColor: Color = Color(.systemGray3), magnifyBy: CGFloat, zoomScale: CGFloat) {
        self.paperType = paperType
        self.pageWidth = pageWidth
        self.pageHeight = pageHeight
        self.lineColor = lineColor
        self.magnifyBy = magnifyBy
        self.zoomScale = zoomScale
    }
    
    // MARK: - Texture Implementations
    
    private func linedTexture(spacing: Int) -> some View {
        VStack(spacing: 0) {
            ForEach(0..<Int((pageHeight / CGFloat(spacing)) * 0.85), id: \.self) { _ in
                Spacer()
                    .frame(height: (CGFloat(spacing) * magnifyBy * zoomScale) * 0.5)
                Rectangle()
                    .fill(lineColor)
                    .frame(width: (pageWidth * zoomScale * magnifyBy) * 0.85, height: 0.5 * zoomScale * magnifyBy)
                Spacer()
                    .frame(height: (CGFloat(spacing) * magnifyBy * zoomScale) * 0.5)
            }
        }
        .frame(width: pageWidth * zoomScale * magnifyBy,
               height: pageHeight * zoomScale * magnifyBy)
        .clipShape(Rectangle())
    }
    
    private func squaredTexture(spacing: Int) -> some View {
        let scaledSpacing = CGFloat(spacing) * magnifyBy * zoomScale
        let contentWidth = pageWidth * zoomScale * magnifyBy * 0.85
        let contentHeight = pageHeight * zoomScale * magnifyBy * 0.85
        let lineThickness = 0.5 * zoomScale * magnifyBy
        
        let horizontalLineCount = Int(contentHeight / scaledSpacing) + 1
        let verticalLineCount = Int(contentWidth / scaledSpacing) + 1
        
        // Calculate the actual grid dimensions based on line counts
        let actualGridWidth = CGFloat(verticalLineCount - 1) * scaledSpacing
        let actualGridHeight = CGFloat(horizontalLineCount - 1) * scaledSpacing
        
        return ZStack {
            // Horizontal lines (they span the width of the grid)
            VStack(spacing: 0) {
                ForEach(0..<horizontalLineCount, id: \.self) { i in
                    Rectangle()
                        .fill(lineColor)
                        .frame(width: actualGridWidth, height: lineThickness)
                    
                    if i < horizontalLineCount - 1 {
                        Spacer()
                            .frame(height: scaledSpacing - lineThickness)
                    }
                }
            }
            
            // Vertical lines (they span the height of the grid)
            HStack(spacing: 0) {
                ForEach(0..<verticalLineCount, id: \.self) { i in
                    Rectangle()
                        .fill(lineColor)
                        .frame(width: lineThickness, height: actualGridHeight)
                    
                    if i < verticalLineCount - 1 {
                        Spacer()
                            .frame(width: scaledSpacing - lineThickness)
                    }
                }
            }
        }
        .frame(width: pageWidth * zoomScale * magnifyBy,
               height: pageHeight * zoomScale * magnifyBy)
        .clipShape(Rectangle())
    }
    
    var body: some View {
        ZStack {
            switch paperType {
            case .blank:
                EmptyView()
            case .smallSquared:
                smallSquaredTexture
            case .mediumSquared:
                mediumSquareTexture
            case .largeSquared:
                largeSquareTexture
            case .smallLined:
                smallLinedTexture
            case .mediumLined:
                mediumLinedTexture
            case .largeLined:
                largeLinedTexture
            }
        }
    }
    
    // MARK: - Computed Properties (removed 'private' modifier)
    
    var smallLinedTexture: some View {
        linedTexture(spacing: smallSize)
    }
    
    var mediumLinedTexture: some View {
        linedTexture(spacing: mediumSize)
    }
    
    var largeLinedTexture: some View {
        linedTexture(spacing: largeSize)
    }
    
    var smallSquaredTexture: some View {
        squaredTexture(spacing: smallSize)
    }
    
    var mediumSquareTexture: some View {
        squaredTexture(spacing: mediumSize)
    }
    
    var largeSquareTexture: some View {
        squaredTexture(spacing: largeSize)
    }
}

#Preview {
    ZStack {
        RoundedRectangle(
            cornerRadius: 10,
        )
        .fill(.white)
        .frame(width: 400, height: 564)
        
        PageTexture(
            paperType: .smallSquared,
            pageWidth: 400,
            pageHeight: 564,
            lineColor: .black,
            magnifyBy: 1,
            zoomScale: 1
        )
    }
    .frame(width: UIScreen.main.bounds.width, height: UIScreen.main.bounds.width)
    .background(.red)
}

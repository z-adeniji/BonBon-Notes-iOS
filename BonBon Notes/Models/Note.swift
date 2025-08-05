//
//  Note.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//

import SwiftUI

enum PaperType: String, Codable, CaseIterable {
    case blank = "blank"
    case smallSquared = "smallSquared"
    case mediumSquared = "mediumSquared"
    case largeSquared = "largeSquared"
    case smallLined = "smallLined"
    case mediumLined = "mediumLined"
    case largeLined = "largeLined"
}

extension PaperType {
    var displayName: String {
        switch self {
        case .blank:
            return "Blank"
        case .smallSquared:
            return "Small Grid"
        case .mediumSquared:
            return "Medium Grid"
        case .largeSquared:
            return "Large Grid"
        case .smallLined:
            return "Small Lines"
        case .mediumLined:
            return "Medium Lines"
        case .largeLined:
            return "Large Lines"
        }
    }
}

struct NoteTheme: Codable {
    var backgroundColour: String
    var paperType: PaperType
    
    init(
        backgroundColour: String,
        paperType: PaperType
    ) {
        self.backgroundColour = backgroundColour
        self.paperType = paperType
    }
}

struct Note: Identifiable, Codable, PreviewableItem {
    var id: UUID
    var title: String
    var content: String
    var createdDate: Date
    var modifiedDate: Date
    var isStarred: Bool
    var isArchived: Bool
    var imageName: String?
    var drawingData: Data?
    var theme: NoteTheme
    
    init(
        id: UUID = UUID(),
        title: String,
        content: String = "",
        createdDate: Date = Date(),
        modifiedDate: Date = Date(),
        isStarred: Bool = false,
        isArchived: Bool = false,
        imageName: String? = nil,
        drawingData: Data? = nil,
        theme: NoteTheme
    ) {
        self.id = id
        self.title = title
        self.content = content
        self.createdDate = createdDate
        self.modifiedDate = modifiedDate
        self.isStarred = isStarred
        self.isArchived = isArchived
        self.imageName = imageName
        self.drawingData = drawingData
        self.theme = theme
    }
}

//
//  Workspace.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//

import SwiftUI

enum fonts: String, Codable, CaseIterable {
    case sans = "sans"
    case serif = "serif"
    case mono = "mono"
}

struct Workspace: PreviewableItem {
    var id: UUID
    var title: String
    var contentBlocks: [ContentBlock] = []
    var createdDate: Date
    var modifiedDate: Date
    var isStarred: Bool
    var isArchived: Bool
    var imageName: String?
    var font: String
    var isPageFullscreen: Bool
    
    init(id: UUID = UUID(),
         title: String,
         contentBlocks: [ContentBlock] = [],
         createdDate: Date = Date(),
         modifiedDate: Date = Date(),
         isStarred: Bool = false,
         isArchived: Bool = false,
         imageName: String? = nil,
         font: String = "",
         isPageFullscreen: Bool = false
    ) {
        self.id = id
        self.title = title
        self.contentBlocks = contentBlocks
        self.createdDate = createdDate
        self.modifiedDate = modifiedDate
        self.isStarred = isStarred
        self.isArchived = isArchived
        self.imageName = imageName
        self.font = font
        self.isPageFullscreen = isPageFullscreen
    }
}

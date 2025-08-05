//
//  Workspace.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//

import SwiftUI

struct Workspace: PreviewableItem {
    var id: UUID
    var title: String
    var contentBlocks: [ContentBlock] = [] // Changed from content: String
    var createdDate: Date
    var modifiedDate: Date
    var isStarred: Bool
    var isArchived: Bool
    var imageName: String?
    
    init(id: UUID = UUID(),
         title: String,
         contentBlocks: [ContentBlock] = [], // Changed parameter
         createdDate: Date = Date(),
         modifiedDate: Date = Date(),
         isStarred: Bool = false,
         isArchived: Bool = false,
         imageName: String? = nil) {
        self.id = id
        self.title = title
        self.contentBlocks = contentBlocks // Changed assignment
        self.createdDate = createdDate
        self.modifiedDate = modifiedDate
        self.isStarred = isStarred
        self.isArchived = isArchived
        self.imageName = imageName
    }
}

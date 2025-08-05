//
//  PreviewableItem.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//
import SwiftUI

protocol PreviewableItem: Identifiable, Codable {
    var id: UUID { get }
    var title: String { get }
    var createdDate: Date { get }
    var modifiedDate: Date { get }
    var isStarred: Bool { get }
    var isArchived: Bool { get }
    var imageName: String? { get }
}

// Extend your specific protocols
protocol WorkspaceProt: PreviewableItem {
    var contentBlocks: [ContentBlock] { get set }
}

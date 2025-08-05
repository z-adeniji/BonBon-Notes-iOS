//
//  ContentBlock.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 23/06/2025.
//

import SwiftUI

// MARK: - Content Block Types
enum ContentBlockType: String, Codable, CaseIterable {
    case heading = "heading"
    case paragraph = "paragraph"
    case bulletedList = "bulletedList"
    case numberedList = "numberedList"
    case todoList = "todoList"
    case note = "note"
    case table = "table"
}

// MARK: - Table Data
struct TableData: Codable {
    var headers: [String]
    var rows: [[String]]
    var hasHeaders: Bool?
    
    init(headers: [String] = [], rows: [[String]] = [], hasHeaders: Bool = true) {
        self.headers = headers
        self.rows = rows
        self.hasHeaders = hasHeaders
    }
}

// MARK: - Content Block Properties
struct ContentBlockProperties: Codable {
    var title: String?
    var checked: Bool?
    var text: String?
    var imageUrl: String?
    var level: Int?
    var tableData: TableData?
    
    // Default initializer
    init() {}
    
    // Text-based initializers
    init(title: String) {
        self.title = title
    }
    
    init(text: String) {
        self.text = text
    }
    
    // Todo list initializer
    init(title: String, checked: Bool) {
        self.title = title
        self.checked = checked
    }
    
    // Heading initializer
    init(title: String, level: Int) {
        self.title = title
        self.level = level
    }
    
    // TABLE INITIALIZER - This was missing!
    init(tableData: TableData) {
        self.tableData = tableData
    }
    
    /*
    // Complete table initializer with default 1x2 table
    static func forTable() -> ContentBlockProperties {
        return ContentBlockProperties(
            tableData: TableData(
                headers: [],
                rows: [["", ""]], // 1 row, 2 columns with empty strings
                hasHeaders: false
            )
        )
    }
    */
}

// MARK: - Content Block
struct ContentBlock: Codable, Identifiable {
    var id: String
    var type: ContentBlockType
    var properties: ContentBlockProperties
    var content: [String]
    var parent: String?
    
    init(id: String = UUID().uuidString,
        type: ContentBlockType,
        properties: ContentBlockProperties,
        content: [String] = [],
        parent: String? = nil
    ) {
        self.id = id
        self.type = type
        self.properties = properties
        self.content = content
        self.parent = parent
    }
}

// MARK: - Extension for easier content manipulation
extension Workspace {
    // Add a new content block
    mutating func addContentBlock(_ block: ContentBlock) {
        contentBlocks.append(block)
        modifiedDate = Date()
    }
    
    // Remove a content block
    mutating func removeContentBlock(withId id: String) {
        contentBlocks.removeAll { $0.id == id }
        modifiedDate = Date()
    }
    
    // Update a content block
    mutating func updateContentBlock(_ updatedBlock: ContentBlock) {
        if let index = contentBlocks.firstIndex(where: { $0.id == updatedBlock.id }) {
            contentBlocks[index] = updatedBlock
            modifiedDate = Date()
        }
    }
    
    // Get content blocks of a specific type
    func contentBlocks(ofType type: ContentBlockType) -> [ContentBlock] {
        return contentBlocks.filter { $0.type == type }
    }
    
    // Get a plain text representation (for search/preview purposes)
    var plainTextContent: String {
        return contentBlocks.compactMap { block in
            switch block.type {
            case .heading:
                return block.properties.title
            case .paragraph:
                return block.properties.title
            case .bulletedList, .numberedList:
                return block.properties.title
            case .todoList:
                let checkbox = block.properties.checked == true ? "✓" : "☐"
                return "\(checkbox) \(block.properties.title ?? "")"
            case .note:
                return block.properties.text ?? block.properties.title
            case .table:
                return block.properties.title
            }
        }.joined(separator: " ")
    }
}

// MARK: - Usage Examples
extension Workspace {
    static func createSampleWorkspace() -> Workspace {
        let headingBlock = ContentBlock(
            type: .heading,
            properties: ContentBlockProperties(title: "My Heading", level: 3)
        )
        
        return Workspace(
            title: "Sample Workspace",
            contentBlocks: [headingBlock]
        )
    }
}

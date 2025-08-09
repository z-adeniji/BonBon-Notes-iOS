//
//  WorkspaceManager.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//

import SwiftUI

class WorkspaceManager: ObservableObject {
    @Published var workspaces: [Workspace] = []
    private let documentsDirectory: URL
    private let workspacesDirectory: URL
    
    init() {
        documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        workspacesDirectory = documentsDirectory.appendingPathComponent("Workspaces")
        
        createWorkspacesDirectoryIfNeeded()
        loadWorkspaces()
    }
    
    private func createWorkspacesDirectoryIfNeeded() {
        if !FileManager.default.fileExists(atPath: workspacesDirectory.path) {
            do {
                try FileManager.default.createDirectory(at: workspacesDirectory, withIntermediateDirectories: true)
            } catch {
                print("Failed to create Workspaces directory: \(error)")
            }
        } else {
            print("Workspaces directory already exists")
        }
    }
    
    func createWorkspace() {
        let newWorkspace = Workspace(
            title: "New Workspace",
            font: "sans"
        )
                
        // Add to array immediately for UI responsiveness
        workspaces.insert(newWorkspace, at: 0)
        
        // Save to disk
        saveWorkspace(newWorkspace)
    }
    
    func loadWorkspaces() {
        do {
            let fileURLs = try FileManager.default.contentsOfDirectory(
                at: workspacesDirectory,
                includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey]
            )
            
            var loadedWorkspaces: [Workspace] = []
            
            for fileURL in fileURLs where fileURL.pathExtension == "json" {
                do {
                    let data = try Data(contentsOf: fileURL)
                    let decoder = JSONDecoder()
                    decoder.dateDecodingStrategy = .iso8601
                    let workspace = try decoder.decode(Workspace.self, from: data)
                    loadedWorkspaces.append(workspace)
                } catch {
                    print("Failed to load workspace from \(fileURL.lastPathComponent): \(error)")
                }
            }
            
            // Sort by modification date (most recent first)
            self.workspaces = loadedWorkspaces.sorted { $0.modifiedDate > $1.modifiedDate }
            
        } catch {
            print("Error loading workspaces directory: \(error)")
        }
    }
    
    func saveWorkspace(_ workspace: Workspace) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        
        let fileURL = workspacesDirectory.appendingPathComponent("\(workspace.id.uuidString).json")
        
        do {
            let data = try encoder.encode(workspace)
            try data.write(to: fileURL)
            
            // Debug: Verify file was written
            if FileManager.default.fileExists(atPath: fileURL.path) {
                _ = try FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? Int ?? 0
            }
        } catch {
            print("Error saving workspace: \(error)")
        }
    }
    
    func deleteWorkspace(_ workspace: Workspace) {
        // Remove from array first for immediate UI update
        workspaces.removeAll { $0.id == workspace.id }
        
        // Then remove from disk
        let fileURL = workspacesDirectory.appendingPathComponent("\(workspace.id.uuidString).json")
        do {
            try FileManager.default.removeItem(at: fileURL)
        } catch {
            print("Error deleting workspace file: \(error)")
        }
    }
    
    func updateWorkspace(_ workspace: Workspace) {
        let updatedWorkspace = Workspace(
            id: workspace.id,
            title: workspace.title,
            contentBlocks: workspace.contentBlocks,
            createdDate: workspace.createdDate,
            modifiedDate: Date(),
            isStarred: workspace.isStarred,
            isArchived: workspace.isArchived,
            imageName: workspace.imageName,
            font: workspace.font,
            isPageFullscreen: workspace.isPageFullscreen
        )
        
        // Update in array first for immediate UI update
        if let index = workspaces.firstIndex(where: { $0.id == workspace.id }) {
            workspaces[index] = updatedWorkspace
        }
        
        // Then save to disk
        saveWorkspace(updatedWorkspace)
    }
    
    func toggleStar(for workspace: Workspace) {
        let updatedWorkspace = Workspace(
            id: workspace.id,
            title: workspace.title,
            contentBlocks: workspace.contentBlocks,
            createdDate: workspace.createdDate,
            modifiedDate: Date(),
            isStarred: workspace.isStarred,
            isArchived: workspace.isArchived,
            imageName: workspace.imageName,
            font: workspace.font
        )
        
        // Update in array first for immediate UI update
        if let index = workspaces.firstIndex(where: { $0.id == workspace.id }) {
            workspaces[index] = updatedWorkspace
        }
        
        // Then save to disk
        saveWorkspace(updatedWorkspace)
    }
    
    func toggleArchive(for workspace: Workspace) {
        let updatedWorkspace = Workspace(
            id: workspace.id,
            title: workspace.title,
            contentBlocks: workspace.contentBlocks,
            createdDate: workspace.createdDate,
            modifiedDate: Date(),
            isStarred: workspace.isStarred,
            isArchived: workspace.isArchived,
            imageName: workspace.imageName,
            font: workspace.font
        )
        
        // Update in array first for immediate UI update
        if let index = workspaces.firstIndex(where: { $0.id == workspace.id }) {
            workspaces[index] = updatedWorkspace
        }
        
        // Then save to disk
        saveWorkspace(updatedWorkspace)
    }
    
    // Debug helper function
    func printDirectoryContents() {
        do {
            try FileManager.default.contentsOfDirectory(atPath: workspacesDirectory.path)
        } catch {
            print("Could not read directory contents: \(error)")
        }
    }
}

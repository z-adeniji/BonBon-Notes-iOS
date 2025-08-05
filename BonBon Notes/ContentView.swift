//
//  ContentView.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 18/06/2025.
//

import SwiftUI
import UIKit
import MasonryStack
import PencilKit

enum WNFilter: String, CaseIterable {
    case recent = "Recent"
    case starred = "Starred"
    case archive = "Archive"
}

enum PageFilter: String, CaseIterable {
    case workspaces = "Workspaces"
    case notes = "Notes"
}

struct ContentView: View {
    @StateObject private var noteManager = NoteManager()
    @StateObject private var workspaceManager = WorkspaceManager()
    @State private var selectedWNFilter: WNFilter = .recent
    @State private var selectedPageFilter: PageFilter = .workspaces
    @State private var isLandscape: Bool = false
    @State private var newFileToggle: Bool = false
    @State private var editing: Bool = false
    @State private var selectedNoteID: UUID?
    @State private var selectedWorkspaceID: UUID?
    @State private var showingNoteEditor = false
    @State private var showingWorkspaceEditor = false
    @State private var showingSettings = false
    
    // Settings values
    @AppStorage("selectedTheme") private var selectedTheme = "Default"
    
    private var selectedNote: Note? {
        guard let noteID = selectedNoteID else { return nil }
        return noteManager.notes.first { $0.id == noteID }
    }
    
    private var selectedWorkspace: Workspace? {
        guard let workspaceID = selectedWorkspaceID else { return nil }
        return workspaceManager.workspaces.first { $0.id == workspaceID }
    }
    
    private var selectedNoteBinding: Binding<Note>? {
        guard let noteID = selectedNoteID else { return nil }
        
        // Ensure we have the latest data
        if let index = noteManager.notes.firstIndex(where: { $0.id == noteID }) {
            return $noteManager.notes[index]
        }
        
        // If not found, try reloading and check again
        noteManager.loadNotes()
        if let index = noteManager.notes.firstIndex(where: { $0.id == noteID }) {
            return $noteManager.notes[index]
        }
        
        return nil
    }
    
    private var selectedWorkspaceBinding: Binding<Workspace>? {
        guard let workspaceID = selectedWorkspaceID else { return nil }
        
        // Ensure we have the latest data
        if let index = workspaceManager.workspaces.firstIndex(where: { $0.id == workspaceID }) {
            return $workspaceManager.workspaces[index]
        }
        
        // If not found, try reloading and check again
        workspaceManager.loadWorkspaces()
        if let index = workspaceManager.workspaces.firstIndex(where: { $0.id == workspaceID }) {
            return $workspaceManager.workspaces[index]
        }
        
        return nil
    }
    
    var columnNum: Int {
        isLandscape ? 4 : 3
    }
    
    var filteredNotes: [Note] {
        switch selectedWNFilter {
        case .recent:
            return noteManager.notes.filter { !$0.isArchived }
        case .starred:
            return noteManager.notes.filter { $0.isStarred && !$0.isArchived }
        case .archive:
            return noteManager.notes.filter { $0.isArchived }
        }
    }
    
    var filteredWorkspaces: [Workspace] {
        switch selectedWNFilter {
        case .recent:
            return workspaceManager.workspaces.filter { !$0.isArchived }
        case .starred:
            return workspaceManager.workspaces.filter { $0.isStarred && !$0.isArchived }
        case .archive:
            return workspaceManager.workspaces.filter { $0.isArchived }
        }
    }
    
    var currentPage: String {
        switch selectedPageFilter {
        case .notes:
            return "notes"
        case .workspaces:
            return "workspaces"
        }
    }
    
    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                // Top Bar Section
                HStack(alignment: .center) {
                    // Left side - Title (fixed width)
                    HStack {
                        Text("My \(selectedPageFilter.rawValue)")
                            .font(.title)
                            .fontWeight(.bold)
                            .foregroundColor(.primary)
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 30)
                    
                    // Center - Custom Segmented Control
                    HStack(spacing: 0) {
                        ForEach(WNFilter.allCases, id: \.self) { filter in
                            Button(action: {
                                selectedWNFilter = filter
                            }) {
                                Text(filter.rawValue)
                                    .font(.system(size: 16, weight: .medium))
                                    .foregroundColor(selectedWNFilter == filter ? .white : .primary)
                                    .padding(.horizontal, 20)
                                    .padding(.vertical, 10)
                                    .background(
                                        RoundedRectangle(cornerRadius: 20)
                                            .fill(selectedWNFilter == filter ? colorFromAsset("accent2", theme: selectedTheme) : Color.clear)
                                    )
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(colorFromAsset("theme", theme: selectedTheme))
                    .cornerRadius(24)
                    
                    // Right side - Search and Profile buttons (fixed width)
                    HStack {
                        Spacer()

                        HStack(spacing: 12) {
                            Button(action: {
                                showingSettings = true
                            }) {
                                Image(systemName: "line.3.horizontal")
                                    .font(.system(size: 24))
                                    .foregroundColor(.primary)
                            }
                            .buttonStyle(PlainButtonStyle())
                        }
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.horizontal, 30)
                }
                .padding(.horizontal, 20)
                .padding(.top, 30)
                .padding(.bottom, 30)
                .background(Color(.white.opacity(0)))
                
                // Notes/Workspaces Grid
                ScrollView {
                    MasonryVStack(columns: columnNum, spacing: 20) {
                        if selectedPageFilter == .notes {
                            ForEach(filteredNotes) { note in
                                PreviewCard(
                                    item: note,
                                    onToggleStar: { noteManager.toggleStar(for: $0) },
                                    onToggleArchive: { noteManager.toggleArchive(for: $0) },
                                    onDelete: { noteManager.deleteNote($0) }
                                )
                                .onTapGesture {
                                    openNoteEditor(for: note)
                                }
                            }
                        } else if selectedPageFilter == .workspaces {
                            ForEach(filteredWorkspaces) { workspace in
                                PreviewCard(
                                    item: workspace,
                                    onToggleStar: { workspaceManager.toggleStar(for: $0) },
                                    onToggleArchive: { workspaceManager.toggleArchive(for: $0) },
                                    onDelete: { workspaceManager.deleteWorkspace($0) }
                                )
                                .onTapGesture {
                                    openWorkspaceEditor(for: workspace)
                                }
                            }
                        }
                    }
                    .padding()
                }
                .refreshable {
                    noteManager.loadNotes()
                    workspaceManager.loadWorkspaces()
                }
                .padding(.horizontal, 30)
                
                //Bottom Bar Section
                HStack(alignment: .center) {
                    Button(action: {
                        selectedPageFilter = .workspaces
                    }) {
                        HStack(spacing: 10) {
                            Text("Workspaces")
                                .font(.title2)
                                .foregroundColor(.primary)
                                .brightness(-0.2)
                            Image(systemName: "text.document")
                                .font(.title2)
                                .foregroundColor(.primary)
                                .brightness(-0.2)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    
                    Button(action: {
                        selectedPageFilter = .notes
                    }) {
                        HStack(spacing: 10) {
                            Text("Notes")
                                .font(.title2)
                                .foregroundColor(.primary)
                                .brightness(-0.2)
                            Image(systemName: "document")
                                .font(.title2)
                                .foregroundColor(.primary)
                                .brightness(-0.2)
                        }
                    }
                    .frame(maxWidth: .infinity)
                    
                    Button(action: {
                        withAnimation(.spring(response: 0.3, dampingFraction: 0.8)) {
                            newFileToggle.toggle()
                        }
                    }) {
                        HStack(spacing: 10) {
                            Text("New")
                                .font(.title2)
                                .foregroundColor(.primary)
                            Image(systemName: "plus")
                                .font(.title2)
                                .foregroundColor(.primary)
                        }
                    }
                    .frame(maxWidth: .infinity)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 30)
                .background(colorFromAsset("theme", theme: selectedTheme))
            }
            .onTapGesture {
                newFileToggle = false
            }
            .onAppear {
                updateOrientation()
            }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                updateOrientation()
            }
            .background(Color(.systemBackground))
            
            if newFileToggle {
                VStack {
                    Spacer()
                    HStack {
                        Spacer()
                        VStack(spacing: 16) {
                            Button(action: {
                                let newNote = noteManager.createAndReturnNote()
                                newFileToggle = false
                                openNoteEditor(for: newNote)
                            }) {
                                HStack {
                                    Image(systemName: "doc.text")
                                        .foregroundColor(.primary)
                                        .frame(width: 24)
                                    Text("New Note")
                                        .font(.system(size: 18, weight: .medium))
                                        .foregroundColor(.primary)
                                    Spacer()
                                }
                                .brightness(-0.2)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                            }

                            Divider()

                            Button(action: {
                                // Create new workspace
                                workspaceManager.createWorkspace();
                                newFileToggle = false
                            }) {
                                HStack {
                                    Image(systemName: "folder")
                                        .foregroundColor(.primary)
                                        .frame(width: 24)
                                    Text("New Workspace")
                                        .foregroundColor(.primary)
                                        .font(.system(size: 18, weight: .medium))
                                    Spacer()
                                }
                                .brightness(-0.2)
                                .padding(.horizontal, 20)
                                .padding(.vertical, 12)
                            }
                        }
                        .padding(.vertical, 16)
                        .background(Color(.systemBackground))
                        .cornerRadius(12)
                        .shadow(color: .primary.opacity(0.5) ,radius: 10)
                        .frame(width: 275)
                        .padding(.trailing, 20)
                        .padding(.bottom, 120)
                    }
                }
                .transition(.move(edge: .bottom).combined(with: .opacity))
                .zIndex(1)
            }
        }
        .fullScreenCover(isPresented: $showingNoteEditor, onDismiss: {
            noteManager.loadNotes()
        }) {
            if let noteBinding = selectedNoteBinding {
                NoteEditorView(note: noteBinding, selectedTheme: $selectedTheme)
                    .environmentObject(noteManager)
                    .interactiveDismissDisabled(true)
            } else {
                // Fallback view if note is not found
                Text("Note not found")
                    .onAppear {
                        showingNoteEditor = false
                        selectedNoteID = nil
                    }
            }
        }
        .fullScreenCover(isPresented: $showingWorkspaceEditor, onDismiss: {
            workspaceManager.loadWorkspaces()
        }) {
            if let workspaceBinding = selectedWorkspaceBinding {
                WorkspaceEditorView(workspace: workspaceBinding, selectedTheme: $selectedTheme)
                    .environmentObject(workspaceManager)
                    .environmentObject(noteManager)
                    .interactiveDismissDisabled(true)
            } else {
                Text("Workspace not found")
                    .onAppear {
                        showingWorkspaceEditor = false
                        selectedWorkspaceID = nil
                    }
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView(selectedTheme: $selectedTheme)
        }
    }
    
    func colorFromAsset(_ prefix: String, theme: String) -> Color {
        return Color("\(prefix)\(theme)")
    }
    
    private func updateOrientation() {
        isLandscape = UIDevice.current.orientation.isLandscape
    }
    
    private func openNoteEditor(for note: Note) {
        print("Opening note editor for: \(note.title) (ID: \(note.id))")
        
        if noteManager.notes.contains(where: { $0.id == note.id }) {
            selectedNoteID = note.id

            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                showingNoteEditor = true
            }
        } else {
            print("Error: Note not found in noteManager")
            // Reload notes and try again
            noteManager.loadNotes()
            if noteManager.notes.contains(where: { $0.id == note.id }) {
                selectedNoteID = note.id
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    showingNoteEditor = true
                }
            }
        }
    }
    
    private func openWorkspaceEditor(for workspace: Workspace) {
        print("Opening workspace editor for: \(workspace.title) (ID: \(workspace.id))")
        
        if workspaceManager.workspaces.contains(where: { $0.id == workspace.id }) {
            selectedWorkspaceID = workspace.id
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                showingWorkspaceEditor = true
            }
        } else {
            print("Error: Workspace not found in workspaceManager")
            workspaceManager.loadWorkspaces()
            if workspaceManager.workspaces.contains(where: { $0.id == workspace.id }) {
                selectedWorkspaceID = workspace.id
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                    showingWorkspaceEditor = true
                }
            }
        }
    }
}

#Preview {
    ContentView()
}

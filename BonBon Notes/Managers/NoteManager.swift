//
//  NoteManager.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//

import SwiftUI
import PencilKit

class NoteManager: ObservableObject {
    @Published var notes: [Note] = []
    private let documentsDirectory: URL
    private let notesDirectory: URL

    init() {
        documentsDirectory = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first!
        notesDirectory = documentsDirectory.appendingPathComponent("Notes")

        createNotesDirectoryIfNeeded()
        loadNotes()
    }

    private func createNotesDirectoryIfNeeded() {
        if !FileManager.default.fileExists(atPath: notesDirectory.path) {
            do {
                try FileManager.default.createDirectory(at: notesDirectory, withIntermediateDirectories: true)
            } catch {
                print("Failed to create Notes directory: \(error)")
            }
        } else {
            print("Notes directory already exists")
        }
    }
    
    func indexForNote(id: UUID) -> Int? {
        return notes.firstIndex(where: { $0.id == id })
    }

    func createNote(title: String = "New Note", subtitle: String = "", content: String = "") {
        let newNote = Note(
            title: title,
            content: content,
            theme: NoteTheme(
                backgroundColour: "FFFFFF",
                paperType: PaperType.blank
            )
        )
        
        // Add to array immediately for UI responsiveness
        notes.insert(newNote, at: 0)
        
        // Save to disk
        saveNote(newNote)
    }

    func loadNotes() {
        do {
            let fileURLs = try FileManager.default.contentsOfDirectory(at: notesDirectory, includingPropertiesForKeys: [.creationDateKey, .contentModificationDateKey])
            
            var loadedNotes: [Note] = []
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            for fileURL in fileURLs where fileURL.pathExtension == "json" {
                do {
                    let data = try Data(contentsOf: fileURL)
                    let note = try decoder.decode(Note.self, from: data)
                    loadedNotes.append(note)
                } catch {
                    print("Failed to load note from \(fileURL.lastPathComponent): \(error)")
                }
            }
            
            // Sort by modification date (most recent first)
            self.notes = loadedNotes.sorted { $0.modifiedDate > $1.modifiedDate }
        } catch {
            print("Error loading notes directory: \(error)")
        }
    }
    
    func saveDrawing(for note: Note, with drawing: PKDrawing) {
        let drawingData = drawing.dataRepresentation()
        var updatedNote = note
        updatedNote.drawingData = drawingData
        updatedNote.modifiedDate = Date()
        saveNote(updatedNote)

        if let index = notes.firstIndex(where: { $0.id == note.id }) {
            notes[index] = updatedNote
        }
    }

    func saveNote(_ note: Note) {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        
        let fileURL = notesDirectory.appendingPathComponent("\(note.id.uuidString).json")
        
        do {
            let data = try encoder.encode(note)
            try data.write(to: fileURL)
            
            // Debug: Verify file was written
            if FileManager.default.fileExists(atPath: fileURL.path) {
                _ = try FileManager.default.attributesOfItem(atPath: fileURL.path)[.size] as? Int ?? 0
            }
        } catch {
            print("Error saving note: \(error)")
        }
    }

    func deleteNote(_ note: Note) {
        let fileURL = notesDirectory.appendingPathComponent("\(note.id.uuidString).json")
        do {
            try FileManager.default.removeItem(at: fileURL)
        } catch {
            print("Error deleting note file: \(error)")
        }
        loadNotes()
    }

    func updateNote(_ note: Note) {
        // Update in array for UI
        if let index = notes.firstIndex(where: { $0.id == note.id }) {
            notes[index] = note
        }

        // Save to disk
        saveNote(note)
        
        print("Updated note: \(note.title) at \(note.modifiedDate)")
    }

    func toggleStar(for note: Note) {
        let updatedNote = Note(
            id: note.id,
            title: note.title,
            content: note.content,
            createdDate: note.createdDate,
            modifiedDate: Date(),
            isStarred: !note.isStarred,
            isArchived: note.isArchived,
            imageName: note.imageName,
            drawingData: note.drawingData,
            theme: note.theme
        )
        
        saveNote(updatedNote)
        loadNotes()
    }

    func toggleArchive(for note: Note) {
        let updatedNote = Note(
            id: note.id,
            title: note.title,
            content: note.content,
            createdDate: note.createdDate,
            modifiedDate: Date(),
            isStarred: note.isStarred,
            isArchived: !note.isArchived,
            imageName: note.imageName,
            drawingData: note.drawingData,
            theme: note.theme
        )
        
        saveNote(updatedNote)
        loadNotes()
    }

    // Create and return a new note
    func createAndReturnNote(title: String = "New Note", subtitle: String = "", content: String = "") -> Note {
        let newNote = Note(
            title: title,
            content: content,
            theme: NoteTheme(
                backgroundColour: "FFFFFF",
                paperType: .blank
            )
        )
        notes.insert(newNote, at: 0)
        saveNote(newNote)
        return newNote
    }
}

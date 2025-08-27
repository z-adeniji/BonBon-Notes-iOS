//
//  PageDrawingView.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 24/07/2025.
//

import SwiftUI
import PencilKit

struct PageDrawingView: UIViewRepresentable {
    @Binding var pages: [PKDrawing]
    @Binding var currentPageIndex: Int
    @Binding var canUndo: Bool
    @Binding var canRedo: Bool
    let noteManager: NoteManager
    @Binding var note: Note
    @Binding var selectedColor: UIColor
    let currentZoomScale: CGFloat
    @Binding var isEraserActive: Bool
    
    func makeUIView(context: Context) -> PKCanvasView {
        let canvasView = PKCanvasView()
        
        canvasView.contentSize = CGSize(width: 1000, height: 1000 * sqrt(2))
        
        if #available(iOS 16.0, *) {
            canvasView.disableMenuInteractions()
        }
        canvasView.drawingPolicy = .pencilOnly
        canvasView.backgroundColor = .clear
        canvasView.delegate = context.coordinator
        canvasView.isOpaque = false
        
        canvasView.panGestureRecognizer.isEnabled = false
        canvasView.pinchGestureRecognizer?.isEnabled = false
        canvasView.isScrollEnabled = false
        
        canvasView.minimumZoomScale = currentZoomScale
        canvasView.maximumZoomScale = currentZoomScale
        canvasView.gestureRecognizers?.removeAll()
        
        // Set initial drawing
        if pages.indices.contains(currentPageIndex) {
            canvasView.drawing = pages[currentPageIndex]
        }
        
        // Set initial pen color
        updateTool(canvasView: canvasView, color: selectedColor, isEraser: isEraserActive)
        
        // Set up Apple Pencil interaction
        if UIPencilInteraction.preferredTapAction == .switchEraser {
            let pencilInteraction = UIPencilInteraction()
            pencilInteraction.delegate = context.coordinator
            canvasView.addInteraction(pencilInteraction)
        }
        
        DispatchQueue.main.async {
            canvasView.becomeFirstResponder()
            context.coordinator.updateUndoRedoState(canvasView)
        }
        
        let twoFingerTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleTwoFingerTap))
        twoFingerTap.numberOfTouchesRequired = 2
        twoFingerTap.numberOfTapsRequired = 1
        
        let threeFingerTap = UITapGestureRecognizer(target: context.coordinator, action: #selector(Coordinator.handleThreeFingerTap))
        threeFingerTap.numberOfTouchesRequired = 3
        threeFingerTap.numberOfTapsRequired = 1
        
        canvasView.addGestureRecognizer(twoFingerTap)
        canvasView.addGestureRecognizer(threeFingerTap)

        context.coordinator.canvasView = canvasView
        
        return canvasView
    }
    
    func updateUIView(_ canvasView: PKCanvasView, context: Context) {
        canvasView.contentSize = CGSize(width: 1000, height: 1000 * sqrt(2))
        
        // Only update if we have a valid page and it's different
        if pages.indices.contains(currentPageIndex) {
            let newDrawing = pages[currentPageIndex]
            // Check if the drawing is actually different to prevent unnecessary updates
            if canvasView.drawing.dataRepresentation() != newDrawing.dataRepresentation() {
                DispatchQueue.main.async {
                    canvasView.drawing = newDrawing
                }
            }
        }
        
        // Update tool when selectedColor changes or eraser state changes
        updateTool(canvasView: canvasView, color: selectedColor, isEraser: isEraserActive)
        
        // Update undo/redo state asynchronously
        DispatchQueue.main.async {
            context.coordinator.updateUndoRedoState(canvasView)
        }
        
        // Rerender Page
        canvasView.minimumZoomScale = currentZoomScale
        canvasView.maximumZoomScale = currentZoomScale
        canvasView.zoomScale = currentZoomScale
    }
    
    private func updateTool(canvasView: PKCanvasView, color: UIColor, isEraser: Bool) {
        if isEraser {
            // Switch to eraser
            let eraserTool = PKEraserTool(.vector)
            canvasView.tool = eraserTool
        } else {
            // Switch to pen with selected color
            if let currentTool = canvasView.tool as? PKInkingTool {
                // Preserve the current pen type and width
                let newTool = PKInkingTool(currentTool.inkType, color: color, width: currentTool.width)
                canvasView.tool = newTool
            } else {
                // Default to pen if no tool is selected
                let defaultTool = PKInkingTool(.pen, color: color, width: 5.0)
                canvasView.tool = defaultTool
            }
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(
            pages: $pages,
            currentPageIndex: $currentPageIndex,
            canUndo: $canUndo,
            canRedo: $canRedo,
            noteManager: noteManager,
            note: $note,
            isEraserActive: $isEraserActive
        )
    }
    
    class Coordinator: NSObject, PKCanvasViewDelegate, UIPencilInteractionDelegate {
        @Binding var pages: [PKDrawing]
        @Binding var currentPageIndex: Int
        @Binding var canUndo: Bool
        @Binding var canRedo: Bool
        @Binding var isEraserActive: Bool
        let noteManager: NoteManager
        @Binding var note: Note
        
        weak var canvasView: PKCanvasView?
        
        // Add a debouncing mechanism to prevent too frequent saves
        private var saveTimer: Timer?
        
        init(
            pages: Binding<[PKDrawing]>,
            currentPageIndex: Binding<Int>,
            canUndo: Binding<Bool>,
            canRedo: Binding<Bool>,
            noteManager: NoteManager,
            note: Binding<Note>,
            isEraserActive: Binding<Bool>
        ) {
            self._pages = pages
            self._currentPageIndex = currentPageIndex
            self._canUndo = canUndo
            self._canRedo = canRedo
            self.noteManager = noteManager
            self._note = note
            self._isEraserActive = isEraserActive
        }
        
        // MARK: - PKCanvasViewDelegate
        
        func canvasViewDrawingDidChange(_ canvasView: PKCanvasView) {
            print("Canvas changed")
            
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                if self.pages.indices.contains(self.currentPageIndex) {
                    self.pages[self.currentPageIndex] = canvasView.drawing
                }
            }
            
            saveTimer?.invalidate()
            saveTimer = Timer.scheduledTimer(withTimeInterval: 0.5, repeats: false) { [weak self] _ in
                self?.savePages()
            }
            
            DispatchQueue.main.async { [weak self] in
                self?.updateUndoRedoState(canvasView)
            }
        }
        
        // MARK: - UIPencilInteractionDelegate
        
        func pencilInteractionDidTap(_ interaction: UIPencilInteraction) {
            // Toggle between pen and eraser
            DispatchQueue.main.async { [weak self] in
                guard let self = self else { return }
                self.isEraserActive.toggle()
                print("Apple Pencil double-tap detected. Eraser active: \(self.isEraserActive)")
                
                // Provide haptic feedback
                let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                impactFeedback.impactOccurred()
            }
        }
        
        func updateUndoRedoState(_ canvasView: PKCanvasView) {
            let newCanUndo = canvasView.undoManager?.canUndo ?? false
            let newCanRedo = canvasView.undoManager?.canRedo ?? false
            
            // Only update if the state actually changed
            if canUndo != newCanUndo {
                canUndo = newCanUndo
            }
            if canRedo != newCanRedo {
                canRedo = newCanRedo
            }
        }
        
        private func savePages() {
            DispatchQueue.global(qos: .background).async { [weak self] in
                guard let self = self else { return }
                
                do {
                    let pagesData = self.pages.map { $0.dataRepresentation() }
                    let encodedData = try JSONEncoder().encode(pagesData)
                    
                    // Update the note on main queue
                    DispatchQueue.main.async {
                        self.note.drawingData = encodedData
                        self.note.modifiedDate = Date()
                        self.noteManager.updateNote(self.note)
                        print("Drawing auto-saved for note: \(self.note.title)")
                    }
                } catch {
                    print("Failed to save pages: \(error)")
                }
            }
        }
        
        
        @objc func handleTwoFingerTap() {
            print("Two finger tap detected - undoing")
            DispatchQueue.main.async { [weak self] in
                guard let canvasView = self?.getCanvasView() else { return }
                canvasView.undoManager?.undo()
                self?.updateUndoRedoState(canvasView)
            }
        }

        @objc func handleThreeFingerTap() {
            print("Three finger tap detected - redoing")
            DispatchQueue.main.async { [weak self] in
                guard let canvasView = self?.getCanvasView() else { return }
                canvasView.undoManager?.redo()
                self?.updateUndoRedoState(canvasView)
            }
        }

        private func getCanvasView() -> PKCanvasView? {
            // You'll need to store a weak reference to the canvas view
            // Add this property to Coordinator: weak var canvasView: PKCanvasView?
            // And set it in makeUIView: context.coordinator.canvasView = canvasView
            return canvasView
        }
        
        
        deinit {
            saveTimer?.invalidate()
        }
    }
}

extension UIView {
    var subviewsRecursive: [UIView] {
        return subviews + subviews.flatMap { $0.subviewsRecursive }
    }
}

extension PKCanvasView {
    @available(iOS 16.0, *)
    func disableMenuInteractions() {
        let views = [self] + self.subviewsRecursive
        for view in views {
            for interaction in view.interactions where interaction is UIEditMenuInteraction {
                view.removeInteraction(interaction)
            }
        }
    }
}

extension UIView {
    open override var editingInteractionConfiguration: UIEditingInteractionConfiguration { .none }
}

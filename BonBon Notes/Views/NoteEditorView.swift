//
//  NoteEditorView.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 20/06/2025.
//
// pen causes page to move for some reason...

import SwiftUI
import PDFKit
@preconcurrency import PencilKit

enum ViewMode {
    case book
    case scroll
}

struct MultiFingerTapModifier: UIViewRepresentable {
    let numberOfFingers: Int
    let numberOfTaps: Int
    let action: () -> Void
    
    func makeUIView(context: Context) -> UIView {
        let view = UIView()
        view.backgroundColor = UIColor.clear
        view.isUserInteractionEnabled = true
        
        let tapGesture = UITapGestureRecognizer(
            target: context.coordinator,
            action: #selector(Coordinator.handleTap)
        )
        tapGesture.numberOfTapsRequired = numberOfTaps
        tapGesture.numberOfTouchesRequired = numberOfFingers
        
        // CRITICAL: Allow other gestures to work simultaneously
        tapGesture.cancelsTouchesInView = false
        tapGesture.delaysTouchesBegan = false
        tapGesture.delaysTouchesEnded = false
        
        view.addGestureRecognizer(tapGesture)
        
        return view
    }
    
    func updateUIView(_ uiView: UIView, context: Context) {}
    
    func makeCoordinator() -> Coordinator {
        Coordinator(action: action)
    }
    
    class Coordinator: NSObject {
        let action: () -> Void
        
        init(action: @escaping () -> Void) {
            self.action = action
        }
        
        @objc func handleTap() {
            action()
        }
    }
}

// Extension to make it easier to use
extension View {
    func onMultiFingerTap(fingers: Int = 2, taps: Int = 2, perform action: @escaping () -> Void) -> some View {
        self.overlay(
            MultiFingerTapModifier(numberOfFingers: fingers, numberOfTaps: taps, action: action)
                .allowsHitTesting(false) // Changed to false to let touches pass through
        )
    }
    
    // Convenience method for two-finger double tap (maintains backward compatibility)
    func onTwoFingerDoubleTap(perform action: @escaping () -> Void) -> some View {
        self.onMultiFingerTap(fingers: 2, taps: 2, perform: action)
    }
}

struct NoteEditorView: View {
    @Binding var note: Note
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var noteManager: NoteManager
    @State private var currentPageIndex = 0
    @State private var pages: [PKDrawing] = []
    @State private var canUndo = false
    @State private var canRedo = false
    @State private var viewMode: ViewMode = .book
    @State private var isLandscape: Bool = false
    @Binding var selectedTheme: String
    
    // Orientation Stuff
    @State private var previousOrientation = UIDevice.current.orientation
    @State private var currentOrientation = UIDevice.current.orientation
    @State private var multiplier: CGFloat = 1
    
    // Local state for title editing
    @State private var localTitle: String = ""
    @State private var backgroundColour: String = ""
    
    // Zoom
    @State private var currentZoomScale: CGFloat = 1.0
    @GestureState private var magnifyBy: CGFloat = 1.0
    @State private var anchor = UnitPoint(x: 0.5, y: 0.5) // Default to center
    @State private var scrollPosition = ScrollPosition()

    // Add these new state variables for better scroll tracking:
    @State private var isZooming = false
    @State private var zoomStartAnchor: UnitPoint = UnitPoint(x: 0.5, y: 0.5)
    @State private var zoomStartScale: CGFloat = 1.0
    @State private var currentScrollOffset: CGPoint = .zero
    
    // Page stuff
    @State private var pageWidth: CGFloat = 595
    @State private var pageHeight: CGFloat = 842
    @State private var basePageSpacing: CGFloat = 20
    @Environment(\.undoManager) private var undoManager
    
    // Pen stuff
    @State private var selectedColor: UIColor = .black
    @State private var showColorPicker = false
    @State private var isEraserActive = false
    
    // Paper stuff
    @State private var showPaperTexturePicker = false
    
    private let availablePaperTypes: [PaperType] = Array(PaperType.allCases)
    
    // Zoom Stuff
    var magnificationGesture: some Gesture {
        MagnifyGesture()
            .updating($magnifyBy) { value, gestureState, transaction in
                let proposedZoom = zoomStartScale * value.magnification
                let clampedZoom = min(max(proposedZoom, 0.5), 3)
                gestureState = clampedZoom / zoomStartScale
            }
            .onChanged { value in
                if !isZooming {
                    isZooming = true
                    zoomStartAnchor = value.startAnchor
                    zoomStartScale = currentZoomScale
                    anchor = value.startAnchor
                }
            }
            .onEnded { value in
                let previousScale = currentZoomScale
                let finalScale = zoomStartScale * value.magnification
                let clampedScale = min(max(finalScale, 0.5), 3)
                
                // Calculate scroll adjustment to keep anchor point stationary
                let previousWidth = pageWidth * previousScale
                let previousHeight = pageHeight * previousScale
                let newWidth = pageWidth * clampedScale
                let newHeight = pageHeight * clampedScale
                
                // How much the anchor point moves in absolute coordinates
                let anchorAbsoluteX = previousWidth * anchor.x
                let anchorAbsoluteY = previousHeight * anchor.y
                let newAnchorAbsoluteX = newWidth * anchor.x
                let newAnchorAbsoluteY = newHeight * anchor.y
                
                let deltaX = newAnchorAbsoluteX - anchorAbsoluteX
                let deltaY = newAnchorAbsoluteY - anchorAbsoluteY
                
                // Update zoom scale
                currentZoomScale = clampedScale
                
                let newScrollX = currentScrollOffset.x + deltaX
                let newScrollY = currentScrollOffset.y + deltaY
                
                scrollPosition.scrollTo(x: newScrollX, y: newScrollY)
                
                // Reset zoom state
                isZooming = false
                anchor = UnitPoint(x: 0.5, y: 0.5)
            }
    }
    
    private func handleZoomEnd(value: MagnifyGesture.Value, proxy: ScrollViewProxy) {
        defer {
            // Reset zoom state
            isZooming = false
            // Keep anchor for a moment to show red dot, then reset
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                anchor = UnitPoint(x: 0.5, y: 0.5)
            }
        }
        
        let previousScale = currentZoomScale
        let finalScale = zoomStartScale * value.magnification
        let clampedScale = min(max(finalScale, 0.5), 3)
        
        print("Zoom ended - Previous: \(previousScale), New: \(clampedScale)")
        
        // Calculate the change in content size
        let previousWidth = pageWidth * previousScale
        let previousHeight = pageHeight * previousScale
        let newWidth = pageWidth * clampedScale
        let newHeight = pageHeight * clampedScale
        
        // Calculate how much the anchor point moved in absolute coordinates
        let anchorDeltaX = (newWidth - previousWidth) * anchor.x
        let anchorDeltaY = (newHeight - previousHeight) * anchor.y
        
        // Update zoom scale
        currentZoomScale = clampedScale
        
        // Scroll to compensate for the anchor point movement
        // We need to scroll by the delta to keep the anchor point visually stationary
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.02) {
            // Since we can't get current scroll position easily, we'll use a different approach
            // Just update without trying to maintain exact position for now
            // The key is that we're not using the problematic proxy.scrollTo with anchor
            print("Zoom applied - Scale: \(clampedScale), Anchor delta: (\(anchorDeltaX), \(anchorDeltaY))")
        }
    }
    
    var swipePage: some Gesture {
        DragGesture(minimumDistance: 20, coordinateSpace: .local)
            .onEnded { gesture in
                let horizontalAmount = gesture.translation.width
                let verticalAmount = gesture.translation.height
                let velocity = gesture.velocity
                
                // Require minimum distance or velocity for swipe
                let minimumDistance: CGFloat = 50
                let minimumVelocity: CGFloat = 200
                
                let isHorizontalSwipe = abs(horizontalAmount) > abs(verticalAmount)
                let hasMinimumDistance = abs(horizontalAmount) > minimumDistance
                let hasMinimumVelocity = abs(velocity.width) > minimumVelocity
                
                if isHorizontalSwipe && (hasMinimumDistance || hasMinimumVelocity) {
                    withAnimation(.easeInOut(duration: 0.3)) {
                        if horizontalAmount > 0 {
                            goToPreviousPage()
                        } else {
                            goToNextPage()
                        }
                    }
                }
            }
    }
    
    // Predefined colors for the color picker
    private let availableColors: [UIColor] = [
        .black, .blue, .red, .green, .orange, .purple, .brown, .systemPink,
        .systemIndigo, .systemTeal, .systemYellow, .systemGray, .darkGray, .lightGray,
        UIColor(red: 0.5, green: 0.0, blue: 0.5, alpha: 1.0), // Dark purple
        UIColor(red: 0.0, green: 0.5, blue: 0.5, alpha: 1.0)  // Dark teal
    ]
    
    var body: some View {
        ZStack{
            VStack(spacing: 0) {
                topToolbar
                utilityBar
                
                // Page navigation bar (only show in book mode)
                if viewMode == .book {
                    pageNavigationBar
                }
                
                // Main drawing area - switch between book and scroll view
                GeometryReader { geometry in
                    if viewMode == .book {
                        bookView(geometry: geometry)
                    } else {
                        scrollView(geometry: geometry)
                    }
                }
            }
            .background(.noteUiBackground)
            .navigationBarHidden(true)
            .onAppear {
                localTitle = note.title
                pageWidth = UIScreen.main.bounds.width * 0.95
                pageHeight = pageWidth * sqrt(2)
                loadPages()
            }
            .onTapGesture {
                showPaperTexturePicker = false
                showColorPicker = false
            }
            .onChange(of: localTitle) { oldTitle, newTitle in
                note.title = newTitle
                print("New Title: \(newTitle)")
            }
            .onReceive(NotificationCenter.default.publisher(for: UIDevice.orientationDidChangeNotification)) { _ in
                let newOrientation = UIDevice.current.orientation

                print("Current: \(newOrientation), Previous: \(previousOrientation)")

                if (newOrientation.isLandscape && previousOrientation.isPortrait) {
                    print("portrait to landscape")
                    multiplier = pageHeight / pageWidth
                    print("multiplier: \(multiplier)")
                    currentZoomScale *= multiplier
                } else if (newOrientation.isPortrait && previousOrientation.isLandscape) {
                    print("landscape to portrait")
                    multiplier = pageWidth / pageHeight
                    print("multiplier: \(multiplier)")
                    currentZoomScale *= multiplier
                }

                currentOrientation = newOrientation
                previousOrientation = newOrientation

                print("previous zoomScale: \(currentZoomScale)")
                print("new zoomScale: \(currentZoomScale)")
            }
            
            if showPaperTexturePicker {
                paperTexturePickerGrid
                    .onAppear() {
                        showColorPicker = false
                    }
            }

            if showColorPicker {
                colorPickerGrid
                    .onAppear() {
                        showPaperTexturePicker = false
                    }
            }
        }
    }
    
    private var topToolbar: some View {
        HStack {
            HStack {
                Button(action: {
                    saveAndDismiss()
                }) {
                    HStack {
                        Image(systemName: "chevron.left")
                        Text("Back")
                    }
                    .foregroundStyle(colorFromAsset("buttonAccent2", theme: selectedTheme))
                }
                
                exportToPDFButton
                
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity)
            
            TextField("Note Title", text: $localTitle)
                .font(.title)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 200)
                .onSubmit {
                    print(localTitle)
                    saveNote()
                }
            
            HStack {
                Spacer(minLength: 0)
                
                // Add/delete pages
                Button(action: addNewPage) {
                    HStack {
                        Image("addPage")
                            .renderingMode(.template)
                    }
                    .foregroundStyle(colorFromAsset("buttonAccent2", theme: selectedTheme))
                }
                
                if viewMode == .book {
                    Button(action: deletePage) {
                        HStack {
                            Image("deletePage")
                                .renderingMode(.template)
                        }
                        .foregroundStyle(pages.count > 1 ? .red : colorFromAsset("buttonAccent2", theme: selectedTheme))
                    }
                    .disabled(pages.count <= 1)
                }
                
                Rectangle()
                    .frame(
                        width: 0.5,
                        height: 20
                    )
                
                // View mode toggle
                HStack(spacing: 12) {
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            viewMode = .book
                        }
                    }) {
                        Image(systemName: "book.closed")
                            .font(.title3)
                            .foregroundStyle(viewMode == .book ? .blue : colorFromAsset("buttonAccent2", theme: selectedTheme))
                    }
                    
                    Button(action: {
                        withAnimation(.easeInOut(duration: 0.3)) {
                            viewMode = .scroll
                        }
                    }) {
                        Image(systemName: "scroll")
                            .font(.title3)
                            .foregroundStyle(viewMode == .scroll ? .blue : colorFromAsset("buttonAccent2", theme: selectedTheme))
                    }
                }
                .padding(.trailing, 8)
                
                // Zoom level indicator
                Text("\(Int(currentZoomScale * magnifyBy * 100))%")
                    .font(.callout)
                    .foregroundStyle(colorFromAsset("buttonAccent2", theme: selectedTheme))
                    .frame(minWidth: 40)
                
                // Undo/Redo buttons
                HStack(spacing: 12) {
                    Button(action: undoAction) {
                        Image(systemName: "arrow.uturn.backward")
                            .font(.title2)
                            .foregroundStyle(canUndo ? .blue : colorFromAsset("buttonAccent2", theme: selectedTheme))
                    }
                    .disabled(!canUndo)
                    
                    Button(action: redoAction) {
                        Image(systemName: "arrow.uturn.forward")
                            .font(.title2)
                            .foregroundStyle(canRedo ? .blue : colorFromAsset("buttonAccent2", theme: selectedTheme))
                    }
                    .disabled(!canRedo)
                }
            }
            .frame(maxWidth: .infinity)
        }
        .zIndex(1)
        .padding()
        .background(colorFromAsset("accent", theme: selectedTheme))
        .shadow(color: .black.opacity(0.1), radius: 1, x: 0, y: 1)
    }
    
    private var utilityBar: some View {
        HStack(spacing: 20) {
            // Pen types section
            HStack(spacing: 15) {
                Button(action: {
                    // Set to pen mode
                    isEraserActive = false
                }) {
                    Image(systemName: "pencil")
                        .tint(isEraserActive ? .primary : Color(.blue))
                        .font(.title2)
                }
                
                Button(action: {
                    // Toggle eraser
                    isEraserActive = true
                    let impactFeedback = UIImpactFeedbackGenerator(style: .light)
                    impactFeedback.impactOccurred()
                }) {
                    Image(systemName: "eraser")
                        .foregroundStyle(isEraserActive ? .blue : .primary)
                        .font(.title2)
                }
                
                Button(action: {
                    // TODO: Implement highlighter selection
                    isEraserActive = false
                }) {
                    Image(systemName: "highlighter")
                        .foregroundStyle(.primary)
                        .font(.title2)
                }
            }
            
            Spacer()
            
            // Color selector section & paper changer
            HStack {
                Button(action: {
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showPaperTexturePicker.toggle()
                    }
                }) {
                    HStack(spacing: 8) {
                        Image("paper_\(note.theme.paperType.rawValue)")
                            .resizable()
                            .aspectRatio(contentMode: .fill)
                            .frame(width: 24, height: 24)
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(
                                RoundedRectangle(cornerRadius: 4)
                                    .stroke(Color(.systemGray3), lineWidth: 1)
                            )
                        
                        Text("Paper")
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                        
                        Image(systemName: showPaperTexturePicker ? "chevron.up" : "chevron.down")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.systemBackground))
                    .cornerRadius(8)
                }
                
                Button(action: {
                    // Only show color picker if not in eraser mode
                    if !isEraserActive {
                        withAnimation(.easeInOut(duration: 0.2)) {
                            showColorPicker.toggle()
                        }
                    }
                }) {
                    HStack(spacing: 8) {
                        // Current color indicator
                        Circle()
                            .fill(isEraserActive ? Color.gray : Color(selectedColor))
                            .frame(width: 24, height: 24)
                            .overlay(
                                Circle()
                                    .stroke(Color(.systemGray3), lineWidth: 1)
                            )
                        
                        Text("Color")
                            .font(.subheadline)
                            .foregroundStyle(isEraserActive ? .secondary : .primary)
                        
                        Image(systemName: showColorPicker ? "chevron.up" : "chevron.down")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(Color(.systemBackground))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color(.systemGray4), lineWidth: 1)
                    )
                    .opacity(isEraserActive ? 0.6 : 1.0)
                }
                .disabled(isEraserActive)
            }
        }
        .padding(.horizontal)
        .padding(.vertical, 12)
        .background(.noteUiBackground)
        .shadow(color: .black.opacity(0.1), radius: 1, x: 0, y: 2)
        .zIndex(1)
    }
    
    private var pageNavigationBar: some View {
        HStack {
            // Previous page
            Button(action: previousPage) {
                Image(systemName: "chevron.left")
                    .font(.title2)
                    .foregroundStyle(currentPageIndex > 0 ? .blue : .gray)
            }
            .disabled(currentPageIndex <= 0)
            
            Spacer()
            
            // Page indicator
            Text("Page \(currentPageIndex + 1) of \(pages.count)")
                .font(.subheadline)
                .foregroundStyle(.secondary)
            
            Spacer()
            
            // Next page
            Button(action: nextPage) {
                Image(systemName: "chevron.right")
                    .font(.title2)
                    .foregroundStyle(currentPageIndex < pages.count - 1 ? .blue : .gray)
            }
            .disabled(currentPageIndex >= pages.count - 1)
        }
        .padding(.horizontal)
        .padding(.vertical, 8)
        .background(Color(.clear))
    }
    
    func colorFromAsset(_ prefix: String, theme: String) -> Color {
        return Color("\(prefix)\(theme)")
    }
    
    func goToPreviousPage() {
        if currentPageIndex > 0 {
            currentPageIndex -= 1
        }
    }

    func goToNextPage() {
        if currentPageIndex < pages.count - 1 {
            currentPageIndex += 1
        }
    }
    
    private func updateScrollOffset(_ geometry: GeometryProxy) {
        let frame = geometry.frame(in: .named("scrollCoordinate"))
        currentScrollOffset = CGPoint(x: -frame.minX, y: -frame.minY)
    }
    
    // MARK: - Book View
    private func bookView(geometry: GeometryProxy) -> some View {
        return ScrollView(pageWidth * currentZoomScale > geometry.size.width ? [.horizontal, .vertical] : .vertical, showsIndicators: false) {
            LazyVStack(spacing: basePageSpacing) {
                ZStack {
                    // Background and texture layer
                    ZStack {
                        RoundedRectangle(cornerRadius: 8 * currentZoomScale)
                            .fill(.pageColour)
                            .frame(width: pageWidth * currentZoomScale, height: pageHeight * currentZoomScale)
                        
                        // Debug: Red square at anchor position (only show during/after zoom)
                        if isZooming || anchor != UnitPoint(x: 0.5, y: 0.5) {
                            Rectangle()
                                .fill(.red)
                                .frame(width: 10, height: 10)
                                .position(
                                    x: pageWidth * anchor.x,
                                    y: pageHeight * anchor.y
                                )
                        }
                        
                        PageTexture(
                            paperType: note.theme.paperType,
                            pageWidth: pageWidth,
                            pageHeight: pageHeight,
                            zoomScale: currentZoomScale,
                            anchor: anchor
                        )
                    }
                    .frame(width: pageWidth * currentZoomScale, height: pageHeight * currentZoomScale)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    
                    // Drawing layer
                    if pages.indices.contains(currentPageIndex) {
                        PageDrawingView(
                            pages: $pages,
                            currentPageIndex: $currentPageIndex,
                            canUndo: $canUndo,
                            canRedo: $canRedo,
                            noteManager: noteManager,
                            note: $note,
                            selectedColor: $selectedColor,
                            currentZoomScale: currentZoomScale,
                            isEraserActive: $isEraserActive
                        )
                        .onAppear {
                            disableSystemUndoGestures()
                        }
                        .frame(width: pageWidth * currentZoomScale, height: pageHeight * currentZoomScale)
                        .clipped()
                    }
                }
                .scaleEffect(magnifyBy, anchor: anchor)
                .gesture(magnificationGesture)
                .gesture(swipePage)
                .onMultiFingerTap(fingers: 2, taps: 1) {
                    print("undoing")
                    undoManager?.undo()
                }
                .onMultiFingerTap(fingers: 3, taps: 1) {
                    print("redoing")
                    undoManager?.redo()
                }
            }
            .padding(20)
            .background(
                GeometryReader { scrollGeometry in
                    Color.clear
                        .onAppear {
                            updateScrollOffset(scrollGeometry)
                        }
                        .onChange(of: scrollGeometry.frame(in: .named("scrollCoordinate"))) { _, _ in
                            updateScrollOffset(scrollGeometry)
                        }
                }
            )
        }
        .coordinateSpace(name: "scrollCoordinate")
        .scrollPosition($scrollPosition)
        .clipped()
    }
    
    // MARK: - Scroll View
    private func scrollView(geometry: GeometryProxy) -> some View {
        return ScrollView(pageWidth * currentZoomScale > geometry.size.width ? [.horizontal, .vertical] : .vertical, showsIndicators: false) {
            LazyVStack(spacing: basePageSpacing) {
                ForEach(pages.indices, id: \.self) { pageIndex in
                    ZStack {
                        // Background and texture layer
                        ZStack {
                            RoundedRectangle(cornerRadius: 8 * currentZoomScale)
                                .fill(.pageColour)
                                .frame(width: pageWidth * currentZoomScale, height: pageHeight * currentZoomScale)
                            
                            // Debug: Red square at anchor position (only show during/after zoom)
                            if isZooming || anchor != UnitPoint(x: 0.5, y: 0.5) {
                                Rectangle()
                                    .fill(.red)
                                    .frame(width: 10, height: 10)
                                    .position(
                                        x: pageWidth * anchor.x,
                                        y: pageHeight * anchor.y
                                    )
                            }
                            
                            PageTexture(
                                paperType: note.theme.paperType,
                                pageWidth: pageWidth,
                                pageHeight: pageHeight,
                                zoomScale: currentZoomScale,
                                anchor: anchor
                            )
                        }
                        .frame(width: pageWidth * currentZoomScale, height: pageHeight * currentZoomScale)
                        .clipShape(RoundedRectangle(cornerRadius: 8))
                        
                        // Drawing layer
                        if pages.indices.contains(currentPageIndex) {
                            PageDrawingView(
                                pages: $pages,
                                currentPageIndex: .constant(pageIndex),
                                canUndo: $canUndo,
                                canRedo: $canRedo,
                                noteManager: noteManager,
                                note: $note,
                                selectedColor: $selectedColor,
                                currentZoomScale: currentZoomScale,
                                isEraserActive: $isEraserActive
                            )
                            .frame(width: pageWidth * currentZoomScale, height: pageHeight * currentZoomScale)
                            .clipped()
                        }
                    }
                }
                .scaleEffect(magnifyBy, anchor: anchor)
                .gesture(magnificationGesture)
                .gesture(swipePage)
            }
            .padding(20)
            .background(
                GeometryReader { scrollGeometry in
                    Color.clear
                        .onAppear {
                            updateScrollOffset(scrollGeometry)
                        }
                        .onChange(of: scrollGeometry.frame(in: .named("scrollCoordinate"))) { _, _ in
                            updateScrollOffset(scrollGeometry)
                        }
                }
            )
        }
        .coordinateSpace(name: "scrollCoordinate")
        .scrollPosition($scrollPosition)
        .clipped()
    }
    
    private var colorPickerGrid: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 8), spacing: 20) {
            ForEach(Array(availableColors.enumerated()), id: \.offset) { index, color in
                Button(action: {
                    selectedColor = color
                    withAnimation(.easeInOut(duration: 0.2)) {
                        showColorPicker = false
                    }
                }) {
                    Circle()
                        .fill(Color(color))
                        .frame(width: 28, height: 28)
                        .overlay(
                            Circle()
                                .stroke(
                                    selectedColor == color ? .blue : .clear,
                                    lineWidth: selectedColor == color ? 5 : 3
                                )
                        )
                        .scaleEffect(selectedColor == color ? 1.1 : 1.0)
                        .animation(.easeInOut(duration: 0.15), value: selectedColor == color)
                }
                .buttonStyle(PlainButtonStyle())
            }
        }
        .frame(width: (UIScreen.main.bounds.width) * 0.5, height: 300)
        .padding(12)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .padding(.horizontal)
        .offset(y: -8)
    }
    
    private var paperTexturePickerGrid: some View {
        let columns = [
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8),
            GridItem(.flexible(), spacing: 8)
        ]
        
        return VStack {
            LazyVGrid(columns: columns, spacing: 12) {
                ForEach(availablePaperTypes, id: \.self) { paperType in
                    paperTextureButton(for: paperType)
                }
            }
        }
        .padding(16)
        .background(Color(.systemBackground))
        .cornerRadius(12)
        .shadow(color: .black.opacity(0.1), radius: 8, x: 0, y: 4)
        .frame(maxWidth: 300) // Limit the width
        .transition(.asymmetric(
            insertion: .opacity.combined(with: .move(edge: .top)),
            removal: .opacity.combined(with: .move(edge: .top))
        ))
    }
    
    private func paperTextureButton(for paperType: PaperType) -> some View {
        Button(action: {
            note.theme.paperType = paperType
            saveNote() // Save the change immediately
            withAnimation(.easeInOut(duration: 0.2)) {
                showPaperTexturePicker = false
            }
        }) {
            VStack(spacing: 6) {
                // Paper texture preview image
                Image("paper_\(paperType.rawValue)")
                    .resizable()
                    .aspectRatio(contentMode: .fill)
                    .frame(width: 50, height: 50)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(
                                note.theme.paperType == paperType ? Color.blue : Color(.systemGray4),
                                lineWidth: note.theme.paperType == paperType ? 2 : 1
                            )
                    )
                    .scaleEffect(note.theme.paperType == paperType ? 1.05 : 1.0)
                    .animation(.easeInOut(duration: 0.15), value: note.theme.paperType == paperType)
                
                // Paper type name
                Text(paperType.displayName)
                    .font(.caption)
                    .foregroundStyle(.primary)
                    .multilineTextAlignment(.center)
            }
        }
        .buttonStyle(PlainButtonStyle())
    }
    
    // MARK: - Actions
    
    private func loadPages() {
        if let drawingData = note.drawingData {
            do {
                if let pagesData = try? JSONDecoder().decode([Data].self, from: drawingData) {
                    pages = pagesData.compactMap { pageData in
                        try? PKDrawing(data: pageData)
                    }
                } else {
                    let drawing = try PKDrawing(data: drawingData)
                    pages = [drawing]
                }
            } catch {
                print("Failed to load drawing: \(error)")
                pages = [PKDrawing()]
            }
        } else {
            pages = [PKDrawing()]
        }
        
        if pages.isEmpty {
            pages = [PKDrawing()]
        }
    }
    
    private func saveNote() {
        note.modifiedDate = Date()
        note.title = localTitle
        print("Note title is being changed to \(localTitle)")
        print("Note saved before being updated: \(note.title)")
        noteManager.updateNote(note)
        print("Note saved: \(note.title)")
    }
    
    private func savePages() {
        print("Save pages triggered")
        do {
            let pagesData = pages.map { $0.dataRepresentation() }
            let encodedData = try JSONEncoder().encode(pagesData)
            note.drawingData = encodedData
            saveNote()
        } catch {
            print("Failed to save pages: \(error)")
        }
    }
    
    private func addNewPage() {
        pages.append(PKDrawing())
        if viewMode == .book {
            currentPageIndex = pages.count - 1
        }
        savePages()
    }
    
    private func deletePage() {
        guard pages.count > 1 && viewMode == .book else { return }
        pages.remove(at: currentPageIndex)
        if currentPageIndex >= pages.count {
            currentPageIndex = pages.count - 1
        }
        savePages()
    }
    
    private func previousPage() {
        guard currentPageIndex > 0 else { return }
        currentPageIndex -= 1
    }
    
    private func nextPage() {
        guard currentPageIndex < pages.count - 1 else { return }
        currentPageIndex += 1
    }
    
    private func undoAction() {
        print("undoing")
        undoManager?.undo()
    }
    
    private func redoAction() {
        print("redoing")
        undoManager?.redo()
    }
    
    private func saveAndDismiss() {
        saveNote()
        dismiss()
    }
    
    //default apple gesture stuff
    private func disableSystemUndoGestures() {
        // Get windows from all connected scenes
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene else {
            return
        }
        
        let windows = windowScene.windows
        
        // Look for UITextEffectsWindow (usually index 1, but let's be safe)
        for window in windows {
            if NSStringFromClass(type(of: window)) == "UITextEffectsWindow" {
                if window.subviews.count > 0 {
                    let containerView = window.subviews[0]
                    if containerView.subviews.count > 1 {
                        let gestureContainer = containerView.subviews[1]
                        
                        // Disable the specific gesture recognizers
                        gestureContainer.gestureRecognizers?.forEach { recognizer in
                            if NSStringFromClass(type(of: recognizer)).contains("UndoGestureRecognizer") ||
                               recognizer.numberOfTouches >= 3 {
                                recognizer.isEnabled = false
                                print("Disabled system undo gesture: \(recognizer)")
                            }
                        }
                    }
                }
            }
        }
    }
}

// MARK: - PDF Export Extension
extension NoteEditorView {
    
    // Add this button to your topToolbar HStack (after the zoom indicator)
    private var exportToPDFButton: some View {
        Button(action: {
            Task {
                await exportToPDF()
            }
        }) {
            Image(systemName: "square.and.arrow.up")
                .font(.title2)
                .foregroundStyle(colorFromAsset("buttonAccent2", theme: selectedTheme))
        }
    }
    
    @MainActor
    private func exportToPDF() async {
        do {
            // Capture note data on main actor before going to background
            let noteTitle = note.title
            let paperType = note.theme.paperType
            let pagesCopy = pages // This should be safe as it's a local @State
            
            let pdfData = await createPDFData(
                title: noteTitle,
                paperType: paperType,
                pages: pagesCopy
            )
            
            // Create temporary file
            let tempURL = FileManager.default.temporaryDirectory
                .appendingPathComponent("\(noteTitle).pdf")
            
            try pdfData.write(to: tempURL)
            print("PDF created at: \(tempURL)")
            
            // Present share sheet
            await presentShareSheet(with: tempURL)
            
        } catch {
            print("PDF Export Error: \(error)")
        }
    }
    
    @MainActor
    private func presentShareSheet(with url: URL) async {
        guard let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = windowScene.windows.first else {
            print("Could not find window")
            return
        }
        
        let activityVC = UIActivityViewController(
            activityItems: [url],
            applicationActivities: nil
        )
        
        // Configure for iPad
        if UIDevice.current.userInterfaceIdiom == .pad {
            activityVC.modalPresentationStyle = .popover
            if let popover = activityVC.popoverPresentationController {
                popover.sourceView = window
                popover.sourceRect = CGRect(x: window.bounds.midX, y: window.bounds.midY, width: 0, height: 0)
                popover.permittedArrowDirections = []
            }
        }
        
        // Find the topmost view controller
        var topController = window.rootViewController
        while let presentedController = topController?.presentedViewController {
            topController = presentedController
        }
        
        topController?.present(activityVC, animated: true) {
            print("Share sheet presented")
        }
    }
    
    private func createPDFData(title: String, paperType: PaperType, pages: [PKDrawing]) async -> Data {
        return await withCheckedContinuation { continuation in
            DispatchQueue.global(qos: .userInitiated).async {
                let pdfData = self.generatePDFData(title: title, paperType: paperType, pages: pages)
                continuation.resume(returning: pdfData)
            }
        }
    }
    
    private func generatePDFData(title: String, paperType: PaperType, pages: [PKDrawing]) -> Data {
        let pdfMetaData = [
            kCGPDFContextCreator: "BonBon Notes",
            kCGPDFContextTitle: title,
            kCGPDFContextSubject: "Exported Note",
            kCGPDFContextAuthor: "BonBon Notes User"
        ]
        
        let format = UIGraphicsPDFRendererFormat()
        format.documentInfo = pdfMetaData as [String: Any]
        
        // Use A4 size (Relative to current page size)
        let pageRect = CGRect(x: 0, y: 0, width: pageWidth, height: pageHeight)
        let renderer = UIGraphicsPDFRenderer(bounds: pageRect, format: format)
        
        return renderer.pdfData { context in
            for (pageIndex, drawing) in pages.enumerated() {
                context.beginPage()
                let cgContext = context.cgContext
                
                // White background
                cgContext.setFillColor(UIColor.white.cgColor)
                cgContext.fill(pageRect)
                
                // Draw page texture as vectors
                drawPageTexture(in: cgContext, rect: pageRect, paperType: paperType)
                
                // Draw the drawing with proper scaling
                drawPencilKitDrawing(drawing, in: cgContext, pageRect: pageRect)
                
                print("Rendered page \(pageIndex + 1) of \(pages.count)")
            }
        }
    }
    
    private func drawPageTexture(in context: CGContext, rect: CGRect, paperType: PaperType) {
        context.saveGState()
        
        // Light gray for texture lines
        context.setStrokeColor(red: 0.8, green: 0.8, blue: 0.8, alpha: 1.0)
        context.setLineWidth(0.5)
        
        // Content area with margins
        let margin: CGFloat = 50
        let contentRect = CGRect(
            x: margin,
            y: margin,
            width: rect.width - (margin * 2),
            height: rect.height - (margin * 2)
        )
        
        switch paperType {
        case .blank:
            break
            
        case .smallLined:
            drawLines(in: context, rect: contentRect, spacing: 20)
        case .mediumLined:
            drawLines(in: context, rect: contentRect, spacing: 30)
        case .largeLined:
            drawLines(in: context, rect: contentRect, spacing: 40)
            
        case .smallSquared:
            drawGrid(in: context, rect: contentRect, spacing: 15)
        case .mediumSquared:
            drawGrid(in: context, rect: contentRect, spacing: 25)
        case .largeSquared:
            drawGrid(in: context, rect: contentRect, spacing: 35)
        }
        
        context.strokePath()
        context.restoreGState()
    }
    
    private func drawLines(in context: CGContext, rect: CGRect, spacing: CGFloat) {
        var y = rect.minY
        while y <= rect.maxY {
            context.move(to: CGPoint(x: rect.minX, y: y))
            context.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += spacing
        }
    }
    
    private func drawGrid(in context: CGContext, rect: CGRect, spacing: CGFloat) {
        // Horizontal lines
        var y = rect.minY
        while y <= rect.maxY {
            context.move(to: CGPoint(x: rect.minX, y: y))
            context.addLine(to: CGPoint(x: rect.maxX, y: y))
            y += spacing
        }
        
        // Vertical lines
        var x = rect.minX
        while x <= rect.maxX {
            context.move(to: CGPoint(x: x, y: rect.minY))
            context.addLine(to: CGPoint(x: x, y: rect.maxY))
            x += spacing
        }
    }
    
    private func drawPencilKitDrawing(_ drawing: PKDrawing, in context: CGContext, pageRect: CGRect) {
        context.saveGState()
        
        print("Drawing strokes count: \(drawing.strokes.count)")
        
        // Convert from your app's page coordinates to PDF coordinates
        let margin: CGFloat = 50
        
        // Transform context to match your page coordinate system
        context.translateBy(x: margin, y: margin)
        
        // Draw each stroke as vector paths
        for stroke in drawing.strokes {
            drawStrokeAsVector(stroke, in: context, pageRect: pageRect)
        }
        
        context.restoreGState()
    }
    
    private func drawStrokeAsVector(_ stroke: PKStroke, in context: CGContext, pageRect: CGRect) {
        context.saveGState()
        
        // Set stroke properties
        let ink = stroke.ink
        context.setStrokeColor(ink.color.cgColor)
        
        // Handle different ink types
        switch ink.inkType {
        case .pen:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        case .pencil:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        case .marker:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        case .crayon:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        case .fountainPen:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        case .monoline:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        case .watercolor:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        @unknown default:
            context.setLineCap(.round)
            context.setLineJoin(.round)
        }
        
        // Create path from stroke points
        let strokePath = stroke.path
        
        // Convert stroke path to CGPath
        if strokePath.count > 0 {
            let path = createSmoothPath(from: strokePath)
            context.addPath(path)
            context.strokePath()
        }
        
        context.restoreGState()
    }
    
    private func createSmoothPath(from strokePath: PKStrokePath) -> CGPath {
        let path = CGMutablePath()
        
        guard strokePath.count > 0 else { return path }
        
        // Sample points along the stroke path
        let sampleCount = min(strokePath.count, 100) // Limit samples for performance
        let step = Float(strokePath.count - 1) / Float(max(sampleCount - 1, 1))
        
        var points: [PKStrokePoint] = []
        
        for i in 0..<sampleCount {
            let index = Float(i) * step
            let point = strokePath.interpolatedPoint(at: CGFloat(index))
            points.append(point)
        }
        
        guard points.count > 0 else { return path }
        
        // Start path with first point
        let firstPoint = points[0]
        path.move(to: firstPoint.location)
        
        if points.count == 1 {
            // Single point - draw a small circle
            let location = firstPoint.location
            let radius = firstPoint.size.width / 2
            path.addEllipse(in: CGRect(
                x: location.x - radius,
                y: location.y - radius,
                width: radius * 2,
                height: radius * 2
            ))
        } else if points.count == 2 {
            // Two points - straight line
            path.addLine(to: points[1].location)
        } else {
            // Multiple points - create smooth curves using quadratic bezier
            for i in 1..<points.count {
                let currentPoint = points[i]
                
                if i == points.count - 1 {
                    // Last point - straight line to ensure we end exactly at the point
                    path.addLine(to: currentPoint.location)
                } else {
                    // Use current point as control point for quad curve to next point
                    let nextPoint = points[i + 1]
                    let controlPoint = currentPoint.location
                    let endPoint = CGPoint(
                        x: (currentPoint.location.x + nextPoint.location.x) / 2,
                        y: (currentPoint.location.y + nextPoint.location.y) / 2
                    )
                    path.addQuadCurve(to: endPoint, control: controlPoint)
                }
            }
        }
        
        return path
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var mockNote = Note(
            title: "Sample Note",
            content: "Some sample content for testing",
            createdDate: Date(),
            modifiedDate: Date(),
            isStarred: false,
            isArchived: false,
            theme: NoteTheme(
                backgroundColour: "#FFFFFF",
                paperType: .smallSquared
            )
        )
        @State private var selectedTheme = "Default"
        
        var body: some View {
            NoteEditorView(note: $mockNote, selectedTheme: $selectedTheme)
                .environmentObject(NoteManager())
        }
    }
    
    return PreviewWrapper()
}

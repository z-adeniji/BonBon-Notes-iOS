//
//  WorkspaceEditorView.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 22/06/2025.
//

import SwiftUI
import WebKit
import Network

// MARK: - Local HTTP Server

class LocalHTTPServer {
    private var listener: NWListener?
    private let port: UInt16
    private let buildPath: String
    
    init?(buildPath: String, port: UInt16 = 0) {
        guard FileManager.default.fileExists(atPath: buildPath) else {
            print("❌ Build path doesn't exist: \(buildPath)")
            return nil
        }
        self.buildPath = buildPath
        self.port = port
    }
    
    func start() -> URL? {
        do {
            let parameters = NWParameters.tcp
            parameters.allowLocalEndpointReuse = true
            
            let portToUse: NWEndpoint.Port = port == 0 ? .any : NWEndpoint.Port(integerLiteral: port)
            listener = try NWListener(using: parameters, on: portToUse)
            
            listener?.newConnectionHandler = { [weak self] connection in
                self?.handleConnection(connection)
            }
            
            var serverURL: URL?
            let group = DispatchGroup()
            group.enter()
            
            listener?.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    if let actualPort = self.listener?.port {
                        let portNumber = actualPort.rawValue
                        serverURL = URL(string: "http://localhost:\(portNumber)")
                        print("✅ HTTP server ready on port \(portNumber)")
                    }
                    group.leave()
                case .failed(let error):
                    print("❌ Listener failed: \(error)")
                    group.leave()
                default:
                    break
                }
            }
            
            listener?.start(queue: .global(qos: .userInitiated))
            
            // Wait for the server to be ready (with timeout)
            let result = group.wait(timeout: .now() + 5.0)
            
            if result == .timedOut {
                print("❌ HTTP server startup timed out")
                listener?.cancel()
                listener = nil
                return nil
            }
            
            return serverURL
            
        } catch {
            print("❌ Failed to start HTTP server: \(error)")
            return nil
        }
    }
    
    func stop() {
        print("🛑 Stopping HTTP server")
        listener?.cancel()
        listener = nil
    }
    
    private func handleConnection(_ connection: NWConnection) {
        connection.start(queue: .global(qos: .userInitiated))
        
        connection.receive(minimumIncompleteLength: 1, maximumLength: 16384) { [weak self] data, _, isComplete, error in
            defer {
                if isComplete {
                    connection.cancel()
                }
            }
            
            guard let data = data,
                  let request = String(data: data, encoding: .utf8),
                  let self = self else {
                return
            }
            
            self.handleHTTPRequest(request, connection: connection)
        }
    }
    
    private func handleHTTPRequest(_ request: String, connection: NWConnection) {
        let lines = request.components(separatedBy: "\r\n")
        guard let requestLine = lines.first else {
            sendResponse("HTTP/1.1 400 Bad Request\r\n\r\n", connection: connection)
            return
        }
        
        let components = requestLine.components(separatedBy: " ")
        guard components.count >= 2 else {
            sendResponse("HTTP/1.1 400 Bad Request\r\n\r\n", connection: connection)
            return
        }
        
        let path = components[1] == "/" ? "/index.html" : components[1]
        let filePath = buildPath + path
        
        if FileManager.default.fileExists(atPath: filePath) {
            do {
                let fileData = try Data(contentsOf: URL(fileURLWithPath: filePath))
                let mimeType = getMimeType(for: path)
                let headers = [
                    "HTTP/1.1 200 OK",
                    "Content-Type: \(mimeType)",
                    "Content-Length: \(fileData.count)",
                    "Cache-Control: no-cache",
                    "Access-Control-Allow-Origin: *",
                    "", // Empty line before body
                    ""
                ].joined(separator: "\r\n")
                
                let headerData = headers.data(using: .utf8)!
                let responseData = headerData + fileData
                
                connection.send(content: responseData, completion: .contentProcessed { _ in
                    connection.cancel()
                })
                
            } catch {
                print("❌ Error reading file \(filePath): \(error)")
                sendResponse("HTTP/1.1 500 Internal Server Error\r\n\r\n", connection: connection)
            }
        } else {
            print("❌ File not found: \(filePath)")
            sendResponse("HTTP/1.1 404 Not Found\r\n\r\n", connection: connection)
        }
    }
    
    private func sendResponse(_ response: String, connection: NWConnection) {
        connection.send(content: response.data(using: .utf8), completion: .contentProcessed { _ in
            connection.cancel()
        })
    }
    
    private func getMimeType(for path: String) -> String {
        let ext = (path as NSString).pathExtension.lowercased()
        switch ext {
        case "html": return "text/html; charset=utf-8"
        case "css": return "text/css"
        case "js": return "application/javascript"
        case "json": return "application/json"
        case "png": return "image/png"
        case "jpg", "jpeg": return "image/jpeg"
        case "svg": return "image/svg+xml"
        case "ico": return "image/x-icon"
        case "woff": return "font/woff"
        case "woff2": return "font/woff2"
        default: return "application/octet-stream"
        }
    }
}

// MARK: - Main View
struct WorkspaceEditorView: View {
    @Binding var workspace: Workspace
    @Binding var selectedTheme: String
    @Environment(\.dismiss) var dismiss
    @EnvironmentObject var workspaceManager: WorkspaceManager
    @EnvironmentObject var noteManager: NoteManager
    @State private var webView: WKWebView?
    @State private var isLoaded = false
    @State private var httpServer: LocalHTTPServer?
    @State private var selectedNoteID: UUID?
    @State private var showingNoteEditorFromWorkspace = false
    @State private var isMenuOpen: Bool = false
    
    @State private var selectedFont: String = "sans"
    
    // Ui stuff
    @State private var isFullWidth: Bool = false
    
    private var selectedNoteBinding: Binding<Note>? {
        guard let noteID = selectedNoteID,
              let index = noteManager.notes.firstIndex(where: { $0.id == noteID }) else {
            return nil
        }
        return $noteManager.notes[index]
    }
    
    func colorFromAsset(_ prefix: String, theme: String) -> Color {
        if theme == "Default" {
            return Color.gray
        } else {
            return Color("\(prefix)\(theme)")
        }
    }
    
    var body: some View {
        VStack(spacing: 0) {
            topToolbar
            
            WebViewContainer(
                workspace: $workspace,
                webView: $webView,
                isLoaded: $isLoaded,
                httpServer: $httpServer,
                selectedNoteID: $selectedNoteID,
                showingNoteEditorFromWorkspace: $showingNoteEditorFromWorkspace,
                workspaceManager: workspaceManager,
                noteManager: noteManager,
            )
            .inspector(isPresented: $isMenuOpen, content: {
                ZStack {
                    VStack {
                        HStack {
                            Spacer()
                            Text("Settings")
                                .font(.title)
                                .padding(20)
                        }
                        
                        // fonts
                        HStack{
                            ForEach(fonts.allCases, id: \.rawValue) { item in
                                Button(action: {
                                    webView?.evaluateJavaScript("typeof window.loadFont") { result, error in
                                        if result != nil {
                                            let response = [
                                                "action": "fontLoaded",
                                                "font": item.rawValue
                                            ] as [String: Any]
                                            
                                            do {
                                                let jsonData = try JSONSerialization.data(withJSONObject: response)
                                                if let jsonString = String(data: jsonData, encoding: .utf8) {
                                                    let script = "window.loadFont && window.loadFont(\(jsonString));"
                                                    
                                                    self.webView?.evaluateJavaScript(script) { result, error in
                                                        if let error = error {
                                                            print("❌ Error sending font to JavaScript: \(error)")
                                                        } else {
                                                            print("✅ Font sent to JavaScript successfully")
                                                        }
                                                    }
                                                }
                                            } catch {
                                                print("❌ Error serializing font to JSON: \(error)")
                                            }
                                        }
                                    }
                                }) {
                                    VStack {
                                        Text("Ag")
                                            .font(.system(size: 50))
                                            .padding(.bottom, 10)
                                        Text("\(item.rawValue)")
                                    }
                                    .tint(.primary)
                                    .padding(15)
                                    .background(Color(.systemBackground))
                                }
                                .clipShape(.rect(cornerRadius: 15))
                            }
                            .padding(.bottom, 10)

                        }
                        
                        Toggle(isOn: $isFullWidth) {
                            Text("Full Width")
                                .foregroundStyle(.primary)
                                .padding(10)
                        }
                        .tint(colorFromAsset("accent", theme: selectedTheme))
                        .padding(.horizontal, 20)
                        .background(Color(.systemBackground))
                        .clipShape(.rect(cornerRadius: 15))
                        .onChange(of: isFullWidth) { oldValue, newValue in
                            sendPageWidthToJavaScript(value: newValue)
                        }
                        
                        Button(action: {
                            // Export as PDF action
                        }) {
                            HStack {
                                Image(systemName: "doc.fill")
                                Text("Export as PDF")
                                Spacer() // This pushes content to the left
                            }
                            .padding()
                            .frame(maxWidth: .infinity)
                            .foregroundColor(.primary)
                            .background(Color(.systemBackground))
                            .clipShape(.rect(cornerRadius: 15))
                        }
                        .padding(.vertical, 10)
                        
                        Spacer()
                    }

                    .padding(.horizontal, 10)
                }
                .background(colorFromAsset("theme", theme: selectedTheme))
            })

        }
        .keyboardType(.alphabet)
        .overlay(
            FloatingIsland()
        )
        .onAppear {
            isFullWidth = workspace.isPageFullscreen
        }
        .onDisappear {
            cleanupServer()
        }
        .onReceive(NotificationCenter.default.publisher(for: NSNotification.Name("DismissWorkspaceEditor"))) { _ in
            print("📱 Received dismiss notification from WebView")
            // Small delay to ensure save completes
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                cleanupServer()
                dismiss()
            }
        }
        .fullScreenCover(isPresented: $showingNoteEditorFromWorkspace, onDismiss: {
            reloadWebView()
        }) {
            if let noteBinding = selectedNoteBinding {
                NoteEditorView(note: noteBinding, selectedTheme: $selectedTheme)
                    .environmentObject(noteManager)
                    .interactiveDismissDisabled(true)
            } else {
                Text("Note not found")
                    .onAppear {
                        showingNoteEditorFromWorkspace = false
                        selectedNoteID = nil
                    }
            }
        }
    }
    
    private var topToolbar: some View {
        HStack {
            Button(action: {
                saveAndDismiss()
            }) {
                HStack {
                    Image(systemName: "chevron.left")
                    Text("Home")
                }
                .buttonStyle(PlainButtonStyle())
                .tint(.primary)
                .font(.system(size: 20))
                .padding([.leading], 20)
            }
            
            Spacer()
            
            Button(action: {
                
            }) {
                Image(systemName: workspace.isStarred ? "star.fill" : "star")
                    .foregroundColor(workspace.isStarred ? .yellow : .gray)
                    .font(.system(size: 16))
            }
            .buttonStyle(PlainButtonStyle())
            
            Button(action: {
                isMenuOpen.toggle()
            }) {
                Image(systemName: "line.3.horizontal")
            }
            .foregroundStyle(.primary)
            .buttonStyle(PlainButtonStyle())
            .padding([.leading, .trailing], 20)
        }
        .padding()
        .background(colorFromAsset("accent", theme: selectedTheme))
        .shadow(color: .black.opacity(0.1), radius: 1, x: 0, y: 1)
    }
    
    private func reloadWebView() {
        guard let webView = webView else { return }
        
        webView.reload()
    }
    
    private func saveWorkspace() {
        // Trigger save via JavaScript
        webView?.evaluateJavaScript("window.saveWorkspace && window.saveWorkspace();") { result, error in
            if let error = error {
                print("Error saving workspace: \(error)")
            }
        }
    }
    
    private func saveAndDismiss() {
        saveWorkspace()
        // Small delay to ensure save completes
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
            cleanupServer()
            dismiss()
        }
    }
    
    private func cleanupServer() {
        print("🧹 Cleaning up HTTP server...")
        
        // Stop the HTTP server
        httpServer?.stop()
        httpServer = nil
        
        // Clear the webView reference
        webView = nil
        
        print("✅ HTTP server cleanup completed")
    }
    
    private func sendPageWidthToJavaScript(value: Bool) {
        print("value: \(value)")
        webView?.evaluateJavaScript("typeof window.changePageWidth") { result, error in
            if result != nil {
                let response = [
                    "action": "changePageWidth",
                    "fullscreen": value
                ] as [String: Any]
                
                do {
                    let jsonData = try JSONSerialization.data(withJSONObject: response)
                    if let jsonString = String(data: jsonData, encoding: .utf8) {
                        let script = "window.changePageWidth && window.changePageWidth(\(jsonString));"
                        
                        self.webView?.evaluateJavaScript(script) { result, error in
                            if let error = error {
                                print("❌ Error sending pageWidthStatus to JavaScript: \(error)")
                            } else {
                                print("✅ pageWidthStatus sent to JavaScript successfully")
                            }
                        }
                    }
                } catch {
                    print("❌ Error serializing pageWidthStatus to JSON: \(error)")
                }
            }
        }
    }
}

// MARK: - WebView Container
struct WebViewContainer: UIViewRepresentable {
    @Binding var workspace: Workspace
    @Binding var webView: WKWebView?
    @Binding var isLoaded: Bool
    @Binding var httpServer: LocalHTTPServer?
    @Binding var selectedNoteID: UUID?
    @Binding var showingNoteEditorFromWorkspace: Bool
    let workspaceManager: WorkspaceManager
    let noteManager: NoteManager
    
    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.defaultWebpagePreferences.allowsContentJavaScript = true
        config.limitsNavigationsToAppBoundDomains = false
        
        // Add message handlers for communication between Swift and JavaScript
        let contentController = WKUserContentController()
        contentController.add(context.coordinator, name: "workspaceHandler")
        config.userContentController = contentController
        
        let webView = WKWebView(frame: .zero, configuration: config)
        webView.navigationDelegate = context.coordinator
        webView.backgroundColor = UIColor.systemBackground
        webView.scrollView.isScrollEnabled = true
        webView.scrollView.bounces = false
        
        // Enable debugging (iOS 16.4+)
        if #available(iOS 16.4, *) {
            webView.isInspectable = true
        }
        
        if #available(iOS 16.0, *) {
            webView.interactionState = nil
        }
        
        // Start HTTP server and load content
        startServerAndLoad(webView: webView)
        
        DispatchQueue.main.async {
            self.webView = webView
        }
        
        return webView
    }
    
    func updateUIView(_ uiView: WKWebView, context: Context) {
        // Update workspace data in WebView when needed
        if isLoaded {
            let workspaceJSON = encodeWorkspaceToJSON()
            uiView.evaluateJavaScript("window.updateWorkspace && window.updateWorkspace(\(workspaceJSON));")
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self, noteManager: noteManager)
    }
    
    func openNoteEditor(for noteID: String) {
        guard let uuid = UUID(uuidString: noteID) else {
            print("Invalid note ID: \(noteID)")
            return
        }
        
        // Make sure notes are loaded
        noteManager.loadNotes()
        
        if noteManager.notes.contains(where: { $0.id == uuid }) {
            DispatchQueue.main.async {
                self.selectedNoteID = uuid
                self.showingNoteEditorFromWorkspace = true
            }
        } else {
            print("Note not found: \(noteID)")
        }
    }
    
    private func startServerAndLoad(webView: WKWebView) {
        // Try to find the build folder
        guard let buildPath = Bundle.main.path(forResource: "build", ofType: nil) else {
            print("❌ Build folder not found in bundle")
            loadFallbackHTML(in: webView)
            return
        }
        
        // Create and start HTTP server
        guard let server = LocalHTTPServer(buildPath: buildPath) else {
            print("❌ Failed to create HTTP server")
            loadFallbackHTML(in: webView)
            return
        }
        
        guard let serverURL = server.start() else {
            print("❌ Failed to start HTTP server")
            loadFallbackHTML(in: webView)
            return
        }
        
        // Store server reference
        DispatchQueue.main.async {
            self.httpServer = server
        }
        
        // Load the SvelteKit app
        print("🚀 Loading SvelteKit app from: \(serverURL)")
        webView.load(URLRequest(url: serverURL))
    }
    
    private func loadFallbackHTML(in webView: WKWebView) {
        print("🔄 Loading fallback HTML editor")
        let fallbackHTML = """
        Error Loading Workspace
        """
        
        webView.loadHTMLString(fallbackHTML, baseURL: Bundle.main.bundleURL)
    }
    
    private func encodeWorkspaceToJSON() -> String {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        
        do {
            let data = try encoder.encode(workspace)
            return String(data: data, encoding: .utf8) ?? "{}"
        } catch {
            print("Error encoding workspace: \(error)")
            return "{}"
        }
    }
    
    class Coordinator: NSObject, WKNavigationDelegate, WKScriptMessageHandler {
        var parent: WebViewContainer
        var noteManager: NoteManager
        
        init(_ parent: WebViewContainer, noteManager: NoteManager) {
            self.parent = parent
            self.noteManager = noteManager
        }
        
        // Navigation delegate methods with detailed logging
        func webView(_ webView: WKWebView, didStartProvisionalNavigation navigation: WKNavigation!) {
            print("📱 WebView started loading")
        }
        
        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            print("✅ WebView finished loading")
            
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
                self.parent.isLoaded = true
            }
        }
        
        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            print("❌ WebView failed provisional navigation: \(error)")
        }
        
        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            print("❌ WebView navigation failed: \(error)")
        }
        
        // Helper function to send workspace data to WebView with retry logic
        private func sendWorkspaceDataToWebView(_ webView: WKWebView, attempt: Int = 1) {
            let maxAttempts = 3
            
            // First check if the functions are available
            webView.evaluateJavaScript("typeof window.updateWorkspace") { result, error in
                if let result = result as? String, result == "function" {
                    // Functions are available, send the data
                    let workspaceJSON = self.parent.encodeWorkspaceToJSON()
                    let script = "window.updateWorkspace(\(workspaceJSON));"
                    
                    print("🔄 Sending workspace data (attempt \(attempt)): \(String(workspaceJSON.prefix(100)))...")
                    
                    webView.evaluateJavaScript(script) { result, error in
                        if let error = error {
                            print("❌ Error sending workspace data (attempt \(attempt)): \(error)")
                            
                            if attempt < maxAttempts {
                                DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                                    self.sendWorkspaceDataToWebView(webView, attempt: attempt + 1)
                                }
                            }
                        } else {
                            print("✅ Workspace data sent successfully on attempt \(attempt)")
                        }
                    }
                } else {
                    print("⚠️ updateWorkspace function not ready (attempt \(attempt))")
                    
                    if attempt < maxAttempts {
                        DispatchQueue.main.asyncAfter(deadline: .now() + 1.0) {
                            self.sendWorkspaceDataToWebView(webView, attempt: attempt + 1)
                        }
                    } else {
                        print("❌ Failed to find updateWorkspace function after \(maxAttempts) attempts")
                    }
                }
            }
        }
        
        func userContentController(_ userContentController: WKUserContentController, didReceive message: WKScriptMessage) {
            guard message.name == "workspaceHandler",
                  let messageBody = message.body as? [String: Any],
                  let action = messageBody["action"] as? String else {
                return
            }
            
            switch action {
                case "svelteReady":
                    print("✅ Svelte is ready, sending workspace data")
                    if let webView = message.webView {
                        self.sendWorkspaceDataToWebView(webView)
                    }
                case "save":
                    if let workspaceData = messageBody["workspace"] as? [String: Any] {
                        print("saving stuff: \(workspaceData)")
                        updateWorkspaceFromJavaScript(workspaceData)
                    }
                case "loadNotes":
                    handleLoadNotes()
                case "openNote":
                    if let noteID = messageBody["noteID"] as? String {
                        print("Opening Note: \(noteID)")
                        DispatchQueue.main.async {
                            self.parent.openNoteEditor(for: noteID)
                        }
                    }
                default:
                    break
            }
        }
        
        private func handleLoadNotes() {
            DispatchQueue.main.async {
                self.noteManager.loadNotes()
                print("✅ Notes loaded from Swift: \(self.noteManager.notes.count) notes")
                
                // Send notes back to JavaScript
                self.sendNotesToJavaScript()
            }
        }

        private func sendNotesToJavaScript() {
            // Convert notes to JSON-serializable format
            let notesData = noteManager.notes.map { note in
                return [
                    "id": note.id.uuidString,
                    "title": note.title,
                    "content": note.content,
                    "createdDate": ISO8601DateFormatter().string(from: note.createdDate),
                    "modifiedDate": ISO8601DateFormatter().string(from: note.modifiedDate),
                    "isStarred": note.isStarred,
                    "isArchived": note.isArchived,
                    "imageName": note.imageName ?? ""
                ] as [String: Any]
            }
            
            let response = [
                "action": "notesLoaded",
                "notes": notesData
            ] as [String: Any]
            
            do {
                let jsonData = try JSONSerialization.data(withJSONObject: response)
                if let jsonString = String(data: jsonData, encoding: .utf8) {
                    let script = "window.handleNotesResponse && window.handleNotesResponse(\(jsonString));"
                    
                    if let webView = self.parent.webView {
                        webView.evaluateJavaScript(script) { result, error in
                            if let error = error {
                                print("❌ Error sending notes to JavaScript: \(error)")
                            } else {
                                print("✅ Notes sent to JavaScript successfully")
                            }
                        }
                    }
                }
            } catch {
                print("❌ Error serializing notes to JSON: \(error)")
            }
        }
        
        private func updateWorkspaceFromJavaScript(_ data: [String: Any]) {
            DispatchQueue.main.async {
                // Update workspace title
                if let title = data["title"] as? String {
                    self.parent.workspace.title = title
                }
                
                // Update font
                if let font = data["font"] as? String {
                    self.parent.workspace.font = font
                }
                
                if let isPageFullscreen = data["isPageFullscreen"] as? Bool {
                    self.parent.workspace.isPageFullscreen = isPageFullscreen
                    print("javascript value: \(isPageFullscreen)")
                    print("workspace value: \(self.parent.workspace.isPageFullscreen)")
                }
                
                // Handle content blocks update
                if let contentBlocksData = data["contentBlocks"] as? [[String: Any]] {
                    self.updateContentBlocks(from: contentBlocksData)
                }

                // Update modified date
                if let modifiedDateString = data["modifiedDate"] as? String {
                    let formatter = ISO8601DateFormatter()
                    if let modifiedDate = formatter.date(from: modifiedDateString) {
                        self.parent.workspace.modifiedDate = modifiedDate
                    }
                } else {
                    // Set current date if no modified date provided
                    self.parent.workspace.modifiedDate = Date()
                }
                
                // Save to WorkspaceManager
                self.parent.workspaceManager.updateWorkspace(self.parent.workspace)
                print("✅ Workspace updated: \(self.parent.workspace)")
            }
        }

        private func updateContentBlocks(from contentBlocksData: [[String: Any]]) {
            var updatedBlocks: [ContentBlock] = []
            
            for blockData in contentBlocksData {
                guard let id = blockData["id"] as? String,
                      let typeString = blockData["type"] as? String,
                      let type = ContentBlockType(rawValue: typeString) else {
                    print("⚠️ Invalid content block data (missing required fields): \(blockData)")
                    continue
                }
                
                print("✅ Processing block - ID: \(id), Type: \(typeString)")
                
                // Create properties with more flexible parsing
                var properties = ContentBlockProperties()
                
                if let propertiesData = blockData["properties"] as? [String: Any] {
                    print("📝 Properties data: \(propertiesData)")
                    
                    // Handle different property types more flexibly
                    properties.title = propertiesData["title"] as? String ?? ""
                    properties.text = propertiesData["text"] as? String ?? ""
                    
                    // Handle NSNumber values that might come from JavaScript
                    if let checkedValue = propertiesData["checked"] {
                        if let boolValue = checkedValue as? Bool {
                            properties.checked = boolValue
                        } else if let numberValue = checkedValue as? NSNumber {
                            properties.checked = numberValue.boolValue
                        }
                    }
                    
                    if let levelValue = propertiesData["level"] {
                        if let intValue = levelValue as? Int {
                            properties.level = intValue
                        } else if let numberValue = levelValue as? NSNumber {
                            properties.level = numberValue.intValue
                        }
                    }
                    
                    properties.imageUrl = propertiesData["imageUrl"] as? String
                    
                    // FIXED: Handle tableData parsing
                    if let tableDataDict = propertiesData["tableData"] as? [String: Any] {
                        print("📊 Parsing table data: \(tableDataDict)")
                        
                        let headers = tableDataDict["headers"] as? [String] ?? []
                        let hasHeaders = tableDataDict["hasHeaders"] as? Bool ?? false
                        
                        // Parse rows - handle nested arrays
                        var rows: [[String]] = []
                        if let rowsArray = tableDataDict["rows"] as? [[Any]] {
                            rows = rowsArray.map { row in
                                return row.compactMap { $0 as? String }
                            }
                        } else if let rowsArray = tableDataDict["rows"] as? [Any] {
                            // Handle case where rows might be a flat array
                            rows = rowsArray.compactMap { $0 as? [String] }
                        }
                        
                        properties.tableData = TableData(
                            headers: headers,
                            rows: rows,
                            hasHeaders: hasHeaders
                        )
                        
                        print("✅ Created table data with \(rows.count) rows and \(headers.count) headers")
                    }
                    
                    switch type {
                        case .heading:
                            if properties.level == nil || properties.level == 0 {
                                properties.level = 1
                            }
                        case .paragraph:
                            if properties.title?.isEmpty == true && !(properties.text?.isEmpty ?? true) {
                                properties.title = properties.text
                            }
                        case .bulletedList:
                            if properties.title?.isEmpty == true && !(properties.text?.isEmpty ?? true) {
                                properties.title = properties.text
                            }
                        case .numberedList:
                            if properties.title?.isEmpty == true && !(properties.text?.isEmpty ?? true) {
                                properties.title = properties.text
                            }
                        case .todoList:
                            if properties.title?.isEmpty == true && !(properties.text?.isEmpty ?? true) {
                                properties.title = properties.text
                            }
                        case .note:
                            break
                        case .table:
                            // FIXED: Ensure table has valid data
                            if properties.tableData == nil {
                                print("⚠️ Table block missing tableData, creating default")
                                properties.tableData = TableData(
                                    headers: [],
                                    rows: [["", ""]],
                                    hasHeaders: false
                                )
                            }
                    }
                } else {
                    // FIXED: Handle case where no properties data exists
                    if type == .table {
                        print("⚠️ Table block with no properties, creating default tableData")
                        properties.tableData = TableData(
                            headers: [],
                            rows: [["", ""]],
                            hasHeaders: false
                        )
                    }
                }
                
                // Handle content array (nested blocks)
                let contentArray = blockData["content"] as? [String] ?? []
                let parent = blockData["parent"] as? String
                
                let contentBlock = ContentBlock(
                    id: id,
                    type: type,
                    properties: properties,
                    content: contentArray,
                    parent: parent
                )
                
                updatedBlocks.append(contentBlock)
                print("✅ Created content block: \(contentBlock)")
            }
            
            print("📦 Total blocks created: \(updatedBlocks.count)")
            self.parent.workspace.contentBlocks = updatedBlocks
            print("actual blocks: \(self.parent.workspace.contentBlocks)")
        }

        private func updateLegacyContent(_ content: String) {
            if self.parent.workspace.contentBlocks.isEmpty {
                let newBlock = ContentBlock(
                    type: .paragraph,
                    properties: ContentBlockProperties(title: content)
                )
                self.parent.workspace.contentBlocks.append(newBlock)
            } else {
                var firstBlock = self.parent.workspace.contentBlocks[0]
                
                switch firstBlock.type {
                case .heading:
                    firstBlock.properties.title = content
                case .paragraph:
                    firstBlock.properties.title = content
                case .bulletedList:
                    firstBlock.properties.title = content
                case .numberedList:
                    firstBlock.properties.title = content
                case .todoList:
                    firstBlock.properties.title = content
                case .note:
                    firstBlock.properties.title = content  // FIXED: Don't blank it out
                case .table:
                    // FIXED: Don't destroy tableData for tables!
                    // For legacy content, we don't want to overwrite table data
                    // Maybe add the content as a title or ignore it
                    print("⚠️ Attempting to set legacy content on table block - ignoring to preserve tableData")
                    // Optionally, you could set a title without destroying tableData:
                    // firstBlock.properties.title = content
                    return  // Don't modify the table block
                }
                
                self.parent.workspace.contentBlocks[0] = firstBlock
            }
        }
    }
}

#Preview {
    struct PreviewWrapper: View {
        @State private var mockWorkspace = Workspace(
            title: "Sample Workspace",
            contentBlocks: []
        )
        @State private var selectedTheme = "Rose"
        
        var body: some View {
            WorkspaceEditorView(workspace: $mockWorkspace, selectedTheme: $selectedTheme)
                .environmentObject(WorkspaceManager())
                .environmentObject(NoteManager())
        }
    }
    
    return PreviewWrapper()
}

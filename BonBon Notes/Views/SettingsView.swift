//
//  SettingsView.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 28/07/2025.
//

import SwiftUI

struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var isNotificationsEnabled = true
    @State private var autoSaveEnabled = true
    @State private var darkModeEnabled = false
    @Binding var selectedTheme: String
    @State private var selectedExportFormat = "PDF"
    @State private var biometricEnabled = false
    
    let themes = ["Default", "Red", "Orange", "Yellow", "Lime", "Green", "Emerald", "Teal", "Cyan", "Sky", "Blue", "Indigo", "Violet", "Purple", "Fuchsia", "Pink", "Rose"]
    let exportFormats = ["PDF", "Text", "Markdown"]
    
    var body: some View {
        NavigationView {
            ZStack {
                ScrollView {
                    VStack(spacing: 32) {
                        
                        // Settings Sections
                        VStack(spacing: 24) {
                            // Subscription
                            
                            
                            // Appearance Settings
                            SettingsSection(title: "Appearance") {
                                
                                SettingsRow(
                                    icon: "paintbrush.fill",
                                    title: "Theme",
                                    iconColor: .pink
                                ) {
                                    Picker("Theme", selection: $selectedTheme) {
                                        ForEach(themes, id: \.self) { theme in
                                            HStack {
                                                Text(theme)
                                            }
                                            .tag(theme)
                                        }
                                    }
                                    .pickerStyle(MenuPickerStyle())
                                }
                            }
                        }
                        .padding(.bottom, 40)
                    }
                    .padding(.horizontal, 20)
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.large)
            .toolbar {
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .font(.system(size: 16, weight: .medium))
                }
            }
        }
    }
}

// MARK: - Supporting Views

struct SettingsSection<Content: View>: View {
    let title: String
    let content: Content
    
    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }
    
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title)
                .font(.headline)
                .fontWeight(.semibold)
                .foregroundStyle(.primary)
                .padding(.horizontal, 20)
            
            VStack(spacing: 0) {
                content
            }
            .background(.regularMaterial)
            .cornerRadius(12)
        }
    }
}

struct SettingsRow<Content: View>: View {
    let icon: String
    let title: String
    let iconColor: Color
    let content: Content
    
    init(icon: String, title: String, iconColor: Color, @ViewBuilder content: () -> Content) {
        self.icon = icon
        self.title = title
        self.iconColor = iconColor
        self.content = content()
    }
    
    var body: some View {
        HStack(spacing: 16) {
            // Icon
            Image(systemName: icon)
                .font(.system(size: 16, weight: .medium))
                .foregroundStyle(.white)
                .frame(width: 28, height: 28)
                .background(iconColor)
                .cornerRadius(6)
            
            // Title
            Text(title)
                .font(.system(size: 17))
                .foregroundStyle(.primary)
            
            Spacer()
            
            // Content
            content
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 12)
        .contentShape(Rectangle())
    }
}

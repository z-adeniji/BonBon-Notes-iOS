//
//  FloatingIsland.swift
//  BonBon Notes
//
//  Created by Zainab Adeniji on 22/07/2025.
//

import SwiftUI

struct FloatingIsland: View {
    @State private var keyboardHeight: CGFloat = 0
    @State private var isKeyboardVisible = false
    
    var body: some View {
        GeometryReader { geometry in
            VStack {
                Spacer()
                
                HStack {
                    Spacer()
                    Spacer()
                }
                
                HStack(spacing: 16) {
                    Button(action: {}) {
                        Image(systemName: "bold")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundColor(.primary)
                            .frame(width: 44, height: 44)
                    }
                    
                    Button(action: {}) {
                        Image(systemName: "italic")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundColor(.primary)
                            .frame(width: 44, height: 44)
                    }
                    
                    Button(action: {}) {
                        Image(systemName: "underline")
                            .font(.system(size: 20, weight: .medium))
                            .foregroundColor(.primary)
                            .frame(width: 44, height: 44)
                    }
                }
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(
                    RoundedRectangle(cornerRadius: 30)
                        .fill(.ultraThinMaterial)
                        .overlay(
                            RoundedRectangle(cornerRadius: 30)
                                .stroke(Color.white.opacity(0.2), lineWidth: 1)
                        )
                        .shadow(color: .black.opacity(0.15), radius: 10, x: 0, y: 5)
                )
                .padding(.bottom, 80)
                .opacity(isKeyboardVisible ? 1.0 : 0.0)
                .scaleEffect(isKeyboardVisible ? 1.0 : 0.8)
                .animation(.spring(response: 0.5, dampingFraction: 0.7), value: isKeyboardVisible)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { notification in
            if let keyboardFrame = notification.userInfo?[UIResponder.keyboardFrameEndUserInfoKey] as? NSValue {
                keyboardHeight = keyboardFrame.cgRectValue.height
                isKeyboardVisible = true
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            keyboardHeight = 0
            isKeyboardVisible = false
        }
    }
}


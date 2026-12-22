/*
 * Atoll (DynamicIsland)
 * Copyright (C) 2024-2026 Atoll Contributors
 *
 * This program is free software: you can redistribute it and/or modify
 * it under the terms of the GNU General Public License as published by
 * the Free Software Foundation, either version 3 of the License, or
 * (at your option) any later version.
 *
 * This program is distributed in the hope that it will be useful,
 * but WITHOUT ANY WARRANTY; without even the implied warranty of
 * MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE. See the
 * GNU General Public License for more details.
 *
 * You should have received a copy of the GNU General Public License
 * along with this program. If not, see <https://www.gnu.org/licenses/>.
 */

import SwiftUI
import Lottie
import LottieUI
import Defaults

struct IdleAnimationView: View {
    @Default(.selectedIdleAnimation) var selectedAnimation
    @Default(.animationTransformOverrides) var overrides
    @Default(.batterySaverMode) var batterySaverMode
    @Default(.selectedIdleCharacter) var selectedIdleCharacter
    
    var body: some View {
        Group {
            if let selectedIdleCharacter {
                IdleCharacterView(name: selectedIdleCharacter)
            } else if let animation = selectedAnimation {
                AnimationContentView(animation: animation, batterySaverMode: batterySaverMode)
                    .id("\(animation.id)-\(overrides[animation.id.uuidString]?.hashValue ?? 0)")  // Force recreation when override changes
            } else {
                // No animation selected
                EmptyView()
            }
        }
    }
}

struct IdleCharacterView: View {
    let name: String
    @Default(.batterySaverMode) private var batterySaverMode
    @State private var isPulsing = false

    private var character: (emoji: String, tint: Color) {
        switch name {
        case "Pixel Cat": ("🐈", .cyan)
        case "Space Explorer": ("🧑‍🚀", .indigo)
        case "Living Slime": ("🟢", .green)
        case "Mini Spaceship": ("🛸", .purple)
        case "Robot Companion": ("🤖", .blue)
        case "Neon Butterfly": ("🦋", .pink)
        default: ("✨", .cyan)
        }
    }

    var body: some View {
        Text(character.emoji)
            .font(.system(size: 24))
            .shadow(color: character.tint.opacity(0.8), radius: 8)
            .scaleEffect(isPulsing ? 1.08 : 0.94)
            .accessibilityLabel(name)
            .onAppear { updatePulse() }
            .onChange(of: batterySaverMode) { updatePulse() }
    }

    private func updatePulse() {
        isPulsing = false
        guard !batterySaverMode else { return }
        withAnimation(.easeInOut(duration: 1.4).repeatForever(autoreverses: true)) { isPulsing = true }
    }
}

/// Internal view that renders the actual animation content
private struct AnimationContentView: View {
    let animation: CustomIdleAnimation
    let batterySaverMode: Bool
    
    var body: some View {
        let config = animation.getTransformConfig()
        
        // Debug logging
        let _ = print("🎨 [IdleAnimationView] Rendering animation: \(animation.name)")
        let _ = print("🎨 [IdleAnimationView] Config: scale=\(config.scale), offset=(\(config.offsetX), \(config.offsetY)), opacity=\(config.opacity)")
        
        switch animation.source {
        case .lottieFile(let url):
            LottieView(state: LUStateData(
                type: .loadedFrom(url),
                speed: batterySaverMode ? min(animation.speed, 0.5) : animation.speed,
                loopMode: config.loopMode.lottieLoopMode
            ))
            .id(animation.id)  // Force reload when animation changes
            .frame(
                width: config.cropWidth * config.scale,
                height: config.cropHeight * config.scale
            )
            .offset(x: config.offsetX, y: config.offsetY)
            .rotationEffect(.degrees(config.rotation))
            .opacity(config.opacity)
            .padding(.bottom, config.paddingBottom)
            .clipped()
            
        case .lottieURL(let url):
            LottieView(state: LUStateData(
                type: .loadedFrom(url),
                speed: batterySaverMode ? min(animation.speed, 0.5) : animation.speed,
                loopMode: config.loopMode.lottieLoopMode
            ))
            .id(animation.id)  // Force reload when animation changes
            .frame(
                width: config.cropWidth * config.scale,
                height: config.cropHeight * config.scale
            )
            .offset(x: config.offsetX, y: config.offsetY)
            .rotationEffect(.degrees(config.rotation))
            .opacity(config.opacity)
            .padding(.bottom, config.paddingBottom)
            .clipped()
        }
    }
}

// MARK: - Preview
#Preview {
    ZStack {
        Color.black
        IdleAnimationView()
    }
    .frame(width: 100, height: 50)
}

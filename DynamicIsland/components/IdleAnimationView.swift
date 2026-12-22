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

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: batterySaverMode)) { timeline in
            GeometryReader { proxy in
                let time = timeline.date.timeIntervalSinceReferenceDate
                characterBody(size: proxy.size, time: time)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .center)
                    .accessibilityLabel(name)
            }
        }
    }

    @ViewBuilder
    private func characterBody(size: CGSize, time: TimeInterval) -> some View {
        let unit = min(size.width, size.height)

        switch name {
        case "Pixel Cat":
            let bob = CGFloat(sin(time * 3.2)) * unit * 0.035
            let headTilt = sin(time * 1.8) * 5
            ZStack {
                Ellipse().fill(Color.orange.gradient)
                    .frame(width: unit * 0.58, height: unit * 0.38)
                    .offset(x: unit * 0.02, y: unit * 0.20 + bob)
                Path { path in
                    path.move(to: CGPoint(x: size.width * 0.69, y: size.height * 0.67 + bob))
                    path.addCurve(
                        to: CGPoint(x: size.width * 0.88, y: size.height * 0.42 + bob),
                        control1: CGPoint(x: size.width * 0.94, y: size.height * 0.76 + bob),
                        control2: CGPoint(x: size.width * 0.90, y: size.height * 0.53 + bob)
                    )
                }
                .stroke(Color.orange, style: StrokeStyle(lineWidth: max(2, unit * 0.09), lineCap: .round))
                ZStack {
                    Circle().fill(Color.orange.gradient)
                        .frame(width: unit * 0.54, height: unit * 0.54)
                    CatEar().fill(Color.orange).frame(width: unit * 0.19, height: unit * 0.20)
                        .offset(x: -unit * 0.15, y: -unit * 0.21)
                    CatEar().fill(Color.orange).frame(width: unit * 0.19, height: unit * 0.20)
                        .offset(x: unit * 0.15, y: -unit * 0.21)
                    HStack(spacing: unit * 0.13) {
                        Circle().fill(Color.black.opacity(0.78)).frame(width: max(2, unit * 0.055), height: max(2, unit * 0.07))
                        Circle().fill(Color.black.opacity(0.78)).frame(width: max(2, unit * 0.055), height: max(2, unit * 0.07))
                    }
                    .offset(y: unit * 0.015)
                    Circle().fill(Color.pink).frame(width: max(2, unit * 0.07), height: max(2, unit * 0.05))
                        .offset(y: unit * 0.12)
                }
                .rotationEffect(.degrees(headTilt), anchor: .bottom)
                .offset(y: -unit * 0.12 + bob)
            }
            .frame(width: size.width, height: size.height)

        case "Space Explorer":
            Text("🧑‍🚀")
                .font(.system(size: unit * 0.82))
                .rotationEffect(.degrees(sin(time * 0.75) * 12))
                .offset(y: CGFloat(sin(time * 1.35)) * unit * 0.10)
                .shadow(color: .indigo.opacity(0.6), radius: unit * 0.18)

        case "Living Slime":
            let squish = CGFloat(sin(time * 3.8))
            ZStack {
                Ellipse().fill(Color.green.gradient)
                    .frame(width: unit * (0.78 + squish * 0.055), height: unit * (0.58 - squish * 0.045))
                    .overlay(alignment: .top) {
                        UnevenRoundedRectangle(topLeadingRadius: unit * 0.18, topTrailingRadius: unit * 0.18)
                            .fill(Color.green.gradient)
                            .frame(width: unit * 0.48, height: unit * 0.22)
                            .offset(y: -unit * 0.18)
                    }
                HStack(spacing: unit * 0.19) {
                    Circle().fill(.white).frame(width: unit * 0.14, height: unit * 0.18)
                        .overlay(Circle().fill(.black).frame(width: unit * 0.055, height: unit * 0.07))
                    Circle().fill(.white).frame(width: unit * 0.14, height: unit * 0.18)
                        .overlay(Circle().fill(.black).frame(width: unit * 0.055, height: unit * 0.07))
                }
                .offset(y: -unit * 0.025)
                Capsule().fill(Color.black.opacity(0.65)).frame(width: unit * 0.16, height: max(2, unit * 0.035))
                    .offset(y: unit * 0.16)
            }
            .scaleEffect(x: 1 + squish * 0.045, y: 1 - squish * 0.065)
            .offset(y: abs(CGFloat(sin(time * 3.8))) * unit * 0.045)

        case "Mini Spaceship":
            ZStack {
                Text("🛸")
                    .font(.system(size: unit * 0.84))
                    .rotationEffect(.degrees(sin(time * 1.0) * 8 - 4))
                    .offset(y: CGFloat(sin(time * 1.6)) * unit * 0.09)
                Circle().fill(Color.cyan.opacity(0.7))
                    .frame(width: unit * 0.08, height: unit * 0.08)
                    .offset(x: -unit * 0.28, y: unit * 0.34 + CGFloat(sin(time * 2.2)) * unit * 0.04)
            }

        case "Robot Companion":
            Text("🤖")
                .font(.system(size: unit * 0.82))
                .rotationEffect(.degrees(sin(time * 1.5) * 7), anchor: .bottom)
                .offset(x: CGFloat(sin(time * 1.5)) * unit * 0.045, y: CGFloat(sin(time * 2.8)) * unit * 0.025)

        case "Neon Butterfly":
            Text("🦋")
                .font(.system(size: unit * 0.84))
                .scaleEffect(x: 0.72 + abs(CGFloat(sin(time * 7.0))) * 0.28, y: 1)
                .rotationEffect(.degrees(sin(time * 0.8) * 18))
                .offset(y: CGFloat(sin(time * 1.8)) * unit * 0.07)
                .shadow(color: .pink.opacity(0.72), radius: unit * 0.20)

        default:
            Image(systemName: "sparkles")
                .font(.system(size: unit * 0.7, weight: .medium))
                .foregroundStyle(.cyan)
        }
    }
}

private struct CatEar: Shape {
    func path(in rect: CGRect) -> Path {
        Path { path in
            path.move(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.midX, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.closeSubpath()
        }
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

import SwiftUI

private enum ArcadeGame: String, CaseIterable, Identifiable {
    case dino = "Dino Jump", blocks = "Block Puzzle", space = "Space Shooter"
    case snake = "Snake", merge = "2048", brick = "Brick Breaker", mines = "Minesweeper"
    var id: String { rawValue }
    var icon: String {
        switch self {
        case .dino: "figure.run"
        case .blocks: "square.grid.3x3.fill"
        case .space: "paperplane.fill"
        case .snake: "point.topleft.down.to.point.bottomright.curvepath"
        case .merge: "number.square"
        case .brick: "rectangle.split.3x1.fill"
        case .mines: "flag.fill"
        }
    }
    var instructions: String {
        switch self {
        case .dino: "Tap the field or Jump. Avoid cacti; speed increases over time."
        case .blocks: "Choose a shape, then place it. Complete full rows or columns."
        case .space: "Move with ◀ ▶ and fire. Destroy incoming enemies."
        case .snake: "Use arrows to eat food. Avoid walls and your own tail."
        case .merge: "Swipe a direction to slide and merge equal tiles."
        case .brick: "Move the paddle with the mouse or trackpad. Keep the ball alive."
        case .mines: "Reveal every safe tile. Right-click or use Flag to mark a mine."
        }
    }
}

private struct ArcadeEntity: Equatable, Identifiable {
    var id = UUID()
    var x: CGFloat
    var y: CGFloat
}

private enum SnakeDirection { case up, down, left, right }
private enum MergeDirection { case up, down, left, right }

@MainActor
private final class ArcadeEngine: ObservableObject {
    @Published var game: ArcadeGame = .dino
    @Published var score = 0
    @Published var paused = false
    @Published var ended = false
    @Published var won = false

    // Dino physics
    @Published var dinoY: CGFloat = 0
    @Published var dinoVelocity: CGFloat = 0
    @Published var cactusX: CGFloat = 1
    private var dinoTicks = 0

    // Block Puzzle (10 x 10)
    @Published var blockBoard = Array(repeating: false, count: 100)
    @Published var selectedShape = 0
    private let shapes: [[(Int, Int)]] = [
        [(0, 0), (1, 0), (2, 0)], [(0, 0), (0, 1), (1, 1)], [(0, 0), (1, 0), (0, 1), (1, 1)]
    ]

    // Space Shooter
    @Published var shipLane = 4
    @Published var bullets: [ArcadeEntity] = []
    @Published var enemies: [ArcadeEntity] = []
    private var shooterTicks = 0

    // Snake (15 x 15)
    @Published var snake = [CGPoint(x: 7, y: 7), CGPoint(x: 6, y: 7), CGPoint(x: 5, y: 7)]
    @Published var food = CGPoint(x: 10, y: 7)
    @Published var snakeDirection: SnakeDirection = .right
    private var snakeTicks = 0

    // 2048
    @Published var tiles = Array(repeating: 0, count: 16)

    // Brick Breaker
    @Published var ball = CGPoint(x: 0.5, y: 0.72)
    private var ballVelocity = CGVector(dx: 0.008, dy: -0.009)
    @Published var paddleX: CGFloat = 0.5
    @Published var bricks = Array(repeating: true, count: 40)

    // Minesweeper (10 x 10)
    @Published var mines = Set<Int>()
    @Published var revealed = Set<Int>()
    @Published var flagged = Set<Int>()

    private var bestScores: [String: Int] {
        (UserDefaults.standard.dictionary(forKey: "atoll.arcade.highscores") as? [String: Int]) ?? [:]
    }
    var bestScore: Int { bestScores[game.rawValue, default: 0] }
    var currentShape: [(Int, Int)] { shapes[selectedShape] }

    func select(_ game: ArcadeGame) { self.game = game; restart() }

    func restart() {
        score = 0; paused = false; ended = false; won = false
        dinoY = 0; dinoVelocity = 0; cactusX = 1; dinoTicks = 0
        blockBoard = Array(repeating: false, count: 100); selectedShape = 0
        shipLane = 4; bullets = []; enemies = []; shooterTicks = 0
        snake = [CGPoint(x: 7, y: 7), CGPoint(x: 6, y: 7), CGPoint(x: 5, y: 7)]
        food = CGPoint(x: 10, y: 7); snakeDirection = .right; snakeTicks = 0
        tiles = Array(repeating: 0, count: 16); addRandomTile(); addRandomTile()
        ball = CGPoint(x: 0.5, y: 0.72); ballVelocity = CGVector(dx: 0.008, dy: -0.009)
        paddleX = 0.5; bricks = Array(repeating: true, count: 40)
        revealed = []; flagged = []; mines = Set((0..<100).shuffled().prefix(15))
    }

    func togglePause() { guard !ended else { return }; paused.toggle() }

    private func addScore(_ amount: Int) {
        score += amount
        if score > bestScore {
            var values = bestScores
            values[game.rawValue] = score
            UserDefaults.standard.set(values, forKey: "atoll.arcade.highscores")
            objectWillChange.send()
        }
    }

    private func finish(won: Bool = false) { ended = true; paused = false; self.won = won }

    func tick() {
        guard !paused && !ended else { return }
        switch game {
        case .dino: tickDino()
        case .space: tickShooter()
        case .snake:
            snakeTicks += 1
            if snakeTicks >= 3 { snakeTicks = 0; moveSnake() }
        case .brick: tickBrick()
        case .blocks, .merge, .mines: break
        }
    }

    // MARK: Dino Jump
    func jump() {
        guard !paused && !ended && dinoY == 0 else { return }
        dinoVelocity = 0.045
    }

    private func tickDino() {
        dinoTicks += 1
        dinoVelocity -= 0.003
        dinoY = max(0, dinoY + dinoVelocity)
        if dinoY == 0 { dinoVelocity = 0 }
        cactusX -= 0.012 + min(CGFloat(score) * 0.00002, 0.012)
        if cactusX < -0.1 { cactusX = 1.1; addScore(1) }
        if cactusX < 0.19 && cactusX > 0.08 && dinoY < 0.12 { finish() }
    }

    // MARK: Block Puzzle
    func placeShape(at index: Int) {
        guard !paused && !ended else { return }
        let row = index / 10, col = index % 10
        let cells = currentShape.map { (col + $0.0, row + $0.1) }
        guard cells.allSatisfy({ $0.0 < 10 && $0.1 < 10 && !blockBoard[$0.1 * 10 + $0.0] }) else { return }
        for (x, y) in cells { blockBoard[y * 10 + x] = true }
        addScore(cells.count)
        selectedShape = (selectedShape + 1) % shapes.count
        var clear = Set<Int>()
        for row in 0..<10 where (0..<10).allSatisfy({ blockBoard[row * 10 + $0] }) {
            clear.formUnion((0..<10).map { row * 10 + $0 })
        }
        for col in 0..<10 where (0..<10).allSatisfy({ blockBoard[$0 * 10 + col] }) {
            clear.formUnion((0..<10).map { $0 * 10 + col })
        }
        if !clear.isEmpty { for index in clear { blockBoard[index] = false }; addScore(clear.count * 2) }
        if !hasRoomForCurrentShape() { finish() }
    }

    private func hasRoomForCurrentShape() -> Bool {
        for row in 0..<10 { for col in 0..<10 {
            let cells = currentShape.map { (col + $0.0, row + $0.1) }
            if cells.allSatisfy({ $0.0 < 10 && $0.1 < 10 && !blockBoard[$0.1 * 10 + $0.0] }) { return true }
        } }
        return false
    }

    // MARK: Space Shooter
    func moveShip(_ amount: Int) { guard !paused && !ended else { return }; shipLane = min(9, max(0, shipLane + amount)) }
    func fire() { guard !paused && !ended else { return }; bullets.append(ArcadeEntity(x: CGFloat(shipLane), y: 0.86)) }

    private func tickShooter() {
        shooterTicks += 1
        bullets = bullets.compactMap { $0.y > 0.02 ? ArcadeEntity(id: $0.id, x: $0.x, y: $0.y - 0.055) : nil }
        if shooterTicks % 22 == 0 { enemies.append(ArcadeEntity(x: CGFloat(Int.random(in: 0...9)), y: 0.05)) }
        var hitBullets = Set<UUID>()
        enemies = enemies.compactMap { enemy in
            if let bullet = bullets.first(where: { abs($0.x - enemy.x) < 0.6 && abs($0.y - enemy.y) < 0.06 }) {
                hitBullets.insert(bullet.id)
                addScore(10); return nil
            }
            if enemy.y > 0.82 && Int(enemy.x.rounded()) == shipLane { finish(); return nil }
            return enemy.y < 1 ? ArcadeEntity(id: enemy.id, x: enemy.x, y: enemy.y + 0.012) : nil
        }
        bullets.removeAll { hitBullets.contains($0.id) }
    }

    // MARK: Snake
    func turnSnake(_ direction: SnakeDirection) {
        let opposite: Bool
        switch (snakeDirection, direction) {
        case (.up, .down), (.down, .up), (.left, .right), (.right, .left): opposite = true
        default: opposite = false
        }
        if !opposite { snakeDirection = direction }
    }

    private func moveSnake() {
        guard let head = snake.first else { return }
        var next = head
        switch snakeDirection {
        case .up: next.y -= 1
        case .down: next.y += 1
        case .left: next.x -= 1
        case .right: next.x += 1
        }
        if next.x < 0 || next.x >= 15 || next.y < 0 || next.y >= 15 || snake.contains(next) { finish(); return }
        snake.insert(next, at: 0)
        if next == food {
            addScore(10)
            repeat { food = CGPoint(x: CGFloat(Int.random(in: 0...14)), y: CGFloat(Int.random(in: 0...14))) } while snake.contains(food)
        } else { snake.removeLast() }
    }

    // MARK: 2048
    func moveTiles(_ direction: MergeDirection) {
        guard !paused && !ended else { return }
        let before = tiles
        for line in 0..<4 {
            var indices: [Int]
            switch direction {
            case .left: indices = (0..<4).map { line * 4 + $0 }
            case .right: indices = (0..<4).reversed().map { line * 4 + $0 }
            case .up: indices = (0..<4).map { $0 * 4 + line }
            case .down: indices = (0..<4).reversed().map { $0 * 4 + line }
            }
            var values = indices.map { tiles[$0] }.filter { $0 != 0 }
            var merged: [Int] = [], index = 0
            while index < values.count {
                if index + 1 < values.count && values[index] == values[index + 1] {
                    let value = values[index] * 2; merged.append(value); addScore(value); index += 2
                    if value >= 2048 { finish(won: true) }
                } else { merged.append(values[index]); index += 1 }
            }
            while merged.count < 4 { merged.append(0) }
            for (offset, cell) in indices.enumerated() { tiles[cell] = merged[offset] }
        }
        if tiles != before { addRandomTile() }
        if !tiles.contains(0) && !canMergeTiles() { finish() }
    }

    private func canMergeTiles() -> Bool {
        for row in 0..<4 { for col in 0..<4 {
            let index = row * 4 + col
            if col < 3 && tiles[index] == tiles[index + 1] { return true }
            if row < 3 && tiles[index] == tiles[index + 4] { return true }
        } }
        return false
    }

    private func addRandomTile() {
        let empty = tiles.indices.filter { tiles[$0] == 0 }
        if let spot = empty.randomElement() { tiles[spot] = Int.random(in: 0..<10) == 0 ? 4 : 2 }
    }

    // MARK: Brick Breaker
    func movePaddle(to x: CGFloat) { paddleX = min(0.9, max(0.1, x)) }

    private func tickBrick() {
        ball.x += ballVelocity.dx; ball.y += ballVelocity.dy
        if ball.x < 0.025 || ball.x > 0.975 { ballVelocity.dx *= -1 }
        if ball.y < 0.035 { ballVelocity.dy *= -1 }
        let paddleRange = abs(ball.x - paddleX) < 0.11
        if ball.y > 0.83 && ball.y < 0.89 && paddleRange {
            ballVelocity.dy = -abs(ballVelocity.dy)
            ballVelocity.dx = (ball.x - paddleX) * 0.09
        }
        if ball.y > 0.98 { finish(); return }
        let col = Int(ball.x * 8), row = Int(ball.y * 5)
        if (0..<5).contains(row) && (0..<8).contains(col) {
            let index = row * 8 + col
            if bricks[index] { bricks[index] = false; ballVelocity.dy *= -1; addScore(5); if !bricks.contains(true) { finish() } }
        }
    }

    // MARK: Minesweeper
    func reveal(_ index: Int) {
        guard !paused && !ended && !revealed.contains(index) && !flagged.contains(index) else { return }
        if mines.contains(index) { revealed.insert(index); finish(); return }
        revealCascade(index)
        if revealed.count == 100 - mines.count { addScore(100); finish(won: true) }
    }

    func toggleFlag(_ index: Int) {
        guard !paused && !ended && !revealed.contains(index) else { return }
        if flagged.contains(index) { flagged.remove(index) } else { flagged.insert(index) }
    }

    func adjacentMines(_ index: Int) -> Int {
        let row = index / 10, col = index % 10
        var count = 0
        for y in max(0, row - 1)...min(9, row + 1) { for x in max(0, col - 1)...min(9, col + 1) {
            if mines.contains(y * 10 + x) { count += 1 }
        } }
        return count
    }

    private func revealCascade(_ start: Int) {
        var queue = [start]
        while let index = queue.popLast() {
            guard !revealed.contains(index), !mines.contains(index), !flagged.contains(index) else { continue }
            revealed.insert(index); addScore(1)
            if adjacentMines(index) == 0 {
                let row = index / 10, col = index % 10
                for y in max(0, row - 1)...min(9, row + 1) { for x in max(0, col - 1)...min(9, col + 1) {
                    let next = y * 10 + x
                    if !revealed.contains(next) { queue.append(next) }
                } }
            }
        }
    }
}

struct ArcadeView: View {
    @StateObject private var engine = ArcadeEngine()
    private let heartbeat = Timer.publish(every: 0.035, on: .main, in: .common).autoconnect()

    var body: some View {
        VStack(spacing: 12) {
            header
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 7) {
                    ForEach(ArcadeGame.allCases) { option in
                        Button { engine.select(option) } label: {
                            Label(option.rawValue, systemImage: option.icon).font(.system(size: 10, weight: .medium))
                                .padding(.horizontal, 9).padding(.vertical, 7)
                                .background(engine.game == option ? Color.cyan.opacity(0.23) : Color.white.opacity(0.06), in: Capsule())
                        }.buttonStyle(.plain)
                    }
                }
            }
            HStack {
                Text(engine.game.rawValue).font(.title3.bold())
                Spacer()
                Text("SCORE  \(engine.score)").font(.system(.caption, design: .monospaced).bold())
                Text("BEST  \(engine.bestScore)").font(.system(.caption, design: .monospaced).bold()).foregroundStyle(.yellow)
            }
            Text(engine.game.instructions).font(.caption).foregroundStyle(.secondary).lineLimit(1)
            gameField
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(Color(red: 0.035, green: 0.055, blue: 0.09), in: RoundedRectangle(cornerRadius: 16))
                .overlay {
                    if engine.paused || engine.ended {
                        RoundedRectangle(cornerRadius: 16).fill(.black.opacity(0.68))
                            .overlay(Text(engine.ended ? (engine.won ? "YOU WIN!" : "GAME OVER") : "PAUSED").font(.title.bold()).foregroundStyle(.white))
                            .allowsHitTesting(false)
                    }
                }
            HStack(spacing: 9) {
                Button(engine.paused ? "Resume" : "Pause", systemImage: engine.paused ? "play.fill" : "pause.fill") { engine.togglePause() }
                    .disabled(engine.ended)
                Button("Restart", systemImage: "arrow.counterclockwise") { engine.restart() }
                Spacer()
                controls
            }.buttonStyle(.bordered)
        }
        .padding(18)
        .frame(width: 660, height: 500)
        .background(Color(nsColor: .windowBackgroundColor))
        .onReceive(heartbeat) { _ in engine.tick() }
    }

    private var header: some View {
        HStack {
            Label("ARCADE", systemImage: "gamecontroller.fill").font(.system(size: 20, weight: .bold, design: .rounded))
            Spacer()
            Text("OFFLINE • LOCAL SCORES").font(.system(size: 9, weight: .semibold, design: .monospaced)).foregroundStyle(.secondary)
        }
    }

    @ViewBuilder private var gameField: some View {
        switch engine.game {
        case .dino: dinoField
        case .blocks: blockField
        case .space: shooterField
        case .snake: snakeField
        case .merge: mergeField
        case .brick: brickField
        case .mines: minesField
        }
    }

    private var dinoField: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                Path { path in path.move(to: CGPoint(x: 0, y: size.height * 0.82)); path.addLine(to: CGPoint(x: size.width, y: size.height * 0.82)) }
                    .stroke(.white.opacity(0.25), lineWidth: 2)
                RoundedRectangle(cornerRadius: 6).fill(.cyan).frame(width: 28, height: 32)
                    .position(x: size.width * 0.17, y: size.height * (0.82 - engine.dinoY))
                RoundedRectangle(cornerRadius: 4).fill(.green).frame(width: 17, height: 34)
                    .position(x: size.width * engine.cactusX, y: size.height * 0.72)
                Text("TAP TO JUMP").font(.caption2.monospaced()).foregroundStyle(.white.opacity(0.45)).position(x: size.width / 2, y: 22)
            }
            .contentShape(Rectangle()).onTapGesture { engine.jump() }
        }
    }

    private var blockField: some View {
        VStack(spacing: 5) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 10), spacing: 3) {
                ForEach(0..<100, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 3).fill(engine.blockBoard[index] ? Color.cyan : Color.white.opacity(0.07))
                        .aspectRatio(1, contentMode: .fit).onTapGesture { engine.placeShape(at: index) }
                }
            }.frame(maxWidth: 260, maxHeight: 260)
            HStack(spacing: 5) {
                ForEach(engine.currentShape.indices, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 2).fill(.yellow).frame(width: 13, height: 13)
                        .offset(x: CGFloat(engine.currentShape[index].0) * 13, y: CGFloat(engine.currentShape[index].1) * 13)
                }
            }.frame(width: 80, height: 28).accessibilityLabel("Next block shape")
            Text("Selected shape • place by clicking the board").font(.caption2).foregroundStyle(.secondary)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var shooterField: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                ForEach(engine.enemies) { enemy in Text("▼").foregroundStyle(.pink).position(x: size.width * ((enemy.x + 0.5) / 10), y: size.height * enemy.y) }
                ForEach(engine.bullets) { bullet in Capsule().fill(.yellow).frame(width: 4, height: 13).position(x: size.width * ((bullet.x + 0.5) / 10), y: size.height * bullet.y) }
                Text("▲").font(.title2).foregroundStyle(.cyan).position(x: size.width * ((CGFloat(engine.shipLane) + 0.5) / 10), y: size.height * 0.88)
                HStack { Button("◀") { engine.moveShip(-1) }; Button("FIRE") { engine.fire() }; Button("▶") { engine.moveShip(1) } }
                    .buttonStyle(.bordered).position(x: size.width / 2, y: size.height - 26)
            }
        }
    }

    private var snakeField: some View {
        VStack(spacing: 4) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 2), count: 15), spacing: 2) {
                ForEach(0..<225, id: \.self) { index in
                    let point = CGPoint(x: CGFloat(index % 15), y: CGFloat(index / 15))
                    RoundedRectangle(cornerRadius: 2)
                        .fill(point == engine.food ? Color.red : engine.snake.contains(point) ? Color.green : Color.white.opacity(0.045))
                        .aspectRatio(1, contentMode: .fit)
                }
            }.frame(maxWidth: 265, maxHeight: 265)
            HStack {
                Button("↑") { engine.turnSnake(.up) }
                Button("←") { engine.turnSnake(.left) }
                Button("↓") { engine.turnSnake(.down) }
                Button("→") { engine.turnSnake(.right) }
            }.buttonStyle(.bordered).font(.caption)
        }.frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var mergeField: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.fixed(58), spacing: 7), count: 4), spacing: 7) {
            ForEach(0..<16, id: \.self) { index in
                RoundedRectangle(cornerRadius: 8).fill(tileColor(engine.tiles[index]))
                    .overlay(Text(engine.tiles[index] == 0 ? "" : "\(engine.tiles[index])").font(.headline.bold()).foregroundStyle(.white))
                    .frame(width: 58, height: 58)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .contentShape(Rectangle())
        .gesture(DragGesture(minimumDistance: 20).onEnded { value in
            let dx = value.translation.width, dy = value.translation.height
            if abs(dx) > abs(dy) { engine.moveTiles(dx < 0 ? .left : .right) }
            else { engine.moveTiles(dy < 0 ? .up : .down) }
        })
    }

    private func tileColor(_ value: Int) -> Color {
        guard value > 0 else { return .white.opacity(0.07) }
        let palette: [Int: Color] = [2: .orange, 4: .yellow, 8: .pink, 16: .red, 32: .purple, 64: .indigo, 128: .blue, 256: .cyan, 512: .teal, 1024: .green, 2048: .mint]
        return palette[value] ?? .mint
    }

    private var brickField: some View {
        GeometryReader { proxy in
            let size = proxy.size
            ZStack {
                ForEach(0..<40, id: \.self) { index in
                    if engine.bricks[index] {
                        RoundedRectangle(cornerRadius: 3).fill(Color(hue: Double(index / 8) / 5, saturation: 0.75, brightness: 0.95))
                            .frame(width: size.width / 8 - 4, height: 14)
                            .position(x: (CGFloat(index % 8) + 0.5) * size.width / 8, y: (CGFloat(index / 8) + 0.5) * 20)
                    }
                }
                Circle().fill(.yellow).frame(width: 12, height: 12).position(x: size.width * engine.ball.x, y: size.height * engine.ball.y)
                Capsule().fill(.cyan).frame(width: 72, height: 10).position(x: size.width * engine.paddleX, y: size.height * 0.88)
            }
            .contentShape(Rectangle())
            .gesture(DragGesture(minimumDistance: 0).onChanged { engine.movePaddle(to: $0.location.x / max(size.width, 1)) })
        }
    }

    private var minesField: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 10), spacing: 3) {
            ForEach(0..<100, id: \.self) { index in
                Button { engine.reveal(index) } label: {
                    RoundedRectangle(cornerRadius: 3).fill(engine.revealed.contains(index) ? Color.white.opacity(0.12) : Color.blue.opacity(0.35))
                        .overlay {
                            if engine.revealed.contains(index) && engine.mines.contains(index) { Image(systemName: "burst.fill").foregroundStyle(.red) }
                            else if engine.flagged.contains(index) { Image(systemName: "flag.fill").foregroundStyle(.yellow) }
                            else if engine.revealed.contains(index) && engine.adjacentMines(index) > 0 { Text("\(engine.adjacentMines(index))").font(.caption.bold()).foregroundStyle(.cyan) }
                        }
                        .aspectRatio(1, contentMode: .fit)
                }
                .buttonStyle(.plain)
                .contextMenu { Button("Flag / Unflag", systemImage: "flag") { engine.toggleFlag(index) } }
            }
        }.frame(maxWidth: 280, maxHeight: 280).frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    @ViewBuilder private var controls: some View {
        switch engine.game {
        case .dino: Button("Jump", systemImage: "arrow.up") { engine.jump() }
        case .space: EmptyView()
        case .mines: Text("Right-click a tile to flag").font(.caption2).foregroundStyle(.secondary)
        default: Text("Use the game field controls").font(.caption2).foregroundStyle(.secondary)
        }
    }
}

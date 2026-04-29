import SwiftUI

struct ContentView: View {
    @StateObject private var session = PomodoroSession()

    var body: some View {
        ZStack {
            BackgroundView(phase: session.phase)

            VStack(spacing: 28) {
                header
                Spacer(minLength: 12)
                timerDial
                Spacer(minLength: 12)
                statusPanel
                controls
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 22)
        }
    }

    private var header: some View {
        HStack(alignment: .center) {
            VStack(alignment: .leading, spacing: 6) {
                Text("Pomodoro")
                    .font(.system(size: 34, weight: .bold, design: .rounded))
                    .foregroundStyle(.white)
                Text(session.phase.title)
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white.opacity(0.72))
            }

            Spacer()

            Label(session.roundLabel, systemImage: "checkmark.seal.fill")
                .font(.headline)
                .foregroundStyle(.white)
                .padding(.horizontal, 14)
                .padding(.vertical, 10)
                .background(.white.opacity(0.14), in: Capsule())
        }
    }

    private var timerDial: some View {
        ZStack {
            Circle()
                .stroke(.white.opacity(0.13), lineWidth: 22)

            Circle()
                .trim(from: 0, to: session.progress)
                .stroke(
                    AngularGradient(
                        colors: [.white, .mint, .cyan, .white],
                        center: .center
                    ),
                    style: StrokeStyle(lineWidth: 22, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .animation(.spring(response: 0.5, dampingFraction: 0.85), value: session.progress)

            VStack(spacing: 12) {
                Image(systemName: iconName)
                    .font(.system(size: 34, weight: .semibold))
                    .foregroundStyle(.white.opacity(0.82))

                Text(session.timeText)
                    .font(.system(size: 72, weight: .heavy, design: .rounded))
                    .monospacedDigit()
                    .minimumScaleFactor(0.55)
                    .contentTransition(.numericText())
                    .foregroundStyle(.white)

                Text(session.phase.prompt)
                    .font(.callout.weight(.medium))
                    .multilineTextAlignment(.center)
                    .foregroundStyle(.white.opacity(0.72))
                    .frame(maxWidth: 260)
            }
            .padding(32)
        }
        .frame(maxWidth: 420)
        .aspectRatio(1, contentMode: .fit)
        .shadow(color: .black.opacity(0.2), radius: 24, y: 20)
    }

    private var statusPanel: some View {
        HStack(spacing: 12) {
            MetricTile(title: "Focus", value: "25m", systemImage: "target")
            MetricTile(title: "Break", value: "5m", systemImage: "cup.and.saucer.fill")
            MetricTile(title: "Rounds", value: session.roundLabel, systemImage: "repeat")
        }
    }

    private var controls: some View {
        HStack(spacing: 12) {
            Button {
                primaryAction()
            } label: {
                Label(primaryTitle, systemImage: primaryIcon)
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(PrimaryControlStyle())

            Button {
                session.skip()
            } label: {
                Image(systemName: "forward.end.fill")
                    .frame(width: 54, height: 54)
            }
            .buttonStyle(SecondaryControlStyle())
            .disabled(session.phase == .idle || session.phase == .finished)

            Button {
                session.reset()
            } label: {
                Image(systemName: "arrow.counterclockwise")
                    .frame(width: 54, height: 54)
            }
            .buttonStyle(SecondaryControlStyle())
        }
        .font(.headline)
    }

    private var primaryTitle: String {
        switch session.phase {
        case .idle, .finished: "Start"
        case .paused: "Resume"
        default: "Pause"
        }
    }

    private var primaryIcon: String {
        switch session.phase {
        case .idle, .finished: "play.fill"
        case .paused: "play.fill"
        default: "pause.fill"
        }
    }

    private var iconName: String {
        switch session.phase {
        case .focus: "flame.fill"
        case .shortBreak, .longBreak: "leaf.fill"
        case .paused: "pause.circle.fill"
        case .finished: "sparkles"
        case .idle: "timer"
        }
    }

    private func primaryAction() {
        switch session.phase {
        case .idle, .finished:
            session.start()
        case .paused:
            session.resume()
        default:
            session.pause()
        }
    }
}

private struct BackgroundView: View {
    let phase: PomodoroPhase

    var body: some View {
        LinearGradient(
            colors: colors,
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()
        .overlay {
            MeshGradient(
                width: 3,
                height: 3,
                points: [
                    [0, 0], [0.5, 0], [1, 0],
                    [0, 0.46], [0.54, 0.52], [1, 0.42],
                    [0, 1], [0.52, 1], [1, 1]
                ],
                colors: [
                    colors[0], colors[1], colors[2],
                    colors[1].opacity(0.86), .black.opacity(0.24), colors[0].opacity(0.78),
                    colors[2], colors[0], colors[1]
                ]
            )
            .opacity(0.56)
            .ignoresSafeArea()
        }
    }

    private var colors: [Color] {
        switch phase {
        case .focus:
            [.indigo, .teal, .black]
        case .shortBreak, .longBreak:
            [.green, .cyan, .black]
        case .paused:
            [.gray, .indigo, .black]
        case .finished:
            [.pink, .orange, .black]
        case .idle:
            [.blue, .mint, .black]
        }
    }
}

private struct MetricTile: View {
    let title: String
    let value: String
    let systemImage: String

    var body: some View {
        VStack(spacing: 8) {
            Image(systemName: systemImage)
                .font(.headline)
            Text(value)
                .font(.headline.monospacedDigit())
            Text(title)
                .font(.caption.weight(.medium))
                .foregroundStyle(.white.opacity(0.64))
        }
        .foregroundStyle(.white)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 14)
        .background(.white.opacity(0.13), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 8, style: .continuous)
                .stroke(.white.opacity(0.16), lineWidth: 1)
        }
    }
}

private struct PrimaryControlStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.black)
            .padding(.horizontal, 22)
            .frame(height: 56)
            .background(.white.opacity(configuration.isPressed ? 0.78 : 0.94), in: Capsule())
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
    }
}

private struct SecondaryControlStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .foregroundStyle(.white)
            .background(.white.opacity(configuration.isPressed ? 0.22 : 0.14), in: Circle())
            .overlay {
                Circle().stroke(.white.opacity(0.16), lineWidth: 1)
            }
            .opacity(configuration.isPressed ? 0.8 : 1)
    }
}

#Preview {
    ContentView()
}

import SwiftUI

struct WatchContentView: View {
    @StateObject private var session = PomodoroSession()

    var body: some View {
        ZStack {
            LinearGradient(
                colors: backgroundColors,
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
            .ignoresSafeArea()

            VStack(spacing: 10) {
                HStack {
                    Text(session.phase.title)
                        .font(.headline.weight(.semibold))
                    Spacer()
                    Text(session.roundLabel)
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                }

                ZStack {
                    Circle()
                        .stroke(.white.opacity(0.16), lineWidth: 10)
                    Circle()
                        .trim(from: 0, to: session.progress)
                        .stroke(.white, style: StrokeStyle(lineWidth: 10, lineCap: .round))
                        .rotationEffect(.degrees(-90))

                    VStack(spacing: 4) {
                        Image(systemName: iconName)
                            .font(.title3)
                        Text(session.timeText)
                            .font(.system(size: 34, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .minimumScaleFactor(0.65)
                    }
                    .foregroundStyle(.white)
                }
                .aspectRatio(1, contentMode: .fit)

                HStack(spacing: 8) {
                    Button {
                        primaryAction()
                    } label: {
                        Image(systemName: primaryIcon)
                    }
                    .buttonStyle(.borderedProminent)

                    Button {
                        session.skip()
                    } label: {
                        Image(systemName: "forward.end.fill")
                    }
                    .buttonStyle(.bordered)
                    .disabled(session.phase == .idle || session.phase == .finished)

                    Button {
                        session.reset()
                    } label: {
                        Image(systemName: "arrow.counterclockwise")
                    }
                    .buttonStyle(.bordered)
                }
                .font(.headline)
            }
            .padding()
        }
    }

    private var backgroundColors: [Color] {
        switch session.phase {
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

    private var primaryIcon: String {
        switch session.phase {
        case .idle, .finished, .paused: "play.fill"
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

#Preview {
    WatchContentView()
}

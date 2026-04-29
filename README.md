# PomodoroTimer

SwiftUI Pomodoro timer sample using `GKStateMachine` for the timer lifecycle.

Deployment targets are iOS 26.0 and watchOS 26.0.

## Structure

- `Shared`: shared timer domain model and `GKStateMachine` states
- `PomodoroTimer`: iOS app
- `PomodoroWatch`: watchOS app

The iOS build uses `GameplayKit.GKStateMachine`. Since `GameplayKit` is not available in the watchOS SDK, the shared source includes a small watchOS-compatible state machine with the same transition rules for the Watch app.

## Generate the Xcode project

```sh
xcodegen generate
```

Then open `PomodoroTimer.xcodeproj`.

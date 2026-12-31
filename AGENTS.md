# Laravel Go backend

When working on `server/`, read [server/AGENTS.md](server/AGENTS.md) and the relevant project skills in [server/.agents/skills](server/.agents/skills). Run Go commands from `server/` so documentation and tests use the framework version pinned in its `go.mod`.

## Real-time communication

Keep rooms and one-to-one calls audio-only across providers. Do not add video capture, video calls, screen sharing, or camera permissions for RTC. Keep chat IM separate.

## Reference UI

For Flutter screens based on the supplied Android app, the requested target is 1:1 reproduction. Compare screenshots at matching viewport size, density and insets, including type, spacing, colors, assets, dialog states and interactions. Explicitly identify unobserved states and remaining differences. Use ADB against the emulator for reference inspection without controlling the desktop.

On Windows, render the personal center previews with `flutter test --no-pub test/operations_preview.dart`. When local reference captures are available, compare the measured panels with `./tool/check_operations_layout.ps1 -Tolerance 0`. Matching these edges alone does not establish full visual or interaction parity. Keep original account screenshots and private information out of the repository.

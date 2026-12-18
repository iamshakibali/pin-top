# Changelog

All notable changes to **Pin Top** are documented here.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Planned
- Per-window live refresh
- Multi-monitor / Space awareness
- Migrate from deprecated `CGWindowListCreateImage` to ScreenCaptureKit for forward compatibility with future macOS releases

## [1.0.3] — 2026-12-18

A native-looking Settings window.

### Changed
- **Settings uses the macOS grouped-form style.** Rebuilt with SwiftUI's
  grouped `Form`, like System Settings: controls line up on the right,
  shortcut fields are compact pills, and the About section credits the maker.
- **Removed the separate About window.** Version, updates and the GitHub link
  now live in Settings → About.

### Fixed
- **Settings was blank in dark mode.** Backgrounds were frozen to light-mode
  colors while text followed dark mode, so labels rendered white on white.
- **Clearer update-check errors.** Hitting GitHub's API rate limit now says so
  instead of "Couldn't parse release info".

## [1.0.2] — 2026-11-20

Cleaner pin edges, smoother drags, and Esc to cancel.

### Added
- **Press Esc to cancel window selection.** Escape now leaves pin mode
  without pinning anything, the same as a right-click (#20, thanks PLFJY).

### Changed
- **Pins no longer draw a border.** The overlay used to paint a solid black
  rim and a gray hairline to imitate macOS's dark-window edge, which read
  as a heavy black frame around light windows. The pin is now sized exactly
  to the source window and shows only the snapshot and its shadow.

### Fixed
- **Dragging a pinned window is smoother.** The overlay now stays hidden
  until the mouse button is released instead of reappearing — and taking a
  fresh capture — on every brief pause mid-drag. The Mission Control probe,
  occlusion scan and snapshot recaptures are skipped while a drag is in
  progress, so they no longer compete with the window server during the
  drag.

## [1.0.0] — 2026-10-12

First stable release.

### Changed
- Settings use grouped System Settings-style sections with switch toggles.
- Pin mode keeps its crosshair cursor, dims the screen more strongly, and
  cuts out the window under the cursor with rounded corners (#19).
- The Mission Control probe caches the Dock and WindowManager PIDs instead
  of scanning running applications on every tick.

## [0.6.1] — 2026-10-05

Drag-ghosting and permission-stability fixes.

### Fixed
- **Dragging a pinned window no longer trails a lagging ghost copy.** The
  overlay is a frozen snapshot moved by polling, so while the real window
  was being dragged it followed a frame or more behind — on screen that
  read as a lagging duplicate of the window. While the source is exposed
  the overlay sits pixel-aligned over identical live content and adds
  nothing, so it now hides for the duration of the drag and restores the
  moment the bounds settle, with a forced fresh capture so the restored
  snapshot can't be stale. Covered windows keep the mirror-follow behavior
  (their overlay is the only visible representation of the pin).
- **Overlays no longer go stale after macOS demotes them.** The system
  demotes an inactive app's windows below the active app's at moments the
  app-activation notification doesn't cover (Space transitions, fullscreen
  enter/exit, mid-drag on recent releases); a demoted overlay rendered
  below the windows it should float over — invisible while the source was
  exposed, and reading as a frozen ghost copy beside it while it moved.
  Every 0.2s the overlay now verifies it is on-screen at the floating
  level and re-fronts itself when it isn't.
- **Local rebuilds no longer silently reset the Screen Recording grant.**
  When no signing identity was resolvable, `run.sh`/`release.sh` fell back
  to ad-hoc signing — a new CDHash per build, which invalidated the TCC
  grant on every rebuild while the System Settings toggle stayed on (the
  "keeps asking for a permission that is already granted" loop). Both
  scripts now fail with instructions instead; `FORCE_ADHOC=1` overrides.

## [0.6.0 "Golden Gate"] — 2026-10-03

The macOS 27 "Golden Gate" release. Mission Control moved its entire
compositor surface, which broke the overlay hiding on the new OS — this
release adapts the pin to both generations.

### Fixed
- **Pinned windows no longer ghost in Mission Control on macOS 27.** The
  overlay hid by watching the Dock's window count, a signature that Apple
  retired when the exposé surface moved to `WindowManager`
  (`com.apple.WindowManager`, layer 19). The probe now matches the exposé
  surface per generation — Dock layer-18 on Tahoe and earlier, WindowManager
  layer-19 on 27+ — each checked as pid + layer + full-screen bounds, with
  the old Dock-count burst kept as a fallback. Self-selecting across
  releases, no version switch.
- **Overlays hide on the first frame of the Mission Control animation.**
  `com.apple.expose.awake` / `.exit` are observed on the distributed
  notification center as a hide-fast path, so the pin is gone the moment the
  overview starts instead of a probe interval later.
- **The pin is already on top when you land from Mission Control.** On
  `.exit` every overlay re-shows synchronously via `orderFrontRegardless`,
  so picking any window in the overview still leaves the pin floating above
  it — no "picked window first, pin arrives late" beat. A source that left
  the screen (other Space / minimized) is deliberately left hidden so the
  refresh loop keeps ownership of it.

### Added
- `OverviewProbeTests` — locks the exposé-surface geometry gate (rejects
  small windows, Spaces strips, and offset full-size windows; accepts
  full-screen surfaces and one-pixel-off mid-animation samples) so a future
  macOS layer reshuffle fails loudly in CI instead of ghosting.

## [0.5.0] — 2026-10-02

### Added
- **Unpin-all hotkey (#16).** A second global shortcut (default ⌥⌘U)
  sits alongside the pin hotkey (⌥⌘P): it cancels an active pin-selection
  first, otherwise clears every pinned window like "Clear All". Both
  shortcuts are re-bindable in Settings → Shortcuts, with duplicate /
  conflict guards.

## [0.4.1] — 2026-09-03

### Fixed
- **Pin no longer grows dark notches at its four corners.** The overlay
  clipped its content to a hardcoded 10pt corner radius while macOS 26
  windows curve at ~32pt, leaving the bitmap's transparent corners and the
  real window's shadow visible past the edge. The corner radius is now
  measured from the capture's own alpha channel per window (square windows
  stay square).
- **Pin edge now matches the native window outline.** macOS 26 draws a 1pt
  black outline just outside the window bounds and a 1pt gray hairline over
  its outermost content row — neither exists in the captured bitmap, so the
  real outline peeked out from behind the pixel-aligned pin as a doubled
  edge. The pin now extends 1pt past the bounds and draws both rings itself:
  a filled black rim that absorbs the continuous-corner curve mismatch, and
  the gray hairline exactly where the real window wears it.
- **Pin keeps its active appearance when clicked behind (all apps).**
  Replaces the fixed inactive-dimming constants with a continuous
  statistical appearance corrector: each recapture is gated on uniform tone
  shift vs content change, the measured inverse is adopted once two captures
  agree, and brightening re-anchors. Covers both app deactivation and
  Chromium-style per-window dimming that happens with the app still
  frontmost (Figma plugin windows, Slack, VS Code…).

## [0.4.0] — 2026-08-22

### Fixed
- **Pin no longer blinks when clicking other windows.** The overlay used to
  hide whenever the source window was on top and reappear when covered —
  every click behind the pin flipped that state, visibly swapping between
  the real window and the snapshot. The pin now stays floating permanently:
  pixel-aligned over the real window when it is on top, floating above
  covering windows when it is buried. Clicks pass through to the real
  window while it is on top and re-front it while it is buried.
- **Pinned window keeps its drop shadow.** The snapshot ends at the source
  window's bounds, so the window-server shadow is never in the bitmap; the
  overlay now draws its own shadow derived from the snapshot's shape.
- **Pinned window no longer turns gray/washed-out when the source app is
  inactive.** macOS renders inactive windows dimmed and desaturated, which
  was baked into every snapshot. Captures taken while inactive now get the
  measured inverse of that transform applied (saturation ×1.27, brightness
  −0.02, contrast ×1.10); captures of active windows are left untouched.
- **Pin can no longer sink below the app you just clicked.** Ordering a
  window front from a background app is advisory on modern macOS; the
  overlay now uses `orderFrontRegardless` and re-asserts its position the
  moment any app activates.
- **Mission Control / App Exposé no longer shows a full-size frozen copy
  of the pin over the overview.** The overlay hides while a system
  overview is open (detected via the Dock's on-screen window count,
  debounced) and returns after it closes.
- While you actively work in a pinned window, its snapshot now refreshes
  at interaction rate (~12×/s) instead of the idle 2×/s.

### Changed
- Overlay level moved from `statusBar + 1` to `.floating` so Mission
  Control zooms it together with the real window instead of excluding it.

## [0.3.1] — 2026-08-12

### Fixed
- **Screen Recording permission now survives rebuilds.** The app now ships with
  `setup-signing.sh` to create a persistent self-signed code-signing identity.
  Previously, every `run.sh` rebuild used ad-hoc signing, which invalidated the
  macOS TCC grant — PinTop would still appear checked in System Settings but
  capture would silently fail. The new identity is stable across rebuilds so
  the grant persists.
- **Permission alert explains the real cause.** When capture fails, the alert
  now detects whether PinTop is already listed in Screen Recording settings and
  tells the user to *remove and re-add* it if the grant is stale after a
  signature change.
- **Added debug logging** to the capture path (`NSLog` in `pin()`) so future
  permission issues are diagnosable from Console.app.

### macOS Tahoe (26) Compatibility
- App continues to build and run on macOS 15 (Sequoia) and is forward-compatible
  with macOS 26 (Tahoe). The deprecation warning for `CGWindowListCreateImage`
  is documented; the API remains functional on Tahoe Beta 1. A ScreenCaptureKit
  migration is planned for a future release.

## [0.3.2] — 2026-08-16

### Fixed
- **Menu bar icon unresponsive on click.** The launch cleanup that closes the
  auto-opened SwiftUI Settings window was also closing the status item's own
  `NSStatusBarWindow`. ControlCenter kept rendering the icon, but clicks had no
  target — the app looked frozen. The cleanup now skips status bar windows.

## [0.3.0] — 2026-07-22

### Added
- **About panel** — accessible from the menu bar. Shows app icon, version, developer info ("by Shakib" with GitHub link), and an integrated **Check for Updates** button.
- **In-app auto-update** — checks GitHub Releases for newer versions, downloads the update, and atomically replaces the app bundle. No browser or manual download required.
- Global hotkey to toggle pin mode (planned, moved to next release).

## [0.2.0] — 2026-07-21

### Fixed
- **Typing/interaction lag eliminated (#7).** The overlay now hides entirely when
  the pinned window's app is frontmost (user actively editing). This removes
  `CGWindowListCreateImage` ⟷ text-invalidation contention that caused
  noticeable keystroke delay in Notes, TextEdit, and other live-edit apps.
  The overlay reappears instantly when another app covers the source window,
  with a fresh snapshot so content is never stale.
- Overlay no longer blocks mouse or keyboard input to the real window while
  the user is actively interacting with it.

### Added
- App icon — PinTop.icns wired into the `.app` bundle via `run.sh` and
  `release.sh`. Visible in Finder, Get Info, and the app switcher.
- Icon displayed in README header.

## [0.1.1] — 2026-07-21

Maintenance update over the first beta.

### Fixed
- Clicking a pinned overlay when another app covers it no longer selects the
  covering app. The overlay now detects when the source window is buried and
  re-activates the source app to bring the real window forward, so you can
  interact with the pinned window's contents (buttons, fields) instead of the
  overlapping app underneath.
- Reduced refresh-loop cost: burial detection is now an O(1) frontmost-app
  check instead of a 60 Hz full-window enumeration, so the click-to-front
  response feels immediate.

### Known limitations
- Minor: in a multi-window app, if the source app is already frontmost but a
  **sibling** window of that app covers the pinned one, the click-through
  still falls to that sibling rather than re-fronting the exact pinned window.
  We'll address sibling-window coverage in a follow-up.

## [0.1.0] — 2026-07-17

First public beta.

### Added
- Menu-bar app (LSUIElement): pin icon in the status bar, no Dock icon.
- Click-to-pick window selection with full-screen crosshair overlay.
- True always-on-top via a snapshot overlay placed at maximum window level — nothing can cover it.
- Pin multiple windows at once; each is listed in the menu bar with an **Unpin** submenu action.
- **Clear All** to unpin everything in one click.
- **Quit Pin Top** (⌘Q).
- Screen Recording + Accessibility permission flow.
- `run.sh` for one-command build, sign, and launch.
- `setup-signing.sh` for a stable self-signed signing identity so TCC grants persist across rebuilds.

### Known limitations
- The pinned overlay is a **snapshot**, not a live view — it does not update if the source window changes. Live refresh is planned.
- Selection currently targets the main screen / frontmost Space.
- Codesigning is local (self-signed) for this beta; Gatekeeper may warn on first launch — use right-click **Open**.
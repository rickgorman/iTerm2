# Edge Notepad Feature — Build & Test Guide

## Overview

Adds a slide-out notepad panel anchored to the right edge of every iTerm2 window. Solves the problem of identifying which tab belongs to which Claude session when many tabs are open.

**Behavior:**
- Collapsed: thin ~20px strip with grip dots, always visible on right edge
- Hover: slides out to ~280px wide text editor (0.18s animation)
- Click in text area: panel locks open (won't auto-hide on mouse exit)
- Escape or click outside: collapses
- Per-session: each tab has its own note text
- Persists across app restarts via session arrangement encoding

## Prerequisites

- macOS 14+
- Xcode 16.4+

Install Xcode via xcodes CLI:
```bash
brew install xcodes
XCODES_USERNAME="your@apple.id" xcodes install "16.4" --experimental-unxip
```

If you get a 403 during download, accept Apple Developer Terms at https://developer.apple.com/account first.

## Build

```bash
git clone https://github.com/rickgorman/iTerm2.git
cd iTerm2
open iTerm2.xcodeproj
```

In Xcode: select **iTerm2** scheme → **My Mac** destination → **⌘R**

## Test Checklist

1. Open multiple tabs, type a different note in the right-edge strip of each
2. Switch tabs → verify each tab shows its own note
3. Hover away from expanded panel (no text selected) → verify auto-collapse
4. Click into text area → hover away → verify panel stays open
5. Press Escape → verify collapse
6. Quit and relaunch → verify notes persist
7. Enter fullscreen (⌃⌘F) → verify strip still visible at right edge
8. Resize window → verify strip repositions correctly
9. Compact window style → verify strip works

## Changed Files

| File | Change |
|------|--------|
| `sources/NotePad/iTermEdgeNotePadView.h` | **New** — slide-out panel header |
| `sources/NotePad/iTermEdgeNotePadView.m` | **New** — slide-out panel implementation |
| `sources/PTYSession/PTYSession.h` | Added `edgeNoteText` property |
| `sources/PTYSession/PTYSession.m` | Arrangement encode/decode for note text |
| `sources/TerminalView/iTermRootTerminalView.h` | Added `edgeNotePad` property + update method |
| `sources/TerminalView/iTermRootTerminalView.m` | Instantiate/layout notepad, delegate impl |
| `sources/TerminalView/PseudoTerminal.m` | Call `updateEdgeNotePadForSession:` on tab switch |
| `iTerm2.xcodeproj/project.pbxproj` | Added NotePad group + source file references |

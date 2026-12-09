# Split Snap

A lightweight AutoHotkey v2 script that splits an ultrawide monitor (built for the Samsung Odyssey G9) into two halves, each with its own 2x2 snap quadrants — a standalone, FancyZones-style window snapper without the rest of PowerToys.

## Usage
- **Drag** a window by its title bar and hold **Shift**: the 8 zones appear. Drop on one to snap.
- Hold **Ctrl** too while dragging to stretch across several zones (e.g. a full half).
- **Ctrl+Win+Alt+1..8** snaps the active window to zone 1–8 (numbered left→right, top→bottom).
- **Ctrl+Win+Alt+Left / Right** snaps to the left / right half.
- Tray icon: Preview zones, Run at startup, Reload, Exit.

## Setup
1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Keep `SplitSnap.ico` next to the script and double-click `SplitSnap.ahk`.
3. Optional: compile to a standalone `.exe` with Ahk2Exe (installed with AutoHotkey); the icon is built in automatically.

Settings (grid size, gap, colors, modifier keys) are at the top of the script.

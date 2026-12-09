<p align="center">
  <img src="docs/icon.png" width="128" alt="Split Snap icon">
</p>

<h1 align="center">Split Snap</h1>

<p align="center">
  A tiny window snapper that splits an ultrawide monitor down the middle,<br>
  giving <b>each half its own snap quadrants</b>.
</p>

---

Windows' built-in Snap treats a 49" super-ultrawide like the **Samsung Odyssey G9** as one giant screen, so its quadrants come out absurdly wide. Split Snap treats it like two monitors side by side instead:

```
┌───────────┬───────────┐   ┌───────────┬───────────┐
│     1     │     2     │   │     3     │     4     │
├───────────┼───────────┤   ├───────────┼───────────┤
│     5     │     6     │   │     7     │     8     │
└───────────┴───────────┘   └───────────┴───────────┘
        left half                   right half
```

It's a single AutoHotkey v2 script (about 300 lines) that works much like PowerToys FancyZones, without installing the rest of PowerToys.

## Features

- **Drag to snap:** hold **Shift** while dragging a window to show the zones, then drop it on one.
- **Span zones:** hold **Ctrl** too while dragging to stretch a window across several zones, such as a whole half, a wide top strip or the middle two columns.
- **Keyboard shortcuts** to snap the active window without the mouse.
- **Pixel-exact placement:** it allows for Windows 10/11's invisible window borders, so the gaps between windows come out even.
- **DPI aware:** it works at any Windows display scaling.
- **Leaves other monitors alone:** zones only appear on screens wide enough to need them.
- **Tray icon** with a zone preview and a **Run at startup** toggle.

## Installation

1. Install **[AutoHotkey v2](https://www.autohotkey.com/)**.
2. Download `SplitSnap.ahk` and `SplitSnap.ico` into the same folder.
3. Double-click `SplitSnap.ahk`. The icon appears in your system tray.
4. *(Optional)* Right-click the tray icon → **Run at startup**.

### Standalone .exe (optional)

To run it without AutoHotkey installed, compile it:

1. Open **Ahk2Exe** (Start menu → AutoHotkey → Convert .ahk to .exe).
2. Choose `SplitSnap.ahk` as the source and click **Convert**.

The icon is built into the `.exe` automatically.

## Usage

### Mouse

| Action | Result |
|---|---|
| Drag a window + hold **Shift** | Zones appear. Drop on one to snap. |
| Drag + hold **Shift + Ctrl** | Stretch across every zone between where you pressed Ctrl and the cursor. |
| Let go of **Shift** before dropping | Cancels; the window lands normally. |

### Keyboard

| Shortcut | Snaps the active window to |
|---|---|
| `Ctrl` + `Win` + `Alt` + `1`–`8` | Zone 1–8 (numbered left to right, top row first; see the diagram above) |
| `Ctrl` + `Win` + `Alt` + `←` | Left half |
| `Ctrl` + `Win` + `Alt` + `→` | Right half |

Keyboard snaps go to the ultrawide even if the window is currently on another monitor.

### Tray menu

- **Preview zones:** shows the zones for a few seconds (double-clicking the tray icon does the same).
- **Run at startup:** adds or removes a shortcut in your Startup folder.
- **Reload** / **Exit**

## Configuration

Edit the settings block at the top of `SplitSnap.ahk`, then use **Reload** from the tray menu.

| Setting | Default | What it does |
|---|---|---|
| `COLS`, `ROWS` | `4`, `2` | Grid size. 4×2 gives 2×2 quadrants per half. Try `6`, `2` for three columns per half. |
| `GAP` | `8` | Pixels between snapped windows and the screen edges. `0` for none. |
| `MIN_ASPECT` | `2.0` | Only monitors at least this wide relative to their height get zones (the G9 is about 3.56). Set it to `0` to use every monitor. |
| `DRAG_MOD` | `"Shift"` | Key to hold while dragging to show the zones. Set it to `""` to show them on every drag. |
| `SPAN_MOD` | `"Ctrl"` | Key that stretches the snap across zones. |
| `ZONE_COLOR`, `HILITE_COLOR` | blue / orange | Overlay colours (hex). |

## Known limitations

- **Windows running as administrator** (Task Manager, some installers) can't be moved by a normal-privilege script. Run Split Snap as administrator if you need them to snap.
- Some apps limit their own minimum window size and may not shrink all the way into a small zone.
- Windows' own Snap still works alongside Split Snap. Dragging to the very edge of the screen without holding Shift triggers the Windows version.

## How it works

Split Snap listens for the system-wide `EVENT_SYSTEM_MOVESIZESTART` and `EVENT_SYSTEM_MOVESIZEEND` events (via `SetWinEventHook`), the same hooks FancyZones relies on. While a window is being dragged with Shift held, it draws a click-through, semi-transparent overlay of the zones on the monitor under the cursor. When you drop the window, it moves it into the selected zone, using `DwmGetWindowAttribute(DWMWA_EXTENDED_FRAME_BOUNDS)` to cancel out the invisible resize borders.

#Requires AutoHotkey v2.0
#SingleInstance Force
Persistent
;@Ahk2Exe-SetMainIcon SplitSnap.ico
;@Ahk2Exe-SetDescription Split Snap
if !A_IsCompiled && FileExist(A_ScriptDir "\SplitSnap.ico")
    TraySetIcon(A_ScriptDir "\SplitSnap.ico")

; =====================================================================
;  Split Snap: splits an ultrawide (e.g. Odyssey G9) into two halves,
;  each with its own 2x2 quadrants. A 4x2 grid = 8 zones.
;
;  DRAG:     drag a window by its title bar and hold Shift -> zones appear.
;            Drop on a zone to snap. Hold Ctrl as well to stretch across
;            several zones (e.g. a full half, or a wide top strip).
;  KEYBOARD: Ctrl+Win+Alt + 1..8      snap active window to zone 1..8
;            Ctrl+Win+Alt + Left/Right snap to the left/right half
;  TRAY:     right-click the tray icon for Preview zones / Run at startup / Exit
; =====================================================================

; ----------------------------- Settings ------------------------------
global COLS := 4                 ; 4 columns x 2 rows = 2x2 quadrants per half
global ROWS := 2
global GAP := 8                  ; pixels between snapped windows (0 = none)
global MIN_ASPECT := 2.0         ; only zone monitors at least this wide (G9 is ~3.56). 0 = all monitors
global DRAG_MOD := "Shift"       ; key to hold while dragging to show zones ("" = always show)
global SPAN_MOD := "Ctrl"        ; hold too, to stretch across zones
global ZONE_COLOR := "2D6CDF"
global HILITE_COLOR := "F0A030"
; ---------------------------------------------------------------------

; Work in real pixels on every monitor, regardless of Windows scaling.
DllCall("SetThreadDpiAwarenessContext", "ptr", -4, "ptr")
CoordMode "Mouse", "Screen"

global drag := ""          ; state of the current window drag
global overlay := []       ; zone overlay windows
global overlayMon := 0
global lastHi := ""
global StartupLnk := A_Startup "\Split Snap.lnk"

; --- Watch every window move/resize system-wide (same hook FancyZones uses)
global hookCb := CallbackCreate(OnMoveSize, , 7)
global hHook := DllCall("SetWinEventHook"
    , "uint", 0x000A          ; EVENT_SYSTEM_MOVESIZESTART
    , "uint", 0x000B          ; EVENT_SYSTEM_MOVESIZEEND
    , "ptr", 0, "ptr", hookCb, "uint", 0, "uint", 0
    , "uint", 0, "ptr")       ; WINEVENT_OUTOFCONTEXT
OnExit((*) => DllCall("UnhookWinEvent", "ptr", hHook))

; --- Keyboard shortcuts
Loop Min(COLS * ROWS, 9) {
    i := A_Index - 1
    c := Mod(i, COLS), r := i // COLS
    Hotkey("^#!" A_Index, SnapActive.Bind(c, r, c, r))
}
half := COLS // 2
Hotkey("^#!Left",  SnapActive.Bind(0, 0, half - 1, ROWS - 1))
Hotkey("^#!Right", SnapActive.Bind(half, 0, COLS - 1, ROWS - 1))

; --- Tray menu
A_IconTip := "Split Snap"
A_TrayMenu.Delete()
A_TrayMenu.Add("Preview zones", PreviewZones)
A_TrayMenu.Add("Run at startup", ToggleStartup)
if FileExist(StartupLnk)
    A_TrayMenu.Check("Run at startup")
A_TrayMenu.Add()
A_TrayMenu.Add("Reload", (*) => Reload())
A_TrayMenu.Add("Exit", (*) => ExitApp())
A_TrayMenu.Default := "Preview zones"

; =====================================================================

OnMoveSize(hHk, event, hwnd, idObj, idChild, thread, time) {
    global drag
    if idObj != 0
        return
    if event = 0x000A {                                  ; drag started
        ; Ignore resizes: ask the window what part of it is under the cursor.
        MouseGetPos(&mx, &my)
        lp := ((my & 0xFFFF) << 16) | (mx & 0xFFFF)
        hit := 0
        DllCall("SendMessageTimeout", "ptr", hwnd, "uint", 0x84, "ptr", 0, "ptr", lp
            , "uint", 2, "uint", 50, "ptr*", &hit)
        if hit >= 10 && hit <= 17                        ; a border -> resizing
            return
        drag := {hwnd: hwnd, sel: "", anchor: ""}
        SetTimer(DragTick, 15)
    } else {                                             ; drag ended
        SetTimer(DragTick, 0)
        if IsObject(drag) && drag.hwnd = hwnd && IsObject(drag.sel) {
            sel := drag.sel
            SetTimer(() => SnapTo(hwnd, sel), -30)       ; let Windows finish first
        }
        drag := ""
        HideOverlay()
    }
}

DragTick() {
    global drag
    if !IsObject(drag)
        return
    if !(DRAG_MOD = "" || GetKeyState(DRAG_MOD, "P")) {
        HideOverlay()
        drag.sel := "", drag.anchor := ""
        return
    }
    MouseGetPos(&x, &y)
    mon := MonitorAt(x, y)
    if !mon || !Eligible(mon) {
        HideOverlay()
        drag.sel := "", drag.anchor := ""
        return
    }
    ShowOverlay(mon)
    cell := CellAt(mon, x, y)
    if GetKeyState(SPAN_MOD, "P") {
        if !IsObject(drag.anchor) || drag.anchor.mon != mon
            drag.anchor := cell
        a := drag.anchor
        sel := {mon: mon, c1: Min(a.c, cell.c), r1: Min(a.r, cell.r)
                        , c2: Max(a.c, cell.c), r2: Max(a.r, cell.r)}
    } else {
        drag.anchor := ""
        sel := {mon: mon, c1: cell.c, r1: cell.r, c2: cell.c, r2: cell.r}
    }
    drag.sel := sel
    Highlight(sel)
}

; ---------------------------- Snapping -------------------------------

SnapActive(c1, r1, c2, r2, *) {
    hwnd := WinExist("A")
    if !hwnd
        return
    cls := WinGetClass(hwnd)
    if cls = "Progman" || cls = "WorkerW" || cls = "Shell_TrayWnd"
        return
    mon := TargetMonitor(hwnd)
    if mon
        SnapTo(hwnd, {mon: mon, c1: c1, r1: r1, c2: c2, r2: r2})
}

SnapTo(hwnd, sel) {
    if !WinExist(hwnd)
        return
    try {
        if WinGetMinMax(hwnd) != 0
            WinRestore(hwnd)
        rc := ZoneRect(sel.mon, sel.c1, sel.r1, sel.c2, sel.r2)
        b := FrameBorders(hwnd)
        WinMove(rc.x - b.l, rc.y - b.t, rc.w + b.l + b.r, rc.h + b.t + b.b, hwnd)
    }
}

; Windows 10/11 windows have invisible resize borders; measure them so
; the visible edges land exactly on the zone.
FrameBorders(hwnd) {
    WinGetPos(&wx, &wy, &ww, &wh, hwnd)
    rect := Buffer(16, 0)
    if DllCall("dwmapi\DwmGetWindowAttribute", "ptr", hwnd, "uint", 9, "ptr", rect, "uint", 16) != 0
        return {l: 0, t: 0, r: 0, b: 0}
    fl := NumGet(rect, 0, "int"), ft := NumGet(rect, 4, "int")
    fr := NumGet(rect, 8, "int"), fb := NumGet(rect, 12, "int")
    return {l: fl - wx, t: ft - wy, r: (wx + ww) - fr, b: (wy + wh) - fb}
}

; ---------------------------- Geometry -------------------------------

ZoneRect(mon, c1, r1, c2, r2) {
    MonitorGetWorkArea(mon, &L, &T, &R, &B)
    W := R - L, H := B - T, h2 := GAP // 2
    x1 := L + Round(c1 * W / COLS)       + (c1 = 0        ? GAP : h2)
    x2 := L + Round((c2 + 1) * W / COLS) - (c2 = COLS - 1 ? GAP : h2)
    y1 := T + Round(r1 * H / ROWS)       + (r1 = 0        ? GAP : h2)
    y2 := T + Round((r2 + 1) * H / ROWS) - (r2 = ROWS - 1 ? GAP : h2)
    return {x: x1, y: y1, w: x2 - x1, h: y2 - y1}
}

CellAt(mon, x, y) {
    MonitorGetWorkArea(mon, &L, &T, &R, &B)
    c := Floor((x - L) * COLS / (R - L))
    r := Floor((y - T) * ROWS / (B - T))
    return {mon: mon, c: Max(0, Min(COLS - 1, c)), r: Max(0, Min(ROWS - 1, r))}
}

MonitorAt(x, y) {
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &L, &T, &R, &B)
        if x >= L && x < R && y >= T && y < B
            return A_Index
    }
    return 0
}

Eligible(mon) {
    MonitorGet(mon, &L, &T, &R, &B)
    return (R - L) / (B - T) >= MIN_ASPECT
}

TargetMonitor(hwnd) {
    WinGetPos(&x, &y, &w, &h, hwnd)
    m := MonitorAt(x + w // 2, y + h // 2)
    if m && Eligible(m)
        return m
    Loop MonitorGetCount()                 ; otherwise send it to the ultrawide
        if Eligible(A_Index)
            return A_Index
    return 0
}

; ---------------------------- Overlay --------------------------------

ShowOverlay(mon) {
    global overlay, overlayMon
    if overlayMon = mon
        return
    HideOverlay()
    Loop ROWS {
        r := A_Index - 1
        Loop COLS {
            c := A_Index - 1
            rc := ZoneRect(mon, c, r, c, r)
            g := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20 -DPIScale")
            g.BackColor := ZONE_COLOR
            g.SetFont("s32 bold cFFFFFF", "Segoe UI")
            g.AddText("x0 y0 w" rc.w " h" rc.h " Center BackgroundTrans +0x200", r * COLS + c + 1)
            WinSetTransparent(100, g.Hwnd)
            g.Show("NA x" rc.x " y" rc.y " w" rc.w " h" rc.h)
            overlay.Push(g)
        }
    }
    overlayMon := mon
}

Highlight(sel) {
    global lastHi
    key := sel.c1 "," sel.r1 "," sel.c2 "," sel.r2
    if key = lastHi
        return
    lastHi := key
    for i, g in overlay {
        c := Mod(i - 1, COLS), r := (i - 1) // COLS
        on := c >= sel.c1 && c <= sel.c2 && r >= sel.r1 && r <= sel.r2
        g.BackColor := on ? HILITE_COLOR : ZONE_COLOR
        WinSetTransparent(on ? 170 : 100, g.Hwnd)
    }
}

HideOverlay(*) {
    global overlay, overlayMon, lastHi
    for g in overlay
        g.Destroy()
    overlay := [], overlayMon := 0, lastHi := ""
}

; ----------------------------- Tray ----------------------------------

PreviewZones(*) {
    if IsObject(drag)
        return
    Loop MonitorGetCount() {
        if Eligible(A_Index) {
            ShowOverlay(A_Index)
            SetTimer(HideOverlay, -2500)
            return
        }
    }
    MsgBox("No monitor is wide enough (MIN_ASPECT = " MIN_ASPECT ").", "Split Snap")
}

ToggleStartup(name, *) {
    if FileExist(StartupLnk) {
        FileDelete(StartupLnk)
        A_TrayMenu.Uncheck(name)
    } else {
        FileCreateShortcut(A_ScriptFullPath, StartupLnk, A_ScriptDir)
        A_TrayMenu.Check(name)
    }
}

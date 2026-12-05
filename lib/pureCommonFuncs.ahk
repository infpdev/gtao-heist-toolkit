/**
 * @description Displays a debug message box if the global debug variable is set to true.
 * @param {string} msg - The message to display in the debug message box.
 * @param {string} title - The title of the debug message box.
 * @param {number} options - The options for the debug message box.
 */
DebugMsgBox(msg, title := "Debug Message", options := 64 | 0x1000) {
    if (IsSet(debug) && debug) {
        MsgBox msg, title, options
        if (IsSet(FocusGtaIfRunning)) {
            FocusGtaIfRunning()
        }
    }
}

/**
 * @description Calculate text width and show tooltip centered on screen or at specified Y coordinate
 * @param {string} text - The tooltip text to display
 * @param {number} [id=10] - Tooltip ID for managing multiple tooltips (must be 1-20)
 * @param {number} [y=0] - Y coordinate (0 = top of screen, custom value = center at that Y)
 * @returns {void}
 * @example
 * ShowCenteredToolTip("Build complete!", 1, 20)
 */
ShowCenteredToolTip(text, id := 10, y := 0) {
    centerX := GetCenterXForText(text)
    centerY := y > 0 ? y : 0

    CustomTooltip(text, centerX, centerY, id)
}

; Shows a centered tooltip with a specific y-offset respecting the NoSave tooltip
ShowCenteredNoSaveTooltip(text, id := 10, y := 0) {
    static noSaveOffset := 0
    global noSave, noSaveTooltip, wipeOutCheckRequired

    if (!IsSet(noSave) || !IsSet(noSaveTooltip) || !IsSet(wipeOutCheckRequired))
        return

    noSaveOffset := ((noSave || wipeOutCheckRequired) && noSaveTooltip) ? 40 : 0

    ShowCenteredToolTip(text, id, y + noSaveOffset)
}

GetCenterXForText(text) {
    hdc := DllCall("GetDC", "ptr", 0)
    hfont := DllCall("GetStockObject", "int", 0) ; DEFAULT_GUI_FONT
    DllCall("SelectObject", "ptr", hdc, "ptr", hfont)

    size := Buffer(8)
    maxWidth := 0

    for line in StrSplit(text, "`n") {
        DllCall(
            "GetTextExtentPoint32",
            "ptr", hdc,
            "str", line,
            "int", StrLen(line),
            "ptr", size
        )

        width := NumGet(size, 0, "int")
        if (width > maxWidth)
            maxWidth := width
    }

    DllCall("ReleaseDC", "ptr", 0, "ptr", hdc)

    return (A_ScreenWidth // 2) - 0.9 * (maxWidth // 2)
}

ShowVerticallyCenteredToolTip(text, id := 10, x := "") {
    hdc := DllCall("GetDC", "ptr", 0)

    ; DEFAULT_GUI_FONT
    hfont := DllCall("GetStockObject", "int", 0)
    DllCall("SelectObject", "ptr", hdc, "ptr", hfont)

    ; Get font height
    tm := Buffer(60, 0) ; TEXTMETRIC
    DllCall("GetTextMetrics", "ptr", hdc, "ptr", tm)
    lineHeight := NumGet(tm, 0, "int") ; tmHeight

    lineCount := StrSplit(text, "`n").Length
    height := lineHeight * lineCount

    DllCall("ReleaseDC", "ptr", 0, "ptr", hdc)

    centerX := (x != "") ? x : 0
    centerY := (A_ScreenHeight // 2) - (height // 2)

    ToolTip(text, centerX, centerY, id)
}

/**
 * @description Make all tooltip windows click-through (transparent to mouse) and optionally adjusts opacity
 * @param {boolean} isIdle - If true, reduces opacity to 180 for idle state; otherwise uses provided opacity
 * @param {number} [opacity=230] - Opacity value (0-255), clamped automatically
 * @returns {void}
 * @note Applied globally to all tooltips_class32 windows owned by the process
 * @example
 * MakeAllToolTipsClickThrough(false, 200)  ; Make tooltips click-through at 200 opacity
 */
MakeAllToolTipsClickThrough(isIdle, opacity := 230) {
    alpha := Integer(opacity) ? opacity : 255
    alpha := Max(0, Min(255, alpha))

    if (isIdle)
        alpha := 180

    hwnd := 0
    while (hwnd := DllCall("FindWindowEx", "ptr", 0, "ptr", hwnd, "str", "tooltips_class32", "ptr", 0, "ptr")) {
        exStyle := DllCall("GetWindowLongPtr", "ptr", hwnd, "int", -20, "ptr")
        exStyle |= 0x20 | 0x80000
        DllCall("SetWindowLongPtr", "ptr", hwnd, "int", -20, "ptr", exStyle)
        DllCall("SetLayeredWindowAttributes", "ptr", hwnd, "uint", 0, "uchar", alpha, "uint", 0x2)
    }
}

MakeGuiClickThroughAndTransparentAndRounded(guiHwnd, opacity := 200, shouldRound := false) {
    alpha := Integer(opacity) ? opacity : 255
    alpha := Max(0, Min(255, alpha))

    exStyle := DllCall("GetWindowLongPtr", "ptr", guiHwnd, "int", -20, "ptr")
    exStyle |= 0x20 | 0x80000
    DllCall("SetWindowLongPtr", "ptr", guiHwnd, "int", -20, "ptr", exStyle)
    DllCall("SetLayeredWindowAttributes", "ptr", guiHwnd, "uint", 0, "uchar", alpha, "uint", 0x2)

    if (shouldRound) {
        cornerPreference := 2
        DllCall(
            "dwmapi\DwmSetWindowAttribute",
            "Ptr", guiHwnd,
            "Int", 33,
            "Int*", cornerPreference,
            "Int", 4
        )
    }

}

global GTA_ENHANCED_EXE := "ahk_exe GTA5_Enhanced.exe"
global GTA_LEGACY_EXE := "ahk_exe GTA5.exe"
global wasGtaFocused := false

getGtaHwnd() {
    static gtaMatchers := [
        GTA_ENHANCED_EXE,
        "ahk_exe GTA5_Enhanced",
        GTA_LEGACY_EXE,
    ]

    for matcher in gtaMatchers {
        hwnd := WinExist(matcher)
        if hwnd {
            return hwnd
        }
    }

    return 0
}

; Returns the type of GTA instance currently running
; Returns "ENHANCED" for GTA5_Enhanced.exe, "LEGACY" for GTA5.exe, or 0 if neither is running.
getGtaType() {
    if WinExist(GTA_LEGACY_EXE)
        return "LEGACY"
    if WinExist(GTA_ENHANCED_EXE)
        return "ENHANCED"
    return 0
}

; getGtaType() {
;     if WinExist(GTA_LEGACY_EXE)
;         return "LEGACY"
;     if WinExist(GTA_ENHANCED_EXE)
;         return "LEGACY"
;     return 0
; }

; Checks if GTA or the script's GUI is currently focused,
; used to prevent sending inputs when the user is actively using another window.
; When strict is true, the debug override is ignored to ensure accurate focus checks during testing.
isGtaFocused(excludeGui := false, strict := false) {
    global guiApp, debug, wasGtaFocused

    if (!IsSet(guiApp)) {
        return isGtaFocusedStandalone(true, strict)
    }

    gtaFocused := (WinActive(GTA_LEGACY_EXE) || WinActive(GTA_ENHANCED_EXE))
    wasGtaFocused := gtaFocused
    linientIsFocused := gtaFocused || (debug && !strict) || (excludeGui ? false : WinActive("ahk_id " guiApp.Hwnd))

    return linientIsFocused
}

isGtaFocusedStandalone(excludeGui := true, strict := false) {
    global debug, wasGtaFocused

    if (!IsSet(debug)) {
        debug := false
    }

    gtaFocused := (WinActive(GTA_LEGACY_EXE) || WinActive(GTA_ENHANCED_EXE))
    wasGtaFocused := gtaFocused
    linientIsFocused := gtaFocused || (debug && !strict)

    return linientIsFocused
}

/**
 * @returns {boolean} - Returns true if GTA is running, false otherwise.
 */
isGtaRunning() {
    return getGtaHwnd() != 0
}

/**
 * Checks if GTA is focused to avoid usage of scripts when GTA is not focused
 * @param checkOnly - If true, only checks if GTA is focused without toggling scripts or showing warnings
 * @param noSaveCaliberating - If true, indicates that NoSave+ is currently calibrating
 * @returns {boolean} - Returns true if GTA is not focused, false otherwise
 */
cannotUseScriptsWhenGtaNotFocused(checkOnly := false, scriptsEnabled := true, noSaveCaliberating := false) {
    static showedWarning := false

    if (noSaveCaliberating) {
        ShowCenteredToolTip "Solver Hotkeys Inactive [NoSave+ Calibrating]", 1
        SetTimer(() => ToolTip(), -5000)
        return true
    }

    if (!isGtaFocused()) {

        if (!checkOnly && IsSet(ToggleScriptsEnabled)) {
            if (IsSet(scriptsEnabled) && scriptsEnabled) {
                ToggleScriptsEnabled()
            }
        }

        if (!checkOnly && !showedWarning) {
            ShowCenteredNoSaveTooltip "Solver Hotkeys Inactive [GTA Not Focused]", 1
            showedWarning := true
            SetTimer () => ToolTip(), -5000
        }

        return true
    } else {
        showedWarning := false
        return false
    }
}

/**
 * @description Focuses GTA if it is running, with an optional delay to allow for other operations to complete.
 * @param {boolean} [shouldDelay=false] - If true, delays the focus operation by 100ms.
 * @returns {void}
 */
FocusGtaIfRunning(shouldDelay := false) {
    if (shouldDelay) {
        SetTimer(() => DelayedFocusHelper(), -100)
    } else {
        DelayedFocusHelper()
    }
}

DelayedFocusHelper() {
    if (hwnd := getGtaHwnd()) {
        try {
            WinActivate "ahk_id " hwnd
            WinWaitActive "ahk_id " hwnd, , 2
        }
    }
}

; Sets a variable to a value only if it is not already set, preventing overwriting existing values.
SafeSetVar(&var, value) {
    if !IsSet(var) {
        var := value
        return true
    }
    return false
}

/**
 * @description Converts canonical hotkey to readable UI label
 * @param {string} canonical - Canonical hotkey format
 * @returns {string} Display-friendly format (e.g., "Ctrl+Shift+A")
 */
CanonicalToDisplay(canonical) {
    canonical := Trim(canonical)
    if (canonical = "")
        return ""

    mods := ""
    idx := 1
    while (idx <= StrLen(canonical)) {
        ch := SubStr(canonical, idx, 1)
        if (ch = "^") {
            mods .= "Ctrl+"
            idx++
            continue
        }
        if (ch = "+") {
            mods .= "Shift+"
            idx++
            continue
        }
        if (ch = "!") {
            mods .= "Alt+"
            idx++
            continue
        }
        break
    }

    keyPart := SubStr(canonical, idx)
    if (keyPart = "")
        return mods != "" ? SubStr(mods, 1, -1) : ""

    if RegExMatch(keyPart, "^vk([0-9A-Fa-f]{2})sc[0-9A-Fa-f]{3}", &match) {
        vkStr := "vk" match[1]
        keyName := StrTitle(GetKeyName(vkStr))
        if (keyName != "")
            return mods keyName
    }

    keyPart := StrTitle(keyPart)
    if RegExMatch(keyPart, "i)^(LButton|RButton|MButton|XButton1|XButton2|WheelUp|WheelDown|WheelLeft|WheelRight)$"
    ) {
        return mods keyPart
    }

    return mods keyPart
}

/**
 * @description Reads one anchor section from cache and returns either coordinates object or 0 sentinel.
 * @param {string} cacheFile - Full path to cache ini file.
 * @param {string} section - INI section name (fingerprint/keypad/rubio).
 * @returns {object|number} Object {x, y} for valid values, otherwise 0.
 */
ReadCachedAnchor(cacheFile, section) {
    try {
        x := Trim(IniRead(cacheFile, section, "x", 0))
        y := Trim(IniRead(cacheFile, section, "y", 0))
        if (x = "" || y = "")
            return 0

        xVal := Integer(x)
        yVal := Integer(y)
        if (xVal <= 0 || yVal <= 0)
            return 0

        return { x: xVal, y: yVal }
    } catch {
        return 0
    }
}

/**
 * @description Writes one anchor cache entry as x/y values, or zeros when anchor is invalid.
 * @param {string} cacheFile - Full path to cache ini file.
 * @param {string} section - INI section name (fingerprint/keypad/rubio).
 * @param {object|number} anchor - Anchor object with x/y or falsy/0 to reset values.
 * @returns {void}
 */
WriteCachedAnchor(cacheFile, section, anchor) {
    try {
        if (IsObject(anchor) && anchor.HasOwnProp("x") && anchor.HasOwnProp("y") && anchor.x && anchor.y) {
            IniWrite(anchor.x, cacheFile, section, "x")
            IniWrite(anchor.y, cacheFile, section, "y")
        } else {
            IniWrite(0, cacheFile, section, "x")
            IniWrite(0, cacheFile, section, "y")
        }
    } catch {
    }
}

DirGetParent(path, isNoSaveStandalone := false) {

    if (isNoSaveStandalone)
        return path

    currentPath := path
    loop 10 {
        SplitPath currentPath, , &parentPath

        ; Find the app root by known markers.
        if (HasVaultOpsMarkers(currentPath)) {
            return currentPath
        }

        if (!parentPath || parentPath = currentPath) {
            SplitPath path, , &parent1
            SplitPath parent1, , &parent2
            return parent2 ? parent2 : path
        }
        currentPath := parentPath
    }
    SplitPath path, , &parent1
    SplitPath parent1, , &parent2
    return parent2 ? parent2 : path
}

; Checks if the given base path contains any of the known VaultOps markers (executable or resolution folders).
; Returns true if any marker is found, false otherwise.
HasVaultOpsMarkers(basePath) {
    hasExe := FileExist(basePath "\vaultOps.exe") != ""
    has1920 := InStr(FileExist(basePath "\1920x1080"), "D")
    has1600 := InStr(FileExist(basePath "\1600x900"), "D")
    has1366 := InStr(FileExist(basePath "\1366x768"), "D")
    return hasExe || has1920 || has1600 || has1366
}

CustomTooltip(text := '', x := 0, y := 0, id := 1) {
    static tooltipHeight := 0
    global toolTipPos, tooltipYOffset, toolTipPos
    if (text = '') {
        if (id != 1)
            ToolTip("", x, y, id)
        else
            ToolTip()
        return
    }

    if (IsSet(tooltipYOffset) && IsSet(toolTipPos)) {
        y += tooltipYOffset
        if (toolTipPos == 2 || toolTipPos == 5) {
            y -= (tooltipHeight > 0 ? tooltipHeight : 100) // 2
        }

        y := Max(0, Min(A_ScreenHeight - 1, y))
    }

    hwnd := ToolTip(text, x, y, id)
    SetTimer(() => setCustomHeight(), -1)

    setCustomHeight() {
        try WinGetPos(, , , &height, "ahk_id " hwnd)
        try tooltipHeight := height
    }
}

ClearToolTip(id := 1, delay := 0) {

    if (delay) {
        SetTimer(() => ToolTip("", , , id), -delay)
        return
    }

    if (id != 1)
        ToolTip("", 0, 0, id)
    else
        ToolTip()
}

getToolTipPos(pos) {
    x := 0
    y := 0
    switch pos {
        case 1:
            x := 0
            y := 0
        case 2:
            x := 0
            y := A_ScreenHeight // 2
        case 3:
            x := 0
            y := A_ScreenHeight
        case 4:
            x := A_ScreenWidth - 1
            y := 0
        case 5:
            x := A_ScreenWidth - 1
            y := A_ScreenHeight // 2
        case 6:
            x := A_ScreenWidth - 1
            y := A_ScreenHeight - 1
    }
    return { x: x, y: y }
}

FocusOrOpenFolder(folderPath) {
    folderPath := RTrim(folderPath, "\")

    shell := ComObject("Shell.Application")

    for window in shell.Windows {
        try {
            if (window.Document.Folder.Self.Path = folderPath) {
                hwnd := window.HWND

                if WinExist("ahk_id " hwnd) {
                    WinActivate
                    return true
                }
            }
        }
    }

    ; Not already open
    Run('explorer.exe "' folderPath '"')
    return false
}

; ======= Get DPI scaling factor =======
GetDpiScale() {
    static dpiScale := 1.0

    ; Try to get the DPI for the primary monitor
    try {
        ; Get DPI for primary monitor
        hdc := DllCall("GetDC", "Ptr", 0, "Ptr")
        dpiX := DllCall("GetDeviceCaps", "Ptr", hdc, "Int", 88, "Int")  ; LOGPIXELSX
        DllCall("ReleaseDC", "Ptr", 0, "Ptr", hdc)
        dpiScale := dpiX / 96
    } catch {
        ; Fallback to A_ScreenDPI if available
        if (A_ScreenDPI != "") {
            dpiScale := A_ScreenDPI / 96
        }
    }

    return dpiScale
}

; ====== Get scaled font size based on DPI ======
GetScaledFontSize(baseSize := 11) {
    dpiScale := GetDpiScale()
    scaledSize := Round(baseSize / dpiScale)
    return scaledSize
}

GetFontSizeBasedOnScreenHeight() {
    screenHeight := A_ScreenHeight
    size := A_ScreenHeight / 100
    size := Floor(size)
    size := Max(10, Min(size, 20))
    return size
}

; ====== Array manipulation functions ======

; Converts a CSV string to an array of integers
CsvToArray(csv) {
    arr := []

    if (csv = "")
        return arr

    for _, value in StrSplit(csv, ",")
        arr.Push(Integer(Trim(value)))

    return arr
}

; Converts an array of integers to a CSV string
ArrayToCsv(arr) {
    result := ""

    for _, value in arr
        result .= (result = "" ? "" : ",") . value

    return result
}

; Converts a CSV string to a map, for reading from INI files
CsvToMap(csv) {
    convertedMap := Map()

    if (csv = "")
        return convertedMap

    for _, pair in StrSplit(csv, ",") {
        keyValue := StrSplit(pair, ":")

        if (keyValue.Length = 2) {
            key := Integer(Trim(keyValue[1]))
            value := Trim(keyValue[2])
            convertedMap[key] := value
        }
    }

    return convertedMap
}

; Converts a map to a CSV string, for writing to INI files
MapToCsv(map) {
    result := ""

    for key, _ in map
        result .= (result = "" ? "" : ",") . key

    return result
}

; Compares two arrays for equality, returns true if they are equal, false otherwise
ArraysEqual(a, b) {
    if (a.Length != b.Length)
        return false

    for i, value in a {
        if (value != b[i])
            return false
    }

    return true
}

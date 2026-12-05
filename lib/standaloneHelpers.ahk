#Include initHotkeys.ahk
#Include updateCheck.ahk
#Include commonFuncs.ahk
#Include commonNoSaveFuncs.ahk
#Include scripts\NoSave.ahk
#Include sharedCanonicalHelpers.ahk
#Include ahk2py_socket.ahk

SendMode("Event")
SetWorkingDir A_ScriptDir
CoordMode "ToolTip", "Screen"
CoordMode "Mouse", "Screen"
CoordMode "Pixel", "Screen"
#SingleInstance Force
SetTitleMatchMode 2
SetControlDelay 1
SetWinDelay 0
SetMouseDelay -1
SetBatchLines := -1

global scrW := A_ScreenWidth, scrH := A_ScreenHeight
global hackMode := "idle", hackInProgress := false, wipeOutCheckRequired := false
global fingerprintMode := true, debug := !A_IsCompiled
global heist := DCH_OR_KORTZ
global engine := OPENCV_ENGINE
global NoSavePlus := false ; Disable NoSave+ in standalone mode by default

global cachedFingerprintAnchor := 0, cachedKeypadAnchor := 0, cachedRubioAnchor := 0

global readableNoSaveKey := CanonicalToDisplay(noSaveKey)
global readableManualKey := CanonicalToDisplay(manualKey)
global readableAutoHackKey := CanonicalToDisplay(autoHackKey)
global readableResetKey := CanonicalToDisplay(resetKey)
global readableTerminateKey := CanonicalToDisplay(terminateKey)

FocusGtaIfRunning()

; Register hotkeys with error handling.
try {
    Hotkey "~*" CanonicalToRegistration(noSaveKey), ToggleNoSaveStatus
} catch {
    MsgBox "Failed to register NoSave hotkey. Please check your settings.", "Hotkey Registration Failed", 48
}
try {
    Hotkey "~*" CanonicalToRegistration(resetKey), resetSolver
} catch {
    MsgBox "Failed to register Reset hotkey. Please check your settings.", "Hotkey Registration Failed", 48
}
try {
    Hotkey "~*" CanonicalToRegistration(terminateKey), ExitScript
} catch {
    MsgBox "Failed to register Terminate hotkey. Please check your settings.", "Hotkey Registration Failed", 48
}
try {
    if (debug) {
        Hotkey("F2 Up", (*) => Reload(), "On")
        Hotkey("F3 Up", (*) => ExitApp(), "On")
    }
} catch {
    MsgBox "Failed to register debug hotkeys. Please check your settings.", "Hotkey Registration Failed", 48
}

LoadCache()
initPython()

SetTimer(() => (isFirewallEnabled()
InitNoSavePlus()), -100)

; --- Common Functions ---

standalone_switch_to_auto(*) {

    if (cannotUseScriptsWhenGtaNotFocused())
        return

    global hackMode := "auto"
    UpdateGlobalStatus(hackInProgress)
    heistinstance.switchToAuto()
}

standalone_switch_to_manual(*) {

    if (cannotUseScriptsWhenGtaNotFocused())
        return

    global hackMode := "manual"
    UpdateGlobalStatus(hackInProgress)
    heistinstance.SwitchToManual()
    return
}

/**
 * Destroys the current heist instance (if any) and creates a new one based on current settings.
 * Used for switching between fingerprint/keypad modes or heists.
 * 
 * Side effects: Updates global heistInstance.
 */
resetSolver(*) {
    global heistInstance, hackMode, hackInProgress := false

    if (cannotUseScriptsWhenGtaNotFocused())
        return

    hackMode := "idle"
    clearAllToolTips()

    CustomTooltip "Resetting script", scrW, 0, 20

    if (heistInstance) {
        try heistInstance.Destroy()
        heistInstance := ""
    }
    sleep 500
    CreateHeistInstance()
    UpdateGlobalStatus(false, , , , true)

}

ExitScript(*) {
    static showedWarning := false
    global isShuttingDown, wipeOutCheckRequired, calibInProgress

    if (isGtaRunning()) {
        if (!isGtaFocused(true, true)) {
            if (!showedWarning) {
                ShowCenteredToolTip "Exit hotkey Inactive [GTA Not Focused]", 1
                SetTimer(() => ToolTip(), -5000)
                showedWarning := true
            }
            return
        } else {
            if (wipeOutCheckRequired) {
                shouldExit := ShowExitWhileWipeoutStateWarning()
                if (!shouldExit)
                    return
            }
        }
    }

    if (calibInProgress) {
        shouldExit := ShowExitWhileCalibratingWarning()
        if (!shouldExit)
            return
    }

    if (IsObject(heistinstance))
        heistinstance.Destroy()

    isShuttingDown := true

    ExitApp
}

OnExit(OnExitCleanup)

OnExitCleanup(*) {
    global isShuttingDown := true
    ShowCenteredToolTip "Terminating " A_ScriptName, 15
    try SaveCache()
    try PersistSettingsToAppData()
    try StopPython()
}

ResetHackMode(*) {
    resetSolver()
}

/**
 * Updates the status tooltip with current hack state, mode, and hotkey info.
 * Called by heist instances to reflect changes in state.
 * 
 * @param {bool} isHacking - Whether a hack is currently in progress
 * @param {bool} isTimingOut - Whether a timeout is active (optional)
 * @param {int} timeoutProgress - Seconds remaining in timeout (optional)
 * 
 * Side effects: Updates tooltip and calls MakeAllToolTipsClickThrough().
 */
UpdateGlobalStatus(isHacking, isTimingOut := false, timeoutProgress := 0, caller := "", force := false, *) {
    static previousStatus := ""
    static unsupportedResolutionText := unsupportedResolution ? "(Unsupported resolution)`n" : ""

    pos := getToolTipPos(toolTipPos)
    x := pos.x
    y := pos.y

    global hackInProgress, readableNoSaveKey, readableManualKey, wipeOutCheckRequired,
        readableAutoHackKey, readableResetKey, readableTerminateKey, unsupportedResolution, calibInProgress

    if (calibInProgress) {
        ; MsgBox "Cailb true"
        CustomTooltip("NoSave+ Calibrating", x, y, 20)
        return
    }

    if (wipeOutCheckRequired) {
        noSaveText := "Press " readableNoSaveKey " to check heist wipeout status"
    } else
        noSaveText := "Press " readableNoSaveKey " to " (noSave ? "disable" : "enable") " NoSave"

    if (isTimingOut) {
        status := "Timeout in " timeoutProgress "s"
        CustomTooltip(status, x, y, 20)
        MakeAllToolTipsClickThrough(hackMode == "idle")
        return
    }

    if (hackMode == "idle") {
        if (heist == DCH_OR_KORTZ) {
            hackStatus := fingerprintMode ? "Fingerprint mode (idle)" : "Keypad mode (idle)"
        } else if (heist == CAYO_PERICO) {
            hackStatus := "El Rubio mode (idle)"
        } else {
            hackStatus := "Unknown mode (idle)"
        }
    } else {
        if (isHacking) {
            if (heist == CAYO_PERICO) {
                hackStatus := "El Rubio mode "
                hackStatus .= (hackMode == "manual") ? "(Manual)" : "(Hacking)"
                hackInProgress := true
            }
            else if (heist == DCH_OR_KORTZ) {
                hackStatus := (fingerprintMode ? "Fingerprint mode " : "Keypad mode ")
                hackStatus .= (hackMode == "manual") ? "(Manual)" : "(Hacking)"
                hackInProgress := true
            } else {
                hackStatus := "Unknown mode (hacking)"
            }
        } else {
            if (heist == CAYO_PERICO) {
                hackStatus := "El Rubio mode " (hackMode == "manual" ? "(Manual)" : "(Auto)")
            }
            else if (heist == DCH_OR_KORTZ) {
                hackStatus := "Waiting for " (fingerprintMode ? "fingerprint" : "keypad") " " ((hackMode ==
                    "manual") ?
                    "(Manual)" : "(Auto)")
                hackInProgress := false
            } else {
                hackStatus := "Unknown mode (waiting)"
            }
        }
    }
    indicator := "🟢 "

    keys := (hackMode == "manual" ? indicator : "") "Manual: " readableManualKey "`n" (hackMode == "auto" ? indicator :
        "") "Auto: " readableAutoHackKey "`nReset: " readableResetKey "`nTerminate: " readableTerminateKey

    aggregatedStatus := unsupportedResolutionText . hackStatus "`n" noSaveText "`n" keys

    if (force || aggregatedStatus != previousStatus) { ; Only update tooltip if status has changed to reduce flickering
        previousStatus := aggregatedStatus
        CustomTooltip(aggregatedStatus, x, y, 20)

        MakeAllToolTipsClickThrough(hackMode == "idle")
    }

}

; Callback for using the OpenCV engine, used by solvers to switch
; to OpenCV mode when AHK detection fails for more than 2 consecutive attempts.
UseOpenCVEngineCallback() {
    ToggleEngineMode("", "", OpenCV_ENGINE)
}

ToggleEngineMode(params := "", info := "", to := "") {
    global engine, iniFile, hackInProgress, heistinstance

    if (to == AHK_ENGINE) {
        engine := AHK_ENGINE
    } else if (to == OpenCV_ENGINE) {
        engine := OpenCV_ENGINE
    } else
        engine := !engine

    if (heistinstance && heistInstance != "") {
        heistInstance.setEngine(engine)
    }

    IniWrite(engine, iniFile, "Options", "Engine")
    UpdateGlobalStatus(hackInProgress)
}

ToggleNoSaveStatus(param1 := '', param2 := '', forWipeoutCheck := false) {
    global noSave

    if (!forWipeoutCheck && cannotToggleNoSaveWhenGtaNotFocused(noSave)) {
        return false
    }

    isNoSaveEnabled := noSave
    if (isNoSaveEnabled) {
        if (DisableNoSaveMode())
            noSave := false
    } else {
        if (EnableNoSaveMode(, , forWipeoutCheck))
            noSave := true
    }

    UpdateGlobalStatus(hackInProgress)
    return true
}

ToggleNoSavePlus(*) {
    global NoSavePlus := !NoSavePlus
}

clearAllToolTips() {
    loop 19
        CustomTooltip "", , , A_Index
}

; Toggle debug mode with Alt+F10.
ToggleDebugChord(*) {
    global debug
    if (!IsSet(debug))
        debug := false

    debug := !debug

    if (debug) {
        Hotkey("F2 Up", (*) => Reload(), "On")
        Hotkey("F3 Up", (*) => ExitApp(), "On")
        ShowCenteredToolTip "Debug mode enabled", 17
        sleep 1000
    } else {
        try Hotkey("F2 Up", "Off")
        try Hotkey("F3 Up", "Off")
        ShowCenteredToolTip "Debug mode disabled", 17
        sleep 1000
    }

    SetTimer(() => (debug ? CustomTooltip("", , , 17) : clearAllToolTips()), -1200)
}

Hotkey("!F10", ToggleDebugChord)
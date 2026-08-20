#Requires AutoHotkey v2.0
#SingleInstance Force

if !A_IsAdmin {
    Run('*RunAs "' A_ScriptFullPath '"')
    if (A_LastError != 0) {
        MsgBox "This script requires administrator privileges! Please run it again with the correct privileges.",
            "Error", 48
    }
    ExitApp
}

#Include ../updateCheck.ahk
#Include ../initHotkeys.ahk
#Include ../commonNoSaveFuncs.ahk

global noSave := false, hackInProgress := false

UpdateTooltip() {
    global noSave, wipeOutCheckRequired

    if (wipeOutCheckRequired) {
        status := "NoSave: disabled"
        key := "Press " CanonicalToDisplay(noSaveKey) " to check heist wipeout status"
        . "`nExit: " CanonicalToDisplay(terminateKey)

    }
    else {
        status := noSave ? "NoSave: enabled" : "NoSave: disabled"
        key := (noSave ? "Press " CanonicalToDisplay(noSaveKey) " to disable"
            : "Press " CanonicalToDisplay(noSaveKey) " to enable") (
                "`nExit: " CanonicalToDisplay(terminateKey)
        )
    }

    ToolTip(status "`n" key, A_ScreenWidth, 0, 20)

    MakeAllToolTipsClickThrough(false)
}

UpdateGlobalStatus(*) {
    UpdateTooltip()
}

ToggleNoSaveStatus(param1 := '', param2 := '', autoToggle := false) {
    global noSave

    if (!autoToggle && cannotToggleNoSaveWhenGtaNotFocused(noSave)) {
        return
    }

    if noSave {
        if DisableNoSaveMode() {
            noSave := false
        }
    } else {
        if EnableNoSaveMode() {
            noSave := true
        }
    }
    UpdateTooltip()
}

OnExit(PersistSettingsToAppData)

init()

init() {
    isFirewallEnabled()

    FocusGtaIfRunning()

    StartUpWipeOutCheck()

    try Hotkey("~*" CanonicalToRegistration(noSaveKey), ToggleNoSaveStatus, "On")
    try Hotkey("~*" CanonicalToRegistration(terminateKey), ExitScript, "On")
}

ExitScript(*) {
    static showedWarning := false
    global wipeOutCheckRequired

    if (isGtaRunning()) {

        if (!isGtaFocused(true, true)) {
            if (!showedWarning) {
                ShowCenteredToolTip "Exit hotkey inactive [GTA Not Focused]", 1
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
    ExitApp()
}

; =================================================================================================⏐
; ================================== Shared functions start here ==================================⏐
; =================================================================================================⏐
{
    global forMode := ""

    SafeSetVar(&wipeOutCheckRequired, false)
    SafeSetVar(&prevSafeToReplay, true)
    SafeSetVar(&heistInWipeoutState, 0)

    global NOSAVE_RULE_NAME := "123456"
    global NOSAVE_REMOTE_IP := "192.81.241.171"

    OnExit(AppExit)

    ; Returns the Windows Firewall policy COM object, or empty string on failure.
    GetFirewallPolicy() {
        try {
            return ComObject("HNetCfg.FwPolicy2")
        } catch {
            return ""
        }
    }

    ; Enables the NoSave firewall rule and returns true when it is active.
    EnableNoSaveMode(*) {
        global NoSavePatchNoteShown, prevSafeToReplay
        global NOSAVE_RULE_NAME, NOSAVE_REMOTE_IP, forMode, wipeOutCheckRequired

        wasSafe := prevSafeToReplay
        isSafe := IsSafeToReplay(, !wasSafe)

        if (!isSafe && !wasSafe) {
            wipeOutCheckRequired := true
            return false
        }

        if (wipeOutCheckRequired) {
            wipeOutCheckRequired := false
            ShowNoSaveTooltip(false, , true)
            UpdateGlobalStatus(false)
            ShowCenteredNoSaveTooltip "Safe to replay heists, enjoy :]", 17
            SetTimer () => CustomTooltip("", , , 17), -3000
            return false
        }

        fwPolicy := GetFirewallPolicy()
        if !fwPolicy {
            ; IniWrite(false, iniFile, "Options", "NoSave") ; Not needed, main app stores it in memory.
            return false
        }

        if (!NoSavePatchNoteShown) {
            shouldEnableNoSave := ShowNoSaveTutorialPrompt()
            IniWrite(1, iniFile, "Options", "NoSavePatchNoteShown")
            if (!shouldEnableNoSave)
                return false
        }

        try fwPolicy.Rules.Remove(NOSAVE_RULE_NAME)

        try {
            rule := ComObject("HNetCfg.FWRule")
            rule.Name := NOSAVE_RULE_NAME
            rule.Description := "VaultOps NoSave outbound block rule"
            rule.Direction := 2
            rule.Action := 0
            rule.Enabled := true
            rule.Protocol := 256
            rule.RemoteAddresses := NOSAVE_REMOTE_IP
            fwPolicy.Rules.Add(rule)
        } catch as err {
            if (InStr(err.Message, "0x80070002")) {
                errMsg(
                    "Failed to enable NoSave.`n`n"
                    . "This may be caused by a game running Easy Anti-Cheat. "
                    . "Please close the game and try again."
                )
            }
            else
                errMsg(err)
            return false
        }

        enabled := IsNoSaveRuleActive(fwPolicy)
        if (enabled) {
            ; RegisterAltF4Handler()
            ShowNoSaveTooltip(true)

            try isRockstarServerBlocked()
            return true
        } else {
            ; UnregisterAltF4Handler()
            errMsg("NoSave rule was not active after adding it. Please check your firewall settings.")
            return false
        }

        errMsg(err := "") {
            if (err && Type(err) = "Error")
                MsgBox "Failed to enable NoSave mode: " err.Message, "FIREWALL WARNING", 48
            else if (Type(err) = "String" && err != "")
                MsgBox err, "NoSave Error", 48
            else
                MsgBox "Failed to enable NoSave mode. Please ensure you have the necessary permissions and that your firewall supports the required rules.",
                    "FIREWALL WARNING", 48
        }

    }

    ; Removes the NoSave firewall rule and returns true when it is gone.
    DisableNoSaveMode(*) {
        global NOSAVE_RULE_NAME, forMode, wipeOutCheckRequired := false

        isSafe := IsSafeToReplay(, false)

        if (isSafe)
            wipeOutCheckRequired := false
        else {
            shouldDisable := ShowNoSaveToggleWarning_ShouldDisableNoSave(!isShuttingDown)
            if (!shouldDisable)
                return false
            wipeOutCheckRequired := true
        }

        fwPolicy := GetFirewallPolicy()
        if !fwPolicy {
            ; IniWrite(true, iniFile, "Options", "NoSave") ; Not needed, main app stores it in memory.
            return false
        }

        try fwPolicy.Rules.Remove(NOSAVE_RULE_NAME)

        disabled := !IsNoSaveRuleActive(fwPolicy)
        if (disabled) {
            ; UnregisterAltF4Handler()
            ShowNoSaveTooltip(false)
            return true
        } else {
            errMsg()
            return false
        }
        errMsg() {
            MsgBox "Failed to disable NoSave mode.`n`n"
                .
                "Please make sure no anti-cheat or antivirus software is interfering with Windows Firewall, then try again.",
                "FIREWALL WARNING", 48
        }

    }

    ; Returns true if the Rockstar server is blocked (NoSave is working), false otherwise.
    isRockstarServerBlocked() {
        ip := NOSAVE_REMOTE_IP

        ; Create ICMP handle
        hPort := DllCall("Icmp.dll\IcmpCreateFile", "Ptr")
        if (!hPort)
            return false

        ; Convert IP string -> uint
        addr := DllCall("Ws2_32\inet_addr", "AStr", ip, "UInt")

        ; Reply buffer
        replySize := 1024
        replyBuf := Buffer(replySize, 0)

        ; Send ICMP echo
        result := DllCall(
            "Icmp.dll\IcmpSendEcho",
            "Ptr", hPort,
            "UInt", addr,
            "Ptr", 0,
            "UShort", 0,
            "Ptr", 0,
            "Ptr", replyBuf,
            "UInt", replySize,
            "UInt", 1000,
            "UInt"
        )

        ; Read returned status code from ICMP_ECHO_REPLY
        status := NumGet(replyBuf, 4, "UInt")

        DllCall("Icmp.dll\IcmpCloseHandle", "Ptr", hPort)

        ; 11050 = IP_GENERAL_FAILURE
        ; Means Windows/network stack blocked locally
        if (status = 11050)
            return true

        ; Show warning if NoSave is not working
        firstLine := (isNoSaveStandalone ? "Warning: NoSave may not be working correctly.`n`n" :
            "Warning: VaultOps detected that NoSave may not be working correctly.`n`n")
        MsgBox(
            firstLine
            .
            "This is usually caused by third-party antivirus or firewall apps overriding Windows Firewall settings."
            .
            "`n`nIf you use apps like Kaspersky, BitDefender, SimpleWall, etc., try temporarily disabling them or checking their firewall settings."
            .
            "`n`nYou can verify whether NoSave is working by pressing Alt + F4 in GTA Online."
            .
            "`nIf the game does not show a 'Save Failed' message, then NoSave is likely not active."
            , "FIREWALL WARNING", 48
        )
        return false
    }

    ; Returns true when every active Windows Firewall profile is enabled.
    IsFirewallOnActiveProfile() {
        fwPolicy := GetFirewallPolicy()
        if !fwPolicy
            return false

        try {
            activeMask := fwPolicy.CurrentProfileTypes
            for profileType in [1, 2, 4] {
                if (activeMask & profileType) {
                    if !fwPolicy.FirewallEnabled(profileType)
                        return false
                }
            }
            return true
        } catch {
            return false
        }
    }

    ; Ensures the firewall is enabled for the active profile(s).
    isFirewallEnabled(isJustAToggle := false) {
        fwPolicy := GetFirewallPolicy()
        if IsFirewallOnActiveProfile() {
            if (!isJustAToggle) {
                ShowCenteredNoSaveTooltip("Firewall check passed :]", 17)
                SetTimer () => CustomTooltip("", , , 17), -2000
                CleanupLegacyDuplicateRules()
            }
            return true ; Already on, do nothing
        }

        if fwPolicy {
            try {
                activeMask := fwPolicy.CurrentProfileTypes
                for profileType in [1, 2, 4] {
                    if (activeMask & profileType)
                        fwPolicy.FirewallEnabled[profileType] := true
                }
            }
        }

        Sleep 300
        if IsFirewallOnActiveProfile() {
            ShowCenteredNoSaveTooltip("Firewall check passed :]", 17)
            SetTimer () => CustomTooltip("", , , 17), -2000

            return true

        }

        MsgBox "Windows Firewall appears to be inactive!`nPlease enable it for proper operation.",
            "FIREWALL WARNING",
            48
        return false
    }

    ; Returns true when the NoSave rule exists.
    IsNoSaveRuleActive(fwPolicy) {
        global NOSAVE_RULE_NAME, NOSAVE_REMOTE_IP
        if !fwPolicy
            return false

        try {
            rule := fwPolicy.Rules.Item(NOSAVE_RULE_NAME)
            if (rule.Direction != 2 || rule.Action != 0 || !rule.Enabled)
                return false
            if !InStr(rule.RemoteAddresses, NOSAVE_REMOTE_IP)
                return false
            return true
        }
        return false
    }

    /**
     * @description Cleans up legacy or conflicting firewall rules that block the same IP as the NoSave rule.
     * Only removes if user explicitly chooses to. Safe to remove this entire function without side effects.
     * @returns {void}
     */
    CleanupLegacyDuplicateRules() {
        global NOSAVE_RULE_NAME, NOSAVE_REMOTE_IP
        fwPolicy := GetFirewallPolicy()
        if !fwPolicy
            return

        conflictingRules := []
        try for r in fwPolicy.Rules {
            try {
                ; Find rules that reference our IP but are NOT our canonical rule description
                if InStr(r.RemoteAddresses, NOSAVE_REMOTE_IP)
                    conflictingRules.Push(r.Name)
            } catch {

            }
        }

        if (conflictingRules.Length = 0)
            return

        ; Found other rules blocking the same IP
        msg := "Found conflicting firewall rules blocking " NOSAVE_REMOTE_IP ".`n`n"
        msg .= "These rules might cause issues while joining sessions:`n`n"
        for ruleName in conflictingRules {
            msg .= " - " ruleName "`n"
        }
        msg .= "`nDo you want to remove the conflicting rules?"
        choice := MsgBox(msg, "Conflicting Firewall Rules Found", 0x4 " " 0x30) ; Yes/No, Question
        if (choice != "Yes")
            return

        for ruleName in conflictingRules {
            try fwPolicy.Rules.Remove(ruleName)
        }
    }

    /**
     * @description Displays a tooltip indicating the current NoSave status. Shows wipeout check pending message when NoSave is disabled, unless skipDisabled is true.
     * @param {boolean} enabled - True if NoSave is enabled, false if disabled.
     * @param {boolean} skipDisabled - Optional. If true, skips showing the tooltip when NoSave is disabled. Defaults to false.
     * @param {boolean} clear - Optional. If true, clears any existing NoSave tooltip. Defaults to false.
     */
    ShowNoSaveTooltip(enabled := true, skipDisabled := false, clear := false) {
        global isShuttingDown, noSaveTooltip, forMode, wipeOutCheckRequired
        static noSaveTooltipGui := ""
        static disabledAt := 0

        if (isShuttingDown || (!enabled && skipDisabled))
            return

        if (!noSaveTooltip) {
            if (noSaveTooltipGui) {
                noSaveTooltipGui.Destroy()
                noSaveTooltipGui := ""
            }

            if (enabled) {
                forMode := "enabled"
                ShowCenteredNoSaveTooltip("NoSave enabled [Works]", 17)
                SetTimer () => clearNoSaveToolTip("enabled"), -2000
            } else {
                if (!noSave)
                    return

                if (wipeOutCheckRequired)
                    ShowCenteredNoSaveTooltip("NoSave disabled [Wipeout check pending]", 17)
                else {
                    ShowCenteredNoSaveTooltip("NoSave disabled", 17)
                    forMode := "disabled"
                    SetTimer () => clearNoSaveToolTip("disabled"), -2000
                }

            }
            return
        }

        ToolTip("", , , 17)

        if (clear) {
            DestroyNosaveTooltipInstant()
            return
        }

        DestroyNosaveTooltip() {
            if (noSaveTooltipGui && disabledAt && (A_TickCount - disabledAt >= 2000)) {
                noSaveTooltipGui.Destroy()
                noSaveTooltipGui := ""
            }
            disabledAt := 0
        }

        DestroyNosaveTooltipInstant() {
            if (noSaveTooltipGui) {
                noSaveTooltipGui.Destroy()
                noSaveTooltipGui := ""
            }
            disabledAt := 0
        }

        if (noSaveTooltipGui) {
            if !enabled && !wipeOutCheckRequired {
                disabledAt := A_TickCount
                SetTimer(() => DestroyNosaveTooltip(), -2000)
            } else {
                disabledAt := 0
            }

            noSaveTooltipGui.Destroy()
            noSaveTooltipGui := ""
        }

        NoSaveText := enabled ? "NoSave enabled" : (wipeOutCheckRequired ? "NoSave disabled [Wipeout check pending]" :
            "NoSave disabled")

        noSaveTooltipGui := Gui("+AlwaysOnTop -Caption +E0x08000000 +ToolWindow")
        fontSize := GetFontSizeBasedOnScreenHeight()
        noSaveTooltipGui.SetFont("s" fontSize, "Yu Gothic UI Bold")
        noSaveTooltipGui.AddText("-Wrap", NoSaveText)
        noSaveTooltipGui.BackColor := enabled ? "c6d9c6d" : (wipeOutCheckRequired ? "ccf6e2e" : "cce2e2e")

        noSaveTooltipGui.Show("NA NoActivate AutoSize y0")

        noSaveTooltipGui.GetPos(, , &width)

        MakeGuiClickThroughAndTransparentAndRounded(noSaveTooltipGui.Hwnd, 220, true)

    }

    ShowCenteredNoSaveTooltip(text, id := 10, y := 0) {
        static noSaveOffset := 0
        global noSave, noSaveTooltip

        noSaveOffset := (noSave && noSaveTooltip) ? 40 : 0

        ShowCenteredToolTip(text, id, y + noSaveOffset)
    }

    ; Handles the Alt+F4 hotkey to warn the user about NoSave mode and prevent accidental saves.
    HandleAltF4(*) {
        static lastAltF4Caught := 0

        ; Send("!{F4}") ; Send Alt+F4 to the game
        ; SetTimer(() => (DeleteNewestPCSettingsBin()), -10000)
        ; return

        if (!isGtaFocused(true, true)) {
            Send("!{F4}")
            return
        }

        isNoSaveWorking := isRockstarServerBlocked()

        if (
            lastAltF4Caught
            && isNoSaveWorking
            && A_TickCount - lastAltF4Caught < 5000
        ) {
            lastAltF4Caught := 0
            Send("!{F4}")
            return
        }

        if (isNoSaveWorking) {
            MsgBox "Do NOT press ALT + F4 to test if it's working.`n"
                . "Doing so will immediately force a save and may reset your replay.`n`n"
                . "If you still want to continue, press ALT + F4 again within the next 5 seconds.",
                "NoSave Check", 48

            lastAltF4Caught := A_TickCount
            SetTimer(() => lastAltF4Caught := 0, -5000)
        }
        FocusGtaIfRunning()
    }

    ; Shows the NoSave tutorial prompt and returns true if the user wants to watch it, false otherwise.
    ShowNoSaveTutorialPrompt() {
        g := Gui("+AlwaysOnTop -Caption", "NoSave Update")
        g.SetFont("s" GetScaledFontSize(10), "Segoe UI")
        if (IsSet(guiApp)) {
            guiApp.Minimize()
        }
        g.MarginX := 15
        g.MarginY := 15

        g.AddText("w360",
            "NoSave was partially patched on July 15.`n`n"
            . "A new workaround is now required to replay heists.`n`n"
            . "Would you like to watch the tutorial?`n"
            . "This prompt will only be shown once."
        )

        btnWatch := g.AddButton("xm w170 h30", "Watch Tutorial")
        btnSkip := g.AddButton("x+10 w170 h30", "No, I already know it")

        result := ""

        btnWatch.OnEvent("Click", (*) => (
            result := 0,
            g.Destroy()
        ))

        btnSkip.OnEvent("Click", (*) => (
            result := 1,
            g.Destroy()
        ))

        g.OnEvent("Close", (*) => (
            result := 1,
            g.Destroy()
        ))

        g.Show("AutoSize Center")

        WinWaitClose("ahk_id " g.Hwnd)

        if (result = 0) {
            Run("https://infpdev.netlify.app?vaultOps=4")
        }

        return result
    }

    ; Checks if the heist is safe to replay by reading the wipeout flag from the PC_Settings.bin file.
    StartUpWipeOutCheck() {
        global wipeOutCheckRequired := true, AutoNoSave

        if (IsSafeToReplay(, , , true))
            wipeOutCheckRequired := false
        else
            wipeOutCheckRequired := true

        TogglePCSettingsWatcher(AutoNoSave)
        UpdateGlobalStatus(false)
    }

    /**
     * @description Checks if it is safe to replay heists by reading the wipeout flag from the PC_Settings.bin file.
     * @param {number} gtaType - Optional parameter to specify the GTA type (0 = auto-detect, LEGACY, ENHANCED). Defaults to 0.
     * @param {boolean} showWarning - Optional parameter to determine whether to show a warning message if not safe. Defaults to true.
     * @param {boolean} skipModification - Optional parameter to determine whether to skip modifying the prevSafeToReplay variable. Defaults to false.
     * @param {boolean} startUpCheck - Optional parameter to show a different warning message. Defaults to false.
     * @returns {boolean} True if it is safe to replay heists, false otherwise.
     */
    IsSafeToReplay(gtaType := 0, showWarning := true, skipModification := false, startUpCheck := false) {
        global WipeoutPatchNoteShown, wipeOutCheckRequired, prevSafeToReplay, heistInWipeoutState

        try {
            binFilePath := GetLatestBin(gtaType)

            file := FileOpen(binFilePath, "r")
            if !file
                return false

            file.Seek(0x58C, 0)

            buf := Buffer(1)
            file.RawRead(buf, 1)
            file.Close()

            heistInWipeoutState := NumGet(buf, 0, "UChar")
            isSafe := heistInWipeoutState = 0

            if (!isSafe && showWarning) {

                ; MsgBox WipeoutPatchNoteShown
                if (!WipeoutPatchNoteShown) {
                    ShowWipeoutTutorialPrompt()
                    IniWrite(1, iniFile, "Options", "WipeoutPatchNoteShown")
                }

                if (!isGtaRunning()) {
                    resetSucces := ResetHeistFlag()
                    if (resetSucces) {
                        isSafe := true
                        ShowCenteredNoSaveTooltip "Heist wipeout state reset successful :]", 17
                        SetTimer () => CustomTooltip("", , , 17), -3000
                    }
                } else {
                    res := ShowWipeoutWarning(startUpCheck)
                    resetSuccess := res[1] && res[2]
                    if (resetSuccess) {
                        isSafe := true
                        ; wipeOutCheckRequired := false
                        UpdateGlobalStatus(false)
                    }
                }
            }

            if (!skipModification)
                prevSafeToReplay := isSafe

            return isSafe

        } catch as err {
            if (debug)
                MsgBox err.Message
            else if (showWarning)
                MsgBox "Failed to check heist state. Please close the game and delete PC_Settings.bin file from the documents folder manually.",
                    "Error", 48
            return true
        }
    }

    ; RegisterAltF4Handler() {
    ;     Hotkey("!F4", HandleAltF4, "On")
    ; }

    ; UnregisterAltF4Handler() {
    ;     Hotkey("!F4", HandleAltF4, "Off")
    ; }

    clearNoSaveToolTip(localMode) {
        if (forMode == localMode)
            CustomTooltip("", , , 17)
    }

    ; Cleans up the NoSave rule on exit.
    AppExit(*) {
        global isShuttingDown := true
        if FileExist(iniFile) {
            DisableNoSaveMode()
        }
        if (!isGtaRunning())
            try ResetHeistFlag()
        CustomTooltip("", , , 17)
    }

}

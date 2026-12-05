; =================================================================================================⏐
; ================================== Shared functions start here ==================================⏐
; =================================================================================================⏐
{
    global forMode := ""
    global wipeoutFlagOffsets := []
    global previousBinValues := []
    global previousPotentialFlagValues := Map()
    global toggledWipeoutFlagOffsets := Map()
    global invertFlagsStartedAt := 0
    global WFEnhanced, WFLegacy, PWFEnhanced, PWFLegacy, BWFEnhanced, BWFLegacy
    global startNextSearchFromOffset := 0, newPlayer := false
    global calibInProgress := false, shouldInvertWipeoutOffsets := false
    global lastCalib := 0
    global globalHeistState := "Initializing"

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
    EnableNoSaveMode(p1 := "", p2 := "", forWipeoutCheck := false) {
        global NoSavePatchNoteShown, prevSafeToReplay
        global NOSAVE_RULE_NAME, NOSAVE_REMOTE_IP, forMode, wipeOutCheckRequired
        global startNextSearchFromOffset, calibInProgress

        gtaType := getGtaType()
        if (!FlagsInitializedForGame(gtaType) && !startNextSearchFromOffset) {
            SetTimer(() => CalibrateOffsets(), -100)
        }

        wasSafe := prevSafeToReplay
        isSafe := IsSafeToReplay(gtaType, !wasSafe)

        ; ShowCenteredNoSaveTooltip "NoSave: " noSave " wipeout check: " wipeOutCheckRequired, 17

        if (!isSafe && !wasSafe) {
            wipeOutCheckRequired := true
            return false
        }

        if (wipeOutCheckRequired || forWipeoutCheck) {
            wipeOutCheckRequired := false
            ShowNoSaveTooltip(false, , true)
            UpdateGlobalStatus(false)
            ShowCenteredNoSaveTooltip (forWipeoutCheck ? "Auto wipeout check success. Safe to replay heists, enjoy :]" :
                "Safe to replay heists, enjoy :]"), 17

            SetTimer () => CustomTooltip("", , , 17), -3000
            return false
        }

        fwPolicy := GetFirewallPolicy()
        if !fwPolicy {
            ; IniWrite(false, iniFile, "Options", "NoSave") ; Not needed, main app stores it in memory.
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

        gtaType := getGtaType()

        isSafe := IsSafeToReplay(gtaType, false)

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

            if (!FlagsInitializedForGame(gtaType)) {
                SetTimer(() => CalibrateOffsets(), -100)
            }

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

    ; Handles the Alt+F4 hotkey to warn the user about NoSave mode and prevent accidental saves.
    HandleAltF4(*) {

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

    /**
     * @description Initializes the NoSave+ feature, checking if it is safe to replay heists and updating the global status accordingly.
     * @returns {boolean} True if NoSave+ is initialized successfully, false otherwise.
     */
    InitNoSavePlus() {
        global wipeOutCheckRequired, NoSavePlus, NoSavePlus_BinFileReinitialized, calibInProgress

        if (!NoSavePlus)
            return false

        if (!WipeoutPatchNoteShown && (!isBeta || debug)) {
            ShowWipeoutTutorialPrompt()
            IniWrite(1, iniFile, "Options", "WipeoutPatchNoteShown")
        }

        if (!NoSavePlus_BinFileReinitialized) {
            DeleteBinFile()
            if (!NoSavePlus_BinFileReinitialized)
                return false
        }

        if (NoSavePlusBasic) {
            calibInProgress := false
            InitNoSavePlusBasic()
        }
        else
            InitNoSavePlusAdvanced()

        UpdateGlobalStatus(false, , , , true)
        return true
    }

    InitNoSavePlusBasic() {
        try FindPotentialWipeoutValues()
        ; globalHeistState := CheckWipeoutFlag(0, true, true)
        TogglePCSettingsWatcher(true)
    }

    InitNoSavePlusAdvanced() {

        res := CalibrateOffsets()

        shouldCheckIfSafe := !res[1]
        reason := res[2]

        DebugMsgBox shouldCheckIfSafe " reason: " reason, "NoSave+ Initialization", 64 | 0x1000

        if (shouldCheckIfSafe) {
            if (IsSafeToReplay(, , , true))
                wipeOutCheckRequired := false
            else
                wipeOutCheckRequired := true
        }

    }

    DeleteBinFile() {
        global NoSavePlus_BinFileReinitialized, calibInProgress
        binFile1 := GetLatestBin("LEGACY")
        binFile2 := GetLatestBin("ENHANCED")

        if (!FileExist(binFile1) && !FileExist(binFile2)) {
            NoSavePlus_BinFileReinitialized := true
            IniWrite(true, iniFile, "Options", "NoSavePlus_BinFileReinitialized")
            return true
        }

        result := MsgBox(
            "NoSave+ needs to delete the current PC_Settings.bin file before it can function properly.`n`n"
            . "This will reset a few settings such as brightness and audio preferences.`n`n"
            . "Do you want to continue?",
            "NoSave+ Initialization", 4 | 256 | 0x40 | 0x1000)

        if (result != "Yes") {
            ToggleNoSavePlus(, , true)
            return false
        }

        calibInProgress := true
        UpdateGlobalStatus(false, , , , true)

        ClearWipeoutFlagsFromIni(, true)
        if (isGtaRunning()) {
            res := MsgBox(
                "NoSave+ needs to initialize, but is unable to delete PC_Settings.bin since GTA is running.`n`n"
                . "Feel free to finish whatever you are doing before pressing YES.`n`n"
                . "Would you like to close the game now?"
                ,
                "NoSave+ Initialization", 4 | 256 | 0x40)

            if (res != "Yes")
                return false

            res := KillGta()
            killed := res[1]

            if (!killed) {
                MsgBox "Failed to close GTA, NoSave+ will not initialize itself until vaultOps restarts. Feel free to restart vaultOps if you want to try again.",
                    "NoSave+ Initialization", 48
                ToggleNoSavePlus(, , true)
            }

        }

        if (binFile1) {
            FileDelete(binFile1)
        }

        if (binFile2) {
            FileDelete(binFile2)
        }

        if (!FileExist(binFile1) && !FileExist(binFile2)) {
            NoSavePlus_BinFileReinitialized := true
            IniWrite(true, iniFile, "Options", "NoSavePlus_BinFileReinitialized")
            MsgBox "NoSave+ initialization complete.`n`n"
                . "Please force-save your game by pressing ALT + F4 in an online session, after clicking OK.`n`n"
                .
                'You might have to force-save up to twice, until the`n"Heist state" changes from "Unknown" to "Safe"',
                "NoSave+ Initialization", 64
            return true
        } else {
            MsgBox "Failed to delete PC_Settings.bin file. NoSave+ will not initialize itself until vaultOps restarts. Feel free to restart vaultOps if you want to try again.",
                "NoSave+ Initialization", 48
            return false
        }
    }

    /**
     * @description Checks if it is safe to replay heists and handles any wipeout-state warning/reset flow.
     * 
     * @param {number} gtaType - Optional parameter to specify the GTA type
     * @param {boolean} showWarning - Whether to show warnings
     * @param {boolean} skipModification - Whether to skip modifying prevSafeToReplay
     * @param {boolean} startUpCheck - Whether this is the startup check
     * @returns {boolean} True if it is safe to replay heists, false otherwise
     */
    IsSafeToReplay(gtaType := 0, showWarning := true, skipModification := false, startUpCheck := false) {
        global WipeoutPatchNoteShown, wipeOutCheckRequired, prevSafeToReplay, heistInWipeoutState, NoSavePlus

        if (!NoSavePlus || NoSavePlusBasic)
            return true

        try {

            if (!gtaType)
                gtaType := getGtaType()

            isSafe := CheckWipeoutFlag(gtaType, startUpCheck)

            if (!isSafe && showWarning) {

                if (!isGtaRunning()) {
                    resetSuccess := ResetHeistFlag()

                    if (resetSuccess) {
                        isSafe := true
                        prevSafeToReplay := true

                        ShowCenteredNoSaveTooltip "Heist wipeout state reset successful :]", 17
                        SetTimer () => CustomTooltip("", , , 17), -3000
                    }
                } else {
                    res := ShowWipeoutWarning(startUpCheck)
                    resetSuccess := res[1] && res[2]

                    if (resetSuccess) {
                        isSafe := true
                        prevSafeToReplay := true
                        UpdateGlobalStatus(false)
                    }
                }
            }

            if (!skipModification)
                prevSafeToReplay := isSafe

            return isSafe

        } catch as err {
            if (debug)
                throw err
            else if (showWarning)
                MsgBox(
                    "Failed to check heist state. Please close the game and delete PC_Settings.bin file from the documents folder manually.",
                    "Error",
                    48
                )

            return true
        }
    }

    ; RegisterAltF4Handler() {
    ;     Hotkey("~*F4", HandleAltF4, "On")
    ; }

    ; UnregisterAltF4Handler() {
    ;     Hotkey("~*F4", HandleAltF4, "Off")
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

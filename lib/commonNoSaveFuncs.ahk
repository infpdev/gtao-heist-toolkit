/**
 * Checks if GTA is focused to avoid toggling NoSave hotkey when GTA is not focused
 * @returns {boolean} - Returns true if GTA is not focused, false otherwise
 */
cannotToggleNoSaveWhenGtaNotFocused(noSave := false) {
    static showedWarning := false
    if (!isGtaFocused(false, true)) {
        if (!isGtaRunning())
            return false
        if (!showedWarning) {
            ShowCenteredNoSaveTooltip "NoSave Hotkey Inactive [GTA Not Focused]", 1
            showedWarning := true
            SetTimer(() => ToolTip(), -5000)
        }
        return true
    } else {
        showedWarning := false
        return false
    }
}

/**
 * @description Resets the heist flag in the GTA settings file to allow safe replay of heists.
 * @param {number} gtaType - Optional parameter to specify the GTA type (0 = auto-detect, LEGACY, ENHANCED). Defaults to 0.
 * @returns {boolean} - Returns true if the heist flag was successfully reset, false otherwise.
 */
ResetHeistFlag(gtaType := 0) {
    global debug

    if (isGtaRunning())
        return false
    try {
        binFilePath := GetLatestBin(gtaType)

        if (IsSafeToReplay(gtaType, false))
            return true

        file := FileOpen(binFilePath, "rw")
        if !file
            return false

        file.Seek(0x58C, 0)

        buf := Buffer(1, 0)
        file.RawWrite(buf, 1)
        file.Close()
    } catch as err {
        if (debug)
            MsgBox err.Message
        else
            MsgBox "An error occured while clearing cache. Please delete PC_Settings.bin file from the documents folder manually."
        return false
    }

    return true
}

/**
 * @description Kills the GTA process and resets the heist flag in the settings file to allow safe replay of heists.
 * @returns {array} An array containing two boolean values: [killed, flagResetSuccess]
 */
KillGta() {
    global noSave

    killed := false
    flagResetSuccess := false
    killedGtaType := getGtaType()
    wasGtaRunning := killedGtaType != 0
    if pid := ProcessExist("GTA5.exe") {
        ProcessClose(pid)
        ProcessWaitClose(pid, 5)
        killed := !ProcessExist(pid)
    }
    else if pid := ProcessExist("GTA5_Enhanced.exe") {
        ProcessClose(pid)
        ProcessWaitClose(pid, 5)
        killed := !ProcessExist(pid)
    }

    if (!wasGtaRunning || killed)
        flagResetSuccess := ResetheistFlag(killedGtaType)

    if (killed) {
        if (flagResetSuccess)
            ShowCenteredToolTip("GTA V killed and wipeout state cleared", 17)
        else
            ShowCenteredToolTip("GTA V killed", 17)
    } else if (wasGtaRunning) {
        ShowCenteredToolTip("Failed to kill GTA V", 17)
    } else {
        if (flagResetSuccess)
            ShowCenteredToolTip("GTA V not running, but wipeout state cleared", 17)
        else
            ShowCenteredToolTip("GTA V not running", 17)
    }

    SetTimer(() => ToolTip("", , , 17), -2000)

    return [killed, flagResetSuccess]

}

/**
 * @description Shows a warning about the wipeout state and asks if the user wants to kill GTA to fix it.
 * @returns {array} An array containing two boolean values: [killed, flagResetSuccess].
 * Returns [false, false] if the user chooses not to kill GTA.
 */
ShowWipeoutWarning(startupCheck := false) {
    global heistInWipeoutState

    stateName := " "

    if (heistInWipeoutState = 2)
        stateName := " (Casino) "
    else if (heistInWipeoutState = 10 || heistInWipeoutState = 16)
        stateName := " (Cayo Perico) "
    else if (heistInWipeoutState = 128)
        stateName := " (Kortz Center) "

    if (startupCheck) {
        message :=
            "Your heist" stateName "is in wipeout state.`n`n"
            . "This may result in your replay being lost or reset.`n`n"
            . "If you ran the script near the end of the heist, it is suggested you leave and restart the heist.`n`n"
            .
            "It is suggested that you run the script before starting the heist, and enable NoSave later when needed,"
            . " instead of starting the script near the end of the heist.`n`n"
            . "If you do not know what this means, it's best to kill GTA now and reset the wipeout state.`n`n"
            . "Would you like to kill the game now to fix the wipeout state?"
    } else {
        message :=
            "Your heist" stateName "is in wipeout state.`n`n"
            . "This may result in your replay being lost or reset.`n`n"
            . "Ignore this warning if you are yet to switch to story mode twice.`n`n"
            . "If you do not know what this means, it's best to kill GTA now and reset the wipeout state.`n`n"
            . "Would you like to kill the game now to fix the wipeout state?"
    }

    result := MsgBox(
        message,
        "NoSave Warning",
        4 | 256 | 48
    )

    if (result = "Yes")
        return KillGta()

    FocusGtaIfRunning(true)
    return [false, false]
}

; Shows a warning about wipeout state and asks if user wants to disable NoSave
ShowNoSaveToggleWarning_ShouldDisableNoSave(show := true) {
    global heistInWipeoutState
    if (!show)
        return true

    stateName := " "

    if (heistInWipeoutState = 2)
        stateName := " Casino "
    else if (heistInWipeoutState = 10 || heistInWipeoutState = 16)
        stateName := " Cayo Perico "
    else if (heistInWipeoutState = 128)
        stateName := " Kortz Center "
    else
        return true ; Other missions like Dr. Dre, Cluckin Bell, etc. are not affected by wipeout state, so no warning is needed

    result := MsgBox(
        "Looks like you have finished / reached the end of the" stateName "heist.`n`n"
        . "You will not be able to enable NoSave again until the wipeout state is reset.`n`n"
        .
        "This warning is shown because the script will not allow you to enable NoSave when your heist is in wipeout state.`n`n"
        . "Are you sure you want to disable NoSave?",
        "NoSave Toggle Warning",
        4 | 256
    )

    FocusGtaIfRunning(true)

    if (result = "Yes")
        return true

    return false
}

ShowExitWhileWipeoutStateWarning() {
    global heistInWipeoutState

    stateName := " "

    if (heistInWipeoutState = 2)
        stateName := " (Casino) "
    else if (heistInWipeoutState = 10 || heistInWipeoutState = 16)
        stateName := " (Cayo Perico) "
    else if (heistInWipeoutState = 128)
        stateName := " (Kortz Center) "

    result := MsgBox(
        "Your heist" stateName "is in wipeout state.`n`n"
        . "Terminating the script now may result in your replay being lost or reset.`n`n"
        . "To avoid this, finish the wipeout check and then exit the script.`n`n"
        . "Ignore this warning if you have already lost the heist.`n`n"
        . "Are you sure you want to exit?",
        "NoSave Exit Warning",
        4 | 256 | 48
    )

    FocusGtaIfRunning(true)

    if (result = "Yes")
        return true

    return false
}

; Shows a warning about wipeout state and asks if user wants to watch the tutorial
ShowWipeoutTutorialPrompt() {
    global isStandaloneScript

    result := MsgBox(
        (isNoSaveStandalone ? "NoSave" : "VaultOps")
        . " v4.267.67`n`n"
        . "You've discovered the " "wipeout" " state.`n`n"
        . "This update adds a check to ensure your heist is safe to replay.`n`n"
        . "Would you like to watch a tutorial about what this means?`n`n"
        . "This prompt will only be shown once.`n",
        "Heist Wipeout State Helper",
        4 | 256 | 0x40
    )

    if (result = "Yes") {
        Run("https://infpdev.netlify.app?vaultOps=6")
        return true
    }

    FocusGtaIfRunning(true)
    return false
}

/**
 * @description Retrieves the latest pc_settings.bin file from the GTA profiles directory based on modification time.
 * @param {number} gtaType - Optional parameter to specify the GTA type (0 = auto-detect, LEGACY, ENHANCED). Defaults to 0.
 * @returns {string} Full path to the latest pc_settings.bin file, or an empty string if not found.
 */
GetLatestBin(gtaType := 0) {
    basePath := A_MyDocuments "\Rockstar Games\"

    if (!gtaType)
        gtaType := getGtaType()

    if (gtaType = "ENHANCED")
        profilePaths := [basePath "GTAV Enhanced\Profiles"]
    else if (gtaType = "LEGACY")
        profilePaths := [basePath "GTA V\Profiles"]
    else
        profilePaths := [
            basePath "GTAV Enhanced\Profiles",
            basePath "GTA V\Profiles"
        ]

    newestFile := ""
    newestTime := ""

    for profilesPath in profilePaths {
        if !DirExist(profilesPath)
            continue

        loop files, profilesPath "\*", "D" {
            binPath := A_LoopFileFullPath "\pc_settings.bin"

            if !FileExist(binPath)
                continue

            fileTime := FileGetTime(binPath, "M")

            if (!newestFile || fileTime > newestTime) {
                newestFile := binPath
                newestTime := fileTime
            }
        }
    }

    return newestFile
}

TogglePCSettingsWatcher(shouldEnable) {
    static settingsChangedFn := CheckPCSettingsChanged
    global pcSettingsPath, pcSettingsLastModified, AutoNoSave

    if (!shouldEnable) {
        SetTimer(settingsChangedFn, 0)
        return true
    }

    pcSettingsPath := GetLatestBin()

    if (!pcSettingsPath)
        return false

    pcSettingsLastModified := FileGetTime(pcSettingsPath, "M")

    SetTimer(settingsChangedFn, 2000)
    return true
}

CheckPCSettingsChanged() {
    global pcSettingsPath, pcSettingsLastModified, prevSafeToReplay, noSave, wipeOutCheckRequired, hackInProgress

    if (!FileExist(pcSettingsPath) || hackInProgress)
        return

    wasSafeToReplay := prevSafeToReplay

    modified := FileGetTime(pcSettingsPath, "M")

    if (modified != pcSettingsLastModified) {
        pcSettingsLastModified := modified
        isSafe := IsSafeToReplay(, false, true)

        if (wasSafeToReplay && !isSafe) {
            ; Enable NoSave if the heist is safe to replay and NoSave is not already enabled
            if (!noSave) {
                ToggleNoSaveStatus(, , true)
                wipeOutCheckRequired := true
            }
        } else if (isSafe && !wasSafeToReplay) {
            if (noSave)
                ToggleNoSaveStatus(, , true)
            else if (wipeOutCheckRequired) {
                ; Call enable so that it shows the safe to replay tooltip and updates the global status
                EnableNoSaveMode()
            }
        }
        ; MsgBox "pc_settings.bin modified"
    }
}

#Include ./noSavePlus.ahk

/**
 * Checks if GTA is focused to avoid toggling NoSave hotkey when GTA is not focused
 * @param noSave - If true, indicates that NoSave is currently enabled
 * @param noSaveCaliberating - If true, indicates that NoSave+ is currently calibrating
 * @returns {boolean} - Returns true if GTA is not focused, false otherwise
 */
cannotToggleNoSaveWhenGtaNotFocused(noSave := false, noSaveCaliberating := false) {
    static showedWarning := false

    if (noSaveCaliberating) {
        ShowCenteredToolTip "NoSave Hotkey Inactive [NoSave+ Calibrating]", 1
        SetTimer(() => ToolTip(), -5000)
        return true
    }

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

; Returns true if the Rockstar server is blocked (NoSave is working), false otherwise.
IsRockstarServerBlocked() {

    if (A_IsCompiled)
        return isRockstarServerBlocked_ForCompiled()

    global NOSAVE_REMOTE_IP
    noSaveCheckTimeoutMs := 1000

    Http := ComObject("WinHttp.WinHttpRequest.5.1")

    try {
        Http.Open("GET", "https://" NOSAVE_REMOTE_IP, false)
        Http.SetTimeouts(
            noSaveCheckTimeoutMs,
            noSaveCheckTimeoutMs,
            noSaveCheckTimeoutMs,
            noSaveCheckTimeoutMs
        )
        Http.SetRequestHeader(
            "User-Agent",
            "Mozilla/5.0 (Windows NT 10.0; Win64; x64)"
        )
        Http.Send()

        ; Server was reachable.
        ShowNoSaveFirewallWarning()
        return false
    }
    catch as err {
        ; Connection couldn't be established.
        if (InStr(err.Message, "0x80072EFD"))
            return true

        ; Don't treat unrelated HTTP/TLS errors as proof of blocking.
        ShowNoSaveFirewallWarning()
        return false
    }
}

; Returns true if the Rockstar server is blocked (NoSave is working), false otherwise, for compiled scripts.
isRockstarServerBlocked_ForCompiled() {
    global NOSAVE_REMOTE_IP

    ip := NOSAVE_REMOTE_IP

    ; Create ICMP handle
    hPort := DllCall("Icmp.dll\IcmpCreateFile", "Ptr")
    if (!hPort || hPort = -1)
        return false

    ; Convert IP string -> uint
    addr := DllCall("Ws2_32\inet_addr", "AStr", ip, "UInt")

    if (addr = 0xFFFFFFFF)
        return false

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
    ShowNoSaveFirewallWarning()
    return false
}

ShowNoSaveFirewallWarning() {
    firstLine := (isNoSaveStandalone
        ? "Warning: NoSave may not be working correctly.`n`n"
            : "Warning: VaultOps detected that NoSave may not be working correctly.`n`n")

    MsgBox(
        firstLine
        . "This is usually caused by third-party antivirus or firewall apps overriding Windows Firewall settings."
        .
        "`n`nIf you use apps like Kaspersky, BitDefender, SimpleWall, etc., try temporarily disabling them or checking their firewall settings."
        . "`n`nYou can verify whether NoSave is working by pressing Alt + F4 in GTA Online."
        . "`nIf the game does not show a 'Save Failed' message, then NoSave is likely not active.",
        "FIREWALL WARNING",
        48
    )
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

GetWipeoutHeistName(heistFlag, default := " ", withBrackets := false) {
    if (heistFlag = 0x02)
        return withBrackets ? " (Casino) " : " Casino "
    else if (heistFlag = 0x10)
        return withBrackets ? " (Cayo Perico) " : " Cayo Perico "
    else if (heistFlag = 0x80)
        return withBrackets ? " (Kortz Center) " : " Kortz Center "
    else
        return default
}

/**
 * @description Shows a warning about the wipeout state and asks if the user wants to kill GTA to fix it.
 * @param {boolean} startupCheck - Optional parameter to indicate if this is a startup check, which changes the message displayed. Defaults to false.
 * @returns {array} An array containing two boolean values: [killed, flagResetSuccess].
 * Returns [false, false] if the user chooses not to kill GTA.
 */
ShowWipeoutWarning(startupCheck := false, forCalib := false) {
    global heistInWipeoutState

    stateName := GetWipeoutHeistName(heistInWipeoutState, " ", true)

    if (startupCheck) {
        message :=
            "Your heist" stateName "is in wipeout state.`n`n"
            . "This may result in your heist being lost or reset.`n`n"
            . "If you ran the script near the end of the heist, it is suggested you leave and restart the heist.`n`n"
            .
            "It is suggested that you run the script before starting the heist, and enable NoSave later when needed,"
            . " instead of starting the script near the end of the heist.`n`n"
            . "If you do not know what this means, it's best to kill GTA now and reset the wipeout state.`n`n"
            . "Would you like to kill the game now to fix the wipeout state?"
    } else if (forCalib) {
        message :=
            "NoSave+ found that your heist" stateName "is in a wipeout state.`n`n"
            . "This may cause your heist to be lost or reset.`n`n"
            .
            "This may be a false positive, but restarting the game will allow NoSave+ to properly detect and warn you about the state if necessary.`n`n"
            .
            "If you do not know what this means, it is recommended that you kill GTA now and reset the wipeout state.`n`n"
            . "Would you like to kill the game now and reset the wipeout state?"
    } else {
        message :=
            "Your heist" stateName "is in wipeout state.`n`n"
            . "This may result in your heist being lost or reset.`n`n"
            . "Ignore this warning if you are yet to switch to story mode twice.`n`n"
            . "If you do not know what this means, it's best to kill GTA now and reset the wipeout state.`n`n"
            . "Would you like to kill the game now to fix the wipeout state?"
    }

    result := MsgBox(
        message,
        "NoSave+ Warning",
        4 | 256 | 48 | 0x1000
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

    stateName := GetWipeoutHeistName(heistInWipeoutState, 0)

    if (!stateName)
        return true

    result := MsgBox(
        "Looks like you have finished / reached the end of the" stateName "heist.`n`n"
        . "You will not be able to enable NoSave again until the wipeout state is reset.`n"
        . "So make sure you disable NoSave only if you're in Story Mode.`n`n"
        .
        "This warning is shown because the script will not allow you to enable NoSave when your heist is in wipeout state.`n`n"
        . "Are you sure you want to disable NoSave?",
        "NoSave+ Toggle Warning",
        4 | 256 | 0x30 | 0x1000
    )

    FocusGtaIfRunning(true)

    if (result = "Yes")
        return true

    return false
}

ShowExitWhileWipeoutStateWarning() {
    global heistInWipeoutState

    stateName := GetWipeoutHeistName(heistInWipeoutState, " ", true)

    result := MsgBox(
        "Your heist" stateName "is in wipeout state.`n`n"
        .
        "Terminating the script now will stop NoSave+ from checking the heist, so you won't know whether your replay is safe.`n`n"
        . "To avoid this, finish the wipeout check and then exit the script.`n`n"
        . "Ignore this warning if you have already lost the heist.`n`n"
        . "Are you sure you want to exit?",
        "NoSave+ Exit Warning",
        4 | 256 | 0x30 | 0x1000
    )

    FocusGtaIfRunning(true)

    if (result = "Yes")
        return true

    return false
}

ShowExitWhileCalibratingWarning() {
    result := MsgBox(
        "NoSave+ is currently calibrating the wipeout flags.`n`n"
        . "Terminating the script now will fail the calibration, and will make you repeat the process.`n`n"
        . "To avoid this, finish the calibration and then exit the script.`n`n"
        . "Are you sure you want to exit?",
        "NoSave+ Exit Warning",
        4 | 256 | 0x30 | 0x1000
    )

    FocusGtaIfRunning(true)

    if (result = "Yes")
        return true

    return false
}

; Shows a warning about wipeout state and asks if user wants to watch the tutorial
ShowWipeoutTutorialPrompt() {
    result := MsgBox(
        "You've discovered NoSave+`n`n"
        . "NoSave+ was added in v4.267.67.`n"
        . "It checks the wipeout state of your heist to ensure your heist is safe to replay.`n`n"
        . "Would you like to watch a tutorial about how it is used?`n`n"
        . "This prompt will only be shown once.`n",
        "NoSave+ Update",
        4 | 256 | 0x40
    )

    if (result = "Yes") {
        Run("https://infpdev.netlify.app?vaultOps=4")
        return true
    }

    FocusGtaIfRunning(true)
    return false
}

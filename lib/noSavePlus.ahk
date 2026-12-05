/**
 * @description Calibrates the offsets for the wipeout flags in the GTA settings file.
 * Initializes the potential flag values and checks if recalibration is needed based on the GTA type.
 * If recalibration is needed, prompts the user to continue with the calibration process.
 * @returns {boolean} True if calibration was successful, false if not needed or failed.
 */
CalibrateOffsets() {
    static caliberatePromptRes := "No"
    global WFEnhanced, WFLegacy, PWFEnhanced, PWFLegacy
    global calibInProgress, NoSavePlus, shouldInvertWipeoutOffsets, invertFlagsStartedAt
    global wipeOutCheckRequired, prevSafeToReplay
    global startNextSearchFromOffset, newPlayer, WipeoutPatchNoteShown

    if (!NoSavePlus)
        return [false, "NoSave+ is disabled"]

    if (NoSavePlusBasic) {
        return [false, "NoSave+ in basic mode"]
    }

    if (newPlayer) {
        DebugMsgBox "Skipping calib (NEW PLAYER)"
        return [false, "NEW_PLAYER"]
    }

    if (!WipeoutPatchNoteShown && (!isBeta || debug)) {
        watchedVideo := ShowWipeoutTutorialPrompt()
        WipeoutPatchNoteShown := true
        IniWrite(1, iniFile, "Options", "WipeoutPatchNoteShown")
    } else
        watchedVideo := false

    recalibrationNeededFor := 0

    gtaType := getGtaType()
    potentialValues := []

    ; Initialize previous values if we have any known offsets.
    initPreviousPotentialFlagValues()

    try TogglePCSettingsWatcher(true)

    if (gtaType) {

        if (gtaType = "ENHANCED") {

            if (FlagsInitializedForGame("ENHANCED"))
                return [false, "Already calibrated for Enhanced"]

            if (FlagsInitializedForGame("LEGACY"))
                recalibrationNeededFor := "Enhanced"

        }
        else if (gtaType = "LEGACY") {

            if (FlagsInitializedForGame("LEGACY"))
                return [false, "Already calibrated for Legacy"]

            if (FlagsInitializedForGame("ENHANCED"))
                recalibrationNeededFor := "Legacy"
        }

    } else {

        potentialValues := FindPotentialWipeoutValues()

        if (potentialValues)
            DebugMsgBox Type(potentialValues) = "Array" ? ArrayToCsv(potentialValues) : potentialValues

        ; GTA isn't running.
        ;
        ; If either GTA type already has offsets, the initializer above
        ; has initialized previousPotentialFlagValues, so we're done.
        ;
        ; If neither type has offsets, DON'T return — continue into the
        ; normal calibration flow, which will wait for GTA to start.

        recalibNeeded := PotentialRecalibNeeded()
        if (recalibNeeded = 0) {
            return [false, "Gta not running, but already calibrated for either Enhanced or Legacy"]
        }
        else if (recalibNeeded = 1) {
            ArmAutoCalibOnGtaRun()
            return [false, "Gta not running, but calibration potentially needed for either Enhanced or Legacy"]
        } else if (recalibNeeded = 2) {
            ArmAutoCalibOnGtaRun()
            return [false, "Gta not running, but already calibrated for both Enhanced and Legacy"]
        }
    }

    skipToWarning := false

    ; if (debug)
    ;     MsgBox Type(potentialValues) = "Array" ? ArrayToCsv(potentialValues) : potentialValues

    calibInProgress := true
    UpdateGlobalStatus(false, , , , true)

    if (caliberatePromptRes = "No") {

        if (!recalibrationNeededFor || watchedVideo) {
            conditionalText := (watchedVideo ?
                ("Once you have finished watching the tutorial, come back to continue or skip the calibration.`n`n") :
                    ("If you'd like to disable this feature, you can select 'No' and disable it in " (
                        isStandaloneScript ?
                            "zSettings.ini" : "the misc settings tab") ".`n`n")
            )

            result := MsgBox(
                "NoSave+ needs to find the wipeout flags in your GTA V save file before it can function properly.`n`n"
                . conditionalText
                . "Would you like to continue with the calibration now?",
                "NoSave+ calibration", (watchedVideo ? 4 | 256 | 0x40 : 4 | 256 | 0x40 | 0x1000)
            )
        }
        else
            result := MsgBox(
                "NoSave+ needs to recalibrate the wipeout flags for GTA " recalibrationNeededFor ".`n`n"
                .
                "If you have already started a heist, select 'No' and finish the heist, then restart the script to begin the calibration.`n`n"
                . "Would you like to continue with the calibration now?",
                "NoSave+ calibration",
                4 | 256 | 0x40 | 0x1000
            )

        caliberatePromptRes := result
        if (result != "Yes") {
            ToggleNoSavePlus(, , true)
            calibInProgress := false
            FocusGtaIfRunning(true)
            UpdateGlobalStatus(false, , , , true)
            return [false, "Calibration cancelled by user"]
        }
    }

    TryAutoCalib() {

        binFile := GetLatestBin(gtaType)

        ; MsgBox binFile
        if (!binFile || !FileExist(binFile)) {
            LoopTillPCSettingsFound()
            return [false, "No valid pc_settings.bin file found"]
        }

        flagStart := GetFlagStartOffset(binFile)

        if (!flagStart && recalibrationNeededFor) {
            MsgBox "Error: Could not find a valid pc_settings.bin file.`n`n"
                . "Auto-calibration skipped. Continuing with manual calibration.`n`n", "NoSave+ Error", 16
            ; ToggleNoSavePlus(, , true)
            return [false, "No valid pc_settings.bin file found"]
        }

        potentialValues := FindPotentialWipeoutValues(gtaType, flagStart)

        if (FlagsInitializedForGame(gtaType)) {
            isSafe := CheckWipeoutFlag(gtaType, true)
            skipToWarning := !isSafe

            if (isSafe) {
                MsgBox "NoSave+ auto-calibration for GTA " StrTitle(gtaType) " successful.`n`n"
                . "You can now replay your heists safely.",
                "NoSave+ Calibration", 64 | 0x1000

                FocusGtaIfRunning(true)
                calibInProgress := false
                startNextSearchFromOffset := 0
                TogglePCSettingsWatcher(true)
                return [true, "Calibration success for " gtaType]
            }
        }

        return [false, "Auto-calibration unsuccessful"]
    }

    res := TryAutoCalib()

    if (res[1]) {
        ClearToolTip(17)
        return res
    }

    if (!skipToWarning) {

        gtaType := getGtaType()
        potentialValues := []

        if (!gtaType) {
            MsgBox(
                "GTA V not detected. Please start the game to continue NoSave+ calibration.",
                "NoSave+ Calibration",
                "48 T5 0x1000"
            )
            while (!gtaType) {
                if (!NoSavePlus)
                    return [false, "NoSave+ is disabled"]

                ShowCenteredToolTip "Waiting for GTA V to start", 17
                Sleep 2000
                gtaType := getGtaType()
            }

            ShowCenteredNoSaveTooltip "GTA " StrTitle(gtaType) " found. Restarting calibration in 60s", 17

            SetTimer(() => (
                ClearToolTip(17),
                CalibrateOffsets(),
                UpdateGlobalStatus(false, , , , true))
            , -60000)

            return [true, "Restarting calibration in 60s"]
        }

        FocusGtaIfRunning()
        MsgBox "Please force-save your game by pressing ALT + F4 in the game, after clicking OK.`n`n"
            . "Make sure you are in an online session (invite, public, any is fine) before you click OK.`n`n"
            . "You have 20 seconds to do this, once you click OK.`n`n"
            . "A message will appear once the calibration is successful. If it doesn't, force-save again.",
            "NoSave+ Calibration", 64

        DidPCSettingsChange() ; Initialize the last modified time so that the loop doesn't pick up the previous change.

        FocusGtaIfRunning(true)

        startTime := A_TickCount

        text := "Waiting for the game to save"
        while (A_TickCount - startTime < 20000) {
            if (!NoSavePlus)
                return [false, "NoSave+ is disabled"]

            ShowCenteredNoSaveTooltip text, 17
            Sleep 1500
            if (DidPCSettingsChange()) {

                potentialValues := FindPotentialWipeoutValues(gtaType)

                DebugMsgBox "Got " (Type(potentialValues) = "Array" ? ArrayToCsv(potentialValues) : potentialValues) " from FindPotentialWipeoutValues()"

                if (potentialValues = "NEW_PLAYER" || (Type(potentialValues) = "Array" && !potentialValues.Length)) {

                    MsgBox "NoSave+ couldn't detect a valid wipeout state.`n`n"
                        .
                        "Please start a heist (Cayo, Casino or Kortz) reach the end to allow NoSave+ to calibrate the wipeout flags.`n`n"
                        .
                        "Once you reach the end of the heist, you will see a message indicating that NoSave+ has detected the wipeout state and you can enable NoSave.`n`n"
                        .
                        "If you have already completed a heist, yet you see this message, consider restting NoSave+ and starting a new heist to allow NoSave+ to calibrate the wipeout flags.",
                        "NoSave+ Calibration", 48 | 0x1000

                    newPlayer := true
                    FocusGtaIfRunning(true)
                    ClearToolTip(17)
                    calibInProgress := false
                    UpdateGlobalStatus(false, , , , true)
                    try TogglePCSettingsWatcher(true)
                    return [false, "NEW_PLAYER"]

                } else if (potentialValues.Length > 0) {
                    break

                }
            }
        }
    }

    if (Type(potentialValues) = "Array" && potentialValues.Length > 0) {
        isSafe := skipToWarning ? false : CheckWipeoutFlag(gtaType, true)

        if (!isSafe) {
            wipeOutCheckRequired := true
            prevSafeToReplay := false
            ShowCenteredToolTip "NoSave+ detected a potential wipeout state. Attempting to reset it", 17
            res := ShowWipeoutWarning(, true)
            resetSuccess := res[1] && res[2]
            ClearToolTip(17)

            if (resetSuccess) {
                shouldInvertWipeoutOffsets := true
                calibInProgress := true
                MsgBox "Calibration complete. Wipeout flag offsets found.`n`n"
                    . "You can now replay your heist safely.", "NoSave+ calibration", 64 | 0x1000

                invertFlagsStartedAt := A_TickCount

            } else if (!skipToWarning) {
                MsgBox "Calibration failed. NoSave+ was unable to reset the wipeout state.`n`n"
                    . "Close the game and restart the script. It will attempt to recalibrate.`n`n",
                    "NoSave+ calibration Failed", 48 | 0x1000

                ToggleNoSavePlus(, , true)
                calibInProgress := false
                UpdateGlobalStatus(false, , , , true)
                return [false, "Calibration failed"]
            }
        } else {
            MsgBox "Calibration complete. Wipeout flag offsets found.`n`n"
                . "You can now replay your heist safely.", "NoSave+ calibration", "64 T5 0x1000"
        }

    } else {
        ClearToolTip(17)
        res := MsgBox(
            "Calibration failed. No wipeout flags found.`n`n"
            . "You can retry now by selecting 'Yes', or you can select 'No' if you want to do this later.`n`n"
            . "Would you like to retry the calibration now?",
            "NoSave+ calibration Failed",
            4 | 0x200 | 48 | 0x1000)

        if (res = "Yes") {
            SetTimer(() => CalibrateOffsets(), -100)
            return [false, "Retrying calibration"]
        } else
            ToggleNoSavePlus(, , true)

    }

    ClearToolTip(17)
    toggleSuccess := TogglePCSettingsWatcher(true)
    ; DebugMsgBox "Toggle success? " toggleSuccess

    startNextSearchFromOffset := 0
    calibInProgress := false
    FocusGtaIfRunning(true)
    UpdateGlobalStatus(false, , , , true)
    WriteWipeoutFlagsToIni()
    return [true, "Calibration complete"]
}

/**
 * @description Finds potential wipeout flag offsets by locating the Unix
 * timestamp region and scanning the data following it.
 * 
 * FindTimestampOffset() returns an absolute file offset:
 * - For the normal case, the returned offset is the first byte after
 *   the third timestamp.
 * - For the separated-timestamp case, the returned offset is the
 *   separated timestamp itself.
 * 
 * @param {number} gtaType - Optional GTA type.
 * @param {number} flagSearchStart - Optional starting offset for the flag search.
 * @returns {Array|string} Potential wipeout flag offsets, empty array if anything fails, or "NEW_PLAYER"
 * when the timestamp was found but no flag candidates exist yet.
 */
FindPotentialWipeoutValues(gtaType := 0, flagSearchStart := 0) {

    global lastCalib
    global startNextSearchFromOffset

    global PWFEnhanced, PWFLegacy
    global WFEnhanced, WFLegacy
    global BWFEnhanced, BWFLegacy

    potentialValues := []

    if (!gtaType)
        gtaType := getGtaType()

    if (gtaType != "ENHANCED" && gtaType != "LEGACY")
        return potentialValues

    currentBlacklist := gtaType = "ENHANCED" ? BWFEnhanced : BWFLegacy

    binFilePath := GetLatestBin(gtaType)

    if (!binFilePath)
        return potentialValues

    file := FileOpen(binFilePath, "r")

    if !file
        return potentialValues

    try {

        fileSize := file.Length

        if (fileSize <= 0x400) {
            file.Close()
            return potentialValues
        }

        file.Seek(0x400, 0)

        size := fileSize - 0x400
        data := Buffer(size)

        file.RawRead(data, size)
        file.Close()

        ; ---------------------------------------------------------------
        ; FindTimestampOffset() returns an ABSOLUTE file offset.
        ;
        ; It already accounts for the 0x400 data-header offset and returns
        ; the correct place from which flag searching should begin.
        ; ---------------------------------------------------------------

        flagSearchAbsolute := flagSearchStart ? flagSearchStart : GetFlagStartOffset(binFilePath)

        ; DebugMsgBox("Starting search from offset: 0x" Format("{:X}", flagSearchAbsolute))

        ; if (!flagSearchAbsolute) {
        ;     MsgBox "Error: Could not find the timestamp in the GTA settings file.`n`n"
        ;         . "NoSave+ will be unavailable until a valid pc_settings.bin file is found.", "NoSave+ Error", 16
        ; }

        if (!flagSearchAbsolute)
            return potentialValues

        ; Convert absolute file offset to the offset inside `data`.
        flagSearchStart := flagSearchAbsolute - 0x400

        ; Remember the absolute offset so calibration can resume from here
        ; if no candidates exist yet.
        startNextSearchFromOffset := flagSearchAbsolute

        ; ---------------------------------------------------------------
        ; Search for potential flag values.
        ;
        ; Inspect the first byte of every 8-byte value:
        ;
        ;   FLAG 00 00 00
        ;
        ; FLAG:
        ;   00
        ;   02
        ;   10
        ;   80
        ;
        ; Only the first four bytes are relevant. The next four bytes
        ; belong to the surrounding structure and are not inspected.
        ; ---------------------------------------------------------------

        if (flagSearchStart < 0 || flagSearchStart >= size)
            return "NEW_PLAYER"

        availableBytes := size - flagSearchStart

        if (availableBytes < 4)
            return "NEW_PLAYER"

        loop (((availableBytes - 4) // 0x04) + 1) {

            offset := flagSearchStart + (A_Index - 1) * 0x04

            value := NumGet(data, offset, "UChar")

            if (value != 0x00
                && value != 0x02
                && value != 0x10
                && value != 0x80)
                continue

            ; Following three bytes MUST be zero.
            if (NumGet(data, offset + 1, "UChar") != 0x00
            || NumGet(data, offset + 2, "UChar") != 0x00
            || NumGet(data, offset + 3, "UChar") != 0x00)
                continue

            realOffset := 0x400 + offset

            ; Ignore previously blacklisted offsets.
            if (currentBlacklist.Has(realOffset))
                continue

            ; DebugMsgBox "Appending potential wipeout offset: 0x" Format("{:X}", realOffset)

            potentialValues.Push(realOffset)
        }

        ; ---------------------------------------------------------------
        ; Store the newly discovered potential values.
        ; ---------------------------------------------------------------

        changed := false

        if (gtaType = "ENHANCED") {

            changed := !ArraysEqual(PWFEnhanced, potentialValues) || PWFEnhanced.Length != potentialValues.Length

            PWFEnhanced := potentialValues

        }
        else {

            changed := !ArraysEqual(PWFLegacy, potentialValues) || PWFLegacy.Length != potentialValues.Length

            PWFLegacy := potentialValues
        }

        ; ---------------------------------------------------------------
        ; No candidates yet.
        ; ---------------------------------------------------------------

        if (!potentialValues.Length) {

            DebugMsgBox "Next start offset for potential wipeout search: 0x"
                . Format("{:X}", startNextSearchFromOffset)

            return "NEW_PLAYER"
        }

        if (changed)
            WriteWipeoutFlagsToIni()

        lastCalib := A_TickCount

        try initPreviousPotentialFlagValues()

        return potentialValues

    } catch as e {

        try file.Close()

        if (debug)
            throw e
        else
            MsgBox("Error in FindPotentialWipeoutValues. Please mention this if you decide to report a bug.`n`n"
                . "Error message: " e.Message), "NoSave+ Error", 16

        return potentialValues
    }
}

/**
 * @description Checks the main wipeout flag offset first, then falls back to
 * the game-specific potential wipeout offsets if necessary.
 * 
 * @param {number} gtaType - Optional GTA type, used to locate the correct bin.
 * @param {boolean} startUpCheck - Whether this is a startup check.
 * @returns {boolean} True if the heist is safe to replay, otherwise false.
 */
CheckWipeoutFlag(gtaType := 0, startUpCheck := false, forBasic := false) {
    static lastKnownIsSafe := true, calibMsgShown := false

    global prevSafeToReplay, heistInWipeoutState
    global wipeoutFlagOffsets, startNextSearchFromOffset, newPlayer
    global WFEnhanced, WFLegacy, PWFEnhanced, PWFLegacy

    static previousPath := ""

    if (!gtaType)
        gtaType := getGtaType()

    binFilePath := GetLatestBin(gtaType)
    if (!binFilePath)
        return forBasic ? "Uninitialized" : true

    wasGtaRunning := gtaType != 0

    if (!gtaType)
        gtaType := InStr(binFilePath, "Enhanced") ? "ENHANCED" : "LEGACY"

    ; Nothing changed since the previous lookup.
    if ((!startUpCheck && !calibInProgress) && (binFilePath = previousPath) && !DidPCSettingsChange())
        return forBasic ? globalHeistState : lastKnownIsSafe

    file := FileOpen(binFilePath, "r")
    if !file
        return forBasic ? "Uninitialized" : true

    try {
        wipeoutFlagOffsets := []
        heistInWipeoutState := 0

        ; ---------------------------------------------------------------
        ; Get the game-specific main and potential offsets.
        ; ---------------------------------------------------------------

        mainOffset := 0
        potentialValues := []

        if (gtaType = "ENHANCED") {
            mainOffset := WFEnhanced
            potentialValues := PWFEnhanced
        } else if (gtaType = "LEGACY") {
            mainOffset := WFLegacy
            potentialValues := PWFLegacy
        }

        ; ---------------------------------------------------------------
        ; Check the known main offset first.
        ; ---------------------------------------------------------------
        if (mainOffset) {
            if (mainOffset + 3 < file.Length) {
                file.Seek(mainOffset, 0)

                buf := Buffer(1)
                file.RawRead(buf, 1)

                value := NumGet(buf, 0, "UChar")

                if (value = 0x02 || value = 0x10 || value = 0x80) {
                    wipeoutFlagOffsets.Push(mainOffset)
                    heistInWipeoutState := value
                }
            }
        }

        ; If the known offset found a flag, we're done.
        if (wasGtaRunning && wipeoutFlagOffsets.Length) {
            ; DebugMsgBox "Found wipeout flag at known offset: " mainOffset
            file.Close()
            previousPath := binFilePath
            lastKnownIsSafe := false

            return forBasic ? "Unsafe" : false
        }

        ; ---------------------------------------------------------------
        ; No flag at the known offset / or GTA was not running, so check the potential offsets as well.
        ;
        ; If the potential array is empty or only contains the known
        ; main offset, reseed it by scanning the current file.
        ; ---------------------------------------------------------------

        ; if (debug)
        ;     MsgBox "Before scanning for potential wipeout offsets, " potentialValues.Length " offset(s) found."

        if (potentialValues.Length <= 1) {
            FindPotentialWipeoutValues(gtaType)
            ValidatePotentialWipeoutValues(gtaType)

            if (gtaType = "ENHANCED")
                potentialValues := PWFEnhanced
            else if (gtaType = "LEGACY")
                potentialValues := PWFLegacy
        }

        ; if (debug)
        ;     MsgBox "Checking potential wipeout offsets: " potentialValues.Length " offset(s) found."

        ; ---------------------------------------------------------------
        ; Check the potential offsets.
        ; ---------------------------------------------------------------

        for _, offset in potentialValues {

            if (offset = mainOffset)
                continue

            if (offset < 0 || offset + 3 >= file.Length)
                continue

            ; DebugMsgBox "Checking potential wipeout offset: (0x" Format("{:X}", offset) ")"

            file.Seek(offset, 0)
            buf := Buffer(1)
            file.RawRead(buf, 1)
            value := NumGet(buf, 0, "UChar")

            ; Only 02, 10 and 80 are actual wipeout flags.
            if (value != 0x02 && value != 0x10 && value != 0x80)
                continue
            wipeoutFlagOffsets.Push(offset)

            if (!heistInWipeoutState)
                heistInWipeoutState := value
        }

        file.Close()

        previousPath := binFilePath

        ; Any matching flag means unsafe.
        if (wipeoutFlagOffsets.Length) {
            ; if (debug)
            ;     MsgBox "Current wipeout flags: " ArrayToCsv(wipeoutFlagOffsets)

            ; If we found actual candidates, we no longer need the
            ; timestamp-derived fallback search offset.
            if (startNextSearchFromOffset && !startUpCheck && newPlayer) {
                newPlayer := false
                if (!calibMsgShown) {
                    MsgBox "NoSave+ calibration successful. Wipeout flag offsets found.`n`n"
                        . "If you're at the end of the heist, then you might want to enable NoSave.",
                        "NoSave+ Calibration",
                        64 |
                        0x1000
                    calibMsgShown := true
                }
                startNextSearchFromOffset := 0
            }

            lastKnownIsSafe := false

            return forBasic ? "Unsafe" : false
        }

        lastKnownIsSafe := true
        return forBasic ? (potentialValues.Length ? "Safe" : "Unknown") : true

    } catch as err {
        try file.Close()
        if (debug)
            throw err
        else
            MsgBox "Error in CheckWipeoutFlag. Please mention this if you decide to report a bug.`n`n"
                . "Error message: " err.Message, "NoSave+ Error", 16
        return forBasic ? "Error" : true
    }
}

/**
 * @description Resets the heist flag in the GTA settings file to allow safe replay of heists.
 * @param {number} gtaType - Optional parameter to specify the GTA type (0 = auto-detect, LEGACY, ENHANCED). Defaults to 0.
 * @returns {boolean} - Returns true if the heist flag was successfully reset, false otherwise.
 */
ResetHeistFlag(gtaType := 0) {

    global debug, wipeoutFlagOffsets

    if (!NoSavePlus)
        return false

    if (!wipeoutFlagOffsets.Length) {
        ; DebugMsgBox "No wipeout flag offsets found. Cannot reset heist flag."
        return false
    }

    if (!gtaType)
        gtaType := getGtaType()

    try {

        binFilePath := GetLatestBin(gtaType)
        if (!binFilePath)
            return false

        file := FileOpen(binFilePath, "rw")

        if !file
            return false

        buf := Buffer(1, 0)

        for _, offset in wipeoutFlagOffsets {
            file.Seek(offset, 0)
            file.RawWrite(buf, 1)
        }

        file.Close()

    } catch as err {

        if (debug)
            MsgBox err.Message
        else
            MsgBox "An error occured while clearing cache. Please delete PC_Settings.bin file from the documents folder manually.",
                "NoSave+ Error", 16

        return false
    }

    return true
}

/**
 * @description Verifies that all stored potential wipeout offsets still
 * match the expected XX 00 00 00 structure.
 * 
 * @param {number} gtaType - Optional GTA type.
 * @param {boolean} invert - Optional parameter that removes the matching flag-like offsets and keeps the non-matching (00 00 00 00) ones instead. Defaults to false.
 * @returns {void}
 */
ValidatePotentialWipeoutValues(gtaType := 0) {
    static previousGtaType := ""

    global calibInProgress
    global PWFEnhanced, PWFLegacy
    global WFEnhanced, WFLegacy
    global BWFEnhanced, BWFLegacy
    global previousPotentialFlagValues
    global toggledWipeoutFlagOffsets, shouldInvertWipeoutOffsets, startNextSearchFromOffset, invertFlagsStartedAt

    if (!gtaType)
        gtaType := getGtaType()

    if (gtaType && (previousGtaType = ""))
        previousGtaType := gtaType

    if (gtaType && (previousGtaType != "") && (gtaType != previousGtaType) && (!calibInProgress)) {
        previousGtaType := gtaType
        previousPotentialFlagValues := Map()
        toggledWipeoutFlagOffsets := Map()
        startNextSearchFromOffset := 0

        SetTimer(() => CalibrateOffsets(), -1000)
        return
    }

    if (gtaType = "ENHANCED")
        potentialValues := PWFEnhanced
    else if (gtaType = "LEGACY")
        potentialValues := PWFLegacy
    else
        return

    if !potentialValues.Length
        return

    binFilePath := GetLatestBin(gtaType)
    if !binFilePath
        return

    file := FileOpen(binFilePath, "r")
    if !file
        return

    if (A_TickCount - invertFlagsStartedAt < 120000)
        shouldInvertWipeoutOffsets := true

    try {
        fileSize := file.Length
        data := Buffer(fileSize)
        file.RawRead(data, fileSize)
        file.Close()

        validValues := []
        blackListedValues := gtaType = "ENHANCED" ? BWFEnhanced : BWFLegacy
        blacklistedChanged := false

        for _, offset in potentialValues {

            if (offset < 0 || offset + 3 >= fileSize)
                continue

            value := NumGet(data, offset, "UChar")

            ; Candidate must still be XX 00 00 00.
            if (NumGet(data, offset + 1, "UChar") != 0x00
            || NumGet(data, offset + 2, "UChar") != 0x00
            || NumGet(data, offset + 3, "UChar") != 0x00)
                continue

            ; DebugMsgBox "Inspecting offset: (0x" Format("{:X}", offset) ") with value: (0x" Format("{:X}", value) ")`n`n"
            ; . "shouldInvertWipeoutOffsets: " shouldInvertWipeoutOffsets "`n`n"
            ; . "previousPotentialFlagValues: " MapToCsv(previousPotentialFlagValues)

            if (shouldInvertWipeoutOffsets) {
                if (value != 0x00) {
                    if (!blackListedValues.Has(offset)) {

                        DebugMsgBox "Blacklisting offset: (0x" Format("{:X}", offset) ") with value: (0x"
                        Format("{:X}", value) ")"

                        blackListedValues[offset] := true
                        blacklistedChanged := true
                    }
                }

                ; Calibration startup cleanup:
                ; remove candidates that are already flags.
                if (value = 0x00)
                    validValues.Push(offset)

            } else {

                ; -------------------------------------------------------
                ; Runtime toggle tracking.
                ; -------------------------------------------------------

                oldValue := previousPotentialFlagValues.Has(offset)
                    ? previousPotentialFlagValues[offset]
                    : -1

                isFlag := (
                    value = 0x02
                    || value = 0x10
                    || value = 0x80
                )

                wasFlag := (
                    oldValue = 0x02
                    || oldValue = 0x10
                    || oldValue = 0x80
                )

                ; DebugMsgBox "Offset: (0x" Format("{:X}", offset) ")`n"
                ; . "Old Value: (0x" Format("{:X}", oldValue) ")`n"
                ; . "New Value: (0x" Format("{:X}", value) ")`n"
                ; . "Is Flag: " isFlag "`n"
                ; . "Was Flag: " wasFlag

                ; 00 -> flag
                if (oldValue = 0x00 && isFlag) {
                    toggledWipeoutFlagOffsets[offset] := true
                    DebugMsgBox "Wipeout flag toggled at offset: (0x" Format("{:X}", offset) ")"
                }

                ; flag -> 00
                if (wasFlag
                    && value = 0x00
                    && toggledWipeoutFlagOffsets.Has(offset)) {
                    DebugMsgBox "Wipeout flag reset at offset: (0x" Format("{:X}", offset) ")"

                    if (gtaType = "ENHANCED")
                        WFEnhanced := offset
                    else if (gtaType = "LEGACY")
                        WFLegacy := offset

                    WriteWipeoutFlagsToIni()

                    ; We now have behavioral confirmation.
                    previousPotentialFlagValues.Delete(offset)
                    toggledWipeoutFlagOffsets.Delete(offset)
                }

                ; Keep valid candidates.
                if (value = 0x00 || isFlag)
                    validValues.Push(offset)

                ; Always remember current value.
                previousPotentialFlagValues[offset] := value
            }
        }

        if (shouldInvertWipeoutOffsets)
            shouldInvertWipeoutOffsets := false

        changed := validValues.Length != potentialValues.Length || blacklistedChanged

        ; PWFEnhanced := validValues
        if (changed)
            DebugMsgBox "New values: " ArrayToCsv(validValues)

        if (blackListedValues.Count)
            DebugMsgBox "Blacklisted values: " ArrayToCsv(blackListedValues)

        if (gtaType = "ENHANCED") {
            PWFEnhanced := validValues
            BWFEnhanced := blackListedValues
        }
        else if (gtaType = "LEGACY") {
            PWFLegacy := validValues
            BWFLegacy := blackListedValues
        }

        if (changed)
            WriteWipeoutFlagsToIni()

    } catch as e {
        try file.Close()
        if (debug)
            throw e
        else
            MsgBox "Error in ValidatePotentialWipeoutValues. Please mention this if you decide to report a bug.`n`n"
                . "Error message: " e.Message, "NoSave+ Error", 16
    }
}

/**
 * @description Searches for the timestamp pattern in the specified PC_Settings.bin file.
 * @param {string} binFilePath - Optional path to the PC_Settings.bin file.
 * @returns {number} Offset of the end of the timestamp pattern, or 0 if not found.
 */
GetFlagStartOffset(binFilePath := 0) {

    if (!binFilePath)
        binFilePath := GetLatestBin()

    if (!binFilePath || !FileExist(binFilePath)) {
        return 0
    }

    file := FileOpen(binFilePath, "r")

    if (!file)
        return 0

    try {
        size := file.Length

        if (size < 0x400 + 0x24)
            return 0

        data := Buffer(size)
        file.RawRead(data, size)
        file.Close()

        ; Broad range for a valid Unix timestamp.
        ; No comparison against the current time.
        minUnixTimestamp := 1356998400 ; 2013-01-01
        maxUnixTimestamp := 2147483647 ; 2038-01-19

        ; Start at 0x400, aligned to a 4-byte boundary.
        searchStart := 0x400

        loop ((size - searchStart - 0x20) // 0x04) {

            timestampStart := searchStart + (A_Index - 1) * 0x04

            timestamp1 := NumGet(data, timestampStart, "UInt")

            ; First value must simply look like a Unix timestamp.
            if (timestamp1 < minUnixTimestamp
                || timestamp1 > maxUnixTimestamp)
                continue

            ; -----------------------------------------------------------
            ; Check the expected timestamps at +0x10 and +0x20.
            ; -----------------------------------------------------------

            timestamp2Offset := timestampStart + 0x10
            timestamp3Offset := timestampStart + 0x20

            timestamp2 := NumGet(data, timestamp2Offset, "UInt")
            timestamp3 := NumGet(data, timestamp3Offset, "UInt")

            ; All three are within ±60 seconds of the first.
            secondValid := Abs(timestamp2 - timestamp1) <= 60
            thirdValid := Abs(timestamp3 - timestamp1) <= 60

            ; -----------------------------------------------------------
            ; Type 1:
            ; All three timestamps are together.
            ;
            ; Return the START of the third timestamp.
            ; -----------------------------------------------------------

            if (secondValid && thirdValid)
                return timestamp3Offset + 0x04

            ; -----------------------------------------------------------
            ; Type 2:
            ; Third timestamp is where expected, but second isn't.
            ;
            ; Search the rest of the file for the missing timestamp.
            ; It must be greater than timestamp1 and smaller than timestamp3.
            ; -----------------------------------------------------------

            if (thirdValid && !secondValid) {

                searchOffset := timestamp3Offset + 0x04

                while (searchOffset + 4 <= size) {

                    candidate := NumGet(data, searchOffset, "UInt")

                    if (candidate > timestamp1 && candidate < timestamp3)
                        return searchOffset + 0x04

                    searchOffset += 0x04
                }
            }
        }

        return 0

    } catch as err {
        try file.Close()

        if (debug)
            throw err
        else
            MsgBox "Error in GetFlagStartOffset. Please mention this if you decide to report a bug.`n`n"
                . "Error message: " err.Message, "NoSave+ Error", 16
        return 0
    }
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

/**
 * @description Checks if the GTA settings file has changed since the last check.
 * @returns {boolean} True if the settings file has changed, false otherwise.
 */
DidPCSettingsChange() {
    global pcSettingsPath, pcSettingsLastModified, prevSafeToReplay, noSave, wipeOutCheckRequired, hackInProgress

    if (!FileExist(pcSettingsPath) || hackInProgress)
        return false

    modified := FileGetTime(pcSettingsPath, "M")

    if (modified != pcSettingsLastModified) {
        pcSettingsLastModified := modified
        return true
    }

    return false

}

ArmAutoCalibOnGtaRun() {
    if (!NoSavePlus)
        return

    gtaType := getGtaType()
    if (gtaType) {
        ClearToolTip(17)
        initPreviousPotentialFlagValues()
        CalibrateOffsets()
    } else {
        ShowCenteredNoSaveTooltip "Waiting for GTA to start to calibrate NoSave+ wipeout flags", 17
        SetTimer(() => ArmAutoCalibOnGtaRun(), -2000)
    }
}

/**
 * @description Toggles the PC settings watcher to monitor changes in the GTA settings file and validate the wipeout state.
 * @param {string} shouldEnable - If true, enables the watcher; if false, disables it. Defaults to true.
 * @returns {boolean} True if the watcher was successfully enabled or disabled, false otherwise.
 */
TogglePCSettingsWatcher(shouldEnable) {
    static settingsChangedFnBasic := CheckPCSettingsChangedBasic
    static settingsChangedFnAdvanced := CheckPCSettingsChangedAdvanced
    global pcSettingsPath, pcSettingsLastModified, NoSavePlus, globalHeistState

    SetTimer(settingsChangedFnBasic, 0)
    SetTimer(settingsChangedFnAdvanced, 0)

    if (!shouldEnable) {
        return true
    }

    pcSettingsPath := GetLatestBin()

    if (!pcSettingsPath) {
        globalHeistState := "Uninitialized"
        LoopTillPCSettingsFound()
        return false
    }

    pcSettingsLastModified := FileGetTime(pcSettingsPath, "M")

    if (NoSavePlusBasic)
        SetTimer(settingsChangedFnBasic, 2000)
    else
        SetTimer(settingsChangedFnAdvanced, 2000)

    return true
}

LoopTillPCSettingsFound() {
    if (!NoSavePlus)
        return

    pcSettingsPath := GetLatestBin()

    if (!pcSettingsPath) {
        SetTimer(() => LoopTillPCSettingsFound(), -2000)
    } else {
        if (NoSavePlusBasic)
            TogglePCSettingsWatcher(true)
        else
            CalibrateOffsets()
    }
}

/**
 * @description Checks if the GTA settings file has changed and validates the wipeout state accordingly.
 * If the settings file has changed, it checks if the wipeout state is safe to replay and updates the global status.
 * If recalibration is needed, it finds potential wipeout values and checks the wipeout flag again.
 */
CheckPCSettingsChangedBasic() {

    static lastKnownFileSize := 0
    static lastKnownFilePath := ""

    global pcSettingsPath, pcSettingsLastModified, prevSafeToReplay, wipeOutCheckRequired, hackInProgress, noSave
    global calibInProgress, lastCalib, startNextSearchFromOffset, globalHeistState

    if (!NoSavePlus)
        return

    if (!FileExist(pcSettingsPath)) {
        globalHeistState := "Uninitialized"
        return
    }

    if (hackInProgress)
        return

    modified := FileGetTime(pcSettingsPath, "M")
    newFileSize := FileGetSize(pcSettingsPath)

    ; Reset the stored file size when switching between PC_Settings.bin files.
    if (pcSettingsPath != lastKnownFilePath) {
        lastKnownFilePath := pcSettingsPath
        lastKnownFileSize := newFileSize
    }

    oldFileSize := lastKnownFileSize
    sizeChanged := newFileSize != oldFileSize
    modifiedChanged := modified != pcSettingsLastModified

    ; Remember the new file state.
    lastKnownFileSize := newFileSize

    ; Validate the existing candidates when the file was modified.
    if (modifiedChanged)
        ValidatePotentialWipeoutValues()

    ; A file-size change means we should rescan.
    if ((startNextSearchFromOffset || sizeChanged)
    && !calibInProgress
    && (A_TickCount - lastCalib > 30000)) {
        FindPotentialWipeoutValues()
    }

    prevGlobalHeistState := globalHeistState
    globalHeistState := CheckWipeoutFlag(0, false, true)

    ; ShowCenteredNoSaveTooltip "previous: " prevGlobalHeistState "`ncurrent: " globalHeistState, 17

    if (prevGlobalHeistState != globalHeistState) {
        UpdateGlobalStatus(false, , , , true)
    }
}

/**
 * @description Checks if the GTA settings file has changed and validates the wipeout state accordingly.
 * If the settings file has changed, it checks if the wipeout state is safe to replay and updates the global status.
 * If recalibration is needed, it finds potential wipeout values and checks the wipeout flag again.
 */
CheckPCSettingsChangedAdvanced() {

    static lastKnownHeist := 0
    static tooltipShown := false
    static lastKnownFileSize := 0
    static lastKnownFilePath := ""

    global pcSettingsPath, pcSettingsLastModified, prevSafeToReplay, wipeOutCheckRequired, hackInProgress, noSave
    global calibInProgress, lastCalib, startNextSearchFromOffset

    if (!NoSavePlus)
        return

    if (!FileExist(pcSettingsPath) || hackInProgress)
        return

    modified := FileGetTime(pcSettingsPath, "M")
    newFileSize := FileGetSize(pcSettingsPath)

    ; Reset the stored file size when switching between PC_Settings.bin files.
    if (pcSettingsPath != lastKnownFilePath) {
        lastKnownFilePath := pcSettingsPath
        lastKnownFileSize := newFileSize
    }

    oldFileSize := lastKnownFileSize
    sizeChanged := newFileSize != oldFileSize
    modifiedChanged := modified != pcSettingsLastModified

    ; Nothing changed.
    if (!modifiedChanged && !sizeChanged)
        return

    ; Remember the new file state.
    lastKnownFileSize := newFileSize

    ; Validate the existing candidates when the file was modified.
    if (modifiedChanged)
        ValidatePotentialWipeoutValues()

    isSafe := CheckWipeoutFlag()

    ; A safe state or a file-size change means we should rescan.
    needsReScan := isSafe || sizeChanged

    if ((startNextSearchFromOffset || needsReScan)
    && !calibInProgress
    && (A_TickCount - lastCalib > 60000)) {

        DebugMsgBox(
            "Recalibrating wipeout flags due to potential changes in GTA settings file.`n`n"
            . "Reasons:`n"
            . "- startNextSearchFromOffset: " startNextSearchFromOffset "`n"
            . "- calibInProgress: " calibInProgress "`n"
            . "- lastCalib: " lastCalib "`n"
            . "- A_TickCount: " A_TickCount
            . "`nTruthy: (" startNextSearchFromOffset " || " needsReScan ") && "
            . (!calibInProgress)
            . " && (" A_TickCount - lastCalib " > 60000)"
        )

        FindPotentialWipeoutValues()
        isSafe := CheckWipeoutFlag()
    }

    ; DebugMsgBox "IsSafe: " isSafe "`n"
    ;     . "prevSafeToReplay: " prevSafeToReplay "`n"
    ;     . "wipeOutCheckRequired: " wipeOutCheckRequired "`n"

    if (isSafe) {

        if (wipeOutCheckRequired) {
            ToggleNoSaveStatus(, , true)
        }
        else if (tooltipShown && prevSafeToReplay && isGtaRunning()) {
            ShowCenteredNoSaveTooltip "Wipeout state existn't anymore, enjoy :]", 17
            ClearToolTip(17, 5000)
        }

        tooltipShown := false
        lastKnownHeist := 0

    }
    else if ((lastKnownHeist && (lastKnownHeist != heistInWipeoutState)) || !tooltipShown && !noSave && !isSafe &&
    prevSafeToReplay) {

        tooltipShown := true
        lastKnownHeist := heistInWipeoutState
        heist := GetWipeoutHeistName(heistInWipeoutState, 0)
        heistText := heist ? Trim(heist) " wipeout " : "Wipeout "
        ShowCenteredNoSaveTooltip heistText "state detected. You might want to enable NoSave :]", 17
    }
}

/**
 * @description Initializes the previous potential flag values for the current GTA type.
 * Determines the GTA type and retrieves the latest pc_settings.bin file to read the potential flag values.
 * @returns {boolean} True if the previous potential flag values were successfully initialized, false otherwise.
 */
initPreviousPotentialFlagValues() {
    global PWFEnhanced, PWFLegacy
    global WFEnhanced, WFLegacy
    global previousPotentialFlagValues

    gtaType := getGtaType()

    ; Game isn't running, so determine the GTA type from the bin path.
    if (!gtaType) {
        binFilePath := GetLatestBin()

        if (!binFilePath)
            return false

        pathLower := StrLower(binFilePath)

        if InStr(pathLower, "enhanced")
            gtaType := "ENHANCED"
        else if InStr(pathLower, "gta")
            gtaType := "LEGACY"
        else
            return false
    }
    else {
        binFilePath := GetLatestBin(gtaType)

        if (!binFilePath)
            return false
    }

    if (gtaType = "ENHANCED") {
        potentialValues := PWFEnhanced.Length
            ? PWFEnhanced
                : (WFEnhanced ? [WFEnhanced] : [])
    }
    else if (gtaType = "LEGACY") {
        potentialValues := PWFLegacy.Length
            ? PWFLegacy
                : (WFLegacy ? [WFLegacy] : [])
    }
    else {
        return false
    }

    ; DebugMsgBox "Potential wipeout flag offsets for GTA type: " gtaType "`n`n"
    ;     . "Potential wipeout flag offsets: " ArrayToCsv(potentialValues)

    ; Nothing to initialize from.
    if !potentialValues.Length
        return false

    file := FileOpen(binFilePath, "r")

    if !file
        return false

    try {
        fileSize := file.Length
        data := Buffer(fileSize)
        file.RawRead(data, fileSize)
        file.Close()

        previousPotentialFlagValues := Map()

        for _, offset in potentialValues {
            if (offset >= 0 && offset < fileSize)
                previousPotentialFlagValues[offset] := NumGet(data, offset, "UChar")
        }

        ; DebugMsgBox "Initialized previous potential flag values for GTA type: " gtaType "`n`n"
        ;     . "Previous potential flag values: " MapToCsv(previousPotentialFlagValues)

        return previousPotentialFlagValues.Count > 0
    }
    catch as e {
        try file.Close()
        if (debug)
            throw e
        else
            MsgBox("Error in initPreviousPotentialFlagValues. Please mention this if you decide to report a bug.`n`n"
                . "Error message: " e.Message, "NoSave+ Error", 16)
        return false
    }
}

/**
 * @description Writes the current wipeout flags to the ini file.
 * Deletes the potential wipeout flag keys if they are empty.
 * @returns {void}
 */
WriteWipeoutFlagsToIni() {
    global iniFile, WFEnhanced, WFLegacy, PWFEnhanced, PWFLegacy, BWFEnhanced, BWFLegacy

    ; DebugMsgBox "Writing wipeout flags to ini:`n`n"
    ;     . "WFEnhanced: " WFEnhanced "`n"
    ;     . "WFLegacy: " WFLegacy "`n"
    ;     . "PWFEnhanced: " ArrayToCsv(PWFEnhanced) "`n"
    ;     . "PWFLegacy: " ArrayToCsv(PWFLegacy)

    ; DebugMsgBox "Writing to: " iniFile

    if (WFEnhanced)
        IniWrite(WFEnhanced, iniFile, "WipeoutFlags", "WFEnhanced")

    if (WFLegacy)
        IniWrite(WFLegacy, iniFile, "WipeoutFlags", "WFLegacy")

    if (PWFEnhanced.Length)
        IniWrite(ArrayToCsv(PWFEnhanced), iniFile, "WipeoutFlags", "PWFEnhanced")
    else
        IniDelete(iniFile, "WipeoutFlags", "PWFEnhanced")

    if (PWFLegacy.Length)
        IniWrite(ArrayToCsv(PWFLegacy), iniFile, "WipeoutFlags", "PWFLegacy")
    else
        IniDelete(iniFile, "WipeoutFlags", "PWFLegacy")

    if (BWFEnhanced.Count)
        IniWrite(MapToCsv(BWFEnhanced), iniFile, "WipeoutFlags", "BWFEnhanced")
    else
        IniDelete(iniFile, "WipeoutFlags", "BWFEnhanced")

    if (BWFLegacy.Count)
        IniWrite(MapToCsv(BWFLegacy), iniFile, "WipeoutFlags", "BWFLegacy")
    else
        IniDelete(iniFile, "WipeoutFlags", "BWFLegacy")
}

/**
 * @description Clears the wipeout flags from the ini file for the specified GTA type.
 * @param {number} gtaType - Optional GTA type (0 = auto-detect, LEGACY, ENHANCED). Defaults to 0.
 */
ClearWipeoutFlagsFromIni(gtaType := 0, all := false) {
    global iniFile, WFEnhanced, WFLegacy, PWFEnhanced, PWFLegacy

    if (!gtaType && !all)
        gtaType := getGtaType()

    ; DebugMsgBox "Clearing wipeout flags from ini for GTA type: " gtaType

    if (gtaType = "ENHANCED" || all) {
        WFEnhanced := 0
        PWFEnhanced := []
        IniDelete(iniFile, "WipeoutFlags", "WFEnhanced")
        IniDelete(iniFile, "WipeoutFlags", "PWFEnhanced")
        IniDelete(iniFile, "WipeoutFlags", "BWFEnhanced")

    }
    if (gtaType = "LEGACY" || all) {
        WFLegacy := 0
        PWFLegacy := []
        IniDelete(iniFile, "WipeoutFlags", "WFLegacy")
        IniDelete(iniFile, "WipeoutFlags", "PWFLegacy")
        IniDelete(iniFile, "WipeoutFlags", "BWFLegacy")

    }
}

/**
 * @description Checks if the wipeout flags have been initialized for the specified GTA type.
 * @param {number} gtaType - Optional GTA type (0 = auto-detect, LEGACY, ENHANCED). Defaults to 0.
 * @returns {boolean} - Returns true if the wipeout flags are initialized, false otherwise.
 */
FlagsInitializedForGame(gtaType := 0) {
    global WFEnhanced, WFLegacy, PWFEnhanced, PWFLegacy, NoSavePlus

    if (!NoSavePlus)
        return true ; NoSave+ is disabled, so no need to check flags.

    if (!gtaType)
        gtaType := getGtaType()

    if (gtaType = "ENHANCED")
        return WFEnhanced || PWFEnhanced.Length
    else if (gtaType = "LEGACY")
        return WFLegacy || PWFLegacy.Length

    ; If neither of the game is running, return Any(flags)
    return WFEnhanced || WFLegacy || PWFEnhanced.Length || PWFLegacy.Length
}

/**
 * @description Determines if recalibration of the wipeout flags is needed based on the existence of flags and bin files for both GTA types.
 * @returns {number} - Returns -1 if neither game has flags, 0 if only one game has flags, 1 if both games have flags but one is missing a bin file, and 2 if both games have flags and bin files.
 */
PotentialRecalibNeeded() {
    enhancedFlagsExist := FlagsInitializedForGame("ENHANCED")
    legacyFlagsExist := FlagsInitializedForGame("LEGACY")

    enhancedBinExists := !!GetLatestBin("ENHANCED")
    legacyBinExists := !!GetLatestBin("LEGACY")

    ; Both games have flags
    if (enhancedFlagsExist && legacyFlagsExist)
        return 2

    ; Neither game has flags
    if (!enhancedFlagsExist && !legacyFlagsExist)
        return -1

    ; Only Enhanced has flags
    if (enhancedFlagsExist)
        return legacyBinExists ? 1 : 0

    ; Only Legacy has flags
    if (legacyFlagsExist)
        return enhancedBinExists ? 1 : 0

    return -1
}

/**
 * @description Kills the GTA process and resets the heist flag in the settings file to allow safe replay of heists.
 * @returns {array} An array containing two boolean values: [killed, flagResetSuccess]
 */
KillGta() {
    global noSave, shouldInvertWipeoutOffsets, invertFlagsStartedAt

    ShowCenteredNoSaveTooltip "Attempting to kill GTA V", 17
    killed := false
    flagResetSuccess := false
    killedGtaType := getGtaType()
    wasGtaRunning := killedGtaType != 0
    if pid := ProcessExist("GTA5.exe") {
        ProcessClose(pid)
        ShowCenteredNoSaveTooltip "Waiting for GTA V to close", 17
        ProcessWaitClose(pid, 10)
        killed := !ProcessExist(pid)
    }
    else if pid := ProcessExist("GTA5_Enhanced.exe") {
        ProcessClose(pid)
        ShowCenteredNoSaveTooltip "Waiting for GTA V Enhanced to close", 17
        ProcessWaitClose(pid, 10)
        killed := !ProcessExist(pid)
    }

    flagResetSuccess := ResetheistFlag(killedGtaType) ; Reset the flag anyway
    ; flagResetSuccess := false

    if (killed) {
        if (flagResetSuccess) {
            ShowCenteredNoSaveTooltip("GTA V killed and wipeout state cleared", 17)
            shouldInvertWipeoutOffsets := true
            invertFlagsStartedAt := A_TickCount
        }
        else
            ShowCenteredNoSaveTooltip("GTA V killed", 17)
    } else if (wasGtaRunning) {
        ShowCenteredNoSaveTooltip("Failed to kill GTA V", 17)
    } else {
        if (flagResetSuccess)
            ShowCenteredNoSaveTooltip("GTA V not running, but wipeout state cleared", 17)
        else
            ShowCenteredNoSaveTooltip("GTA V not running", 17)
    }

    SetTimer(() => ToolTip("", , , 17), -2000)

    return [killed, flagResetSuccess]

}

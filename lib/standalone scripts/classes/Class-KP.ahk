; class start
; DO NOT REMOVE THE ABOVE LINE - REQUIRED TO AUTOMATE BUILDING OF CLASSES AS STANDALONE SCRIPTS
/**
 * @description Keypad solver class.
 * Handles anchor detection, grid detection, stabilization, and column selection for
 * the Diamond Casino keypad hack.
 * 
 * ### FLOW:
 * ```text
 * switchToAuto()/switchToManual() → findAnchor()/tryOpenCV() → start MainLoop(timer)
 * 
 * MainLoop():
 *   validateAnchor()                              ; ensure UI valid (loss → Idle/reset)
 *   
 *   if useOpenCv/highRes:
 *     tryOpenCV()                                 ; OpenCV anchor → REQ_KEYPAD → parseOpenCVGrid()
 *     if not stabilized:
 *       OpenCVStabilizationCheck()
 *     else:
 *       (AUTO)   ringDetected_AutoSelectOpenCV()
 *       (MANUAL) isCurrentColSelectedOpenCV()
 * 
 *   else:
 *     GridDetect()                                ; detect all columns/rows (multi-pass)
 *     StabilizationCheck()                        ; wait until grid stable (2s)
 * 
 *     (AUTO)   ringDetected_AutoSelect()
 *         → detect ring → SelectCurrentCol()
 *     (MANUAL) isCurrentColSelected()             ; wait for user selection
 * 
 *       SelectCurrentCol() 
 *         → move (Up/Down) + Enter
 *       → isColSelected() → confirm via
 *         ScanColumnImage()
 * 
 *    if all columns done → ResetState()
 * 
 * Destroy()/Idle() → stop + clear state 
 * ```
 * 
 * ### Pipeline:
 * OpenCV / Anchor → OpenCV GridDetect/Stabilize/Ring/Select OR AHK GridDetect → Stabilize → Detect Ring → Select → Repeat
 */
class KeypadSolver {
    needStatusUpdate := true

    keyImgPath := ""
    mode := "idle"
    scrH := A_ScreenHeight
    scrW := A_ScreenWidth
    visibleWidth := 0
    widthOffset := 0

    lastDetectionTime := 0

    baseX := 0
    baseY := 0
    spacing := 0
    searchRadiusX := 0
    searchRadiusY := 0
    circleRadius := 0
    anchorLastSeen := 0
    prevFoundPixel := 0
    prevRingRow := 0
    delay := 0
    cvGridStableSince := 0
    cvGridSignature := ""
    cvNoCircleSince := 0
    kpFails := 0

    timeOut := 10000
    primaryAnchorTolerance := 10
    gridTolerance := 50

    colsCount := 6
    rowsCount := 5
    cols := Map()
    colDetectCount := Map()

    stabilized := false
    handoffPending := false
    gridFilledOnce := false
    foundAnchor := false
    isBusy := false
    isShuttingDown := false
    autoStarted := false
    isKortzHeist := false

    baseX_ratio := 0.26
    baseY_ratio := 0.33
    base_x1_imgSearch := 0.237
    base_y1_imgSearch := 0.275
    base_x2_imgSearch := 0.285
    base_y2_imgSearch := 0.769

    __New(delay, updateGlobalStatus, prevFoundPixel, folderPath := "", highRes := false, engine :=
        OPENCV_ENGINE) {

        this.delay := delay
        this.folder := folderPath != "" ? folderPath : folder
        this.prevFoundPixel := prevFoundPixel
        this.highRes := highRes
        this.useOpenCv := engine == OPENCV_ENGINE

        SetKeyDelay(delay, delay)
        this.searchRadiusX := Round(this.scrW * 0.015) ; ~30px at 1920 width
        this.searchRadiusY := Round(this.scrH * 0.015) ; ~30px at 1080 height

        this.visibleWidth := this.scrH * (16 / 9)
        this.widthOffset := (this.scrW - this.visibleWidth) / 2

        this.baseXImg := Round(this.visibleWidth * this.base_x1_imgSearch + this.widthOffset)
        this.baseYImg := Round(this.scrH * this.base_y1_imgSearch)

        this.spacing := Round(this.visibleWidth * (108 / 1920))
        this.circleRadius := Round(this.visibleWidth * (84 / 1920))

        this.keyImgPath := this.folder "key.png"

        this.baseX := Round(this.visibleWidth * this.baseX_ratio + this.widthOffset)
        this.baseY := Round(this.scrH * this.baseY_ratio)

        this.baseXImg := Round(this.visibleWidth * this.base_x1_imgSearch + this.widthOffset)
        this.baseYImg := Round(this.scrH * this.base_y1_imgSearch)

        this.baseXImg2 := Round(this.visibleWidth * this.base_x2_imgSearch + this.widthOffset)
        this.baseYImg2 := Round(this.scrH * this.base_y2_imgSearch)

        this.fnMainLoop := this.MainLoop.Bind(this)
        this.fnCheckFalsePositive := this.CheckFalsePositive.Bind(this)

        this.Idle()
    }

    /**
     * @callback
     * Sets the key delay for input. Used by the main script to
     * configure the solver's input timing on changes to the delay input in the GUI.
     * 
     * @param {number} delayMs - Delay in milliseconds
     */
    setKeyDelay(delayMs) {
        this.delay := delayMs
    }

    /**
     * Sets the engine to use for detection.
     * 1 for OpenCV, 0 for AHK.
     * @param engine 
     */
    setEngine(engine) {
        this.kpFails := 0
        this.useOpenCv := engine == OPENCV_ENGINE
    }

    /**
     * Sets the solver to idle mode, clears tooltips and resets the state.
     */
    Idle() {
        this.mode := "idle"
        SetTimer this.fnMainLoop, 0
        SetTimer this.fnCheckFalsePositive, 0
        this.prevRingRow := 1

        this.clearAll()
        updateGlobalStatus(false, , , "Keypad.Idle()") ; Tooltip replacement
        this.stabilized := false
        this.gridFilledOnce := false
        this.lastDetectionTime := 0
        this.cvGridSignature := ""
        this.cvGridStableSince := 0
        this.cvNoCircleSince := 0
        this.cols := Map()
    }

    Destroy() {
        ;  reset internal state
        this.cols := Map()
        this.mode := "idle"
        this.stabilized := false
        this.gridFilledOnce := false
        this.handoffPending := false
        this.foundAnchor := false
        this.anchorLastSeen := 0
        this.cvGridSignature := ""
        this.cvGridStableSince := 0
        this.cvNoCircleSince := 0
        this.isShuttingDown := true

        ;  stop timer (critical)
        try SetTimer this.fnMainLoop, 0
        try SetTimer this.fnCheckFalsePositive, 0

        loop 19
            Tooltip("", , , A_Index)
    }

    /**
     * Starts manual mode with the given anchor pixel coordinates, bypassing the initial anchor search.
     * Used by the main script to immediately start manual mode
     * when the main script auto-detects one of the anchor pixels.
     * @param {object} anchorPixelCoords - Anchor pixel coordinates
     */
    autoStartManual(anchorPixelCoords) {
        this.autoStarted := true
        this.prevFoundPixel := anchorPixelCoords
        this.switchToManual(true)

        SetTimer this.fnCheckFalsePositive, 0
        SetTimer this.fnCheckFalsePositive, -5000
    }

    /**
     * Checks for false positives and resets if anchor is lost during auto-start.
     */
    CheckFalsePositive() {
        if (this.isShuttingDown || this.mode != "manual" || !this.autoStarted)
            return
        if (!this.foundAnchor) {
            ResetHackMode()
            this.Idle()
        }
    }

    /**
     * Switches solver to auto mode, finds anchor, and starts main loop timer. 
     * Used by the auto mode hotkey.
     */
    switchToAuto(*) {
        if (this.autoStarted)
            this.autoStarted := false

        if (this.mode == "auto")
            return

        SetTimer this.fnCheckFalsePositive, 0
        this.mode := "auto"
        SetTimer this.fnMainLoop, 0
        updateGlobalStatus(this.foundAnchor, , , "Keypad.switchToAuto()")

        this.findAnchor() ; Immediate anchor check before starting timers

        this.handoffPending := true
        SetTimer this.fnMainLoop, 100

    }

    /**
     * Switches solver to manual mode, finds anchor, and starts main loop timer.
     * Used by the manual mode hotkey.
     */
    switchToManual(autoStart := false, *) {
        if (this.autoStarted && !autoStart)
            this.autoStarted := false

        if (this.mode == "manual")
            return

        this.showMapIfStabilized() ; Show row mapping during handoff
        this.showKeys() ; Show keys during handoff

        SetTimer this.fnCheckFalsePositive, 0
        this.mode := "manual"
        SetTimer this.fnMainLoop, 0
        updateGlobalStatus(this.foundAnchor, , , "Keypad.switchToManual()")

        this.findAnchor() ; Immediate anchor check before starting timers

        this.handoffPending := true
        SetTimer this.fnMainLoop, 200

    }

    /**
     * Attempts to detect keypad using OpenCV methods (detect_keypad, detect_ring, is_column_selected).
     * Returns true if OpenCV detection succeeded and handled the detection logic, false otherwise.
     * @returns {boolean}
     */
    tryOpenCV() {
        if (!this.useOpenCv)
            return false

        try {
            ; Verify anchor is still present using OpenCV
            this.foundAnchor := GetResFromOpenCV(OpenCVCmd.KEYPAD_ANCHOR)
            ; Stop execution to avoid stale tooltips on the screen
            if (this.isShuttingDown)
                return
            ; ShowCenteredToolTip this.foundAnchor, 15
            if (!this.foundAnchor || this.foundAnchor == "ERR") {
                this.foundAnchor := false
                this.needStatusUpdate := true
                this.prevFoundPixel := 0
                return false
            }
            this.anchorLastSeen := A_TickCount
            if (debug)
                CustomTooltip "[class (kp) | opencv] Keypad anchor found!", 0, 0, 18

            ; Detect all columns and rows using OpenCV
            gridResult := GetResFromOpenCV(OpenCVCmd.KEYPAD, Map("isKortzHeist", this.isKortzHeist))
            rows := StrSplit(Trim(gridResult), ",")
            if (rows.Length >= 5) {
                this.colsCount := rows.Length
                if (this.colsCount = 5 && !this.isKortzHeist) {
                    ; MsgBox "Setting kortzheist to true"
                    this.isKortzHeist := true
                }
            }

            ; MsgBox gridResult
            if (gridResult = OpenCVCmd.ERRMSG) {
                if (debug)
                    MsgBox "grid threw"
                this.foundAnchor := false
                this.needStatusUpdate := true
                return false
            }

            if (this.autoStarted)
                this.autoStarted := false

            if (this.needStatusUpdate && this.foundAnchor) {
                updateGlobalStatus(true, , , "Keypad.tryOpenCV()", true)
                this.needStatusUpdate := false
            }

            ; Parse grid detection result while circles are still visible.
            if (!this.stabilized && gridResult != "-1")
                this.parseOpenCVGrid(gridResult)

            ; Check OpenCV-specific stabilization: only mark stable after 2s of continuous -1.
            if (!this.stabilized) {
                this.OpenCVStabilizationCheck(gridResult)
                return true
            }

            ; If stabilized, detect ring and handle selection
            if (this.mode == "manual") {
                this.isCurrentColSelectedOpenCV()
            } else if (this.mode == "auto" && isGtaFocused(true, true)) { ; Only auto-select if GTA is focused to avoid sending unintended inputs
                this.ringDetected_AutoSelectOpenCV()
            }

            return true
        } catch {
            return false
        }
    }

    /**
     * @hotloop
     * Unified loop for both auto and manual keypad solving.
     * Only runs the detection logic for the current mode.
     * Should be called by a timer, does NOT handle timer setup or mode switching.
     */
    MainLoop() {
        global isStandaloneScript

        if (this.mode == "idle" || this.isShuttingDown)
            return

        if (this.isBusy || this.isShuttingDown) {
            ; Skip overlapping timer ticks while a previous iteration is still running.
            return
        }

        this.isBusy := true
        try {

            this.checkTimeout()
            ; Try OpenCV detection if enabled, fallback to AHK only if highRes is false
            cvWorked := this.tryOpenCV()

            if (cvWorked) {
                this.isBusy := false
                return
            }

            if (this.highRes || isStandaloneScript) {
                ; OpenCV failed, but fallback is not allowed
                this.isBusy := false
                return
            } else if (debug)
                ShowCenteredToolTip "Using AHK detection", 17

            this.validateAnchor()

            if (!this.foundAnchor) {
                this.isBusy := false
                return
            }

            if (this.mode == "manual") {
                if (this.handoffPending) {
                    this.ShowRingMap() ; Show row mapping during handoff
                    this.handoffPending := false
                }

                if (!this.stabilized) {
                    this.GridDetect()
                    this.StabilizationCheck()
                    if (!this.cols.Count == 6) {
                        this.kpFails++
                        if (this.kpFails >= 3) {
                            if (!isGtaFocused(true)) {
                                ResetHackMode()
                                return
                            }
                            this.kpFails := 0
                            UseOpenCVEngineCallback()
                        }
                    } else {
                        this.kpFails := 0
                    }
                } else {
                    this.isCurrentColSelected()
                }

            } else if (this.mode == "auto") {

                if (!this.stabilized) {
                    this.GridDetect()
                    this.StabilizationCheck()
                } else {
                    if (isGtaFocused(true, true)) ; Only auto-select if GTA is focused to avoid sending unintended inputs
                        this.ringDetected_AutoSelect()
                }
            }
        } finally {
            this.isBusy := false
        }
    }

    /**
     * Validates the presence of the anchor and updates the global status accordingly.
     * If the anchor is lost for 10s, resets the hack mode and returns to idle.
     * @returns {boolean}
     */
    validateAnchor(*) {

        if (this.mode == "idle")
            return false

        if this.findAnchor() {
            if (this.needStatusUpdate && this.foundAnchor) {
                updateGlobalStatus(true, , , "Keypad.validateAnchor()", true)

                this.needStatusUpdate := false
            }
            this.anchorLastSeen := A_TickCount
            return true
        }

        ; Anchor lookup missed this tick: mark as lost now so timeout logic
        ; can consistently represent the real state.
        this.foundAnchor := false

        if (this.anchorLastSeen == 0) {
            return false

        }
        return false
    }

    checkTimeout() {
        if (this.mode == "idle" || this.foundAnchor)  ; Timeout status should only display while anchor is currently lost.
            return

        if (this.anchorLastSeen != 0) {
            this.clearAll()
            timeLeft := Integer((this.timeOut - (A_TickCount - this.anchorLastSeen)) / 1000) + 1
            updateGlobalStatus(false, true, timeLeft, "Keypad.checkTimeout()")
            this.needStatusUpdate := true
            if (this.anchorLastSeen != 0 && (A_TickCount - this.anchorLastSeen > this.timeOut)) {
                ResetHackMode()
                this.Idle()
                this.anchorLastSeen := 0
            }
        }

        return
    }

    /**
     * Checks if all columns are detected and stable for 2 seconds.
     * If so, marks the grid as stabilized and triggers auto-hack or manual selection loop.
     */
    StabilizationCheck() {
        if this.stabilized
            return

        allDetected := true
        loop this.colsCount {
            col := A_Index
            if !this.cols.Has(col) || !this.cols[col].HasOwnProp("row") {
                allDetected := false
                break
            }
        }
        if !allDetected
            return
        if (A_TickCount - this.lastDetectionTime > 2000) {

            this.showMapIfStabilized()

            if this.ringDetected_AutoSelect() {
                this.stabilized := true
                this.handoffPending := true
                this.showKeys()
            }
            if (debug)
                ShowCenteredToolTip "Stabilized? " this.stabilized, 19

        }
    }

    /**
     * Finds the keypad anchor using image search, with fallback to cached pixel.
     * Found anchor coordinates are stored in this.prevFoundPixel for future quick searches.
     * Uses a two-pass search strategy: first checks a small area around the last known anchor position,
     * then falls back to searching the entire expected region if not found.
     * @returns {object|boolean} Anchor coordinates if found, false otherwise
     */
    findAnchor() {
        global cachedKeypadAnchor

        static x1 := A_ScreenWidth * 0.5
        static y1 := A_ScreenHeight * 0.1
        static x2 := A_ScreenWidth * 0.73
        static y2 := A_ScreenHeight * 0.17
        static lastCalled := 0

        if (this.highRes)
            return false

        Tooltip "", , , 18
        if (A_TickCount - lastCalled < 1000 && this.foundAnchor) {
            return this.prevFoundPixel
        }

        lastCalled := A_TickCount

        localSearchSize := 20
        kpFound := false
        kpPx := 0, kpPy := 0

        try {
            ;  try cached pixel area first (ImageSearch in a small region around cached pixel)
            if (IsObject(this.prevFoundPixel) && this.prevFoundPixel.x && this.prevFoundPixel.y) {
                cx := this.prevFoundPixel.x, cy := this.prevFoundPixel.y
                sx1 := Max(cx - localSearchSize, 0)
                sy1 := Max(cy - localSearchSize, 0)
                sx2 := Min(cx + localSearchSize, x2)
                sy2 := Min(cy + localSearchSize, y2)

                if (sx1 <= sx2 && sy1 <= sy2) {
                    kpFound := ImageSearch(&kpPx, &kpPy, sx1, sy1, sx2, sy2, "*" this.primaryAnchorTolerance " " this.folder "anchor.png"
                    )
                }
                if (kpFound && debug) {
                    CustomTooltip "Keypad anchor (cached)!", kpPx + 10, kpPy, 18
                }
            }
        } catch {
            cachedFingerprintAnchor := 0 ; Reset cache on error to prevent repeated failures
        }

        ; if not found, scan the full region (ImageSearch)
        if (!kpFound) {
            kpFound := ImageSearch(&kpPx, &kpPy, x1, y1, x2, y2, "*" this.primaryAnchorTolerance " " this.folder "anchor.png"
            )
            if (kpFound && debug) {
                CustomTooltip "[class] Keypad anchor found!", kpPx + 10, kpPy, 18
            }
        }

        if (kpFound) {
            this.prevFoundPixel := { x: kpPx, y: kpPy }
            cachedKeypadAnchor := { x: kpPx, y: kpPy }
            this.foundAnchor := true
            return { x: kpPx, y: kpPy }
        } else {
            cachedFingerprintAnchor := 0
            this.prevFoundPixel := 0
            this.foundAnchor := 0
            if (debug) {
                CustomTooltip "No anchors found (kp)", 0, 0, 18
                ; Sleep 500
            }
            return false
        }
    }

    /**
     * @hotloop
     * Detects all columns and their rows using image search.
     * Iterates over all columns and attempts multiple passes per column for robust detection.
     * Updates this.cols and this.colDetectCount.
     */
    GridDetect() {
        if (this.stabilized || this.mode == "idle")
            return

        newDetection := false
        col_spacing_ratio := 108 / 1920
        base_x1 := this.baseXImg
        base_y1 := this.baseYImg
        base_x2 := Round(this.scrW * this.base_x2_imgSearch)
        base_y2 := Round(this.scrH * this.base_y2_imgSearch)
        col_spacing := Round(this.scrW * col_spacing_ratio)

        loop this.colsCount {
            if (this.stabilized || this.mode == "idle" || this.mode == "" || this.isShuttingDown)
                return

            col := A_Index
            x1 := base_x1 + (col - 1) * col_spacing
            x2 := base_x2 + (col - 1) * col_spacing
            y1 := base_y1
            y2 := base_y2
            found := false
            if !this.colDetectCount.Has(col)
                this.colDetectCount[col] := 0
            prevRow := this.cols.Has(col) && this.cols[col].HasOwnProp("row") ? this.cols[col].row : ""
            singlePassWhenStable := (this.colDetectCount[col] >= 3) ? 1 : 0
            if (debug)
                ShowCenteredToolTip "passes for col " col ": " this.colDetectCount[col], 19

            attempt := 1
            while (!found && (this.colDetectCount[col] < 4 || singlePassWhenStable > 0)) {
                if (this.stabilized || this.mode == "idle" || !this.foundAnchor || this.isShuttingDown)
                    return
                if (this.colDetectCount[col] >= 3)
                    singlePassWhenStable := 0
                if attempt = 2 {
                    x1a := Max(x1 - 10, 0)
                    x2a := Min(x2 + 10, this.scrW)
                    y1a := Max(y1 - 10, 0)
                    y2a := Min(y2 + 10, this.scrH)
                } else if attempt = 3 {
                    xOff := Random(-15, 15)
                    yOff := Random(-15, 15)
                    x1a := Max(x1 + xOff, 0)
                    x2a := Min(x2 + xOff, this.scrW)
                    y1a := Max(y1 + yOff, 0)
                    y2a := Min(y2 + yOff, this.scrH)
                } else {
                    x1a := x1, x2a := x2, y1a := y1, y2a := y2
                }
                if (debug)
                    Tooltip "Col " col ": Searching", this.baseXImg + (col - 1) * this.spacing, this.baseYImg -
                    20,
                    col

                foundImg := ImageSearch(&fx, &fy, x1a, y1a, x2a, y2a, "*" this.gridTolerance " " this.keyImgPath)
                if foundImg {
                    row := Round((fy - this.baseY) / this.spacing) + 1
                    prev := this.cols.Has(col) ? this.cols[col] : ""
                    prevRow := prev && prev.HasOwnProp("row") ? prev.row : ""
                    detected := { x: fx, y: fy, row: row, type: "key" }
                    if (!prev or prev.x != detected.x or prev.y != detected.y or prev.row != detected.row) {
                        newDetection := true
                        this.colDetectCount[col] := this.colDetectCount[col] + 1
                    }
                    this.cols[col] := detected
                    found := true
                    x := this.baseXImg + (col - 1) * (this.spacing) + (this.circleRadius / 2)
                    y := this.baseYImg + (row - 1) * (this.spacing)
                    Tooltip "⛛", x - (10 * ((1920 / this.scrW) ** 0.5)), y - (18 * ((1080 / this.scrH) ** 0.8)),
                    col
                }
                attempt++
                if attempt > 3 {
                    attempt := 1
                    break
                }
            }
        }

        allDetected := true
        loop this.colsCount {
            col := A_Index
            if !this.cols.Has(col) || !this.cols[col].HasOwnProp("row") {
                allDetected := false
                break
            }
        }

        if allDetected {
            if (this.autoStarted)
                this.autoStarted := false

            this.gridFilledOnce := true
            if newDetection {
                this.lastDetectionTime := A_TickCount
            }
        }
    }

    /**
     * Uses image search to detect if a column is selected.
     * @param {number} col - Column index
     * @returns {object|boolean} Detection result with x, y, row, and type if found; false otherwise
     */
    ScanColumnImage(col) {
        base_x1 := this.baseXImg
        center_x := base_x1 + (col - 1) * this.spacing + (this.spacing // 2)
        x1 := center_x - Round(this.spacing / 2)
        x2 := center_x + Round(this.spacing / 2)
        base_y1 := this.baseYImg
        y1 := base_y1
        y2 := base_y1 + (this.rowsCount * this.spacing)
        foundImg := ImageSearch(&fx, &fy, x1, y1, x2, y2, "*" this.gridTolerance " " this.keyImgPath)
        if foundImg {
            row := Round((fy - this.baseY) / this.spacing) + 1
            row := Min(this.rowsCount, Max(1, row))
            return { x: fx, y: fy, row: row, type: "key" }
        }
        return false
    }

    /**
     * Detects the ring for smart selection. Selects the key based on the detected ring position if in auto mode.
     * Shows the mapping tooltip based on the mode.
     * @param {boolean} [force=false] - Forces mapping tooltip update.
     * @returns {boolean}
     */
    ringDetected_AutoSelect(force := false) {
        static baseX := this.scrW * 0.2336, baseY := this.scrH * 0.3073
        found := false
        ringRow := ""
        ringCol := ""
        minDist := 1e9
        minDistCol := 1e9
        pxFound := false
        px := 0, py := 0

        ; Only scan the first two columns present in the cols map (sorted by key)
        colKeys := []
        count := 0
        for col in this.cols {
            colKeys.Push(col)
            count++
            if (count >= 2)
                break
        }
        scanCols := colKeys.Length ? colKeys : [1, 2]
        if (scanCols.Length = 0) {
            ; If no cols present, fallback to first two grid columns
            scanCols := [1, 2]
        }

        for idx, cIdx in scanCols {
            cx := baseX + (cIdx - 1) * this.spacing
            for row, rIdx in [1, 2, 3, 4, 5] {
                cy := baseY + (rIdx - 1) * this.spacing
                color := PixelGetColor(cx, cy, "RGB")
                r := (color >> 16) & 0xFF
                g := (color >> 8) & 0xFF
                b := color & 0xFF
                if (debug)
                    CustomTooltip r " " g " " b, cx + 10, cy, 18
                ; Check if pixel is non-black/non-dark (any channel > 40)
                if (r > 40 || g > 40 || b > 40) {
                    cy2 := cy + 5
                    color2 := PixelGetColor(cx, cy2, "RGB")
                    r2 := (color2 >> 16) & 0xFF
                    g2 := (color2 >> 8) & 0xFF
                    b2 := color2 & 0xFF
                    if (debug)
                        CustomTooltip r2 " " g2 " " b2, cx + 10, cy2, 18
                    if (r2 > 40 || g2 > 40 || b2 > 40) {
                        cy3 := cy2 + 5
                        color3 := PixelGetColor(cx, cy3, "RGB")
                        r3 := (color3 >> 16) & 0xFF
                        g3 := (color3 >> 8) & 0xFF
                        b3 := color3 & 0xFF
                        if (r3 > 40 || g3 > 40 || b3 > 40) {
                            ; Found a vertical stack, treat as ring
                            pxFound := true
                            px := cx
                            py := cy
                            ; Find closest row/col
                            dist := Abs(py - cy)
                            if dist < minDist {
                                minDist := dist
                                ringRow := rIdx
                            }
                            distCol := Abs(px - cx)
                            if distCol < minDistCol {
                                minDistCol := distCol
                                ringCol := cIdx
                            }
                            found := true
                            break
                        }
                    }
                }
            }
            if found
                break
        }
        if found {
            this.prevRingRow := ringRow
            ; Update state and select col as in RingDetect
            if (force || ringRow != "" || ringCol != "") {
                this.ShowRingMap()

                if (debug)
                    CustomTooltip "Ring: Row " ringRow ", Col " ringCol, px, py, 18

                if (this.cols.Has(ringCol) && this.mode == "auto")
                    this.SelectCurrentCol(ringCol, ringRow)

            }
            return true
        } else {
            if (debug)
                CustomTooltip "No ring stack found (color)", 50, 100, 18
            return false
        }
    }

    /**
     * Selects the key for the current column using the detected ring position.
     * @param {number} col - Column index
     * @param {number} ringRow - Row index of the detected ring
     */
    SelectCurrentCol(col, ringRow) {
        SetKeyDelay(this.delay, this.delay)

        if !this.cols.Has(col) && debug {
            MsgBox "error in selectCurrentCol"
            sleep 1000
            return
        }

        c := this.cols[col]
        if !c.HasOwnProp("row") {
            MsgBox "error in selectCurrentCol"
            sleep 1000
            return
        }
        from := ringRow
        to := c.row

        rowCount := this.isKortzHeist ? 4 : 5

        if (from != to) {
            upSteps := Mod(from - to + rowCount, rowCount)
            downSteps := Mod(to - from + rowCount, rowCount)

            if (upSteps <= downSteps) {
                key := "{Up " upSteps "}"
            } else {
                key := "{Down " downSteps "}"
            }

            if (debug)
                CustomTooltip "Sending " key, 0, 0, 18

            SendEvent(key)
        }

        Sleep this.delay
        SendEvent("{Enter}")
        start := A_TickCount
        while (A_TickCount - start < 2000) {
            if !this.cols.Has(col)
                return

            if (this.highRes || this.useOpenCv) {
                this.isCurrentColSelectedOpenCV(col)
            } else {
                this.isColSelected(col)
            }
            Sleep 10
        }

    }

    ; ===== OPENCV-SPECIFIC LOGIC =====

    /**
     * Parses OpenCV grid detection result and populates the cols map.
     * Expected format: comma-separated rows per column
     * @param {string} gridResult - Result from detect_keypad()
     */
    parseOpenCVGrid(gridResult) {
        rows := StrSplit(Trim(gridResult), ",")
        col := 1

        for _, row in rows {
            row := Trim(row)
            if (row = "")
                continue

            try {
                row := Integer(row)
            } catch {
                ; MsgBox "parse threw"
                continue
            }

            detected := { x: 0, y: 0, row: row, type: "key" }
            this.cols[col] := detected

            if (!this.colDetectCount.Has(col))
                this.colDetectCount[col] := 0
            this.colDetectCount[col]++
            col++
        }

        this.showKeys()

        if (col > 1)
            this.lastDetectionTime := A_TickCount
    }

    /**
     * Checks whether OpenCV has returned -1 continuously long enough to be considered stable.
     * This keeps polling active while circles are still visible and only flips to stable once they stop flashing.
     * @param {string} gridResult - Result from detect_keypad()
     * @returns {boolean}
     */
    OpenCVStabilizationCheck(gridResult) {
        if (gridResult != "-1") {
            this.cvNoCircleSince := 0
            return false
        }

        if (this.cvNoCircleSince = 0) {
            this.cvNoCircleSince := A_TickCount
            return false
        }

        if (A_TickCount - this.cvNoCircleSince <= 2000)
            return false

        if (!this.stabilized) {
            this.stabilized := true
            this.showMapIfStabilized()
            this.handoffPending := true
            this.showKeys()
        }

        return true
    }

    /**
     * Detects ring position using OpenCV and handles auto-selection.
     * @returns {boolean} True if ring was detected
     */
    ringDetected_AutoSelectOpenCV() {
        ; sleep 1000
        ; this.clearCurrentColTooltip()
        ringResult := GetResFromOpenCV(OpenCVCmd.DETECT_RING)
        ; MsgBox ringResult

        if (ringResult = OpenCVCmd.ERRMSG || ringResult = "-1") {
            return false
        }

        try {
            ringRow := Integer(ringResult)
            if (ringRow < 1 || ringRow > this.rowsCount)
                return false

            this.prevRingRow := ringRow
            this.ShowRingMap()

            ; Auto-select: find first column and select it
            for col in this.cols {
                this.SelectCurrentCol(col, ringRow)
                return true
            }
            return false
        } catch {
            return false
        }
    }

    clearCurrentColTooltip() {
        for col in this.cols {
            Tooltip "", , , col
            return
        }
    }

    /**
     * Checks if columns are selected using OpenCV for manual mode.
     */
    isCurrentColSelectedOpenCV(colToFind := 0) {

        if (colToFind)
            targetCol := colToFind
        else {
            targetCol := 0

            for col in this.cols {
                c := this.cols[col]
                if !(c.HasOwnProp("row"))
                    continue
                targetCol := col
                break
            }
        }

        if (!targetCol)
            return

        colResult := GetResFromOpenCV(OpenCVCmd.IS_COLUMN_SELECTED, Map("col", targetCol))
        if (debug)
            ShowCenteredToolTip "Column " targetCol " selected? " colResult, 15
        if (this.mode == "auto" && targetCol == this.colsCount && colResult = 0) {
            ringRow := GetResFromOpenCV(OpenCVCmd.DETECT_RING)
            ; MsgBox ringRow
            if (ringRow != "-1" && ringRow != OpenCVCmd.ERRMSG) {
                ; MsgBox "Ring detected at row " ringRow " but last column not selected. Resetting state."
                this.ResetState()
            }
        }
        if (colResult = "1" || colResult = 1) {
            try this.cols.Delete(targetCol)
            if (this.mode == "auto") {
                this.showMapIfStabilized()
                this.showkeys()
            }
            if (this.cols.Count == 0 || targetCol == this.colsCount) {
                ; MsgBox "All columns selected. Resetting state.`ncolsCount: " this.colsCount
                this.ResetState()
            }
        }
    }

    ; ===== HELPERS =====

    /**
     * Checks if the key in the current column is selected and updates the guidance tooltip for manual mode if so.
     */
    isCurrentColSelected() {
        if !(this.mode == "manual") {
            return
        }

        for col in this.cols {
            if (this.isColSelected(col))
                this.ShowRingMap() ; Update row mapping after a column is selected
            break
        }
    }

    /**
     * Checks if a column is selected and handles state update.
     * Used by both auto and manual modes.
     * @param {number} col - Column index
     * @returns {boolean}
     */
    isColSelected(col) {
        if !this.cols.Has(col)
            return false
        c := this.cols[col]
        found := false
        detected := this.ScanColumnImage(col)
        if detected {
            found := true
            if (debug)
                sleep 100
        }

        if found {
            Tooltip "", , , col
            if (this.cols.Has(col))
                this.cols.Delete(col)
            if (this.cols.Count = 0 || col == 6) {
                this.ResetState()
            }
            return true
        }
        return false
    }

    /**
     * Shows arrows over the detected key positions. Mainly for the manual mode.
     * 
     * (DebugDisplay)
     */
    showKeys() {
        ; clear removed cols
        loop this.colsCount {
            col := A_Index

            if !this.cols.Has(col)
                Tooltip("", , , col)
        }

        ; draw active cols
        for col, c in this.cols {
            x := this.baseXImg + (col - 1) * (this.spacing) + (this.circleRadius / 2)
            y := this.baseYImg + (c.row - 1) * (this.spacing)

            ; Tooltip("⛛", x, y, col)

            Tooltip(
                "⛛",
                x - 10,
                y - (19 * ((1080 / this.scrH) ** 0.8)),
                col
            )
        }
    }

    showMapIfStabilized() {
        ; Show initial ring map on stabilization before any selection
        if (!this.stabilized || !this.cols.Has(this.colsCount))
            return

        this.ShowRingMap()
    }

    /**
     * Shows a unified row map tooltip for all active columns.
     */
    ShowRingMap() {
        if (!this.cols.Has(this.colsCount))
            return
        out := ""

        for col in this.cols {
            c := this.cols[col]
            if !c.HasOwnProp("row")
                continue
            out .= "Col " col ": Row " c.row "`n"
        }
        if (out = "")
            out := "No mapping found."
        ShowVerticallyCenteredToolTip(out, 17, this.scrW * 0.13)
    }

    /**
     * Resets solver state and restarts the main loop timer.
     * 
     * Called when all columns are selected.
     */
    ResetState(*) {
        SetTimer this.fnMainLoop, 0
        loop 19
            Tooltip("", , , A_Index)
        this.stabilized := false
        this.gridFilledOnce := false
        this.lastDetectionTime := 0
        this.handoffPending := false
        this.cols := Map()
        this.colDetectCount := Map()
        this.needStatusUpdate := true
        this.cvNoCircleSince := 0
        this.cvGridStableSince := 0
        ShowCenteredToolTip "Resetting state", 19

        if (this.isKortzHeist && this.mode = "manual")
            Sleep 100
        else
            Sleep 2500

        this.isKortzHeist := false

        ToolTip "", , , 19
        SetTimer this.fnMainLoop, 100
    }

    clearAll() {
        loop 18
            Tooltip("", , , A_Index)
    }
}

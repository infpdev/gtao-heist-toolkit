# VaultOps ● GTA Online Heist Toolkit

[![GitHub release](https://img.shields.io/github/v/release/infpdev/gtao-heist-toolkit?style=for-the-badge)](https://github.com/infpdev/gtao-heist-toolkit/releases/latest) [![Downloads](https://img.shields.io/github/downloads/infpdev/gtao-heist-toolkit/total?style=for-the-badge)](https://github.com/infpdev/gtao-heist-toolkit/releases/latest) [![Buy me a coffee](https://img.shields.io/badge/Feed-My%20Cat-ff69b4?style=for-the-badge&logo=githubsponsors)](https://github.com/sponsors/infpdev)

> "Because remembering fingerprints was more annoying than writing a script xd"

> An automation tool for GTA Online heist puzzles, built with AutoHotkey v2<br>
> An upgraded version of the standalone script **"GTA Casino Solver v2"**<br>
> Now supports all 5:4, 16:9, 16:10, and 21:9 (ultrawide) monitors through the OpenCV detection engine


<br>
<p align="center"><b>Video Tutorials</b></p>

<p align="center">
  <a href="https://youtu.be/j44mYY3tC10">
    <img src="https://img.youtube.com/vi/j44mYY3tC10/maxresdefault.jpg" width="70%" style="max-width: 800px;" alt="vaultOps Full Tutorial">
  </a>
</p>

<p align="center">

  <a href="https://youtu.be/Ji7xUHhz8Wo">
    Cluckin' Bell Replay Guide
  </a>
  <br>
  <a href="https://youtu.be/ltR8B3GL8Nc">
    Dr. Dre Contract Replay Guide
  </a>
  <br><br>
  <a href="https://youtu.be/44h3NMQYPzA">
    Cayo Perico Replay Guide
  </a>
  <br>
  <a href="https://youtu.be/fBdukmCSDeA">
    Diamond Casino Replay Guide
  </a>
  <br>
  <a href="https://youtu.be/2f2PhGMIApw">
    Kortz Center Puzzle Solvers + Replay Guide
  </a>
  <br><br>
  <a href="https://youtu.be/hupQ7fMXHTE">
    Buffered Ledge Grab automation for Diamond Casino
  </a>

</p>

## Overview

This repository includes:

* **[VaultOps](#plug-and-play-tldr)**: Main all-in-one toolkit with GUI support, multi-heist automation, Discord rich presence, and both AHK/OpenCV detection engines
* **[Standalone Scripts](#standalone-scripts)**: Independent puzzle solvers for specific heists (Fingerprint, Keypad, etc.)
* **[NoSave Replay Script](#standalone-scripts)**: Standalone replay script without the full toolkit
* **[AFK Key Holder](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/utilities)**: Holds or periodically sends a selected key to avoid AFK kicks during jobs, races, freeroam activities, or other long idle sessions in GTA Online
* **[Public to Solo Session Helper](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/utilities)**: Forces GTA Online to disconnect from the current session host, causing the lobby to be converted into a solo public session. Useful for heist preps, sell missions, and other activities without other players interfering.
* **[Triggerbot](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/utilities)**: Automatically fires when the crosshair turns red. Useful for quickly and accurately shooting NPCs such as police officers, helicopter pilots, and mission enemies during heists, freemode, and other PvE activities.


## Contents
- [VaultOps ● GTA Online Heist Toolkit](#vaultops--gta-online-heist-toolkit)
  - [Overview](#overview)
  - [Contents](#contents)
  - [Features](#features)
  - [What This Script Is (and Isn't)](#what-this-script-is-and-isnt)
  - [Requirements](#requirements)
  - [⚠️ Disclaimer](#️-disclaimer)
  - [How to Use VaultOps](#how-to-use-vaultops)
    - [Plug and Play (TL;DR)](#plug-and-play-tldr)
  - [Detailed Toolkit Usage](#detailed-toolkit-usage)
    - [NoSave+](#nosave)
    - [Ledge Grab Automation](#ledge-grab-automation)
    - [Fingerprint / Keypad solvers](#fingerprint--keypad-solvers)
    - [Hotkeys \& Controls](#hotkeys--controls)
    - [Options](#options)
    - [Miscellaneous Settings](#miscellaneous-settings)
    - [Title Bar Controls](#title-bar-controls)
  - [Standalone Scripts](#standalone-scripts)
  - [Run Locally](#run-locally)
  - [Architecture](#architecture)
    - [Key Components](#key-components)
  - [License \& Attribution](#license--attribution)
  - [Support the project ᓚᘏᗢ](#support-the-project-ᓚᘏᗢ)
  - [Milestones](#milestones)

## Features

- Auto-solves **Fingerprint** and **Keypad** puzzles in the **Diamond Casino** and **Kortz Center** heists
- Auto-solves the **Cayo Perico Fingerprint Cloner** puzzle
- Automates the **Buffered Ledge Grab** glitch, primarily used in the Diamond Casino heist
- Supports both **AHK-based** and **OpenCV-based** detection methods
- Supports all common **5:4**, **16:9**, **16:10** and **21:9 (ultrawide)** resolutions
- Enhanced **NoSave** — Automatically detects wipeout states, warns when a heist is unsafe to replay, or when NoSave is not working properly
- **Manual** and **auto** solving modes
- **Discord Rich Presence** support — shows your current activity with randomly selected heist-themed status messages
- **GUI app** with labels/tooltips and customizable hotkeys — designed for non-technical users

## What This Script Is (and Isn't)

<details>
<summary>Is this a mod?</summary>

No — it is not a mod, nor does it modify the game or its files.  
It is simply an external AHK-based tool with a GUI.
</details>

<details>
<summary>Does it inject or access game memory?</summary>

No — it does not inject DLLs, modify memory, hook into the game process, or require disabling anti-cheat.
</details>

<details>
<summary>How does it work then?</summary>

It runs externally using AutoHotkey and OpenCV:

- Reads pixels from the screen (to detect puzzles)  
- Sends keyboard and mouse inputs (to automate interactions)  
</details>

<details>
<summary>Is this safe to use? Will I get banned?</summary>

The puzzle solvers (fingerprint/keypad) function similarly to input automation and are generally lower risk when used normally.  

However, the **NoSave** feature involves exploiting game behavior — excessive or repeated abuse may increase the risk of account action.
</details>

<details>
<summary>So what should I keep in mind?</summary>

Use responsibly, and avoid overusing the **NoSave** replay glitch.
</details>

Everything runs externally, similar to a macro tool, with a GUI designed for ease of use.


## Requirements

- **Windows** (tested on Windows 11)  
- **GTA Online** — tested and supported on both **Enhanced** and **Legacy**
- **60 FPS** or more *(required only for Buffered Ledge Grab Automation)*
- The game should be running in **Borderless Fullscreen** or **Borderless Windowed** mode  
- **Supported resolutions**
  - Supports all common **5:4**, **16:9**, **16:10**, and **21:9 (ultrawide)** resolutions
- **Internet connection** *(optional)*  
  - Used only for update checks  
  - No data is collected or sent externally  
  - The update-check logic is fully visible in the source code  
- **Firewall enabled** *(optional)*  
  - Required for the NoSave feature  
  - The toolkit can automatically enable it when needed  
- **Administrator privileges**
  - Required for NoSave, firewall management and auto-updates.


## ⚠️ Disclaimer

This is a hobby project built while learning AutoHotkey.

Use responsibly, and keep in mind that some features may not align with Rockstar Games’ Terms of Service. You’re responsible for how you use it.

Provided as-is, with no guarantees.

## How to Use VaultOps

> 🔍 VirusTotal scan (for transparency only. AutoHotkey automation tools are commonly flagged by heuristic engines):
> https://www.virustotal.com/gui/file/59c6483bcbcb27dfe0e319f46ec364dc82df60e5e5f084a5784b23d32771cb3c


<p align="center">
  <img src="lib/static/vaultOpsUI.png" width="100%" style="max-width: 800px;" alt="VaultOps Main Interface">
</p>

### Plug and Play (TL;DR)

1. Download and run the setup [vaultOps-Setup.exe](https://github.com/infpdev/gtao-heist-toolkit/releases/latest/download/vaultOps-Setup.exe) to extract the contents
2. Launch `vaultOps.exe`  
3. Click **Enable Scripts**  
4. Start a heist puzzle → the tool will detect it automatically → marks the prints for Diamond Casino and Kortz Center hacks, and auto-solves in case of Cayo Perico fingerprints.

**Optional:**
- Press **Auto** `H` to solve instantly
- Or stay in **Manual** `M` to select prints yourself

> [!NOTE]
> Windows may display a warning when launching the setup. This is because the setup is not code-signed, which can cause Windows SmartScreen to treat it as an unrecognized application.<br> If this happens, click **More info** and then **run anyway** to continue the installation. Don't worry, it's safe and won't harm your computer \:]
>
> <p align="center">
> <img width="350" height="350" alt="Suspicious file warning" src="https://github.com/user-attachments/assets/d02dfa4e-d22b-4967-ac97-9014d6d9ff35" />
> <img width="350" height="350" alt="Suspicious file workaround" src="https://github.com/user-attachments/assets/7501f90d-95ae-4dc3-8efa-a1d572425269" />
> </p>

## Detailed Toolkit Usage
### NoSave+

- Allows you to replay heists by preventing the game from saving your progress
- Auto-detects if your heist is safe to replay, and warns you if it isn't

**How to use:**

> [!IMPORTANT]
>
> **One-Time Setup**
>
> After completing your heist setups, force a save → switch to Story Mode → return to GTA Online
>
> **New Flow:** Run script before starting the heist → clear wipeout state if shown → enable NoSave → complete heist → switch to Story Mode → disable NoSave → return to GTA Online → force save → switch to Story Mode again → return to GTA Online → trigger wipeout check if applicable
>
> **Wipeout State:** It's a state that will reset your heist if you replay it without clearing it first. Whenever your heist is in *Wipeout State*, you will see a warning and be unable to enable NoSave until it is cleared

<br>

1. Run the script **before starting the heist**, so that NoSave+ can check for and clear any **wipeout state** from previous replays. If you start the script after starting the heist, NoSave+ may require force-closing the game to clear the wipeout state, which may be inconvenient.

2. Enable **NoSave** either from the app or using the hotkey, which is `]` by default, during the heist.

3. Make sure NoSave is enabled **before the payment cutscene**.

4. After receiving the payment and returning to freeroam, switch to **Story Mode** while keeping NoSave enabled.

5. Once Story Mode loads, disable **NoSave**.

   - NoSave+ will keep track of the wipeout check and show a **Wipeout check pending** tooltip when the check needs to be performed.
   - For missions that don't require the additional wipeout check, you can continue normally.

6. Return to **GTA Online**.

   - For missions like **Dr. Dre**, **Cluckin' Bell**, etc., you can safely replay the heist without performing the additional Story Mode transition described below.
   - For **Cayo Perico**, **Diamond Casino**, and **Kortz Center**, continue with the steps below.

7. Force a save by pressing **Alt + F4**, then press **ESC** to cancel the quit prompt.

8. Switch to **Story Mode** (without enabling NoSave this time), then return to **GTA Online**.

   - NoSave+ will check for a wipeout state and show a **Safe to replay heists** tooltip if the heist is safe to replay.
   - If you still see **Wipeout check pending**, continue to the next step.

9. If a **Wipeout check pending** tooltip is shown, press `]` to perform the wipeout check.

   - If you see **Safe to replay heists**, your heist is safe to replay.
   - If NoSave+ detects a **wipeout state**, it will show a warning and ask whether you want to clear it. Selecting **Yes** will close the game and clear the wipeout state. You can then restart GTA V and replay the heist.
   - If no wipeout check is pending, you can safely continue replaying the heist.

<br>

**FAQ**

<details>

<summary>I've already done my heist using the old method, can I still use this new method?</summary>

The old method is where you switch to **Story Mode once** and replay the heist immediately. The new method requires a **force-save** and an **extra switch to Story Mode**.

So NO. Don't use the new method right away. Run the script - you will see a warning asking if you want to clear the wipeout state. If you select **Yes**, it will kill the game and clear the wipeout state, allowing you to use the new method. If you select **No**, you will not be able to use NoSave again until you clear the wipeout state.

Make sure you finish whatever you are doing, then press `]` to trigger the warning again and select **Yes** to kill the game and clear the wipeout state.

</details>

<details>
<summary>Can I do it with others/friends?</summary>

Yes. Other players can join the heist normally, but only the host should enable **NoSave**. If other players use **NoSave**, it won't affect the replay, but the money they receive will be counted as illegitimate in their player stats.

</details>

<details>
<summary>When exactly should I enable NoSave?</summary>

Most players enable NoSave a few seconds before reaching the buyer/destination, but you can also enable it at any point during the heist.

If NoSave+ is enabled, you will see a **Wipeout state detected** tooltip near the end of the heist. You can enable NoSave at any point after that, but make sure to enable it **before the payment cutscene**.

</details>

<details>
<summary>Do I have to do the one-time setup after every replay?</summary>

No. The one-time setup is only needed to make sure your setups are saved before using NoSave. After that, you can replay the heist as many times as you want without repeating it.

</details>

<details>
<summary>I lost my heist. What did I do wrong?</summary>

It is highly likely that you forgot to force a save after completing your heist setups. Make sure you do the one-time setup before using NoSave for the first time. After that, you can replay the heist as many times as you want without repeating it

</details><br>

**Post-Patch Tutorial:** https://youtu.be/6ZYJPmXAMu4

**Behavior:**
- Works by temporarily blocking network communication  
- Requires firewall to be enabled  

> [!NOTE]
> - The app will attempt to enable the firewall automatically if it's not enabled.
> - VaultOps may warn you if third-party antivirus/firewall software appears to be interfering with NoSave.
> - The app will automatically disable NoSave on exit to prevent leaving the firewall in a blocked state.
> - You can safely press `Alt + F4` while NoSave is active to check if it's working. If the game shows "Save Failed", NoSave is working.

> [!TIP]
> Full replay tutorials:
> - Cayo Perico: https://youtu.be/Cd5V64UiiGY
> - Diamond Casino: https://youtu.be/fBdukmCSDeA
> - Kortz Center: https://youtu.be/2f2PhGMIApw

### Ledge Grab Automation

* Automates the **Buffered Ledge Grab** glitch, primarily used in the Diamond Casino heist, eliminating the need to time the inputs manually.

**How to use:**
1. Enable **Ledge Grab** in the GUI app. (There is no hotkey to toggle this option.)
2. Position your character near the ledge so that it is facing the ledge and ready to take cover.
3. Press the **Take Cover** key (`Q` by default) to start the automation.
4. Wait for the script to perform the ledge grab sequence. Keyboard input will be temporarily blocked during this time.
5. Once you see the **"Input re-enabled"** tooltip, move to the desired position.
6. Press the **Take Cover** key again to stop the automation.

**Full tutorial**: https://youtu.be/hupQ7fMXHTE

> [!NOTE]
> * You need to have **Snapmatic Quick Launch** enabled in the phone settings.
> * If your in-game **Take Cover** keybind is not `Q`, change it in the GUI app, or the in-game controls, before using the feature.
> * If the automation works but the teleport fails, reposition yourself so that your character doesn't start running immediately after taking cover. Watch this tutorial for an explanation: https://youtu.be/vSxFCNy3g4s
> * Do not close the phone until you are teleported to the ledge, otherwise the glitch will simply fail.
> * This feature is primarily intended for the Diamond Casino heist, since the glitch is not useful for looting in the Cayo Perico heist.
> * You will **not** be able to use the **ledge grab** feature while vaultOps is in **Manual** or **Auto** mode, and the **puzzle solvers** will be **unavailable** while the **ledge grab automation** is active.


### Fingerprint / Keypad solvers

1. **Enable Scripts**
   - Activates the puzzle solvers  
   - Automatically detects puzzles and switches modes when possible  

   **Behavior:**
   - Auto-detection may occasionally misdetect normal scenes as puzzles  
   - This can cause the label or selected mode to switch unexpectedly  

   **Recommendation:**
   - Enable only when solving puzzles  
   - Or use **Manual mode** to prevent automatic switching  
   - Assign a hotkey for quick toggling  <br>

2. **Detection Engine**
   - **AHK**
     - Legacy pixel-based detection  
     - Fast and battle-tested  
     - Available only on supported lower 16:9 resolutions  

   - **OpenCV**
     - More flexible image-based detection  
     - Recommended for higher resolutions and ultrawide displays
     - Automatically selected on unsupported resolutions/aspect ratios
     - Higher resolutions and 21:9 setups will use OpenCV automatically<br>

3. **Select Heist**
   - **Diamond Casino / Kortz Center**
     - Shown as "**DC / Kortz**" in the GUI
     - Solves Fingerprint and Keypad puzzles
     - Both heists use the same Fingerprint and Keypad puzzles, so the same solver (**DC / Kortz**) works for either heist
     - Switches to Manual mode by default when the puzzle is detected
  
   - **Cayo Perico**
     - Solves the fingerprint cloner puzzle
     - Switches to Auto mode by default when the puzzle is detected
     - Pressing `M` switches to Manual mode and shows the number of left / right clicks needed to solve the puzzle, allowing you to select the prints yourself<br>

4. **Choose Mode (Diamond Casino / Kortz Center only)**
   - **Fingerprint** — Detects and solves the fingerprint puzzle  
   - **Keypad** — Detects and solves the keypad puzzle  

> [!NOTE]
> Switching to **Manual mode** disables automatic puzzle detection, preventing unintended mode changes  

### Hotkeys & Controls

All hotkeys are customizable.

| Action | Default | Description | Notes |
|---|---|---|---|
| Enable Scripts | `[` | Enables / disables automation | Recommended: disable when not solving puzzles |
| NoSave | `]` | Temporarily blocks saving the progress to replay the heist | Requires Windows Firewall to be enabled |
| Manual | `M` | Detects patterns without selecting them | Useful for full manual control |
| Auto Hack | `H` | Automatically solves detected puzzles | Can be enabled before starting for smoother flow |
| Reset | `R` | Stops current solving and resets state | Re-enables auto detection and sets solver to `(idle)` |

### Options

| Option | Description | Notes |
|---|---|---|
| Delay (30 – 200 ms) | Controls auto-mode solving speed | Lower = faster but unstable<br>Higher = slower but stable<br>Recommended / Default: `40 ms` |

### Miscellaneous Settings

* Used to edit optional customization settings that would otherwise require editing the `zSettings.ini` file manually.
* Can be opened by clicking the **Misc Settings** button in the title bar: <img src="lib/static/misc.png" width="3%" alt="Misc Settings Button">

| Option | Description | Notes |
|---|---|---|
| Tooltip Position | Choose where the main VaultOps tooltip appears on the screen | Supports six screen positions: Top-Left, Top-Right, Bottom-Left, Bottom-Right, Center-Left, Center-Right |
| Tooltip Y Offset | Adjust the vertical position of status tooltips | Useful for avoiding overlap with in-game HUD elements or display burn-in |
| NoSave+ | Detects wipeout states and warns when needed | Performs additional wipeout checks for Cayo Perico, Diamond Casino, and Kortz Center. Other missions such as Dr. Dre and Cluckin' Bell do not require the additional check|
| NoSave Tooltip | Enables an always-on-top tooltip for NoSave status | Displays a green tooltip at the top center when NoSave is active |
| Debug Mode | Enables debug mode for troubleshooting | Shows extra debug tooltips for troubleshooting / bug reporting |

### Title Bar Controls

<p align="center">
  <img src="lib/static/misc.png" width="5%" alt="Misc Settings Button">
  <img src="lib/static/discord.png" width="5%" alt="Discord RPC">
  <img src="lib/static/kill_gta.png" width="5%" alt="Kill GTA Button">
  <img src="lib/static/exit.png" width="5%" alt="Exit Button">
  <img src="lib/static/drag.png" width="5%" alt="Drag Button">
  <img src="lib/static/minimize.png" width="5%" alt="Minimize Button">
</p>

- Clicking <img src="lib/static/exit.png" width="13" alt="Exit Button"> immediately disables **NoSave**, terminates the app, and stops all running scripts.
- Clicking <img src="lib/static/minimize.png" width="13" alt="Minimize Button"> minimizes the app to the taskbar.
- Using the <img src="lib/static/drag.png" width="13" alt="Drag Button"> button:
  - Click and hold to drag the app around the screen.
  - Click once to center the app on the screen.
- Clicking <img src="lib/static/kill_gta.png" width="13" alt="Kill GTA Button"> forcefully terminates GTA V and disables **NoSave** if it is enabled.
- Using the <img src="lib/static/discordMuted.png" width="15" alt="Discord RPC"> button:
  - Click once to enable **Discord Rich Presence**.
  - Discord Rich Presence:
    - Automatically updates your Discord profile based on the active vaultOps feature.
    - Randomly selects a heist-themed status message for the active feature.
    - Activity priority: **NoSave** → **Solvers** → **Ledge Grab** → **Idle**.
    - **Idle** status is only shown when **Scripts** are enabled.
  - Click <img src="lib/static/discord.png" width="15" alt="Discord RPC"> again to disable **Discord Rich Presence**.
- Clicking <img src="lib/static/misc.png" width="15" alt="Misc Settings Button"> opens the **Miscellaneous Settings** window, which allows you to edit optional customization settings that would otherwise require editing the `zSettings.ini` file manually.

## Standalone Scripts

Don't want the full toolkit? Use the standalone package instead.

The standalone package includes:
- Fingerprint Solver for Diamond Casino / Kortz Center
- Keypad Solver for Diamond Casino / Kortz Center
- Cayo Perico Fingerprint Solver

All standalone solvers share a single OpenCV engine and common resources to reduce package size and avoid duplicated files.

- **[vaultOps-Standalone-Pack.exe](https://github.com/infpdev/gtao-heist-toolkit/releases/latest/download/vaultOps-Standalone-Pack.exe)** — Includes all standalone puzzle solvers in a single package
- **[NoSave-Standalone.exe](https://github.com/infpdev/gtao-heist-toolkit/releases/latest/download/NoSave-Standalone.exe)** — Standalone NoSave replay script only
- **[AFK-Key-Holder](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/utilities)** — Holds or periodically sends a selected key to avoid AFK kicks during jobs, races, freeroam activities, or other long idle sessions in GTA Online
- **[Solo Session Helper](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/utilities)** — Forces GTA Online to disconnect from the current session host, causing the lobby to be converted into a solo public session. Useful for heist preps, sell missions, and other activities without other players interfering.
- **[Triggerbot](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/utilities)** — Automatically fires when the crosshair turns red. Useful for quickly and accurately shooting NPCs such as police officers, helicopter pilots, and mission enemies during heists, freemode, and other PvE activities.

**Installation:** (vaultOps Standalone Pack)
1. Download and run `vaultOps-Standalone-Pack.exe`
2. The package will automatically extract into a folder named `vaultOps-Standalone-Pack` in the current directory
3. Launch any standalone solver separately as needed

> [!NOTE]
> * The standalone pack already includes built-in **NoSave** support for all puzzle solvers, so the separate **NoSave** standalone is only needed if you want to use NoSave by itself.<br><br>
> * **NoSave** and the **Utility Scripts** are distributed as standalone executables and are not SFX packages. Simply download and run the `.exe` file to launch them.

> [!WARNING]
> * Running multiple standalone solvers at the same time is not recommended, since they share the same default hotkeys and may trigger actions simultaneously. <br><br>
> * If you want to use multiple solvers together, using the full VaultOps toolkit is recommended instead, since it manages all solvers within a single unified app.


## Run Locally

Want to run or modify the project locally? Follow these steps:

1. Clone the repository:
   `git clone https://github.com/infpdev/gtao-heist-toolkit.git`

2. Navigate to the project directory:
   `cd gtao-heist-toolkit`

3. Install the Python dependencies required for the OpenCV engine:
   `pip install -r ./lib/py_helpers/requirements.txt`

   This requires Python to be installed and added to your system PATH.

4. Launch `vaultOps.ahk` or any standalone script to run the project locally.


## Architecture

```
_src/
│
├─ 1920x1080/, 1600x900/, 1366x768/   # Legacy AHK template assets for supported 16:9 resolutions
│
├─ lib/
│  ├─ build_scripts/
│  │  ├─ build_files.zip              # AHK and Inno Setup portable files for building the project
│  │  ├─ dist.ahk                     # Build distribution (compile + package)
│  │  ├─ virusTotalScan.ahk           # Post-build VirusTotal scanning
│  │  └─ inno_setup.iss               # Inno Setup installer config
│  │
│  ├─ gui/
│  │  ├─ anchorDetection.ahk          # Anchor detection logic for AHK mode
│  │  ├─ hotkeyHelpers.ahk            # Hotkey event callbacks
│  │  ├─ instructionFieldHelpers.ahk  # GUI field text management
│  │  ├─ keyHelpers.ahk               # Custom keyboard input handling (Native key sending)
│  │  ├─ miscSettings.ahk             # zSettings.ini Editor GUI
│  │  ├─ richPresenceHelpers.ahk      # Rich Presence management
│  │  ├─ tooltipsHelpers.ahk          # Status tooltip updates
│  │  └─ windowHelpers.ahk            # Window focus + activation handling
│  │
│  ├─ py_helpers/                     # Python/OpenCV helpers
│  │  ├─ DiscordRPC.py                # Discord Rich Presence helper
│  │  ├─ anchorDetection.py           # Anchor detection logic for OpenCV detection engine
│  │  ├─ Fingerprint.py               # Diamond Casino / Kortz fingerprint detection logic for OpenCV detection engine
│  │  ├─ Keypad.py                    # Diamond Casino / Kortz keypad detection logic for OpenCV detection engine
│  │  ├─ Rubio.py                     # Cayo Perico fingerprint detection logic for OpenCV detection engine
│  │  ├─ OpenCV_Engine.py             # OpenCV detection engine + IPC listener
│  │  ├─ helpers.py, gta_helpers.py   # Helper functions for OpenCV and Discord Rich Presence
│  │  └─ requirements.txt             # Python deps for OpenCV detection engine
│  │
│  ├─ scripts/
│  │  ├─ ElRubio.ahk                  # Cayo Perico multi-stage fingerprint
│  │  ├─ Fingerprint.ahk              # Diamond Casino / Kortz fingerprint detection + solving
│  │  ├─ Keypad.ahk                   # Diamond Casino / Kortz keypad sequence solving
│  │  ├─ LedgeGrab.ahk                # Buffered Ledge Grab automation
│  │  └─ NoSave.ahk                   # NoSave replay helper
│  │
│  ├─ standalone scripts/             # Individual scripts - Solvers and NoSave
│  │
│  ├─ utils/                          # Utility scripts (AFK Key Holder, Public to Solo Session Helper, Triggerbot)
│  │
│  ├─ ahk2dc_socket.ahk               # AHK script for IPC communication with the Discord Rich Presence helper
│  ├─ ahk2py_socket.ahk               # AHK script for IPC communication with the OpenCV detection engine
│  ├─ autoUpdate.ahk                  # Auto-update helper for minor patch releases
│  ├─ checkResolution.ahk             # Resolution detection and fallback handling
│  ├─ commonFuncs.ahk                 # Shared utilities for the Toolkit and Standalone scripts
│  ├─ commonNoSaveFuncs.ahk           # Shared NoSave utilities for the Toolkit and Standalone scripts
│  ├─ initHotkeys.ahk                 # Hotkey registration + event binding
│  ├─ noSavePlus.ahk                  # NoSave+ logic for the Toolkit
│  ├─ pureCommonFuncs.ahk             # Shared utilities for the Toolkit and Standalone scripts (no global dependencies)
│  ├─ sharedCanonicalHelpers.ahk      # Canonical hotkey conversion helpers
│  ├─ standaloneHelpers.ahk           # Shared helpers for standalone builds
│  ├─ standaloneUpdate.ahk            # Auto-updater for standalone scripts
│  └─ updateCheck.ahk                 # Version checking
│
├─ vaultOps.ahk                       # Entry point (main GUI + mode control)
├─ zAnchorCache.ini                   # Cached anchor coordinates for solvers
├─ zSettings.ini                      # User configuration (hotkeys, delay, etc.)
│
└─ README.md                          # Documentation (this file)
```

### Key Components

**Entry Point**
- `vaultOps.ahk` — Main GUI, mode control, engine selection, and solver lifecycle

**Core Utilities**
- `Fingerprint.ahk` — Diamond Casino / Kortz fingerprint solver
- `Keypad.ahk` — Diamond Casino / Kortz keypad solver
- `ElRubio.ahk` — Cayo fingerprint cloner solver
- `LedgeGrab.ahk` — Buffered Ledge Grab automation
- `richPresence.ahk` — Discord Rich Presence helper
- `NoSave.ahk` — NoSave handling and firewall automation
- `Util-AFK-Key-Holder.ahk` — AFK key holder with customizable hotkeys and on-screen instructions for AFK jobs
- `Util-Solo-Public-Session.ahk` — Public to solo session helper
- `Util-TB.ahk` — Triggerbot with customizable hotkeys and configurable pixels

**Helper Scripts**
- `ahk2py_socket.ahk` — AHK script for IPC communication with the OpenCV detection engine
- `ahk2dc_socket.ahk` — AHK script that communicates with the Discord Rich Presence helper and updates the status based on the active feature
- `autoUpdate.ahk` — Minor patch updater
- `checkResolution.ahk` — Resolution/aspect-ratio checks and engine availability
- `commonFuncs.ahk` — Shared helpers and tooltip utilities
- `initHotkeys.ahk` — Hotkey registration and callbacks
- `sharedCanonicalHelpers.ahk` — Canonical hotkey formatting/helpers
- `standaloneHelpers.ahk` — Shared helpers for standalone builds
- `pureCommonFuncs.ahk` — Shared utilities for the Toolkit and Standalone scripts (no global dependencies)
- `commonNoSaveFuncs.ahk` — Shared NoSave utilities for the Toolkit and Standalone scripts
- `NoSavePlus.ahk` — NoSave+ logic to detect wipeout states and replay safety
- `updateCheck.ahk` — Version checking and update notifications
- `standaloneUpdate.ahk` — Auto-updater for standalone scripts

**Python Helpers (`lib/py_helpers/`)**
- `OpenCV_Engine.py` — IPC listener/backend entry point
- `DiscordRPC.py` — Discord Rich Presence helper
- `anchorDetection.py` — Puzzle anchor detection
- `Fingerprint.py` — Diamond Casino / Kortz fingerprint detection
- `Keypad.py` — Diamond Casino / Kortz keypad detection
- `cayofingerprint.py` — Cayo fingerprint detection
- `requirements.txt` — Python dependencies for development mode

**Build System**
- `dist.ahk` — Build / package automation
- `virusTotalScan.ahk` — Optional VirusTotal scan helper
- `inno_setup.iss` — Inno Setup installer config

Each solver operates independently with its own detection logic, state handling, and reset behavior. Solvers are instantiated on mode change and destroyed on exit to avoid conflicts.


## License & Attribution

This project builds upon existing ideas and implementations in the community:

- **NoSave:** Based on the replay method described in  
  https://www.reddit.com/r/gtaglitches/comments/okz5lg/exploit_pc_v1_nosavingsaveblock_method_ahk_replay/

- **Fingerprint / Keypad detection:** Inspired by  
  https://github.com/gbs0/gta_casino_solver

- **OpenCV:** Inspired by VKit (https://github.com/ItsCEED/vkit-toolbox)

This project extends those implementations with:
- Automatic solving algorithms
- Multi-heist support
- Discord Rich Presence integration
- Custom GUI and usability improvements

Shared for educational and personal use.

## Support the project ᓚᘏᗢ

while this project does not require funding, if you find it useful, consider feeding my car (or a stray car) some tuna.

i’ll make sure to pet the car for you, and also post a picture of the car with your tag below it :]

[![buy my car a tuna](https://img.shields.io/badge/buy%20my%20car%20a%20tuna-%F0%9F%90%9F-pink?style=for-the-badge)](https://github.com/sponsors/infpdev)

here's a car for reading this far **C:**

```text

⠀⠀⠀⠀⣠⣤⣀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⢰⣿⠀⠉⠙⢲⢄⡀⠀⠀⠀⠀⠀⠀⠀⣀⡀⠀⠀⠀⠀⠀⠀⠀⠀
⠀⠀⠀⢸⠈⠀⠀⠀⠀⠈⠘⠋⠉⠉⠉⠛⢓⣾⢋⠽⣷⣀⡀⠀⠀⠀⠀⠀
⠀⠀⠀⢸⠀⢀⡄⠀⠀⠀⠀⠀⠀⠐⣶⡲⣾⠏⡜⣤⣿⣏⠁⠀⠀⠒⠒⡂
⠀⠀⠀⠈⡶⠃⠀⠀⠀⠀⠀⠀⠀⠀⠘⣿⣧⣙⡔⣳⡿⣭⡷⢤⣤⣀⣸⠋
⠀⠀⢀⡼⠁⠀⠀⠀⠀⠀⠀⠀⠀⠀⢸⣷⣽⡿⠿⠛⢿⣿⢙⠣⡆⣽⣿⠀
⢀⣤⠞⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠈⣿⣎⣵⣾⣿⣧⠀
⠉⢿⡖⠤⠀⠀⣰⣧⡄⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⠀⢻⣿⡿⣷⡚⠛⠀
⠒⠘⢾⣲⠀⠀⠛⠋⠁⠀⠀⠀⠀⠀⠀⠀⠀⣴⣦⡄⠀⠀⠋⠁⣻⣷⣄⠀
⠀⠄⠚⠫⣂⠀⠀⠀⠀⠀⢠⣶⣶⠄⠀⠀⠐⢿⠿⠁⠀⢀⠖⡖⣯⣿⣟⡀
⠀⠀⠀⠀⠈⠓⠤⣀⡀⠀⠀⠈⠀⠀⠀⠀⠀⠀⠀⠀⠀⣌⢙⡲⣿⡇⠀⠁
⠀⠀⠀⠀⠀⠀⠀⢀⡽⢻⣖⠲⠤⣤⣤⣤⣤⣤⣶⠾⠓⠊⢫⠀⠈⠁⠀⠀
⠀⠀⠀⠀⠀⠀⠐⢻⣿⠧⣾⣯⠙⠉⠁⠀⠀⠀⠈⠳⣄⠀⠀⠁⠀⠀⠀⠀
⠀⠀⠀⠀⠀⠀⠀⠈⢿⡇⡼⣗⡞⠀⠀⠀⣦⠀⠀⠀⠀⠙⢦⠀⠀⢠⢷⠀
⠀⠀⠀⠀⠀⠀⠀⠀⡞⠙⢧⠞⠀⠀⠀⢠⡿⠀⠀⠀⠀⠀⠈⣧⠚⠁⣸⠀
⠀⠀⠀⠀⠀⠀⠀⠰⡇⢀⠞⠀⠀⠀⠀⣼⠃⠀⠀⠀⠀⠀⠔⡿⠀⡠⡻⠀
⠀⠀⠀⠀⠀⠀⠀⠀⢧⡞⠀⠀⠀⠀⡰⠋⠓⠦⣄⡀⠀⣀⡴⠧⠤⠚⠁⠀
⠀⠀⠀⠀⠀⠀⠀⠀⠀⠙⠲⠴⠶⠚⠓⠒⠒⠉⠉⡉⠉⢁⠀⣀⡀⠀⠀⠀
```

## Milestones
- [x] Automatic updates for minor patches - [v3.5](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/v3.5.0)
- [x] Support for ultrawide (21:9) resolutions - [v4](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/v4.0.0)
- [x] Full compatibility with GTA Legacy - [v4.20.69](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/v4.20.69)
- [x] Support for Kortz Center puzzles - [v4.69.67](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/v4.69.67)
- [x] Discord Rich Presence support - [v4.69.69](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/v4.69.69)
- [x] GUI to edit zSettings.ini and support for 16:10 screens - [v4.169.67](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/v4.169.67)
- [x] Improved NoSave (NoSave+) with wipeout state detection - [v4.267.0](https://github.com/infpdev/gtao-heist-toolkit/releases/tag/v4.267.0-beta)
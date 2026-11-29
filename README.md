# PowerShell Scripts

Small, direct utilities for **Windows 11 + PowerShell 7+**. Every `.ps1` script is self-contained and can be dot-sourced independently. QR generation uses only built-in PowerShell and .NET; screenshots use Microsoft's WinApp CLI.

**Documentation:** [GitHub Pages](https://ruchirchawdhry.github.io/PowerShell-Scripts/) · [GitHub Wiki](https://github.com/RuchirChawdhry/PowerShell-Scripts/wiki) · [sitemap.xml](https://ruchirchawdhry.github.io/PowerShell-Scripts/sitemap.xml)

## Scripts

| Script | Purpose | Example |
| --- | --- | --- |
| `Get-BluetoothBattery` | Battery percentages exposed by connected Bluetooth device nodes | `Get-BluetoothBattery -Name Sony` |
| `Get-BatteryInfo` | Laptop battery capacities, health, charge and power state | `Get-BatteryInfo` |
| `Get-QR` | Text to a PNG, a terminal QR or a QR window | `Get-QR 'Hello' -Terminal -Window` |
| `Get-HWND` | Find main-window handles by fuzzy app name, title or PID | `Get-HWND -Name npad` |
| `Get-ProcesID` | Find process IDs by fuzzy app/process name or window title | `Get-ProcesID -Name chrome` |
| `Get-HWInfo` | Hardware inventory across 21 categories | `(Get-HWInfo -Category CPU, RAM).CPU` |
| `Get-Screenshot` | Screenshot the visible window from an HWND, PID or fuzzy name | `Get-Screenshot -Name notepad -Path .\notepad.png` |
| `Get-ScreenshotJumplist` | Open an app's taskbar jump list and screenshot its visible contents | `Get-ScreenshotJumplist -Name notepad -Path .\jump.png` |

`Get-ProcesID` retains the requested spelling; **`Get-ProcessID`** is also provided as an alias.

Fuzzy search matches characters in order, so `npad` matches `notepad`. Exact and prefix process-name matches come first. Multiple matching PIDs or HWNDs can be returned. `Get-Screenshot` uses the first matching visible main window.

## Use

```powershell
. .\Get-BluetoothBattery.ps1
. .\Get-BatteryInfo.ps1
. .\Get-QR.ps1
. .\Get-HWND.ps1
. .\Get-ProcesID.ps1
. .\Get-HWInfo.ps1
. .\Get-Screenshot.ps1
. .\Get-ScreenshotJumplist.ps1

Get-ProcesID -Name 'edge'
Get-HWND -Name 'notepad'
Get-HWInfo -Category CPU, GPU, RAM
Get-Screenshot -ProcessId 1234 -Path .\app.png
Get-Screenshot -Hwnd (Get-HWND -Name 'notepad' | Select-Object -First 1)
```

Generate QR codes locally with no module or package installation:

```powershell
Get-QR -Text 'https://github.com/RuchirChawdhry/PowerShell-Scripts' -Path .\repo.png
Get-QR 'Hello from PowerShell' -Terminal
Get-QR 'Scan me' -Window
Get-QR 'Both displays at once' -Terminal -Window -Width 400
Get-QR 'Copy me' -Copy -NoFile
Get-QR 'Raw modules' -AsMatrix
Get-QR -Wifi @{ SSID = 'MyNetwork'; Password = 'example'; Authentication = 'WPA' } -Terminal -NoFile
Get-QR -VCard @{ GivenName = 'Ada'; FamilyName = 'Lovelace'; Email = 'ada@example.com' } -Copy -NoFile
```

`Get-QR` saves an opaque PNG and returns its file object by default. `-NoFile` suppresses file creation, `-Copy` copies the image to the Windows clipboard (STA session), and `-AsMatrix` returns a Boolean row matrix without the quiet zone (no file unless `-Path` is specified). `-Wifi` and `-VCard` accept hashtables. `-Terminal` prints a scannable QR with ANSI half-block glyphs; `-Window` opens a modal Windows Forms preview (close it to return to the console). Both switches can be combined. Image width is 250–2000 pixels (default 400). The embedded PowerShell encoder is based on [Gregoire L. Duval's MIT-licensed implementation](https://github.com/GregoireLD/Powershell-QrCodeGenerator) with its license retained in the script.

Install Microsoft's WinApp CLI once for screenshots:

```powershell
winget install Microsoft.winappcli --source winget
```

Bluetooth battery lookup uses inbox PnPUtil XML (`/enum-devices /connected /bus BTHENUM /properties /format xml`) on Windows builds supporting this format (verified on build 26200). This targets classic Bluetooth device nodes, not all BLE peripherals. The Bluetooth percentage is populated only if Windows received a battery report for that accessory. `Get-BatteryInfo` returns no rows on machines without a Windows-reported battery.

Screenshots use `winapp ui screenshot --capture-screen`, capturing the visible window rectangle as an opaque PNG with no transparent padding. It includes visible overlays or covering windows. Jump-list capture uses WinApp to locate the taskbar button, right-click it, and capture the actual Shell popup by HWND—no fixed crop or pixel-difference scan. Both commands require an **unlocked, interactive Windows desktop**.

`Get-HWInfo` returns an object with named hardware sections. Select individual sections with `-Category` (for example, `(Get-HWInfo -Category Disk).Disk`); all sections are included by default. Values come from Windows CIM/WMI, inbox Storage cmdlets, registry and native display APIs, with no third-party hardware probe or sensor service. New categories: Audio endpoints, Bluetooth PnP devices, USB controllers/devices, storage health/reliability, battery telemetry, printers, cameras/imaging devices, TPM, virtualization, firmware/Secure Boot, active displays and OS metadata. Unsupported hardware or unavailable provider readings may be empty or null. Audio direction is inferred from endpoint IDs; Bluetooth PnP presence is not connection state. Camera includes legacy imaging devices such as scanners. Display reports active source resolution, target refresh, effective DPI from scale, and HDR state when the newer API supports it; the older API exposes Advanced Color without distinguishing HDR from wide color.

## Tests

GitHub Actions runs parsing, fuzzy lookup, Bluetooth-property parsing, battery calculations, hardware-inventory checks, dependency-free QR generation and its terminal/window modes, and real window and jump-list captures on `windows-latest` with WinApp. A separate test decoder checks QR content, and PNG edge-alpha tests check for transparent borders. Hardware-specific battery readings use deterministic samples because hosted runners have no Bluetooth accessories or laptop battery.

The [GitHub Pages site](docs/index.html) is static HTML/CSS published from `docs/` using the `pages.yml` workflow. Its root sitemap is the single file [`docs/sitemap.xml`](docs/sitemap.xml), not a generated numbered sitemap. The [`wiki/`](wiki/Home.md) Markdown files are published to the repository's existing GitHub Wiki by `wiki.yml` whenever they change on `main`. The documentation tests verify each command has a site page and a Wiki page and that every sitemap URL resolves to a local site file.

For an additional local interactive check:

```powershell
.\tests\Test-Interactive.ps1
```

This opens Notepad and saves `tests/notepad.png` and `tests/notepad-jumplist.png` for visual inspection. It does not close Notepad automatically.

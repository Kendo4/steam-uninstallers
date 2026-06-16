# ============================================================
# Luatools / Millennium / Steamtools Uninstaller
# Reverses: install-plugin.ps1
# ============================================================
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$null = chcp 65001

# Plugin name (override with $env:LT_PLUGIN_NAME if needed)
$Script:PluginName = if ($env:LT_PLUGIN_NAME) { $env:LT_PLUGIN_NAME } else { "luatools" }

# ---------------------------------------------------------------------------
# Logging
# ---------------------------------------------------------------------------
$LogColors = @{
    "OK"   = "Green"
    "INFO" = "Cyan"
    "ERR"  = "Red"
    "WARN" = "Yellow"
    "LOG"  = "Magenta"
    "AUX"  = "DarkGray"
}

function Write-Log {
    param(
        [ValidateSet("OK","INFO","ERR","WARN","LOG","AUX")]
        [string]$Type,
        [string]$Message
    )
    $color = $LogColors[$Type]
    $ts = Get-Date -Format "HH:mm:ss"
    Write-Host "[$ts] " -ForegroundColor Cyan -NoNewline
    Write-Host "[$Type] $Message" -ForegroundColor $color
}

# ---------------------------------------------------------------------------
# Find Steam
# ---------------------------------------------------------------------------
function Get-SteamPath {
    $registries = @(
        "HKLM:\SOFTWARE\WOW6432Node\Valve\Steam",
        "HKLM:\SOFTWARE\Valve\Steam",
        "HKCU:\SOFTWARE\Valve\Steam"
    )
    foreach ($reg in $registries) {
        if (!(Test-Path $reg)) { continue }
        $path = (Get-ItemProperty -Path $reg -Name "InstallPath" -ErrorAction SilentlyContinue).InstallPath
        if ((Test-Path $path) -and (Test-Path (Join-Path $path "steam.exe"))) {
            return $path
        }
    }
    throw "Steam registry key not found. Is Steam installed?"
}

# ---------------------------------------------------------------------------
# Main
# ---------------------------------------------------------------------------
function Main {
    $Host.UI.RawUI.WindowTitle = "Luatools / Millennium Uninstaller"

    $steamPath  = Get-SteamPath
    $millDir    = Join-Path $steamPath "millennium"
    $pluginName = $Script:PluginName

    # -- Stop Steam ----------------------------------------------------------
    Write-Log -Type INFO -Message "Stopping Steam..."
    while (Get-Process steam -ErrorAction SilentlyContinue) {
        Get-Process steam -ErrorAction SilentlyContinue | Stop-Process -Force
        Start-Sleep -Milliseconds 500
    }
    Write-Log -Type OK -Message "Steam stopped"

    # -- Remove plugin folder ------------------------------------------------
    # Scan both the Millennium 3 path and the legacy <Steam>\plugins path,
    # matching by plugin.json name just like the installer does.
    $pluginsDir      = Join-Path $millDir "plugins"
    $legacyPluginDir = Join-Path $steamPath "plugins"
    $scanDirs = @($pluginsDir, $legacyPluginDir) | Where-Object { Test-Path $_ } | Select-Object -Unique

    $removed = $false
    foreach ($scanDir in $scanDirs) {
        foreach ($dir in (Get-ChildItem $scanDir -Directory -ErrorAction SilentlyContinue)) {
            $j = Join-Path $dir.FullName "plugin.json"
            if (Test-Path $j) {
                try {
                    $m = Get-Content $j -Raw -Encoding UTF8 | ConvertFrom-Json
                    if ($m.name -eq $pluginName) {
                        Write-Log -Type LOG -Message "Removing plugin folder: $($dir.FullName)"
                        Remove-Item $dir.FullName -Recurse -Force -ErrorAction SilentlyContinue
                        $removed = $true
                    }
                } catch {}
            }
        }
    }
    if ($removed) {
        Write-Log -Type OK -Message "Plugin '$pluginName' removed"
    } else {
        Write-Log -Type WARN -Message "Plugin '$pluginName' folder not found — already uninstalled?"
    }

    # -- Remove plugin entry from Millennium config --------------------------
    $configPath = Join-Path $millDir "config\config.json"
    if (Test-Path $configPath) {
        Write-Log -Type LOG -Message "Updating Millennium config.json..."
        try {
            $config = Get-Content $configPath -Raw -Encoding UTF8 | ConvertFrom-Json
            if ($config.plugins -and $config.plugins.enabledPlugins) {
                $config.plugins.enabledPlugins = @(
                    $config.plugins.enabledPlugins | Where-Object { $_ -ne $pluginName }
                )
                $config | ConvertTo-Json -Depth 10 | Set-Content $configPath -Encoding UTF8
                Write-Log -Type OK -Message "Plugin removed from Millennium config"
            }
        } catch {
            Write-Log -Type WARN -Message "Could not update config.json: $_"
        }
    }

    # -- Remove Millennium DLLs and folder -----------------------------------
    Write-Log -Type LOG -Message "Removing Millennium files..."
    foreach ($f in @("wsock32.dll", "millennium.dll", "python311.dll")) {
        $fp = Join-Path $steamPath $f
        if (Test-Path $fp) {
            Remove-Item $fp -Force -ErrorAction SilentlyContinue
            Write-Log -Type AUX -Message "Removed $f"
        }
    }
    if (Test-Path $millDir) {
        Remove-Item $millDir -Recurse -Force -ErrorAction SilentlyContinue
        Write-Log -Type OK -Message "Millennium folder removed"
    } else {
        Write-Log -Type WARN -Message "Millennium folder not found — already removed?"
    }

    # -- Remove Steamtools DLLs ----------------------------------------------
    Write-Log -Type LOG -Message "Removing Steamtools files..."
    foreach ($f in @("dwmapi.dll", "xinput1_4.dll")) {
        $fp = Join-Path $steamPath $f
        if (Test-Path $fp) {
            Remove-Item $fp -Force -ErrorAction SilentlyContinue
            Write-Log -Type AUX -Message "Removed $f"
        }
    }
    Write-Log -Type OK -Message "Steamtools removed"

    # -- Remove leftover CloudRedirectCLI.exe --------------------------------
    $cliExe = Join-Path $steamPath "CloudRedirectCLI.exe"
    if (Test-Path $cliExe) {
        Remove-Item $cliExe -Force -ErrorAction SilentlyContinue
        Write-Log -Type AUX -Message "Removed CloudRedirectCLI.exe"
    }

    # -- Restart Steam -------------------------------------------------------
    Write-Log -Type INFO -Message "Starting Steam..."
    Start-Process (Join-Path $steamPath "steam.exe")

    Write-Host ""
    Write-Log -Type OK -Message "Luatools / Millennium / Steamtools uninstall complete!"
    Write-Host ""
    Write-Host "Press any key to exit..." -ForegroundColor Yellow
    try { $null = [System.Console]::ReadKey($true) } catch {}
}

Main

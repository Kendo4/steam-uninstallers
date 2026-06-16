# ============================================================
# Spicetify Uninstaller
# Reverses: install.ps1
# ============================================================
$ErrorActionPreference = 'Stop'
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12

# Same paths used by the installer
$spicetifyFolderPath    = "$env:LOCALAPPDATA\spicetify"
$spicetifyOldFolderPath = "$HOME\spicetify-cli"

# ---------------------------------------------------------------------------
# Helpers (mirrored from installer)
# ---------------------------------------------------------------------------
function Write-Success {
    Write-Host -Object ' > OK' -ForegroundColor 'Green'
}

function Write-Skipped {
    Write-Host -Object ' > SKIPPED' -ForegroundColor 'Yellow'
}

function Test-PowerShellVersion {
    $PSVersionTable.PSVersion -ge [version]'5.1'
}

function Test-Admin {
    $currentUser = New-Object Security.Principal.WindowsPrincipal(
        [Security.Principal.WindowsIdentity]::GetCurrent()
    )
    $currentUser.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
}

# ---------------------------------------------------------------------------
# Uninstall steps
# ---------------------------------------------------------------------------

# Check PowerShell version
Write-Host -Object 'Checking PowerShell version...' -NoNewline
if (-not (Test-PowerShellVersion)) {
    Write-Host ' > ERROR' -ForegroundColor Red
    Write-Warning 'PowerShell 5.1 or higher is required.'
    Pause; exit
}
Write-Success

# Warn if running as admin (same guard as the installer)
if (Test-Admin) {
    Write-Warning 'Script is running as administrator — this may cause permission issues.'
}

# Restore Spotify to its original unpatched state
Write-Host -Object 'Restoring Spotify via spicetify restore...' -NoNewline
if (Get-Command spicetify -ErrorAction SilentlyContinue) {
    try {
        spicetify restore
        Write-Success
    } catch {
        Write-Host " > WARNING: restore failed: $_" -ForegroundColor Yellow
    }
} else {
    Write-Skipped
    Write-Host -Object 'spicetify not found in PATH — Spotify restore skipped.' -ForegroundColor Yellow
}

# Remove spicetify from the user PATH
# Reverses Add-SpicetifyToPath from the installer
Write-Host -Object 'Removing spicetify from PATH...' -NoNewline
try {
    $user = [EnvironmentVariableTarget]::User
    $path = [Environment]::GetEnvironmentVariable('PATH', $user)

    # Strip both the new and old folder paths (same entries the installer added)
    $path = $path -replace "([;]?)$([regex]::Escape($spicetifyFolderPath))([;]?)", ';'
    $path = $path -replace "([;]?)$([regex]::Escape($spicetifyOldFolderPath))\\*([;]?)", ';'
    $path = ($path -replace ';;+', ';').Trim(';')

    [Environment]::SetEnvironmentVariable('PATH', $path, $user)
    $env:PATH = $path
    Write-Success
} catch {
    Write-Host " > ERROR removing from PATH: $_" -ForegroundColor Red
}

# Delete the main spicetify folder  ($env:LOCALAPPDATA\spicetify)
if (Test-Path $spicetifyFolderPath) {
    Write-Host -Object "Removing $spicetifyFolderPath..." -NoNewline
    Remove-Item -Path $spicetifyFolderPath -Recurse -Force -ErrorAction SilentlyContinue
    Write-Success
} else {
    Write-Host -Object "Folder not found, skipping: $spicetifyFolderPath" -ForegroundColor Yellow
}

# Delete the legacy folder ($HOME\spicetify-cli) if still present
if (Test-Path $spicetifyOldFolderPath) {
    Write-Host -Object "Removing legacy folder $spicetifyOldFolderPath..." -NoNewline
    Remove-Item -Path $spicetifyOldFolderPath -Recurse -Force -ErrorAction SilentlyContinue
    Write-Success
} else {
    Write-Host -Object "Legacy folder not found, skipping: $spicetifyOldFolderPath" -ForegroundColor Yellow
}

Write-Host ""
Write-Host -Object 'Spicetify was successfully uninstalled!' -ForegroundColor 'Green'
Write-Host ""
Write-Host "Press any key to exit..." -ForegroundColor Yellow
try { $null = [System.Console]::ReadKey($true) } catch {}

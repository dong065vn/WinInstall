# WinAppBackup - Restore apps from backup
# Inspired by winstall (https://github.com/omaha-consulting/winstall)

param(
    [Parameter(Mandatory=$false)]
    [string]$BackupFile,
    [switch]$SkipInstalled,
    [switch]$Silent,
    [int]$MaxParallel = 1
)

$ErrorActionPreference = "Continue"

# Set UTF-8 encoding for proper Unicode support
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
chcp 65001 | Out-Null

function Write-Log {
    param([string]$Message, [string]$Type = "INFO")
    if (-not $Silent) {
        $color = switch ($Type) {
            "SUCCESS" { "Green" }
            "WARNING" { "Yellow" }
            "ERROR" { "Red" }
            "PROGRESS" { "Cyan" }
            default { "White" }
        }
        Write-Host "[$Type] $Message" -ForegroundColor $color
    }
}

function Test-WingetInstalled {
    try {
        $null = winget --version
        return $true
    } catch {
        return $false
    }
}

function Get-BackupFile {
    # If no file specified, look for latest backup
    if (-not $BackupFile) {
        $backupDir = ".\backup"
        if (Test-Path $backupDir) {
            $latestJson = Get-ChildItem -Path $backupDir -Filter "*.json" | 
                Sort-Object LastWriteTime -Descending | 
                Select-Object -First 1
            
            if ($latestJson) {
                return $latestJson.FullName
            }
        }
        return $null
    }
    
    if (Test-Path $BackupFile) {
        return $BackupFile
    }
    
    return $null
}

function Get-InstalledAppIds {
    $installedIds = @()
    
    # Use winget export for better Unicode support
    $tempFile = [System.IO.Path]::GetTempFileName() + ".json"
    
    try {
        $null = winget export -o $tempFile --accept-source-agreements 2>$null
        
        if (Test-Path $tempFile) {
            $content = Get-Content -Path $tempFile -Raw -Encoding UTF8 | ConvertFrom-Json
            
            if ($content.Sources) {
                foreach ($source in $content.Sources) {
                    foreach ($pkg in $source.Packages) {
                        $installedIds += $pkg.PackageIdentifier
                    }
                }
            }
        }
    }
    finally {
        if (Test-Path $tempFile) { Remove-Item $tempFile -Force }
    }
    
    return $installedIds
}


function Import-BackupJson {
    param([string]$FilePath)
    
    $content = Get-Content -Path $FilePath -Raw | ConvertFrom-Json
    $apps = @()
    
    # Support both winget import schema and simple array
    if ($content.Sources) {
        foreach ($package in $content.Sources[0].Packages) {
            $apps += @{
                Id = if ($package.PackageIdentifier) { $package.PackageIdentifier } else { $package.Id }
                Version = $package.Version
            }
        }
    } elseif ($content -is [array]) {
        foreach ($item in $content) {
            $apps += @{
                Id = $item.Id
                Version = $item.Version
            }
        }
    }
    
    return $apps
}

function Install-App {
    param(
        [string]$AppId,
        [string]$Version,
        [int]$Current,
        [int]$Total
    )
    
    Write-Log "[$Current/$Total] Installing $AppId..." "PROGRESS"
    
    $versionParam = if ($Version) { "-v `"$Version`"" } else { "" }
    $result = winget install --id=$AppId $versionParam -e --accept-source-agreements --accept-package-agreements 2>&1
    
    if ($LASTEXITCODE -eq 0) {
        Write-Log "Successfully installed $AppId" "SUCCESS"
        return $true
    } else {
        Write-Log "Failed to install $AppId" "ERROR"
        return $false
    }
}

# Main execution
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   WinAppBackup - Restore Your Apps" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

if (-not (Test-WingetInstalled)) {
    Write-Log "winget is not installed. Please install Windows Package Manager first." "ERROR"
    exit 1
}

$backupPath = Get-BackupFile
if (-not $backupPath) {
    Write-Log "No backup file found. Please specify a backup file with -BackupFile parameter." "ERROR"
    Write-Host "`nUsage: .\restore-apps.ps1 -BackupFile <path-to-backup.json>" -ForegroundColor Yellow
    exit 1
}

Write-Log "Using backup file: $backupPath"

$apps = Import-BackupJson -FilePath $backupPath
Write-Log "Found $($apps.Count) apps in backup"

# Skip already installed apps if requested
if ($SkipInstalled) {
    Write-Log "Checking for already installed apps..."
    $installedIds = Get-InstalledAppIds
    $appsToInstall = $apps | Where-Object { $_.Id -notin $installedIds }
    $skipped = $apps.Count - $appsToInstall.Count
    Write-Log "Skipping $skipped already installed apps" "WARNING"
    $apps = $appsToInstall
}

if ($apps.Count -eq 0) {
    Write-Log "No apps to install." "WARNING"
    exit 0
}

Write-Host "`nStarting installation of $($apps.Count) apps...`n" -ForegroundColor Yellow

$successCount = 0
$failCount = 0
$current = 0

foreach ($app in $apps) {
    $current++
    $success = Install-App -AppId $app.Id -Version $app.Version -Current $current -Total $apps.Count
    
    if ($success) {
        $successCount++
    } else {
        $failCount++
    }
}

Write-Host "`n========================================" -ForegroundColor Green
Write-Host "   Restore Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "`nResults:"
Write-Host "  Successful: $successCount" -ForegroundColor Green
Write-Host "  Failed: $failCount" -ForegroundColor $(if ($failCount -gt 0) { "Red" } else { "Green" })
Write-Host "  Total: $($apps.Count)`n"

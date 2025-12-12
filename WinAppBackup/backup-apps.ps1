# WinAppBackup - Backup installed apps using winget
# Inspired by winstall (https://github.com/omaha-consulting/winstall)

param(
    [string]$OutputPath = ".\backup",
    [switch]$IncludeVersions,
    [switch]$Silent
)

$ErrorActionPreference = "Stop"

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

function Get-InstalledApps {
    Write-Log "Fetching installed apps from winget..."
    
    $apps = @()
    
    # Use winget export for better Unicode support
    $tempFile = [System.IO.Path]::GetTempFileName() + ".json"
    
    try {
        $null = winget export -o $tempFile --accept-source-agreements 2>$null
        
        if (Test-Path $tempFile) {
            $content = Get-Content -Path $tempFile -Raw -Encoding UTF8 | ConvertFrom-Json
            
            if ($content.Sources) {
                foreach ($source in $content.Sources) {
                    foreach ($pkg in $source.Packages) {
                        $apps += @{
                            Id = $pkg.PackageIdentifier
                            Version = if ($pkg.Version) { $pkg.Version } else { "Latest" }
                        }
                    }
                }
            }
        }
    }
    finally {
        if (Test-Path $tempFile) { Remove-Item $tempFile -Force }
    }
    
    return $apps
}


function Export-ToJson {
    param([array]$Apps, [string]$FilePath)
    
    # Generate winget import compatible JSON (schema from winstall)
    $schema = @{
        '$schema' = "https://aka.ms/winget-packages.schema.1.0.json"
        WinGetVersion = "1.6.0"
        CreationDate = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
        Sources = @(
            @{
                Packages = @()
                SourceDetails = @{
                    Argument = "https://cdn.winget.microsoft.com/cache"
                    Identifier = "Microsoft.Winget.Source_8wekyb3d8bbwe"
                    Name = "winget"
                    Type = "Microsoft.PreIndexed.Package"
                }
            }
        )
    }
    
    foreach ($app in $Apps) {
        $package = @{ PackageIdentifier = $app.Id }
        if ($IncludeVersions -and $app.Version) {
            $package.Version = $app.Version
        }
        $schema.Sources[0].Packages += $package
    }
    
    $schema | ConvertTo-Json -Depth 10 | Out-File -FilePath $FilePath -Encoding UTF8
}

function Export-ToBatch {
    param([array]$Apps, [string]$FilePath)
    
    $content = "@echo off`r`n"
    $content += "REM WinAppBackup - Restore Script (Batch)`r`n"
    $content += "REM Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`r`n"
    $content += "REM Total apps: $($Apps.Count)`r`n`r`n"
    $content += "echo Installing $($Apps.Count) apps...`r`n`r`n"
    
    foreach ($app in $Apps) {
        $versionParam = if ($IncludeVersions -and $app.Version) { " -v `"$($app.Version)`"" } else { "" }
        $content += "winget install --id=$($app.Id)$versionParam -e --accept-source-agreements --accept-package-agreements`r`n"
    }
    
    $content += "`r`necho.`r`necho Installation complete!`r`npause"
    $content | Out-File -FilePath $FilePath -Encoding ASCII
}

function Export-ToPowerShell {
    param([array]$Apps, [string]$FilePath)
    
    $content = "# WinAppBackup - Restore Script (PowerShell)`r`n"
    $content += "# Generated: $(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')`r`n"
    $content += "# Total apps: $($Apps.Count)`r`n`r`n"
    $content += "Write-Host `"Installing $($Apps.Count) apps...`" -ForegroundColor Cyan`r`n`r`n"
    $content += "`$apps = @(`r`n"
    
    foreach ($app in $Apps) {
        $versionParam = if ($IncludeVersions -and $app.Version) { ", Version = '$($app.Version)'" } else { "" }
        $content += "    @{ Id = '$($app.Id)'$versionParam }`r`n"
    }
    
    $content += ")`r`n`r`n"
    $content += "`$total = `$apps.Count`r`n"
    $content += "`$current = 0`r`n`r`n"
    $content += "foreach (`$app in `$apps) {`r`n"
    $content += "    `$current++`r`n"
    $content += "    Write-Host `"[`$current/`$total] Installing `$(`$app.Id)...`" -ForegroundColor Yellow`r`n"
    $content += "    `$versionParam = if (`$app.Version) { `"-v `$(`$app.Version)`" } else { `"`" }`r`n"
    $content += "    winget install --id=`$(`$app.Id) `$versionParam -e --accept-source-agreements --accept-package-agreements`r`n"
    $content += "}`r`n`r`n"
    $content += "Write-Host `"`nInstallation complete!`" -ForegroundColor Green`r`n"
    
    $content | Out-File -FilePath $FilePath -Encoding UTF8
}

# Main execution
Write-Host "`n========================================" -ForegroundColor Cyan
Write-Host "   WinAppBackup - Backup Your Apps" -ForegroundColor Cyan
Write-Host "========================================`n" -ForegroundColor Cyan

if (-not (Test-WingetInstalled)) {
    Write-Log "winget is not installed. Please install Windows Package Manager first." "ERROR"
    exit 1
}

# Create output directory
if (-not (Test-Path $OutputPath)) {
    New-Item -ItemType Directory -Path $OutputPath -Force | Out-Null
}

$timestamp = Get-Date -Format "yyyyMMdd_HHmmss"
$computerName = $env:COMPUTERNAME

# Get installed apps
$apps = Get-InstalledApps
Write-Log "Found $($apps.Count) installed apps" "SUCCESS"

# Export files
$jsonFile = Join-Path $OutputPath "apps_backup_${computerName}_${timestamp}.json"
$batFile = Join-Path $OutputPath "restore_apps_${computerName}_${timestamp}.bat"
$ps1File = Join-Path $OutputPath "restore_apps_${computerName}_${timestamp}.ps1"

Export-ToJson -Apps $apps -FilePath $jsonFile
Write-Log "Exported JSON: $jsonFile" "SUCCESS"

Export-ToBatch -Apps $apps -FilePath $batFile
Write-Log "Exported Batch: $batFile" "SUCCESS"

Export-ToPowerShell -Apps $apps -FilePath $ps1File
Write-Log "Exported PowerShell: $ps1File" "SUCCESS"

Write-Host "`n========================================" -ForegroundColor Green
Write-Host "   Backup Complete!" -ForegroundColor Green
Write-Host "========================================" -ForegroundColor Green
Write-Host "`nFiles saved to: $OutputPath"
Write-Host "Total apps backed up: $($apps.Count)`n"

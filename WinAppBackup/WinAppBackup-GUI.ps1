# WinAppBackup - GUI Application
# A simple Windows Forms GUI for backup and restore

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$ErrorActionPreference = "SilentlyContinue"

# Set console encoding to UTF-8 for proper Unicode support
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
chcp 65001 | Out-Null

# Check winget
function Test-Winget {
    try { $null = winget --version; return $true } catch { return $false }
}

# Get installed apps using winget export for better Unicode support
function Get-InstalledApps {
    $apps = @()
    
    # Use winget export to JSON for proper Unicode handling
    $tempFile = [System.IO.Path]::GetTempFileName() + ".json"
    
    try {
        $null = winget export -o $tempFile --accept-source-agreements 2>$null
        
        if (Test-Path $tempFile) {
            $content = Get-Content -Path $tempFile -Raw -Encoding UTF8 | ConvertFrom-Json
            
            if ($content.Sources) {
                foreach ($source in $content.Sources) {
                    foreach ($pkg in $source.Packages) {
                        $apps += [PSCustomObject]@{
                            Name = $pkg.PackageIdentifier
                            Id = $pkg.PackageIdentifier
                            Version = if ($pkg.Version) { $pkg.Version } else { "Latest" }
                            Selected = $true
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

# Create main form
$form = New-Object System.Windows.Forms.Form
$form.Text = "WinAppBackup - Backup & Restore Windows Apps"
$form.Size = New-Object System.Drawing.Size(800, 600)
$form.StartPosition = "CenterScreen"
# Use Segoe UI with Unicode support
$unicodeFont = New-Object System.Drawing.Font("Segoe UI", 9, [System.Drawing.FontStyle]::Regular, [System.Drawing.GraphicsUnit]::Point, 0)
$form.Font = $unicodeFont

# Tab control
$tabControl = New-Object System.Windows.Forms.TabControl
$tabControl.Location = New-Object System.Drawing.Point(10, 10)
$tabControl.Size = New-Object System.Drawing.Size(765, 540)

# Backup Tab
$tabBackup = New-Object System.Windows.Forms.TabPage
$tabBackup.Text = "Backup Apps"
$tabBackup.Padding = New-Object System.Windows.Forms.Padding(10)

$lblBackupInfo = New-Object System.Windows.Forms.Label
$lblBackupInfo.Location = New-Object System.Drawing.Point(10, 10)
$lblBackupInfo.Size = New-Object System.Drawing.Size(730, 30)
$lblBackupInfo.Text = "Select apps to backup. Click 'Scan Apps' to load installed applications."

$btnScan = New-Object System.Windows.Forms.Button
$btnScan.Location = New-Object System.Drawing.Point(10, 45)
$btnScan.Size = New-Object System.Drawing.Size(120, 30)
$btnScan.Text = "Scan Apps"
$btnScan.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 212)
$btnScan.ForeColor = [System.Drawing.Color]::White
$btnScan.FlatStyle = "Flat"


$listViewApps = New-Object System.Windows.Forms.ListView
$listViewApps.Location = New-Object System.Drawing.Point(10, 85)
$listViewApps.Size = New-Object System.Drawing.Size(730, 350)
$listViewApps.View = "Details"
$listViewApps.CheckBoxes = $true
$listViewApps.FullRowSelect = $true
$listViewApps.GridLines = $true
$listViewApps.Font = $unicodeFont
$listViewApps.Columns.Add("Name", 300)
$listViewApps.Columns.Add("ID", 280)
$listViewApps.Columns.Add("Version", 130)

$btnSelectAll = New-Object System.Windows.Forms.Button
$btnSelectAll.Location = New-Object System.Drawing.Point(140, 45)
$btnSelectAll.Size = New-Object System.Drawing.Size(100, 30)
$btnSelectAll.Text = "Select All"

$btnDeselectAll = New-Object System.Windows.Forms.Button
$btnDeselectAll.Location = New-Object System.Drawing.Point(250, 45)
$btnDeselectAll.Size = New-Object System.Drawing.Size(100, 30)
$btnDeselectAll.Text = "Deselect All"

$btnBackup = New-Object System.Windows.Forms.Button
$btnBackup.Location = New-Object System.Drawing.Point(10, 445)
$btnBackup.Size = New-Object System.Drawing.Size(150, 40)
$btnBackup.Text = "Backup Selected"
$btnBackup.BackColor = [System.Drawing.Color]::FromArgb(16, 124, 16)
$btnBackup.ForeColor = [System.Drawing.Color]::White
$btnBackup.FlatStyle = "Flat"

$lblStatus = New-Object System.Windows.Forms.Label
$lblStatus.Location = New-Object System.Drawing.Point(170, 455)
$lblStatus.Size = New-Object System.Drawing.Size(570, 25)
$lblStatus.Text = "Ready"

# Event handlers
$btnScan.Add_Click({
    $lblStatus.Text = "Scanning installed apps..."
    $form.Cursor = [System.Windows.Forms.Cursors]::WaitCursor
    $listViewApps.Items.Clear()
    
    $script:installedApps = Get-InstalledApps
    
    foreach ($app in $script:installedApps) {
        $item = New-Object System.Windows.Forms.ListViewItem($app.Name)
        $item.SubItems.Add($app.Id)
        $item.SubItems.Add($app.Version)
        $item.Checked = $true
        $item.Tag = $app
        $listViewApps.Items.Add($item)
    }
    
    $form.Cursor = [System.Windows.Forms.Cursors]::Default
    $lblStatus.Text = "Found $($script:installedApps.Count) apps"
})

$btnSelectAll.Add_Click({
    foreach ($item in $listViewApps.Items) { $item.Checked = $true }
})

$btnDeselectAll.Add_Click({
    foreach ($item in $listViewApps.Items) { $item.Checked = $false }
})

$btnBackup.Add_Click({
    $selectedApps = @()
    foreach ($item in $listViewApps.CheckedItems) {
        $selectedApps += $item.Tag
    }
    
    if ($selectedApps.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show("Please select at least one app to backup.", "No Apps Selected", "OK", "Warning")
        return
    }
    
    $saveDialog = New-Object System.Windows.Forms.SaveFileDialog
    $saveDialog.Filter = "JSON files (*.json)|*.json|Batch files (*.bat)|*.bat|PowerShell files (*.ps1)|*.ps1"
    $saveDialog.FileName = "apps_backup_$($env:COMPUTERNAME)_$(Get-Date -Format 'yyyyMMdd')"
    
    if ($saveDialog.ShowDialog() -eq "OK") {
        $filePath = $saveDialog.FileName
        $ext = [System.IO.Path]::GetExtension($filePath)
        
        switch ($ext) {
            ".json" {
                $schema = @{
                    '$schema' = "https://aka.ms/winget-packages.schema.1.0.json"
                    WinGetVersion = "1.6.0"
                    CreationDate = (Get-Date -Format "yyyy-MM-dd HH:mm:ss")
                    Sources = @(@{
                        Packages = @($selectedApps | ForEach-Object { @{ PackageIdentifier = $_.Id; Version = $_.Version } })
                        SourceDetails = @{
                            Name = "winget"
                            Type = "Microsoft.PreIndexed.Package"
                        }
                    })
                }
                $schema | ConvertTo-Json -Depth 10 | Out-File -FilePath $filePath -Encoding UTF8
            }
            ".bat" {
                $content = "@echo off`r`nREM WinAppBackup Restore Script`r`n"
                foreach ($app in $selectedApps) {
                    $content += "winget install --id=$($app.Id) -e --accept-source-agreements --accept-package-agreements`r`n"
                }
                $content += "pause"
                $content | Out-File -FilePath $filePath -Encoding ASCII
            }
            ".ps1" {
                $content = "# WinAppBackup Restore Script`r`n"
                foreach ($app in $selectedApps) {
                    $content += "winget install --id=$($app.Id) -e --accept-source-agreements --accept-package-agreements`r`n"
                }
                $content | Out-File -FilePath $filePath -Encoding UTF8
            }
        }
        
        $lblStatus.Text = "Backup saved: $filePath"
        [System.Windows.Forms.MessageBox]::Show("Backup saved successfully!`n`nFile: $filePath`nApps: $($selectedApps.Count)", "Backup Complete", "OK", "Information")
    }
})

$tabBackup.Controls.AddRange(@($lblBackupInfo, $btnScan, $listViewApps, $btnSelectAll, $btnDeselectAll, $btnBackup, $lblStatus))


# Restore Tab
$tabRestore = New-Object System.Windows.Forms.TabPage
$tabRestore.Text = "Restore Apps"
$tabRestore.Padding = New-Object System.Windows.Forms.Padding(10)

$lblRestoreInfo = New-Object System.Windows.Forms.Label
$lblRestoreInfo.Location = New-Object System.Drawing.Point(10, 10)
$lblRestoreInfo.Size = New-Object System.Drawing.Size(730, 30)
$lblRestoreInfo.Text = "Load a backup file and restore your apps. Supports JSON, BAT, and PS1 files."

$btnLoadBackup = New-Object System.Windows.Forms.Button
$btnLoadBackup.Location = New-Object System.Drawing.Point(10, 45)
$btnLoadBackup.Size = New-Object System.Drawing.Size(150, 30)
$btnLoadBackup.Text = "Load Backup File"
$btnLoadBackup.BackColor = [System.Drawing.Color]::FromArgb(0, 120, 212)
$btnLoadBackup.ForeColor = [System.Drawing.Color]::White
$btnLoadBackup.FlatStyle = "Flat"

$listViewRestore = New-Object System.Windows.Forms.ListView
$listViewRestore.Location = New-Object System.Drawing.Point(10, 85)
$listViewRestore.Size = New-Object System.Drawing.Size(730, 350)
$listViewRestore.View = "Details"
$listViewRestore.CheckBoxes = $true
$listViewRestore.FullRowSelect = $true
$listViewRestore.GridLines = $true
$listViewRestore.Font = $unicodeFont
$listViewRestore.Columns.Add("App ID", 400)
$listViewRestore.Columns.Add("Version", 150)
$listViewRestore.Columns.Add("Status", 160)

$btnRestore = New-Object System.Windows.Forms.Button
$btnRestore.Location = New-Object System.Drawing.Point(10, 445)
$btnRestore.Size = New-Object System.Drawing.Size(150, 40)
$btnRestore.Text = "Restore Selected"
$btnRestore.BackColor = [System.Drawing.Color]::FromArgb(16, 124, 16)
$btnRestore.ForeColor = [System.Drawing.Color]::White
$btnRestore.FlatStyle = "Flat"

$chkSkipInstalled = New-Object System.Windows.Forms.CheckBox
$chkSkipInstalled.Location = New-Object System.Drawing.Point(170, 455)
$chkSkipInstalled.Size = New-Object System.Drawing.Size(200, 25)
$chkSkipInstalled.Text = "Skip already installed apps"
$chkSkipInstalled.Checked = $true

$lblRestoreStatus = New-Object System.Windows.Forms.Label
$lblRestoreStatus.Location = New-Object System.Drawing.Point(380, 455)
$lblRestoreStatus.Size = New-Object System.Drawing.Size(360, 25)
$lblRestoreStatus.Text = "Ready"

$progressBar = New-Object System.Windows.Forms.ProgressBar
$progressBar.Location = New-Object System.Drawing.Point(10, 490)
$progressBar.Size = New-Object System.Drawing.Size(730, 15)
$progressBar.Style = "Continuous"

$btnLoadBackup.Add_Click({
    $openDialog = New-Object System.Windows.Forms.OpenFileDialog
    $openDialog.Filter = "Backup files (*.json;*.bat;*.ps1)|*.json;*.bat;*.ps1|All files (*.*)|*.*"
    
    if ($openDialog.ShowDialog() -eq "OK") {
        $listViewRestore.Items.Clear()
        $filePath = $openDialog.FileName
        $ext = [System.IO.Path]::GetExtension($filePath)
        
        $script:restoreApps = @()
        
        if ($ext -eq ".json") {
            $content = Get-Content -Path $filePath -Raw | ConvertFrom-Json
            if ($content.Sources) {
                foreach ($pkg in $content.Sources[0].Packages) {
                    $script:restoreApps += @{
                        Id = if ($pkg.PackageIdentifier) { $pkg.PackageIdentifier } else { $pkg.Id }
                        Version = $pkg.Version
                    }
                }
            }
        } else {
            $content = Get-Content -Path $filePath
            foreach ($line in $content) {
                if ($line -match 'winget install --id=([^\s]+)') {
                    $script:restoreApps += @{ Id = $Matches[1]; Version = "" }
                }
            }
        }
        
        foreach ($app in $script:restoreApps) {
            $item = New-Object System.Windows.Forms.ListViewItem($app.Id)
            $item.SubItems.Add($app.Version)
            $item.SubItems.Add("Pending")
            $item.Checked = $true
            $item.Tag = $app
            $listViewRestore.Items.Add($item)
        }
        
        $lblRestoreStatus.Text = "Loaded $($script:restoreApps.Count) apps from backup"
    }
})

$btnRestore.Add_Click({
    $selectedItems = @($listViewRestore.CheckedItems)
    if ($selectedItems.Count -eq 0) {
        [System.Windows.Forms.MessageBox]::Show("Please select at least one app to restore.", "No Apps Selected", "OK", "Warning")
        return
    }
    
    $result = [System.Windows.Forms.MessageBox]::Show("Install $($selectedItems.Count) apps?", "Confirm Restore", "YesNo", "Question")
    if ($result -ne "Yes") { return }
    
    $progressBar.Maximum = $selectedItems.Count
    $progressBar.Value = 0
    $successCount = 0
    $failCount = 0
    
    foreach ($item in $selectedItems) {
        $app = $item.Tag
        $item.SubItems[2].Text = "Installing..."
        $form.Refresh()
        
        $versionParam = if ($app.Version) { "-v `"$($app.Version)`"" } else { "" }
        $result = winget install --id=$($app.Id) $versionParam -e --accept-source-agreements --accept-package-agreements 2>&1
        
        if ($LASTEXITCODE -eq 0) {
            $item.SubItems[2].Text = "Installed"
            $item.BackColor = [System.Drawing.Color]::LightGreen
            $successCount++
        } else {
            $item.SubItems[2].Text = "Failed"
            $item.BackColor = [System.Drawing.Color]::LightCoral
            $failCount++
        }
        
        $progressBar.Value++
        $lblRestoreStatus.Text = "Progress: $($progressBar.Value)/$($selectedItems.Count)"
        $form.Refresh()
    }
    
    $lblRestoreStatus.Text = "Complete! Success: $successCount, Failed: $failCount"
    [System.Windows.Forms.MessageBox]::Show("Restore complete!`n`nSuccessful: $successCount`nFailed: $failCount", "Restore Complete", "OK", "Information")
})

$tabRestore.Controls.AddRange(@($lblRestoreInfo, $btnLoadBackup, $listViewRestore, $btnRestore, $chkSkipInstalled, $lblRestoreStatus, $progressBar))

# Add tabs to control
$tabControl.Controls.AddRange(@($tabBackup, $tabRestore))
$form.Controls.Add($tabControl)

# Check winget on startup
if (-not (Test-Winget)) {
    [System.Windows.Forms.MessageBox]::Show("Windows Package Manager (winget) is not installed.`nPlease install it from the Microsoft Store or GitHub.", "winget Not Found", "OK", "Error")
}

# Show form
[void]$form.ShowDialog()

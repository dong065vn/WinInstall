# WinAppBackup

Ứng dụng backup và restore các app đã cài đặt trên Windows sử dụng Windows Package Manager (winget).

Lấy cảm hứng từ [winstall](https://github.com/omaha-consulting/winstall).

## Yêu cầu

- Windows 10/11
- Windows Package Manager (winget) - có sẵn trên Windows 10/11 hoặc [tải tại đây](https://github.com/microsoft/winget-cli/releases)

## Cách sử dụng

### 1. Giao diện đồ họa (GUI)

Chạy file `WinAppBackup-GUI.ps1`:

```powershell
powershell -ExecutionPolicy Bypass -File WinAppBackup-GUI.ps1
```

Hoặc click chuột phải → "Run with PowerShell"

**Tính năng:**
- Tab Backup: Quét và chọn app để backup
- Tab Restore: Load file backup và cài đặt lại app
- Hỗ trợ xuất file JSON, BAT, PS1

### 2. Command Line - Backup

```powershell
# Backup tất cả app
.\backup-apps.ps1

# Backup với version cụ thể
.\backup-apps.ps1 -IncludeVersions

# Chỉ định thư mục output
.\backup-apps.ps1 -OutputPath "D:\MyBackup"
```

**Output:**
- `apps_backup_<PC>_<timestamp>.json` - File JSON cho winget import
- `restore_apps_<PC>_<timestamp>.bat` - Script batch
- `restore_apps_<PC>_<timestamp>.ps1` - Script PowerShell

### 3. Command Line - Restore

```powershell
# Restore từ file backup mới nhất
.\restore-apps.ps1

# Restore từ file cụ thể
.\restore-apps.ps1 -BackupFile ".\backup\apps_backup.json"

# Bỏ qua app đã cài
.\restore-apps.ps1 -SkipInstalled
```

### 4. Sử dụng winget import trực tiếp

```powershell
winget import --import-file "apps_backup.json" --accept-source-agreements --accept-package-agreements
```

## Cấu trúc file backup (JSON)

```json
{
  "$schema": "https://aka.ms/winget-packages.schema.1.0.json",
  "WinGetVersion": "1.6.0",
  "Sources": [{
    "Packages": [
      { "PackageIdentifier": "Google.Chrome" },
      { "PackageIdentifier": "Mozilla.Firefox" }
    ],
    "SourceDetails": {
      "Name": "winget",
      "Type": "Microsoft.PreIndexed.Package"
    }
  }]
}
```

## Workflow khi cài lại Windows

1. **Trước khi cài lại:** Chạy backup và lưu file ra USB/Cloud
2. **Sau khi cài Windows mới:** Copy file backup vào máy
3. **Chạy restore:** Sử dụng GUI hoặc command line để cài lại tất cả app

## License

MIT

# Export Rimbana ke Web (HTML5) lalu buat zip siap unggah ke itch.io.
#
# Pakai (dari folder proyek, Godot editor sebaiknya ditutup):
#   powershell -ExecutionPolicy Bypass -File tools/export_web.ps1
# Godot di tempat lain:
#   powershell -ExecutionPolicy Bypass -File tools/export_web.ps1 -Godot "D:\Godot\godot_console.exe"
#
# Hasil:
#   build/web/index.html (+ .js .wasm .pck ...)   untuk uji lokal
#   build/rimbana_web.zip                          isi build/web di AKAR zip (syarat itch.io)
# Preset "Web" ada di export_presets.cfg. Folder build/ di-gitignore.

param(
    [string]$Godot = "$env:USERPROFILE\Downloads\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
)

$ErrorActionPreference = "Stop"
$root = Split-Path -Parent $PSScriptRoot
$web = Join-Path $root "build\web"
$zip = Join-Path $root "build\rimbana_web.zip"

if (-not (Test-Path $Godot)) { throw "Godot tidak ditemukan: $Godot (beri -Godot <path>)" }

# Bersihkan hasil lama supaya tidak ada file basi ikut ter-zip. Yang dihapus
# isinya saja: folder build/web boleh sedang dipakai server uji lokal.
New-Item -ItemType Directory -Force $web | Out-Null
Get-ChildItem $web | Remove-Item -Recurse -Force
if (Test-Path $zip) { Remove-Item -Force $zip }

# Import dulu (mis. setelah .import berubah), lalu export release.
& $Godot --headless --path $root --import
& $Godot --headless --path $root --export-release "Web" "build/web/index.html"
if (-not (Test-Path (Join-Path $web "index.pck"))) { throw "Export gagal: build/web/index.pck tidak ada" }

# Isi folder (bukan foldernya) -> file ada di akar zip.
Compress-Archive -Path (Join-Path $web "*") -DestinationPath $zip

Get-ChildItem $web | Sort-Object Length -Descending |
    Format-Table Name, @{ n = "MB"; e = { [math]::Round($_.Length / 1MB, 2) } } -AutoSize
"Zip: {0} ({1} MB)" -f $zip, [math]::Round((Get-Item $zip).Length / 1MB, 2)

# Скрипт для создания простых иконок приложения
# Запусти: .\FIX_ICONS.ps1

$resPath = "android\app\src\main\res"

# Создаём директории если их нет
$densityFolders = @("mipmap-mdpi", "mipmap-hdpi", "mipmap-xhdpi", "mipmap-xxhdpi", "mipmap-xxxhdpi")
foreach ($folder in $densityFolders) {
    $fullPath = Join-Path $resPath $folder
    if (-not (Test-Path $fullPath)) {
        New-Item -ItemType Directory -Path $fullPath -Force | Out-Null
        Write-Host "Created: $fullPath"
    }
}

Write-Host "`nДля создания иконок используй:"
Write-Host "1. Flutter команду: flutter create --platforms=android ."
Write-Host "2. Или создай PNG файлы вручную (см. CREATE_ICONS.md)"
Write-Host "3. Или используй онлайн генератор: https://icon.kitchen/"


# 🎨 Создание иконок приложения

## Быстрое решение

Flutter автоматически создаст базовые иконки, но для лучшего результата нужно создать PNG файлы.

### Вариант 1: Использовать Flutter команду (рекомендуется)

```powershell
cd android
flutter create --platforms=android .
```

Эта команда создаст все необходимые ресурсы автоматически.

### Вариант 2: Создать иконки вручную

Создай PNG файлы размером:
- `mipmap-mdpi/ic_launcher.png` - 48x48px
- `mipmap-hdpi/ic_launcher.png` - 72x72px  
- `mipmap-xhdpi/ic_launcher.png` - 96x96px
- `mipmap-xxhdpi/ic_launcher.png` - 144x144px
- `mipmap-xxxhdpi/ic_launcher.png` - 192x192px

Или используй онлайн генератор:
- https://icon.kitchen/
- https://appicon.co/

### Вариант 3: Использовать твой логотип

Скопируй `website/logotip.png` и конвертируй в нужные размеры.

## Текущая структура

Сейчас используются adaptive icons (Android 8.0+), которые работают на современных устройствах.
Для старых Android версий нужны PNG файлы в папках mipmap-*.

---

**Примечание**: Для сборки APK сейчас достаточно adaptive icons, но для публикации в Google Play нужны все размеры.


# 📱 Инструкция по установке иконок приложения

## Куда вставлять иконки

Вы создали иконки через онлайн сервис. Теперь нужно поместить их в правильные папки:

### Структура папок:

```
android/android/app/src/main/res/
├── mipmap-mdpi/          ← Сюда: 48x48px (ic_launcher.png)
├── mipmap-hdpi/          ← Сюда: 72x72px (ic_launcher.png)
├── mipmap-xhdpi/         ← Сюда: 96x96px (ic_launcher.png)
├── mipmap-xxhdpi/        ← Сюда: 144x144px (ic_launcher.png)
└── mipmap-xxxhdpi/       ← Сюда: 192x192px (ic_launcher.png)
```

## 📋 Пошаговая инструкция:

1. **Откройте папку**: `android/android/app/src/main/res/`

2. **Для каждой папки mipmap-*:**
   - Откройте папку (например, `mipmap-mdpi`)
   - Найдите файл `ic_launcher.png`
   - **ЗАМЕНИТЕ** его на вашу иконку с правильным размером
   - **ВАЖНО**: Файл должен называться точно `ic_launcher.png`

3. **Размеры иконок:**
   - `mipmap-mdpi/ic_launcher.png` → **48x48 пикселей**
   - `mipmap-hdpi/ic_launcher.png` → **72x72 пикселей**
   - `mipmap-xhdpi/ic_launcher.png` → **96x96 пикселей**
   - `mipmap-xxhdpi/ic_launcher.png` → **144x144 пикселей**
   - `mipmap-xxxhdpi/ic_launcher.png` → **192x192 пикселей**

## ✅ Проверка:

После замены всех файлов:
1. Пересоберите приложение: `flutter clean && flutter build apk`
2. Или просто запустите: `flutter run`
3. Иконка должна появиться на рабочем столе после установки

## 💡 Совет:

Если у вас есть только одна большая иконка (например, 512x512), используйте онлайн-сервис для создания всех размеров:
- https://icon.kitchen/
- https://www.appicon.co/
- https://makeappicon.com/

Просто загрузите вашу большую иконку, и сервис создаст все нужные размеры автоматически!


---
tags: [noblepunk, dev, build, android]
---

# Сборка, запуск и экспорт (ПК и Android)

## 1. Требования и пути окружения
| Компонент | Версия / путь на рабочей машине |
| --- | --- |
| **Godot Engine** | `4.7.2.stable` (`D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe`) |
| **Android SDK** | `D:\android-sdk` (`build-tools 34.0.0 / 35.0.0`, `platforms android-34 / android-36`, `platform-tools`) |
| **OpenJDK** | Temurin `21.0.13` (`D:\android-sdk\jdk`) |
| **Шаблоны экспорта Godot** | `%APPDATA%\Godot\export_templates\4.7.2.stable\` (`android_debug.apk`, `android_release.apk`, `android_source.zip`, `version.txt`) |
| **Debug Keystore** | `%APPDATA%\Godot\keystores\debug.keystore` (алиас `androiddebugkey`, пароль `android`) |
| **Git** | `C:\Program Files\Git\cmd\git.exe` (ветка `main`, `origin = https://github.com/askord/NoblePunk.git`) |

## 2. Настройка Godot Editor (однократно на новом ПК)
В **Editor → Editor Settings → Export → Android**:
- `Java SDK Path`: `D:/android-sdk/jdk`
- `Android SDK Path`: `D:/android-sdk`
- `Debug Keystore`: `C:/Users/<user>/AppData/Roaming/Godot/keystores/debug.keystore`
- `Debug Keystore Pass`: `android`

Если `debug.keystore` отсутствует:
```powershell
New-Item -ItemType Directory -Force -Path "$env:APPDATA\Godot\keystores"
& "D:\android-sdk\jdk\bin\keytool.exe" -genkey -v `
  -keystore "$env:APPDATA\Godot\keystores\debug.keystore" `
  -storepass android -alias androiddebugkey -keypass android `
  -keyalg RSA -keysize 2048 -validity 10000 `
  -dname "CN=Android Debug,O=Android,C=US"
```

## 3. Импорт и проверка проекта (без окна)
```powershell
$GODOT = "D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"

# Обновить кэш глобальных классов (StoryData, UIIcon, PortraitView)
& $GODOT --headless --path "d:\NoblePunk" --import

# Быстрая проверка парсинга и запуска
& $GODOT --headless --path "d:\NoblePunk" --quit-after 4
```

## 4. Запуск на ПК
- Из Godot Editor: открыть `d:\NoblePunk\project.godot` и нажать **F5**.
- Из терминала:
```powershell
& "D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64.exe" --path "d:\NoblePunk"
```

## 5. Сборка Android APK (debug)
Перед выпуском обновления подними `version/code` и `version/name` в `d:\NoblePunk\export_presets.cfg`, чтобы Android позволил установить APK поверх предыдущей версии.

```powershell
$env:JAVA_HOME = "D:\android-sdk\jdk"
$env:ANDROID_HOME = "D:\android-sdk"
$env:ANDROID_SDK_ROOT = "D:\android-sdk"
$env:PATH = "$env:JAVA_HOME\bin;$env:ANDROID_HOME\platform-tools;$env:PATH"

$GODOT = "D:\Godot_v4.7.2-stable_win64.exe\Godot_v4.7.2-stable_win64_console.exe"
& $GODOT --headless --path "d:\NoblePunk" --export-debug "Android" "build/NoblePunk.apk"
```

Результат: **`d:\NoblePunk\build\NoblePunk.apk`** (`arm64-v8a` + `armeabi-v7a`, `minSdk 24`, `targetSdk 36`, `immersive_mode`, альбомная ориентация).

### Проверка подписи и метаданных APK
```powershell
$apk = "d:\NoblePunk\build\NoblePunk.apk"
& "D:\android-sdk\build-tools\34.0.0\apksigner.bat" verify --print-certs $apk
& "D:\android-sdk\build-tools\34.0.0\aapt.exe" dump badging $apk | Select-String "^(package:|sdkVersion:|targetSdkVersion:|native-code:)"
```

### Установка на телефон через ADB
```powershell
& "D:\android-sdk\platform-tools\adb.exe" install -r "d:\NoblePunk\build\NoblePunk.apk"
```

## 6. Важные параметры `project.godot`
- `display/window/size/viewport_width=1366`, `viewport_height=768`
- `display/window/stretch/mode="canvas_items"`, `aspect="expand"`
- `display/window/handheld/orientation=4` (sensor landscape)
- `input_devices/pointing/emulate_mouse_from_touch=true`
- `rendering/renderer/rendering_method="gl_compatibility"` (и `.mobile`)
- `rendering/textures/vram_compression/import_etc2_astc=true` *(обязательно для экспорта под Android!)*

## 7. Git и публикация изменений
```powershell
cd d:\NoblePunk
git status
git add .
git commit -m "Описание изменений"
git push
```
*Примечание:* `.gitignore` исключает `.godot/`, `build/`, `*.apk`, `*.aab`, `*.idsig` и `docs/.obsidian/workspace*.json`.
См. также: [[dev/architecture|Архитектура]], [[dev/api_reference|Справочник методов]].

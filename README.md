# Music CLI для iOS

Нативный SwiftUI-порт идей [music-cli](https://github.com/noobsera13-hash/music-cli): локальная Hi-Res библиотека, обложки, синхронные тексты, FFT-спектр, фоновое воспроизведение, экран блокировки, интернет-радио и загрузка аудио по ссылке.

Проект собирается **без Mac** — силами GitHub Actions. На выходе получается неподписанный `MusicCLI-unsigned.ipa`, который подписывается PlumeImpactor / Sideloadly твоим Apple ID.

> Присланный `music.exe` — это Windows x86-64 бинарник на Rust с терминальным интерфейсом. На iOS он не запускается: там другая архитектура (arm64), другая система и нет терминала. Поэтому здесь полноценное нативное приложение, а не обёртка над exe.

---

## Что умеет

- **Локальная библиотека**: папки из «Файлов», рекурсивное сканирование, FLAC / MP3 / M4A / AAC / WAV / AIFF / CAF.
- **Теги и обложки**: чтение метаданных через AVFoundation, кэш обложек, группировка по альбомам и папкам.
- **Плеер**: очередь, перемотка, shuffle, repeat, gapless-подход через AVAudioEngine, фоновое воспроизведение.
- **Экран блокировки**: обложка, название, исполнитель, управление, AirPlay.
- **Тексты**: встроенные (ID3/iTunes), sidecar `.lrc`, онлайн-поиск на lrclib.net с кэшем, подсветка текущей строки.
- **Визуализатор**: реальный FFT-спектр из аудиопотока (Accelerate / vDSP).
- **Радио**: 14 станций (Radio Paradise FLAC, SomaFM, Nightride, Radio Record, Европа Плюс, FIP), ICY-метаданные «сейчас играет».
- **Загрузка по ссылке**: через cobalt-сервер (YouTube, SoundCloud и т.п.), файл попадает в «Импорт» и библиотеку.
- **Оформление**: 5 акцентов, тёмная тема, мини-плеер.

## Чего нет

- OGG / Opus — системный декодер iOS их не читает. Конвертируй в FLAC или M4A.
- DRM-музыка (Apple Music, Spotify) — не поддерживается и не будет.
- YouTube зависит от доступности cobalt-сервера: публичные инстансы иногда падают или требуют ключ. Свой сервер можно указать в настройках.
- Плейлисты cobalt: скачивается первый трек.
- Синхронизации между устройствами нет.

---

## Сборка IPA через GitHub (без Mac)

### 1. Создай репозиторий

1. Открой [github.com/new](https://github.com/new).
2. Имя: например `music-cli-ios`.
3. Выбери **Public** (у публичных репозиториев бесплатные минуты macOS-раннера не расходуют лимит; у приватных macOS считается ×10).
4. **Не** добавляй README / .gitignore — они не нужны.

### 2. Загрузи проект

Вариант А — через сайт:

1. На странице пустого репозитория нажми **uploading an existing file**.
2. Перетащи **содержимое** папки `music-ios` (важно: папка `.github` должна оказаться в корне репозитория, а не внутри `music-ios`).
3. Commit.

Вариант Б — через git:

```bash
cd music-ios
git init
git add .
git commit -m "Music CLI iOS"
git branch -M main
git remote add origin https://github.com/ТВОЙ_НИК/music-cli-ios.git
git push -u origin main
```

### 3. Дождись сборки

1. Вкладка **Actions**.
2. Workflow **Build unsigned IPA** запустится сам после push (или нажми **Run workflow**).
3. Через ~5–8 минут открой успешный запуск.
4. Внизу, в блоке **Artifacts**, скачай `MusicCLI-unsigned-ipa.zip`.
5. Распакуй архив — внутри `MusicCLI-unsigned.ipa`.

### 4. Подпиши и установи

1. Подключи iPhone кабелем, нажми «Доверять этому компьютеру».
2. Открой **PlumeImpactor** (или Sideloadly).
3. Перетащи `MusicCLI-unsigned.ipa` в окно.
4. Введи Apple ID (бесплатный подойдёт; для аккаунта с 2FA может понадобиться пароль приложения).
5. Нажми **Install** и дождись окончания.
6. На iPhone: **Настройки → Основные → VPN и управление устройством → Доверять разработчику**.
7. iOS 16+: **Настройки → Конфиденциальность и безопасность → Режим разработчика** → включить → перезагрузить телефон.

Ограничения бесплатного Apple ID: приложение живёт **7 дней**, максимум 3 приложения, 10 App ID в неделю. По истечении — переподписать тем же способом. С платным аккаунтом разработчика — до года.

---

## Локальная сборка (если есть Mac)

```bash
brew install xcodegen
cd music-ios
xcodegen generate
open MusicCLI.xcodeproj
```

В Xcode выбери свою команду в **Signing & Capabilities**, подключи iPhone и нажми Run. Для IPA: **Product → Archive → Distribute App → Development**.

---

## Структура

```
music-ios/
├── project.yml                  # проект XcodeGen
├── .github/workflows/build-ipa.yml
└── MusicCLI/
    ├── App/MusicCLIApp.swift
    ├── Core/
    │   ├── AppPaths.swift
    │   ├── Models.swift
    │   ├── LibraryStore.swift
    │   ├── MetadataReader.swift
    │   ├── PlayerEngine.swift
    │   ├── SpectrumAnalyzer.swift
    │   ├── Lyrics.swift
    │   ├── RadioPlayer.swift
    │   ├── RadioStations.swift
    │   ├── ICYMetadataReader.swift
    │   ├── CobaltClient.swift
    │   ├── ArtworkCache.swift
    │   ├── AppSettings.swift
    │   └── Theme.swift
    ├── Views/
    │   ├── RootView.swift
    │   ├── LibraryView.swift
    │   ├── PlayerView.swift
    │   ├── LyricsView.swift
    │   ├── QueueView.swift
    │   ├── RadioView.swift
    │   ├── DownloadView.swift
    │   ├── SettingsView.swift
    │   ├── MiniPlayerView.swift
    │   └── Components.swift
    └── Resources/Assets.xcassets
```

---

## Частые проблемы

**Сборка упала на `xcodebuild`.** Открой лог Actions, найди первую ошибку компиляции Swift. Пришли её — поправлю.

**Приложение не ставится.** Проверь, что подписываешь именно `MusicCLI-unsigned.ipa` (не zip), и что bundle id не занят. PlumeImpactor обычно меняет его сам.

**Тишина в фоне.** Убедись, что в настройках iPhone для приложения разрешён звук, и что не включён беззвучный режим (для `.playback` это не критично).

**YouTube не скачивается.** Смени cobalt-сервер в настройках на рабочий инстанс. Публичные серверы нестабильны.

---

## Лицензия и правовой момент

Код — MIT, как и оригинальный music-cli. Приложение не для App Store. Скачивай и слушай только тот контент, на который у тебя есть права; автор не отвечает за использование.

# Biga 2.1

Biga is an offline music player for Android. It has a black and gold look, the Manrope typeface and a rose accent. This version is a full rebuild in Flutter, because the source for 1.2.0 was lost. The design follows 1.2.0.

## What's in it

- **Library.** Biga reads every song on the phone from MediaStore, so it works with MP3, FLAC, WAV, AAC/M4A, OGG and Opus. You can also import files with "Add music". It cleans messy file names, for example `Coldplay_-_Paradise_(Official_Video)` becomes "Paradise" by Coldplay.
- **Five tabs.** Home, Songs, Albums, Artists and Playlists, with an animated floating nav bar that gives a haptic tick when you switch tabs. The Songs tab also opens **Genres** and **Folders**, and songs sort by title, artist, album, date added or length.
- **Home.** A hero card for what's playing or a pick to play next, then Continue listening, Most played, Favorites and Recently added.
- **Now Playing:**
  - The artwork floats with parallax, and the background is tinted by the artwork.
  - The play and pause button morphs between states.
  - Controls for previous, next, 10-second back and forward, shuffle, repeat (off, all, one), queue, favorite and a sleep timer.
  - **Speed and volume:** 0.5x to 2x playback speed, and an in-app volume slider on top of the phone's volume.
  - Swipe down to close.
- **Lyrics.** Synced LRC lyrics follow the song and you can tap a line to seek; plain lyrics show as text. When lyrics open, the artwork shrinks into the header. You can import a `.lrc` file. You can also turn on the online LRCLIB lookup, which is off by default.
- **Mini player.** It floats above the nav bar, and the artwork flies into Now Playing when you open it (Hero animation).
- **Queue.** Drag to reorder, swipe to remove, Play next and Add to queue. The queue shown is always the real play order, including when shuffle is on.
- **Playlists and favorites.** Create, rename and delete playlists, drag to reorder songs, and swipe a song away to remove it.
- **Search** across songs, albums and artists. It ignores case and punctuation and ranks the best matches first.
- **Sleep timer.** Set it for 15, 30, 45 or 60 minutes, or for the end of the current song.
- **Equalizer.** Uses the Android system equalizer bands, with 13 presets (Flat, Bass, Rock, Pop, Hip-hop, Afrobeats, Jazz, Classical, Electronic, Acoustic, Vocal, Warm, Bright), a **bass boost** slider and a loudness boost.
- **Crossfade** from 2 to 12 seconds, and **Even out volume** (normalization) so loud and quiet songs play at a similar level.
- **Bookmarks** for podcasts, audiobooks and long mixes. Tracks over 20 minutes also remember where you stopped.
- **Your listening.** A stats screen with plays, time listened, and top songs, artists, albums and genres. Every song also has a details sheet with its plays, format, folder and more.
- **Light and dark mode**, or match the phone. AMOLED black applies in dark mode.
- **Android Auto.** Browse Recently played, Albums, Artists and Playlists from the car screen, and use voice search ("play Burna Boy on Biga").
- **Settings:**
  - Accent: Signature rose, artwork colors or Material You.
  - AMOLED black, motion level (Off, Subtle, Balanced, Expressive), text size and haptics.
  - Title cleanup, backup and restore, and rescan or restore hidden songs.
- **Media notification and lock screen controls** through audio_service, with artwork, title and artist, plus 10-second skip. Bluetooth and headset buttons work, music pauses when headphones are unplugged, and it pauses for calls and resumes afterwards.
- **Reliability.** Remembers the last song, queue and position. Skips files that can't be played. Starts from a cached library, then refreshes quietly.
- **Large libraries.** Tested with 10,000 songs. The library is grouped once per scan, and lists use fixed-height rows. Artwork is decoded once per album and kept in a small cache.

## Get the APK from GitHub (no setup)

Every push to `main` builds Biga on GitHub. The workflow is in `.github/workflows/build-apk.yml`. When the build finishes, open the repository's **Releases**, then **Biga (latest build)**, and download **Biga-arm64.apk** on your phone. If Android warns about unknown apps, allow your browser to install it.

Builds are signed with the Biga upload key, which is stored as the repository secrets `BIGA_KEYSTORE_BASE64` and `BIGA_KEYSTORE_PASSWORD`. Because every build uses the same key, a new APK installs over the old one and keeps your playlists and settings. Keep a backup of that keystore and its password somewhere safe.

## Build it on your PC (Windows)

This environment can't download the Android SDK, so the APK has to be built on your PC. The code passes `flutter analyze` and all 64 tests.

1. Install **Flutter** (stable, 3.50 or newer), following https://docs.flutter.dev/get-started/install/windows/mobile. Install **Android Studio** too. It provides the Android SDK, and Flutter needs JDK 21 or newer.
2. Open a terminal in this folder and run:
   ```
   flutter doctor --android-licenses
   flutter pub get
   flutter test
   ```
3. Plug in your phone with USB debugging on and run `flutter run`. Or build an installable APK:
   ```
   flutter build apk --release --split-per-abi
   ```
   The APKs are in `build\app\outputs\flutter-apk\`. Most phones need `app-arm64-v8a-release.apk`.

### Signing (for your own release key)

Without a key file, release builds are signed with the debug key. That is fine for installing on your own phone. For a permanent key:

```
keytool -genkey -v -keystore %USERPROFILE%\biga-release.jks -keyalg RSA -keysize 2048 -validity 10000 -alias biga
```

Then create `android\key.properties`:

```
storePassword=...
keyPassword=...
keyAlias=biga
storeFile=C:\\Users\\<you>\\biga-release.jks
```

**Back up the `.jks` file and passwords somewhere safe, and never commit them.** Losing the key is why Biga 2 needs a new app ID: Android only installs updates signed with the same key.

## Decisions I made

- **New app ID `app.biga.player`.** The 1.2.0 signing key is lost, so Biga 2 installs beside the old app instead of over it. Uninstall the old one when you're happy.
- **Packages.**
  - **Hive CE** (maintained Hive) for storage. Isar's original package is no longer maintained.
  - Artwork comes from Android's own thumbnail API into a small in-memory cache, rather than the `cached_network_image` package, since the art is on the device.
  - The accent color comes from a small built-in palette picker instead of `palette_generator`, which was discontinued.
- **Imported files** are copied into Biga's private storage so they keep playing even if the original moves. Removing an imported song deletes Biga's copy only.
- **"Remove from Biga"** hides a device song. Biga never deletes your files. Settings > Restore hidden songs brings them back.
- **Lyrics privacy.** Online lookup is off by default. When it is on, Biga sends only the title, artist, album and duration to lrclib.net. Lyrics are cached on the phone.
- **No demo songs** ship with the app.
- **Backups** hold playlists, favorites, play counts, lyrics and settings, but never audio. On a new phone, songs are matched by title and artist.
- **Dark is the default theme.** Light mode and Match system are in Settings. Material You changes the accent only.
- **Crossfade fades out and fades in.** Each song fades out and the next fades in, rather than the two overlapping. True overlap needs two players running at once, which would break gapless playback and the queue. On most music the difference is hard to hear.
- **Volume normalization measures each song once.** Biga decodes three short samples of the song on the phone, about a second of work, and saves the result. Loud songs are turned down by up to 10 dB and quiet ones up by up to 6 dB. It is close to ReplayGain without needing tags.
- **Android Auto with a sideloaded APK.** Android Auto only lists apps from the Play Store. To test it with an APK you built, open the Android Auto settings on the phone, tap the version number 10 times to enable developer mode, then turn on "Unknown sources" in the developer settings. Apple CarPlay is iPhone-only, so it doesn't apply to Biga.
- **Genres** come from the files' tags. Files without one go under "Unknown genre".
- **Formats** depend on the phone's decoders. Almost every Android phone plays MP3, FLAC, WAV, AAC, OGG and Opus.

## Project structure

```
lib/
  main.dart                  startup: storage, audio service, session restore
  app.dart                   theme, Material You, motion level
  core/                      theme tokens, motion, formatting, haptics
  domain/                    models, library index (albums, artists, genres, folders),
                             search, listening stats, LRC parser, title cleaner
  data/                      storage (Hive CE), MediaStore bridge, library scan/import,
                             settings, collections, lyrics, backup, artwork cache
  audio/                     audio handler (queue, shuffle, repeat, notification,
                             speed, crossfade, normalization, Android Auto), EQ
  state/providers.dart       Riverpod providers
  ui/
    shell.dart               tabs, floating mini player, nav bar
    routes.dart, sheets.dart routes, bottom sheets, dialogs
    screens/                 home, songs, albums, artists, playlists, genres and
                             folders, details, now playing, lyrics, queue, speed
                             and volume, sleep timer, equalizer, bookmarks, song
                             details, listening stats, search, settings
    widgets/                 artwork, song tile, nav bar, mini player, buttons
android/app/src/main/
  kotlin/app/biga/player/MainActivity.kt   MediaStore query, genres, artwork, tags,
                                           loudness measurement
  AndroidManifest.xml        permissions, playback service, Android Auto
  res/                       launcher icon (adaptive + themed), splash, notification icon
assets/                      Manrope font (OFL), welcome image
test/                        64 tests: LRC, lyrics, titles, genres, folders, search,
                             library index (10k songs), stats, collections, bookmarks,
                             backup, settings, EQ presets, bass boost, crossfade,
                             normalization, accent, light and dark themes, and
                             responsive checks (below)
```

## Screen sizes and large fonts

`test/responsive_test.dart` opens every screen and sheet on six sizes (320x568,
360x640, 430x932, landscape 780x360, tablet 800x1280 and 1280x800) at 100%, 130%
and 200% system font size, plus light mode with large in-app text. It fails on any
overflow or layout error, and checks Android's 48dp touch-target rule.

How the layouts adapt:
- Body text follows the phone's font size fully. Big headings grow less, so 200%
  stays readable without breaking layouts.
- Song, artist and album rows, cards and the mini player get taller with the text.
- Long names end with an ellipsis; sheets, empty states and the player scroll
  when space runs out.
- In landscape and on tablets the player puts the artwork on the left and the
  controls on the right. On narrow phones the play button is a little smaller.
- Every icon button is at least 48dp.

## Lock screen and notification player

Biga uses Android's MediaSession and MediaStyle notification, so the same
controls show in the notification shade, on the lock screen, in the Quick
Settings media player, and on Bluetooth, car and watch controls.
- Only previous, play/pause and next are shown. Seeking and ±10s still work from
  headsets, cars and watches.
- Every song has a cover: its own art, or Biga's gold wave cover when it has none.
  Covers are cached and downscaled to 512px.
- Tapping the player opens Biga's full player.
- On Android 12 and newer the system draws this player: it picks the colors from
  the cover, sets the fonts and sizes, animates play/pause and the progress bar,
  and reserves long-press for its own menu. Apps can't change those parts.

## Permissions

| Permission | Why |
|---|---|
| Music and audio (READ_MEDIA_AUDIO, or storage on Android 12 and older) | Read your songs |
| Notifications | Playback controls in the notification |
| Foreground service, wake lock | Keep playing with the screen off |
| Internet | Optional lyrics lookup only |

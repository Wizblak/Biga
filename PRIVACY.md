# Biga privacy policy

_Last updated: 2 December 2026_

Biga is an offline music player for Android (package `app.biga.player`), made by the Biga developer ([Wizblak on GitHub](https://github.com/Wizblak)). This policy explains what Biga does with your information. In short: **Biga has no account, no ads, no analytics and no tracking. Your music and your listening history stay on your phone.**

## What stays on your phone

Biga reads and stores these things only on your device:

- **Your music library.** With your permission, Biga reads the audio files on your phone (titles, artists, albums, durations, album art) through Android's media library, so it can list and play them. Files you add with "Add music" are copied into Biga's private app storage.
- **What you create in Biga.** Favorites, playlists, bookmarks, lyrics you import, play counts, recently played songs, the queue and position you stopped at, and your settings.

None of this is sent to the developer or to anyone else. Biga has no server of its own. Android's cloud backup is turned off for Biga, so this data isn't uploaded to your Google account either. When you uninstall Biga, Android deletes it.

**Backups** you make in Settings are saved as a file in a place you choose. Biga doesn't upload them anywhere. Your audio files are never included.

## The one optional online feature: lyrics lookup

Biga can look up lyrics online from [LRCLIB](https://lrclib.net), a free public lyrics database. **This is off by default.** It only works if you turn on "Automatic lyrics" in Settings.

When it's on and you open the lyrics for a song, Biga sends that song's **title, artist, album and length** to LRCLIB over an encrypted (HTTPS) connection. Like any website, LRCLIB also receives your phone's IP address. Biga sends nothing else: no account, no device ID, no location, no library list. Lyrics that are found are saved on your phone so they work offline next time. LRCLIB's handling of requests is covered by LRCLIB's own terms.

Turning the setting off stops all lookups. Biga makes no other network connections.

## Permissions Biga asks for

- **Music and audio** (`READ_MEDIA_AUDIO`, or storage on Android 12 and older): to find and play the songs on your phone. You can decline and still add individual files.
- **Notifications** (`POST_NOTIFICATIONS`, Android 13+): to show playback controls in the notification shade. Optional.
- **Media playback service** (`FOREGROUND_SERVICE`, `FOREGROUND_SERVICE_MEDIA_PLAYBACK`, `WAKE_LOCK`): so music keeps playing with the screen off or while you use other apps, with controls on the lock screen, headphones, car and watch.
- **Internet** (`INTERNET`): only for the optional lyrics lookup above.

## Children

Biga isn't directed at children and doesn't knowingly collect any personal information from anyone.

## Your choices

- Revoke Biga's permissions at any time in Android Settings > Apps > Biga > Permissions.
- Turn off "Automatic lyrics" in Biga's Settings.
- Delete everything Biga stored by clearing its storage or uninstalling it.

## Changes

If this policy changes, the new version will be posted at this address with a new date above.

## Contact

Questions about privacy in Biga: open an issue at <https://github.com/Wizblak/biga/issues>.

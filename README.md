# Afterglow

```text
             people           listen
                *                *
              /   \            /   \
     For *---/     \          /     \---* to          * lyrics
                    \        /           \           /
                     *------/             \----*----/
                    who                       the
```

**A desktop lyric visualizer and live wallpaper for macOS and Windows, with a Linux preview.**

Play a song in Spotify or Apple Music and watch its synchronized lyrics form a constellation. During instrumental breaks, flowing waves take on the colors of the album artwork.

[**Download for macOS**][mac-release] · [**Download for Windows**][windows-release] · [Linux preview][linux-release] · [**Try the browser demo**][demo] · [All releases][releases] · [Changelog](CHANGELOG.md)

## Features

| | |
| --- | --- |
| **Word-by-word lyrics** | Afterglow looks for lyrics that match the recording and uses supplied word timestamps when available. It can estimate word progression from line timings. |
| **Lyric constellations** | Words form a graph in song order, and repeated choruses can return to their original arrangement. The current macOS source build offers Classic, Random, and Constellation. |
| **Window, Focus Mode, or live wallpaper** | Keep lyrics in a window, switch to a dedicated listening view, or put them on your desktop. |
| **Album colors and Beat Sync** | Pull colors from the cover art, choose your own, or let instrumental waves react to the music with optional Beat Sync. |
| **Scenes, collections, and lyric cards** | Save a look for a specific recording, organize songs into collections, or export a favorite lyric as an image. |

## Install and connect

### macOS

The Mac release supports **macOS 14 or later** on Apple Silicon and Intel. To use all three lyric layouts, build the current Mac app from source.

1. Download `Afterglow.zip` from the [macOS release][mac-release], unzip it, and move `Afterglow.app` into **Applications**. The release notes describe the manual trust step for the locally signed build.
2. Start a song in the Spotify or Apple Music desktop app.
3. Open Afterglow, choose **Connect Spotify** or **Connect Apple Music**, and grant **Automation** access when macOS prompts you.

### Windows

Afterglow supports **Windows 11 x64**. The installer includes the lyric engine and its runtime and can download **Microsoft Edge WebView2** if needed.

1. Run `Afterglow_0.2.4_x64-setup.exe` from the [Windows release][windows-release].
2. Start a song in Spotify, Apple Music for Windows, or another player that publishes a Windows media session.
3. Open **Controls → Player** in Afterglow and select the session. Seeking and playback controls depend on what the player exposes to Windows.

Use **Focus Mode** for a full-screen listening view or **Desktop Mode** for a click-through wallpaper behind Explorer's desktop icons. The system tray can reopen Controls and offers **Check for Updates…**. Use **Save screenshot** to export the current display.

### Linux preview

The [Linux release][linux-release] provides a Debian package and AppImage for **Ubuntu 24.04 x86_64** or a compatible system. Select Spotify or another MPRIS-compatible player in **Controls → Player**.

## Keyboard shortcuts

| Action | macOS | Windows |
| --- | --- | --- |
| Open Controls | <kbd>⌘ K</kbd> | <kbd>Ctrl</kbd> + <kbd>K</kbd> |
| Toggle Focus Mode | <kbd>⇧ ⌘ F</kbd> | <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>F</kbd> |
| Toggle Desktop Mode | <kbd>⇧ ⌘ D</kbd> | <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>D</kbd> |
| Open Appearance | <kbd>⇧ ⌘ A</kbd> | <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>A</kbd> |
| Beat Sync | <kbd>⇧ ⌘ B</kbd> toggles Beat Sync | <kbd>Ctrl</kbd> + <kbd>Shift</kbd> + <kbd>B</kbd> opens Beat Sync settings |

Manage global shortcuts in **Controls → Keyboard Shortcuts** on macOS or **Controls → Help** on Windows.

<details>
<summary>Save a scene, curate songs, or export a lyric on macOS</summary>

- In **Appearance & Wallpaper**, choose a backdrop, glow, and markers, then select **Save Scene for This Song**. Afterglow restores the scene when that recording plays again.
- In **Controls → Collections & Saved Songs**, save the current recording to Liked, Favorites, or a custom collection. You can set a lyric color for a collection or choose a separate color for an individual song.
- In **Lyric Cards**, select up to six lines and 280 characters, then choose **Export PNG** or **Copy Image**. Cards export at 1080 × 1350 and retain the song and colors from the saved excerpt.
- Use **Capture & Share Lyric Map** to export the graph currently on screen. To automatically offer a lyric map after a macOS screenshot, enable **Offer Lyric Map After Screenshots** under **Keyboard Shortcuts** and grant **Input Monitoring**. The exported preview contains the lyric graph and track details.

</details>

## Lyrics and privacy

LRCLIB is the primary lyrics source. Manage the optional Karalyr, NetEase, and lyrics.ovh providers or import your own lyrics in **Lyric library**. Coverage varies by recording. Afterglow labels compatible fallback recordings and withholds synchronized lyrics when the match is uncertain. lyrics.ovh supplies untimed text.

Track metadata is sent to enabled lyric services. Preferences, saved scenes, and collections stay on your device. Beat Sync analyzes audio locally, without microphone capture, recordings, or audio uploads. On macOS, Beat Sync requires **Screen & System Audio Recording** permission. On Windows, it uses process loopback to capture audio from the selected player's process tree. Choose the audio process in Beat Sync settings if it can't be selected automatically.

## Build from source

### macOS

The Swift package requires **macOS 14+** and a **Swift 6 toolchain** from Xcode or Apple's Command Line Tools. From the repository root, build and install the Mac app:

```sh
zsh build.sh install
open /Applications/Afterglow.app
```

If Afterglow is already installed, quit it and move the existing app aside before running the installer. To create `build/Afterglow.zip` without installing, run `zsh build.sh`.

<details>
<summary>Local signing and permissions</summary>

The first build creates a local keychain and trusts its certificate for code signing. macOS may prompt you to authenticate. Keep `~/Library/Application Support/Afterglow/Signing` private and preserve it across rebuilds so macOS can recognize the app. Set `AFTERGLOW_SIGNING_IDENTITY` to use your own signing certificate.

If you are upgrading from an older ad hoc build, remove the old Afterglow entry from **Screen & System Audio Recording**, add `/Applications/Afterglow.app`, enable access, and reopen Afterglow.

</details>

Run the shared lyric, playback, and rendering checks with:

```sh
swift run CoreChecks
```

For playback changes, also check the native Mac app with word-timed and line-timed recordings. Verify word highlights and wave transitions in all three layouts, including after a seek or track change. For Beat Sync changes, check audio-reactive waves with a connected player.

### Windows

The Windows app shares the Tauri interface with Linux and bundles a Windows build of the Swift lyric engine used on macOS. The Windows-specific Rust adapters handle media sessions, process audio capture, and Explorer wallpaper windows.

Build on Windows from the release source. See the [Windows build guide][windows-build] for toolchain setup and packaging commands, and the [validation notes][windows-validation] for native tests and hardware coverage.

## Why I made it

I'm Medhansh, and I listen to a lot of music. The beat gets me into a song. The words give me a reason to stay. I started Afterglow because I wanted those words to have more presence than they did on Spotify's lyrics screen. It began as a lyrics app and ended up on my desktop as a live wallpaper.

A lot of the project started out loud. I used Wispr Flow to talk through ideas with Codex, especially when I had a picture in my head of how a lyric should feel on screen.

## License

Copyright © 2026 Medhansh Adhlakha. Afterglow is proprietary and all rights are reserved. Third-party dependencies retain their respective licenses. [License](LICENSE) · [Third-party notices](THIRD_PARTY_NOTICES.md)

[mac-release]: https://github.com/medhansh-19/Afterglow/releases/tag/macos-v3.0.8
[windows-release]: https://github.com/medhansh-19/Afterglow/releases/tag/windows-v0.2.4
[windows-build]: https://github.com/medhansh-19/Afterglow/blob/windows-v0.2.4/windows/README.md#build-on-windows
[windows-validation]: https://github.com/medhansh-19/Afterglow/blob/windows-v0.2.4/windows/VALIDATION.md
[linux-release]: https://github.com/medhansh-19/Afterglow/releases/tag/linux-v0.2.0
[releases]: https://github.com/medhansh-19/Afterglow/releases
[demo]: https://afterglow-med.vercel.app/

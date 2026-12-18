# Sermo user guide

[Install Sermo](../README.md#install) · [Languages](#languages) · [Shortcuts](#shortcuts) · [Privacy](#privacy-and-storage) · [Testing](#building-and-testing)

## Languages

Sermo starts in **English**. Open the **S** in the menu bar, choose **Settings → General → App language**, and select **English** or **Español**. Settings, the menu, and the recording overlay update immediately. To switch back from Spanish, use **Ajustes → General → Idioma de Sermo**.

Sermo keeps three language choices separate.

| Setting | What it controls | Fresh install |
| --- | --- | --- |
| General → App language | The interface | English |
| General → Dictation language | The final transcript, saved separately for each engine | English |
| Voice & Language → Draft language | The live preview from Apple’s speech recognizer | English (US) |

For example, to dictate in Spanish with English menus, choose **Spanish** for dictation and a Spanish variant for the draft. For multilingual dictation, try **Auto-detect**. Parakeet v2 always uses English.

To set up live text, turn on **Show overlay** and **Live text** in **Appearance**, then open **Voice & Language**. Select a draft language. If it’s listed under **Available to download**, click **Download** to install Apple’s speech model. You can dictate without the draft. Recording never starts a model download.

When upgrading from a Spanish-only version, Sermo preserves your previous dictation and draft settings, including automatic detection and the Spanish (Spain) draft if you used the old defaults.

## Transcription

Choose an engine in **Settings → General**. Its options appear below the selector. You can also switch engines from the menu bar between recordings.

- **ChatGPT** is the initial selection. Sign in with ChatGPT in Codex. Sermo shows whether it found a session file. The service checks that session when you submit a recording.
- **On This Mac** runs Parakeet v3, Ultra, Redux, or v2. Pick an installed model or click **Download** and then **Use**. Speech models use FluidAudio’s shared storage. Removing one may affect other apps that use it.
- **On-device text cleanup** is optional. Expand **Available cleanup models** to download a model, then choose it under **Cleanup model**. Models use the Hugging Face cache. If cleanup fails or the result changes too much, Sermo keeps the original transcript.

The live draft is provisional. The selected engine processes the full recording when you finish. Both engines use your **Dictionary** and **Text & Pasting** preferences on the Mac before delivering the result.

## Shortcuts

In **General**, grant Microphone access to record. Accessibility access enables automatic pasting, Right Option, and Fn. Without Accessibility, use a key combination and paste with ⌘V. Choose different shortcuts in other dictation apps to avoid triggering both.

A new installation uses **⌥⇧Space** with **Tap or hold**. Hold the shortcut while speaking and release it to finish. For hands-free recording, tap once to start and again to finish.

For one-key dictation, set **Dictation shortcut → Right Option (⌥)** and **Activation → Hold or double-tap**.

| Gesture | Result |
| --- | --- |
| Hold Right Option | Start dictating after 180 ms. Release to finish. |
| Tap Right Option twice within 400 ms | Start hands-free recording. Tap once more to finish. |
| Tap once while idle | Wait for a second tap without recording. |
| Use Right Option in a key combination | Keep hands-free dictation running. Left Option is always available. |
| Press Esc while recording | Discard the audio. |
| Press ⌥⌘V | Paste the most recent transcript at the current cursor position. |

Change or clear **Paste Last Dictation** in **Text & Pasting**. The last transcript remains available after you copy other content. You can also copy or forget it from the menu bar.

To use Fn, enable **Also use Fn / 🌐** and set the globe key to **Do Nothing** in System Settings → Keyboard.

## Recording and appearance

The overlay opens on the display where the pointer is when recording starts. Click **Ⅱ** to pause, **▶** to resume, **×** to cancel, or **✓** to finish. While paused, the microphone stays open and Sermo discards incoming audio. Dictation ends automatically at ten minutes of recorded audio. Sermo discards recordings shorter than 0.3 seconds.

**Settings → Appearance** shows a live preview with sample text and simulated audio levels. Changes save automatically.

- **Position** lets you click the notch or one of six floating positions. On displays without a physical notch, the notch setting uses the top center. Floating positions account for the menu bar and Dock.
- **Layout** offers Full, Compact, and Waveform only. Use **Elements** to combine the waveform, red dot, timer, controls, and live text. Turning off live text stops draft recognition.
- **Show overlay** hides or reveals the panel while preserving its layout. Shortcuts, sounds, and the menu bar remain available. The menu shows any transcription errors.
- **Dock icon** offers eleven finishes. Ink is the default and the Finder icon. The menu bar uses the monochrome S.

A spinner appears while Sermo processes a recording. Press Esc to cancel, or hover over the spinner and click **×** if controls are enabled. To see the finished transcript for 1.5 seconds, enable **Show text after pasting or copying** in **Text & Pasting**. Pasting remains immediate.

## Privacy and storage

**Local processing.** Apple’s `SpeechTranscriber` creates the optional draft on your Mac. With **On This Mac** selected, transcription and optional cleanup run locally. Downloading models requires a connection. Local recordings can only be retried locally.

**ChatGPT.** When you finish, Sermo passes a mono 16 kHz WAV to [codex-asr](https://github.com/Wangnov/codex-asr) through standard input. The helper uses the Codex session in `$CODEX_HOME/auth.json` or `~/.codex/auth.json` and sends audio to `https://chatgpt.com/backend-api/transcribe`. This is an unofficial integration that may change or stop working. Sermo does not ask for an API key, modify your session, or start a server.

**Cancellation and retries.** Pressing Esc while recording discards the audio before submission. During transcription, Sermo attempts to cancel the request and prevents pasting. It can’t recall audio already sent. Sermo records in memory. If transcription fails, the menu can offer a retry for up to five minutes or until the next recording. You can discard that audio manually. After a ChatGPT failure, you can retry locally or sign in again in Codex and retry with ChatGPT.

**Clipboard.** If the active app changes or Sermo detects a different text field, Sermo copies the transcript for manual pasting. The **Restore clipboard after pasting** option preserves your previous clipboard across repeated pastes. Copying something new takes priority over restoration.

**History.** History is off by default. Sermo keeps the latest transcript in memory until you replace it, forget it, or quit. When enabled, history stores up to 200 plain-text transcripts at `~/Library/Application Support/Sermo Codex/history.json` for 24 hours, 7 days, or 30 days. Shortening the retention period removes older entries. Turning history off deletes saved history.

## Building and testing

For a ready-to-use copy, [download the disk image](https://github.com/ArturAlcoverro/sermo/releases/latest/download/Sermo-macOS-arm64.dmg) and follow the [installation guide](../README.md#install). The commands below are for development. See [Build from source](../README.md#build-from-source) and run them from the repository root.

| Command | What it does |
| --- | --- |
| `make build` | Builds and verifies the signature of `build/DerivedData/Build/Products/Release/Sermo.app`. |
| `make install` | Installs Sermo in `~/Applications`. Quit the running app before updating. |
| `make dmg` | Creates an ad hoc signed disk image and SHA-256 checksum in `build/Distribution/`. Requires Python 3.11 or later on the packaging Mac. |
| `make test` | Checks language defaults and upgrades, audio, shortcuts, formatting, history, cancellation, and simulated service responses without using your session. |
| `make test-menu` | Tests shortcut badges, Settings, and Quit in an isolated menu in both languages. |
| `make test-clipboard` | Checks repeated pasting and rich clipboard restoration on a temporary pasteboard. Requires the macOS pasteboard service. |
| `make test-overlay` | Checks preferences, anchors, and control hit areas across overlay states. |
| `make test-appearance` | Tests the position picker and renders light and dark previews in `build/Codex/Appearance` without using the microphone. |
| `make test-live` | Feeds synthetic 48 kHz audio to the English (US) and Spanish (Spain) draft models installed on your Mac. Requires at least one of the two. |
| `make test-local` | Transcribes synthetic English and Spanish recordings with an installed Parakeet v3 model. |
| `make test-local-correct` | Tests a local Spanish recording with Parakeet v3 and Qwen3.5 0.8B. |
| `make test-audio` | Uses the selected engine. With ChatGPT selected, this sends a synthetic recording to ChatGPT. |
| `make icon` | Regenerates the Ink app icon and SVGs from the seven bars defined in [Icon.swift](Scripts/Icon.swift) and [Finishes.swift](Scripts/Finishes.swift). |
| `make icons` | Renders all eleven finishes, comparison sheets, and a ZIP of 1024 × 1024 PNGs in `build/Codex/Sermo-Iconos.zip`. |

The diagnostic modes `--preview`, `--local`, `--local-correct`, and `--transcribe` take a 16 kHz mono WAV file. Only `--transcribe` can send that recording to ChatGPT, depending on your selected engine. These modes leave history and the clipboard untouched.

## Packaging a release

Run `make dmg` on the build Mac. The target uses a separate build directory, installs pinned packaging tools in an isolated Python environment, and bundles the app, the helper, and third-party notices. The installed app and its signing identity stay untouched.

The output files are `Sermo-macOS-arm64.dmg` and `Sermo-macOS-arm64.dmg.sha256`. Keep both names stable so the README links point to the latest release. Verify the checksum with `cd build/Distribution && shasum -a 256 -c Sermo-macOS-arm64.dmg.sha256`. Mount the image, copy Sermo to a temporary folder, and test that copy before publishing.

The disk image contains an ad hoc signed app. For distribution with Apple notarization, use a Developer ID Application certificate and follow [Apple’s notarization guide](https://developer.apple.com/documentation/security/notarizing-macos-software-before-distribution).

[Color SVG](Resources/Sermo.svg) · [Monochrome menu bar SVG](Resources/Assets.xcassets/SermoMenu.imageset/Sermo.svg)

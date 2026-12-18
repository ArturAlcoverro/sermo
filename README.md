<p align="center">
  <img src="Codex/Resources/Finishes/Sermo-ink.png" width="100" alt="">
</p>

<h1 align="center">Sermo</h1>

<p align="center">
  <strong>Hold a shortcut, speak, and release to type.</strong><br>
  Native macOS dictation with on-device Parakeet or ChatGPT through Codex.
</p>

<p align="center">
  <strong><a href="https://github.com/ArturAlcoverro/sermo/releases/latest/download/Sermo-macOS-arm64.dmg">Download Sermo for Mac (.dmg)</a></strong><br>
  Apple silicon · macOS 26 or later · <a href="https://github.com/ArturAlcoverro/sermo/releases/latest">Release notes</a>
</p>

<p align="center">
  <a href="#install">Install</a> ·
  <a href="#first-dictation">First dictation</a> ·
  <a href="#languages">Languages</a> ·
  <a href="#engines">Engines</a> ·
  <a href="#privacy">Privacy</a> ·
  <a href="Codex/README.md">Full guide</a>
</p>

<p align="center">
  <picture>
    <source media="(prefers-reduced-motion: reduce)" srcset="docs/assets/preview.png">
    <img src="docs/assets/dictation.png" width="840" alt="The words “See you at the office tomorrow at ten” appear in the notch as you speak, then land in a new message.">
  </picture>
</p>

Sermo lives in the Mac menu bar. Dictate a quick reply in the app you’re using, or double-tap a key to talk hands-free. Follow the draft in the notch, pause to think, and let your personal dictionary take care of names and technical terms.

Switched windows while speaking? Place the cursor where you want the text and press <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd> to paste your last dictation, even if you’ve copied something else since.

## Install

You’ll need an **Apple silicon Mac running macOS 26 or later**. The download includes the app and its transcription helper. No Xcode, Homebrew, or Terminal required.

1. [Download the disk image](https://github.com/ArturAlcoverro/sermo/releases/latest/download/Sermo-macOS-arm64.dmg) and open it.
2. Drag **Sermo** into **Applications**, then eject the disk image.
3. Open **Sermo** from Applications. Look for the **S** in your menu bar.

> [!IMPORTANT]
> This build has an ad hoc signature and hasn’t been notarized by Apple. If macOS says it can’t verify Sermo, check that you downloaded it from [this repository’s releases](https://github.com/ArturAlcoverro/sermo/releases/latest). If you trust the download, follow [Apple’s first-open instructions](https://support.apple.com/en-us/102445) under **System Settings → Privacy & Security → Open Anyway**. If macOS reports damage or malware, stop.

To update, quit Sermo and drag the new version into the same Applications folder. If you previously built from source, replace your copy in `~/Applications` to avoid installing Sermo twice. macOS may ask you to grant permissions again.

## First dictation

1. Open **S → Settings → General**. Allow **Microphone** access to record. Grant **Accessibility** access for automatic pasting and the Right Option key.
2. Choose an [engine](#engines). To work offline, select **On This Mac** and download **Parakeet TDT 0.6B v3**. To use ChatGPT, sign in with ChatGPT in Codex first.
3. Click in a note or message. Hold <kbd>⌥</kbd> <kbd>⇧</kbd> <kbd>Space</kbd>, say a sentence, and release. Sermo pastes the final transcript at the cursor.

For one-key dictation, set **Dictation shortcut** to **Right Option (⌥)** and **Activation** to **Hold or double-tap** in General. Left Option stays free.

| Action | With Right Option configured |
| --- | --- |
| Dictate a phrase | Hold <kbd>Right ⌥</kbd> and release to finish. |
| Dictate hands-free | Double-tap <kbd>Right ⌥</kbd> to start. Tap once more to finish. |
| Pause or finish with the mouse | Click **Ⅱ** to pause or resume and **✓** to finish. |
| Discard a recording | Press <kbd>Esc</kbd> or click **×** while recording. |
| Paste your last dictation | Press <kbd>⌥</kbd> <kbd>⌘</kbd> <kbd>V</kbd>. Change this shortcut in **Text & Pasting**. |

## Languages

English is the default on a fresh install. You can change each setting independently.

| What you want to change | Where to change it |
| --- | --- |
| Menus, settings, and the overlay | **General → App language**. Choose **English** or **Español**. Changes take effect immediately. |
| The language you speak | **General → Dictation language**. Each engine remembers its own choice. Multilingual models also offer **Auto-detect**. |
| The draft you see while speaking | **Voice & Language → Draft language**. Choose an Apple speech language and click **Download** if needed. The initial setting is English (US). |

Upgrading preserves your previous dictation and draft languages. For example, you can keep Sermo in English while dictating in Spanish.

## Engines

Switch from the menu bar or **General** between recordings. Each recording uses the engine selected when you start.

| | On This Mac | ChatGPT |
| --- | --- | --- |
| Setup | Download a speech model once. No account required. | Sign in with ChatGPT in Codex. An internet connection is required. |
| Audio | Processed on your Mac | Sent to ChatGPT when you finish |
| Language | Parakeet v3, Ultra, and Redux are multilingual. V2 is English-only. | Auto-detection or a language of your choice |
| Text cleanup | Optional local MLX model | ChatGPT’s transcript |
| If transcription fails | Retry locally | Retry with ChatGPT or switch to a local model |

> [!IMPORTANT]
> The ChatGPT integration is **unofficial**. Sermo uses [codex-asr](https://github.com/Wangnov/codex-asr) with your local Codex session. The service may change or become unavailable. ChatGPT is selected on first launch.

**Why do some words change when I finish?** Apple’s speech recognizer produces the live draft on your Mac. When you finish, your chosen engine transcribes the full recording. Sermo pastes that second result. You can turn off **Live text** in **Appearance**.

**Does a name keep coming out wrong?** Open **Dictionary** and add `GitHub` as the preferred spelling with `git hub, get hub` as variants. Sermo applies replacements on your Mac with either engine.

## Appearance

<p align="center">
  <img src="docs/assets/notch.png" width="48%" alt="Full layout at the notch with a live draft, timer, waveform, and recording controls">
  <img src="docs/assets/waveform.png" width="48%" alt="Waveform-only layout at the bottom center of the screen">
</p>

Click the notch or any of six floating positions in the miniature display. Choose which elements to show and see the result as you edit, with the microphone off. You can hide the overlay entirely and keep using shortcuts.

**Ink** is the default icon. Pick from eleven Dock icons in **Appearance**. Finder keeps Ink and the menu bar uses a monochrome S.

## Privacy

- **Audio** stays in memory while you record. If transcription fails, Sermo can retain the audio for up to five minutes for a retry. Discard it from the menu at any time. A local recording can only be retried locally.
- **Cancellation** with <kbd>Esc</kbd> while recording discards the audio before upload. Once a request has started, Sermo tries to cancel it and prevents pasting. It can’t recall audio already sent.
- **Clipboard** behavior is configurable. If Sermo detects that you switched apps or text fields, it copies the transcript for manual pasting. You can also choose **Copy only** or restore the previous clipboard after automatic pasting.
- **History** is off by default. The last transcript stays in memory until you replace it, forget it, or quit. Optional history stores up to 200 plain-text transcripts locally for 24 hours, 7 days, or 30 days.

See [Privacy and storage](Codex/README.md#privacy-and-storage) for file locations and details about the Codex session.

## Build from source

To build Sermo yourself, use an Apple silicon Mac with macOS 26 or later, Xcode 26, its Metal toolchain, and [XcodeGen](https://github.com/yonaskolb/XcodeGen).

Open Xcode once to finish setup. If you’re missing XcodeGen or the Metal toolchain, install them with the following commands. The first uses Homebrew.

```sh
brew install xcodegen
xcodebuild -downloadComponent MetalToolchain
```

Clone the project, build Sermo, and launch it.

```sh
git clone https://github.com/ArturAlcoverro/sermo.git
cd sermo
make run
```

The first build downloads dependencies, verifies the SHA-256 checksum of [codex-asr](https://github.com/Wangnov/codex-asr), and compiles MLX. Sermo opens from `~/Applications/Sermo.app`. Look for the **S** in your menu bar.

<details>
<summary>Updates, Xcode, and code signing</summary>

To update, quit Sermo and run `git pull --ff-only` followed by `make run` from the project directory. The installer saves the previous version in `build/Previous/`.

Run `make open-xcode` to open the project generated from [project.yml](project.yml), or `make build` to compile without installing.

The default ad hoc signature works without a development team. macOS may ask you to grant permissions again after a rebuild. If you have an Apple Development certificate, create a Git-ignored `Config/Signing.local.xcconfig` with your team ID.

```xcconfig
SERMO_SIGN_IDENTITY = Apple Development
SERMO_TEAM = YOUR_TEAM_ID
```

</details>

## Development

Sermo uses SwiftUI and AppKit. [Codex/App](Codex/App) coordinates dictation, [Codex/Core](Codex/Core) handles audio and preferences, and [Codex/UI](Codex/UI) contains settings. [Sermo](Sermo) holds the shared native components, including local engines, shortcuts, and the overlay. [project.yml](project.yml) lists the sources in the app target.

```sh
make test
make test-menu test-clipboard test-overlay test-appearance
```

These checks use sample data. With Parakeet v3 installed, run `make test-local` to transcribe synthetic English and Spanish speech on your Mac. The [testing guide](Codex/README.md#building-and-testing) covers the other commands and which ones may use the network.

Built with [FluidAudio](https://github.com/FluidInference/FluidAudio), [MLX Swift LM](https://github.com/ml-explore/mlx-swift-lm), [KeyboardShortcuts](https://github.com/sindresorhus/KeyboardShortcuts), and [codex-asr](https://github.com/Wangnov/codex-asr).

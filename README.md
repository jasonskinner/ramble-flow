# Ramble Flow

Push-to-talk dictation for macOS (Apple Silicon, macOS 14+). Hold a key, speak, release, and the
text appears at your cursor. Speech is transcribed on your Mac with
[WhisperKit](https://github.com/argmaxinc/argmax-oss-swift).

**Status: M1.** Hotkey, recording, local transcription and paste. Still to come: AI cleanup (M2),
pill, settings and onboarding (M3), dictionary, history, hands-free and Groq (M4).

## Setup

1. Install Xcode and open it once, then `brew install xcodegen`.
2. Create a signing certificate: Xcode > Settings > Accounts > add your Apple ID >
   Manage Certificates > + > Apple Development.
3. `make install`

The first build writes your team ID to `Config/Local.xcconfig` (gitignored). To set it by hand,
put `DEVELOPMENT_TEAM = XXXXXXXXXX` in that file.

## Permissions

| Permission | Why |
|---|---|
| Microphone | Recording |
| Accessibility | Detecting the hotkey, and pasting |

macOS ties both to the app's signature and bundle ID, so they survive rebuilds as long as neither
changes. If macOS seems to have lost them, remove Ramble Flow in System Settings > Privacy &
Security > Accessibility, or reset and grant again:

    tccutil reset All com.jasonskinner.ramble-flow

## Commands

| Command | Does |
|---|---|
| `make run` | Build and launch |
| `make install` | Build, copy to /Applications, launch |
| `make test` | Unit tests |
| `make test-integration` | Also transcribes real speech (downloads `base.en` once) |
| `make logs` | Stream logs, including the timing of each stage |
| `make compile` | Compile check without a certificate |

## Using it

Hold **Right Option** or **Right Command**, speak, release. Presses under 250 ms are ignored, and
pressing any other key while holding cancels, so shortcuts with those keys still work.

Both keys work by default so that Mac keyboards (right Option) and a Razer whose right Alt is
remapped by Karabiner (right Command) behave alike. What matters is the key macOS receives.

Until the settings window exists:

    # Key codes: 54 right Cmd, 58 left Option, 61 right Option, 62 right Control
    defaults write com.jasonskinner.ramble-flow hotkeys -array -int 61 -int 54
    # base.en, small.en or large-v3-turbo (the first load can take a minute or more)
    defaults write com.jasonskinner.ramble-flow whisperModel small.en

Relaunch afterwards. Models live in `~/Library/Application Support/RambleFlow/Models`.

## Limits

- The hotkey doesn't work in password fields, or with Terminal's Secure Keyboard Entry on.
- Recordings stop by themselves after 5 minutes.

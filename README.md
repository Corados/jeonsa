<h1 align="center"><img src="docs/images/icon.svg" alt="" width="56" style="vertical-align: middle;">&nbsp; Jeonsa: The Always-On Transcriber That Never Leaves Your Mac</h1>

<p align="center">
  <strong>Conversations at work get lost unless someone remembers to record them.🎙️📝<br>
  Press start once, then give your AI a time range — <em>“summarize this”</em> or <em>“carry on from here”</em> — and it works from what was actually said.</strong>
</p>

<p align="center">
  <a href="#-roadmap"><img src="https://img.shields.io/badge/Status-early_·_v0.1_in_progress-orange?style=for-the-badge" alt="Status"></a>
  <a href="#-design-choices"><img src="https://img.shields.io/badge/On--device-No_Server_·_No_API_Key-6366F1?style=for-the-badge" alt="On-device"></a>
  <a href="#-install"><img src="https://img.shields.io/badge/Runs_on-macOS_26+-14B8A6?style=for-the-badge" alt="macOS 26+"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow?style=for-the-badge" alt="License"></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/SwiftUI_·_AppKit-native-0A84FF?logo=apple&logoColor=white" alt="SwiftUI · AppKit">
  <img src="https://img.shields.io/badge/SpeechAnalyzer-on--device-000000?logo=apple&logoColor=white" alt="SpeechAnalyzer">
  <img src="https://img.shields.io/badge/Core_Audio-process_taps-8E8E93" alt="Core Audio taps">
  <img src="https://img.shields.io/badge/languages-11-success" alt="11 languages">
  <img src="https://img.shields.io/badge/dependencies-none-success" alt="No dependencies">
  <a href="#-contributing"><img src="https://img.shields.io/badge/PRs-welcome-brightgreen" alt="PRs welcome"></a>
</p>

<p align="center">
  <strong>English</strong> | <a href="README.ko.md">한국어</a>
</p>

<p align="center">
  <img src="docs/images/banner.svg" alt="Jeonsa's floating pill, a daily transcript file, and an assistant summarizing a time range from that file" width="860">
</p>

> ⚔️ **About the name.** 전사 (*jeonsa*) is Korean for both **"transcription"** and **"warrior"**. Jeonsa is the small warrior that stands guard over what you said, so you don't have to remember it.

---

## ⚡ Install

```sh
brew install --cask corados/tap/jeonsa
```

Or download `Jeonsa-macOS-arm64.zip` from [Releases](https://github.com/Corados/jeonsa/releases/latest), unzip it and move `Jeonsa.app` to Applications. Needs an Apple silicon Mac with macOS 26 or later. To build it yourself, see [Build from source](#build-from-source).

---

## 📰 News

- **2026-12-07** 🍺 **v0.1.0 is out, signed and notarized.** Install it with Homebrew or download it from Releases.
- **2026-12-06** 🚀 **First version is up.** Microphone and call audio capture, on-device transcription in 11 languages with automatic language selection, the floating pill, and Settings.

---

## 🤔 Why Jeonsa?

Jeonsa did not start from an annoyance. It started from wanting to **work more efficiently**.

Working with other people means talking. And unless you keep switching a recorder on, some part of every conversation gets lost. At work, the lost part is exactly the part you need later — so that is the problem Jeonsa is built to solve, and it is built to be simple enough that you actually use it:

| | What you do | What happens |
|:-:|---|---|
| **1** | Turn your Mac on. | Jeonsa opens by itself and waits. |
| **2** | Press start when you want to record. | Everything said from then on is written to a file with its time. |
| **3** | Tell your AI a time range. | *"Summarize 14:10 to 14:20"* or *"carry on from what we decided there"* — and it gets straight to work from what was actually said. |

That is the whole system: no notes to take during the conversation, and nothing to explain to the AI afterwards.

### 📞 On a call

<p align="center">
  <img src="docs/images/comic-call.jpg" alt="Four-panel comic. A white cat is on a video call full of ideas; afterwards it stares at an empty notepad; on the next call a recording pill floats above the laptop and the conversation flows onto paper; finally the cat points at 14:10 to 14:20 and a robot hands over a finished checklist." width="860">
</p>

<table>
<tr>
<td width="50%"><strong>①</strong> The call is full of decisions.</td>
<td width="50%"><strong>②</strong> Afterwards, nobody wrote them down.</td>
</tr>
<tr>
<td><strong>③</strong> Next time recording is on, and every word lands in a file.</td>
<td><strong>④</strong> <em>“Look at 14:10 to 14:20 and carry on.”</em> The AI gets straight to work.</td>
</tr>
</table>

### 🪑 In a meeting

<p align="center">
  <img src="docs/images/comic-meeting.jpg" alt="Four-panel comic. The white cat, a shark and an octopus hold a lively meeting around a table; back at its desk the cat finds its notepad covered only in inky paw prints; at the next meeting the cat taps a laptop, a recording pill floats above it and everyone's words flow onto the screen; finally the cat points at 10:00 to 10:30 and a robot hands over a finished checklist." width="860">
</p>

<table>
<tr>
<td width="50%"><strong>①</strong> Everyone is in the room, and the ideas come fast.</td>
<td width="50%"><strong>②</strong> Notes taken by hand never keep up. A cat cannot even hold the pen.</td>
</tr>
<tr>
<td><strong>③</strong> Next time: one tap on the laptop before the meeting starts.</td>
<td><strong>④</strong> <em>“Summarize 10:00 to 10:30.”</em> Done, without anyone taking notes.</td>
</tr>
</table>

---

## 🧭 Design Choices

| | What | Why |
|---|---|---|
| **1. It only records** | Jeonsa does not summarize, tag or organize. It writes lines like `[14:10:23] Me: …` to one Markdown file per day. | You don't know in advance which conversation will matter. A complete record with times lets you point at any part of it later. |
| **2. Nothing leaves the Mac** | Transcription uses Apple's on-device SpeechAnalyzer. No account, no server, no telemetry. | Work conversations are not something to send elsewhere just to get them written down. |
| **3. Bring your own AI** | There is no AI inside. Open the folder in Claude Code, or any tool that reads files, and ask about a time range. | No API key and no extra cost: you use the assistant you already have, only on the parts you care about. |

---

## ✨ Core Features

<table>
<tr>
<td width="50%" valign="top">

### 🎙️ 1. Both Sides of the Conversation
The microphone is transcribed as `Me` and system audio as `Them`. Call audio is picked up only while another app is using the microphone — that is how Jeonsa knows a call is on — so music and videos stay out of the transcript.

</td>
<td width="50%" valign="top">

### 🌐 2. Several Languages at Once
Turn on up to five of 11 languages. Jeonsa transcribes in all of them at the same time and keeps, for each thing said, the result with the highest confidence. Speak Korean, then English, and each line comes out in the right language.

</td>
</tr>
<tr>
<td valign="top">

### 💊 3. A Pill That Shows It's Listening
A translucent pill floats on screen. Its red dot grows while speech is heard, and a phone icon appears while a call is transcribed. One button starts or stops recording and the other opens the live transcript. Drag it anywhere, or hide it and use the menu bar icon.

</td>
<td valign="top">

### 🔒 4. Built to Be Left On
Stopping releases the microphone and turns off the macOS recording indicator. While recording, the Mac stays awake so a long lecture is not cut short. Locking the screen pauses recording; closing the lid ends the session.

</td>
</tr>
<tr>
<td colspan="2" valign="top">

### 📄 5. Plain Files You Own
One Markdown file per day in a folder you choose (`~/Desktop/Jeonsa/` by default). No database and no proprietary format: read it, grep it, put it in your notes app, or hand it to an assistant.

</td>
</tr>
</table>

<p align="center">
  <img src="docs/images/pill.png" alt="The floating pill showing a red dot, the word Recording, a stop button and a transcript button" width="206">
</p>

---

## 🔄 How It Works

```mermaid
flowchart LR
    A["🗣️ You talk<br/>calls · meetings · thinking aloud"] --> B["🎙️ Jeonsa listens<br/>microphone + call audio"]
    B --> C["🧠 On-device transcription<br/>best language per sentence"]
    C --> D["📄 Daily Markdown file<br/>[time] Me / Them: text"]
    D --> E["🤖 Your assistant reads it<br/>“summarize 14:10–14:20”"]
```

**Example.** At 14:10 you get on a call and agree to push the login work to next week and finish payments first. You never open a notes app. Afterwards you open the Jeonsa folder in Claude Code and type *"look at 14:10 to 14:20 and carry on with what we decided"* — it reads those lines in today's file and starts on the payment work, without you explaining the call.

---

## 🚀 Quick Start

**Install** with Homebrew or the Releases download, as shown in [Install](#-install).

**Recording starts when Jeonsa opens and whenever you open the lid**, and ends when you close the lid. To start only by hand, turn off *Record automatically* in Settings; then press ▶ on the pill, or choose Start Recording from the menu bar icon. The first time recording starts, macOS asks for three permissions:

| Permission | Why | If you decline |
|---|---|---|
| **Microphone** | To transcribe what you say. | Jeonsa cannot work. It shows what is wrong and a button to open System Settings. |
| **System Audio Recording** | To transcribe the other side of your calls. | Only your own voice is transcribed. You can also set call audio to "Never" in Settings. |
| **Desktop folder** | Transcripts are saved to `~/Desktop/Jeonsa/` by default. | Transcripts go to `~/Library/Application Support/Jeonsa/` and the app tells you. Pick another folder in Settings. |

**Then:**

- **Start or stop recording** with the button on the pill or the waveform icon in the menu bar. Click outside the waveform menu to dismiss it. Stop clears the live conversation and saves the last words to the daily file.
- **See the live transcript** with the pill's second button. It reads like a conversation: your words on the right in blue, the other side on the left, each speaker in their own colour.
- **Find the saved conversation** by clicking the filename at the top of the transcript window. The microphone and system audio meters are visible there even before recording starts.
- **Audio** is saved beside the transcripts in `recordings/<date>/`, as `<time>-me.m4a` (microphone) and `<time>-them.m4a` (call audio), about 22 MB an hour. Day folders older than 14 days are deleted, so move a file elsewhere to keep it. Transcribe one again with `Jeonsa --file <file>.m4a --languages ko-KR`, or turn saving off with *Save audio recordings* in Settings.
- **Open Settings** from the menu bar icon or by right-clicking the pill: languages, call audio, save folder, and whether the pill is shown.
- **Open at login** is on while *Record automatically* is on, so recording starts as soon as you open the Mac. To open Jeonsa at login without recording, turn off *Record automatically* and keep *Open Jeonsa when you log in*. Jeonsa must be in Applications; Homebrew already puts it there.
- **Quit** from the menu bar icon.

Your transcripts look like this, one file per day in `transcripts/`:

```
## 14:10

[14:10:23] Me: Let's move the login work to next week.
[14:10:31] Them: Agreed, payments should come first.
```

---

## 🌐 Languages

English · 한국어 · 日本語 · 中文（简体） · 中文（繁體） · 粵語 · Español · Français · Deutsch · Italiano · Português

Up to five can be on at once, and Jeonsa starts with the languages your Mac is set to. Apple's engine has a separate model for each language, so Jeonsa runs every selected language side by side and picks a winner per sentence. Measured with synthesized speech in English, Korean, Japanese, Chinese and Spanish:

| Situation | Result |
|---|:-:|
| One language throughout | ✅ accurate in all five |
| A different language each sentence, with a pause between | ✅ right language, accurate |
| A different language each sentence, half a second apart | △ right language; one sentence picked up fragments of its neighbours |
| Short sentences switching language with almost no pause | ❌ sentences dropped or garbled |
| Another language inside one sentence | ❌ the foreign phrase is dropped or spelled out phonetically |

<sub>✅ works · △ partly · ❌ does not work. These results come from synthesized voices, not from a study with real speakers. Turn on only the languages you actually speak: fewer is more accurate.</sub>

---

## 🧱 Architecture

Two audio sources, one pipeline each, one file. Everything runs inside the app on your Mac.

```mermaid
flowchart TB
    subgraph Mac["💻 Your Mac (everything stays here)"]
        direction TB
        Mic["🎙️ Microphone<br/>AVAudioEngine · echo cancellation during calls"]
        Sys["🔊 System audio<br/>Core Audio process tap"]
        Call{"📞 Is another app<br/>using the microphone?"}

        subgraph Pipeline["Transcriber (one per source)"]
            direction LR
            Gate["Loudness gate<br/>skips silence"] --> Engine["SpeechAnalyzer<br/>one model per language"] --> Contest["Contest<br/>highest confidence wins"]
        end

        Store[("📄 TranscriptStore<br/>transcripts/YYYY-MM-DD.md")]
        UI["💊 Pill · menu bar · Settings"]

        Mic --> Pipeline
        Sys --> Call -- "yes" --> Pipeline
        Pipeline -- "Me / Them lines" --> Store
        UI -. "start/stop · languages · folder" .-> Pipeline
    end

    Store --> Assistant[["🤖 Any tool that reads files<br/>Claude Code · your editor · grep"]]
```

- **Silence never reaches the speech engine.** A loudness gate with half a second of pre-roll opens on speech and closes 1.5 seconds after it stops, which is what keeps an always-on app cheap.
- **Timestamps survive the gaps.** Each buffer carries its position on the source's timeline, so skipping silence does not shift later lines.
- **No speaker bleed.** On a speaker call your microphone also hears the other side. While call audio is captured, macOS echo cancellation is on and the microphone's threshold rises while the other side is audible.

---

## 📂 Project Structure

```text
jeonsa/
├── Sources/Jeonsa/
│   ├── main.swift          # entry point · `--file` mode used by check.sh
│   ├── App.swift           # pill window, menu bar item, windows, lock & sleep
│   ├── Model.swift         # settings, transcript file, app state
│   ├── Views.swift         # pill, transcript window, settings (SwiftUI)
│   ├── Capture.swift       # microphone, system audio tap, call detection, log
│   └── Transcriber.swift   # gate, SpeechAnalyzer, language contest
├── docs/images/            # README images
├── Info.plist              # bundle identity and permission texts
├── Package.swift           # SwiftPM, no dependencies
├── AppIcon.icns            # app icon, generated by icon.sh from docs/images/icon.svg
├── build.sh                # builds and signs build/Jeonsa.app
├── icon.sh                 # regenerates AppIcon.icns after the logo changes
├── check.sh                # end-to-end check of the transcription path
└── README.md · README.ko.md · LICENSE
```

**Checking it works**

```sh
./check.sh
```

Feeds synthesized speech through the real transcription path and checks the text, the timestamps and the language selection. It takes about a minute and needs the Yuna, Samantha, Kyoko, Tingting and Mónica system voices. Microphone and system audio capture need permissions, so check those by running the app.

A diagnostic log is written to `~/Library/Logs/Jeonsa.log`. It records capture state and CPU use and **never contains transcript text**.

---

## 📍 Roadmap

**v0.1 goal:** one complete loop — *leave it on → talk → ask an assistant about a time range and get a correct answer.*

- [x] Microphone and system audio capture, transcribed on-device
- [x] Call detection, echo cancellation during calls
- [x] 11 languages, up to five at once with automatic selection
- [x] Floating pill, menu bar item, Settings
- [x] Manual stop, auto-pause on lock, session ends when the lid closes, Mac stays awake while recording
- [ ] Keep the audio for a grace period, with a "keep this conversation" action
- [ ] Split the transcript into conversations with a heading for each
- [ ] Tell speakers apart when several people share one source
- [ ] Write a guide file in the folder so an assistant knows the layout without being told
- [x] Open at login
- [ ] Global shortcut for pause

<details>
<summary><strong>Later</strong></summary>

- A second pass with a multilingual model over the saved audio, to fix sentences that mix languages
- The cat from the comic, roaming the screen and running while you talk
- Localized interface

</details>

---

## 🤝 Contributing

**Bug reports and fixes are always welcome**, no matter how small: a typo in the README, a wrong translation, or a crash. Open an issue, or send a pull request directly. Good places to start: testing with real speech in a language you speak, making call detection smarter than "another app is using the microphone", and anything on the roadmap.

Please run `./check.sh` before opening a pull request, and say what you tested by hand: capture cannot be checked automatically.

### Build from source

Use macOS 26 or later and the Xcode Command Line Tools (`xcode-select --install`). Tested on Apple silicon.

```sh
git clone https://github.com/Corados/jeonsa.git
cd jeonsa
./build.sh
open build/Jeonsa.app
```

> `build.sh` signs with an Apple Development certificate when one is installed. Without one the app is ad-hoc signed, and macOS may ask for the permissions again after each rebuild.

**Packaging a release.** On Apple silicon, install a Developer ID Application signing identity and configure a [notarytool keychain profile](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow). Raise `CFBundleShortVersionString` and `CFBundleVersion` in `Info.plist`; installed apps update only to a higher `CFBundleVersion`. Run `./package-release.sh "Developer ID Application: NAME (TEAMID)" PROFILE`. It signs the update with the Sparkle key in your keychain (back it up with `.build/artifacts/sparkle/Sparkle/bin/generate_keys -x FILE`; without it no further update can be shipped). After it succeeds, create the GitHub Release tagged `v` plus the version and attach both `build/Jeonsa-macOS-arm64.zip` and `build/appcast.xml`. Installed copies pick it up on their own. Then update `version` and `sha256` in [`Casks/jeonsa.rb`](https://github.com/Corados/homebrew-tap/blob/main/Casks/jeonsa.rb) so Homebrew installs the new build.

---

## ❓ FAQ

<details>
<summary><strong>Does anything leave my Mac?</strong></summary>

No audio and no text. Jeonsa has no server, no account, no analytics and no error reporting, and the only network request the app makes is the update check: it downloads the release list from GitHub, sending nothing about you or your transcripts. Turn off *Update automatically* in Settings to stop it. The other exception belongs to macOS: the first time you use a language, the system downloads Apple's speech model for it.
</details>

<details>
<summary><strong>Will it drain my battery?</strong></summary>

It is light. Measured on one M5 Pro MacBook Pro, as a share of a single CPU core, counting both the app and the macOS speech engine that does the transcribing:

| State | CPU |
|---|:-:|
| Open and ready, before you press start | under 0.1% |
| Recording, nobody talking | about 0.5% |
| Someone talking, one language on | about 1.3% |
| Someone talking, two languages on | about 3% |
| Someone talking, five languages on | about 12% |
| On a call with echo cancellation on | roughly 13% more |

Silence costs almost nothing because it never reaches the speech engine. The two things that cost the most are having many languages on and echo cancellation during calls, so turn on only the languages you speak. The CPU figures exclude work done on the GPU and Neural Engine.

In a separate test on AC power, we compared whole-system power with Jeonsa and a speech-file transcription running against both processes being off. Power varied across trials. Battery drain during an hour of conversation is still unmeasured.
</details>

<details>
<summary><strong>Is it OK to record people?</strong></summary>

That depends on where you are. Some places let you record a conversation you are part of, others require everyone's consent. Check the rules where you live, and tell people when it is the right thing to do. Jeonsa pauses when your screen locks so it does not record a room you have left.
</details>

<details>
<summary><strong>Why are there no summaries built in?</strong></summary>

A built-in summary means an API key, a cost per minute and one fixed question asked of every conversation. Plain files let you ask whatever you need, later, with the assistant you already use.
</details>

<details>
<summary><strong>I mix two languages in one sentence. Will that work?</strong></summary>

Not well. Each language has its own model, and a model drops or misspells words from another language. Switching language between sentences, with a short pause, works. A second pass with a multilingual model is on the roadmap.
</details>

<details>
<summary><strong>In an in-person meeting, who is “Me”?</strong></summary>

Everyone the microphone hears. Jeonsa labels by source, not by voice: the microphone is `Me` and call audio is `Them`. So in a room, every speaker is written as `Me` for now. The words and their times are all there; telling the speakers apart is on the roadmap.
</details>

<details>
<summary><strong>Does it transcribe my music and videos?</strong></summary>

Not by default. System audio is transcribed only while another app is using the microphone. If you set call audio to "Always", everything your Mac plays is transcribed.
</details>

---

## 📄 License

[MIT](LICENSE) — use it, change it and share it, for any purpose. Keep the license notice.

<p align="center">
  <sub>Made for people who think out loud. ⭐ Star it if it remembers something for you.</sub>
</p>

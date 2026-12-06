# Jeonsa (전사)

An always-on transcription app for macOS. Leave it running and it keeps a written record of what you say and of the other side of your calls, as plain Markdown files on your Mac.

Speech is turned into text on-device with Apple's SpeechAnalyzer. Jeonsa never sends audio or text anywhere and never calls an AI service. The files are meant to be read later by whatever assistant you already use: open the folder in Claude Code and ask it to "summarize what we said between 14:10 and 14:20".

The name is a Korean pun: 전사 (*jeonsa*) means both "transcription" and "warrior".

> Early days. Capture, transcription, language selection and the floating control are in place. Saving audio, splitting the transcript into conversations and telling speakers apart are next.

## Requirements

- macOS 26 or later
- Xcode Command Line Tools (`xcode-select --install`). Xcode itself is not needed.

Tested on Apple silicon only.

## Build and run

```sh
./build.sh
open build/Jeonsa.app
```

A welcome window explains what Jeonsa will ask for, and nothing is recorded until you press **Start Recording**. macOS then asks for the microphone, for system audio (to hear calls) and for the folder transcripts are saved in.

`build.sh` signs with an Apple Development certificate when one is installed. Without one the app is ad-hoc signed, and macOS may ask for the permissions again after each rebuild.

## Using it

A translucent pill floats on screen and a waveform icon sits in the menu bar.

- A red dot means Jeonsa is listening. It grows while speech is being heard, and a phone icon appears while a call is being transcribed.
- The pill's buttons pause or resume recording and open the live transcript. Pausing releases the microphone, so the macOS recording indicator turns off.
- Recording pauses by itself while the screen is locked or the Mac is asleep, and resumes when you are back.
- Drag the pill anywhere. Hide it from its context menu or from Settings; the menu bar icon stays.

Transcripts are saved to `~/Desktop/Jeonsa/transcripts/` by default, one file per day:

```
[14:10:23] Me: Let's move the login work to next week.
[14:10:31] Them: Agreed, payments should come first.
```

`Me` is the microphone and `Them` is system audio. By default system audio is transcribed only while another app is using the microphone, which is how Jeonsa tells that a call is in progress, so music and videos stay out of the transcript. Settings can change that to always or never.

## Languages

English, Korean, Japanese, Chinese (Simplified and Traditional), Cantonese, Spanish, French, German, Italian and Portuguese. Up to five can be on at once; Jeonsa starts with the languages your Mac is set to.

The speech engine has a separate model for each language. With several languages on, Jeonsa transcribes in all of them at the same time and keeps, for each thing said, the result with the highest confidence. Measured with synthesized speech in English, Korean, Japanese, Chinese and Spanish:

| Situation | Result |
|---|---|
| One language throughout | Accurate in all five |
| A different language each sentence, with a pause between | Right language chosen, accurate |
| A different language each sentence, half a second apart | Right language chosen; one sentence picked up fragments of its neighbours |
| Short sentences switching language with almost no pause | Sentences dropped or garbled |
| Another language inside a sentence | The foreign phrase is dropped or spelled out phonetically |

Mixing languages inside one sentence is a limit of per-language models, not something Jeonsa can fix by choosing better. Turning on only the languages you actually speak gives the best results.

## Checking it works

```sh
./check.sh
```

Feeds synthesized speech through the transcription path and checks the text, the timestamps and the language selection. It needs the Yuna, Samantha, Kyoko, Tingting and Mónica system voices. Microphone and system audio capture need permissions, so check those by running the app.

A diagnostic log is written to `~/Library/Logs/Jeonsa.log`. It records capture state and CPU use and never contains transcript text.

## Good to know

- Recording other people can require their consent. Check the rules where you live.
- On a call played through speakers, the other side also reaches your microphone. While call audio is being captured, Jeonsa turns on macOS echo cancellation so the same words are not written twice. This uses noticeably more CPU, which is why it is on only during calls.
- If the save folder cannot be written, transcripts go to `~/Library/Application Support/Jeonsa/` and the app tells you.

## License

MIT. See [LICENSE](LICENSE).

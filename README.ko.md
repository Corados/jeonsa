<h1 align="center"><img src="docs/images/icon.svg" alt="" width="56" style="vertical-align: middle;">&nbsp; Jeonsa(전사): 맥 밖으로 나가지 않는 상시 전사 앱</h1>

<p align="center">
  <strong>일하면서 나눈 대화는 누가 녹음을 켜 두지 않으면 사라집니다.🎙️📝<br>
  시작을 한 번 누르고, AI에게 시간만 말하세요. <em>“이 부분 요약해 줘”</em>, <em>“여기서부터 진행해 줘”</em>라고 하면 실제로 한 말을 바탕으로 바로 진행합니다.</strong>
</p>

<p align="center">
  <a href="#-로드맵"><img src="https://img.shields.io/badge/Status-초기_·_v0.1_진행_중-orange?style=for-the-badge" alt="상태"></a>
  <a href="#-설계-원칙"><img src="https://img.shields.io/badge/On--device-서버_없음_·_API_키_없음-6366F1?style=for-the-badge" alt="온디바이스"></a>
  <a href="#-설치"><img src="https://img.shields.io/badge/Runs_on-macOS_26+-14B8A6?style=for-the-badge" alt="macOS 26+"></a>
  <a href="LICENSE"><img src="https://img.shields.io/badge/License-MIT-yellow?style=for-the-badge" alt="라이선스"></a>
</p>

<p align="center">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/SwiftUI_·_AppKit-native-0A84FF?logo=apple&logoColor=white" alt="SwiftUI · AppKit">
  <img src="https://img.shields.io/badge/SpeechAnalyzer-on--device-000000?logo=apple&logoColor=white" alt="SpeechAnalyzer">
  <img src="https://img.shields.io/badge/Core_Audio-process_taps-8E8E93" alt="Core Audio 탭">
  <img src="https://img.shields.io/badge/languages-11-success" alt="11개 언어">
  <img src="https://img.shields.io/badge/dependencies-none-success" alt="외부 의존성 없음">
  <a href="#-기여하기"><img src="https://img.shields.io/badge/PRs-welcome-brightgreen" alt="PR 환영"></a>
</p>

<p align="center">
  <a href="README.md">English</a> | <strong>한국어</strong>
</p>

<p align="center">
  <img src="docs/images/banner.svg" alt="Jeonsa의 떠 있는 타원, 날짜별 전사 파일, 그 파일에서 시간 범위를 요약하는 AI" width="860">
</p>

> ⚔️ **이름에 대하여.** 전사는 **글로 옮겨 적는다(轉寫)**는 뜻이면서 **싸우는 사람(戰士)**이라는 뜻이기도 합니다. Jeonsa는 내가 한 말을 대신 지켜 주는 작은 전사입니다. 그래서 내가 기억하고 있을 필요가 없습니다.

---

## ⚡ 설치

```sh
brew install --cask corados/tap/jeonsa
```

또는 [Releases](https://github.com/Corados/jeonsa/releases/latest)에서 `Jeonsa-macOS-arm64.zip`을 내려받아 압축을 풀고 `Jeonsa.app`을 응용 프로그램 폴더로 옮기세요. macOS 26 이상이 설치된 Apple Silicon Mac이 필요합니다. 직접 빌드하려면 [소스에서 빌드](#소스에서-빌드)를 보세요.

---

## 📰 소식

- **2026-12-07** 🍺 **v0.1.0 출시.** Developer ID 서명과 Apple 공증을 마쳤습니다. Homebrew로 설치하거나 Releases에서 내려받으세요.
- **2026-12-06** 🚀 **첫 버전을 올렸습니다.** 마이크와 통화 소리 캡처, 11개 언어 온디바이스 전사와 자동 언어 선택, 떠 있는 타원, 설정 화면이 들어 있습니다.

---

## 🤔 왜 Jeonsa인가

Jeonsa는 불편함에서 시작하지 않았습니다. **일의 효율을 높이려고** 시작했습니다.

함께 일하다 보면 대화를 하게 됩니다. 그런데 녹음을 수시로 켜지 않으면 놓치는 부분이 항상 생깁니다. 일할 때는 바로 그 놓친 부분이 나중에 꼭 필요합니다. Jeonsa는 그 문제를 풀려고 만들었고, 실제로 쓰게 되도록 간단하게 만들었습니다.

| | 내가 하는 일 | 일어나는 일 |
|:-:|---|---|
| **1** | 컴퓨터를 켠다. | Jeonsa가 스스로 켜져서 기다립니다. |
| **2** | 녹음하고 싶을 때 시작을 누른다. | 그때부터 한 말이 모두 시각과 함께 파일에 적힙니다. |
| **3** | AI에게 시간을 말한다. | *"14시 10분부터 20분까지 요약해 줘"* 또는 *"거기서 정한 대로 진행해 줘"*라고 하면, 실제로 한 말을 바탕으로 바로 진행합니다. |

이것이 전부입니다. 대화 중에 메모할 것도, 나중에 AI에게 설명할 것도 없습니다.

### 📞 통화할 때

<p align="center">
  <img src="docs/images/comic-call.jpg" alt="4컷 만화. 흰 고양이가 아이디어가 오가는 화상 통화를 한다. 통화가 끝나고 빈 메모장을 바라본다. 다음 통화에서는 노트북 위에 녹음 타원이 떠 있고 대화가 종이에 적힌다. 마지막으로 고양이가 14:10부터 14:20을 가리키자 로봇이 정리된 체크리스트를 건넨다." width="860">
</p>

<table>
<tr>
<td width="50%"><strong>①</strong> 통화에서 결정이 쏟아집니다.</td>
<td width="50%"><strong>②</strong> 끝나고 보니 아무도 적지 않았습니다.</td>
</tr>
<tr>
<td><strong>③</strong> 다음에는 녹음을 켜 둡니다. 한 말이 모두 파일에 적힙니다.</td>
<td><strong>④</strong> <em>“14시 10분부터 20분까지 보고 진행해 줘.”</em> AI가 바로 일을 시작합니다.</td>
</tr>
</table>

### 🪑 대면 회의할 때

<p align="center">
  <img src="docs/images/comic-meeting.jpg" alt="4컷 만화. 흰 고양이와 상어, 문어가 탁자에 둘러앉아 활발하게 회의한다. 자리로 돌아온 고양이의 메모장에는 잉크 묻은 발자국만 찍혀 있다. 다음 회의에서 고양이가 노트북을 톡 누르자 녹음 타원이 뜨고 모두의 말이 화면에 적힌다. 마지막으로 고양이가 10:00부터 10:30을 가리키자 로봇이 정리된 체크리스트를 건넨다." width="860">
</p>

<table>
<tr>
<td width="50%"><strong>①</strong> 모두 한자리에 모였고, 아이디어가 빠르게 오갑니다.</td>
<td width="50%"><strong>②</strong> 손으로 받아 적어서는 따라갈 수 없습니다. 고양이는 펜도 못 쥡니다.</td>
</tr>
<tr>
<td><strong>③</strong> 다음에는 회의 전에 노트북을 한 번 톡 누릅니다.</td>
<td><strong>④</strong> <em>“10시부터 10시 30분까지 요약해 줘.”</em> 아무도 메모하지 않았는데 끝났습니다.</td>
</tr>
</table>

---

## 🧭 설계 원칙

| | 무엇을 | 왜 |
|---|---|---|
| **1. 기록만 한다** | Jeonsa는 요약하지도, 분류하지도, 정리하지도 않습니다. 날짜별 마크다운 파일에 `[14:10:23] Me: …` 같은 줄을 적을 뿐입니다. | 어느 대화가 중요해질지는 미리 알 수 없습니다. 시각이 붙은 빠짐없는 기록이 있어야 나중에 어느 부분이든 짚을 수 있습니다. |
| **2. 맥 밖으로 나가지 않는다** | 전사는 Apple의 온디바이스 엔진 SpeechAnalyzer가 합니다. 계정, 서버, 사용 통계가 없습니다. | 업무 대화는 글로 옮기려고 다른 곳에 보낼 것이 아닙니다. |
| **3. AI는 내가 쓰던 것을** | 앱 안에 AI가 없습니다. 폴더를 Claude Code나 파일을 읽을 수 있는 아무 도구로 열고 시간 범위를 물으면 됩니다. | API 키도 추가 비용도 없습니다. 이미 쓰고 있는 AI를, 필요한 부분에만 씁니다. |

---

## ✨ 핵심 기능

<table>
<tr>
<td width="50%" valign="top">

### 🎙️ 1. 대화의 양쪽 모두
마이크는 `Me`, 시스템 소리는 `Them`으로 전사합니다. 통화 소리는 다른 앱이 마이크를 쓰는 동안에만 받습니다. Jeonsa는 이것으로 통화 중인지 판단하므로, 음악이나 영상 소리는 전사에 섞이지 않습니다.

</td>
<td width="50%" valign="top">

### 🌐 2. 여러 언어를 동시에
11개 언어 가운데 다섯 개까지 켤 수 있습니다. 켜 둔 언어 전부로 동시에 전사한 뒤, 말마다 신뢰도가 가장 높은 결과를 남깁니다. 한국어로 말하다 영어로 말하면 각 줄이 맞는 언어로 적힙니다.

</td>
</tr>
<tr>
<td valign="top">

### 💊 3. 듣고 있음을 보여 주는 타원
반투명 타원이 화면에 떠 있습니다. 말소리가 들리면 빨간 점이 커지고, 통화를 전사하는 동안에는 전화 아이콘이 붙습니다. 한 버튼으로 녹음을 시작하거나 정지하고 다른 버튼으로 실시간 전사를 엽니다. 어디로든 끌어 옮기거나, 숨기고 메뉴바 아이콘만 쓸 수 있습니다.

</td>
<td valign="top">

### 🔒 4. 켜 두어도 되도록
녹음을 정지하면 마이크를 내려놓고 macOS의 녹음 표시가 꺼집니다. 녹음 중에는 맥이 잠들지 않아 긴 수업도 끊기지 않습니다. 화면을 잠그면 일시정지하고, 덮개를 닫으면 세션을 끝냅니다.

</td>
</tr>
<tr>
<td colspan="2" valign="top">

### 📄 5. 내 것인 일반 파일
내가 고른 폴더(기본은 `~/Desktop/Jeonsa/`)에 하루에 마크다운 파일 하나가 쌓입니다. 데이터베이스도 전용 포맷도 없습니다. 그냥 읽거나, grep으로 찾거나, 노트 앱에 넣거나, AI에게 넘기면 됩니다.

</td>
</tr>
</table>

<p align="center">
  <img src="docs/images/pill.png" alt="빨간 점, Recording 글자, 정지 버튼, 전사 보기 버튼이 있는 떠 있는 타원" width="206">
</p>

---

## 🔄 동작 방식

```mermaid
flowchart LR
    A["🗣️ 내가 말한다<br/>통화 · 회의 · 혼잣말"] --> B["🎙️ Jeonsa가 듣는다<br/>마이크 + 통화 소리"]
    B --> C["🧠 온디바이스 전사<br/>문장마다 맞는 언어 선택"]
    C --> D["📄 날짜별 마크다운 파일<br/>[시각] Me / Them: 내용"]
    D --> E["🤖 내 AI가 읽는다<br/>“14:10–14:20 정리해 줘”"]
```

**예시.** 14시 10분에 통화를 하면서 로그인 작업을 다음 주로 미루고 결제부터 끝내기로 합니다. 노트 앱은 열지 않았습니다. 통화가 끝난 뒤 Jeonsa 폴더를 Claude Code로 열고 *"14시 10분부터 20분까지 보고 정한 대로 진행해 줘"*라고 칩니다. Claude는 오늘 파일에서 그 시간대의 줄을 읽고, 통화 내용을 설명해 주지 않아도 결제 작업을 시작합니다.

---

## 🚀 빠른 시작

**설치**는 Homebrew나 Releases 다운로드로 합니다. [설치](#-설치)를 보세요.

**Jeonsa를 열 때와 덮개를 열 때마다 녹음을 시작하고**, 덮개를 닫으면 끝냅니다. 직접 누를 때만 시작하려면 설정에서 *Record automatically*를 끄세요. 그때는 타원의 ▶를 누르거나 메뉴바 아이콘에서 Start Recording을 고르면 시작합니다. 처음 녹음을 시작할 때 macOS가 권한 세 가지를 묻습니다.

| 권한 | 이유 | 거부하면 |
|---|---|---|
| **마이크** | 내가 한 말을 전사합니다. | 동작하지 않습니다. 무엇이 문제인지와 시스템 설정을 여는 버튼을 보여 줍니다. |
| **시스템 오디오 녹음** | 통화 상대의 말을 전사합니다. | 내 목소리만 전사됩니다. 설정에서 통화 소리를 "Never"로 둘 수도 있습니다. |
| **데스크탑 폴더** | 전사를 기본으로 `~/Desktop/Jeonsa/`에 저장합니다. | `~/Library/Application Support/Jeonsa/`에 대신 저장하고 알려 줍니다. 설정에서 다른 폴더를 고르면 됩니다. |

**그다음에는:**

- **녹음 시작과 정지**는 타원의 버튼이나 메뉴바의 파형 아이콘에서 합니다. 파형 아이콘을 눌러 연 메뉴는 바깥을 클릭하면 닫힙니다. 정지를 누르면 화면의 대화가 비워지고 마지막 문장까지 그날의 파일에 저장됩니다.
- **실시간 전사**는 타원의 두 번째 버튼으로 봅니다. 대화처럼 보입니다. 내 말은 오른쪽에 파란색으로, 상대의 말은 왼쪽에, 화자마다 다른 색으로 나옵니다.
- **저장된 대화**는 전사 창 상단의 파일명을 눌러 Finder에서 찾을 수 있습니다. 같은 곳에서 녹음 전부터 마이크와 시스템 오디오의 입력 레벨을 볼 수 있습니다.
- **음성 파일**도 전사 옆 `recordings/날짜/` 폴더에 `시각-me.m4a`(마이크), `시각-them.m4a`(통화 상대)로 저장됩니다. 한 시간에 약 22MB이고, 14일이 지난 날짜 폴더는 지워집니다. 남기고 싶은 파일은 다른 곳으로 옮기세요. 나중에 `Jeonsa --file 파일.m4a --languages ko-KR`로 다시 전사할 수 있고, 설정의 *Save audio recordings*로 끌 수 있습니다.
- **설정**은 메뉴바 아이콘이나 타원 오른쪽 클릭에서 엽니다. 언어, 통화 소리, 저장 폴더, 타원 표시 여부를 바꿉니다.
- **로그인 시 자동 실행**은 *Record automatically*가 켜져 있으면 함께 켜집니다. 그래서 Mac을 열자마자 녹음이 시작됩니다. 녹음 없이 앱만 열리게 하려면 *Record automatically*를 끄고 *Open Jeonsa when you log in*만 켜 두세요. Jeonsa가 응용 프로그램 폴더에 있어야 하는데, Homebrew로 설치했다면 이미 그곳에 있습니다.
- **종료**는 메뉴바 아이콘에서 합니다.

전사는 `transcripts/` 폴더에 하루 한 파일로 이렇게 쌓입니다.

```
## 14:10

[14:10:23] Me: 그러면 로그인은 다음 주로 미루자.
[14:10:31] Them: 네, 결제부터 끝내는 게 맞을 것 같아요.
```

---

## 🌐 언어

English · 한국어 · 日本語 · 中文（简体） · 中文（繁體） · 粵語 · Español · Français · Deutsch · Italiano · Português

한 번에 다섯 개까지 켤 수 있고, 처음에는 맥에 설정된 언어가 켜집니다. Apple 엔진은 언어마다 모델이 따로라서, Jeonsa는 켜 둔 언어를 모두 나란히 돌리고 문장마다 승자를 고릅니다. 영어, 한국어, 일본어, 중국어, 스페인어 합성 음성으로 잰 결과입니다.

| 상황 | 결과 |
|---|:-:|
| 한 언어로만 말함 | ✅ 다섯 언어 모두 정확 |
| 문장마다 언어를 바꿈, 사이에 쉼이 있음 | ✅ 언어를 맞게 고르고 정확 |
| 문장마다 언어를 바꿈, 0.5초 간격 | △ 언어는 맞게 고름. 한 문장에 앞뒤 언어 조각이 붙음 |
| 짧은 문장을 쉼 없이 바꿔 가며 말함 | ❌ 문장이 빠지거나 깨짐 |
| 한 문장 안에 다른 언어를 섞음 | ❌ 섞인 부분이 빠지거나 소리 나는 대로 적힘 |

<sub>✅ 됨 · △ 일부 됨 · ❌ 안 됨. 실제 화자가 아니라 합성 음성으로 잰 결과입니다. 실제로 쓰는 언어만 켜 두세요. 켠 언어가 적을수록 정확합니다.</sub>

---

## 🧱 구조

소리 입력 둘, 입력마다 전사 경로 하나, 파일 하나입니다. 모든 것이 내 맥의 앱 안에서 돕니다.

```mermaid
flowchart TB
    subgraph Mac["💻 내 맥 (모든 것이 여기에 머뭅니다)"]
        direction TB
        Mic["🎙️ 마이크<br/>AVAudioEngine · 통화 중 에코 제거"]
        Sys["🔊 시스템 소리<br/>Core Audio 프로세스 탭"]
        Call{"📞 다른 앱이<br/>마이크를 쓰고 있나?"}

        subgraph Pipeline["Transcriber (입력마다 하나)"]
            direction LR
            Gate["음량 게이트<br/>무음은 건너뜀"] --> Engine["SpeechAnalyzer<br/>언어마다 모델 하나"] --> Contest["Contest<br/>신뢰도 가장 높은 결과"]
        end

        Store[("📄 TranscriptStore<br/>transcripts/YYYY-MM-DD.md")]
        UI["💊 타원 · 메뉴바 · 설정"]

        Mic --> Pipeline
        Sys --> Call -- "예" --> Pipeline
        Pipeline -- "Me / Them 줄" --> Store
        UI -. "시작/정지 · 언어 · 폴더" .-> Pipeline
    end

    Store --> Assistant[["🤖 파일을 읽는 아무 도구<br/>Claude Code · 편집기 · grep"]]
```

- **무음은 전사 엔진에 가지 않습니다.** 음량 게이트가 말소리에 열리고 말이 끝난 1.5초 뒤에 닫힙니다. 열릴 때는 직전 0.5초를 함께 넘깁니다. 상시 켜 두는 앱이 가벼운 이유입니다.
- **시각은 무음을 건너뛰어도 밀리지 않습니다.** 버퍼마다 입력 타임라인에서의 위치가 붙어 있습니다.
- **상대 소리가 내 줄에 섞이지 않습니다.** 스피커로 통화하면 마이크에도 상대 목소리가 들어갑니다. 통화 소리를 받는 동안에는 macOS 에코 제거를 켜고, 상대 소리가 나는 동안에는 마이크 기준 음량을 올립니다.

---

## 📂 프로젝트 구성

```text
jeonsa/
├── Sources/Jeonsa/
│   ├── main.swift          # 진입점 · check.sh가 쓰는 `--file` 모드
│   ├── App.swift           # 타원 창, 메뉴바 아이콘, 창 관리, 잠금·잠자기
│   ├── Model.swift         # 설정, 전사 파일, 앱 상태
│   ├── Views.swift         # 타원, 전사 창, 설정 (SwiftUI)
│   ├── Capture.swift       # 마이크, 시스템 소리 탭, 통화 판별, 로그
│   └── Transcriber.swift   # 게이트, SpeechAnalyzer, 언어 선택
├── docs/images/            # README 이미지
├── Info.plist              # 번들 정보와 권한 안내 문구
├── Package.swift           # SwiftPM, 외부 의존성 없음
├── AppIcon.icns            # 앱 아이콘, icon.sh가 docs/images/icon.svg로 만든 것
├── build.sh                # build/Jeonsa.app 빌드와 서명
├── icon.sh                 # 로고를 바꾼 뒤 AppIcon.icns 다시 만들기
├── check.sh                # 전사 경로 전체 점검
└── README.md · README.ko.md · LICENSE
```

**동작 점검**

```sh
./check.sh
```

합성 음성을 실제 전사 경로에 흘려 넣어 내용, 시각, 언어 선택을 확인합니다. 1분쯤 걸리고 Yuna, Samantha, Kyoko, Tingting, Mónica 시스템 음성이 필요합니다. 마이크와 시스템 소리 캡처는 권한이 필요하므로 앱을 직접 실행해 확인해야 합니다.

진단 로그는 `~/Library/Logs/Jeonsa.log`에 남습니다. 캡처 상태와 CPU 사용량만 적고, **전사 내용은 적지 않습니다**.

---

## 📍 로드맵

**v0.1 목표:** 한 바퀴를 완성하는 것 — *켜 둔다 → 말한다 → AI에게 시간 범위를 물어 맞는 답을 받는다.*

- [x] 마이크와 시스템 소리 캡처, 온디바이스 전사
- [x] 통화 판별, 통화 중 에코 제거
- [x] 11개 언어, 다섯 개까지 동시에 켜고 자동 선택
- [x] 떠 있는 타원, 메뉴바 아이콘, 설정
- [x] 수동 녹음 정지, 잠금 때 자동 일시정지, 덮개를 닫으면 세션 종료, 녹음 중 잠자기 방지
- [ ] 오디오를 유예 기간 동안 보관하고, "이 대화 보관" 기능 넣기
- [ ] 전사를 대화 단위로 나누고 대화마다 제목 줄 붙이기
- [ ] 한 입력에 여러 사람이 섞였을 때 화자 구분하기
- [ ] 폴더에 안내 파일을 써서, 설명하지 않아도 AI가 구조를 알게 하기
- [x] 로그인 시 자동 실행
- [ ] 일시정지 전역 단축키

<details>
<summary><strong>그 뒤</strong></summary>

- 보관된 오디오를 다국어 모델로 한 번 더 전사해, 언어가 섞인 문장 바로잡기
- 만화 속 고양이가 화면을 돌아다니다가 내가 말하면 달리기
- 화면 문구 현지화

</details>

---

## 🤝 기여하기

**오류 제보와 수정은 언제나 환영합니다.** README의 오타, 어색한 번역, 앱이 멈추는 문제처럼 작은 것도 괜찮습니다. 이슈를 열거나 바로 풀 리퀘스트를 보내 주세요. 시작하기 좋은 일: 본인이 쓰는 언어로 실제 말소리 시험하기, "다른 앱이 마이크를 쓰는 중"보다 똑똑한 통화 판별 만들기, 로드맵의 항목들.

풀 리퀘스트를 열기 전에 `./check.sh`를 돌리고, 손으로 무엇을 시험했는지 적어 주세요. 캡처는 자동으로 점검할 수 없습니다.

### 소스에서 빌드

macOS 26 이상과 Xcode Command Line Tools(`xcode-select --install`)가 필요합니다. Apple Silicon Mac에서 시험했습니다.

```sh
git clone https://github.com/Corados/jeonsa.git
cd jeonsa
./build.sh
open build/Jeonsa.app
```

> `build.sh`는 Apple Development 인증서가 있으면 그것으로 서명합니다. 없으면 임시 서명을 쓰는데, 이 경우 다시 빌드할 때마다 macOS가 권한을 새로 물을 수 있습니다.

**릴리스 패키지 만들기.** Apple Silicon Mac에 Developer ID Application 서명 인증서를 설치하고 [notarytool 키체인 프로필](https://developer.apple.com/documentation/security/customizing-the-notarization-workflow)을 설정하세요. 먼저 `Info.plist`의 `CFBundleShortVersionString`과 `CFBundleVersion`을 올리세요. 설치된 앱은 `CFBundleVersion`이 더 높을 때만 업데이트합니다. `./package-release.sh "Developer ID Application: NAME (TEAMID)" PROFILE`을 실행하면 키체인의 Sparkle 키로 업데이트에 서명합니다(`.build/artifacts/sparkle/Sparkle/bin/generate_keys -x FILE`로 백업하세요. 키를 잃으면 이후 업데이트를 낼 수 없습니다). 성공하면 `v`와 버전을 붙인 태그로 GitHub Release를 만들고 `build/Jeonsa-macOS-arm64.zip`과 `build/appcast.xml`을 함께 첨부하세요. 설치된 앱이 알아서 받아 갑니다. 그다음 [`Casks/jeonsa.rb`](https://github.com/Corados/homebrew-tap/blob/main/Casks/jeonsa.rb)의 `version`과 `sha256`을 바꿔야 Homebrew가 새 빌드를 설치합니다.

---

## ❓ 자주 묻는 질문

<details>
<summary><strong>맥 밖으로 나가는 것이 있나요?</strong></summary>

오디오도 글도 나가지 않습니다. Jeonsa에는 서버, 계정, 사용 통계, 오류 수집이 없고, 앱이 하는 네트워크 요청은 업데이트 확인 하나뿐입니다. GitHub에서 릴리스 목록을 내려받을 뿐, 사용자나 전사 내용에 관한 것은 아무것도 보내지 않습니다. 설정에서 *Update automatically*를 끄면 이것도 멈춥니다. 다른 예외는 macOS의 몫입니다. 어떤 언어를 처음 쓸 때 시스템이 Apple의 음성 모델을 내려받습니다.
</details>

<details>
<summary><strong>배터리를 많이 쓰나요?</strong></summary>

가볍습니다. M5 Pro 맥북 프로 한 대에서 잰 값이고, CPU 코어 하나를 기준으로 앱과 전사를 맡는 macOS 음성 엔진을 합친 수치입니다.

| 상태 | CPU |
|---|:-:|
| 켜져서 기다리는 중 (시작 전) | 0.1% 미만 |
| 녹음 중, 아무도 말하지 않음 | 약 0.5% |
| 누가 말하는 중, 언어 1개 켬 | 약 1.3% |
| 누가 말하는 중, 언어 2개 켬 | 약 3% |
| 누가 말하는 중, 언어 5개 켬 | 약 12% |
| 통화 중 에코 제거가 켜졌을 때 | 약 13% 추가 |

무음은 전사 엔진에 가지 않아서 거의 비용이 들지 않습니다. 가장 많이 쓰는 것은 여러 언어를 켜 둔 경우와 통화 중 에코 제거이므로, 실제로 쓰는 언어만 켜 두세요. 표는 CPU 사용률을 측정한 값으로, GPU와 Neural Engine이 하는 일은 빠져 있습니다.

별도 시험에서는 전원 어댑터를 연결하고 Jeonsa와 음성 파일 전사를 함께 켠 구간과 둘 다 끈 구간의 시스템 전체 소비전력을 비교했습니다. 회차별 편차가 커서 실제 대화 한 시간당 배터리 감소율은 아직 확인하지 못했습니다.
</details>

<details>
<summary><strong>사람들을 녹음해도 되나요?</strong></summary>

지역에 따라 다릅니다. 내가 참여한 대화는 녹음해도 되는 곳이 있고, 모두의 동의가 필요한 곳이 있습니다. 사는 곳의 규칙을 확인하고, 알려야 할 때는 알리세요. Jeonsa는 화면이 잠기면 멈춰서, 내가 떠난 자리를 녹음하지 않습니다.
</details>

<details>
<summary><strong>왜 요약 기능이 없나요?</strong></summary>

요약을 내장하면 API 키와 분당 비용이 따라오고, 모든 대화에 똑같은 질문 하나만 던지게 됩니다. 일반 파일로 두면 필요한 것을, 나중에, 이미 쓰는 AI로 물어볼 수 있습니다.
</details>

<details>
<summary><strong>한 문장에 두 언어를 섞어 말하는데 되나요?</strong></summary>

잘 안 됩니다. 언어마다 모델이 따로라서, 다른 언어의 단어는 빠지거나 틀리게 적힙니다. 문장 사이에 짧게 쉬면서 언어를 바꾸는 것은 됩니다. 다국어 모델로 한 번 더 전사하는 방식이 로드맵에 있습니다.
</details>

<details>
<summary><strong>대면 회의에서는 누가 “Me”인가요?</strong></summary>

마이크에 들리는 모든 사람입니다. Jeonsa는 목소리가 아니라 소리가 들어온 곳으로 구분합니다. 마이크는 `Me`, 통화 소리는 `Them`입니다. 그래서 한 방에 있으면 지금은 모두의 말이 `Me`로 적힙니다. 한 말과 시각은 빠짐없이 남고, 화자를 구분하는 기능은 로드맵에 있습니다.
</details>

<details>
<summary><strong>음악이나 영상 소리도 전사되나요?</strong></summary>

기본으로는 아닙니다. 시스템 소리는 다른 앱이 마이크를 쓰는 동안에만 전사합니다. 통화 소리를 "Always"로 두면 맥에서 나는 모든 소리가 전사됩니다.
</details>

---

## 📄 라이선스

[MIT](LICENSE) — 어떤 목적으로든 쓰고, 고치고, 공유할 수 있습니다. 라이선스 고지만 남겨 주세요.

<p align="center">
  <sub>말하면서 생각하는 사람들을 위해 만들었습니다. ⭐ 무언가를 대신 기억해 줬다면 Star를 눌러 주세요.</sub>
</p>

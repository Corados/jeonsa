#!/bin/zsh
# Checks the transcription path by feeding it synthesized speech: content, timing and language selection.
# Takes about a minute. Needs the Yuna, Samantha, Kyoko, Tingting and Mónica system voices.
# Microphone and system audio capture need permissions and are not covered here; run the app to check those.
set -euo pipefail
cd "$(dirname "$0")"
bin=build/Jeonsa.app/Contents/MacOS/Jeonsa
tmp=$(mktemp -d)
trap 'rm -rf "$tmp"' EXIT
fail() { echo "FAILED: $1"; exit 1 }

echo "1) Korean, with the timestamp after 8 seconds of silence"
say -v Yuna -o "$tmp/ko.aiff" "그러면 로그인 기능은 다음 주로 미루고 이번 주에는 결제부터 끝내자. [[slnc 8000]] 네, 알겠습니다. 금요일까지 테스트를 마치고 배포하겠습니다."
out=$($bin --file "$tmp/ko.aiff" --languages ko-KR)
echo "$out"
echo "$out" | grep -q "결제부터 끝내자" || fail "the first sentence was not transcribed"
second=$(echo "$out" | grep "배포하겠습니다" | sed -E 's/^\[\+([0-9.]+)s\].*/\1/')
[[ -n "$second" ]] || fail "the second sentence was not transcribed"
# It should start about 4 s of speech plus 8 s of silence in: skipping silence must not shift the timeline.
(( second > 10 && second < 15 )) || fail "the second sentence is stamped ${second}s (expected 10–15s)"

echo "2) Silence only: ending a transcriber that never heard speech must not hang"
python3 -c "
import wave
w = wave.open('$tmp/silence.wav', 'wb'); w.setnchannels(1); w.setsampwidth(2); w.setframerate(16000)
w.writeframes(b'\\0\\0' * 16000 * 3); w.close()"
$bin --file "$tmp/silence.wav" --languages ko-KR & pid=$!
for i in {1..20}; do kill -0 $pid 2>/dev/null || break; sleep 1; done
if kill -0 $pid 2>/dev/null; then kill $pid; fail "did not finish after silence-only input"; fi

echo "3) Five languages on at once, a different language each sentence"
# One sentence per language, each in its own voice, joined into one file with 3 s of silence after each.
python3 - "$tmp" <<'PY'
import subprocess, sys, wave
tmp = sys.argv[1]
sentences = [("Yuna", "이번 주에는 결제 기능부터 끝내겠습니다."), ("Samantha", "I will send the test results by Friday."),
             ("Kyoko", "来週の会議は木曜日の午後に変更します。"), ("Tingting", "请在星期三之前把资料发给大家。"),
             ("Mónica", "Por favor, compartan los documentos antes del miércoles.")]
out = wave.open(f"{tmp}/all.wav", "wb"); out.setnchannels(1); out.setsampwidth(2); out.setframerate(22050)
for voice, text in sentences:
    subprocess.run(["say", "-v", voice, "-o", f"{tmp}/part.aiff", text], check=True)
    subprocess.run(["afconvert", "-f", "WAVE", "-d", "LEI16@22050", "-c", "1", f"{tmp}/part.aiff", f"{tmp}/part.wav"], check=True)
    part = wave.open(f"{tmp}/part.wav"); out.writeframes(part.readframes(part.getnframes())); part.close()
    out.writeframes(b"\0\0" * 22050 * 3)
out.close()
PY
out=$($bin --realtime --file "$tmp/all.wav" --languages ko-KR,en-US,ja-JP,zh-CN,es-ES)
echo "$out"
for want in "ko-KR.*결제" "en-US.*Friday" "ja-JP.*会議" "zh-CN.*资料" "es-ES.*documentos"; do
    echo "$out" | grep -qE "$want" || fail "expected line is missing: $want"
done
(( $(echo "$out" | wc -l) == 5 )) || fail "expected exactly 5 lines (a wrong-language result leaked in, or a sentence was dropped)"

echo "4) Stop clears the live conversation and saves the final words before the next session"
say -v Yuna -o "$tmp/them.aiff" "다음 회의는 목요일입니다."
swiftc -target "$(uname -m)-apple-macos26.0" Sources/Jeonsa/{Model,Transcriber}.swift Tests/SessionCheck.swift -o "$tmp/session-check"
"$tmp/session-check" "$tmp/notes" "$tmp/ko.aiff" "$tmp/them.aiff"
echo "PASSED"

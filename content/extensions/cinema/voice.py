"""Optional regeneration of the authored dry voice stem. Entirely offline."""

import argparse
import hashlib
import json
from pathlib import Path
import subprocess
import wave

import numpy as np
import sherpa_onnx as so

from lesson import TARGET, cues

SPEAKER = 5
PACE = .96


def synthesizer(folder, cache):
    # Prefer the standard lesson reading nǎ ge over colloquial něi gè.
    # Fix tone sandhi in a few specific short phrases for early readers.
    lexicon = dict(
        line.split(" ", 1) for line in (folder / "lexicon-zh.txt").read_text(encoding="utf-8").splitlines()
        if " " in line and "❓" not in line
    )
    for phrase, head in {
        "哪个": lexicon["哪"], "一格": "ㄧ 4", "一盏": "ㄧ 4", "一步": "ㄧ 2",
        "不算": "ㄅ ㄨ 2", "一样": "ㄧ 2",
    }.items():
        lexicon[phrase] = head + " " + lexicon[phrase[1]]
    amended = cache / "mandarin.txt"
    amended.write_text("".join(f"{w} {r}\n" for w, r in lexicon.items()), encoding="utf-8")
    model = so.OfflineTtsKokoroModelConfig(
        model=str(folder / "model.onnx"),
        voices=str(folder / "voices.bin"),
        lexicon=str(amended.resolve()),
        tokens=str(folder / "tokens.txt"),
        dict_dir=str(folder / "dict"),
        data_dir=str(folder / "espeak-ng-data"),
        lang="zh",
    )
    return so.OfflineTts(so.OfflineTtsConfig(
        model=so.OfflineTtsModelConfig(kokoro=model, num_threads=2),
    ))


def trim(samples, rate):
    # Keep room around initial consonants and the last syllable.
    active = np.flatnonzero(np.abs(samples) > .003)
    if not len(active):
        raise ValueError("No audible speech")
    return samples[max(0, active[0] - rate // 12):active[-1] + rate // 9]


def utterance(tts, line, span, cache):
    name = hashlib.sha256(line.encode()).hexdigest()[:16]
    path = cache / f"{name}.npy"
    rate = tts.sample_rate
    if not path.exists():
        sample = tts.generate(line, sid=SPEAKER, speed=PACE)
        audio = trim(np.asarray(sample.samples, dtype=np.float32), rate)
        np.save(path, audio)
    audio = np.load(path, allow_pickle=False)
    # Fit the authored animation beats without changing the voice pitch.
    ratio = len(audio) / rate / (span - .30)
    speed = min(1.45, max(.83, ratio))
    cmd = ["ffmpeg", "-v", "error", "-threads", "1", "-f", "f32le", "-ar", str(rate),
           "-ac", "1", "-i", "-", "-filter_threads", "1", "-af", f"atempo={speed}",
           "-f", "f32le", "-"]
    voice = np.frombuffer(subprocess.check_output(cmd, input=audio.tobytes()), dtype="<f4").copy()
    if len(voice) > (span - .10) * rate:
        raise ValueError(f"Allow more time for {line!r}")
    rms = np.sqrt(np.mean(voice * voice))
    voice *= min(.94 / np.max(np.abs(voice)), .11 / rms)
    ramp = np.linspace(0, 1, rate // 100)
    voice[:len(ramp)] *= ramp
    voice[-len(ramp):] *= ramp[::-1]
    return voice


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--model", required=True, type=Path)
    parser.add_argument("--out", required=True, type=Path)
    args = parser.parse_args()
    cache = args.out / f"kokoro-{SPEAKER}-{PACE}"
    cache.mkdir(exist_ok=True, parents=True)
    tts = synthesizer(args.model.resolve(), cache)
    rate = tts.sample_rate
    track = np.zeros(rate * TARGET, dtype=np.float32)
    for start, end, line in cues():
        segment = utterance(tts, line, end - start, cache)
        head = round((start + .065) * rate)
        track[head:head + len(segment)] = segment
        print(f"{start:5.1f} {len(segment) / rate:4.2f}s / {end - start:3.1f}s  {line}", flush=True)
    raw = args.out / "narration.wav"
    with wave.open(str(raw), "wb") as out:
        out.setnchannels(1)
        out.setsampwidth(2)
        out.setframerate(rate)
        out.writeframes((track * 32767).astype("<i2").tobytes())

    params = ["ffmpeg", "-y", "-hide_banner", "-threads", "1", "-filter_threads", "1",
              "-i", str(raw), "-af"]
    norm = "loudnorm=I=-16:TP=-2:LRA=8"
    log = subprocess.run(params + [norm + ":print_format=json", "-f", "null", "-"],
                         capture_output=True, text=True, check=True).stderr
    stats = json.loads(log[log.rindex("{"):log.rindex("}")+1])
    for meter in ("I", "TP", "LRA", "thresh"):
        norm += f":measured_{meter}={stats['input_' + meter.lower()]}"
    norm += f":offset={stats['target_offset']}:linear=true"
    subprocess.run(params + [norm, "-v", "error", "-ar", "24000", "-sample_fmt", "s16",
                             "-c:a", "flac", str(args.out / "narration.flac")], check=True)


if __name__ == "__main__":
    main()

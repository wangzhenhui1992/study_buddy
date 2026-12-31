"""Acceptance checks for the actual encoded files and the published SBP."""

from array import array
from hashlib import sha256
import json
import re
import subprocess
from zipfile import ZipFile

from PIL import Image, ImageChops, ImageStat

from film import KEYFRAMES, QUESTION_START, subtitles
from lesson import CAPTIONS, FPS, MOVIE, SCENES, TARGET, cues, documents, scene_end
from stage import frame


def require(condition, detail):
    if not condition:
        raise ValueError(detail)


def probe(path, *args):
    output = subprocess.check_output([
        "ffprobe", "-v", "error", "-threads", "2", "-of", "json", *args, path,
    ])
    return json.loads(output)


def audio_check(path):
    report = subprocess.run([
        "ffmpeg", "-hide_banner", "-nostdin", "-threads", "2", "-filter_threads", "1",
        "-i", path, "-map", "0:a:0", "-af", "ebur128=peak=true", "-f", "null", "-",
    ], capture_output=True, text=True, check=True).stderr
    summary = report[report.rindex("Summary:"):]
    power = float(re.search(r"\bI:\s+([-\d.]+) LUFS", summary)[1])
    peak = float(re.search(r"Peak:\s+([-\d.]+) dBFS", summary)[1])
    require(-17 <= power <= -15 and peak <= -.5, f"AAC loudness {power}, peak {peak}")

    rate = 8000
    voice = array("h")
    voice.frombytes(subprocess.check_output([
        "ffmpeg", "-v", "error", "-nostdin", "-threads", "2", "-filter_threads", "1",
        "-i", path, "-map", "0:a:0", "-ar", str(rate), "-ac", "1", "-f", "s16le", "-",
    ]))
    for start, end, line in cues():
        samples = voice[round(rate*start):round(rate*end)]
        active = [i for i, v in enumerate(samples) if abs(v) > 500]
        require(active and active[0] < .5*rate and active[-1] > .36*len(samples),
                f"Missing or late narration at {start}s {line}")
    return power, peak


def compare_motion(path):
    # Decode the entire stream, then compare actual poses and captions against
    # selected frames at the jump apexes, landings and every scene boundary.
    seconds = [*KEYFRAMES, 13, 26, 38.625, 39.5, 46, 57.125, 61, 69.875, 77.5, 82, 98.5]
    indices = sorted(round(t*FPS) for t in seconds)
    select = "+".join(f"eq(n\\,{n})" for n in indices)
    frames = subprocess.check_output([
        "ffmpeg", "-v", "error", "-nostdin", "-xerror", "-threads", "2", "-filter_threads", "1",
        "-i", path, "-map", "0:v:0", "-vf", f"select={select},scale=320:180",
        "-fps_mode", "passthrough", "-pix_fmt", "rgb24", "-threads", "1", "-f", "rawvideo", "-",
    ])
    shape = (320, 180)
    size = 3*shape[0]*shape[1]
    require(len(frames) == size*len(indices), "Missing decoded frames")
    for i, n in enumerate(indices):
        actual = Image.frombytes("RGB", shape, frames[i*size:(i+1)*size])
        expected = frame(n / FPS).resize(shape, Image.Resampling.LANCZOS)
        error = ImageStat.Stat(ImageChops.difference(actual, expected)).mean
        require(max(error) < 5, f"Motion or timing mismatch at frame {n}, RGB errors {error}")
    return len(indices)


def verify_movie(path):
    data = probe(path, "-show_streams", "-show_format")
    video, audio = data["streams"]
    length = float(data["format"]["duration"])
    require(abs(length-TARGET) < .03, f"Unexpected duration {length}")
    require(video["codec_name"] == "h264" and video["profile"] in {"Main", "Baseline"}
            and video["pix_fmt"] == "yuv420p" and video["width"] == 1280 and video["height"] == 720
            and video["avg_frame_rate"] == f"{FPS}/1" and int(video["nb_frames"]) == FPS*TARGET,
            "Incompatible video stream")
    require(audio["codec_name"] == "aac" and audio["profile"] == "LC" and audio["channels"] == 1
            and int(audio["sample_rate"]) == 48000 and 96000 <= int(audio["bit_rate"]) <= 128000
            and abs(float(audio["duration"])-TARGET) < .03,
            "Incompatible audio stream")
    raw = path.read_bytes()
    require(len(raw) <= 12_000_000 and raw.index(b"moov") < raw.index(b"mdat"),
            "MP4 too large or missing fast start")
    keys = probe(path, "-select_streams", "v:0", "-skip_frame", "nokey",
                 "-show_entries", "frame=best_effort_timestamp_time")
    key_times = {float(item["best_effort_timestamp_time"]) for item in keys["frames"]}
    require(set(KEYFRAMES) <= key_times, f"Missing scene keyframes {set(KEYFRAMES)-key_times}")
    power, peak = audio_check(path)
    poses = compare_motion(path)
    print(f"MP4 PASS  {length:g}s  H.264 {video['profile']} yuv420p 1280x720 {FPS}fps  "
          f"AAC-LC mono {audio['sample_rate']}Hz  {power} LUFS  {peak} dBTP  {len(raw)} bytes")
    print(f"Scene keys {KEYFRAMES}  {len(key_times)} total  {poses} decoded poses matched")


def verify_pages(pack):
    audio = pack / "assets/audio"
    pages = {f"sc{i+1:02d}": scene_end(i)-lines[0][0] for i, (_, _, _, lines, _, _) in enumerate(SCENES)}
    pause = next(scene for scene in SCENES if scene[0] == "pause_check")
    pages["prompt"] = pause[3][0][0]-QUESTION_START
    for key, duration in pages.items():
        track, = probe(audio / f"u89_{key}.mp3", "-show_streams")["streams"]
        require(track["codec_name"] == "mp3" and int(track["sample_rate"]) == 24000
                and int(track["bit_rate"]) == 64000 and track["channels"] == 1
                and abs(float(track["duration"])-duration) <= .1, f"Invalid voice page {key}")


def verify(pack, archive, web):
    content = documents(True, web)
    for name, expected in content.items():
        require(json.loads((pack / name).read_text(encoding="utf-8")) == expected,
                f"Lesson has changed, rebuild {name}")
    refs = set(re.findall(r'"(assets/[^"]+)"', json.dumps(content)))
    if web:
        refs.remove(MOVIE)  # Required planned output path in storyboard_ready.
    files = {p.relative_to(pack).as_posix() for p in pack.rglob("*") if p.is_file()}
    expected_files = set(content) | refs
    require(files == expected_files, f"Unexpected or missing files {files ^ expected_files}")
    with ZipFile(archive) as sbp:
        require(sorted(sbp.namelist()) == sorted(files | {"sbp.checksums.json"}), "SBP inventory mismatch")
        for name in files:
            require(sbp.read(name) == (pack / name).read_bytes(), f"Stale archive member {name}")
    for image in pack.rglob("*.webp"):
        with Image.open(image) as picture:
            picture.load()
            require(picture.format == "WEBP", f"Unreadable image {image}")
    require((pack / CAPTIONS).read_bytes() == subtitles().encode("utf-8"), "Caption text/timing mismatch")
    size = sum((pack / name).stat().st_size for name in files)
    if web:
        require(max(size, archive.stat().st_size) <= 700*1024, f"Web edition too large {size}")
    else:
        verify_pages(pack)
        verify_movie(pack / MOVIE)
    raw = archive.read_bytes()
    edition = "Web" if web else "Android"
    print(f"{edition} PASS  {len(files)} files  {size} bytes installed  "
          f"{len(list(cues()))} timed captions  {len(raw)} bytes SBP  SHA-256 {sha256(raw).hexdigest()}")

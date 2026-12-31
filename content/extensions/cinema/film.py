"""Render entirely local motion, stills, audio and timed captions for the pack."""

from pathlib import Path
import subprocess

from PIL import Image

from cutouts import HEIGHT, WIDTH, Paper, glint, lantern, paste
from lesson import CAPTIONS, FPS, MOVIE, POSTER, SCENES, TARGET, cues, scene_end
from stage import frame, practice

STEM = Path(__file__).with_name("narration.flac")
QUESTION_START = 64
KEYFRAMES = sorted({QUESTION_START, *(lines[0][0] for _, _, _, lines, _, _ in SCENES)})


def timestamp(seconds):
    minutes, ms = divmod(round(seconds * 1000), 60_000)
    return f"00:{minutes:02}:{ms // 1000:02}.{ms % 1000:03}"


def subtitles():
    return "WEBVTT\n\n" + "".join(
        f"{timestamp(start)} --> {timestamp(end)}\n{text}\n\n"
        for start, end, text in cues()
    )


def badge():
    p = Paper((200, 200))
    p.oval(100, 100, 96, 96, "#226264", "#713f31", 6)
    p.oval(100, 100, 90, 90, "#226264", "#fbe3af", 6)
    icon = p.finish()
    paste(icon, lantern(117), 100, 101)
    for x, y in ((55, 54), (145, 54), (60, 149), (140, 149)):
        paste(icon, glint(10), x, y)
    return icon


def draw_stills(pack, web=False):
    images = pack / "assets/images"
    images.mkdir(exist_ok=True, parents=True)

    def page(key, image):
        if web and image.width > 1024:
            image = image.resize((1024, round(image.height*.8)), Image.Resampling.LANCZOS)
        image.save(images / f"u89_{key}.webp", quality=81 if web else 87, method=5)

    for i, scene in enumerate(SCENES, 1):
        page(f"sc{i:02d}", frame(scene[4]))
    frame(13).resize((768, 432), Image.Resampling.LANCZOS).save(pack / POSTER, quality=90)
    page("lamp", badge())
    page("start", frame(33))
    for num, params in {1: (7, -1), 2: (3, 1), 3: (6, -1), 4: (6, 1), 6: (4, 1, 7)}.items():
        page(f"q{num}", practice(*params))


def audio_pages(pack):
    audio = pack / "assets/audio"
    audio.mkdir(exist_ok=True, parents=True)

    def extract(name, start, end):
        subprocess.run([
            "ffmpeg", "-v", "error", "-nostdin", "-y", "-threads", "1", "-filter_threads", "1",
            "-ss", str(start), "-i", STEM, "-t", str(end-start),
            "-c:a", "libmp3lame", "-b:a", "64k", "-ar", "24000", "-ac", "1",
            "-threads", "1", "-map_metadata", "-1", audio / f"u89_{name}.mp3",
        ], check=True)

    for i, (_, _, _, lines, _, _) in enumerate(SCENES):
        extract(f"sc{i+1:02d}", lines[0][0], scene_end(i))
    pause = next(item for item in SCENES if item[0] == "pause_check")
    extract("prompt", QUESTION_START, pause[3][0][0])


def encode(movie):
    movie.parent.mkdir(exist_ok=True, parents=True)
    # A single raw frame stream keeps the disk footprint bounded. Fixed GOP
    # anchors include every scene, the question, and the answer reveal point.
    command = [
        "ffmpeg", "-hide_banner", "-loglevel", "error", "-y", "-threads", "2", "-filter_threads", "1",
        "-f", "rawvideo", "-pix_fmt", "rgb24", "-s:v", f"{WIDTH}x{HEIGHT}", "-r", str(FPS),
        "-i", "pipe:0", "-i", STEM, "-map", "0:v:0", "-map", "1:a:0",
        "-c:v", "libx264", "-profile:v", "main", "-level:v", "3.1", "-pix_fmt", "yuv420p",
        "-preset", "medium", "-crf", "21", "-tune", "animation", "-threads:v", "2",
        "-g", str(FPS*3), "-force_key_frames", ",".join(map(str, KEYFRAMES)),
        "-c:a", "aac", "-profile:a", "aac_low", "-ar", "48000", "-ac", "1",
        "-b:a", "128k", "-threads:a", "1", "-map_metadata", "-1", "-movflags", "+faststart", movie,
    ]
    with subprocess.Popen(command, stdin=subprocess.PIPE) as encoder:
        for n in range(TARGET*FPS):
            if n % (10*FPS) == 0:
                print(f"Rendering {n // FPS}/{TARGET}s", flush=True)
            encoder.stdin.write(frame(n / FPS).tobytes())
        encoder.stdin.close()
        status = encoder.wait()
        if status:
            raise subprocess.CalledProcessError(status, command)


def render(pack, web=False):
    captions = pack / CAPTIONS
    captions.parent.mkdir(exist_ok=True, parents=True)
    captions.write_text(subtitles(), encoding="utf-8")
    draw_stills(pack, web)
    if not web:
        audio_pages(pack)
        encode(pack / MOVIE)

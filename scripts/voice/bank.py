"""Build or verify a local, indexed bank of short Ogg Opus recordings."""

import argparse
import hashlib
import io
import math
import multiprocessing as mp
import os
from pathlib import Path
import re
import struct

from catalog import ASSETS, collect
from pronounce import prepare
from render import clip_path, english_only, render_key

# All integers are little-endian. Mirrored in BundledVoiceBank.
HEADER = struct.Struct('<4sI32s')
ENTRY = struct.Struct('<32sIII16s')
MAGIC = b'SBV1'
MAX_CLIP = 128 * 1024
MAX_PART = 2 * 1024 * 1024
RATE = 6400
MIXED_RATE = 8400
EN_RATE = 12000


def digest(data):
    return hashlib.sha256(data).digest()


def requests(clips):
    """Keys bind exact scripts to shared, normalized readings."""
    aliases = {}
    for script, cue in clips.items():
        line = prepare(cue.text)
        key = render_key(line, cue.speed)
        aliases.setdefault(key, []).append(script.key)
    return dict(sorted(aliases.items()))


def build_index(entries):
    keys = sorted(entries)
    body = b''.join(ENTRY.pack(key, *entries[key]) for key in keys)
    return HEADER.pack(MAGIC, len(keys), digest(body)) + body


def read_index(data):
    magic, count, checksum = HEADER.unpack_from(data)
    body = memoryview(data)[HEADER.size:]
    if (magic != MAGIC or not 0 < count <= 100000 or
            len(body) != count * ENTRY.size or checksum != digest(body)):
        raise ValueError('Invalid voice index')
    entries = {}
    last = None
    for key, part, offset, length, code in ENTRY.iter_unpack(body):
        if (last is not None and last >= key or part > 255 or
                not 0 < length <= MAX_CLIP or offset + length > MAX_PART):
            raise ValueError('Invalid voice entry')
        entries[key] = (part, offset, length, code)
        last = key
    return entries


def encode(job):
    import av
    key, path, rate = job
    if not path.is_file():
        raise FileNotFoundError(f'Render the missing recording {key} first')
    raw = io.BytesIO()
    options = {'page_duration': '10000000', 'fflags': '+bitexact'}
    with av.open(path) as source, av.open(raw, 'w', 'ogg', options=options) as out:
        stream = out.add_stream('libopus', rate=16000)
        stream.layout = 'mono'
        stream.bit_rate = rate
        stream.codec_context.format = 's16'
        stream.codec_context.flags |= av.codec.context.Flags.bitexact
        stream.codec_context.options = {
            'application': 'voip', 'vbr': 'off', 'frame_duration': '60',
        }
        for frame in source.decode(audio=0):
            out.mux(stream.encode(frame))
        out.mux(stream.encode(None))
    return key, raw.getvalue()


def measure(job):
    """Decode all packets, check mono, duration, finite samples and speech energy."""
    import av
    import numpy as np
    key, data = job
    with av.open(io.BytesIO(data)) as src:
        stream = src.streams.audio[0]
        if len(src.streams) != 1 or stream.name != 'opus' or stream.channels != 1:
            raise ValueError(f'Unexpected audio format for {key}')
        # Use the reference decoder directly. FFmpeg's native resampler can
        # trim the last few samples twice for end padding below its delay.
        # Match the final granule position exactly, including pre-skip.
        decoder = av.CodecContext.create('libopus', 'r')
        decoder.extradata = stream.codec_context.extradata
        decoder.sample_rate = stream.rate
        decoder.layout = stream.layout
        decoder.open()
        chunks, end = [], None
        for packet in src.demux(stream):
            if packet.size:
                if packet.pts is None or packet.duration <= 0 or (
                        end is not None and packet.pts != end):
                    raise ValueError(f'Gap or overlap in recording {key}')
                end = packet.pts + packet.duration
            chunks.extend(f.to_ndarray().ravel() for f in decoder.decode(packet))
        if not chunks or end is None:
            raise ValueError(f'No decoded sound for {key}')
        pcm = np.concatenate(chunks)
        if end * stream.time_base * stream.rate != len(pcm):
            raise ValueError(f'Incomplete recording {key}')
        if pcm.dtype == np.int16:
            pcm = pcm.astype(np.float32) / 32768
        seconds = len(pcm) / stream.rate
    if not .15 <= seconds < 55.1 or not np.isfinite(pcm).all():
        raise ValueError(f'Unexpected samples for {key}')
    rms = float(np.sqrt(np.mean(pcm ** 2)))
    if not .004 < rms < .32:
        raise ValueError(f'Check recording level of {key}: {rms}')
    return seconds, 20 * math.log10(rms)


def write_bank(out, aliases, encoded):
    """Require each recording exactly once, in normalized digest order."""
    entries = {}
    parts = {}
    out.mkdir(parents=True, exist_ok=True)
    if any(out.iterdir()):
        raise ValueError('Choose an empty folder to avoid mixing banks')
    for expected, (key, data) in zip(aliases, encoded, strict=True):
        if (expected != key or not 0 < len(data) <= MAX_CLIP or
                not data.startswith(b'OggS') or b'OpusHead' not in data[:64]):
            raise ValueError(f'Unexpected clip {expected}')
        part = int(key[:2], 16)
        path = out / f'{part:02x}.bin'
        start = parts.get(part, 0)
        parts[part] = start + len(data)
        if parts[part] > MAX_PART:
            raise ValueError('Oversized voice bank part')
        with path.open('ab') as f:
            f.write(data)
        for request in aliases[key]:
            if request in entries:
                raise ValueError('Duplicate request')
            entries[request] = (part, start, len(data), digest(data)[:16])
    (out / 'index.bin').write_bytes(build_index(entries))


def recordings(directory, aliases):
    """Reconstruct the expected order and catch swapped or unreferenced data."""
    index = read_index((directory / 'index.bin').read_bytes())
    present = {p.name for p in directory.iterdir()}
    if present != {'index.bin'} | {key[:2] + '.bin' for key in aliases}:
        raise ValueError('Missing or extraneous voice bank files')
    current, start, payload = None, 0, b''
    for key, lookups in aliases.items():
        part = int(key[:2], 16)
        if current != part:
            if start != len(payload):
                raise ValueError('Trailing audio')
            current, start = part, 0
            payload = (directory / f'{part:02x}.bin').read_bytes()
        entry = index[lookups[0]]
        _, _, length, expected = entry
        clip = payload[start:start + length]
        if (entry[:2] != (part, start) or length != len(clip) or
                not clip.startswith(b'OggS') or b'OpusHead' not in clip[:64] or
                expected != digest(clip)[:16]):
            raise ValueError(f'Bad recording {key}')
        for request in lookups:
            if index.pop(request) != entry:
                raise ValueError(f'Wrong alias {key}')
        start += length
        yield key, clip
    if start != len(payload) or index:
        raise ValueError('Unreferenced data')


def plan(clips, cache):
    rates = {}
    for cue in set(clips.values()):
        text = prepare(cue.text)
        key = render_key(text, cue.speed)
        if english_only(text):
            rates[key] = EN_RATE
        elif re.search('[A-Za-z龘靐齉]', text):
            rates[key] = MIXED_RATE
        else:
            rates[key] = RATE
    return [(k, clip_path(cache, k), rates[k]) for k in sorted(rates)]


def verify(out, aliases, pool=None):
    clips = recordings(out, aliases)
    if pool:
        levels, total = [], 0.
        for duration, level in pool.imap(measure, clips, chunksize=8):
            total += duration
            levels.append(level)
        print(f'Decoded {len(levels)} recordings, {total:.1f} s, '
              f'RMS {min(levels):.1f} to {max(levels):.1f} dBFS')
    else:
        for _ in clips:
            pass
    size = sum(p.stat().st_size for p in out.iterdir())
    count = sum(map(len, aliases.values()))
    print(f'PASS: {count} exact lookups, {len(aliases)} recordings, {size} bytes')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    action = parser.add_mutually_exclusive_group(required=True)
    action.add_argument('--build', type=Path, metavar='MASTER_CACHE')
    action.add_argument('--check', action='store_true')
    parser.add_argument('--out', type=Path, default=ASSETS / 'voice')
    parser.add_argument('--decode', action='store_true', help='Also decode all recordings')
    parser.add_argument('--workers', type=int, default=2)
    args = parser.parse_args()
    os.environ['OPENBLAS_NUM_THREADS'] = '1'
    clips = collect()
    aliases = requests(clips)
    if not args.build and not args.decode:
        return verify(args.out, aliases)
    with mp.get_context('spawn').Pool(args.workers) as pool:
        if args.build:
            jobs = plan(clips, args.build)
            missing = sum(not path.is_file() for _, path, _ in jobs)
            if missing:
                raise SystemExit(f'Render {missing} missing recordings before packaging')
            write_bank(args.out, aliases, pool.imap(encode, jobs, chunksize=4))
        verify(args.out, aliases, pool if args.decode else None)


if __name__ == '__main__':
    main()

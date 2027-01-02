"""Create resumable, high-quality spoken masters with the local cinema model.

Use preset voices only. No device, account, web service or learner data is read.
"""
import argparse
import hashlib
import multiprocessing as mp
import os
import re
from pathlib import Path
import subprocess
import time

from catalog import collect, Script
from pronounce import prepare

# Change the revision if the voice, pronunciation dictionary or tempo changes.
REVISION = 'zh11-5-us-1'
VOICE = 5
SPEED = {'normal': 1.18, 'slow': 1.04}
ENGLISH_VOICE = 3
ENGLISH_SPEED = {'normal': .98, 'slow': .87}
WORD_VOICE = 2
WORD_SPEED = {'normal': 1., 'slow': .96}


def english_only(line):
    """Decide from normalized speech. Some math scripts carry en-US tags."""
    return line.isascii() and bool(re.search('[A-Za-z]', line))


def short_english(line):
    # The word preset keeps the initial and final consonants clear in
    # isolation. Use the sentence voice for dialogue and connected speech.
    return english_only(line) and len(line.split()) <= 2


def render_key(line, speed):
    revision = 'en-us-2' if re.search('[A-Za-z]', line) else REVISION
    if english_only(line):
        revision = 'en10-us2-word-1' if short_english(line) else 'en10-us3-1'
    return hashlib.sha256(f'{revision}\n{line}\n{speed}'.encode()).hexdigest()


def clip_path(root, key):
    return root / key[:2] / (key + '.ogg')


def lexicon(folder, cache):
    base = (folder / 'lexicon-zh.txt').read_text(encoding='utf-8')
    words = dict(line.split(' ', 1) for line in base.splitlines()
                 if ' ' in line and '❓' not in line)
    words.update({'吖': 'ㄚ 4', '嗄': 'ㄚ 2', '锕': 'ㄚ 3'})
    # Reserved phonics markers in prepare(). Use IPA, not the names of letters.
    words.update({'龘': 'ˈ æ', '靐': 'ˈ A', '齉': 'ˈ æ t'})
    words['哪个'] = words['哪'] + ' ' + words['个']
    words['重听'] = 'ㄔ 中 2 ' + words['听']
    words['数一数'] = 'ㄕ ㄨ 3 ㄧ 5 ㄕ ㄨ 3'
    for word in ('数数', '数到', '数出', '数清', '数完', '数着', '数下'):
        words[word] = 'ㄕ ㄨ 3 ' + ('ㄕ ㄨ 4' if word == '数数' else words[word[-1]])
    for phrase in ('一格', '一盏', '一步', '不算', '一样', '一张', '一条', '一小',
                   '一排', '一块', '一件', '一组', '一盘', '一课', '一共', '一次'):
        first = 'ㄧ' if phrase[0] == '一' else 'ㄅ ㄨ'
        tail = words[phrase[1]]
        words[phrase] = first + (' 2 ' if tail.endswith('4') else ' 4 ') + tail
    out = cache / 'mandarin.txt'
    out.write_text(''.join(f'{key} {v}\n' for key, v in words.items()), encoding='utf-8')
    # eSpeak's US rhotic schwa is missing from the multilingual symbol table.
    # Use the table's schwa for this vowel rather than dropping the syllable.
    symbols = (folder / 'tokens.txt').read_text(encoding='utf-8')
    if 'ə 83\n' not in symbols:
        raise ValueError('Expected Kokoro v1.1-zh vocabulary')
    (cache / 'tokens.txt').write_text(symbols.rstrip() + '\nɚ 83\n', encoding='utf-8')
    return out, {key for key in words if len(key) == 1}


def init(folder, dictionary):
    global engine
    import sherpa_onnx as so
    # The English-only pass uses the v1.0 US phoneme set, including rhotic
    # vowels. Keep the v1.1 Mandarin lexicon out of isolated English words.
    options = {} if dictionary is None else {
        'dict_dir': str(folder / 'dict'),
        'lexicon': f'{dictionary},{folder / "lexicon-us-en.txt"}',
    }
    tokens = (folder if dictionary is None else dictionary.parent) / 'tokens.txt'
    config = so.OfflineTtsKokoroModelConfig(
        model=str(folder / 'model.onnx'), voices=str(folder / 'voices.bin'),
        tokens=str(tokens), data_dir=str(folder / 'espeak-ng-data'),
        lang='en-us', **options)
    engine = so.OfflineTts(so.OfflineTtsConfig(
        model=so.OfflineTtsModelConfig(kokoro=config, num_threads=1)))


def clean(raw, rate):
    import numpy as np
    samples = np.asarray(raw, dtype=np.float32)
    active = np.flatnonzero(np.abs(samples) > .003)
    if not len(active) or not np.all(np.isfinite(samples)):
        raise ValueError('silent or invalid synthesis')
    # Preserve initial consonants and syllable endings.
    a = samples[max(0, active[0] - rate // 17):active[-1] + rate // 11].copy()
    if not rate * .15 < len(a) < rate * 55:
        raise ValueError(f'implausible clip length {len(a)} samples')
    a *= min(.87 / np.max(np.abs(a)), .117 / np.sqrt(np.mean(a * a)))
    fade = np.linspace(0, 1, rate // 250)
    a[:len(fade)] *= fade
    a[-len(fade):] *= fade[::-1]
    return a


def render(job):
    target, line, speed = job
    try:
        if short_english(line):
            voice, tempo = WORD_VOICE, WORD_SPEED
        elif english_only(line):
            voice, tempo = ENGLISH_VOICE, ENGLISH_SPEED
        else:
            voice, tempo = VOICE, SPEED
        raw = engine.generate(line, sid=voice, speed=tempo[speed])
        pcm = clean(raw.samples, engine.sample_rate)
        # A higher-rate working copy allows a complete sizing and audio review
        # before selecting the shipping bit rate. Store no uncompressed corpus.
        data = subprocess.check_output([
            'ffmpeg', '-nostdin', '-loglevel', 'error', '-threads', '1',
            '-f', 'f32le', '-ar', str(engine.sample_rate), '-ac', '1', '-i', '-',
            '-filter_threads', '1', '-threads', '1', '-c:a', 'libopus',
            '-application', 'voip', '-b:a', '24k', '-frame_duration', '40',
            '-fflags', '+bitexact', '-flags:a', '+bitexact', '-f', 'ogg', '-',
        ], input=pcm.astype('<f4').tobytes())
        if not data.startswith(b'OggS') or b'OpusHead' not in data[:64]:
            raise ValueError('encoding failed')
        target.parent.mkdir(exist_ok=True, parents=True)
        tmp = target.with_suffix('.part')
        tmp.write_bytes(data)
        tmp.replace(target)
        return len(pcm) / engine.sample_rate, None
    except Exception as e:
        return 0, f'{line!r} {e!s}'


def plan(inputs, cache, known):
    jobs = {}
    for cue in sorted(set(inputs.values())):
        line = prepare(cue.text)
        unknown = {c for c in line if not c.isascii() and c not in known}
        if unknown:
            raise ValueError(f'unknown characters {unknown} in {line}')
        key = render_key(line, cue.speed)
        target = clip_path(cache, key)
        if not target.is_file():
            jobs[key] = target, line, cue.speed
    return [jobs[k] for k in sorted(jobs)]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--model', type=Path, required=True)
    parser.add_argument('--english-model', type=Path,
                        help='Kokoro v1.0 directory for standalone English samples')
    parser.add_argument('--english-only', action='store_true',
                        help='Prepare only standalone English listening and speaking lines')
    parser.add_argument('--cache', type=Path, required=True)
    parser.add_argument('--workers', type=int, default=2)
    parser.add_argument('--limit', type=int)
    parser.add_argument('--sample', help='UTF-8 lines for a listening check')
    args = parser.parse_args()
    for env in ('OPENBLAS_NUM_THREADS', 'MKL_NUM_THREADS', 'OMP_NUM_THREADS'):
        os.environ[env] = '1'
    folder, cache = args.model.resolve(), args.cache.resolve()
    cache.mkdir(parents=True, exist_ok=True)
    dictionary, known = lexicon(folder, cache)
    if args.sample:
        clips = {s: s for raw in Path(args.sample).read_text(encoding='utf-8').splitlines()
                 if raw.strip() for s in [Script(raw)]}
    else:
        clips = collect()
    if args.english_only:
        clips = {s: v for s, v in clips.items() if english_only(prepare(v.text))}
    jobs = plan(clips, cache, known)[:args.limit]
    print(f'Requests {len(clips)}. To render {len(jobs)}.', flush=True)
    if not jobs:
        return
    english = [j for j in jobs if english_only(j[1])]
    chinese = [j for j in jobs if not english_only(j[1])]
    us = args.english_model or folder.parent / 'kokoro-multi-lang-v1_0'
    if english and not all((us / f).exists() for f in
                           ('model.onnx', 'tokens.txt', 'voices.bin', 'espeak-ng-data')):
        raise SystemExit('Pass --english-model with the Kokoro v1.0 model directory.')
    begin, seconds, failed, i = time.monotonic(), 0., 0, 0
    # One model in memory per worker. Finish the short listening pass first.
    for batch, model, words in ((english, us, None), (chinese, folder, dictionary)):
        if not batch:
            continue
        with mp.get_context('spawn').Pool(
                args.workers, initializer=init, initargs=(model, words)) as pool:
            for duration, err in pool.imap_unordered(render, batch):
                i += 1
                if err:
                    failed += 1
                    print('ERROR', err, flush=True)
                seconds += duration
                if i in (1, 10, 25) or i % 100 == 0 or i == len(jobs):
                    elapsed = time.monotonic() - begin
                    print(f'{i}/{len(jobs)}  audio={seconds:.1f}s  elapsed={elapsed:.1f}s  '
                          f'eta={(len(jobs)-i)*elapsed/i/3600:.2f}h  failed={failed}', flush=True)
    if failed:
        raise SystemExit('Resolve all failed readings and resume.')


if __name__ == '__main__':
    main()

"""Collect the verified Android, Web and teaching files for internal use."""
from argparse import ArgumentParser
from hashlib import file_digest, sha256
from pathlib import Path
from shutil import copyfile
import subprocess
import sys
from zipfile import ZIP_DEFLATED, ZipFile, ZipInfo

from build_catalog import ROOT, SOURCE, build

VERSION = '1.3.0'
PREFIX = 'StudyBuddy-' + VERSION
APP = ROOT / 'app'
CINEMA = 'sh-2026-g1s1-cinema'
SOURCE_GUIDE = ROOT / 'docs/RELEASE.md'
FILM = 'u89_lantern_bridge'


def digest(file):
    with file.open('rb') as stream:
        return file_digest(stream, 'sha256').hexdigest()


def copy(src, dest):
    copyfile(src, dest)
    if digest(src) != digest(dest):
        raise ValueError('Copy mismatch: ' + dest.name)


def archive(path, entries):
    """Zip only an explicit file list. Hash every member after writing."""
    hashes = {}
    with ZipFile(path, 'w') as file:
        for name, src in sorted(entries.items()):
            if src.is_symlink() or not src.is_file():
                raise ValueError(f'Invalid package input {src}')
            info = ZipInfo(name, date_time=(2026, 12, 31, 0, 0, 0))
            info.external_attr = 0o100644 << 16
            data = src.read_bytes()
            file.writestr(info, data, compress_type=ZIP_DEFLATED, compresslevel=6)
            hashes[name] = sha256(data).hexdigest()
    with ZipFile(path) as file:
        if hashes != {name: sha256(file.read(name)).hexdigest() for name in file.namelist()}:
            raise ValueError('Zip verification failed: ' + path.name)
    print(f'PASS {path.name}: {len(entries)} files')


def checksums(out):
    entries = [f for f in sorted(out.iterdir())
               if f.is_file() and f.name != 'SHA256SUMS.txt' and not f.name.startswith('.')]
    lines = [digest(f) + '  ' + f.name + '\n' for f in entries]
    (out / 'SHA256SUMS.txt').write_text(''.join(lines), encoding='utf-8')
    print(f'PASS {len(lines)} local file hashes')


def main():
    parser = ArgumentParser(description=__doc__)
    parser.add_argument('--cinema', type=Path, required=True, help='Verified cinema build directory')
    parser.add_argument('--arm64', type=Path, help='Include a signed tablet-only release')
    parser.add_argument('--out', type=Path, default=APP / 'build/distribution')
    args = parser.parse_args()
    directory, cinema = args.out.resolve(), args.cinema.resolve()
    if directory.exists() and any(directory.iterdir()):
        sys.exit('Please choose an empty distribution folder.')
    command = [sys.executable, '-B', ROOT / 'scripts/qa/check_release.py']
    if args.arm64:
        command.extend(['--arm64', args.arm64])
    subprocess.run(command, check=True)
    if f'version: {VERSION}+5' not in (APP / 'pubspec.yaml').read_text(encoding='utf-8').splitlines():
        sys.exit('Update version, release notes and certificate before packaging.')
    directory.mkdir(exist_ok=True, parents=True)
    if args.arm64:
        copy(args.arm64, directory / f'{PREFIX}-arm64.apk')
    for variant in ['release', 'debug']:
        file = f'app-{variant}.apk'
        copy(APP / 'build/app/outputs/flutter-apk' / file,
             directory / f'{PREFIX}-internal-{variant}.apk')
    copy(SOURCE_GUIDE, directory / 'Guide.md')
    copy(ROOT / 'docs/TEXTBOOK_ALIGNMENT.md', directory / 'Textbook-guide.md')
    school = directory / 'SHANGHAI_SCHOOL_BOOKS.md'
    source = (ROOT / 'docs' / school.name).read_text(encoding='utf-8')
    school.write_text(source.replace('](TEXTBOOK_ALIGNMENT.md)', '](Textbook-guide.md)'), encoding='utf-8')
    build(directory)
    media = cinema / CINEMA / 'assets'
    common = {
        'Guide.md': SOURCE_GUIDE,
        'Textbook-guide.md': ROOT / 'docs/TEXTBOOK_ALIGNMENT.md',
        school.name: school,
        'Courses.html': directory / 'Courses.html',
        'Notices/Curriculum.md': ROOT / 'content/extensions/README.md',
        'Notices/Taxonomy.json': ROOT / 'content/extensions/taxonomy.lock.json',
        'Notices/CC-BY-NC-4.0.txt': APP / 'assets/licenses/CC-BY-NC-4.0.txt',
        'Coverage.csv': directory / 'Coverage.csv',
        'Textbook-review.csv': directory / 'Textbook-review.csv',
        'Notices/SOUND.md': ROOT / 'content/extensions/SOUND.md',
        'Notices/cinema/README.md': ROOT / 'content/extensions/cinema/README.md',
        'Notices/Roboto_LICENSE.txt': APP / 'assets/fonts/Roboto_LICENSE.txt',
        'Notices/Noto_LICENSE.txt': APP / 'assets/fonts/Noto_LICENSE.txt',
    }
    packs = {
        **common,
        'Android/' + CINEMA + '.sbp': cinema / (CINEMA + '.sbp'),
        'Web/' + CINEMA + '.sbp': cinema / 'web' / (CINEMA + '.sbp'),
        'Movie/' + FILM + '.mp4': media / 'video' / (FILM + '.mp4'),
        'Movie/' + FILM + '.vtt': media / 'subtitles' / (FILM + '.vtt'),
        'Grades/catalog.json': SOURCE / 'catalog.json',
        **{'Grades/' + file.name: file for file in SOURCE.glob('*.sbp')},
    }
    for name, asset in packs.items():
        if name.endswith('.sbp'):
            subprocess.run(['node', ROOT / 'tools/content-kit/bin/content-kit.mjs', 'verify-sbp',
                            asset, '--packs-root', ROOT / 'content/packs'], check=True)
    archive(directory / f'{PREFIX}-courses.zip', packs)
    web = APP / 'build/web'
    files = {f'web/{file.relative_to(web).as_posix()}': file
             for file in web.rglob('*') if file.is_file() and not file.name.startswith('.')}
    archive(directory / f'{PREFIX}-web.zip', {
        **files, **common,
        'web/Courses.html': directory / 'Courses.html',
        'start_web.py': Path(__file__).with_name('start_web.py'),
        'Samples/' + CINEMA + '.sbp': cinema / 'web' / (CINEMA + '.sbp'),
    })
    checksums(directory)


if __name__ == '__main__':
    main()

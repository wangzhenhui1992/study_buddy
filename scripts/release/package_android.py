"""Make single-ABI APKs from a checked internal Release without renumbering it.

Use this project's debug keystore. apksigner reads its password from the
environment variable STUDY_BUDDY_KEYSTORE_PASS. Never copy the key to --out.
"""
from argparse import ArgumentParser
import os
from pathlib import Path
import re
import subprocess
from tempfile import TemporaryDirectory
from zipfile import ZipFile, ZipInfo

ABIS = {'arm64': 'arm64-v8a', 'armv7': 'armeabi-v7a', 'x86_64': 'x86_64'}
APP = Path(__file__).resolve().parents[2] / 'app'


def signer(tools, apk):
    details = subprocess.check_output(
        [tools / 'apksigner', 'verify', '--print-certs', apk], text=True)
    matches = re.findall(r'certificate SHA-256 digest: ([0-9a-f]{64})', details)
    if len(matches) != 1 or 'CN=Android Debug' not in details:
        raise ValueError('Expected a single internal debug signer')
    return matches[0]


def package(base, tools, store, variant, dest):
    abi = ABIS[variant]
    with TemporaryDirectory(dir=dest.parent) as stage:
        single = Path(stage) / 'single.apk'
        aligned = Path(stage) / 'aligned.apk'
        signed = Path(stage) / 'signed.apk'
        with ZipFile(base) as src, ZipFile(single, 'x') as dst:
            if not any(name.startswith(f'lib/{abi}/') for name in src.namelist()):
                raise ValueError(f'{abi} not in input')
            for item in src.infolist():
                name = item.filename
                if name.startswith('lib/') and not name.startswith(f'lib/{abi}/'):
                    continue
                info = ZipInfo(name, item.date_time)
                info.create_system = item.create_system
                info.external_attr = item.external_attr
                dst.writestr(info, src.read(item), item.compress_type, compresslevel=9)
        subprocess.run([tools / 'zipalign', '-P', '16', '4', single, aligned], check=True)
        subprocess.run([tools / 'apksigner', 'sign', '--ks', store, '--ks-key-alias',
                        'androiddebugkey', '--ks-pass', 'env:STUDY_BUDDY_KEYSTORE_PASS',
                        '--v1-signing-enabled', 'false', '--v2-signing-enabled', 'true',
                        '--v3-signing-enabled', 'false', '--v4-signing-enabled', 'false',
                        '--out', signed, aligned], check=True)
        if signer(tools, signed) != signer(tools, base):
            raise ValueError('Signature differs from the input')
        subprocess.run([tools / 'zipalign', '-c', '-P', '16', '4', signed], check=True)
        # Both paths are on the same filesystem. Never overwrite a previous APK.
        dest.hardlink_to(signed)
        print(abi, dest.name, dest.stat().st_size, flush=True)


def main():
    args = ArgumentParser(description=__doc__)
    sdk = Path(os.environ.get('ANDROID_HOME', os.environ.get('ANDROID_SDK_ROOT', '.')))
    args.add_argument('--tools', type=Path, default=sdk / 'build-tools/36.0.0')
    args.add_argument('--keystore', type=Path, required=True)
    args.add_argument('--out', type=Path, required=True)
    args.add_argument('--variant', choices=ABIS, help='Build just one variant')
    opts = args.parse_args()
    base = APP / 'build/app/outputs/flutter-apk/app-release.apk'
    details = subprocess.check_output([opts.tools / 'aapt2', 'dump', 'badging', base], text=True)
    match = re.search(r"^package: name='local.studybuddy.study_buddy' versionCode='(\d+)' "
                      r"versionName='(\d+\.\d+\.\d+)'", details)
    if not match or 'application-debuggable' in details.splitlines():
        args.error('Build the internal Release first')
    if f'version: {match[2]}+{match[1]}' not in (APP / 'pubspec.yaml').read_text().splitlines():
        args.error('Rebuild the Release to match pubspec.yaml')
    if not opts.keystore.is_file() or not os.environ.get('STUDY_BUDDY_KEYSTORE_PASS'):
        args.error('Provide the internal keystore and its password via the environment')
    print('Internal signer SHA-256', signer(opts.tools, base))
    opts.out.mkdir(exist_ok=True, parents=True)
    for variant in ([opts.variant] if opts.variant else ABIS):
        dest = opts.out / f'StudyBuddy-{match[2]}-{variant}.apk'
        if dest.exists():
            args.error(f'Already exists: {dest}')
        package(base, opts.tools, opts.keystore, variant, dest)


if __name__ == '__main__':
    main()

"""Check the internal APKs and local Web build against the source assets.

Requires a configured Android SDK and Java. Override --tools if necessary.
"""
import argparse
import hashlib
import json
import os
from pathlib import Path
import re
import subprocess
import sys
from zipfile import ZipFile

ROOT = Path(__file__).resolve().parents[2]
APP = ROOT / 'app'
WEB = APP / 'build/web'
APK = APP / 'build/app/outputs/flutter-apk'
ID = 'local.studybuddy.study_buddy'
ABIS = {'arm64': 'arm64-v8a', 'armv7': 'armeabi-v7a', 'x86_64': 'x86_64'}
FORBIDDEN = ('.jks', '.keystore', '.p12', '.pfx', '.pem', '.key',
             'key.properties', 'local.properties', '.sbk', '.sqlite', '.env')
PEM = re.compile(br'-----BEGIN (?:[A-Z ]+ )?PRIVATE KEY-----')


def digest(path):
    with path.open('rb') as f:
        return hashlib.file_digest(f, 'sha256').hexdigest()


def asset_list():
    original = ROOT / 'content/packs/sh-2026-g1s1-starter'
    current = APP / 'assets'
    result = {}
    for file in current.rglob('*'):
        if not file.is_file():
            continue
        key = file.relative_to(current).as_posix()
        if key.startswith('packs/'):
            original_file = original.parent.parent / key
            assert digest(original_file) == digest(file), key
        result[key] = digest(file)
    for file in original.rglob('*'):
        if file.is_file():
            assert file.relative_to(original.parent.parent).as_posix() in result
    catalog = json.loads((current / 'grade_library/catalog.json').read_bytes())
    assert [p['grade'] for p in catalog['packs']] == [1, 2, 3, 4, 5]
    for course in catalog['packs']:
        assert result['grade_library/' + course['file']] == course['sha256']
    assert sum(k.startswith('sound/') for k in result) == 8
    assert sum(k.startswith('voice/') for k in result) == 257
    subprocess.run([sys.executable, '-B', ROOT / 'scripts/voice/bank.py', '--check'], check=True)
    return result


def command(*args):
    return subprocess.check_output(args, text=True, encoding='utf-8')


def scan(name, contents):
    assert not name.lower().endswith(FORBIDDEN), name
    assert not PEM.search(contents), name


def verify_apk(tools, variant, assets, build, *, file=None):
    if file is None:
        file = APK / ('app-' + variant + '.apk')
    signature = command(tools / 'apksigner', 'verify', '--verbose', '--print-certs', file)
    assert 'Number of signers: 1' in signature
    assert 'CN=Android Debug' in signature, 'Expected an internal debug certificate'
    certificate = re.search(r'certificate SHA-256 digest: ([a-f0-9]{64})', signature)[1]
    details = command(tools / 'aapt2', 'dump', 'badging', file)
    expected = (f"package: name='{ID}' versionCode='{build['build_number']}' "
                f"versionName='{build['version']}'")
    assert details.startswith(expected)
    debuggable = 'application-debuggable' in details.splitlines()
    assert debuggable == (variant == 'debug')
    permissions = re.findall(r"^uses-permission[^:]*: name='([^']+)'", details, re.M)
    assert set(permissions) <= {
        'android.permission.WAKE_LOCK',
        ID + '.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION',
    }, permissions
    min_sdk = re.search(r"(?:minSdkVersion|sdkVersion):'([0-9]+)'", details)[1]
    target = re.search(r"targetSdkVersion:'([0-9]+)'", details)[1]
    arch = re.search(r'^native-code: (.*)$', details, re.M)[1]
    if variant in ABIS:
        abi = ABIS[variant]
        assert arch == f"'{abi}'" and 'Verified using v2 scheme (APK Signature Scheme v2): true' in signature
        command(tools / 'zipalign', '-c', '-P', '16', '4', file)
        with ZipFile(file) as tablet, ZipFile(APK / 'app-release.apk') as base:
            expected_names = [n for n in base.namelist()
                              if not n.startswith('lib/') or n.startswith(f'lib/{abi}/')]
            assert tablet.namelist() == expected_names and len(set(expected_names)) == len(expected_names)
            for name in expected_names:
                assert tablet.read(name) == base.read(name), name
                assert tablet.getinfo(name).compress_type == base.getinfo(name).compress_type, name
            print(f'PASS all {len(expected_names)} shared and {abi} files match the universal release')
    elif variant == 'release':
        assert set(arch.replace("'", '').split()) == set(ABIS.values())
    seen = set()
    prefix = 'assets/flutter_assets/assets/'
    with ZipFile(file) as z:
        for name in z.namelist():
            data = z.read(name)
            scan(name, data)
            if name.startswith(prefix) and not name.endswith('/'):
                key = name.removeprefix(prefix)
                assert key not in seen and hashlib.sha256(data).hexdigest() == assets[key], name
                seen.add(key)
    assert seen == assets.keys(), assets.keys() - seen
    print(f'PASS {file.name} {file.stat().st_size} bytes SHA-256 {digest(file)}')
    print(f'  {expected} debuggable={debuggable} SDK {min_sdk}..{target} {arch}')
    print(f'  Only requested permissions {permissions}')
    print(f'  Signer SHA-256 {certificate}')
    return certificate


def main():
    parser = argparse.ArgumentParser()
    sdk = Path(os.environ.get('ANDROID_HOME', os.environ.get('ANDROID_SDK_ROOT', '.')))
    parser.add_argument('--tools', type=Path, default=sdk / 'build-tools/36.0.0')
    for variant, abi in ABIS.items():
        parser.add_argument('--' + variant.replace('_', '-'), type=Path,
                            help=f'Also check a signed {abi} release')
    opts = parser.parse_args()
    build = json.loads((WEB / 'version.json').read_bytes())
    version = re.search(r'^version: (\S+)', (APP / 'pubspec.yaml').read_text(), re.M)[1]
    assert build['version'] + '+' + build['build_number'] == version
    assets = asset_list()
    for key, expected in assets.items():
        assert digest(WEB / 'assets/assets' / key) == expected, key
    for file in WEB.rglob('*'):
        if file.is_file():
            scan(file.name, file.read_bytes())
    assert (WEB / 'canvaskit/canvaskit.wasm').stat().st_size > 0
    assert (WEB / 'canvaskit/canvaskit.js').stat().st_size > 0
    assert "default-src 'self'" in (WEB / 'index.html').read_text(encoding='utf-8')
    print(f"PASS Web {version} main.dart.js SHA-256 {digest(WEB / 'main.dart.js')}")
    certs = {verify_apk(opts.tools, name, assets, build) for name in ('debug', 'release')}
    for variant in ABIS:
        if file := getattr(opts, variant):
            certs.add(verify_apk(opts.tools, variant, assets, build, file=file))
    assert len(certs) == 1, 'Update-incompatible Android certificates'
    print(f'PASS {len(assets)} identical local assets on all tested builds. '
          'No private key markers or restricted files.')


if __name__ == '__main__':
    main()

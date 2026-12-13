"""Build, check and package a version. Only --draft writes to GitHub."""
import argparse
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
from tempfile import TemporaryDirectory

ROOT = Path(__file__).resolve().parents[1]
REPO = 'hvntonight/eul-apple-silicon'
os.chdir(ROOT)
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument('tag', help='vMAJOR.MINOR.PATCH')
parser.add_argument('--draft', action='store_true', help='Create an unpublished GitHub release for a pushed tag')
args = parser.parse_args()
if not re.fullmatch(r'v[0-9]+\.[0-9]+\.[0-9]+', args.tag):
    parser.error('Use a version such as v1.6.3')
if not __debug__:
    sys.exit('Python assertions are required for verification')


def run(*cmd, **options):
    subprocess.run(cmd, check=True, **options)


def read(*cmd):
    return subprocess.check_output(cmd, text=True).strip()


def check_source():
    if read('git', 'status', '--porcelain'):
        sys.exit('Commit changes before creating a draft')
    head = read('git', 'rev-parse', 'HEAD')
    remote = read('gh', 'api', f'repos/{REPO}/commits/{args.tag}', '--jq', '.sha')
    if head != remote:
        sys.exit('The remote release tag must point at HEAD')


if args.draft:
    check_source()
build = Path(os.environ.get('EUL_BUILD_DIR') or ROOT / '.build').resolve()
out = Path(os.environ.get('EUL_RELEASE_DIR') or ROOT / 'dist' / args.tag).resolve()
out.mkdir(exist_ok=True, parents=True)
name = f'eul-{args.tag}-macos-arm64.zip'
run('bash', 'Local/build.sh')
with TemporaryDirectory(dir=build) as tmp:
    stage = Path(tmp)
    app = stage / 'eul.app'
    run('ditto', '--noextattr', '--noqtn', build / 'DerivedData/Build/Products/Release/eul.app', app)
    # Strip the linker's local source paths; sign the staged copy, never the installed app.
    run('xcrun', 'strip', '-S', app / 'Contents/MacOS/eul')
    run('codesign', '--force', '--sign', '-', '--options', 'runtime', '--timestamp=none', app)
    run(sys.executable, 'Local/verify.py', app, '--bundle-only')
    notices = stage / 'Notices'
    notices.mkdir()
    shutil.copyfile(ROOT / 'LICENSE', notices / 'eul.txt')
    shutil.copyfile(ROOT / 'Notices/SMCKit.txt', notices / 'SMCKit.txt')
    for dep in ['SystemKit', 'SwiftyJSON', 'Localize-Swift']:
        shutil.copyfile(build / 'SourcePackages/checkouts' / dep / 'LICENSE', notices / (dep + '.txt'))
    run('/usr/bin/zip', '-q', '-r', '-X', '-y', name, 'eul.app', 'Notices', cwd=stage)
    with (stage / 'SHA256SUMS.txt').open('w') as f:
        run('shasum', '-a', '256', name, cwd=stage, stdout=f)
    run(sys.executable, 'Local/test_release.py', stage / name, args.tag)
    for asset in [name, 'SHA256SUMS.txt']:
        shutil.copyfile(stage / asset, out / asset)
run(sys.executable, 'Local/test_release.py', out / name, args.tag)
print(out / name, flush=True)
if args.draft:
    check_source()
    notes = ROOT / 'Releases' / (args.tag + '.md')
    run('gh', 'release', 'create', args.tag, out / name, out / 'SHA256SUMS.txt',
        '--repo', REPO, '--draft', '--verify-tag', '--title', f'eul for Apple Silicon {args.tag}',
        '--notes-file', notes)

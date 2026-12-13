"""Inspect the published payload, not just the build folder."""
import hashlib
import pathlib
import plistlib
import stat
import sys
import zipfile

if not __debug__:
    sys.exit('Python assertions are required for verification')

pkg = pathlib.Path(sys.argv[1])
tag = sys.argv[2]
assert pkg.is_file(), 'No release artifact'
assert pkg.name == f'eul-{tag}-macos-arm64.zip'
assert (pkg.parent / 'SHA256SUMS.txt').read_text().strip() == (
    hashlib.sha256(pkg.read_bytes()).hexdigest() + '  ' + pkg.name
)
with zipfile.ZipFile(pkg) as z:
    assert z.testzip() is None
    assert len(z.namelist()) == len(set(z.namelist()))
    for member in z.infolist():
        path = pathlib.PurePosixPath(member.filename)
        assert path.parts[0] in {'eul.app', 'Notices'}
        assert '..' not in path.parts and not stat.S_ISLNK(member.external_attr >> 16)
        assert not set(path.parts) & {'.git', '.DS_Store', 'usage.json', 'xcuserdata'}
        assert path.suffix not in {'.log', '.p12', '.p8', '.provisionprofile', '.mobileprovision'}
    for name in ['eul', 'Localize-Swift', 'SystemKit', 'SwiftyJSON', 'SMCKit']:
        assert b'opyright' in z.read(f'Notices/{name}.txt')
    info = plistlib.loads(z.read('eul.app/Contents/Info.plist'))
    assert info['CFBundleShortVersionString'] == tag[1:]
    assert info['CFBundleIdentifier'] == 'io.github.hvntonight.eul'
    assert (z.getinfo('eul.app/Contents/MacOS/eul').external_attr >> 16) & 0o111
    binary = z.read('eul.app/Contents/MacOS/eul')
    assert not any(value in binary for value in (b'/Users/', b'/Volumes/', b'/private/var/folders/')), 'build path in executable'
print('Release ZIP, version, notices and SHA-256 verified')

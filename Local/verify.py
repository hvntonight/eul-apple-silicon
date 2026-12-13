"""One-shot test on the actual bundle, not a separate copy of the sampler."""
from pathlib import Path
import sys, subprocess, json, plistlib

if not __debug__:
    sys.exit('Python assertions are required for verification')

bundle = Path(sys.argv[1]).resolve()
exe = bundle/'Contents/MacOS/eul'
metadata = plistlib.loads((bundle/'Contents/Info.plist').read_bytes())
assert metadata['CFBundleIdentifier'] == 'io.github.hvntonight.eul' and metadata['LSUIElement']
assert not any(bundle.rglob('*.appex')) and not any(bundle.rglob('*.app'))
subprocess.run(['codesign', '--verify', '--deep', '--strict', str(bundle)], check=True)
assert subprocess.check_output(['lipo','-archs',str(exe)],text=True).strip() == 'arm64'
assert 'SharedLibrary.framework' not in subprocess.check_output(['otool','-L',str(exe)],text=True)
assert not any(bundle.rglob('SharedLibrary.framework'))
print('arm64 bundle verified:', metadata['CFBundleShortVersionString'], flush=True)
if '--bundle-only' in sys.argv:
    sys.exit(0)
try:
    result = subprocess.run([str(exe),'--diagnose'],text=True, capture_output=True,timeout=12,check=True)
except subprocess.CalledProcessError as error:
    raise SystemExit(error.stderr[:1600])
except subprocess.TimeoutExpired:
    raise SystemExit('FAIL: no bounded diagnostic from app')
rows = [json.loads(s) for s in result.stdout.splitlines() if s.startswith('{')]
assert rows, result.stderr[-900:]
d = rows[-1]
print(d)
assert d['visible'] and d['width'] > 20 and d['samples'] >= 2
assert 0 <= d['cpu'] <= 100 and 0 < d['memory'] <= 100
assert d['networkInterval'] == d['systemInterval'] == 5
assert d['components'] == ['CPU','Memory','Network']
assert not d['top'] and d['in'] >= 0 and d['out'] >= 0
assert d['paused'] and d['resumed']
if '--require-login' in sys.argv: assert d['login'] is True
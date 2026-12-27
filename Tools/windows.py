"""Build the portable archive and the per-user installer from a clean staging area."""
from pathlib import Path
import hashlib
import os
import shutil
import struct
import subprocess
import sys
import zipfile
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1]
os.chdir(root)
dist = root / 'dist'
stage = dist / 'Riff'
project = 'Windows/Riff.csproj'
run = lambda *args: subprocess.run(args, check=True)

for task in ('package', 'check'):
    run(sys.executable, 'Tools/Portable/' + task + '.py')
run('dotnet', 'restore', project, '--locked-mode')
run('dotnet', 'build', project, '-c', 'Release', '--no-restore')
version = ET.parse(project).findtext('PropertyGroup/Version')
# Bash reads this value on the release runner. Never append a Windows CRLF to the tag.
if len(version.split('.')) != 3 or not all(n.isdecimal() for n in version.split('.')):
    raise ValueError(f'Invalid release version {version!r}')
(dist / 'VERSION').write_bytes(version.encode('ascii'))
out = root / 'Windows/bin/Release/net48'
files = ['Riff.exe', 'Riff.exe.config', 'Microsoft.Web.WebView2.Core.dll',
         'Microsoft.Web.WebView2.WinForms.dll', 'WebView2Loader.dll',
         'WebView2-LICENSE.txt', 'WebView2-NOTICE.txt', 'site/index.html']
if stage.exists():
    shutil.rmtree(stage)
(stage / 'site').mkdir(parents=True)
for f in files:
    shutil.copyfile(out / f, stage / f)

def machine(path):
    data = path.read_bytes()
    offset = struct.unpack_from('<I',data,60)[0]
    assert data[:2] == b'MZ' and data[offset:offset+4] == b'PE\0\0'
    return struct.unpack_from('<H',data,offset+4)[0]

assert machine(stage / 'Riff.exe') == machine(stage / 'WebView2Loader.dll') == 0x8664
assert (stage / 'site/index.html').read_bytes() == (dist / 'index.html').read_bytes()
archive = dist / 'Riff-Portable-Windows-x64.zip'
with zipfile.ZipFile(archive,'w',zipfile.ZIP_DEFLATED) as z:
    for f in files:
        z.write(stage / f, 'Riff/' + f)
with zipfile.ZipFile(archive) as z:
    assert z.testzip() is None

nsis = shutil.which('makensis') or os.path.join(os.environ.get('ProgramFiles(x86)', ''), 'NSIS', 'makensis.exe')
run(nsis, '-V2', 'Windows/Installer.nsi')
setup = dist / 'Riff-Setup-Windows-x64.exe'
assert machine(setup) in {0x14c,0x8664}
with (dist / 'SHA256SUMS.txt').open('w',encoding='utf-8',newline='\n') as checks:
    for asset in (setup,archive,dist / 'index.html'):
        checks.write(hashlib.sha256(asset.read_bytes()).hexdigest() + '  ' + asset.name + '\n')
        print(asset.name, asset.stat().st_size, 'bytes')

#!/usr/bin/env bash
set -euo pipefail
PROJECT_ROOT="$(cd "$(dirname "$0")/.." && pwd)"
python3 - "$PROJECT_ROOT" <<'PY'
import os
import sys
import zipfile
from pathlib import Path
root = Path(sys.argv[1])
output = root.parent / 'abgabe' / 'Digitales_Fundbuero_Tim_Firmenich.zip'
output.parent.mkdir(parents=True, exist_ok=True)
folders = ['client/lib', 'client/web', 'client/test', 'server/lib', 'server/bin',
           'server/test', 'shared/lib', 'scripts', 'docs', '.github', '.vscode']
files = [root / name for name in ['README.md', 'AI_ENGINEERING_JOURNAL.md', 'api.yaml', '.gitignore']]
for package in ['client', 'server', 'shared']:
    for name in ['pubspec.yaml', 'pubspec.lock', 'analysis_options.yaml', 'README.md']:
        candidate = root / package / name
        if candidate.is_file():
            files.append(candidate)
for folder in folders:
    files.extend(file for file in (root / folder).rglob('*') if file.is_file())
with zipfile.ZipFile(output, 'w', compression=zipfile.ZIP_DEFLATED) as archive:
    for file in sorted(set(files)):
        relative = file.relative_to(root)
        if file.is_symlink() or any(part in ['data', 'build', '.dart_tool', '__pycache__'] for part in relative.parts):
            continue
        if file.name in ['.DS_Store', 'secret.json', 'secrets.json', '.env'] or file.suffix in ['.sqlite', '.log']:
            continue
        archive.write(file, Path('Digitales_Fundbuero') / relative)
with zipfile.ZipFile(output) as archive:
    assert archive.testzip() is None
    assert not any('/data/' in name or name.endswith('.sqlite') for name in archive.namelist())
print(output)
PY

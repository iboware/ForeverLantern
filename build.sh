#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v go >/dev/null && [[ -x "$HOME/.cache/lantern-build/go/bin/go" ]]; then
    export PATH="$HOME/.cache/lantern-build/go/bin:$PATH"
fi
mkdir -p dist/linux dist/windows
go test ./...
luajit tests/guide.lua
luajit tests/route.lua
CGO_ENABLED=0 GOOS=linux GOARCH=amd64 go build -trimpath -ldflags="-s -w" -o dist/linux/forever-lantern .
CGO_ENABLED=0 GOOS=windows GOARCH=amd64 go build -trimpath -ldflags="-s -w -H=windowsgui" -o dist/windows/ForeverLantern.exe .
python3 - <<'PY'
import hashlib, pathlib, subprocess, zipfile
P = pathlib.Path
license_files = [P(subprocess.check_output(['go','env','GOROOT'],text=True).strip())/'LICENSE']
for item in subprocess.check_output(['go','list','-m','-f','{{.Dir}}','all'],text=True).splitlines():
    if item and P(item)!=P.cwd():
        license_files.extend(sorted(P(item).glob("LICENSE*")))
licenses = '\n\n'.join(f"{p.parent.name}\n{p.read_text(errors='replace')}" for p in license_files if p.is_file())
checks = []
for target, executable in [('windows','ForeverLantern.exe'),('linux','forever-lantern')]:
    folder=P('dist') / target
    file=P('dist') / f'ForeverLantern-0.2.0-{target}-x64.zip'
    with zipfile.ZipFile(file,'w',compression=zipfile.ZIP_DEFLATED) as z:
        z.write(folder/executable,executable)
        z.write('README.md')
        z.writestr('THIRD-PARTY.txt',licenses)
        if target=='linux': z.write('lantern.svg')
    with zipfile.ZipFile(file) as z: assert z.testzip() is None
    checks.append(hashlib.sha256(file.read_bytes()).hexdigest()+'  '+file.name)
P('dist/SHA256SUMS').write_text('\n'.join(checks)+'\n')
PY

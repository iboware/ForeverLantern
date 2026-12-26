#!/usr/bin/env bash
set -euo pipefail
cd "$(dirname "$0")"
if ! command -v go >/dev/null && [[ -x "$HOME/.cache/lantern-build/go/bin/go" ]]; then
    export PATH="$HOME/.cache/lantern-build/go/bin:$PATH"
fi
mkdir -p dist/linux dist/windows
go test ./...
luajit tests/guide.lua
LANTERN_GUIDE_ONLY=1 luajit tests/guide.lua
luajit tests/route.lua
luajit tests/advanced.lua
luajit tests/navigation.lua
luajit tests/theme.lua
luajit tests/coach.lua
luajit tests/planning.lua
luajit tests/insights.lua
luajit tests/guides.lua
luajit tests/finder.lua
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
version = next(line.split(': ',1)[1] for line in P('addon/ForeverLantern.toc').read_text().splitlines() if line.startswith('## Version: '))
guide = P('dist') / f'ForeverLantern-{version}-addon.zip'
# Only these in-game modules belong in the portable and CurseForge package.
modules = ['Spec.lua','Travel.lua','Rewards.lua','Hunting.lua','Learning.lua','Route.lua','Guide.lua','World.lua','Theme.lua','Navigation.lua','Progression.lua','Trainer.lua','Session.lua','Atlas.lua','Leveling.lua','Professions.lua','Finder.lua','Window.lua']
toc = P('addon/ForeverLantern.toc').read_text().replace('Link.lua\n','')
if [s for s in toc.splitlines() if s and not s.startswith('#')] != modules:
    raise SystemExit('Unexpected guide manifest. Check the standalone module list.')
with zipfile.ZipFile(guide, 'w', compression=zipfile.ZIP_DEFLATED) as z:
    z.writestr('ForeverLantern/ForeverLantern.toc', toc)
    z.write('packaging/guide/LICENSE.txt', 'ForeverLantern/LICENSE.txt')
    for name in modules:
        z.writestr('ForeverLantern/' + name, (P('addon') / name).read_bytes())
with zipfile.ZipFile(guide) as z:
    assert z.testzip() is None
    assert sorted(z.namelist()) == sorted('ForeverLantern/'+n for n in modules+['ForeverLantern.toc','LICENSE.txt'])
    assert 'Link.lua' not in z.read('ForeverLantern/ForeverLantern.toc').decode()
checks.append(hashlib.sha256(guide.read_bytes()).hexdigest()+'  '+guide.name)
for target, executable in [('windows','ForeverLantern.exe'),('linux','forever-lantern')]:
    folder=P('dist') / target
    file=P('dist') / f'ForeverLantern-{version}-{target}-x64.zip'
    with zipfile.ZipFile(file,'w',compression=zipfile.ZIP_DEFLATED) as z:
        z.write(folder/executable,executable)
        z.write('README.md')
        for doc in ('player-guide.md', 'companion.md', 'releases.md'):
            z.write(f'docs/{doc}')
        for image in ('lantern.jpg', 'guide.svg', 'guides.svg', 'progress.svg', 'details.svg',
                      'download-addon.svg', 'download-windows.svg', 'download-linux.svg'):
            z.write(f'docs/images/{image}')
        z.writestr('THIRD-PARTY.txt',licenses)
        if target=='linux': z.write('lantern.svg')
    with zipfile.ZipFile(file) as z: assert z.testzip() is None
    checks.append(hashlib.sha256(file.read_bytes()).hexdigest()+'  '+file.name)
P('dist/SHA256SUMS').write_text('\n'.join(checks)+'\n')
PY

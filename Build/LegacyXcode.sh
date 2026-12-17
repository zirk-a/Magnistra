#!/bin/bash
set -euo pipefail
export PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH"
export PROJECT_FILE_PATH="${SRCROOT:?Missing Xcode SRCROOT}/Magnistra.xcodeproj"
export CONFIGURATION="${CONFIGURATION:-Release}"
launcher="$(python3 - <<'PYLAUNCHER'
import json, os, pathlib, sys
p=pathlib.Path
root=p.home()/'Library/Application Support/LegacyXcode'
dev=os.environ.get('DEVELOPER_DIR','')
# A build from the GUI identifies its Xcode installation via DEVELOPER_DIR.
expected=p(dev).resolve() if dev else None
matches=[]
for state in sorted(root.glob('*/state.json')):
    try:
        data=json.loads(state.read_text())
        app=p(data['app']).resolve()
        build=state.parent/'build'
        if build.is_file() and os.access(build,os.X_OK) and app.is_dir() and (expected is None or expected in (app,app/'Contents/Developer')):
            matches.append(build)
    except (OSError,ValueError,KeyError):
        continue
if len(matches)!=1:
    sys.exit('LegacyXcode: expected exactly one installed launcher for this Xcode; found '+str(len(matches)))
print(matches[0])
PYLAUNCHER
)"
exec "$launcher" "${1:-build}"

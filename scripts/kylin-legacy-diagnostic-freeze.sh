#!/usr/bin/env bash
# Diagnostic-only source-matched freeze. Never use its output as a release input.
set -euo pipefail
[[ "$(uname -m)" == aarch64 && "$(getconf GNU_LIBC_VERSION)" == "glibc 2.17" ]]
[[ "$(git rev-parse HEAD)" == "$SOURCE_SHA" ]]
test -s frontend/dist/client/index.html
mkdir -p diagnostic evidence
PYBASE="$PWD/prep/python/python"
"$PYBASE/bin/python3.11" -m venv --copies diagnostic/venv
PY="$PWD/diagnostic/venv/bin/python"
"$PY" -m pip install --no-index --no-deps prep/wheels/*.whl
"$PY" scripts/kylin-legacy-diagnostic-onnx.py prep | tee evidence/onnx-diagnostic-overlay.json
# This checks metadata dependencies, not original ONNX wheel integrity:
# native bytes were independently pinned and verified in the overlay above.
"$PY" -m pip check | tee evidence/pip-check.log
PARTYOPS_DATA_DIR="$PWD/diagnostic/smoke-data" PARTYOPS_ENVIRONMENT=production \
PARTYOPS_STRICT_SQLITE=true PARTYOPS_SEED_DEMO=false PYTHONPATH="$PWD/backend" \
"$PY" - <<'PY'
from app.database import db_runtime
from uvicorn.config import Config
import hf_xet, onnxruntime
from importlib.metadata import version
assert version("hf-xet")=="1.5.2"
assert version("greenlet")=="3.5.4"
assert db_runtime.validate_capabilities()["fts5"] is True
Config("app.main:app",loop="asyncio",http="h11",ws="none",workers=1).load()
print("DIAGNOSTIC_SOURCE_DEPENDENCY_SMOKE_PASS")
PY
PARTYOPS_RUNTIME_PROFILE=full LD_LIBRARY_PATH="$PYBASE/lib" \
 "$PY" -m PyInstaller --noconfirm --clean --distpath diagnostic/dist --workpath diagnostic/work packaging/uos/partyops.spec
RT="$PWD/diagnostic/dist/PartyOps"
for exe in partyops partyops-client partyops-wizard partyops-updater; do
  test -x "$RT/$exe"
done
test -s "$RT/_internal/frontend/index.html"
test -f "$RT/_internal/alembic/env.py"
test -d "$RT/_internal/alembic/versions"
# No LD_LIBRARY_PATH from the build Python at runtime: exercise bundled libraries.
env -u LD_LIBRARY_PATH timeout 60 "$RT/partyops-updater" --help
env -u LD_LIBRARY_PATH timeout 60 "$RT/partyops-wizard" --help
env -u LD_LIBRARY_PATH timeout 220 "$RT/partyops" --startup-self-test | tee evidence/startup-selftest.json
printf '%s\n' 'DIAGNOSTIC ONLY. NOT AN INSTALLER. ONNX historical binary source provenance incomplete.' > "$RT/DIAGNOSTIC-ONLY.txt"
"$PY" - <<'PY'
import json,os,hashlib
from pathlib import Path
root=Path("diagnostic/dist/PartyOps")
names=["partyops","partyops-client","partyops-wizard","partyops-updater"]
report={"status":"DIAGNOSTIC_FREEZE_ONLY_NOT_RELEASE","source_sha":os.environ["SOURCE_SHA"],"business_source_baseline":"16bf283691739cc86ed396cbcd1c31bf2568dcdc","release_ready":False,"onnx_source_build_provenance_complete":False,"native_kylin_install_tested":False,"wps_tested":False,"executables":{n:hashlib.sha256((root/n).read_bytes()).hexdigest() for n in names}}
Path("evidence/diagnostic-receipt.json").write_text(json.dumps(report,indent=2))
PY

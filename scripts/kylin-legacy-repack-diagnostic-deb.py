"""Repair only metadata and legacy systemd unit in the exact prior diagnostic DEB."""
import hashlib, importlib.util, json, os, shutil, subprocess, sys, tempfile
from pathlib import Path
ROOT=Path(__file__).resolve().parents[1]
spec=importlib.util.spec_from_file_location("assembler",ROOT/"scripts/rc1_linux_arm64_assemble_buildonly_deb.py")
a=importlib.util.module_from_spec(spec)
spec.loader.exec_module(a)
old=Path(sys.argv[1]).resolve()
out=Path(sys.argv[2]).resolve()
assert "DIAGNOSTIC_ONLY" in out.name
assert a.sha256(old)=="6e64a8bfd04662a76ae071cc5f82ac71a0f149cd68311dc58118b9c5ccf650d6"
out.parent.mkdir(parents=True,exist_ok=True)
head=a.command("git","rev-parse","HEAD",cwd=ROOT,capture=True)
with tempfile.TemporaryDirectory() as tmp:
    stage=Path(tmp)/"stage"
    a.command("dpkg-deb","--raw-extract",str(old),str(stage))
    runtime=stage/"opt/partyops"
    assert not (stage/"var/lib/partyops").exists()
    prior=json.loads((runtime/"RC1-LINUX-BUILD-ONLY.json").read_text())
    assert prior["status"]=="DIAGNOSTIC_ONLY_NOT_RELEASE" and prior["release_ready"] is False
    assert prior["onnx_source_build_provenance_complete"] is False
    a.validate_original_wps(runtime)
    a.validate_original_private_office(runtime)
    # The native file hashes and all existing application files must remain exact.
    def inventory():
        return {p.relative_to(stage).as_posix():a.sha256(p) for p in stage.rglob("*") if p.is_file() and not p.is_symlink()}
    before=inventory()
    unit=stage/"lib/systemd/system/partyops-install-verify.service"
    text=unit.read_text()
    assert text.count("ProtectSystem=strict")==1 and text.count("ReadWritePaths=/var/lib/partyops /var/log /run")==1
    # systemd 229 supports the older directory directives. Keep the filesystem
    # read-only by default; only explicitly required scratch/state paths writable.
    text=text.replace("ProtectSystem=strict","ProtectSystem=full\nReadOnlyDirectories=/").replace("ReadWritePaths=/var/lib/partyops /var/log /run","ReadWriteDirectories=/var/lib/partyops /var/log /run /tmp /var/tmp")
    unit.write_text(text)
    a.build_manifest(runtime,head,True)
    a.verify_non_office_host_abi(runtime,"2.17")
    after=inventory()
    allowed={"lib/systemd/system/partyops-install-verify.service","opt/partyops/RC1-LINUX-BUILD-ONLY.json","opt/partyops/release-manifest.json","opt/partyops/release-files.sha256"}
    assert before.keys()==after.keys(),(before.keys()-after.keys(),after.keys()-before.keys())
    changed={k for k in before if before[k]!=after[k]}
    assert changed==allowed,changed
    # Run the real current strict historical host validator against exact staged
    # bytes; no mock, no relaxing the source hash condition.
    sys.path.insert(0,str(ROOT/"backend"))
    from app import package_selftest as p
    assert p._source_formatter_architecture()=="arm64"
    host=runtime/"formatter-host/partyops-document-formatter-host"
    source=host.parent/"source-host.json"
    record=json.loads(source.read_text())
    assert p._allow_pinned_rc6_linux_preview(host,source,record), "Historical receipt contract mismatch"
    p._validate_source_formatter_record(host,None,source)
    p._validate_source_formatter_evidence(host.parent/"runtime-evidence.json",host,record["adapter"])
    print("EXACT_HISTORICAL_WPS_SOURCE_AND_EVIDENCE_VALIDATION_PASS")
    a.command("dpkg-deb","--root-owner-group","-Zxz","-z6","--build",str(stage),str(out))
    assert a.command("dpkg-deb","--field",str(out),"Version",capture=True)=="1.4.6~rc.1"
    assert "libc6 (>= 2.17)" in a.command("dpkg-deb","--field",str(out),"Depends",capture=True)
    digest=a.sha256(out)
    (out.parent/(out.name+".sha256")).write_text(f"{digest}  {out.name}\n")
    (out.parent/"diagnostic-repack-receipt.json").write_text(json.dumps({"status":"DIAGNOSTIC_ONLY_NOT_RELEASE","source_sha":head,"prior_deb_sha256":a.sha256(old),"package_sha256":digest,"changed_paths":sorted(changed),"unchanged_regular_files":len(before)-len(changed),"wps_source_and_evidence_validation":True,"onnx_source_build_provenance_complete":False,"release_ready":False},indent=2))

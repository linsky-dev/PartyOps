"""Integrate verified native ARM64 app and Office inputs; never a release."""
import hashlib
import json
import os
import pathlib
import shutil
import struct
import subprocess
import sys
import tarfile


def require(ok, reason):
    if not ok:
        raise RuntimeError(reason)


def digest(path):
    with path.open("rb") as f:
        return hashlib.file_digest(f, "sha256").hexdigest()


def one(root, name):
    paths = list(root.rglob(name))
    require(len(paths) == 1, "missing or ambiguous " + name)
    return paths[0]


def load(path):
    return json.loads(path.read_text(encoding="utf-8-sig"))


def arm64(path):
    with path.open("rb") as f:
        b = f.read(64)
        require(len(b) == 64 and b[:2] == b"MZ", "invalid PE")
        offset = struct.unpack_from("<I", b, 60)[0]
        require(64 <= offset <= 1024 * 1024, "invalid PE offset")
        f.seek(offset)
        require(f.read(6) == b"PE\0\0\x64\xaa", "not ARM64: " + path.name)


def i386(path):
    with path.open("rb") as f:
        b = f.read(64)
        require(len(b) == 64 and b[:2] == b"MZ", "invalid formatter PE")
        offset = struct.unpack_from("<I", b, 60)[0]
        require(64 <= offset <= 1024 * 1024, "invalid formatter PE offset")
        f.seek(offset)
        require(f.read(6) == b"PE\0\0\x4c\x01", "formatter host is not x86")


def pe_machine(path):
    """Return the PE Machine field; reject truncated or malformed MZ executables."""
    with path.open("rb") as f:
        header = f.read(64)
        if len(header) < 2 or header[:2] != b"MZ":
            return None
        require(len(header) == 64, "truncated PE header: " + path.name)
        offset = struct.unpack_from("<I", header, 60)[0]
        require(64 <= offset <= 1024 * 1024 and offset <= path.stat().st_size - 6,
                "invalid PE offset: " + path.name)
        f.seek(offset)
        pe = f.read(6)
    require(len(pe) == 6 and pe[:4] == b"PE\0\0", "invalid PE signature: " + path.name)
    return struct.unpack_from("<H", pe, 4)[0]


OFFICE_INSTALLER_RUNTIME_SIDECARS = {
    "System": {
        "concrt140.dll": (0x014C, "a2b04c69868b08a600518ebbad1661d38de4dd0e0a8e638c22d4641d410e50b1"),
        "msvcp140.dll": (0x014C, "97e71a3c697fb1ab3af777db39009e4602525e8c3aff0837ecc7031cba188165"),
        "msvcp140_1.dll": (0x014C, "01a58552686d0c6b9fd67a7ac81169fc0013aedf59a8efdc611f94907489a31c"),
        "msvcp140_2.dll": (0x014C, "2a5365e03cc6e78b408dfca81537f3734bf3d7cf9cc13ae33204dfbc641dbe43"),
        "msvcp140_atomic_wait.dll": (0x014C, "c4a2bae74e008a5bb2445f9078c14df9dcb03267248dfa64e7d04cdc8af5208e"),
        "msvcp140_codecvt_ids.dll": (0x014C, "a5cbecfd9b8892ec9a60e30fef7ef2158032c6d91efdfbaca87c082bcd48bfa9"),
        "vccorlib140.dll": (0x014C, "89ed5a6877a87ec3ec9fe4a0fb14dc950599f0b67318e746084a0c333a6c865f"),
        "vcruntime140.dll": (0x014C, "a9d7732a3c3de09f0601a7fa2555093dcb49f08e2fc62a86091461f0f38393ed"),
        "vcruntime140_threads.dll": (0x014C, "bb2b1d16187562376fc888059e2cbbf26c5404f6a4bb7197d1d01b970f199667"),
    },
    "System64": {
        "concrt140.dll": (0x8664, "2405355f0a58067b258f8df33c327e3a3d716eaac5a3a5aebb757842d85bd376"),
        "msvcp140.dll": (0x8664, "0f885b509a685d2bbfa652fed26b5fb31d88fbdab0a978c641d1c7b8aa460aa9"),
        "msvcp140_1.dll": (0x8664, "bfad5aef4c63a669e3c140655cdfdf395b6c979b400a447bd5dcb65ed8826c3d"),
        "msvcp140_2.dll": (0x8664, "3ea06f0ee098b4823cb79599df3780e7f23cce52c19aac31d2a0d47efe33a5e9"),
        "msvcp140_atomic_wait.dll": (0x8664, "640b2aefced484d0368eea5bdd06addd0658a3a70a49256e560d6923b404a479"),
        "msvcp140_codecvt_ids.dll": (0x8664, "f2069a52880ec885ee7f0511186100eb7fada0411a2b4948fafea7735b878a18"),
        "vccorlib140.dll": (0x8664, "19839407c3fdbc824e5bce189bf68ddf8097f12ec28b757797ffa0415c144ddd"),
        "vcruntime140.dll": (0x8664, "d5e4d9a3e835fa679450145d6a7d94e36573a509317111904d9b3712c30d9066"),
        "vcruntime140_1.dll": (0x8664, "1f2d41c4aa5db0bc33ebf7b66d72943a817d7ce6cbe880502a9403823633093f"),
        "vcruntime140_threads.dll": (0x8664, "219915cf20822f34d5e7c1fdd4e21ae7f3396881096c51036225fb8f84b47afa"),
    },
}

OFFICE_NON_ARM64_PYTHON_LAUNCHERS = {
    "program/python-core-3.13.18/lib/pip/_vendor/distlib/t32.exe": (0x014C, "6b4195e640a85ac32eb6f9628822a622057df1e459df7c17a12f97aeabc9415b"),
    "program/python-core-3.13.18/lib/pip/_vendor/distlib/t64.exe": (0x8664, "81a618f21cb87db9076134e70388b6e9cb7c2106739011b6a51772d22cae06b7"),
    "program/python-core-3.13.18/lib/pip/_vendor/distlib/w32.exe": (0x014C, "47872cc77f8e18cf642f868f23340a468e537e64521d9a3a416c8b84384d064b"),
    "program/python-core-3.13.18/lib/pip/_vendor/distlib/w64.exe": (0x8664, "7a319ffaba23a017d7b1e18ba726ba6c54c53d6446db55f92af53c279894f8ad"),
    "program/python-core-3.13.18/lib/setuptools/cli-32.exe": (0x014C, "32acc1bc543116cbe2cff10cb867772df2f254ff2634c870aef0b46c4b696fdb"),
    "program/python-core-3.13.18/lib/setuptools/cli-64.exe": (0x8664, "bbb3de5707629e6a60a0c238cd477b28f07f0066982fda953fa6fcec39073a4a"),
    "program/python-core-3.13.18/lib/setuptools/cli.exe": (0x014C, "32acc1bc543116cbe2cff10cb867772df2f254ff2634c870aef0b46c4b696fdb"),
    "program/python-core-3.13.18/lib/setuptools/gui-32.exe": (0x014C, "85dae1e95d77845f2cb59bcac3d4afe74bbe4c91a9bcc5bf4a71cd43104dbe7c"),
    "program/python-core-3.13.18/lib/setuptools/gui-64.exe": (0x8664, "3471b6140eadc6412277dbbefe3fef8c345a0f1a59776086b80a3618c3a83e3b"),
    "program/python-core-3.13.18/lib/setuptools/gui.exe": (0x014C, "85dae1e95d77845f2cb59bcac3d4afe74bbe4c91a9bcc5bf4a71cd43104dbe7c"),
}

OFFICE_ARM64_PYTHON_LAUNCHERS = {
    "program/python-core-3.13.18/lib/pip/_vendor/distlib/t64-arm.exe": "ebc4c06b7d95e74e315419ee7e88e1d0f71e9e9477538c00a93a9ff8c66a6cfc",
    "program/python-core-3.13.18/lib/pip/_vendor/distlib/w64-arm.exe": "c5dc9884a8f458371550e09bd396e5418bf375820a31b9899f6499bf391c7b2e",
    "program/python-core-3.13.18/lib/setuptools/cli-arm64.exe": "b9a7d08da880dfac8bcf548eba4b06fb59b6f09b17d33148a0f6618328926c61",
    "program/python-core-3.13.18/lib/setuptools/gui-arm64.exe": "e694f4743405c8b5926ff457db6fe7f1a12dec7c16a9c3864784d3f4e07ae097",
}

EXPECTED_ARM64_VC_REDIST_SHA256 = "3c81bcf5b06156858362400d7066f65ece38e8accb5e687fc65bef5735f31ffc"


def _verify_office_pe(path, expected_machine, expected_sha256, label):
    require(path.is_file() and not path.is_symlink(), label + " missing or linked")
    machine = pe_machine(path)
    require(machine == expected_machine, label + " architecture mismatch")
    actual_sha256 = digest(path)
    require(actual_sha256 == expected_sha256, label + " SHA256 mismatch")
    return {
        "machine": f"0x{machine:04x}",
        "sha256": actual_sha256,
        "size": path.stat().st_size,
    }


def prune_office_installer_artifacts(
    office,
    *,
    sidecar_manifest=None,
    non_arm64_launchers=None,
    arm64_launchers=None,
):
    """Remove only hash-pinned MSI sidecars and non-ARM64 Python launcher templates."""
    sidecar_manifest = OFFICE_INSTALLER_RUNTIME_SIDECARS if sidecar_manifest is None else sidecar_manifest
    non_arm64_launchers = OFFICE_NON_ARM64_PYTHON_LAUNCHERS if non_arm64_launchers is None else non_arm64_launchers
    arm64_launchers = OFFICE_ARM64_PYTHON_LAUNCHERS if arm64_launchers is None else arm64_launchers

    sidecar_directories = []
    removed = []
    for directory_name, files in sidecar_manifest.items():
        directory = office / directory_name
        require(directory.is_dir() and not directory.is_symlink(),
                "missing or linked Office installer sidecar directory: " + directory_name)
        entries = list(directory.iterdir())
        require(all(item.is_file() and not item.is_symlink() for item in entries)
                and {item.name for item in entries} == set(files),
                "unexpected Office installer sidecar contents: " + directory_name)
        for name, (machine, expected_sha256) in files.items():
            path = directory / name
            row = _verify_office_pe(path, machine, expected_sha256, directory_name + "/" + name)
            row["path"] = directory_name + "/" + name
            removed.append(row)
        sidecar_directories.append(directory)

    launcher_paths = []
    for relative, (machine, expected_sha256) in non_arm64_launchers.items():
        rel = pathlib.PurePosixPath(relative)
        require(not rel.is_absolute() and ".." not in rel.parts and "\\" not in relative,
                "unsafe Office launcher path")
        path = office.joinpath(*rel.parts)
        row = _verify_office_pe(path, machine, expected_sha256, relative)
        row["path"] = relative
        removed.append(row)
        launcher_paths.append(path)

    preserved = []
    for relative, expected_sha256 in arm64_launchers.items():
        rel = pathlib.PurePosixPath(relative)
        require(not rel.is_absolute() and ".." not in rel.parts and "\\" not in relative,
                "unsafe ARM64 Office launcher path")
        path = office.joinpath(*rel.parts)
        row = _verify_office_pe(path, 0xAA64, expected_sha256, relative)
        row["path"] = relative
        preserved.append(row)

    for directory in sidecar_directories:
        shutil.rmtree(directory)
    for path in launcher_paths:
        path.unlink()

    return {
        "status": "PASS_HASH_VERIFIED_OFFICE_INSTALLER_ARTIFACT_PRUNE",
        "removed_count": len(removed),
        "removed": removed,
        "preserved_arm64_launcher_count": len(preserved),
        "preserved_arm64_launchers": preserved,
        "release_ready": False,
    }


def audit_bundle_pe_architectures(bundle):
    """Win10 ARM64 supports x86 emulation, not x64; x86 PE is confined to formatter-host."""
    rows = []
    for path in sorted(bundle.rglob("*")):
        if not path.is_file():
            continue
        machine = pe_machine(path)
        if machine is None:
            continue
        relative = path.relative_to(bundle).as_posix()
        if relative.startswith("formatter-host/"):
            require(machine == 0x014C,
                    f"unexpected PE architecture 0x{machine:04x}: {relative}; formatter helpers must be x86")
            architecture = "x86"
        else:
            require(machine == 0xAA64,
                    f"unexpected PE architecture 0x{machine:04x}: {relative}; native ARM64 required")
            architecture = "arm64"
        rows.append({
            "path": relative,
            "architecture": architecture,
            "machine": f"0x{machine:04x}",
            "sha256": digest(path),
            "size": path.stat().st_size,
        })
    require(len(rows) >= 9, "ARM64_PE_ARCHITECTURE_AUDIT_TOO_FEW_FILES")
    return rows


def build_integration_receipt(receipt, pdf_sha256, win10_x86_formatter):
    """Build the pre-CRT integration receipt; final PE status is filled by a later gate."""
    integration = {
        "status": (
            "ARM64_NATIVE_APP_X86_DOTNET48_FORMATTER_HOST_INTEGRATION_PASS_BUILD_ONLY"
            if win10_x86_formatter else "ARM64_NATIVE_APP_OFFICE_INTEGRATION_PASS_BUILD_ONLY"
        ),
        "source_commit": receipt["source_commit"],
        "pdf_sha256": pdf_sha256,
        "pe_architecture_audit": "PENDING_POST_CRT_ISOLATION",
        "installer_created": False,
        "release_ready": False,
        "update_channel_enabled": False,
    }
    if win10_x86_formatter:
        integration.update({
            "formatter_host_architecture": "x86",
            "formatter_target_framework": "v4.8",
            "windows10_arm64_tested": False,
            "windows11_arm64_x86_emulation_proxy_tested": True,
            "real_wps_tested": False,
        })
    return integration


def main():
    args = list(sys.argv[1:])
    win10_x86_formatter = "--win10-x86-formatter" in args
    if win10_x86_formatter:
        args.remove("--win10-x86-formatter")
    require(len(args) == 9, "expected app, office, output, sqlite, ocr, ai, formatter, repo, VC redist inputs")
    a, o, out = (pathlib.Path(x).resolve() for x in args[:3])
    out.mkdir(parents=True, exist_ok=False)
    receipt = load(one(a, "receipt.json"))
    require(receipt["source_commit"] == os.environ["SOURCE_SHA"]
            and receipt["status"] == "ARM64_COMPLETE_APP_ENTRIES_ONLY"
            and receipt["full_pdf_layout"] is True and receipt["wizard_gui_passed"] is True
            and receipt["release_ready"] is False, "app receipt")
    names = {"PartyOps.exe", "PartyOpsAgent.exe", "PartyOpsWizard.exe", "PartyOpsUpdater.exe",
             "PartyOpsLauncher.exe", "PartyOpsDataCleanup.exe", "PartyOpsFileOpen.exe",
             "PartyOpsService.exe", "PartyOpsUpdaterService.exe"}
    require({x["name"] for x in receipt["entries"]} == names and len(receipt["entries"]) == 9, "entry closure")
    app = one(a, "PartyOps.exe").parent
    for row in receipt["entries"]:
        p = app / row["name"]
        require(digest(p) == row["sha256"], "app hash")
        arm64(p)
    require(not any(p.is_symlink() or getattr(p.lstat(), "st_file_attributes", 0) & 0x400
                    for p in app.rglob("*")), "linked input")
    bundle = out / "candidate"
    shutil.copytree(app, bundle)
    evidence = load(one(o, "SOURCE.json"))
    require(evidence["scope"] == "WINDOWS_ARM64_VERIFIED_OFFICIAL_LIBREOFFICE_RUNTIME_DOCX_TO_PDF_BUILD_ONLY"
            and evidence["official_msi_version"] == "26.8.3"
            and evidence["official_msi_sha256"] == "8ee2ef81ca4103d3eeb06ca9f4ef0b5cbb83357d21d14a449f767bfb29183158"
            and evidence["official_msi_authenticode"] == "Valid" and evidence["native_docx_to_pdf"] == "PASS"
            and evidence["release_ready"] is False, "office receipt")
    archive = one(o, "libreoffice-arm64-26.8.3-verified-input.tar.gz")
    declared = one(o, archive.name + ".sha256").read_text(encoding="ascii").split()
    require(len(declared) == 2 and declared[1] == archive.name and digest(archive) == declared[0], "office archive hash")
    office = bundle / "office-runtime"
    office.mkdir()
    with tarfile.open(archive, "r:gz") as tar:
        members = tar.getmembers()
        require(len(members) < 100000 and sum(m.size for m in members) < 4 * 1024**3, "archive bounds")
        for m in members:
            require(m.isfile() or m.isdir(), "non-regular member")
            require("\\" not in m.name and ":" not in m.name and not pathlib.PurePosixPath(m.name).is_absolute()
                    and ".." not in pathlib.PurePosixPath(m.name).parts, "archive traversal")
        tar.extractall(office, filter="data")
    office_prune = prune_office_installer_artifacts(office)
    for name, field in (("soffice.exe", "office_executable_sha256"), ("soffice.com", "office_cli_sha256")):
        p = office / "program" / name
        arm64(p)
        require(digest(p) == evidence[field], "office executable hash")
    arm64(office / "program/soffice.bin")
    (out / "office-input-evidence.json").write_text(json.dumps(evidence, indent=2), encoding="utf-8")
    (out / "app-input-evidence.json").write_text(json.dumps(receipt, indent=2), encoding="utf-8")
    rows = [{"path": p.relative_to(bundle).as_posix(), "sha256": digest(p), "size": p.stat().st_size}
            for p in sorted(bundle.rglob("*")) if p.is_file()]
    (out / "candidate-inventory.json").write_text(json.dumps({
        "app_source_commit": receipt["source_commit"], "office_source_commit": evidence["source_commit"],
        "architecture": "arm64", "files": rows, "status": "INTEGRATED_INPUTS_ONLY",
        "installer_created": False, "release_ready": False, "update_channel_enabled": False,
        "remaining": ["OCR", "SQLite pinned runtime", "formatter and .NET", "local AI", "installer and package identity", "target OS acceptance"]
    }, indent=2), encoding="utf-8")
    sqlite_input, ocr_input, ai_input, formatter_input, repo, vc_redist_input = (
        pathlib.Path(x).resolve() for x in args[3:]
    )
    vc_redist_evidence = load(vc_redist_input.parent / "vc-redist-evidence.json")
    require(vc_redist_input.is_file()
            and digest(vc_redist_input) == EXPECTED_ARM64_VC_REDIST_SHA256
            and vc_redist_evidence.get("source") == "https://aka.ms/vc14/vc_redist.arm64.exe"
            and vc_redist_evidence.get("sha256") == EXPECTED_ARM64_VC_REDIST_SHA256
            and vc_redist_evidence.get("signature_status") == "Valid"
            and "O=Microsoft Corporation" in vc_redist_evidence.get("signer", ""),
            "Microsoft ARM64 VC redistributable provenance")
    installer_prerequisites = out / "installer-prerequisites"
    installer_prerequisites.mkdir()
    shutil.copy2(vc_redist_input, installer_prerequisites / "vc_redist.arm64.exe")
    (installer_prerequisites / "vc-redist-evidence.json").write_text(
        json.dumps(vc_redist_evidence, indent=2), encoding="utf-8"
    )
    sqlite = load(one(sqlite_input, "SOURCE.json"))
    require(sqlite["architecture"] == "arm64" and sqlite["version"] == "3.53.4"
            and sqlite["status"] == "NATIVE_SQLITE_INPUT_PASS_ONLY" and not sqlite["release_ready"], "SQLite receipt")
    dll = one(sqlite_input, "sqlite3.dll")
    arm64(dll)
    require(digest(dll) == sqlite["dll_sha256"], "SQLite hash")
    for target in (bundle / "sqlite3.dll", bundle / "_internal/sqlite3.dll"):
        shutil.copy2(dll, target)
    ocr = load(one(ocr_input, "SOURCE.json"))
    require(ocr["architecture"] == "arm64" and ocr["version"] == "5.5.4"
            and ocr["status"] == "NATIVE_OCR_ENGLISH_RECOGNITION_PASS"
            and not ocr["release_ready"], "OCR receipt")
    ocr_runtime = one(ocr_input, "SOURCE.json").parent
    engine = ocr_runtime / "bin/tesseract.exe"
    arm64(engine)
    require(digest(engine) == ocr["engine_sha256"], "OCR hash")
    for name, h in ocr["models"].items():
        require(pathlib.Path(name).name == name and digest(ocr_runtime / "tessdata" / name) == h, "OCR model hash")
    shutil.copytree(ocr_runtime, bundle / "ocr")
    ai = load(one(ai_input, "SOURCE.json"))
    require(ai["architecture"] == "arm64" and ai["tag"] == "b10331"
            and ai["status"] == "NATIVE_RUNTIME_VERSION_HELP_PASS" and not ai["release_ready"], "AI receipt")
    server = one(ai_input, "llama-server.exe")
    for row in ai["files"]:
        name = row["name"]
        require(pathlib.Path(name).name == name, "AI path")
        p = server.parent / name
        arm64(p)
        require(digest(p) == row["sha256"] and not (bundle / name).exists(), "AI hash or collision")
        shutil.copy2(p, bundle / name)
    # Preserve upstream notices as delivered in the exact hash-verified archive.
    ai_notices = bundle / "licenses/llama-b10331"
    ai_notices.mkdir(parents=True)
    for p in server.parent.iterdir():
        if p.is_file() and p.name.lower().startswith(("license", "notice")):
            shutil.copy2(p, ai_notices / p.name)
    formatter = load(one(formatter_input, "receipt.json"))
    formatter_root = one(formatter_input, "source-host.json").parent
    formatter_host = formatter_root / "PartyOps.DocumentFormatter.Host.exe"
    formatter_record = load(formatter_root / "source-host.json")
    if win10_x86_formatter:
        require(formatter["source_commit"] == os.environ["SOURCE_SHA"]
                and formatter["status"] == "WINDOWS_ARM64_WIN10_X86_FORMATTER_HOST_EMULATION_PASS_ONLY"
                and formatter["x86_build_selftest_passed"] is True
                and formatter["x86_emulation_probe"] is True
                and formatter["native_clr_probe"] is False
                and formatter["windows10_arm64_tested"] is False
                and formatter["real_wps_tested"] is False
                and formatter["release_ready"] is False, "Win10 ARM64 x86 formatter receipt")
        require(formatter_record["platform"] == "windows"
                and formatter_record["architecture"] == "x86"
                and formatter_record["adapter"] == "dotnet-framework-com-source"
                and formatter_record["source_project"] == "PartyOps.DocumentFormatter.AddIn"
                and len(formatter_record["features"]) == 6
                and formatter_record["capabilities"] == 25, "x86 formatter source record")
        i386(formatter_host)
    else:
        require(formatter["source_commit"] == "5ea9c6a128f3d8aa71ff77e7e549f4fbd6115fdb"
                and formatter["status"] == "WINDOWS_ARM64_ANYCPU_FORMATTER_HOST_SELFTEST_PASS_ONLY"
                and formatter["native_clr_probe"] and not formatter["release_ready"], "formatter receipt")
    require(digest(formatter_host) == formatter["host_sha256"], "formatter hash")
    shutil.copytree(formatter_root, bundle / "formatter-host")
    for relative in ("packaging/windows/partyops.ico", "packaging/uos/update-public-key.txt"):
        p = repo / relative
        shutil.copy2(p, bundle / p.name)
    images = [p for p in repo.rglob("partyops-1024.png") if p.is_file() and ".git" not in p.parts]
    require(images and len({digest(p) for p in images}) == 1, "brand asset missing or ambiguous")
    shutil.copy2(images[0], bundle / "partyops-1024.png")
    for name in ("README.md", "CHANGELOG.md", "LICENSE", "THIRD_PARTY_NOTICES.md"):
        shutil.copy2(repo / name, bundle / name)

    # The strict whole-bundle PE audit runs after the separately proven unused
    # x64 CRT has been isolated from _internal. Do not run it before that gate.
    if win10_x86_formatter:
        qa_note = (
            "Unsigned Windows ARM64 QA candidate using an x86 .NET Framework 4.8 formatter helper. "
            "Windows 10 ARM64 guest and real WPS NOT accepted; Windows 11 ARM64 x86 emulation is proxy only. "
            "Production update channel disabled. No production use.\n"
        )
    else:
        qa_note = (
            "Unsigned Windows 11 ARM64 QA only. Production update channel disabled. "
            "Native WPS and Windows 10 ARM64 NOT accepted. No production use.\n"
        )
    (bundle / "QA-CANDIDATE-ONLY.txt").write_text(qa_note, encoding="utf-8")
    for name, value in (("sqlite", sqlite), ("ocr", ocr), ("ai", ai), ("formatter", formatter)):
        (out / (name + "-input.json")).write_text(json.dumps(value, indent=2), encoding="utf-8")
    converted = out / "converted"
    converted.mkdir()
    fixture = repo / "backend/tests/fixtures/document-formatter-source/input-manual-break.docx"
    profile = (out / "office-profile").as_uri()
    subprocess.check_call([str(office / "program/soffice.com"), "-env:UserInstallation=" + profile,
                           "--headless", "--convert-to", "pdf", "--outdir", str(converted), str(fixture)], timeout=180)
    pdf = converted / "input-manual-break.pdf"
    require(pdf.stat().st_size > 1000 and pdf.read_bytes()[:5] == b"%PDF-", "invalid converted PDF")
    office_prune.update({
        "source_archive_sha256": declared[0],
        "native_docx_to_pdf_after_pruning": "PASS",
        "converted_pdf_sha256": digest(pdf),
        "release_ready": False,
    })
    (out / "office-runtime-prune-audit.json").write_text(
        json.dumps(office_prune, indent=2), encoding="utf-8"
    )
    result = subprocess.run([str(bundle / "PartyOps.exe"), "--account-recovery", "--help"], capture_output=True, timeout=90)
    (out / "recovery-help.txt").write_bytes(result.stdout)
    (out / "recovery-stderr.txt").write_bytes(result.stderr)
    require(result.returncode == 0 and b"desktop-reset" in result.stdout, "frozen recovery")
    integration = build_integration_receipt(receipt, digest(pdf), win10_x86_formatter)
    (out / "integration-receipt.json").write_text(json.dumps(integration, indent=2), encoding="utf-8")


if __name__ == "__main__":
    main()

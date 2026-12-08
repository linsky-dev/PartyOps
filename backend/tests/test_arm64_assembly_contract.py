"""Regression coverage for the ARM64 packaging receipt's deferred PE audit gate."""

from __future__ import annotations

import runpy
from pathlib import Path


REPOSITORY_ROOT = Path(__file__).resolve().parents[2]
ASSEMBLER = runpy.run_path(str(REPOSITORY_ROOT / "scripts" / "rc1_arm64_assemble_installer.py"))
build_integration_receipt = ASSEMBLER["build_integration_receipt"]


def test_win10_arm64_receipt_defers_strict_pe_audit_until_after_crt_isolation() -> None:
    receipt = {"source_commit": "a" * 40}

    result = build_integration_receipt(receipt, "b" * 64, True)

    assert result == {
        "status": "ARM64_NATIVE_APP_X86_DOTNET48_FORMATTER_HOST_INTEGRATION_PASS_BUILD_ONLY",
        "source_commit": "a" * 40,
        "pdf_sha256": "b" * 64,
        "pe_architecture_audit": "PENDING_POST_CRT_ISOLATION",
        "installer_created": False,
        "release_ready": False,
        "update_channel_enabled": False,
        "formatter_host_architecture": "x86",
        "formatter_target_framework": "v4.8",
        "windows10_arm64_tested": False,
        "windows11_arm64_x86_emulation_proxy_tested": True,
        "real_wps_tested": False,
    }


def test_standard_arm64_receipt_does_not_claim_win10_formatter_emulation() -> None:
    receipt = {"source_commit": "c" * 40}

    result = build_integration_receipt(receipt, "d" * 64, False)

    assert result == {
        "status": "ARM64_NATIVE_APP_OFFICE_INTEGRATION_PASS_BUILD_ONLY",
        "source_commit": "c" * 40,
        "pdf_sha256": "d" * 64,
        "pe_architecture_audit": "PENDING_POST_CRT_ISOLATION",
        "installer_created": False,
        "release_ready": False,
        "update_channel_enabled": False,
    }


import hashlib
import struct

import pytest


prune_office_installer_artifacts = ASSEMBLER["prune_office_installer_artifacts"]

audit_bundle_pe_architectures = ASSEMBLER["audit_bundle_pe_architectures"]


def _seed_arm64_candidate(bundle: Path) -> None:
    for index in range(9):
        _write_contract_pe(bundle / f"PartyOpsEntry{index}.exe", 0xAA64)


def test_strict_bundle_pe_audit_allows_only_isolated_x86_formatter(tmp_path: Path) -> None:
    bundle = tmp_path / "candidate"
    _seed_arm64_candidate(bundle)
    formatter = bundle / "formatter-host" / "PartyOps.DocumentFormatter.Host.exe"
    _write_contract_pe(formatter, 0x014C)

    rows = audit_bundle_pe_architectures(bundle)

    assert len(rows) == 10
    assert sum(row["architecture"] == "arm64" for row in rows) == 9
    assert sum(row["architecture"] == "x86" for row in rows) == 1
    assert next(row for row in rows if row["architecture"] == "x86")["path"].startswith(
        "formatter-host/"
    )


def test_strict_bundle_pe_audit_rejects_x86_outside_formatter_host(tmp_path: Path) -> None:
    bundle = tmp_path / "candidate"
    _seed_arm64_candidate(bundle)
    _write_contract_pe(bundle / "office-runtime" / "python" / "t32.exe", 0x014C)

    with pytest.raises(RuntimeError, match="unexpected PE architecture 0x014c"):
        audit_bundle_pe_architectures(bundle)


@pytest.mark.parametrize("machine", [0x8664, 0xA641, 0xA64E])
def test_strict_bundle_pe_audit_rejects_x64_arm64ec_and_arm64x(
    tmp_path: Path, machine: int
) -> None:
    bundle = tmp_path / "candidate"
    _seed_arm64_candidate(bundle)
    _write_contract_pe(bundle / "formatter-host" / "unexpected.exe", machine)

    with pytest.raises(RuntimeError, match="unexpected PE architecture"):
        audit_bundle_pe_architectures(bundle)


def test_strict_bundle_pe_audit_rejects_malformed_pe_signature(tmp_path: Path) -> None:
    bundle = tmp_path / "candidate"
    _seed_arm64_candidate(bundle)
    malformed = bundle / "office-runtime" / "malformed.exe"
    malformed.parent.mkdir(parents=True, exist_ok=True)
    data = bytearray(256)
    data[:2] = b"MZ"
    struct.pack_into("<I", data, 60, 128)
    data[128:134] = b"NOPE\x00\x00"
    malformed.write_bytes(data)

    with pytest.raises(RuntimeError, match="invalid PE signature"):
        audit_bundle_pe_architectures(bundle)


def _write_contract_pe(path: Path, machine: int) -> str:
    path.parent.mkdir(parents=True, exist_ok=True)
    data = bytearray(256)
    data[:2] = b"MZ"
    struct.pack_into("<I", data, 60, 128)
    data[128:134] = b"PE\0\0" + machine.to_bytes(2, "little")
    path.write_bytes(data)
    return hashlib.sha256(data).hexdigest()


def test_office_pruning_removes_only_hash_verified_non_native_payloads(tmp_path: Path) -> None:
    office = tmp_path / "office"
    sidecar = office / "System" / "msvcp140.dll"
    x86_launcher = office / "program/python-core-3.13.18/lib/pip/_vendor/distlib/t32.exe"
    arm64_launcher = office / "program/python-core-3.13.18/lib/pip/_vendor/distlib/t64-arm.exe"
    sidecar_hash = _write_contract_pe(sidecar, 0x014C)
    x86_hash = _write_contract_pe(x86_launcher, 0x014C)
    arm64_hash = _write_contract_pe(arm64_launcher, 0xAA64)

    receipt = prune_office_installer_artifacts(
        office,
        sidecar_manifest={"System": {"msvcp140.dll": (0x014C, sidecar_hash)}},
        non_arm64_launchers={
            "program/python-core-3.13.18/lib/pip/_vendor/distlib/t32.exe": (0x014C, x86_hash)
        },
        arm64_launchers={
            "program/python-core-3.13.18/lib/pip/_vendor/distlib/t64-arm.exe": arm64_hash
        },
    )

    assert receipt["status"] == "PASS_HASH_VERIFIED_OFFICE_INSTALLER_ARTIFACT_PRUNE"
    assert receipt["removed_count"] == 2
    assert receipt["preserved_arm64_launcher_count"] == 1
    assert not (office / "System").exists()
    assert not x86_launcher.exists()
    assert arm64_launcher.is_file()


def test_office_pruning_fails_closed_on_unexpected_installer_sidecar(tmp_path: Path) -> None:
    office = tmp_path / "office"
    sidecar = office / "System" / "msvcp140.dll"
    sidecar_hash = _write_contract_pe(sidecar, 0x014C)
    unexpected = office / "System" / "unexpected.dll"
    unexpected.write_bytes(b"not part of the pinned sidecar set")

    with pytest.raises(RuntimeError, match="unexpected Office installer sidecar contents"):
        prune_office_installer_artifacts(
            office,
            sidecar_manifest={"System": {"msvcp140.dll": (0x014C, sidecar_hash)}},
            non_arm64_launchers={},
            arm64_launchers={},
        )

    assert sidecar.is_file()
    assert unexpected.is_file()


def test_office_pruning_fails_closed_on_launcher_hash_mismatch(tmp_path: Path) -> None:
    office = tmp_path / "office"
    launcher = office / "program/python-core-3.13.18/lib/pip/_vendor/distlib/t32.exe"
    _write_contract_pe(launcher, 0x014C)

    with pytest.raises(RuntimeError, match="SHA256 mismatch"):
        prune_office_installer_artifacts(
            office,
            sidecar_manifest={},
            non_arm64_launchers={
                "program/python-core-3.13.18/lib/pip/_vendor/distlib/t32.exe": (0x014C, "0" * 64)
            },
            arm64_launchers={},
        )

    assert launcher.is_file()


def test_installed_smoke_exercises_office_conversion_after_vc_runtime_install() -> None:
    smoke = (REPOSITORY_ROOT / "scripts/rc1-windows10-arm64-converged-smoke.ps1").read_text(encoding="utf-8")

    assert "msvcp140_2.dll" in smoke
    assert "office-runtime/program/soffice.com" in smoke
    assert "--convert-to','pdf'" in smoke
    assert "installed_office_conversion_passed" in smoke
    assert "installed_office_pdf_sha256" in smoke


def test_win10_arm64_installer_installs_and_verifies_native_vc_runtime() -> None:
    installer = (REPOSITORY_ROOT / "packaging/windows/PartyOps.iss").read_text(encoding="utf-8")
    workflow = (REPOSITORY_ROOT / ".github/workflows/cloud-rc1-arm64-win10-formatter-compat.yml").read_text(encoding="utf-8")

    assert 'Source: "{#PrerequisiteRoot}\\vc_redist.arm64.exe"; Flags: dontcopy solidbreak' in installer
    assert "ExtractTemporaryFile('vc_redist.arm64.exe')" in installer
    assert "EnsureWindowsArm64VCRuntime(NeedsRestart, RegistryError)" in installer
    assert "HKLM64" in installer
    assert "msvcp140_2.dll" in installer
    assert "3c81bcf5b06156858362400d7066f65ece38e8accb5e687fc65bef5735f31ffc" in workflow
    assert "Get-AuthenticodeSignature" in workflow
    assert "WINDOWS11_ARM64_X86_BOOTSTRAPPER_PROXY_PASS" in workflow


def test_win10_arm64_target_preflight_is_non_destructive_and_fail_closed() -> None:
    script = (REPOSITORY_ROOT / "scripts/rc1-windows10-arm64-target-preflight.ps1").read_text(encoding="utf-8")

    for required in (
        "ExpectedSourceCommit",
        "ValidatePattern('^[0-9a-f]{40}$')",
        "TARGET_WINDOWS10_22H2_ARM64_REQUIRED",
        "arm64-win10-qa",
        "RegistryView]::Registry32",
        "TARGET_DOTNET48_X86_REQUIRED",
        "TARGET_MANIFEST_PATH_ESCAPES_INSTALL_ROOT",
        "TARGET_MANIFEST_FILE_HASH_MISMATCH",
        "TARGET_PACKAGE_PE_MUST_BE_ARM64",
        "TARGET_FORMATTER_PE_MUST_BE_X86",
        "Invoke-FormatterSelfTest -FormatterPath $formatterExe",
        "IsWow64Process2",
        "formatter_x86_emulation_tested",
        "formatter_process_machine",
        "formatter_selftest_passed",
        "wps_com_activation_tested = $false",
        "real_wps_formatting_tested = $false",
        "network_access_used = $false",
        "[IO.Directory]::Delete($tempRoot, $true)",
    ):
        assert required in script

    assert "Start-Process -FilePath $FormatterPath" in script
    for forbidden in ("Remove-Item", "Set-ItemProperty", "Invoke-WebRequest", "Invoke-RestMethod", "Get-AuthenticodeSignature"):
        assert forbidden not in script

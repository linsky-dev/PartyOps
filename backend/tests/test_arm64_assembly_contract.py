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

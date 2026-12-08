# Windows 10 ARM64 compatibility path (QA)

## Scope

Target: Windows 10 22H2 ARM64 (build 19045) and later Windows ARM64 systems.

This is a separate QA package profile. It does not replace the existing Windows 11 ARM64 native .NET Framework 4.8.1 candidate and does not enable a production update channel.

## Runtime architecture

- PartyOps main application and native runtime dependencies remain ARM64.
- The existing C# formatter source remains unchanged and targets .NET Framework 4.8.
- The formatter host is built as x86 and runs through Windows on Arm x86 emulation.
- WPS must be installed as a compatible x86 desktop application for this path.
- The installer checks the x86 .NET Framework registry view and requires Release >= 528372 (the .NET Framework 4.8 release value used by Windows 10 22H2).
- No x64-only user-mode dependency may be introduced into this package; Windows 10 on Arm does not provide x64 application emulation.

## Why this split is required

Microsoft documents that Windows 10 on Arm supports x86 emulation, while x64 emulation is available only on Windows 11. Microsoft also documents that .NET Framework 4.8.1 support on Windows on Arm starts with Windows 11. The Windows 10 ARM64 formatter therefore uses the x86 .NET Framework 4.8 host rather than the Windows 11 ARM64 .NET Framework 4.8.1 host.

References:

- https://learn.microsoft.com/en-us/windows/arm/apps-on-arm-x86-emulation
- https://learn.microsoft.com/en-us/dotnet/framework/lifecycle/faq/dotnet-framework
- https://learn.microsoft.com/en-us/dotnet/framework/install/versions-and-dependencies

## Acceptance gates

| Gate | Required evidence | Current status |
|---|---|---|
| Original formatter source | Locked snapshot and unchanged formatter business rules | Reused unchanged |
| x86/.NET 4.8 host build | x86 PE, source-host hash, six-feature host self-test | PASS in run 47765376712 |
| ARM64 x86 emulation | IsWow64Process2: process I386, native ARM64; .NET 4.8 x86 registry view; host self-test | PASS on Windows 11 ARM64 proxy only |
| Package identity | Native ARM64 main executable, arm64-win10-qa, build >= 19045 | Contract PASS; real Windows 10 guest still pending |
| Installer smoke | Install, installed manifest/hash, native entrypoints, startup, launcher preflight, uninstall | PASS on ephemeral Windows 11 ARM64 runner only |
| Windows 10 ARM64 guest | Real Windows 10 22H2 ARM64 install/upgrade/rollback | NOT TESTED |
| Real WPS automation | x86 WPS, golden document and six functions / 25 capabilities | NOT TESTED |
| Release signing and update channel | Formal signing, complete target-OS acceptance | Disabled |

A Windows 11 ARM64 hosted runner is only an x86-emulation proxy. Its success must never be reported as Windows 10 ARM64 acceptance.

## Lifecycle warning

Windows 10 22H2 reached end of support on 2025-10-14 for ordinary Home/Pro servicing. Any deployment must separately account for applicable ESU or LTSC servicing status and organizational security requirements.


## Latest cloud validation · 2026-12-07

Source commit: `bdfc7a4ee47cb465b2d8075d865a682dd7f68b3a`

- [GitHub Actions run 47765376712](https://github.com/linsky-dev/PartyOps/actions/runs/47765376712) completed successfully.
- The unchanged C# formatter source built as an x86/.NET Framework 4.8 host. The native Windows 11 ARM64 runner confirmed x86 emulation through `IsWow64Process2`, checked the 32-bit .NET Framework registry view (Release >= 528372), and passed the formatter host self-test.
- The full native ARM64 backend regression completed with **2,684 passed, 41 skipped**; the configured line/branch coverage gate (95%/92%) passed.
- The unsigned candidate installer was created and then installed into a unique temporary directory on an ephemeral Windows 11 ARM64 runner. Installed manifest and binary hashes, nine native ARM64 application entrypoints, frozen startup self-test, launcher manifest preflight, x86 formatter emulation, and uninstall all passed.
- Candidate artifact: [RC1-Windows10-ARM64-UNSIGNED-EXE-BUILD-ONLY](https://github.com/linsky-dev/PartyOps/actions/runs/47765376712/artifacts/16038741886) (443,224,107 bytes; temporary GitHub Actions artifact).

The candidate receipt deliberately remains `release_ready=false`, `windows10_arm64_tested=false`, `real_wps_tested=false`, and `update_channel_enabled=false`. The Windows 11 ARM64 runner is only an emulation/installer proxy. It does **not** prove Windows 10 ARM64 installation, upgrade, rollback, or real WPS automation. Do not publish or distribute this unsigned build-only artifact as a supported Windows 10 ARM64 release.

A lightweight contract-test workflow now runs the Windows ARM64 package identity, Inno Setup profile, formatter-host routing, and assembly-receipt tests without rebuilding the 443 MB installer when only contract tests or this document change. Architecture contract run [47802215739](https://github.com/linsky-dev/PartyOps/actions/runs/47802215739) passed (**75 tests**); the latest combined formatter-routing and receipt regression run [47817891168](https://github.com/linsky-dev/PartyOps/actions/runs/47817891168) passed (**111 tests**). The added negative cases explicitly reject ARM64X and malformed PE signatures as well as x64 and misplaced x86 images. The receipt regression proves the pre-CRT integration report does not reference the strict PE result before the post-CRT audit has produced it.


## Latest exact-source rebuild · run 47799563669

- Windows x64 full backend regression: **2,685 passed, 41 skipped**.
- Coverage: **96.24% line / 92.11% branch**, above the 95% / 92% gates.
- The candidate lock was built in a disposable project; production files and the production lock remained unchanged; `release_ready=false`.
- Native Windows ARM64 full-PDF integration is still in progress. The currently running stage builds the pinned ARM64 crypto runtime and installs the candidate dependency closure. The installer/PE-audit/install-smoke stages have not yet run for this rebuild.

## Hosted validation boundary

GitHub's [published hosted-runner matrix](https://docs.github.com/en/actions/reference/runners/github-hosted-runners) currently lists Windows ARM64 only as Windows 11 ARM64 (`windows-11-arm` / `windows-11-vs2026-arm`); it does not list a Windows 10 ARM64 hosted image. Microsoft's [Azure Windows-on-Arm VM quickstart](https://learn.microsoft.com/en-us/windows/arm/create-arm-vm) and [Windows 11 Arm ISO guidance](https://learn.microsoft.com/en-us/windows/arm/iso) likewise describe Windows 11 Arm64 VMs. Therefore a hosted Windows 11 ARM64 pass remains a proxy for x86 emulation and installer behavior, not a substitute for a Windows 10 22H2 ARM64 guest. The final package remains build-only until a real Windows 10 ARM64 device or a verified Windows 10 ARM64 guest runs installation, upgrade, rollback, x86 WPS COM automation, and golden-document parity.

## Required real-device acceptance sequence

Do not mark the Win10 ARM64 profile supported until all of the following are captured from the same disposable Windows 10 ARM64 guest/device and bound to the exact candidate SHA-256:

1. **Host identity** — Windows 10 22H2 build 19045, native OS architecture ARM64, and native PartyOps PE machine ARM64. Record `IsWow64Process2` results for the formatter host as process I386 / native ARM64.
2. **Runtime prerequisites** — x86 .NET Framework 4.8 registry view reports Release >= 528372; no x64-only PE exists in the installed PartyOps runtime; the complete installed manifest and every installed file hash verify.
3. **WPS x86 identity** — the installed WPS executable is a validly signed x86 PE, its 32-bit COM registration resolves to that same executable, and the COM server starts from the x86 formatter process. A 64-bit registry lookup alone is not proof.
4. **Installation lifecycle** — fresh install to the default path, fresh install to a non-default path, upgrade over the prior supported PartyOps version without uninstalling first, preserve user data, rollback, and clean uninstall. Include the case where a previously configured drive/path no longer exists.
5. **Product runtime** — launcher, startup preflight, local-only operation, personal mode, account recovery, data directory selection, database migration, file import/export, and backup/restore pass without requiring network access after installation.
6. **Real formatter parity** — use the existing locked source and golden DOCX fixtures. Exercise all six formatter features and all 25 declared capabilities through the installed PartyOps path; compare the resulting DOCX semantic signature and PDF page count, page dimensions, and page pixels with the approved golden output.
7. **Negative tests** — block Windows builds below 19045, missing x86 .NET 4.8, absent/ambiguous WPS COM registration, x64 or ARM64EC payloads, tampered manifest/files, and attempts to use the production update channel.

The evidence bundle must include OS/build/architecture, candidate installer SHA-256, installed manifest and PE audit, formatter/WPS process architecture proof, WPS signer/version/COM identity, test receipts, and redacted logs. Do not include user documents, passwords, recovery codes, or private business data.

## x64 CRT isolation order

The nine-entry native application-only artifact contained one known x64 `vcruntime140_1.dll` in `_internal` (SHA-256 `47b622f5d31d62c5609d2b439ceab507ab3dda8f212969f8a5c968a04f3c3ec5`). This is not an allowed Win10 ARM64 runtime dependency. The existing CRT import auditor is the only permitted path to remove it: it verifies the exact known hash, scans regular and delay-loaded imports, blocks if any PE imports it, verifies native ARM64 `vcruntime140.dll` and `msvcp140.dll`, and only then removes the unused x64 file. The strict whole-bundle PE audit is now sequenced after that removal and before installer compilation; it still rejects every x64, ARM64EC, ARM64X, or misplaced x86 PE in the final candidate. The x86 .NET 4.8 formatter remains the sole x86 exception.

## Native ARM64 full-PDF regression · run 47799563669

The exact-source Windows 11 ARM64 runner completed the full backend suite with the actual PyMuPDF 2.1 wheel before the installer stage was cancelled for the package-audit sequencing correction:

- **2,685 passed, 41 skipped, 7 warnings, 3 subtests passed** in 12m25s.
- **95.25% line coverage / 92.10% branch coverage**, above the 95% / 92% gates.
- Receipt: `NATIVE_ARM64_FULL_PDF_BACKEND_REGRESSION_ONLY`, exact source commit `4244f2f3d09b79ecd5e68432880ab0b5a228e57e`, full layout engine true, installer not created, release not ready.
- One formatter golden-document test was skipped because the hosted runner does not have the required Chinese official-document fonts; this does not count as real WPS/Windows 10 acceptance.

The corrected full pipeline is now running as [47807400038](https://github.com/linsky-dev/PartyOps/actions/runs/47807400038), using the updated assembler and strict PE audit after x64 CRT isolation. It must complete its own native regression, final bundle audit, installer build, and hosted install/uninstall smoke before a build-only candidate is accepted.

## Latest x86 formatter emulation proxy · run 47807400038

The exact proxy receipt records host architecture `Arm64`, formatter process machine `I386`, native machine `ARM64`, x86 .NET Framework Release `533509` (minimum 528372), and a passing formatter self-test. The host binary hash is bound to the x86 formatter artifact. The receipt explicitly keeps `windows10_arm64_tested=false`, `real_wps_tested=false`, and `release_ready=false`; this remains a Windows 11 ARM64 emulation proxy only.

## Latest full candidate rebuild · run 47820256661

- x86/.NET Framework 4.8 formatter source build: PASS.
- Exact-provenance ARM64 components and full-PDF wheel retention: PASS.
- Native Windows 11 ARM64 x86 formatter emulation proxy: PASS.
- Windows x64 full backend regression: **2,697 passed, 41 skipped, 7 warnings, 3 subtests passed** in 560.90 seconds; coverage **96.23% line / 92.10% branch** (95% / 92% gates). The previous run's lone failure was a pre-existing test-harness assertion that inspected the first captured task query; the test now matches the unique global-search bind parameter and asserts the SQL limit on that exact query.
- Native ARM64 full-PDF integration has passed the pinned native crypto build, existing ARM64 dependency closure, and actual PyMuPDF 2.1 installation without changing unrelated dependency pins. The unified ARM64 host and current frontend have frozen successfully. All nine native ARM64 entrypoints have now frozen successfully, including the wizard GUI self-test and account-recovery CLI self-test. The full application-only runtime artifact is available in run [47820256661](https://github.com/linsky-dev/PartyOps/actions/runs/47820256661) (264 MB; not an installer). Native Windows ARM64 full backend regression has passed: **2,697 passed, 41 skipped, 7 warnings, 3 subtests passed** in 556.16 seconds; coverage **96.25% line / 92.10% branch** (95% / 92% gates). The package job is now downloading the exact-source application and retained inputs. The final candidate bundle, CRT isolation, whole-bundle PE audit, installer, and install/uninstall smoke have not yet completed.


## PE audit cleanup and ARM64 VC runtime prerequisite · 2026-12-07

The latest whole-bundle PE diagnostic found **29 non-native PE files inside the verified LibreOffice ARM64 input**. They are not ARM64 application dependencies:

- 19 legacy VC runtime sidecars under the upstream MSI-only \`System\` (9 x86) and \`System64\` (10 x64) directories.
- 10 Python launcher templates in the embedded Python 3.13.18 \`pip/distlib\` and \`setuptools\` resource folders (x86/x64 templates only).
- The four ARM64-specific Python launcher templates (\`t64-arm.exe\`, \`w64-arm.exe\`, \`cli-arm64.exe\`, \`gui-arm64.exe\`) are hash-verified and retained.

The assembler now removes these files only when their exact relative paths, PE machine types, SHA-256 hashes, and directory contents match the pinned upstream inventory. Unknown or changed files fail closed. The strict whole-bundle audit remains unchanged: the candidate may contain native ARM64 payloads and the dedicated x86 formatter host only. The next full build must also prove that the actual DOCX-to-PDF conversion still succeeds after pruning.

The diagnostic also identified an Office import dependency on \`msvcp140_2.dll\`, which is not part of the PartyOps frozen \`_internal\` runtime. The Windows 10 ARM64 installer now carries the official Microsoft ARM64 Visual C++ Redistributable bootstrapper as a temporary installer prerequisite, not as an application payload. The build pipeline pins SHA-256 \`3c81bcf5b06156858362400d7066f65ece38e8accb5e687fc65bef5735f31ffc\`, checks the Microsoft Authenticode signature and version \`14.52.37029.0\`, and exercises the x86 bootstrapper on the native Windows 11 ARM64 runner. During installation, Inno Setup runs it silently, verifies the native 64-bit ARM64 runtime registry view, and requires the native \`msvcp140_2.dll\` before continuing.

The lightweight contract run [47837900480](https://github.com/linsky-dev/PartyOps/actions/runs/47837900480) passed **115 tests**, including hash-pinned pruning behavior, fail-closed cases for unexpected sidecars/hash mismatches, and the installer prerequisite contract. This is contract evidence only; it does not yet prove the full installer or a Windows 10 ARM64 guest.

The next full pipeline must prove, in order: retained Microsoft redistributable provenance; native Windows 11 ARM64 x86-bootstrapper proxy; hash-pinned Office cleanup; actual DOCX-to-PDF conversion after cleanup; full candidate PE audit; Inno compilation; same-run install, startup, launcher and uninstall smoke. Windows 10 ARM64 guest installation/upgrade/rollback and real x86 WPS COM automation remain mandatory, uncompleted acceptance gates.

## Regression hardening · 2026-12-08

### Recurrence regression test determinism

The full native Windows ARM64 backend run [47840029976](https://github.com/linsky-dev/PartyOps/actions/runs/47840029976) reported 2,700 passed, 41 skipped and one failure in `test_template_recurrence_knowledge_and_contacts_are_maintainable`. The failing assertion expected the edited experience note on the next recurrence instance but the test selected `generated_ids[-1]` from the global `run-due` response. The API processes all active recurrence rules, while the test client/database are session-scoped and shared across the suite; the final returned ID is not guaranteed to belong to the rule created by this test. The test now resolves each generated task and selects by exact `recurrence_rule_id`, checks the PATCH response contains the saved note, verifies `last_task_id`, and selects the next instance by the same rule. Production recurrence logic was not changed.

### Strict PE architecture gate tests

The lightweight ARM64 contract suite now directly tests the final whole-bundle scanner: nine native ARM64 entries plus the isolated x86 formatter host pass; x86 outside `formatter-host/` fails; x64, ARM64EC and ARM64X fail even inside the formatter host; malformed PE signatures fail closed. These tests supplement the exact-hash Office launcher/sidecar pruning tests and do not weaken the package audit.

### Current full pipeline

The exact-source pipeline [47975184770](https://github.com/linsky-dev/PartyOps/actions/runs/47975184770) completed successfully across all six jobs, including the final package job. Windows x64 full backend regression passed **2,709 tests, 41 skipped, 7 warnings and 3 subtests** in 533.46 seconds; native ARM64 full-PDF regression passed the same **2,709 tests, 41 skipped, 7 warnings and 3 subtests** in 616.41 seconds. Both configured 95% line / 92% branch coverage gates passed. The final Office pruning, CRT import audit, 453-file PE scan, Inno installer build, same-run Windows 11 ARM64 install/startup/Office conversion and uninstall also passed. See the latest evidence below.

The strict-PE contract suite [47963016923](https://github.com/linsky-dev/PartyOps/actions/runs/47963016923) passed. The 29 non-native Office PE files identified by diagnostic run [47832799518](https://github.com/linsky-dev/PartyOps/actions/runs/47832799518) were removed only after exact path, PE machine and SHA-256 verification; the completed pipeline confirmed the resulting Office payload still converts DOCX to PDF and the final bundle passes the strict architecture audit.


## Latest complete Windows 10 ARM64 QA installer pipeline · 2026-12-08

Exact-source pipeline [47975184770](https://github.com/linsky-dev/PartyOps/actions/runs/47975184770) completed successfully for product-source commit `ef601aa182b8a9a8271caab8f55f23016d485ac7`. All six jobs succeeded, including the final package job. The current PR head is later than the package source commit; all intervening commits are limited to QA-only scripts, QA workflow/trigger wiring, this compatibility document, and workflow path filters. No application or packaging source changed after the package source commit.

- Windows x64 full backend regression passed **2,709 tests, 41 skipped, 7 warnings and 3 subtests** in 533.46 seconds; the configured 95% line / 92% branch coverage gate passed.
- Native Windows ARM64 full-PDF regression passed **2,709 tests, 41 skipped, 7 warnings and 3 subtests** in 616.41 seconds; the same 95% line / 92% branch coverage gate passed using the actual PyMuPDF 2.1 ARM64 wheel and full layout engine.
- The unchanged C# formatter source built as x86/.NET Framework 4.8. The native Windows 11 ARM64 x86-emulation proxy verified host `Arm64`, process `I386`, native machine `ARM64`, x86 .NET Framework Release `533509` (minimum `528372`), and passed the six-feature formatter self-test.
- The exact-hash Office cleanup, official Microsoft ARM64 VC++ prerequisite, CRT import audit, mandatory runtime closure, frozen startup self-test and final whole-bundle PE audit passed. The strict audit checked **453 PE files**, accepting native ARM64 application/runtime files and the dedicated x86 formatter host only.
- LibreOffice ARM64 DOCX-to-PDF conversion passed after pruning. The same-run candidate installed on the ephemeral Windows 11 ARM64 runner, verified installed manifest and hashes, nine native ARM64 entrypoints, startup self-test, launcher preflight, x86 formatter emulation, ARM64 VC runtime, and a second installed Office DOCX-to-PDF conversion; uninstall passed. Install took **131.1 seconds** and uninstall **11.45 seconds**.
- The actual unsigned installer is [`PartyOps_1.4.6-rc.1_windows10_arm64_BUILD_ONLY_UNVERIFIED.exe`](https://github.com/linsky-dev/PartyOps/actions/runs/47975184770/artifacts/16132123543), artifact ID `16132123543`. The EXE is **452,615,376 bytes** with SHA-256 `25384a599a5c81ae5b2599b5b37c1e2bff48a610a78b52a55763ae4230dd5d2d`. The containing uploaded ZIP is **454,248,096 bytes** with SHA-256 `9e9b600d44d10fb23a8f1ed8971fdc892b19e900c6c4d776b37b128d2881ce57`. The Inno Setup bootstrapper PE is x86 (runs under Windows ARM64 x86 emulation); the embedded application bundle passed the 453-file ARM64/x86-formatter architecture policy.

**Acceptance boundary remains unchanged:** the hosted runner is Windows 11 ARM64. The candidate receipt explicitly records `windows10_arm64_tested=false`, `real_wps_tested=false`, `native_upgrade_rollback_accepted=false`, `release_ready=false`, and `update_channel_enabled=false`. This proves a complete unsigned build and Windows 11 ARM64 proxy install/uninstall only. It does not prove Windows 10 22H2 ARM64 installation, upgrade, rollback, or real x86 WPS COM/golden-document parity. Keep the PR in draft; do not merge to production, sign as a release, enable updates, or publish the artifact.

The hosted regression now separately covers a disposable Chinese/space-containing program path, an independent custom data path, same-version in-place reinstall, preservation of a data sentinel across reinstall/uninstall, missing former E: drive fail-closed behavior, explicit acknowledgement and fallback to the local Program Files / ProgramData paths, and uninstall. It remains a Windows 11 ARM64 hosted test, not a substitute for Windows 10 22H2 ARM64 execution, actual WPS COM/golden-document testing, prior-version upgrade, or rollback.


## Non-destructive Windows 10 ARM64 target preflight · 2026-12-08

The QA branch now includes [`rc1-windows10-arm64-target-preflight.ps1`](https://github.com/linsky-dev/PartyOps/blob/qa/rc1-windows10-arm64-compat-20261207/scripts/rc1-windows10-arm64-target-preflight.ps1). Run it only after installing the unsigned candidate on a disposable Windows 10 22H2 ARM64 test device/guest:

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\scripts\rc1-windows10-arm64-target-preflight.ps1 `
  -InstallRoot "C:\Program Files\PartyOps" `
  -ExpectedSourceCommit "ef601aa182b8a9a8271caab8f55f23016d485ac7" `
  -OutputReceipt "$env:USERPROFILE\Desktop\PartyOps-Win10-ARM64-preflight.json"
```

The script is non-destructive apart from writing the requested evidence JSON and a disposable formatter self-test folder (which it removes). It requires Windows 10 22H2 build 19045 on native ARM64 and binds the installed package to version `1.4.6-rc.1` plus the exact expected source commit. It verifies the complete release manifest and every listed file SHA-256, applies the same strict PE policy (ARM64 outside `formatter-host/`, x86 only inside it), verifies the x86 formatter source receipt/hash and .NET Framework 4.8 x86 registry view, then launches only `PartyOps.DocumentFormatter.Host.exe --self-test`. `IsWow64Process2` must prove process `I386` / native `ARM64`, and the six-feature source-host self-test must pass. It also records any x86 WPS COM LocalServer32 identity found in the 32-bit registry view.

This is deliberately **preflight evidence only**. It does not activate WPS COM, validate the WPS publisher signature, run actual formatter jobs, compare golden documents, test upgrade/rollback, or enable the production update channel. Those remain separate acceptance gates. The script does not contact the network or modify installed PartyOps files, WPS, registry, or user documents.

The updated contract workflow [47975184728](https://github.com/linsky-dev/PartyOps/actions/runs/47975184728) passed: the PowerShell 7 parser accepted the script, Windows PowerShell 5.1 executed its fail-closed negative test on a non-target host and emitted the expected blocked receipt, and the Windows package-identity/installer contract suite completed successfully. The existing native Windows 11 ARM64 proxy workflow separately passed the same x86 formatter host's .NET 4.8 self-test. The new target script's combined OS/manifest/formatter preflight has not yet been executed on a real Windows 10 ARM64 target.


## Extended installed-package regression · 2026-12-08

The same exact unsigned installer artifact from build run [47975184770](https://github.com/linsky-dev/PartyOps/actions/runs/47975184770), EXE SHA-256 `25384a599a5c81ae5b2599b5b37c1e2bff48a610a78b52a55763ae4230dd5d2d`, was exercised on a disposable native Windows 11 ARM64 Enterprise build 26200 runner. No application or packaging source was changed for these tests.

### Custom program/data paths, same-version reinstall and uninstall

Run [48033939732](https://github.com/linsky-dev/PartyOps/actions/runs/48033939732) completed the custom-path portion before a test-harness-only error in its subsequent E: drive probe. Its receipt confirms:

- Fresh install to a custom Chinese/space-containing program path and independent data directory succeeded in **184.14 seconds**.
- Same-version in-place reinstall to the same path succeeded in **167.18 seconds**.
- Both installs verified all **22,394** release-manifest file hashes, all **453** installed payload PE files (439 native ARM64, 14 x86 formatter-host), and **9** native ARM64 entrypoints.
- Startup self-test, launcher background preflight and x86/.NET 4.8 formatter emulation self-test passed after both installs.
- Uninstall completed in **9.02 seconds**; the uninstaller's second-phase cleanup receipt succeeded and the custom data sentinel remained after uninstall.
- The run stopped before the E: scenario because the PowerShell test harness called `Test-Path E:\...` on a runner where E: did not exist. This was corrected by probing `Get-PSDrive` first; it was not an installer failure.

### Missing E: drive and explicit fallback

Focused run [48037226042](https://github.com/linsky-dev/PartyOps/actions/runs/48037226042) passed the missing-drive scenario using the exact same installer hash:

- The hosted runner confirmed `E:` was absent.
- With no `/ALLOWMISSINGDATA=1` acknowledgement, setup exited with code **1** in **3.96 seconds**, logged the expected `PARTYOPS_OLD_DATA_DISK_MISSING` diagnostic, and failed closed before partial installation.
- With explicit `/ALLOWMISSINGDATA=1`, setup exited with code **0** in **155.42 seconds** and installed to the local default Program Files location. The persisted data directory was verified as `C:\ProgramData\PartyOps-Data`, not the unavailable E: path.
- The fallback install again verified **22,394** manifest files, **453** payload PE files (439 ARM64, 14 x86 formatter-host), and **9** native ARM64 entrypoints. Startup and x86 formatter-emulation self-tests passed.
- Final uninstall completed in **11.97 seconds**. The receipt status is `PASS_WINDOWS11_ARM64_CLOUD_INSTALLER_REGRESSION`.

The focused workflow receipt is available as artifact [16156793351](https://github.com/linsky-dev/PartyOps/actions/runs/48037226042/artifacts/16156793351).

### Cloud acceptance summary and remaining gates

The cloud-tested installer paths above passed: exact artifact/hash, custom path, independent data path, same-version reinstall, data retention, missing-drive fail-closed, explicit local fallback, installed manifest/hash audit, PE architecture audit, startup self-test, x86 formatter emulation and uninstall.

Still **not proven**: actual Windows 10 22H2 ARM64 installation (the runner is Windows 11 ARM64), GUI wizard button clickability in an interactive desktop session, real WPS COM and golden-document parity, upgrade from a previously released version, and rollback. The package remains unsigned QA-only; no production update channel is enabled. Install duration of roughly **155–184 seconds** remains a performance item for later optimization. Startup self-tests also emit an OpenSSL legacy-provider warning; required RSA/SM3/SM4-GCM checks pass, but optional legacy-algorithm usage should be reviewed separately.


## Installer decompression A/B benchmark · 2026-12-08

The current production-like QA baseline remains the unsigned installer built from product source `ef601aa182b8a9a8271caab8f55f23016d485ac7`:
- EXE size: **452,615,376 bytes**; SHA-256 `25384a599a5c81ae5b2599b5b37c1e2bff48a610a78b52a55763ae4230dd5d2d`.
- Baseline compression: `lzma2/ultra64`, `SolidCompression=yes`.
- Measured install times: **155.42s** for explicit fallback after missing E:; **184.14s** for custom-path fresh install; **167.18s** for same-version reinstall.
- The 155.42s Inno log breakdown is approximately **20.7s** VC++ prerequisite handling, **6.3s** path/security validation, **100.8s** payload extraction/file installation, and **26.6s** post-install launch/configuration.

The isolated candidate changes only the `[Setup]` compression directive under `#ifdef PartyOpsArm64Win10QA` to `lzma2/normal`. Every other Windows installer profile retains `lzma2/ultra64`; `SolidCompression=yes` is unchanged. No application/backend/database/formatter source changes are included.

- Candidate source commit: `453b38b37a672fa6747a8a35850889d71d0c252b`.
- Full package pipeline: [48093269629](https://github.com/linsky-dev/PartyOps/actions/runs/48093269629), currently in progress.
- Windows 10 ARM64 installer contract test: [48093269826](https://github.com/linsky-dev/PartyOps/actions/runs/48093269826), passed.
- x86/.NET 4.8 formatter host build and native Windows 11 ARM64 x86-emulation proxy: passed.
- Exact retained dependency artifact ID/digest validation: passed; new retained-input artifact is preserved under the current run.
- The Windows x64 backend suite is still running before the full native ARM64 application rebuild and installer compile.

The compression candidate is not accepted until its exact EXE passes manifest/hash validation, whole-payload PE architecture audit, native startup, formatter proxy, custom-path install, same-version reinstall, missing-drive fail-closed/fallback, data-retention and uninstall regression. The speed/size acceptance gate is at least a **10% reduction in measured setup time** with no more than **10% EXE size growth**; otherwise restore `lzma2/ultra64`.

A separate interactive wizard smoke test has also been added for the next candidate run. It uses the hosted Windows 11 ARM64 desktop to advance the real wizard through welcome, program path, data path, ready/install and finish pages, then checks uninstallation and preservation of a data sentinel. If the hosted runner reports no interactive desktop, the receipt will say `SKIPPED_NO_INTERACTIVE_DESKTOP`; it will not be counted as a pass.


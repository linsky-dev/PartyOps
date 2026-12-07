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
| Original formatter source | Locked snapshot and unchanged formatter business rules | Existing source reused |
| x86/.NET 4.8 host build | x86 PE, source-host hash, six-feature host self-test | CI job added; pending run |
| ARM64 x86 emulation | IsWow64Process2: process I386, native ARM64; host self-test | CI job added; pending run |
| Package identity | Native ARM64 main executable, arm64-win10-qa, build >= 19045 | Contract tests added; pending run |
| Windows 10 ARM64 guest | Real Windows 10 22H2 ARM64 install/upgrade/rollback | Not yet tested |
| Real WPS automation | x86 WPS, golden document and six functions / 25 capabilities | Not yet tested |
| Release signing and update channel | Formal signing, complete target-OS acceptance | Disabled |

A Windows 11 ARM64 hosted runner is only an x86-emulation proxy. Its success must never be reported as Windows 10 ARM64 acceptance.

## Lifecycle warning

Windows 10 22H2 reached end of support on 2025-10-14 for ordinary Home/Pro servicing. Any deployment must separately account for applicable ESU or LTSC servicing status and organizational security requirements.

param(
  [Parameter(Mandatory = $true)][string]$FormatterRoot,
  [Parameter(Mandatory = $true)][string]$OutputReceipt
)

$ErrorActionPreference = 'Stop'
$root = (Resolve-Path -LiteralPath $FormatterRoot).Path
$hostPath = Join-Path $root 'PartyOps.DocumentFormatter.Host.exe'
$rulesPath = Join-Path $root 'PartyOps.DocumentFormatter.AddIn.dll'
$recordPath = Join-Path $root 'source-host.json'
foreach ($path in @($hostPath, $rulesPath, $recordPath)) {
  if (-not (Test-Path -LiteralPath $path -PathType Leaf)) {
    throw "[ARM64_X86_FORMATTER_INPUT_MISSING] $path"
  }
}

$osArchitecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
if ($osArchitecture -ne 'Arm64') {
  throw "[ARM64_X86_FORMATTER_HOST_REQUIRED] Current host architecture is $osArchitecture"
}

$record = Get-Content -LiteralPath $recordPath -Raw | ConvertFrom-Json
if ($record.schema -ne 2 -or $record.platform -ne 'windows' -or
    $record.architecture -ne 'x86' -or $record.adapter -ne 'dotnet-framework-com-source' -or
    $record.source_project -ne 'PartyOps.DocumentFormatter.AddIn' -or
    @($record.features).Count -ne 6 -or $record.capabilities -ne 25) {
  throw '[ARM64_X86_FORMATTER_SOURCE_RECORD_INVALID]'
}
$hostHash = (Get-FileHash -Algorithm SHA256 -LiteralPath $hostPath).Hash.ToLowerInvariant()
if ($record.host_sha256 -ne $hostHash) {
  throw '[ARM64_X86_FORMATTER_HOST_HASH_MISMATCH]'
}

$repoRoot = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '..\..\..'))
$projectPath = Join-Path $repoRoot 'packaging/windows/formatter-host/PartyOps.DocumentFormatter.Host.csproj'
if (-not (Test-Path -LiteralPath $projectPath -PathType Leaf)) {
  throw '[ARM64_X86_FORMATTER_PROJECT_MISSING]'
}
$project = Get-Content -LiteralPath $projectPath -Raw
if ($project -notmatch '<TargetFrameworkVersion>v4\.8</TargetFrameworkVersion>') {
  throw '[ARM64_X86_FORMATTER_TARGET_FRAMEWORK_NOT_NET48]'
}

$stream = [IO.File]::OpenRead($hostPath)
try {
  $reader = [IO.BinaryReader]::new($stream)
  if ($reader.ReadUInt16() -ne 0x5A4D) { throw '[ARM64_X86_FORMATTER_INVALID_PE]' }
  $stream.Position = 60
  $peOffset = $reader.ReadInt32()
  if ($peOffset -lt 64 -or $peOffset -gt $stream.Length - 6) { throw '[ARM64_X86_FORMATTER_INVALID_PE_OFFSET]' }
  $stream.Position = $peOffset
  if ($reader.ReadUInt32() -ne 0x4550 -or $reader.ReadUInt16() -ne 0x014c) {
    throw '[ARM64_X86_FORMATTER_PE_IS_NOT_I386]'
  }
} finally {
  $stream.Dispose()
}

$registry = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
  [Microsoft.Win32.RegistryHive]::LocalMachine,
  [Microsoft.Win32.RegistryView]::Registry32
)
try {
  $key = $registry.OpenSubKey('SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full')
  if ($null -eq $key) { throw '[ARM64_X86_DOTNET48_REGISTRY32_MISSING]' }
  try { $dotnetRelease = [int]$key.GetValue('Release', 0) }
  finally { $key.Dispose() }
} finally {
  $registry.Dispose()
}
if ($dotnetRelease -lt 528372) {
  throw "[ARM64_X86_DOTNET48_NOT_PRESENT] Registry32 Release=$dotnetRelease; require >= 528372"
}

if (-not ('PartyOpsWow64Probe' -as [type])) {
  Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class PartyOpsWow64Probe {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool IsWow64Process2(
        IntPtr process,
        out ushort processMachine,
        out ushort nativeMachine);
}
'@
}

$outputParent = Split-Path -Parent $OutputReceipt
if ($outputParent) { New-Item -ItemType Directory -Path $outputParent -Force | Out-Null }
$selfTestResult = Join-Path $root '.arm64-x86-selftest-result.json'
$selfTestStdout = Join-Path $outputParent 'formatter-selftest.stdout.log'
$selfTestStderr = Join-Path $outputParent 'formatter-selftest.stderr.log'
foreach ($path in @($selfTestResult, $selfTestStdout, $selfTestStderr)) {
  if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
}
$selfTestPassed = $false
# Start-Process joins ArgumentList array elements into one command-line string.
# Quote the result path explicitly: installed Program Files paths may contain spaces
# and CJK characters; without quotes the host receives more than two arguments.
$quotedResultPath = '"' + $selfTestResult + '"'
$process = Start-Process -FilePath $hostPath -ArgumentList @('--self-test', $quotedResultPath) `
  -RedirectStandardOutput $selfTestStdout -RedirectStandardError $selfTestStderr `
  -WindowStyle Hidden -PassThru
try {
  [UInt16]$processMachine = 0
  [UInt16]$nativeMachine = 0
  $queried = [PartyOpsWow64Probe]::IsWow64Process2($process.Handle, [ref]$processMachine, [ref]$nativeMachine)
  if (-not $queried) { throw '[ARM64_X86_PROCESS_ARCH_QUERY_FAILED]' }
  if ($processMachine -ne 0x014c -or $nativeMachine -ne 0xaa64) {
    throw ("[ARM64_X86_PROCESS_ARCH_MISMATCH] process=0x{0:X4}; native=0x{1:X4}" -f $processMachine, $nativeMachine)
  }
  if (-not $process.WaitForExit(120000)) {
    try { $process.Kill() } catch {}
    throw '[ARM64_X86_FORMATTER_SELFTEST_TIMEOUT]'
  }
  if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $selfTestResult -PathType Leaf)) {
    $diagnostics = @()
    if (Test-Path -LiteralPath $selfTestResult -PathType Leaf) {
      try {
        $failedResponse = Get-Content -LiteralPath $selfTestResult -Raw | ConvertFrom-Json
        if ($failedResponse.fatal -eq $true) {
          $diagnostics += "$($failedResponse.error_type): $($failedResponse.message)"
        }
      } catch {
        $diagnostics += 'Self-test response JSON could not be parsed'
      }
    }
    if (Test-Path -LiteralPath $selfTestStderr -PathType Leaf) {
      $stderrText = (Get-Content -LiteralPath $selfTestStderr -Raw -ErrorAction SilentlyContinue).Trim()
      if ($stderrText) { $diagnostics += "stderr: $stderrText" }
    }
    if (Test-Path -LiteralPath $selfTestStdout -PathType Leaf) {
      $stdoutText = (Get-Content -LiteralPath $selfTestStdout -Raw -ErrorAction SilentlyContinue).Trim()
      if ($stdoutText) { $diagnostics += "stdout: $stdoutText" }
    }
    throw "[ARM64_X86_FORMATTER_SELFTEST_FAILED] Exit=$($process.ExitCode); $($diagnostics -join '; ')"
  }
  $selfTest = Get-Content -LiteralPath $selfTestResult -Raw | ConvertFrom-Json
  if ($selfTest.passed -ne $true -or
      $selfTest.engine -ne 'source-standalone-batch-processor' -or
      @($selfTest.features).Count -ne 6) {
    throw '[ARM64_X86_FORMATTER_SELFTEST_CONTRACT_INVALID]'
  }
  $selfTestPassed = $true
} finally {
  $process.Dispose()
  if (Test-Path -LiteralPath $selfTestResult) {
    if (-not $selfTestPassed) {
      Copy-Item -LiteralPath $selfTestResult -Destination "$OutputReceipt.selftest-response.json" -Force
    }
    Remove-Item -LiteralPath $selfTestResult -Force
  }
  if ($selfTestPassed) {
    foreach ($path in @($selfTestStdout, $selfTestStderr)) {
      if (Test-Path -LiteralPath $path) { Remove-Item -LiteralPath $path -Force }
    }
  }
}

$receipt = [ordered]@{
  schema = 1
  status = 'PASS_WINDOWS11_ARM64_X86_FORMATTER_EMULATION_PROXY_ONLY'
  host_os_architecture = $osArchitecture
  formatter_process_architecture = 'x86'
  native_machine = 'ARM64'
  process_machine = 'I386'
  dotnet_framework_x86_release = $dotnetRelease
  target_framework = 'v4.8'
  formatter_host_sha256 = $hostHash
  source_record_sha256 = (Get-FileHash -Algorithm SHA256 -LiteralPath $recordPath).Hash.ToLowerInvariant()
  formatter_selftest_passed = $true
  x86_emulation_confirmed = $true
  windows10_arm64_tested = $false
  real_wps_tested = $false
  release_ready = $false
}
[IO.File]::WriteAllText($OutputReceipt, ($receipt | ConvertTo-Json -Depth 6), (New-Object Text.UTF8Encoding($false)))
Write-Output "ARM64_X86_FORMATTER_EVIDENCE=$OutputReceipt"
Write-Output "ARM64_X86_FORMATTER_STATUS=$($receipt.status)"

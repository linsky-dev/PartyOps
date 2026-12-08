param(
  [Parameter(Mandatory = $true)][string]$InstallRoot,
  [Parameter(Mandatory = $true)][ValidatePattern('^[0-9a-f]{40}
)

# Non-destructive target-device preflight. It starts only the formatter host's
# isolated --self-test in a disposable temp folder; it never starts WPS, opens user
# documents, edits registry, changes PartyOps data, or contacts the network.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$requestedRoot = [IO.Path]::GetFullPath($InstallRoot).TrimEnd([char]92)
$receiptPath = [IO.Path]::GetFullPath($OutputReceipt)
if ($receiptPath.Equals($requestedRoot, [StringComparison]::OrdinalIgnoreCase) -or
    $receiptPath.StartsWith($requestedRoot + [char]92, [StringComparison]::OrdinalIgnoreCase)) {
  throw 'TARGET_RECEIPT_MUST_BE_OUTSIDE_INSTALL_ROOT'
}

function Get-PeMachine {
  param([Parameter(Mandatory = $true)][string]$Path)
  $stream = $null
  try {
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    if ($stream.Length -lt 64) { return $null }
    $reader = New-Object IO.BinaryReader($stream)
    $stream.Position = 0
    if ($reader.ReadUInt16() -ne 0x5A4D) { return $null }
    $stream.Position = 60
    $offset = $reader.ReadInt32()
    if ($offset -lt 64 -or $offset -gt ($stream.Length - 6)) { throw 'TARGET_PE_INVALID' }
    $stream.Position = $offset
    if ($reader.ReadUInt32() -ne 0x4550) { throw 'TARGET_PE_INVALID' }
    return [int]$reader.ReadUInt16()
  } finally {
    if ($stream) { $stream.Dispose() }
  }
}

function Get-SafeScope {
  param([string]$Path)
  if ($Path -match '(?i)^C:\\Program Files(?: \(x86\))?\\') { return 'program-files' }
  if ($Path -match '(?i)^[A-Z]:\\Users\\[^\\]+\\AppData\\') { return 'user-profile' }
  return 'other'
}


function Invoke-FormatterSelfTest {
  param([Parameter(Mandatory = $true)][string]$FormatterPath)
  if (-not ('PartyOpsTargetWow64Probe' -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;
public static class PartyOpsTargetWow64Probe {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern bool IsWow64Process2(
        IntPtr process,
        out ushort processMachine,
        out ushort nativeMachine);
}
'@
  }
  $tempRoot = Join-Path $env:TEMP ('PartyOps-Win10-ARM64-Preflight-' + [guid]::NewGuid().ToString('N'))
  New-Item -ItemType Directory -Path $tempRoot | Out-Null
  $responsePath = Join-Path $tempRoot 'formatter-selftest.json'
  $quotedResponse = '"' + $responsePath + '"'
  $process = $null
  try {
    $process = Start-Process -FilePath $FormatterPath -ArgumentList @('--self-test', $quotedResponse) -WindowStyle Hidden -PassThru
    [UInt16]$processMachine = 0
    [UInt16]$nativeMachine = 0
    $queried = [PartyOpsTargetWow64Probe]::IsWow64Process2(
      $process.Handle,
      [ref]$processMachine,
      [ref]$nativeMachine
    )
    if (-not $queried -or $processMachine -ne 0x014c -or $nativeMachine -ne 0xaa64) {
      throw 'TARGET_FORMATTER_X86_EMULATION_ARCHITECTURE_INVALID'
    }
    if (-not $process.WaitForExit(120000)) {
      try { $process.Kill() } catch {}
      throw 'TARGET_FORMATTER_SELFTEST_TIMEOUT'
    }
    if ($process.ExitCode -ne 0 -or -not (Test-Path -LiteralPath $responsePath -PathType Leaf)) {
      throw 'TARGET_FORMATTER_SELFTEST_FAILED'
    }
    $response = Get-Content -LiteralPath $responsePath -Raw | ConvertFrom-Json
    if ($response.passed -ne $true -or
        $response.engine -ne 'source-standalone-batch-processor' -or
        $response.source_project -ne 'PartyOps.DocumentFormatter.AddIn' -or
        @($response.features).Count -ne 6) {
      throw 'TARGET_FORMATTER_SELFTEST_CONTRACT_INVALID'
    }
    return [ordered]@{
      tested = $true
      process_machine = 'I386'
      native_machine = 'ARM64'
      selftest_passed = $true
      formatter_host_sha256 = (Get-FileHash -LiteralPath $FormatterPath -Algorithm SHA256).Hash.ToLowerInvariant()
    }
  } finally {
    if ($process) { $process.Dispose() }
    if (Test-Path -LiteralPath $tempRoot -PathType Container) {
      [IO.Directory]::Delete($tempRoot, $true)
    }
  }
}

$report = [ordered]@{
  schema_version = 1
  purpose = 'READ_ONLY_WINDOWS10_ARM64_PACKAGE_PREFLIGHT'
  verified_at_utc = $null
  status = 'NOT_RUN'
  windows10_arm64_host_observed = $false
  windows_build = $null
  windows_display_version = $null
  os_architecture = $null
  package_version = $null
  expected_source_commit = $ExpectedSourceCommit
  package_source_commit = $null
  manifest_files_verified = 0
  pe_files_verified = 0
  main_executable_architecture = $null
  formatter_host_architecture = $null
  formatter_x86_emulation_tested = $false
  formatter_process_machine = $null
  formatter_native_machine = $null
  formatter_selftest_passed = $false
  dotnet_framework_x86_release = $null
  wps_x86_com_registration = @()
  wps_com_activation_tested = $false
  real_wps_formatting_tested = $false
  wps_signature_checked = $false
  upgrade_rollback_tested = $false
  network_access_used = $false
  release_ready = $false
  error_code = $null
}

try {
  $os = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
  $build = [int]$os.CurrentBuildNumber
  $displayVersion = [string]$os.DisplayVersion
  $productName = [string]$os.ProductName
  $osArchitecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
  $report.windows_build = $build
  $report.windows_display_version = $displayVersion
  $report.os_architecture = $osArchitecture

  if (-not [Environment]::Is64BitOperatingSystem -or
      $osArchitecture -ne 'Arm64' -or
      $build -ne 19045 -or
      $displayVersion -ne '22H2' -or
      $productName -notmatch 'Windows 10') {
    throw 'TARGET_WINDOWS10_22H2_ARM64_REQUIRED'
  }
  $report.windows10_arm64_host_observed = $true

  $root = (Resolve-Path -LiteralPath $InstallRoot).Path.TrimEnd('\')
  if (-not (Test-Path -LiteralPath $root -PathType Container)) { throw 'TARGET_INSTALL_ROOT_MISSING' }
  $rootPrefix = $root + '\'
  $manifestPath = Join-Path $root 'release-manifest.json'
  if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'TARGET_RELEASE_MANIFEST_MISSING' }
  $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
  if ($manifest.schema_version -ne 1 -or
      $manifest.product -ne 'PartyOps' -or
      $manifest.platform -ne 'windows' -or
      $manifest.architecture -ne 'arm64' -or
      $manifest.version -ne '1.4.6-rc.1' -or
      $manifest.runtime_profile -ne 'arm64-win10-qa' -or
      [string]$manifest.source_commit -ne $ExpectedSourceCommit -or
      @($manifest.files).Count -lt 1) {
    throw 'TARGET_PACKAGE_IDENTITY_INVALID'
  }
  $report.package_version = [string]$manifest.version
  $report.package_source_commit = [string]$manifest.source_commit

  $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $peCount = 0
  $verifiedCount = 0
  foreach ($entry in @($manifest.files)) {
    $relative = [string]$entry.path
    if (-not $relative -or $relative.Contains(':')) { throw 'TARGET_MANIFEST_PATH_INVALID' }
    $relative = $relative.Replace('\', '/')
    $parts = $relative.Split('/')
    if ([IO.Path]::IsPathRooted($relative) -or
        @($parts | Where-Object { $_ -eq '..' -or $_ -eq '' }).Count -gt 0 -or
        -not $seen.Add($relative)) {
      throw 'TARGET_MANIFEST_PATH_INVALID_OR_DUPLICATE'
    }
    $candidate = [IO.Path]::GetFullPath((Join-Path $root ($relative.Replace('/', '\'))))
    if (-not $candidate.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
      throw 'TARGET_MANIFEST_PATH_ESCAPES_INSTALL_ROOT'
    }
    if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
      throw 'TARGET_MANIFEST_FILE_MISSING'
    }
    $file = Get-Item -LiteralPath $candidate
    if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) {
      throw 'TARGET_MANIFEST_REPARSE_POINT_REJECTED'
    }
    if ([long]$file.Length -ne [long]$entry.size) { throw 'TARGET_MANIFEST_FILE_SIZE_MISMATCH' }
    $actualHash = (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne ([string]$entry.sha256).ToLowerInvariant()) {
      throw 'TARGET_MANIFEST_FILE_HASH_MISMATCH'
    }
    $verifiedCount++

    $machine = Get-PeMachine -Path $candidate
    if ($null -ne $machine) {
      $peCount++
      $isFormatter = $relative.StartsWith('formatter-host/', [StringComparison]::OrdinalIgnoreCase)
      if ($isFormatter -and $machine -ne 0x014c) { throw 'TARGET_FORMATTER_PE_MUST_BE_X86' }
      if (-not $isFormatter -and $machine -ne 0xaa64) { throw 'TARGET_PACKAGE_PE_MUST_BE_ARM64' }
    }
  }
  $report.manifest_files_verified = $verifiedCount
  $report.pe_files_verified = $peCount

  $mainEntries = @($manifest.files | Where-Object { ([string]$_.path).Replace('\\', '/') -ieq 'PartyOps.exe' })
  if ($mainEntries.Count -ne 1) { throw 'TARGET_MAIN_EXECUTABLE_NOT_BOUND_TO_MANIFEST' }
  $mainExe = Join-Path $root 'PartyOps.exe'
  if ((Get-PeMachine -Path $mainExe) -ne 0xaa64) { throw 'TARGET_MAIN_EXECUTABLE_NOT_ARM64' }
  $report.main_executable_architecture = 'ARM64'

  $formatterRoot = Join-Path $root 'formatter-host'
  $formatterExe = Join-Path $formatterRoot 'PartyOps.DocumentFormatter.Host.exe'
  $formatterRecordPath = Join-Path $formatterRoot 'source-host.json'
  if (-not (Test-Path -LiteralPath $formatterExe -PathType Leaf) -or
      -not (Test-Path -LiteralPath $formatterRecordPath -PathType Leaf)) {
    throw 'TARGET_FORMATTER_HOST_MISSING'
  }
  $formatterRecord = Get-Content -LiteralPath $formatterRecordPath -Raw | ConvertFrom-Json
  $formatterHash = (Get-FileHash -LiteralPath $formatterExe -Algorithm SHA256).Hash.ToLowerInvariant()
  if ((Get-PeMachine -Path $formatterExe) -ne 0x014c -or
      $formatterRecord.schema -ne 2 -or
      $formatterRecord.platform -ne 'windows' -or
      $formatterRecord.architecture -ne 'x86' -or
      $formatterRecord.adapter -ne 'dotnet-framework-com-source' -or
      $formatterRecord.source_project -ne 'PartyOps.DocumentFormatter.AddIn' -or
      @($formatterRecord.features).Count -ne 6 -or
      $formatterRecord.capabilities -ne 25 -or
      $formatterRecord.host_sha256 -ne $formatterHash) {
    throw 'TARGET_FORMATTER_SOURCE_OR_HASH_INVALID'
  }
  $report.formatter_host_architecture = 'x86'
  $formatterEvidence = Invoke-FormatterSelfTest -FormatterPath $formatterExe
  $report.formatter_x86_emulation_tested = $formatterEvidence.tested
  $report.formatter_process_machine = $formatterEvidence.process_machine
  $report.formatter_native_machine = $formatterEvidence.native_machine
  $report.formatter_selftest_passed = $formatterEvidence.selftest_passed

  $registry = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
    [Microsoft.Win32.RegistryHive]::LocalMachine,
    [Microsoft.Win32.RegistryView]::Registry32
  )
  try {
    $dotnetKey = $registry.OpenSubKey('SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full')
    if ($null -eq $dotnetKey) { throw 'TARGET_DOTNET48_X86_REGISTRY_VIEW_MISSING' }
    try { $dotnetRelease = [int]$dotnetKey.GetValue('Release', 0) }
    finally { $dotnetKey.Dispose() }
  } finally {
    $registry.Dispose()
  }
  $report.dotnet_framework_x86_release = $dotnetRelease
  if ($dotnetRelease -lt 528372) { throw 'TARGET_DOTNET48_X86_REQUIRED' }

  # Inspect only the x86 COM registry view. This is identity evidence, not COM activation or signature validation.
  $classes = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
    [Microsoft.Win32.RegistryHive]::ClassesRoot,
    [Microsoft.Win32.RegistryView]::Registry32
  )
  $wpsRows = @()
  try {
    foreach ($progId in @('KWPS.Application', 'Kwps.Application', 'Wps.Application')) {
      $progKey = $classes.OpenSubKey($progId + '\CLSID')
      if ($null -eq $progKey) { continue }
      try { $clsid = [string]$progKey.GetValue('') }
      finally { $progKey.Dispose() }
      if ($clsid -notmatch '^\{[a-fA-F0-9-]{36}\}$') { continue }
      $serverKey = $classes.OpenSubKey('CLSID\' + $clsid + '\LocalServer32')
      if ($null -eq $serverKey) { continue }
      try { $serverValue = [string]$serverKey.GetValue('') }
      finally { $serverKey.Dispose() }
      $serverPath = $null
      if ($serverValue -match '^\s*"([^"]+\.exe)"') { $serverPath = $Matches[1] }
      elseif ($serverValue -match '^\s*(.+?\.exe)(?:\s|$)') { $serverPath = $Matches[1] }
      if (-not $serverPath -or -not (Test-Path -LiteralPath $serverPath -PathType Leaf)) { continue }
      $wpsMachine = Get-PeMachine -Path $serverPath
      $wpsRows += [ordered]@{
        prog_id = $progId
        clsid = $clsid
        server_executable_name = [IO.Path]::GetFileName($serverPath)
        server_scope = Get-SafeScope -Path $serverPath
        server_sha256 = (Get-FileHash -LiteralPath $serverPath -Algorithm SHA256).Hash.ToLowerInvariant()
        pe_machine = $wpsMachine
        signature_status = 'NOT_CHECKED_OFFLINE_PREFLIGHT'
      }
    }
  } finally {
    $classes.Dispose()
  }
  $report.wps_x86_com_registration = $wpsRows
  $validWps = @($wpsRows | Where-Object { $_.pe_machine -eq 0x014c })
  if ($validWps.Count -gt 0) {
    $report.status = 'PASS_TARGET_PACKAGE_PREFLIGHT_WPS_X86_IDENTITY_ONLY'
  } elseif ($wpsRows.Count -gt 0) {
    $report.status = 'PASS_TARGET_PACKAGE_PREFLIGHT_WPS_IDENTITY_NEEDS_REVIEW'
  } else {
    $report.status = 'PASS_TARGET_PACKAGE_PREFLIGHT_WPS_NOT_FOUND'
  }
} catch {
  $code = [string]$_.Exception.Message
  $report.status = 'BLOCKED'
  $report.error_code = if ($code -match '^[A-Z0-9_]+$') { $code } else { 'TARGET_PREFLIGHT_UNEXPECTED_ERROR' }
} finally {
  $report.verified_at_utc = [DateTime]::UtcNow.ToString('o')
  $receiptParent = Split-Path -Parent $receiptPath
  if ($receiptParent) { New-Item -ItemType Directory -Path $receiptParent -Force | Out-Null }
  [IO.File]::WriteAllText(
    $receiptPath,
    ($report | ConvertTo-Json -Depth 8),
    (New-Object Text.UTF8Encoding($false))
  )
  Write-Output "TARGET_PREFLIGHT_RECEIPT=$receiptPath"
  Write-Output "TARGET_PREFLIGHT_STATUS=$($report.status)"
}

if ($report.status -eq 'BLOCKED') { exit 1 }
exit 0
)][string]$ExpectedSourceCommit,
  [Parameter(Mandatory = $true)][string]$OutputReceipt
)

# Read-only target-device preflight. It never installs, uninstalls, edits registry,
# starts WPS, opens user documents, changes PartyOps data, or contacts the network.
$ErrorActionPreference = 'Stop'
Set-StrictMode -Version Latest

$requestedRoot = [IO.Path]::GetFullPath($InstallRoot).TrimEnd([char]92)
$receiptPath = [IO.Path]::GetFullPath($OutputReceipt)
if ($receiptPath.Equals($requestedRoot, [StringComparison]::OrdinalIgnoreCase) -or
    $receiptPath.StartsWith($requestedRoot + [char]92, [StringComparison]::OrdinalIgnoreCase)) {
  throw 'TARGET_RECEIPT_MUST_BE_OUTSIDE_INSTALL_ROOT'
}

function Get-PeMachine {
  param([Parameter(Mandatory = $true)][string]$Path)
  $stream = $null
  try {
    $stream = [IO.File]::Open($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::Read)
    if ($stream.Length -lt 64) { return $null }
    $reader = New-Object IO.BinaryReader($stream)
    $stream.Position = 0
    if ($reader.ReadUInt16() -ne 0x5A4D) { return $null }
    $stream.Position = 60
    $offset = $reader.ReadInt32()
    if ($offset -lt 64 -or $offset -gt ($stream.Length - 6)) { throw 'TARGET_PE_INVALID' }
    $stream.Position = $offset
    if ($reader.ReadUInt32() -ne 0x4550) { throw 'TARGET_PE_INVALID' }
    return [int]$reader.ReadUInt16()
  } finally {
    if ($stream) { $stream.Dispose() }
  }
}

function Get-SafeScope {
  param([string]$Path)
  if ($Path -match '(?i)^C:\\Program Files(?: \(x86\))?\\') { return 'program-files' }
  if ($Path -match '(?i)^[A-Z]:\\Users\\[^\\]+\\AppData\\') { return 'user-profile' }
  return 'other'
}

$report = [ordered]@{
  schema_version = 1
  purpose = 'READ_ONLY_WINDOWS10_ARM64_PACKAGE_PREFLIGHT'
  verified_at_utc = $null
  status = 'NOT_RUN'
  windows10_arm64_host_observed = $false
  windows_build = $null
  windows_display_version = $null
  os_architecture = $null
  package_version = $null
  package_source_commit = $null
  manifest_files_verified = 0
  pe_files_verified = 0
  main_executable_architecture = $null
  formatter_host_architecture = $null
  dotnet_framework_x86_release = $null
  wps_x86_com_registration = @()
  wps_com_activation_tested = $false
  real_wps_formatting_tested = $false
  wps_signature_checked = $false
  upgrade_rollback_tested = $false
  network_access_used = $false
  release_ready = $false
  error_code = $null
}

try {
  $os = Get-ItemProperty -LiteralPath 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion'
  $build = [int]$os.CurrentBuildNumber
  $displayVersion = [string]$os.DisplayVersion
  $productName = [string]$os.ProductName
  $osArchitecture = [Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
  $report.windows_build = $build
  $report.windows_display_version = $displayVersion
  $report.os_architecture = $osArchitecture

  if (-not [Environment]::Is64BitOperatingSystem -or
      $osArchitecture -ne 'Arm64' -or
      $build -ne 19045 -or
      $displayVersion -ne '22H2' -or
      $productName -notmatch 'Windows 10') {
    throw 'TARGET_WINDOWS10_22H2_ARM64_REQUIRED'
  }
  $report.windows10_arm64_host_observed = $true

  $root = (Resolve-Path -LiteralPath $InstallRoot).Path.TrimEnd('\')
  if (-not (Test-Path -LiteralPath $root -PathType Container)) { throw 'TARGET_INSTALL_ROOT_MISSING' }
  $rootPrefix = $root + '\'
  $manifestPath = Join-Path $root 'release-manifest.json'
  if (-not (Test-Path -LiteralPath $manifestPath -PathType Leaf)) { throw 'TARGET_RELEASE_MANIFEST_MISSING' }
  $manifest = Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
  if ($manifest.schema_version -ne 1 -or
      $manifest.product -ne 'PartyOps' -or
      $manifest.platform -ne 'windows' -or
      $manifest.architecture -ne 'arm64' -or
      $manifest.runtime_profile -ne 'arm64-win10-qa' -or
      [string]$manifest.source_commit -notmatch '^[0-9a-f]{40}$' -or
      @($manifest.files).Count -lt 1) {
    throw 'TARGET_PACKAGE_IDENTITY_INVALID'
  }
  $report.package_version = [string]$manifest.version
  $report.package_source_commit = [string]$manifest.source_commit

  $seen = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
  $peCount = 0
  $verifiedCount = 0
  foreach ($entry in @($manifest.files)) {
    $relative = [string]$entry.path
    if (-not $relative -or $relative.Contains(':')) { throw 'TARGET_MANIFEST_PATH_INVALID' }
    $relative = $relative.Replace('\', '/')
    $parts = $relative.Split('/')
    if ([IO.Path]::IsPathRooted($relative) -or
        @($parts | Where-Object { $_ -eq '..' -or $_ -eq '' }).Count -gt 0 -or
        -not $seen.Add($relative)) {
      throw 'TARGET_MANIFEST_PATH_INVALID_OR_DUPLICATE'
    }
    $candidate = [IO.Path]::GetFullPath((Join-Path $root ($relative.Replace('/', '\'))))
    if (-not $candidate.StartsWith($rootPrefix, [StringComparison]::OrdinalIgnoreCase)) {
      throw 'TARGET_MANIFEST_PATH_ESCAPES_INSTALL_ROOT'
    }
    if (-not (Test-Path -LiteralPath $candidate -PathType Leaf)) {
      throw 'TARGET_MANIFEST_FILE_MISSING'
    }
    $file = Get-Item -LiteralPath $candidate
    if ($file.Attributes -band [IO.FileAttributes]::ReparsePoint) {
      throw 'TARGET_MANIFEST_REPARSE_POINT_REJECTED'
    }
    if ([long]$file.Length -ne [long]$entry.size) { throw 'TARGET_MANIFEST_FILE_SIZE_MISMATCH' }
    $actualHash = (Get-FileHash -LiteralPath $candidate -Algorithm SHA256).Hash.ToLowerInvariant()
    if ($actualHash -ne ([string]$entry.sha256).ToLowerInvariant()) {
      throw 'TARGET_MANIFEST_FILE_HASH_MISMATCH'
    }
    $verifiedCount++

    $machine = Get-PeMachine -Path $candidate
    if ($null -ne $machine) {
      $peCount++
      $isFormatter = $relative.StartsWith('formatter-host/', [StringComparison]::OrdinalIgnoreCase)
      if ($isFormatter -and $machine -ne 0x014c) { throw 'TARGET_FORMATTER_PE_MUST_BE_X86' }
      if (-not $isFormatter -and $machine -ne 0xaa64) { throw 'TARGET_PACKAGE_PE_MUST_BE_ARM64' }
    }
  }
  $report.manifest_files_verified = $verifiedCount
  $report.pe_files_verified = $peCount

  $mainExe = Join-Path $root 'PartyOps.exe'
  if ((Get-PeMachine -Path $mainExe) -ne 0xaa64) { throw 'TARGET_MAIN_EXECUTABLE_NOT_ARM64' }
  $report.main_executable_architecture = 'ARM64'

  $formatterRoot = Join-Path $root 'formatter-host'
  $formatterExe = Join-Path $formatterRoot 'PartyOps.DocumentFormatter.Host.exe'
  $formatterRecordPath = Join-Path $formatterRoot 'source-host.json'
  if (-not (Test-Path -LiteralPath $formatterExe -PathType Leaf) -or
      -not (Test-Path -LiteralPath $formatterRecordPath -PathType Leaf)) {
    throw 'TARGET_FORMATTER_HOST_MISSING'
  }
  $formatterRecord = Get-Content -LiteralPath $formatterRecordPath -Raw | ConvertFrom-Json
  $formatterHash = (Get-FileHash -LiteralPath $formatterExe -Algorithm SHA256).Hash.ToLowerInvariant()
  if ((Get-PeMachine -Path $formatterExe) -ne 0x014c -or
      $formatterRecord.platform -ne 'windows' -or
      $formatterRecord.architecture -ne 'x86' -or
      $formatterRecord.adapter -ne 'dotnet-framework-com-source' -or
      $formatterRecord.source_project -ne 'PartyOps.DocumentFormatter.AddIn' -or
      @($formatterRecord.features).Count -ne 6 -or
      $formatterRecord.capabilities -ne 25 -or
      $formatterRecord.host_sha256 -ne $formatterHash) {
    throw 'TARGET_FORMATTER_SOURCE_OR_HASH_INVALID'
  }
  $report.formatter_host_architecture = 'x86'

  $registry = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
    [Microsoft.Win32.RegistryHive]::LocalMachine,
    [Microsoft.Win32.RegistryView]::Registry32
  )
  try {
    $dotnetKey = $registry.OpenSubKey('SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full')
    if ($null -eq $dotnetKey) { throw 'TARGET_DOTNET48_X86_REGISTRY_VIEW_MISSING' }
    try { $dotnetRelease = [int]$dotnetKey.GetValue('Release', 0) }
    finally { $dotnetKey.Dispose() }
  } finally {
    $registry.Dispose()
  }
  $report.dotnet_framework_x86_release = $dotnetRelease
  if ($dotnetRelease -lt 528372) { throw 'TARGET_DOTNET48_X86_REQUIRED' }

  # Inspect only the x86 COM registry view. This is identity evidence, not COM activation or signature validation.
  $classes = [Microsoft.Win32.RegistryKey]::OpenBaseKey(
    [Microsoft.Win32.RegistryHive]::ClassesRoot,
    [Microsoft.Win32.RegistryView]::Registry32
  )
  $wpsRows = @()
  try {
    foreach ($progId in @('KWPS.Application', 'Kwps.Application', 'Wps.Application')) {
      $progKey = $classes.OpenSubKey($progId + '\CLSID')
      if ($null -eq $progKey) { continue }
      try { $clsid = [string]$progKey.GetValue('') }
      finally { $progKey.Dispose() }
      if ($clsid -notmatch '^\{[a-fA-F0-9-]{36}\}$') { continue }
      $serverKey = $classes.OpenSubKey('CLSID\' + $clsid + '\LocalServer32')
      if ($null -eq $serverKey) { continue }
      try { $serverValue = [string]$serverKey.GetValue('') }
      finally { $serverKey.Dispose() }
      $serverPath = $null
      if ($serverValue -match '^\s*"([^"]+\.exe)"') { $serverPath = $Matches[1] }
      elseif ($serverValue -match '^\s*(.+?\.exe)(?:\s|$)') { $serverPath = $Matches[1] }
      if (-not $serverPath -or -not (Test-Path -LiteralPath $serverPath -PathType Leaf)) { continue }
      $wpsMachine = Get-PeMachine -Path $serverPath
      $wpsRows += [ordered]@{
        prog_id = $progId
        clsid = $clsid
        server_executable_name = [IO.Path]::GetFileName($serverPath)
        server_scope = Get-SafeScope -Path $serverPath
        server_sha256 = (Get-FileHash -LiteralPath $serverPath -Algorithm SHA256).Hash.ToLowerInvariant()
        pe_machine = $wpsMachine
        signature_status = 'NOT_CHECKED_OFFLINE_PREFLIGHT'
      }
    }
  } finally {
    $classes.Dispose()
  }
  $report.wps_x86_com_registration = $wpsRows
  $validWps = @($wpsRows | Where-Object { $_.pe_machine -eq 0x014c })
  if ($validWps.Count -gt 0) {
    $report.status = 'PASS_TARGET_PACKAGE_PREFLIGHT_WPS_X86_IDENTITY_ONLY'
  } elseif ($wpsRows.Count -gt 0) {
    $report.status = 'PASS_TARGET_PACKAGE_PREFLIGHT_WPS_IDENTITY_NEEDS_REVIEW'
  } else {
    $report.status = 'PASS_TARGET_PACKAGE_PREFLIGHT_WPS_NOT_FOUND'
  }
} catch {
  $code = [string]$_.Exception.Message
  $report.status = 'BLOCKED'
  $report.error_code = if ($code -match '^[A-Z0-9_]+$') { $code } else { 'TARGET_PREFLIGHT_UNEXPECTED_ERROR' }
} finally {
  $report.verified_at_utc = [DateTime]::UtcNow.ToString('o')
  $receiptParent = Split-Path -Parent $receiptPath
  if ($receiptParent) { New-Item -ItemType Directory -Path $receiptParent -Force | Out-Null }
  [IO.File]::WriteAllText(
    $receiptPath,
    ($report | ConvertTo-Json -Depth 8),
    (New-Object Text.UTF8Encoding($false))
  )
  Write-Output "TARGET_PREFLIGHT_RECEIPT=$receiptPath"
  Write-Output "TARGET_PREFLIGHT_STATUS=$($report.status)"
}

if ($report.status -eq 'BLOCKED') { exit 1 }
exit 0

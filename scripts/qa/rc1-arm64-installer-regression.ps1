param(
  [Parameter(Mandatory=$true)][string]$Installer,
  [Parameter(Mandatory=$true)][string]$ExpectedSha256,
  [Parameter(Mandatory=$true)][string]$ExpectedSourceCommit,
  [Parameter(Mandatory=$true)][string]$OutputDirectory,
  [switch]$OnlyStaleDrive
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest

function Write-Utf8NoBom([string]$Path,[string]$Value) {
  [IO.File]::WriteAllText($Path,$Value,[Text.UTF8Encoding]::new($false))
}
function Write-Stage([string]$Name,[object]$Value) {
  $script:Report[$Name]=$Value
  Write-Host "REGRESSION_$Name=$Value"
}
function Get-PeMachine([string]$Path) {
  $s=[IO.File]::OpenRead($Path)
  try {
    if($s.Length -lt 64){ return $null }
    $r=[IO.BinaryReader]::new($s)
    if($r.ReadUInt16() -ne 0x5A4D){ return $null }
    $s.Position=60
    $offset=$r.ReadInt32()
    if($offset -lt 64 -or $offset -gt ($s.Length-6)){ throw "INVALID_PE_OFFSET $Path" }
    $s.Position=$offset
    if($r.ReadUInt32() -ne 0x4550){ throw "INVALID_PE_SIGNATURE $Path" }
    return [int]$r.ReadUInt16()
  } finally { $s.Dispose() }
}
function Invoke-Setup([string]$Stage,[string[]]$Arguments,[bool]$ExpectSuccess,[int]$TimeoutSeconds=900) {
  $log=Join-Path $OutputDirectory "$Stage-inno.log"
  $setupArgs=@($Arguments)+@('/LOG="' + $log + '"')
  $timer=[Diagnostics.Stopwatch]::StartNew()
  $p=Start-Process -FilePath $Installer -ArgumentList $setupArgs -PassThru
  try {
    if(-not $p.WaitForExit($TimeoutSeconds * 1000)){
      try{$p.Kill()}catch{}
      throw "INSTALLER_TIMEOUT $Stage"
    }
    $code=$p.ExitCode
  } finally { $timer.Stop(); $p.Dispose() }
  Write-Stage "$($Stage)_exit_code" $code
  Write-Stage "$($Stage)_elapsed_seconds" ([Math]::Round($timer.Elapsed.TotalSeconds,2))
  if($ExpectSuccess -and $code -ne 0){ throw "INSTALLER_EXPECTED_SUCCESS $Stage exit=$code" }
  if((-not $ExpectSuccess) -and $code -eq 0){ throw "INSTALLER_EXPECTED_FAIL_CLOSED $Stage unexpectedly succeeded" }
  return $log
}
function Assert-NoPartyOpsServices {
  foreach($name in @('PartyOpsHost','PartyOpsUpdateService')){
    $s=Get-Service -Name $name -ErrorAction SilentlyContinue
    if($s){ throw "UNEXPECTED_PARTYOPS_SERVICE_AFTER_UNINSTALL $name $($s.Status)" }
  }
}
function Verify-InstalledBundle([string]$Program,[string]$Scenario) {
  $manifestPath=Join-Path $Program 'release-manifest.json'
  $manifest=Get-Content -LiteralPath $manifestPath -Raw | ConvertFrom-Json
  if($manifest.version -ne '1.4.6-rc.1' -or $manifest.platform -ne 'windows' -or
     $manifest.architecture -ne 'arm64' -or $manifest.source_commit -ne $ExpectedSourceCommit -or
     $manifest.runtime_profile -ne 'arm64-win10-qa'){
    throw "MANIFEST_CONTRACT_INVALID $Scenario"
  }
  $verified=0
  foreach($row in $manifest.files){
    $relative=([string]$row.path).Replace('/','\')
    $path=Join-Path $Program $relative
    if(-not (Test-Path -LiteralPath $path -PathType Leaf)){ throw "MANIFEST_FILE_MISSING $Scenario $relative" }
    $actual=(Get-FileHash -Algorithm SHA256 -LiteralPath $path).Hash.ToLowerInvariant()
    if($actual -ne ([string]$row.sha256).ToLowerInvariant()){ throw "MANIFEST_HASH_MISMATCH $Scenario $relative" }
    $verified++
  }
  $peCount=0; $nativeCount=0; $formatterCount=0; $innoUninstallerCount=0
  foreach($file in Get-ChildItem -LiteralPath $Program -Recurse -File){
    $machine=Get-PeMachine $file.FullName
    if($null -eq $machine){
      if($file.Extension -in @('.exe','.dll','.pyd')){ throw "EXPECTED_PE_HEADER_MISSING $($file.FullName)" }
      continue
    }
    $relative=$file.FullName.Substring($Program.Length).TrimStart('\')
    if([IO.Path]::GetFileName($relative) -ieq 'unins000.exe'){
      if($machine -ne 0x014c){ throw "INNO_UNINSTALLER_PE_MACHINE_INVALID $relative machine=$machine" }
      $innoUninstallerCount++
      continue
    }
    $isFormatter=$relative.StartsWith('formatter-host\',[StringComparison]::OrdinalIgnoreCase)
    if($isFormatter){
      if($machine -ne 0x014c){ throw "FORMATTER_HOST_NON_X86_PE $relative machine=$machine" }
      $formatterCount++
    } else {
      if($machine -ne 0xaa64){ throw "APP_BUNDLE_NON_ARM64_PE $relative machine=$machine" }
      $nativeCount++
    }
    $peCount++
  }
  if($nativeCount -lt 9 -or $formatterCount -lt 1 -or $peCount -lt 453){
    throw "INSTALLED_PE_AUDIT_INCOMPLETE $Scenario total=$peCount native=$nativeCount formatter=$formatterCount"
  }
  $entrypoints=@(Get-ChildItem -LiteralPath $Program -File -Filter 'PartyOps*.exe' | Where-Object { (Get-PeMachine $_.FullName) -eq 0xaa64 })
  if($entrypoints.Count -lt 9){ throw "NATIVE_ENTRYPOINT_COUNT_LOW $Scenario $($entrypoints.Count)" }
  Write-Stage "$($Scenario)_manifest_files_verified" $verified
  Write-Stage "$($Scenario)_installed_pe_files_verified" $peCount
  Write-Stage "$($Scenario)_native_arm64_pe_count" $nativeCount
  Write-Stage "$($Scenario)_x86_formatter_pe_count" $formatterCount
  Write-Stage "$($Scenario)_inno_uninstaller_pe_count" $innoUninstallerCount
  Write-Stage "$($Scenario)_native_entrypoints_verified" $entrypoints.Count
  return $manifest
}
function Invoke-InstalledSelfTests([string]$Program,[string]$Scenario,[bool]$RunLauncher) {
  $exe=Join-Path $Program 'PartyOps.exe'
  $out=Join-Path $OutputDirectory $Scenario
  New-Item -ItemType Directory -Force $out | Out-Null
  $stdout=Join-Path $out 'startup-selftest.stdout.txt'
  $stderr=Join-Path $out 'startup-selftest.stderr.txt'
  $p=Start-Process -FilePath $exe -ArgumentList '--startup-self-test' -RedirectStandardOutput $stdout -RedirectStandardError $stderr -PassThru
  try {
    if(-not $p.WaitForExit(180000)){ try{$p.Kill()}catch{}; throw "STARTUP_SELFTEST_TIMEOUT $Scenario" }
    if($p.ExitCode -ne 0){ throw "STARTUP_SELFTEST_FAILED $Scenario exit=$($p.ExitCode)" }
  } finally { $p.Dispose() }
  Write-Stage "$($Scenario)_startup_selftest" 'PASS'
  $formatterRoot=Join-Path $Program 'formatter-host'
  $formatterReceipt=Join-Path $out 'formatter-x86-emulation-selftest.json'
  $formatterScript=Join-Path $PSScriptRoot '..\..\qa\vm-lab\scripts\verify-windows-arm64-x86-formatter-host.ps1'
  try {
    & $formatterScript -FormatterRoot $formatterRoot -OutputReceipt $formatterReceipt
  } catch {
    throw "FORMATTER_X86_EMULATION_SELFTEST_FAILED $Scenario : $($_.Exception.Message)"
  }
  if(-not (Test-Path -LiteralPath $formatterReceipt -PathType Leaf)){ throw "FORMATTER_X86_EMULATION_RECEIPT_MISSING $Scenario" }
  Write-Stage "$($Scenario)_formatter_x86_emulation_selftest" 'PASS'
  if($RunLauncher){
    $launcher=Join-Path $Program 'PartyOpsLauncher.exe'
    $p=Start-Process -FilePath $launcher -ArgumentList '--background' -PassThru
    try {
      if(-not $p.WaitForExit(180000)){ try{$p.Kill()}catch{}; throw "LAUNCHER_PREFLIGHT_TIMEOUT $Scenario" }
      if($p.ExitCode -ne 0){ throw "LAUNCHER_PREFLIGHT_FAILED $Scenario exit=$($p.ExitCode)" }
    } finally { $p.Dispose() }
    Write-Stage "$($Scenario)_launcher_background_preflight" 'PASS'
  }
}
function Invoke-Uninstall([string]$Program,[string]$Scenario) {
  $uninstaller=Join-Path $Program 'unins000.exe'
  if(-not (Test-Path -LiteralPath $uninstaller -PathType Leaf)){ throw "UNINSTALLER_MISSING $Scenario" }
  $log=Join-Path $OutputDirectory "$Scenario-uninstall.log"
  $uninstallArgs=@('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',('/LOG="' + $log + '"'))
  $timer=[Diagnostics.Stopwatch]::StartNew()
  $p=Start-Process -FilePath $uninstaller -ArgumentList $uninstallArgs -PassThru
  try {
    if(-not $p.WaitForExit(900000)){ try{$p.Kill()}catch{}; throw "UNINSTALL_TIMEOUT $Scenario" }
    if($p.ExitCode -ne 0){ throw "UNINSTALL_FAILED $Scenario exit=$($p.ExitCode)" }
  } finally { $p.Dispose() }
  # Inno Setup can return from its first phase before the second-phase
  # cleanup has flushed the final log receipt and removed the install directory.
  $cleanupDeadline=[DateTime]::UtcNow.AddSeconds(30)
  $uninstallText=''
  do {
    if(Test-Path -LiteralPath $log){ $uninstallText=Get-Content -LiteralPath $log -Raw }
    if($uninstallText -match 'Uninstallation process succeeded' -and
       $uninstallText -match 'Removed all\? Yes'){ break }
    Start-Sleep -Milliseconds 250
  } while([DateTime]::UtcNow -lt $cleanupDeadline)
  if($uninstallText -notmatch 'Uninstallation process succeeded' -or
     $uninstallText -notmatch 'Removed all\? Yes'){
    throw "UNINSTALL_RECEIPT_NOT_SUCCESSFUL $Scenario"
  }
  # Once the second-phase success receipt is written, poll the final filesystem
  # state as a separate assertion instead of racing the deferred directory delete.
  $deadline=[DateTime]::UtcNow.AddSeconds(30)
  while((Test-Path -LiteralPath $Program) -and [DateTime]::UtcNow -lt $deadline){
    Start-Sleep -Milliseconds 250
  }
  if(Test-Path -LiteralPath $Program){
    $left=@(Get-ChildItem -LiteralPath $Program -Recurse -Force -ErrorAction SilentlyContinue | Select-Object -First 20 -ExpandProperty FullName)
    throw "PROGRAM_DIRECTORY_REMAINS_AFTER_UNINSTALL $Scenario leftovers=$($left -join '|')"
  }
  $serviceDeadline=[DateTime]::UtcNow.AddSeconds(15)
  while([DateTime]::UtcNow -lt $serviceDeadline){
    $present=@(Get-Service -Name 'PartyOpsHost','PartyOpsUpdateService' -ErrorAction SilentlyContinue)
    if($present.Count -eq 0){ break }
    Start-Sleep -Milliseconds 250
  }
  Assert-NoPartyOpsServices
  $timer.Stop()
  Write-Stage "$($Scenario)_uninstall_elapsed_seconds" ([Math]::Round($timer.Elapsed.TotalSeconds,2))
  Write-Stage "$($Scenario)_uninstall" 'PASS'
}
function Remove-TestControlRoot {
  $control=Join-Path $env:ProgramData 'PartyOps'
  if(Test-Path -LiteralPath $control){ Remove-Item -LiteralPath $control -Recurse -Force }
}
function Set-StaleInstallRegistry([string]$Path) {
  $app='{1C8EFC63-CAFC-46EF-A5E3-D3D119B5BB3A}_is1'
  $base=[Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine,[Microsoft.Win32.RegistryView]::Registry64)
  try {
    foreach($sub in @(
      "Software\Microsoft\Windows\CurrentVersion\Uninstall\$app",
      "Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\$app"
    )){
      $key=$base.CreateSubKey($sub)
      try { $key.SetValue('InstallLocation',$Path,[Microsoft.Win32.RegistryValueKind]::String) }
      finally { $key.Dispose() }
    }
  } finally { $base.Dispose() }
}
function Remove-StaleInstallRegistry {
  $app='{1C8EFC63-CAFC-46EF-A5E3-D3D119B5BB3A}_is1'
  $base=[Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine,[Microsoft.Win32.RegistryView]::Registry64)
  try {
    foreach($sub in @(
      "Software\Microsoft\Windows\CurrentVersion\Uninstall\$app",
      "Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\$app"
    )){ $base.DeleteSubKeyTree($sub,$false) }
  } finally { $base.Dispose() }
}

$OutputDirectory=[IO.Path]::GetFullPath($OutputDirectory)
New-Item -ItemType Directory -Force $OutputDirectory | Out-Null
$Report=[ordered]@{
  schema_version=1
  source_commit=$ExpectedSourceCommit
  installer_sha256_expected=$ExpectedSha256.ToLowerInvariant()
  installer_sha256_actual=$null
  runner_os=[Environment]::OSVersion.VersionString
  runner_architecture=[Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
  windows10_arm64_tested=$false
  real_wps_tested=$false
  status='RUNNING'
  only_stale_drive=[bool]$OnlyStaleDrive
  scenarios=[ordered]@{}
}
$reportPath=Join-Path $OutputDirectory 'installer-regression-receipt.json'
try {
  if($Report.runner_architecture -ne 'Arm64'){ throw "NATIVE_ARM64_RUNNER_REQUIRED got=$($Report.runner_architecture)" }
  $os=Get-CimInstance Win32_OperatingSystem
  Write-Stage 'runner_caption' $os.Caption
  Write-Stage 'runner_build' $os.BuildNumber
  if([int]$os.BuildNumber -lt 19045){ throw "WINDOWS_BUILD_BELOW_PACKAGE_MINIMUM $($os.BuildNumber)" }
  $Installer=[IO.Path]::GetFullPath($Installer)
  $actual=(Get-FileHash -Algorithm SHA256 -LiteralPath $Installer).Hash.ToLowerInvariant()
  Write-Stage 'installer_sha256_actual' $actual
  if($actual -ne $ExpectedSha256.ToLowerInvariant()){ throw 'INSTALLER_SHA256_MISMATCH' }
  if((Get-AuthenticodeSignature -LiteralPath $Installer).Status -ne 'NotSigned'){ throw 'UNSIGNED_QA_EXPECTED' }
  if((Get-PeMachine $Installer) -ne 0x014c){ throw 'INNO_BOOTSTRAPPER_PE_MACHINE_UNEXPECTED' }
  $script:Report.installer_sha256_actual=$actual
  $control=Join-Path $env:ProgramData 'PartyOps'
  if(Test-Path -LiteralPath $control){ throw 'HOSTED_RUNNER_HAS_PREEXISTING_PARTYOPS_CONTROL_ROOT' }
  Assert-NoPartyOpsServices
  $id=[guid]::NewGuid().ToString('N')

  if(-not $OnlyStaleDrive){
  # Scenario 1: arbitrary Unicode/space program path, independent data path,
  # exact manifest/hash audit, same-version in-place reinstall, data retention.
  $qaRoot="C:\PartyOps-Installer-QA-$id"
  $program=Join-Path $qaRoot 'Program Files 中文 空格'
  $data=Join-Path $qaRoot 'Business Data 中文 空格'
  New-Item -ItemType Directory -Force $control | Out-Null
  New-Item -ItemType Directory -Force $data | Out-Null
  Write-Utf8NoBom (Join-Path $control 'install-data-dir.txt') $data
  $null=Invoke-Setup 'custom-path-first-install' @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',('/DIR="' + $program + '"')) $true
  if(-not (Test-Path -LiteralPath (Join-Path $program 'PartyOps.exe'))){ throw 'CUSTOM_PATH_INSTALL_MISSING_MAIN_EXE' }
  $marker=Get-Content -LiteralPath (Join-Path $control 'install-data-dir.txt') -Raw
  if($marker.Trim() -ne $data){ throw "CUSTOM_DATA_DIRECTORY_NOT_PERSISTED value=$($marker.Trim())" }
  $null=Verify-InstalledBundle $program 'custom_path_first'
  Invoke-InstalledSelfTests $program 'custom_path_first' $true
  New-Item -ItemType Directory -Force $data | Out-Null
  $sentinel=Join-Path $data 'qa-data-preservation-sentinel.txt'
  Write-Utf8NoBom $sentinel 'PartyOps QA data must survive same-version reinstall and uninstall'
  $null=Invoke-Setup 'same-version-in-place-reinstall' @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',('/DIR="' + $program + '"')) $true
  if((Get-Content -LiteralPath $sentinel -Raw).Trim() -ne 'PartyOps QA data must survive same-version reinstall and uninstall'){ throw 'DATA_SENTINEL_LOST_DURING_REINSTALL' }
  if((Get-Content -LiteralPath (Join-Path $control 'install-data-dir.txt') -Raw).Trim() -ne $data){ throw 'DATA_DIRECTORY_CHANGED_DURING_REINSTALL' }
  $null=Verify-InstalledBundle $program 'custom_path_reinstall'
  Invoke-InstalledSelfTests $program 'custom_path_reinstall' $true
  Invoke-Uninstall $program 'custom_path'
  if(-not (Test-Path -LiteralPath $sentinel)){ throw 'BUSINESS_DATA_DELETED_BY_UNINSTALL' }
  Write-Stage 'custom_path_data_survives_uninstall' 'PASS'
  $Report.scenarios.custom_path_and_reinstall='PASS'
  Remove-TestControlRoot
  if(Test-Path -LiteralPath $qaRoot){ Remove-Item -LiteralPath $qaRoot -Recurse -Force }
  Assert-NoPartyOpsServices

  }

  # Scenario 2: old E: installation and data pointers are stale. First prove
  # unattended setup fails closed without explicit acknowledgement, then prove
  # the acknowledged path falls back to a fresh local location without claiming
  # that data from the detached disk was recovered.
  $staleInstall="E:\PartyOps-Old-Install-$id"
  $staleData="E:\PartyOps-Old-Data-$id"
  $eDrive=Get-PSDrive -Name E -ErrorAction SilentlyContinue
  Write-Stage 'e_drive_root_present' ([bool]$eDrive)
  if($eDrive -and (Test-Path -LiteralPath (Join-Path $staleInstall 'PartyOps.exe'))){ throw 'STALE_E_TEST_PATH_COLLISION' }
  $fallbackProgram=Join-Path $env:ProgramFiles 'PartyOps'
  if(Test-Path -LiteralPath $fallbackProgram){ throw 'DEFAULT_PARTYOPS_INSTALL_ALREADY_EXISTS' }
  New-Item -ItemType Directory -Force $control | Out-Null
  $envText="PARTYOPS_MODE=personal" + [Environment]::NewLine + "PARTYOPS_DATA_DIR=$staleData" + [Environment]::NewLine
  Write-Utf8NoBom (Join-Path $control 'partyops.env') $envText
  Write-Utf8NoBom (Join-Path $control 'mode.json') '{"format_version":1,"mode":"personal"}'
  Write-Utf8NoBom (Join-Path $control 'install-data-dir.txt') $staleData
  Set-StaleInstallRegistry $staleInstall
  $negativeLog=Invoke-Setup 'missing-old-data-disk-no-ack' @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART') $false 60
  $negativeText=Get-Content -LiteralPath $negativeLog -Raw
  if($negativeText -notmatch 'PARTYOPS_OLD_DATA_DISK_MISSING'){ throw 'MISSING_DATA_NEGATIVE_TEST_DID_NOT_REPORT_EXPECTED_DIAGNOSTIC' }
  if(Test-Path -LiteralPath (Join-Path $fallbackProgram 'PartyOps.exe')){ throw 'MISSING_DATA_NEGATIVE_TEST_PARTIALLY_INSTALLED' }
  Assert-NoPartyOpsServices
  Write-Stage 'missing_old_data_without_ack' 'PASS_FAIL_CLOSED'
  $null=Invoke-Setup 'missing-old-data-explicit-ack' @('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART','/ALLOWMISSINGDATA=1') $true
  if(-not (Test-Path -LiteralPath (Join-Path $fallbackProgram 'PartyOps.exe'))){ throw 'STALE_INSTALL_PATH_DID_NOT_FALL_BACK_TO_SYSTEM_DISK' }
  $newMarker=Get-Content -LiteralPath (Join-Path $control 'install-data-dir.txt') -Raw
  $expectedFallback=Join-Path $env:ProgramData 'PartyOps-Data'
  if($newMarker.Trim() -ne $expectedFallback){ throw "STALE_DATA_PATH_DID_NOT_FALL_BACK expected=$expectedFallback actual=$($newMarker.Trim())" }
  if($newMarker -match '^[Ee]:\\'){ throw 'STALE_DATA_PATH_RETAINED_UNAVAILABLE_E_DRIVE' }
  $null=Verify-InstalledBundle $fallbackProgram 'missing_old_drive_fallback'
  Invoke-InstalledSelfTests $fallbackProgram 'missing_old_drive_fallback' $false
  $Report.scenarios.missing_old_drive_without_ack='PASS_FAIL_CLOSED'
  $Report.scenarios.missing_old_drive_with_ack='PASS_FALLBACK'
  Invoke-Uninstall $fallbackProgram 'missing_old_drive_fallback'
  Remove-TestControlRoot
  Remove-StaleInstallRegistry
  $Report.status='PASS_WINDOWS11_ARM64_CLOUD_INSTALLER_REGRESSION'
  $Report.windows10_arm64_tested=$false
  $Report.real_wps_tested=$false
  $Report.release_ready=$false
  $Report.completed_at_utc=[DateTime]::UtcNow.ToString('o')
  $Report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding utf8NoBOM
  Write-Host "INSTALLER_REGRESSION_STATUS=$($Report.status)"
}
catch {
  $Report.status='FAIL'
  $Report.error=$_.Exception.Message
  $Report.completed_at_utc=[DateTime]::UtcNow.ToString('o')
  $Report | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $reportPath -Encoding utf8NoBOM
  Write-Error $_
  throw
}
finally {
  try { Assert-NoPartyOpsServices } catch {}
  try { Remove-StaleInstallRegistry } catch {}
}

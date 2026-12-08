param(
  [Parameter(Mandatory=$true)][string]$Installer,
  [Parameter(Mandatory=$true)][string]$ExpectedSha256,
  [Parameter(Mandatory=$true)][string]$ExpectedSourceCommit,
  [Parameter(Mandatory=$true)][string]$OutputDirectory
)
$ErrorActionPreference='Stop'
Set-StrictMode -Version Latest
$ProgressPreference='SilentlyContinue'
New-Item -ItemType Directory -Force $OutputDirectory | Out-Null
$receiptPath=Join-Path $OutputDirectory 'wizard-gui-receipt.json'
$setupLog=Join-Path $OutputDirectory 'wizard-gui-install.log'
$uninstallLog=Join-Path $OutputDirectory 'wizard-gui-uninstall.log'
$setupProcess=$null
$uninstallProcess=$null
$shell=$null
$stage='preflight'
$timer=[System.Diagnostics.Stopwatch]::StartNew()
$setupSeconds=$null
$uninstallSeconds=$null
$setupExitCode=$null
$programRoot=Join-Path ([Environment]::GetFolderPath('ProgramFiles')) 'PartyOps'
$dataRoot=Join-Path ([Environment]::GetFolderPath('CommonApplicationData')) 'PartyOps-Data'
$sentinel=Join-Path $dataRoot 'wizard-gui-data-retention-sentinel.txt'
$expectedPages=@('welcome','program','data','ready')
$seenPages=[System.Collections.Generic.List[string]]::new()

function Get-LogText([string]$Path) {
  try {
    if(Test-Path -LiteralPath $Path -PathType Leaf){ return [IO.File]::ReadAllText($Path) }
  } catch {}
  return ''
}
function Wait-ForLogMarker([string]$Path,[string]$Marker,[int]$TimeoutSeconds,[System.Diagnostics.Process]$Process) {
  $deadline=[DateTime]::UtcNow.AddSeconds($TimeoutSeconds)
  do {
    $log=Get-LogText $Path
    if($log.Contains($Marker)){ return $log }
    if($Process){
      $Process.Refresh()
      if($Process.HasExited){ throw "WIZARD_PROCESS_EXITED_BEFORE_MARKER marker=$Marker exit=$($Process.ExitCode)" }
    }
    Start-Sleep -Milliseconds 200
  } while([DateTime]::UtcNow -lt $deadline)
  throw "WIZARD_LOG_MARKER_TIMEOUT marker=$Marker"
}
function Press-DefaultWizardButton([System.Diagnostics.Process]$Process,[string]$ExpectedPage,[string]$NextPage) {
  $null=Wait-ForLogMarker $setupLog "[PARTYOPS_WIZARD_PAGE] page=$ExpectedPage" 90 $Process
  $seenPages.Add($ExpectedPage)
  if(-not $shell.AppActivate([int]$Process.Id)){
    $Process.Refresh()
    throw "WIZARD_WINDOW_NOT_ACTIVATABLE page=$ExpectedPage pid=$($Process.Id) hwnd=$($Process.MainWindowHandle)"
  }
  Start-Sleep -Milliseconds 300
  $shell.SendKeys('{ENTER}')
  $null=Wait-ForLogMarker $setupLog "[PARTYOPS_WIZARD_PAGE] page=$NextPage" 90 $Process
}

try {
  if($ExpectedSha256 -notmatch '^[0-9a-fA-F]{64}$' -or $ExpectedSourceCommit -notmatch '^[0-9a-f]{40}$'){
    throw 'WIZARD_CANDIDATE_IDENTITY_INVALID'
  }
  if(-not (Test-Path -LiteralPath $Installer -PathType Leaf)){ throw 'WIZARD_INSTALLER_MISSING' }
  $actual=(Get-FileHash -Algorithm SHA256 -LiteralPath $Installer).Hash.ToLowerInvariant()
  if($actual -ne $ExpectedSha256.ToLowerInvariant()){ throw 'WIZARD_INSTALLER_SHA256_MISMATCH' }
  if((Get-AuthenticodeSignature -LiteralPath $Installer).Status -ne 'NotSigned'){
    throw 'WIZARD_QA_INSTALLER_SIGNATURE_STATE_UNEXPECTED'
  }
  if(Test-Path -LiteralPath $programRoot){ throw "WIZARD_PROGRAM_PATH_ALREADY_EXISTS $programRoot" }
  if(Test-Path -LiteralPath $dataRoot){ throw "WIZARD_DATA_PATH_ALREADY_EXISTS $dataRoot" }
  if(-not [Environment]::UserInteractive){
    $skip=[ordered]@{
      status='SKIPPED_NO_INTERACTIVE_DESKTOP'
      source_commit=$ExpectedSourceCommit
      installer_sha256=$actual
      reason='The hosted runner process has no interactive desktop session; no GUI clickability claim is made.'
    }
    $skip | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $receiptPath -Encoding utf8
    Write-Output 'SKIPPED_NO_INTERACTIVE_DESKTOP'
    return
  }

  $shell=New-Object -ComObject WScript.Shell
  $stage='interactive-setup'
  $setupProcess=Start-Process -FilePath $Installer -ArgumentList ('/LOG="' + $setupLog + '"') -PassThru
  Press-DefaultWizardButton $setupProcess 'welcome' 'program'
  Press-DefaultWizardButton $setupProcess 'program' 'data'
  Press-DefaultWizardButton $setupProcess 'data' 'ready'
  $null=Wait-ForLogMarker $setupLog 'Installation process succeeded' 900 $setupProcess
  $null=Wait-ForLogMarker $setupLog '[PARTYOPS_WIZARD_PAGE] page=14' 120 $setupProcess
  if(-not $shell.AppActivate([int]$setupProcess.Id)){ throw 'WIZARD_FINISH_WINDOW_NOT_ACTIVATABLE' }
  Start-Sleep -Milliseconds 300
  $shell.SendKeys('{ENTER}')
  if(-not $setupProcess.WaitForExit(120000)){ throw 'WIZARD_FINISH_BUTTON_DID_NOT_CLOSE_SETUP' }
  if($setupProcess.ExitCode -ne 0){ throw "WIZARD_SETUP_EXIT_NONZERO $($setupProcess.ExitCode)" }
  $timer.Stop()
  $setupSeconds=[Math]::Round($timer.Elapsed.TotalSeconds,2)

  $stage='verify-installed-default-paths'
  if(-not (Test-Path -LiteralPath (Join-Path $programRoot 'release-manifest.json') -PathType Leaf)){
    throw 'WIZARD_INSTALL_MANIFEST_MISSING'
  }
  if(-not (Test-Path -LiteralPath $dataRoot -PathType Container)){
    throw 'WIZARD_INSTALL_DATA_DIRECTORY_MISSING'
  }
  Set-Content -LiteralPath $sentinel -Value $ExpectedSourceCommit -Encoding utf8

  $stage='interactive-install-complete'
  $setupText=Get-LogText $setupLog
  foreach($page in $expectedPages){
    if(-not $setupText.Contains("[PARTYOPS_WIZARD_PAGE] page=$page")){ throw "WIZARD_PAGE_NOT_VISITED $page" }
  }
  if(-not $setupText.Contains('[PARTYOPS_WIZARD_PAGE] page=14')){ throw 'WIZARD_FINISH_PAGE_NOT_REACHED' }

  $stage='uninstall'
  $uninstaller=Join-Path $programRoot 'unins000.exe'
  if(-not (Test-Path -LiteralPath $uninstaller -PathType Leaf)){ throw 'WIZARD_UNINSTALLER_MISSING' }
  $uninstallTimer=[System.Diagnostics.Stopwatch]::StartNew()
  $uninstallArgs=@('/VERYSILENT','/SUPPRESSMSGBOXES','/NORESTART',('/LOG="' + $uninstallLog + '"'))
  $uninstallProcess=Start-Process -FilePath $uninstaller -ArgumentList $uninstallArgs -PassThru
  if(-not $uninstallProcess.WaitForExit(900000)){ try{$uninstallProcess.Kill()}catch{}; throw 'WIZARD_UNINSTALL_TIMEOUT' }
  if($uninstallProcess.ExitCode -ne 0){ throw "WIZARD_UNINSTALL_EXIT_NONZERO $($uninstallProcess.ExitCode)" }
  $deadline=[DateTime]::UtcNow.AddSeconds(30)
  $uninstallText=''
  do {
    $uninstallText=Get-LogText $uninstallLog
    if($uninstallText.Contains('Uninstallation process succeeded') -and $uninstallText.Contains('Removed all? Yes')){ break }
    Start-Sleep -Milliseconds 250
  } while([DateTime]::UtcNow -lt $deadline)
  if(-not $uninstallText.Contains('Uninstallation process succeeded') -or -not $uninstallText.Contains('Removed all? Yes')){
    throw 'WIZARD_UNINSTALL_SUCCESS_RECEIPT_MISSING'
  }
  $deadline=[DateTime]::UtcNow.AddSeconds(30)
  while((Test-Path -LiteralPath $programRoot) -and [DateTime]::UtcNow -lt $deadline){ Start-Sleep -Milliseconds 250 }
  if(Test-Path -LiteralPath $programRoot){ throw 'WIZARD_PROGRAM_DIRECTORY_REMAINS' }
  if(-not (Test-Path -LiteralPath $sentinel -PathType Leaf)){ throw 'WIZARD_UNINSTALL_DELETED_USER_DATA_SENTINEL' }
  $services=@(Get-Service -Name 'PartyOpsHost','PartyOpsUpdateService' -ErrorAction SilentlyContinue)
  if($services.Count -gt 0){ throw "WIZARD_UNINSTALL_LEFT_SERVICES $($services.Name -join ',')" }
  $uninstallTimer.Stop()
  $uninstallSeconds=[Math]::Round($uninstallTimer.Elapsed.TotalSeconds,2)
  $stage='passed'
  $receipt=[ordered]@{
    status='PASS_WINDOWS11_ARM64_INTERACTIVE_WIZARD'
    source_commit=$ExpectedSourceCommit
    installer_sha256=$actual
    runner_architecture=[System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString()
    program_directory=$programRoot
    data_directory=$dataRoot
    pages_visited=$seenPages.ToArray()
    finish_page_reached=$true
    setup_elapsed_seconds=$setupSeconds
    uninstall_elapsed_seconds=$uninstallSeconds
    data_sentinel_preserved_after_uninstall=$true
    wizard_log=$setupLog
    uninstall_log=$uninstallLog
  }
  $receipt | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $receiptPath -Encoding utf8
  Write-Output 'PASS_WINDOWS11_ARM64_INTERACTIVE_WIZARD'
}
catch {
  if($setupProcess){
    try{$setupProcess.Refresh(); if($setupProcess.HasExited){$setupExitCode=$setupProcess.ExitCode}}catch{}
  }
  $timer.Stop()
  $failure=[ordered]@{
    status='FAIL_WINDOWS11_ARM64_INTERACTIVE_WIZARD'
    stage=$stage
    source_commit=$ExpectedSourceCommit
    expected_sha256=$ExpectedSha256
    error=$_.Exception.Message
    setup_exit_code=$setupExitCode
    setup_log=$setupLog
    uninstall_log=$uninstallLog
    elapsed_seconds=[Math]::Round($timer.Elapsed.TotalSeconds,2)
  }
  $failure | ConvertTo-Json -Depth 5 | Set-Content -LiteralPath $receiptPath -Encoding utf8
  throw
}
finally {
  if($setupProcess){
    try{$setupProcess.Refresh(); if(-not $setupProcess.HasExited){$setupProcess.CloseMainWindow(); if(-not $setupProcess.WaitForExit(5000)){$setupProcess.Kill()}}}catch{}
    $setupProcess.Dispose()
  }
  if($uninstallProcess){try{$uninstallProcess.Dispose()}catch{}}
}

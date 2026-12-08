#define MyAppName "党建智办 PartyOps"
#define MyAppVersion "1.4.6-rc.1"
#define MyAppPublisher "PartyOps Local"
#define BuildRoot GetEnv("PARTYOPS_WINDOWS_BUILD_ROOT")
#define OutputRoot GetEnv("PARTYOPS_WINDOWS_OUTPUT_ROOT")
#ifdef PartyOpsArm64Win10QA
  #define PrerequisiteRoot GetEnv("PARTYOPS_WINDOWS_PREREQUISITES_ROOT")
#endif
#ifndef PartyOpsOutputBase
  #define PartyOpsOutputBase "PartyOps_1.4.6-rc.1_windows_amd64"
#endif

[Setup]
AppId={{1C8EFC63-CAFC-46EF-A5E3-D3D119B5BB3A}
AppName={#MyAppName}
AppVersion={#MyAppVersion}
AppVerName={#MyAppName} {#MyAppVersion}
VersionInfoVersion=1.4.6.1
AppPublisher={#MyAppPublisher}
AppPublisherURL=https://www.partyops.cn/
AppSupportURL=https://www.partyops.cn/guide
AppUpdatesURL=https://www.partyops.cn/
DefaultDirName={code:GetSuggestedProgramDir}
DefaultGroupName=党建智办
#ifdef PartyOpsArm64Win10QA
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
MinVersion=10.0.19045
#else
#ifdef PartyOpsArm64QA
ArchitecturesAllowed=arm64
ArchitecturesInstallIn64BitMode=arm64
MinVersion=10.0.22000
#else
#ifdef PartyOpsX86
ArchitecturesAllowed=x86compatible
#else
ArchitecturesAllowed=x64compatible
ArchitecturesInstallIn64BitMode=x64compatible
#endif
#ifdef PartyOpsLegacy
MinVersion=6.1sp1
#else
MinVersion=10.0
#endif
#endif
#endif
PrivilegesRequired=admin
OutputDir={#OutputRoot}
OutputBaseFilename={#PartyOpsOutputBase}
; QA performance candidate: lower LZMA2 dictionary to reduce decompression memory/work on ARM64.
; Candidate uses exact retained runtime inputs from the last successful package run; see CI provenance receipt.
; Re-run after retained-input source-diff gate now fetches full git history.
; Include the separate interactive wizard QA helper in the source-provenance allowlist.
; Keep solid compression unchanged for this isolated A/B trial.
#ifdef PartyOpsArm64Win10QA
; Lower dictionary only for the Win10 ARM64 QA package in this A/B performance trial.
Compression=lzma2/normal
#else
; Preserve the existing compression profile for every other Windows package.
Compression=lzma2/ultra64
#endif
SolidCompression=yes
WizardStyle=modern dynamic hidebevels
WizardBackColor=#fff8ee
WizardBackColorDynamicDark=#211816
DisableWelcomePage=no
DisableProgramGroupPage=yes
UsePreviousAppDir=no
RestartApplications=no
ShowLanguageDialog=no
SetupLogging=yes
; 安装器自身与卸载项使用 PartyOps 品牌图标（来自打包目录 partyops.ico）
SetupIconFile={#BuildRoot}\partyops.ico
UninstallDisplayIcon={app}\partyops.ico
WizardSmallImageFile={#BuildRoot}\partyops-1024.png

[Languages]
; 安装器固定使用简体中文，避免新手在主流程中看到英文 Inno Setup 文案。
Name: "chinesesimp"; MessagesFile: "{#SourcePath}\languages\ChineseSimplified.isl"

[Messages]
BeveledLabel=PartyOps 1.4.6-rc.1 · 未签名候选版
#ifdef PartyOpsLegacy
WinVersionTooLowError=此 Windows 7 专用安装包要求 Windows 7 SP1 或更高版本。请先安装 SP1 后重试。
#else
WinVersionTooLowError=此安装包仅支持 Windows 10/11。Windows 7 SP1 请返回官网下载文件名包含 windows7_amd64 或 windows7_x86 的专用安装包。
#endif
WelcomeLabel1=欢迎使用党建智办 PartyOps 安装向导
WelcomeLabel2=本向导将安装 [name/ver]。%n%n程序安装目录和业务数据目录可以分别选择；升级时会保留原有选择。安装前会自动安全停止旧服务。
SelectDirDesc=选择 PartyOps 程序安装目录
SelectDirLabel3=PartyOps 程序文件将安装到下面的文件夹。此目录可以自由选择，不会锁定在 C 盘。
SelectDirBrowseLabel=单击“下一步”继续；如需更换目录，请单击“浏览”。
ReadyLabel1=PartyOps 已准备好安装。
ReadyLabel2a=单击“安装”开始；如需修改程序或数据目录，请单击“上一步”。
InstallingLabel=正在安装 PartyOps，并配置本机服务，请稍候。
FinishedHeadingLabel=PartyOps 安装完成
FinishedLabel=程序文件和服务已安装。接下来将在配置向导中选择主机或协同机角色。
ErrorCloseApplications=无法自动关闭正在使用 PartyOps 文件的程序。请关闭 PartyOps 后重试。
ErrorReplacingExistingFile=无法更新正在使用的旧文件：
StatusClosingApplications=正在关闭旧版 PartyOps…
StatusExtractFiles=正在校验并释放 PartyOps 文件…
StatusCreateIcons=正在创建 PartyOps 快捷方式…
StatusRunProgram=正在完成服务配置…

[Dirs]
; 主机数据库、备份、证书与信任公钥只能由服务账户和管理员修改。
; 协同机的 LocalAppData 由以原用户身份运行的向导按需创建，避免管理员安装
; 错把目录建进管理员账户，也避免 Inno Setup 的跨用户目录告警。
Name: "{commonappdata}\PartyOps"; Permissions: admins-full system-full
Name: "{commonappdata}\PartyOps-System"; Permissions: admins-full system-full

[Files]
; Temporary preflight inputs must precede bulk payload in solid archives.
; Separate streams avoid decompressing hundreds of MB on random access.
Source: "{#SourcePath}\validate-install-path.ps1"; Flags: dontcopy solidbreak
#ifdef PartyOpsArm64Win10QA
; Offline Microsoft ARM64 VC runtime prerequisite; extracted to temporary storage, never installed as app payload.
Source: "{#PrerequisiteRoot}\vc_redist.arm64.exe"; Flags: dontcopy solidbreak
#endif
#ifndef PartyOpsArm64QA
#ifndef PartyOpsArm64Win10QA
Source: "{#BuildRoot}\prerequisites\ndp48-x86-x64-allos-enu.exe"; Flags: dontcopy solidbreak
#endif
#endif
Source: "{#BuildRoot}\*"; Excludes: "PartyOpsUpdater.exe,PartyOpsUpdaterService.exe,prerequisites\*"; DestDir: "{app}"; Flags: recursesubdirs createallsubdirs ignoreversion solidbreak
; 主机应用内升级期间这两个进程仍承载事务。Windows 不能覆盖正在运行的
; EXE，因此仅它们使用系统重启替换；主程序、前端和其余组件立即生效。
Source: "{#BuildRoot}\PartyOpsUpdater.exe"; DestDir: "{app}"; Flags: ignoreversion restartreplace
Source: "{#BuildRoot}\PartyOpsUpdaterService.exe"; DestDir: "{app}"; Flags: ignoreversion restartreplace

[Icons]
Name: "{group}\党建智办"; Filename: "{app}\PartyOpsLauncher.exe"; IconFilename: "{app}\partyops.ico"
Name: "{group}\重新配置运行模式"; Filename: "{app}\PartyOpsWizard.exe"; Parameters: "--reconfigure"; IconFilename: "{app}\partyops.ico"
Name: "{group}\管理本机共享文件夹"; Filename: "{app}\PartyOpsWizard.exe"; Parameters: "--manage-shared-roots"; IconFilename: "{app}\partyops.ico"
Name: "{group}\找回账号和密码"; Filename: "{app}\PartyOpsWizard.exe"; Parameters: "--recover-account"; IconFilename: "{app}\partyops.ico"
Name: "{commondesktop}\党建智办"; Filename: "{app}\PartyOpsLauncher.exe"; IconFilename: "{app}\partyops.ico"

[Run]
Filename: "{app}\PartyOpsLauncher.exe"; Description: "启动党建智办配置向导"; Flags: nowait postinstall skipifsilent runasoriginaluser; Check: CanLaunchAfterInstall
Filename: "{app}\PartyOpsLauncher.exe"; Parameters: "--background"; Flags: nowait runasoriginaluser; Check: WizardSilentAndCanLaunch

[UninstallRun]
Filename: "{app}\PartyOpsService.exe"; Parameters: "--wait=30 stop"; Flags: runhidden waituntilterminated skipifdoesntexist; RunOnceId: "StopHostService"
Filename: "{app}\PartyOpsService.exe"; Parameters: "remove"; Flags: runhidden waituntilterminated skipifdoesntexist; RunOnceId: "RemoveHostService"
Filename: "{app}\PartyOpsUpdaterService.exe"; Parameters: "--wait=30 stop"; Flags: runhidden waituntilterminated skipifdoesntexist; RunOnceId: "StopUpdateService"
Filename: "{app}\PartyOpsUpdaterService.exe"; Parameters: "remove"; Flags: runhidden waituntilterminated skipifdoesntexist; RunOnceId: "RemoveUpdateService"
Filename: "netsh.exe"; Parameters: "advfirewall firewall delete rule name=""党建智办主机"""; Flags: runhidden waituntilterminated; RunOnceId: "RemoveFirewallRule"

[UninstallDelete]
; 程序目录由安装前安全检查主动创建，Inno 不会把它登记为自己创建的目录。
; 仅在全部程序文件已经删除且目录确实为空时移除根目录；任何未知文件都会
; 阻止该动作，绝不递归删除用户内容。
Type: dirifempty; Name: "{app}"

[Code]
type
  TRegistryValueBackup = record
    RootKey: Integer;
    Subkey: String;
    ValueName: String;
    Existed: Boolean;
    ValueData: String;
  end;
  TRegistryKeyBackup = record
    RootKey: Integer;
    Subkey: String;
    Existed: Boolean;
    ExportPath: String;
  end;

var
  ServiceSetupFailed: Boolean;
  InAppServiceUpdate: Boolean;
  DataDirPage: TInputDirWizardPage;
  RegistryBackups: array[0..19] of TRegistryValueBackup;
  RegistryBackupCount: Integer;
  RegistryKeyBackups: array[0..3] of TRegistryKeyBackup;
  RegistryKeyBackupCount: Integer;
  ProtocolRegistryWritten: Boolean;
  HostServiceExistedBeforeInstall: Boolean;
  UpdateServiceExistedBeforeInstall: Boolean;
  HostServiceRunningBeforeInstall: Boolean;
  UpdateServiceRunningBeforeInstall: Boolean;
  HostServiceStartTypeBeforeInstall: Cardinal;
  UpdateServiceStartTypeBeforeInstall: Cardinal;
  HostServiceDelayedBeforeInstall: Cardinal;
  UpdateServiceDelayedBeforeInstall: Cardinal;
  ConfiguredHostModeBeforeInstall: Boolean;
  ConfiguredPersonalModeBeforeInstall: Boolean;
  RestartPreviousServicesOnExit: Boolean;
  InstallCompletedSuccessfully: Boolean;
  InstallerCachePath: String;
  InstallerCachePreviousPath: String;
  InstallerCacheIncomingPath: String;
  InstallerCacheHashPath: String;
  InstallerCacheHashPreviousPath: String;
  InstallerCacheHashIncomingPath: String;
  InstallerCacheHadPrevious: Boolean;
  InstallerCacheHashHadPrevious: Boolean;
  InstallerCacheTransactionActive: Boolean;
  DataMarkerPath: String;
  DataMarkerPreviousPath: String;
  DataMarkerHadPrevious: Boolean;
  DataMarkerTransactionActive: Boolean;
  DeleteAllDataOnUninstall: Boolean;
  DotNet48RestartRequired: Boolean;
  PreviousAppInstallDir: String;
  PreviousAppInstallDirConflict: Boolean;
  PreviousBusinessDataDir: String;
  PreviousUnavailableAppInstallDir: String;
  PreviousUnavailableBusinessDataDir: String;
  UnavailableDataAcknowledged: Boolean;
  ProgramDirectorySecuredBeforeExtraction: Boolean;

const
  PartyOpsAppId = '{1C8EFC63-CAFC-46EF-A5E3-D3D119B5BB3A}';
  ClassesPrefix = 'Software\Classes\';
#ifdef PartyOpsArm64Win10QA
  DotNet48ReleaseMinimum = 528372;
#else
#ifdef PartyOpsArm64QA
  DotNet48ReleaseMinimum = 533320;
#else
  DotNet48ReleaseMinimum = 528040;
#endif
#endif
  DotNet48InstallerName = 'ndp48-x86-x64-allos-enu.exe';
  DotNet48InstallerSha256 = '0A3A390C47E639D0F7FC65B21195FEE6B7F65B066F80F70C60FAB191D14B7E40';

function HasDotNet48: Boolean;
var
  ReleaseValue: Cardinal;
begin
  Result :=
    RegQueryDWordValue(
#ifdef PartyOpsArm64QA
      HKLM64,
#else
      HKLM32,
#endif
      'SOFTWARE\Microsoft\NET Framework Setup\NDP\v4\Full',
      'Release',
      ReleaseValue
    ) and
    (ReleaseValue >= DotNet48ReleaseMinimum);
end;

function EnsureDotNet48(var NeedsRestart: Boolean): String;
var
  InstallerPath, InstallerHash, ExtractError: String;
  ResultCode: Integer;
begin
  Result := '';
  if HasDotNet48 then
    exit;
#ifdef PartyOpsArm64Win10QA
  Result := '[DOTNET48_X86_ARM64_REQUIRED] 此 Windows ARM64 兼容包需要 x86 .NET Framework 4.8 运行时。Windows 10 ARM64 使用系统自带的 x86 仿真和 .NET Framework 4.8；请先修复 Windows 组件后重试。';
  exit;
#else
#ifdef PartyOpsArm64QA
  Result := '[DOTNET481_ARM64_REQUIRED] 此 Windows 11 ARM64 测试包需要原生 .NET Framework 4.8.1。请先通过 Windows 更新安装并重启。';
  exit;
#else
  WizardForm.StatusLabel.Caption := '正在安装公文排版所需的微软 .NET Framework 4.8…';
  try
    ExtractTemporaryFile(DotNet48InstallerName);
  except
    { 保留底层错误，区分远程 Shell 配额、磁盘/文件异常；不把所有失败都归因权限。 }
    ExtractError := GetExceptionMessage;
    Log('[DOTNET48_EXTRACT_FAILED] ' + ExtractError);
    Result := '[DOTNET48_EXTRACT_FAILED] 无法释放随包携带的 .NET Framework 4.8 离线运行时。请查看安装日志中的详细原因。';
    exit;
  end;
  InstallerPath := ExpandConstant('{tmp}\') + DotNet48InstallerName;
  InstallerHash := GetSHA256OfFile(InstallerPath);
  if (InstallerHash = '') or
     (CompareText(InstallerHash, DotNet48InstallerSha256) <> 0) then
  begin
    Result := '[DOTNET48_HASH_MISMATCH] .NET Framework 4.8 离线运行时校验失败，安装已停止。';
    exit;
  end;
  ResultCode := -1;
  if not Exec(
    InstallerPath,
    '/q /norestart',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ResultCode
  ) then
  begin
    Result := '[DOTNET48_INSTALL_LAUNCH_FAILED] 无法启动 .NET Framework 4.8 安装程序。';
    exit;
  end;
  if (ResultCode <> 0) and (ResultCode <> 1641) and (ResultCode <> 3010) then
  begin
    Result := '[DOTNET48_INSTALL_FAILED] .NET Framework 4.8 安装失败，退出码：' +
      IntToStr(ResultCode) + '。PartyOps 尚未开始安装。';
    exit;
  end;
  if not HasDotNet48 then
  begin
    Result := '[DOTNET48_VERIFY_FAILED] .NET Framework 4.8 安装后回读失败，PartyOps 尚未开始安装。';
    exit;
  end;
  if (ResultCode = 1641) or (ResultCode = 3010) then
  begin
    NeedsRestart := True;
    DotNet48RestartRequired := True;
  end;
#endif
#endif
end;

function CanLaunchAfterInstall: Boolean;
begin
  Result := not DotNet48RestartRequired;
end;

function WizardSilentAndCanLaunch: Boolean;
begin
  Result := WizardSilent and CanLaunchAfterInstall;
end;

#ifdef PartyOpsLegacy
function GetModuleHandle(ModuleName: String): THandle;
  external 'GetModuleHandleW@kernel32.dll stdcall';
function GetProcAddress(Module: THandle; ProcName: AnsiString): LongWord;
  external 'GetProcAddress@kernel32.dll stdcall';

function HasWindows7LoaderUpdate: Boolean;
var
  Kernel32: THandle;
begin
  { KB2533623 已被后续月度汇总更新取代时，CBS 中未必再保留精确 KB 名称。
    微软要求通过 GetProcAddress 判断 Loader API 是否可用；按真实能力放行，
    既避免误拦截已完整更新的 Win7，也不会在缺少安全加载能力时继续安装。 }
  Kernel32 := GetModuleHandle('kernel32.dll');
  Result :=
    (Kernel32 <> 0) and
    (GetProcAddress(Kernel32, 'AddDllDirectory') <> 0) and
    (GetProcAddress(Kernel32, 'SetDefaultDllDirectories') <> 0);
end;

function ValidateWindows7Prerequisites(var ErrorMessage: String): Boolean;
var
  Version: TWindowsVersion;
  HasLoaderUpdate: Boolean;
begin
  Result := False;
  GetWindowsVersionEx(Version);
  { Legacy 安装器可在更高版本 Windows 上运行；只有 Windows 7 需要旧系统前置项。 }
  if (Version.Major = 6) and (Version.Minor = 1) then
  begin
    if Version.ServicePackMajor < 1 then
    begin
      ErrorMessage := '[WIN7_SP1_REQUIRED] 当前系统不是 Windows 7 SP1。请先安装 SP1 后重新运行 PartyOps 安装器。';
      exit;
    end;
    HasLoaderUpdate := HasWindows7LoaderUpdate;
    if not HasLoaderUpdate then
    begin
      ErrorMessage := '[WIN7_LOADER_API_REQUIRED] 当前 Windows 7 缺少安全 DLL 加载能力。请先完成系统重要更新（至少包含 KB2533623 或其后续汇总更新）并重启，再运行 PartyOps。';
      exit;
    end;
    if not FileExists(ExpandConstant('{sys}\ucrtbase.dll')) then
    begin
      ErrorMessage := '[WIN7_UCRT_REQUIRED] 未检测到 Universal CRT。请安装微软 Universal C Runtime 更新并重启，再运行 PartyOps。';
      exit;
    end;
  end;
  Result := True;
end;
#endif

#ifdef PartyOpsArm64Win10QA
function ValidateWindows10Arm64Prerequisites(var ErrorMessage: String): Boolean;
var
  Version: TWindowsVersion;
begin
  Result := False;
  GetWindowsVersionEx(Version);
  if (Version.Major <> 10) or (Version.Minor <> 0) or (Version.Build < 19045) then
  begin
    ErrorMessage := '[WINDOWS_ARM64_BUILD_19045_REQUIRED] 此安装包要求 Windows 10 22H2 ARM64（内部版本 19045）或更新版本。';
    exit;
  end;
  Result := True;
end;
#endif

#ifdef PartyOpsArm64Win10QA
function EnsureWindowsArm64VCRuntime(var NeedsRestart: Boolean; var ErrorMessage: String): Boolean;
var
  ResultCode: Integer;
  Installed: Cardinal;
  RuntimeVersion: String;
begin
  Result := False;
  ExtractTemporaryFile('vc_redist.arm64.exe');
  if not Exec(
    ExpandConstant('{tmp}\vc_redist.arm64.exe'),
    '/install /quiet /norestart',
    '',
    SW_HIDE,
    ewWaitUntilTerminated,
    ResultCode
  ) then
  begin
    ErrorMessage := '[ARM64_VC_REDIST_START_FAILED] 无法启动微软 ARM64 Visual C++ 运行库安装程序。';
    exit;
  end;
  if ResultCode = 3010 then
    NeedsRestart := True
  else if (ResultCode <> 0) and (ResultCode <> 1638) then
  begin
    ErrorMessage := '[ARM64_VC_REDIST_INSTALL_FAILED] 微软 ARM64 Visual C++ 运行库安装失败，退出码：' + IntToStr(ResultCode);
    exit;
  end;
  if not RegQueryDWordValue(
    HKLM64,
    'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\arm64',
    'Installed',
    Installed
  ) or (Installed <> 1) then
  begin
    ErrorMessage := '[ARM64_VC_REDIST_NOT_REGISTERED] 微软 ARM64 Visual C++ 运行库安装后未能通过系统注册表核验。';
    exit;
  end;
  if not RegQueryStringValue(
    HKLM64,
    'SOFTWARE\Microsoft\VisualStudio\14.0\VC\Runtimes\arm64',
    'Version',
    RuntimeVersion
  ) or (RuntimeVersion = '') then
  begin
    ErrorMessage := '[ARM64_VC_REDIST_VERSION_UNPROVEN] 无法确认微软 ARM64 Visual C++ 运行库版本。';
    exit;
  end;
  if not FileExists(ExpandConstant('{sys}\msvcp140_2.dll')) then
  begin
    ErrorMessage := '[ARM64_VC_REDIST_MSVCP140_2_MISSING] 系统未提供 LibreOffice ARM64 文档转换所需的 msvcp140_2.dll。';
    exit;
  end;
  Log('[ARM64_VC_REDIST_READY] ' + RuntimeVersion + ' exit=' + IntToStr(ResultCode));
  Result := True;
end;
#endif

function RegistryRootName(RootKey: Integer): String;
begin
  if RootKey = HKA then
    Result := 'HKA'
  else if RootKey = HKLM then
    Result := 'HKLM'
  else
    Result := 'HKCU';
end;

function IsPartyOpsProtocol(RootKey: Integer; ProtocolName: String): Boolean;
var
  BaseKey, CommandValue, AppIdValue, ExpectedCommand: String;
begin
  BaseKey := ClassesPrefix + ProtocolName;
  if not RegKeyExists(RootKey, BaseKey) then
  begin
    Result := True;
    exit;
  end;
  CommandValue := '';
  AppIdValue := '';
  RegQueryStringValue(RootKey, BaseKey + '\shell\open\command', '', CommandValue);
  RegQueryStringValue(RootKey, BaseKey, 'PartyOps.AppId', AppIdValue);
  if ProtocolName = 'partyops-file' then
    ExpectedCommand := '"' + ExpandConstant('{app}\PartyOpsFileOpen.exe') + '" "%1"'
  else
    ExpectedCommand := '"' + ExpandConstant('{app}\PartyOpsWizard.exe') +
      '" --manage-shared-roots --action-uri "%1"';
  Result :=
    (CompareText(AppIdValue, PartyOpsAppId) = 0) or
    (CompareText(CommandValue, ExpectedCommand) = 0);
end;

function ValidateProtocolOwnership(var ErrorMessage: String): Boolean;
var
  ProtocolName: String;
  RootIndex, ProtocolIndex, RootKey: Integer;
begin
  Result := False;
  for RootIndex := 0 to 1 do
  begin
    if RootIndex = 0 then RootKey := HKLM else RootKey := HKCU;
    for ProtocolIndex := 0 to 1 do
    begin
      if ProtocolIndex = 0 then ProtocolName := 'partyops-file'
      else ProtocolName := 'partyops-client';
      if not IsPartyOpsProtocol(RootKey, ProtocolName) then
      begin
        ErrorMessage := '[PROTOCOL_REGISTRY_CONFLICT] 检测到外部程序占用了 ' +
          RegistryRootName(RootKey) + '\' + ClassesPrefix + ProtocolName +
          '。安装器没有覆盖该协议，请联系管理员确认归属。';
        exit;
      end;
    end;
  end;
  Result := True;
end;

function ProbeRegistryRoot(RootKey: Integer; var ErrorMessage: String): Boolean;
var
  ProbeKey, ProbeValue: String;
begin
  Result := False;
  ProbeKey := ClassesPrefix + 'PartyOps.RegistryProbe.' + PartyOpsAppId;
  RegDeleteKeyIncludingSubkeys(RootKey, ProbeKey);
  if not RegWriteStringValue(RootKey, ProbeKey, '', 'PartyOps registry preflight') then
  begin
    ErrorMessage := '[PROTOCOL_REGISTRY_DENIED] 无法写入 ' + RegistryRootName(RootKey) +
      '\' + ClassesPrefix + '。请确认安装器已获管理员权限，且安全软件未阻止注册协议。';
    exit;
  end;
  if (not RegQueryStringValue(RootKey, ProbeKey, '', ProbeValue)) or
     (ProbeValue <> 'PartyOps registry preflight') then
  begin
    RegDeleteKeyIncludingSubkeys(RootKey, ProbeKey);
    ErrorMessage := '[PROTOCOL_REGISTRY_VERIFY_FAILED] 注册表写入后回读不一致，安装已安全停止。';
    exit;
  end;
  if not RegDeleteKeyIncludingSubkeys(RootKey, ProbeKey) then
  begin
    ErrorMessage := '[PROTOCOL_REGISTRY_VERIFY_FAILED] 注册表可写性探测项无法清理，安装已安全停止。';
    exit;
  end;
  Result := True;
end;

function PreflightProtocolRegistry(var ErrorMessage: String): Boolean;
begin
  Result := ValidateProtocolOwnership(ErrorMessage);
  if not Result then exit;
  Result := ProbeRegistryRoot(HKA, ErrorMessage);
  if not Result then exit;
  { 只有当前用户已有历史覆盖键时才修复 HKCU；主注册始终写入管理员 HKA
    对应的 HKLM\Software\Classes，不再使用不推荐的 HKCR。 }
  if RegKeyExists(HKCU, ClassesPrefix + 'partyops-file') or
     RegKeyExists(HKCU, ClassesPrefix + 'partyops-client') then
    Result := ProbeRegistryRoot(HKCU, ErrorMessage);
end;

procedure BackupRegistryKey(RootKey: Integer; Subkey: String);
var
  FullKey, ExportPath: String;
  ResultCode: Integer;
begin
  RegistryKeyBackups[RegistryKeyBackupCount].RootKey := RootKey;
  RegistryKeyBackups[RegistryKeyBackupCount].Subkey := Subkey;
  RegistryKeyBackups[RegistryKeyBackupCount].Existed := RegKeyExists(RootKey, Subkey);
  ExportPath := ExpandConstant('{tmp}\partyops-protocol-backup-') +
    IntToStr(RegistryKeyBackupCount) + '.reg';
  DeleteFile(ExportPath);
  RegistryKeyBackups[RegistryKeyBackupCount].ExportPath := ExportPath;
  if RegistryKeyBackups[RegistryKeyBackupCount].Existed then
  begin
    if (RootKey = HKA) or (RootKey = HKLM) then
      FullKey := 'HKEY_LOCAL_MACHINE\' + Subkey
    else
      FullKey := 'HKEY_CURRENT_USER\' + Subkey;
    ResultCode := -1;
    if (not Exec(
      ExpandConstant('{sys}\reg.exe'),
      'export "' + FullKey + '" "' + ExportPath + '" /y',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode
    )) or (ResultCode <> 0) or (not FileExists(ExportPath)) then
      RaiseException(
        '[PROTOCOL_REGISTRY_BACKUP_FAILED] 无法完整备份 ' + FullKey +
        '，安装在写入前已停止。'
      );
  end;
  RegistryKeyBackupCount := RegistryKeyBackupCount + 1;
end;

procedure BackupRegistryValue(RootKey: Integer; Subkey, ValueName: String);
var
  ValueData: String;
begin
  RegistryBackups[RegistryBackupCount].RootKey := RootKey;
  RegistryBackups[RegistryBackupCount].Subkey := Subkey;
  RegistryBackups[RegistryBackupCount].ValueName := ValueName;
  RegistryBackups[RegistryBackupCount].Existed :=
    RegQueryStringValue(RootKey, Subkey, ValueName, ValueData);
  RegistryBackups[RegistryBackupCount].ValueData := ValueData;
  RegistryBackupCount := RegistryBackupCount + 1;
end;

procedure RollbackProtocolRegistry;
var
  I, ResultCode: Integer;
  FullKey, VerifyPath, BackupHash, VerifyHash, FailureDetail: String;
begin
  FailureDetail := '';
  for I := RegistryKeyBackupCount - 1 downto 0 do
  begin
    if RegKeyExists(RegistryKeyBackups[I].RootKey, RegistryKeyBackups[I].Subkey) and
       (not RegDeleteKeyIncludingSubkeys(
        RegistryKeyBackups[I].RootKey,
        RegistryKeyBackups[I].Subkey
      )) then
    begin
      FailureDetail := FailureDetail + '无法删除半写入键 ' +
        RegistryKeyBackups[I].Subkey + '；';
      continue;
    end;
    if RegistryKeyBackups[I].Existed then
    begin
      ResultCode := -1;
      if (not Exec(
        ExpandConstant('{sys}\reg.exe'),
        'import "' + RegistryKeyBackups[I].ExportPath + '"',
        '', SW_HIDE, ewWaitUntilTerminated, ResultCode
      )) or (ResultCode <> 0) then
      begin
        FailureDetail := FailureDetail + '无法导入原键 ' +
          RegistryKeyBackups[I].Subkey + '；';
        continue;
      end;
      if (RegistryKeyBackups[I].RootKey = HKA) or
         (RegistryKeyBackups[I].RootKey = HKLM) then
        FullKey := 'HKEY_LOCAL_MACHINE\' + RegistryKeyBackups[I].Subkey
      else
        FullKey := 'HKEY_CURRENT_USER\' + RegistryKeyBackups[I].Subkey;
      VerifyPath := RegistryKeyBackups[I].ExportPath + '.verify';
      DeleteFile(VerifyPath);
      ResultCode := -1;
      if (not Exec(
        ExpandConstant('{sys}\reg.exe'),
        'export "' + FullKey + '" "' + VerifyPath + '" /y',
        '', SW_HIDE, ewWaitUntilTerminated, ResultCode
      )) or (ResultCode <> 0) or (not FileExists(VerifyPath)) then
      begin
        FailureDetail := FailureDetail + '无法回读恢复键 ' +
          RegistryKeyBackups[I].Subkey + '；';
        continue;
      end;
      BackupHash := GetSHA256OfFile(RegistryKeyBackups[I].ExportPath);
      VerifyHash := GetSHA256OfFile(VerifyPath);
      if (BackupHash = '') or (CompareText(BackupHash, VerifyHash) <> 0) then
        FailureDetail := FailureDetail + '恢复键回读不一致 ' +
          RegistryKeyBackups[I].Subkey + '；';
      DeleteFile(VerifyPath);
    end
    else if RegKeyExists(
      RegistryKeyBackups[I].RootKey, RegistryKeyBackups[I].Subkey
    ) then
      FailureDetail := FailureDetail + '新增键仍有残留 ' +
        RegistryKeyBackups[I].Subkey + '；';
  end;
  if FailureDetail <> '' then
    RaiseException(
      '[PROTOCOL_REGISTRY_ROLLBACK_FAILED] 协议注册未能完整恢复：' + FailureDetail +
      '备份保留在安装器临时目录，可供诊断。'
    );
  for I := 0 to RegistryKeyBackupCount - 1 do
    DeleteFile(RegistryKeyBackups[I].ExportPath);
  RegistryBackupCount := 0;
  RegistryKeyBackupCount := 0;
  ProtocolRegistryWritten := False;
end;

procedure WriteProtocolValue(RootKey: Integer; Subkey, ValueName, ValueData: String);
begin
  if not RegWriteStringValue(RootKey, Subkey, ValueName, ValueData) then
  begin
    RollbackProtocolRegistry;
    RaiseException('[PROTOCOL_REGISTRY_DENIED] 无法写入 ' + RegistryRootName(RootKey) +
      '\' + Subkey + '。安装已回滚，没有保留半安装协议。');
  end;
end;

procedure RegisterProtocolAtRoot(
  RootKey: Integer; ProtocolName, DisplayName, CommandValue: String
);
var
  BaseKey, CommandKey, Verified: String;
begin
  BaseKey := ClassesPrefix + ProtocolName;
  CommandKey := BaseKey + '\shell\open\command';
  BackupRegistryKey(RootKey, BaseKey);
  WriteProtocolValue(RootKey, BaseKey, '', DisplayName);
  WriteProtocolValue(RootKey, BaseKey, 'URL Protocol', '');
  WriteProtocolValue(RootKey, BaseKey, 'PartyOps.AppId', PartyOpsAppId);
  WriteProtocolValue(RootKey, BaseKey, 'PartyOps.InstallPath', ExpandConstant('{app}'));
  WriteProtocolValue(RootKey, CommandKey, '', CommandValue);
  if (not RegQueryStringValue(RootKey, CommandKey, '', Verified)) or
     (CompareText(Verified, CommandValue) <> 0) then
  begin
    RollbackProtocolRegistry;
    RaiseException('[PROTOCOL_REGISTRY_VERIFY_FAILED] ' + ProtocolName +
      ' 写入后回读不一致。安装已回滚。');
  end;
end;

procedure RegisterPartyOpsProtocols;
var
  FileCommand, ClientCommand: String;
begin
  RegistryBackupCount := 0;
  RegistryKeyBackupCount := 0;
  FileCommand := '"' + ExpandConstant('{app}\PartyOpsFileOpen.exe') + '" "%1"';
  ClientCommand := '"' + ExpandConstant('{app}\PartyOpsWizard.exe') +
    '" --manage-shared-roots --action-uri "%1"';
  RegisterProtocolAtRoot(HKA, 'partyops-file', 'URL:PartyOps File Protocol', FileCommand);
  RegisterProtocolAtRoot(HKA, 'partyops-client', 'URL:PartyOps Client Protocol', ClientCommand);
  if RegKeyExists(HKCU, ClassesPrefix + 'partyops-file') then
    RegisterProtocolAtRoot(HKCU, 'partyops-file', 'URL:PartyOps File Protocol', FileCommand);
  if RegKeyExists(HKCU, ClassesPrefix + 'partyops-client') then
    RegisterProtocolAtRoot(HKCU, 'partyops-client', 'URL:PartyOps Client Protocol', ClientCommand);
  ProtocolRegistryWritten := True;
end;

function UnquoteEnvironmentValue(Value: String): String;
var
  FirstCode, LastCode: Integer;
begin
  Result := Trim(Value);
  if Length(Result) < 2 then
    exit;
  FirstCode := Ord(Result[1]);
  LastCode := Ord(Result[Length(Result)]);
  if ((FirstCode = 39) and (LastCode = 39)) or
     ((FirstCode = 34) and (LastCode = 34)) then
  begin
    Delete(Result, Length(Result), 1);
    Delete(Result, 1, 1);
    Result := Trim(Result);
  end;
end;

function LoadConfiguredDataDir(var ConfiguredDataDir: String): Boolean;
var
  EnvironmentLines: TArrayOfString;
  I: Integer;
  Line, Prefix: String;
begin
  Result := False;
  Prefix := 'PARTYOPS_DATA_DIR=';
  if not LoadStringsFromFile(
    ExpandConstant('{commonappdata}\PartyOps\partyops.env'),
    EnvironmentLines
  ) then
    exit;
  for I := 0 to GetArrayLength(EnvironmentLines) - 1 do
  begin
    Line := Trim(EnvironmentLines[I]);
    if CompareText(Copy(Line, 1, Length(Prefix)), Prefix) = 0 then
    begin
      ConfiguredDataDir := UnquoteEnvironmentValue(
        Copy(Line, Length(Prefix) + 1, Length(Line))
      );
      Result := ConfiguredDataDir <> '';
      exit;
    end;
  end;
end;

function LoadConfiguredMode(var ModeValue: String): Boolean;
var
  ModeLines: TArrayOfString;
  I: Integer;
  Payload: String;
begin
  Result := False;
  ModeValue := '';
  if not LoadStringsFromFile(
    ExpandConstant('{commonappdata}\PartyOps\mode.json'), ModeLines
  ) then
    exit;
  Payload := '';
  for I := 0 to GetArrayLength(ModeLines) - 1 do
    Payload := Payload + ModeLines[I];
  Payload := Lowercase(Payload);
  StringChangeEx(Payload, ' ', '', True);
  StringChangeEx(Payload, #9, '', True);
  StringChangeEx(Payload, #13, '', True);
  StringChangeEx(Payload, #10, '', True);
  if Pos('"mode":"personal"', Payload) > 0 then
    ModeValue := 'personal'
  else if Pos('"mode":"host"', Payload) > 0 then
    ModeValue := 'host'
  else if Pos('"mode":"client"', Payload) > 0 then
    ModeValue := 'client';
  Result := ModeValue <> '';
end;

function IsConfiguredPersonalMode: Boolean;
var
  ModeValue: String;
begin
  Result := LoadConfiguredMode(ModeValue) and
    (CompareText(ModeValue, 'personal') = 0);
end;

function IsConfiguredHostMode: Boolean;
var
  EnvironmentLines: TArrayOfString;
  I: Integer;
  Line, Prefix, ModeValue: String;
begin
  Result := False;
  if LoadConfiguredMode(ModeValue) then
  begin
    Result := CompareText(ModeValue, 'host') = 0;
    exit;
  end;
  Prefix := 'PARTYOPS_MODE=';
  if not LoadStringsFromFile(
    ExpandConstant('{commonappdata}\PartyOps\partyops.env'),
    EnvironmentLines
  ) then
    exit;
  for I := 0 to GetArrayLength(EnvironmentLines) - 1 do
  begin
    Line := Trim(EnvironmentLines[I]);
    if CompareText(Copy(Line, 1, Length(Prefix)), Prefix) = 0 then
    begin
      ModeValue := UnquoteEnvironmentValue(
        Copy(Line, Length(Prefix) + 1, Length(Line))
      );
      Result := CompareText(ModeValue, 'host') = 0;
      exit;
    end;
  end;
end;

function GetWindowsDriveType(RootPath: String): Integer;
  external 'GetDriveTypeW@kernel32.dll stdcall';

function IsAvailableFixedDiskPath(ChosenPath: String): Boolean;
var
  RootPath: String;
begin
  Result := False;
  if Length(ChosenPath) < 4 then
    exit;
  if (ChosenPath[2] <> ':') or (ChosenPath[3] <> '\') then
    exit;
  RootPath := Copy(ChosenPath, 1, 3);
  { DRIVE_FIXED = 3. A detached E: reports DRIVE_NO_ROOT_DIR = 1.
    Always query Windows rather than hardcode a letter or assume mounted
    media is internal. The directory itself need not yet exist for a new
    installation, only its actual fixed-volume root. }
  Result := DirExists(RootPath) and (GetWindowsDriveType(RootPath) = 3);
end;

function IsUsableExistingPartyOpsProgramDir(ChosenPath: String): Boolean;
begin
  Result := IsAvailableFixedDiskPath(ChosenPath) and
    FileExists(AddBackslash(ChosenPath) + 'PartyOps.exe');
end;

function FindExistingPartyOpsInstallDirectory(var InstalledDir: String;
  var Conflicting: Boolean; var UnavailableDir: String): Boolean;
var
  Key, Win64Dir, Win32Dir: String;
begin
  Result := False;
  InstalledDir := '';
  UnavailableDir := '';
  Conflicting := False;
  Key := 'Software\Microsoft\Windows\CurrentVersion\Uninstall\' +
    PartyOpsAppId + '_is1';
  Win64Dir := '';
  Win32Dir := '';
  { The prior native x64 and 32-bit installations may occupy distinct
    registry views. Stale uninstall records from removed fixed drives MUST
    NOT force the new install back to a non-existent root. }
  RegQueryStringValue(HKLM, Key, 'InstallLocation', Win64Dir);
  RegQueryStringValue(HKLM,
    'Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\' +
      PartyOpsAppId + '_is1', 'InstallLocation', Win32Dir);
  Win64Dir := Trim(Win64Dir);
  Win32Dir := Trim(Win32Dir);
  if (Win64Dir <> '') and
     not IsUsableExistingPartyOpsProgramDir(Win64Dir) then
  begin
    UnavailableDir := Win64Dir;
    Win64Dir := '';
  end;
  if (Win32Dir <> '') and
     not IsUsableExistingPartyOpsProgramDir(Win32Dir) then
  begin
    if UnavailableDir = '' then
      UnavailableDir := Win32Dir;
    Win32Dir := '';
  end;
  if (Win64Dir <> '') and (Win32Dir <> '') and
     (CompareText(ExpandFileName(Win64Dir),
       ExpandFileName(Win32Dir)) <> 0) then
  begin
    Conflicting := True;
    exit;
  end;
  if Win64Dir <> '' then
    InstalledDir := ExpandFileName(Win64Dir)
  else if Win32Dir <> '' then
    InstalledDir := ExpandFileName(Win32Dir);
  Result := InstalledDir <> '';
end;

function GetSuggestedProgramDir(Param: String): String;
var
  Existing, Unavailable: String;
  Conflicting: Boolean;
begin
  { Resolves both interactive and /VERYSILENT setups. Inno's native
    UsePreviousAppDir cache is disabled because it blindly selects a
    removed E: volume even after the app binary is no longer there. }
  Result := ExpandConstant('{autopf}\PartyOps');
  if FindExistingPartyOpsInstallDirectory(
    Existing, Conflicting, Unavailable
  ) and (not Conflicting) then
    Result := Existing;
end;

function ValidateUpgradeLocations: String;
begin
  Result := '';
  if PreviousAppInstallDirConflict then
  begin
    Result := '[PARTYOPS_UPGRADE_MULTIPLE_INSTALLATIONS] 检测到多个不同路径的旧版 ' +
      'PartyOps 安装记录。为避免覆盖错误版本或接管第三方服务，请保留原安装和数据，' +
      '将安装日志交给技术支持核对，不要先卸载旧版。';
    exit;
  end;
  if PreviousAppInstallDir = '' then
    exit;
  { Normalize legacy Inno's trailing separator before comparing a user-chosen
    directory with the HKLM InstallLocation; both forms name the SAME folder.
    An actual different /DIR remains rejected: never relocate a live service. }
  Log('[PARTYOPS_UPGRADE_PATH_CHECK] selected=' + WizardDirValue +
    '; registered=' + PreviousAppInstallDir);
  if CompareText(
      RemoveBackslashUnlessRoot(ExpandFileName(WizardDirValue)),
      RemoveBackslashUnlessRoot(ExpandFileName(PreviousAppInstallDir))
    ) <> 0 then
  begin
    Result := '[PARTYOPS_UPGRADE_USE_EXISTING_DIRECTORY] 检测到旧版 PartyOps ' +
      '安装在 ' + PreviousAppInstallDir + '。请保持此程序目录进行原位覆盖升级，' +
      '不需要先卸载旧版，且不会迁移或删除原数据。当前暂不支持安装到另一' +
      '个目录后自动搬迁旧版服务，请返回修改程序路径。';
    exit;
  end;
  if (PreviousBusinessDataDir <> '') and
     (CompareText(ExpandFileName(DataDirPage.Values[0]),
       ExpandFileName(PreviousBusinessDataDir)) <> 0) then
    Result := '[PARTYOPS_UPGRADE_PRESERVE_DATA_DIRECTORY] 现有 PartyOps ' +
      '业务数据目录为 ' + PreviousBusinessDataDir + '。覆盖升级必须保留' +
      '原有数据目录，切换数据盘需单独执行受控备份与迁移。请返回修改' +
      '业务数据目录，不必卸载或重置旧版账号和配置。';
end;

procedure InitializeWizard;
var
  PreviousDataDir: String;
  PreviousDataDirLines: TArrayOfString;
begin
  InAppServiceUpdate := CompareText(
    ExpandConstant('{param:INAPPUPDATE|0}'), '1'
  ) = 0;
  WizardForm.Caption := '党建智办 PartyOps 1.4.6-rc.1 安装向导';
  PreviousAppInstallDir := '';
  PreviousAppInstallDirConflict := False;
  PreviousBusinessDataDir := '';
  PreviousUnavailableAppInstallDir := '';
  PreviousUnavailableBusinessDataDir := '';
  UnavailableDataAcknowledged := False;
  if FindExistingPartyOpsInstallDirectory(
    PreviousAppInstallDir, PreviousAppInstallDirConflict,
    PreviousUnavailableAppInstallDir
  ) then
  begin
    { Keep original installation path even when old RC6 was in the 32-bit
      registry view. The user can retain all applications and data. }
    WizardForm.DirEdit.Text := PreviousAppInstallDir;
    WizardForm.WelcomeLabel2.Caption :=
      '已检测到已安装的 PartyOps，安装位置：' + PreviousAppInstallDir + #13#10 + #13#10 +
      '无需卸载旧版。本向导将原位覆盖程序并保留原来的账号、' +
      '数据库、附件、证书和配置。升级前请完成业务数据备份。';
  end
  else if PreviousUnavailableAppInstallDir <> '' then
  begin
    WizardForm.DirEdit.Text := ExpandConstant('{autopf}\PartyOps');
    WizardForm.WelcomeLabel2.Caption :=
      '检测到旧版安装位置已不可使用：' + PreviousUnavailableAppInstallDir + #13#10 +
      '该盘可能已拆除或不再是固定磁盘。安装程序已改选当前可用' +
      '系统固定磁盘，不必先卸载失效的旧程序。' + #13#10 +
      '旧盘内文件无法自动恢复；若业务数据仍在其他可用磁盘上，会继续沿用原数据路径。';
  end;
  DataDirPage := CreateInputDirPage(
    wpSelectDir,
    '选择 PartyOps 业务数据目录',
    '数据库、附件、备份、证书、模型、缓存和日志统一保存在这里',
    '程序目录与业务数据目录彼此独立。建议选择本机固定数据盘中的独立文件夹；' +
    '支持中文、空格和非 C 盘路径。升级安装会自动保留原目录。',
    False,
    ''
  );
  DataDirPage.Add('');
  PreviousDataDir := '';
  // 卸载重装或升级时，实际主机配置比安装阶段预选标记更可信。
  if not LoadConfiguredDataDir(PreviousDataDir) then
  begin
    if LoadStringsFromFile(
      ExpandConstant('{commonappdata}\PartyOps\install-data-dir.txt'),
      PreviousDataDirLines
    ) and (GetArrayLength(PreviousDataDirLines) > 0) then
      PreviousDataDir := Trim(PreviousDataDirLines[0]);
  end;
  { Do not keep a vanished E:\ data path just because partyops.env or the
    install-data-dir.txt pointer mentions it. Recover an accessible marker
    if it exists; otherwise propose a new *local* directory, but require a
    visible user acknowledgement that the detached disk's data is NOT
    present. Never silently claim to have restored lost data. }
  if (PreviousDataDir <> '') and
     (not IsAvailableFixedDiskPath(PreviousDataDir) or
      not DirExists(PreviousDataDir)) then
  begin
    PreviousUnavailableBusinessDataDir := PreviousDataDir;
    PreviousDataDir := '';
    if LoadStringsFromFile(
      ExpandConstant('{commonappdata}\PartyOps\install-data-dir.txt'),
      PreviousDataDirLines
    ) and (GetArrayLength(PreviousDataDirLines) > 0) then
    begin
      PreviousDataDir := Trim(PreviousDataDirLines[0]);
      if (not IsAvailableFixedDiskPath(PreviousDataDir)) or
         (not DirExists(PreviousDataDir)) then
        PreviousDataDir := ''
      else
        PreviousUnavailableBusinessDataDir := '';
    end;
  end;
  if PreviousDataDir = '' then
    PreviousDataDir := ExpandConstant('{commonappdata}\PartyOps-Data');
  DataDirPage.Values[0] := PreviousDataDir;
  if (PreviousAppInstallDir <> '') or
     (PreviousUnavailableAppInstallDir <> '') then
  begin
    if PreviousUnavailableBusinessDataDir = '' then
      PreviousBusinessDataDir := PreviousDataDir;
  end;
end;

function ServiceExists(ServiceName: String): Boolean;
var
  ResultCode: Integer;
begin
  Result := Exec(
    ExpandConstant('{sys}\sc.exe'),
    'query ' + ServiceName,
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  ) and (ResultCode = 0);
end;

function ServiceIsRunning(ServiceName: String): Boolean;
var
  PowerShell, Parameters: String;
  ResultCode: Integer;
begin
  PowerShell := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  Parameters := '-NoLogo -NoProfile -NonInteractive -Command ' +
    AddQuotes('$s=Get-Service -Name ' + AddQuotes(ServiceName) +
      ' -ErrorAction SilentlyContinue; if($s -and $s.Status -eq ''Running''){exit 0}else{exit 3}');
  Result := FileExists(PowerShell) and
    Exec(PowerShell, Parameters, '', SW_HIDE, ewWaitUntilTerminated, ResultCode) and
    (ResultCode = 0);
end;

function NormalizeOwnedExecutablePath(Value: String): String;
begin
  Result := Trim(Value);
  if Copy(Result, 1, 4) = '\\?\' then
    Delete(Result, 1, 4)
  else if Copy(Result, 1, 4) = '\??\' then
    Delete(Result, 1, 4);
  StringChangeEx(Result, '/', '\', True);
  if Result <> '' then
    Result := ExpandFileName(Result);
  if FileExists(Result) then
    Result := GetShortName(Result);
  while (Length(Result) > 3) and
        ((Result[Length(Result)] = '\') or (Result[Length(Result)] = '/')) do
    Delete(Result, Length(Result), 1);
end;

function ExtractServiceExecutablePath(CommandLine, ServiceExecutable: String): String;
var
  I, NameLength, ExecutableEnd: Integer;
begin
  Result := '';
  CommandLine := Trim(CommandLine);
  if CommandLine = '' then
    exit;
  { 先按 Unicode 字符读取引号路径。Inno 的 Pos 字节位置不能用于
    Copy 的字符位置，否则中文目录会把结尾引号或参数截入文件名。 }
  if CommandLine[1] = '"' then
  begin
    I := 2;
    while (I <= Length(CommandLine)) and (CommandLine[I] <> '"') do
      I := I + 1;
    if I <= Length(CommandLine) then
      Result := Copy(CommandLine, 2, I - 2);
    Result := NormalizeOwnedExecutablePath(Result);
    exit;
  end
  else
  begin
    { 历史未加引号的含空格路径，仍只接受完整服务文件名边界。
      全程用 Copy/Length 的字符索引，避免依赖当前 Windows 代码页。 }
    NameLength := Length(ServiceExecutable);
    if NameLength = 0 then
      exit;
    for I := 1 to Length(CommandLine) - NameLength + 1 do
    begin
      if CompareText(Copy(CommandLine, I, NameLength), ServiceExecutable) = 0 then
      begin
        ExecutableEnd := I + NameLength - 1;
        if ((I = 1) or (CommandLine[I - 1] = '\') or (CommandLine[I - 1] = '/')) and
           ((ExecutableEnd = Length(CommandLine)) or
            (CommandLine[ExecutableEnd + 1] = ' ') or
            (CommandLine[ExecutableEnd + 1] = #9)) then
        begin
          Result := NormalizeOwnedExecutablePath(Copy(CommandLine, 1, ExecutableEnd));
          exit;
        end;
      end;
    end;
  end;
end;

function IsKnownLegacyPartyOpsServiceBinary(
  ServiceName, ExecutablePath: String
): Boolean;
var
  Digest: String;
begin
  Result := False;
  if (ExecutablePath = '') or (not FileExists(ExecutablePath)) then
    exit;
  Digest := Lowercase(GetSHA256OfFile(ExecutablePath));
  if ServiceName = 'PartyOpsHost' then
    Result :=
      { 1.4.5-rc.1：Windows amd64、Win7 amd64、Win7 x86。 }
      (Digest = 'd4d89dd603d2b8b1f77da075914dd0c3d0882ddf645af9ac5c16d8ca8c9274e6') or
      (Digest = '2c5be84335179b698c25d7a5f3aa8dc23f3ed00d7900d36d3b24fdee61979907') or
      (Digest = 'a3a6009470bb01b680e6ef3c45c7b5a9fc2847159b9f1d0fdf343eb829051f15') or
      { 1.4.5-rc.2：Windows amd64、Win7 amd64、Win7 x86。 }
      (Digest = '43babf7f765aff96a14fa4a56fb2ba63b329e358d4db8157d7c6f6c81e6a952d') or
      (Digest = '56c8d58af2d06c81ea8998b28130cec33494e64a322a29affcf6133407ae91ec') or
      (Digest = '89042cbeae03b03c30adcedeed0463f05730eb20149721fb4c3d5b2682de616b') or
      { 已撤回的 1.4.5-rc.3：仅用于安全接管并升级，不重新发布。 }
      (Digest = 'b2a5b6426469860974be1815f52dcaf1533574989e979e6319931f2ecdfe4b53') or
      (Digest = '26099268f3116172c64f66446db0f27cbf804b0e91992c785ebd0b1d1da26772') or
      (Digest = 'cc979351ff0d265c35808373e0f37634b256c58005f3273e2ce305fd4582ff52')
  else if ServiceName = 'PartyOpsUpdateService' then
    Result :=
      (Digest = '125cfb078a03b45c4d662e7aca799dc22852239b8e05a0f5d60e484aaaad8ceb') or
      (Digest = '426d1a793a1643963322ca7d7ade4e399bbe766aebf13279c62b774056676302') or
      (Digest = '62959691f3e2f70b041e5a914dbfed7063b312dfa81f8b9172946a5c195a95ac') or
      (Digest = 'c4ccea171c97eef8b9044a03c869107d1ed61a073c6f034f08bb183c3883ff55') or
      (Digest = '893c0a1a66209f5f6801244837ed0e144d877a7e8efea5b19dc345950f9e16cd') or
      (Digest = '678170ae7e4c15069f3bc8f764b751bd4bf1754db5c9af75e813bfc74214b654') or
      (Digest = 'e0e6194b18feb80b473d17b8c5bb1aa7475ac54832f93d932fb682a1eb80dd3e') or
      (Digest = '41fa10506af9a350da241e2c3aad2dc7ca681524ae2a44ffd1ea8ee69f3f7b5e') or
      (Digest = 'e62e0a452556f6920bd672851d9b678c26ebc0a11a8dd02eb5fc6b70aececdcd');
end;

function IsDormantLegacyPartyOpsService(
  ServiceName, ServiceExecutable, ExecutablePath: String
): Boolean;
var
  ServiceKey, DisplayName, Description, ObjectName: String;
  ExpectedDisplayName, ExpectedDescription: String;
  ServiceType, StartType, ErrorControl: Cardinal;
begin
  Result := False;
  { 二进制仍在时必须走哈希、AppId、当前路径或卸载记录证明；这一分支只
    修复卸载器已经删除文件、但 SCM 删除失败后留下的不可运行注册项。 }
  if (ExecutablePath = '') or FileExists(ExecutablePath) or
     ServiceIsRunning(ServiceName) or
     (CompareText(ExtractFileName(ExecutablePath), ServiceExecutable) <> 0) then
    exit;

  if ServiceName = 'PartyOpsHost' then
  begin
    ExpectedDisplayName := '党建智办 PartyOps 主机服务';
    ExpectedDescription := '在 Windows 10/11 上托管 PartyOps 局域网协同主机。';
  end
  else if ServiceName = 'PartyOpsUpdateService' then
  begin
    ExpectedDisplayName := '党建智办 PartyOps 更新服务';
    ExpectedDescription := '校验签名后执行 PartyOps 更新、健康检查和失败回滚。';
  end
  else
    exit;

  ServiceKey := 'SYSTEM\CurrentControlSet\Services\' + ServiceName;
  if (not RegQueryStringValue(HKLM, ServiceKey, 'DisplayName', DisplayName)) or
     (not RegQueryStringValue(HKLM, ServiceKey, 'Description', Description)) or
     (not RegQueryStringValue(HKLM, ServiceKey, 'ObjectName', ObjectName)) or
     (not RegQueryDWordValue(HKLM, ServiceKey, 'Type', ServiceType)) or
     (not RegQueryDWordValue(HKLM, ServiceKey, 'Start', StartType)) or
     (not RegQueryDWordValue(HKLM, ServiceKey, 'ErrorControl', ErrorControl)) then
    exit;
  Result :=
    (CompareText(DisplayName, ExpectedDisplayName) = 0) and
    (CompareText(Description, ExpectedDescription) = 0) and
    (CompareText(ObjectName, 'LocalSystem') = 0) and
    (ServiceType = 16) and
    ((StartType = 2) or (StartType = 3) or (StartType = 4)) and
    (ErrorControl = 1);
end;

function QueryOwnedServiceExecutable(
  ServiceName, ServiceExecutable: String; var ExecutablePath: String
): Boolean;
var
  ServiceKey, ImagePath, OwnerAppId, PreviousInstallLocation: String;
  ExpectedCurrent, ExpectedPrevious: String;
begin
  Result := False;
  ExecutablePath := '';
  ServiceKey := 'SYSTEM\CurrentControlSet\Services\' + ServiceName;
  if not RegQueryStringValue(HKLM, ServiceKey, 'ImagePath', ImagePath) then
    exit;
  ExecutablePath := ExtractServiceExecutablePath(ImagePath, ServiceExecutable);
  if ExecutablePath = '' then
    exit;

  ExpectedCurrent := NormalizeOwnedExecutablePath(
    AddBackslash(ExpandConstant('{app}')) + ServiceExecutable
  );
  if CompareText(ExecutablePath, ExpectedCurrent) = 0 then
  begin
    Result := True;
    exit;
  end;

  { rc.7 起为服务写入不可变产品标识。后续即使旧文件损坏或安装目录变化，
    仍可在精确文件名匹配的前提下安全修复，不会接管同名第三方服务。 }
  OwnerAppId := '';
  RegQueryStringValue(HKLM, ServiceKey, 'PartyOps.AppId', OwnerAppId);
  if (CompareText(OwnerAppId, PartyOpsAppId) = 0) and
     (CompareText(ExtractFileName(ExecutablePath), ServiceExecutable) = 0) then
  begin
    Result := True;
    exit;
  end;

  { rc.1/rc.2 卸载失败可能先移除 Inno 卸载项和 AppId，再留下 SCM 项。
    二进制仍存在时只接受冻结发布制品的精确 SHA-256，不按文件名猜测。 }
  if IsKnownLegacyPartyOpsServiceBinary(ServiceName, ExecutablePath) then
  begin
    Log('已通过正式旧版二进制 SHA-256 证明遗留 PartyOps 服务归属。');
    Result := True;
    exit;
  end;

  { 若旧卸载器已删除二进制，只允许接管“已停止 + 文件不存在 + 精确服务名、
    显示名、说明、LocalSystem、类型、启动类型、错误策略”同时匹配的残留项。 }
  if IsDormantLegacyPartyOpsService(
    ServiceName, ServiceExecutable, ExecutablePath
  ) then
  begin
    Log('已通过不可运行遗留 SCM 元数据证明 PartyOps 服务归属。');
    Result := True;
    exit;
  end;

  { 兼容尚未写入服务标识的历史安装器：Inno 的卸载项和 SCM ImagePath
    必须同时指向同一个精确的 PartyOps 服务管理程序，缺一项都拒绝接管。 }
  PreviousInstallLocation := '';
  if not RegQueryStringValue(
    HKLM,
    'Software\Microsoft\Windows\CurrentVersion\Uninstall\' +
      PartyOpsAppId + '_is1',
    'InstallLocation', PreviousInstallLocation
  ) then
    { rc.6 及更早的 32 位安装器会把卸载项写进 WOW6432Node；64 位 rc.9
      若只看本视图会把同一 PartyOps 服务误报为第三方冲突。 }
    RegQueryStringValue(
      HKLM,
      'Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\' +
        PartyOpsAppId + '_is1',
      'InstallLocation', PreviousInstallLocation
    );
  if PreviousInstallLocation = '' then
    exit;
  ExpectedPrevious := NormalizeOwnedExecutablePath(
    AddBackslash(PreviousInstallLocation) + ServiceExecutable
  );
  Result := CompareText(ExecutablePath, ExpectedPrevious) = 0;
end;

function StopOwnedServiceThroughScm(ServiceName, DisplayName: String): String;
var
  ResultCode, RemainingChecks: Integer;
begin
  Result := '';
  if not ServiceIsRunning(ServiceName) then
    exit;
  ResultCode := -1;
  Exec(
    ExpandConstant('{sys}\sc.exe'), 'stop ' + ServiceName,
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  );
  RemainingChecks := 180;
  while (RemainingChecks > 0) and ServiceIsRunning(ServiceName) do
  begin
    Sleep(250);
    RemainingChecks := RemainingChecks - 1;
  end;
  if ServiceIsRunning(ServiceName) then
    Result := '[LEGACY_SERVICE_STOP_FAILED] 无法安全停止' + DisplayName +
      '（SCM 退出码：' + IntToStr(ResultCode) +
      '）。请关闭正在使用 PartyOps 的窗口后重试。';
end;

procedure SnapshotServiceConfiguration(
  ServiceName: String; var StartType, DelayedAutoStart: Cardinal
);
var
  ServiceKey: String;
begin
  StartType := 3;
  DelayedAutoStart := 0;
  ServiceKey := 'SYSTEM\CurrentControlSet\Services\' + ServiceName;
  RegQueryDWordValue(HKLM, ServiceKey, 'Start', StartType);
  RegQueryDWordValue(HKLM, ServiceKey, 'DelayedAutoStart', DelayedAutoStart);
end;

function ServiceStartupArgument(
  Existed, ConfiguredHostMode: Boolean; StartType, DelayedAutoStart: Cardinal
): String;
begin
  if not Existed then
  begin
    if ConfiguredHostMode then
      Result := '--startup auto '
    else
      Result := '--startup manual ';
  end
  else if StartType = 4 then
    Result := '--startup disabled '
  else if (StartType = 2) and (DelayedAutoStart <> 0) then
    Result := '--startup delayed '
  else if StartType = 2 then
    Result := '--startup auto '
  else if ConfiguredHostMode then
    { rc.2 等旧安装器曾错误地把已配置主机的两项服务保留为手动。
      只修复历史手动状态；管理员明确禁用的状态仍由上方分支保留。 }
    Result := '--startup auto '
  else
    Result := '--startup manual ';
end;

procedure RestoreServiceStartup(
  ServiceName: String; Existed: Boolean; StartType, DelayedAutoStart: Cardinal
);
var
  ResultCode: Integer;
  StartValue: String;
begin
  if not Existed then
    exit;
  if StartType = 4 then StartValue := 'disabled'
  else if StartType = 2 then StartValue := 'auto'
  else StartValue := 'demand';
  Exec(ExpandConstant('{sys}\sc.exe'), 'config ' + ServiceName + ' start= ' + StartValue,
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
  if (StartType = 2) and (DelayedAutoStart <> 0) then
    RegWriteDWordValue(
      HKLM, 'SYSTEM\CurrentControlSet\Services\' + ServiceName,
      'DelayedAutoStart', DelayedAutoStart
    );
end;

function StopServiceBeforeUpgrade(
  ServiceName, ServiceExecutable, DisplayName: String
): String;
var
  ResultCode: Integer;
  ExecutablePath, RegisteredExecutable: String;
begin
  Result := '';
  if not ServiceExists(ServiceName) then
    exit;

  if not QueryOwnedServiceExecutable(
    ServiceName, ServiceExecutable, RegisteredExecutable
  ) then
  begin
    Result := '[LEGACY_SERVICE_CONFLICT] 检测到同名的“' + DisplayName +
      '”，但无法证明它属于 PartyOps。为避免修改其他软件的服务，安装已停止；' +
      'SCM 路径=' + RegisteredExecutable + '；请复制安装日志给技术支持。';
    exit;
  end;

  ExecutablePath := ExpandConstant('{app}\') + ServiceExecutable;
  if not FileExists(ExecutablePath) then
  begin
    { 旧服务管理程序可能被杀毒软件隔离、被手工删除，或旧安装不完整。
      服务本身仍由 SCM 管理；核验归属后直接停止即可。新文件释放后会使用
      update/install 原位修复注册，不要求用户先卸载，也不删除业务数据。 }
    Result := StopOwnedServiceThroughScm(ServiceName, DisplayName);
    exit;
  end;

  if (not Exec(
    ExecutablePath,
    '--wait=45 stop',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  )) or (ResultCode <> 0) then
  begin
    Result := '无法安全停止' + DisplayName + '（诊断码：UPGRADE_SERVICE_STOP_FAILED，退出码：' +
      IntToStr(ResultCode) + '）。请关闭 PartyOps 后重试。';
  end;
end;

function InstallPathValidationMessage(ResultCode: Integer): String;
begin
  case ResultCode of
    2: Result := '[INSTALL_DIR_INVALID] 程序目录必须是本机固定磁盘上的具体文件夹，不能直接使用磁盘根目录。';
    3: Result := '[INSTALL_DIR_REPARSE_POINT] 程序目录及其父目录、现有内容不能包含符号链接或目录联接。';
    4: Result := '[INSTALL_DIR_NOT_PARTYOPS] 所选程序目录不是空目录，也不是可识别的 PartyOps 旧安装目录。';
    6: Result := '[INSTALL_DIR_ACL_UNSAFE] 所选目录仍允许其他普通用户替换服务文件。管理员自己创建的 D/E 盘、中文和空格目录均受支持；请改选由您本人或管理员控制的目录。';
  else
    Result := '[INSTALL_DIR_CHECK_FAILED] 无法完成程序目录安全检查（退出码：' +
      IntToStr(ResultCode) + '）。安装日志已保留 PowerShell 的具体原因，请重试或复制日志给技术支持。';
  end;
end;

function HostServiceStartupArgument(
  Existed, ConfiguredHostMode, ConfiguredPersonalMode: Boolean;
  StartType, DelayedAutoStart: Cardinal
): String;
begin
  { 旧版可能在切到个人模式后遗留自动主机服务。mode.json 是当前系统模式
    的原子标记；个人模式升级必须收敛为手动且不再启动，显式禁用仍保留。 }
  if ConfiguredPersonalMode then
  begin
    if Existed and (StartType = 4) then
      Result := '--startup disabled '
    else
      Result := '--startup manual ';
  end
  else
    Result := ServiceStartupArgument(
      Existed, ConfiguredHostMode, StartType, DelayedAutoStart
    );
end;

function ReadInstallPathDiagnostic(
  DiagnosticFile: String; ResultCode: Integer
): String;
var
  DiagnosticLines: TArrayOfString;
begin
  Result := '';
  if LoadStringsFromFile(DiagnosticFile, DiagnosticLines) and
     (GetArrayLength(DiagnosticLines) > 0) then
    Result := Trim(DiagnosticLines[0]);
  if (Result = '') or (Pos('[INSTALL_DIR_OK]', Result) = 1) then
    Result := InstallPathValidationMessage(ResultCode);
end;

function RunInstallPathValidator(
  PowerShell, Parameters: String; var ResultCode: Integer
): Boolean;
begin
  ResultCode := 5;
  try
    { 将 PowerShell 的 stdout/stderr 写入安装日志。即使脚本在参数绑定或
      解析阶段失败、来不及创建诊断文件，技术支持仍能看到真实错误。 }
    Result := ExecAndLogOutput(
      PowerShell,
      Parameters,
      '',
      SW_SHOWNORMAL,
      ewWaitUntilTerminated,
      ResultCode,
      nil
    );
  except
    Log('安装目录校验进程启动或日志捕获失败：' + GetExceptionMessage);
    Result := False;
  end;
end;

procedure ReportWizardError(Message: String);
begin
  { Custom MsgBox is not suppressed by /SUPPRESSMSGBOXES. Returning False
    without advancing an invisible wizard also risks waiting indefinitely.
    Abort the unattended setup with the ORIGINAL failure code; interactive
    mode stays on the editable page. No application data is touched here. }
  if WizardSilent then
  begin
    Log('[PARTYOPS_SILENT_WIZARD_ERROR] ' + Message);
    RaiseException(Message);
  end
  else
    MsgBox(Message, mbError, MB_OK);
end;

function NextButtonClick(CurPageID: Integer): Boolean;
var
  AppDir, Detail: String;
begin
  Result := True;
  if CurPageID = DataDirPage.ID then
  begin
    Detail := ValidateUpgradeLocations;
    if Detail <> '' then
    begin
      ReportWizardError(Detail);
      Result := False;
    end;
    if Result and (PreviousUnavailableBusinessDataDir <> '') and
       not UnavailableDataAcknowledged then
    begin
      if WizardSilent then
      begin
        { Unattended installs must obtain EXPLICIT acknowledgement. Without
          it, abort before extracting files or changing the data pointer. }
        if CompareText(ExpandConstant('{param:ALLOWMISSINGDATA|0}'), '1') = 0 then
        begin
          UnavailableDataAcknowledged := True;
          Log('[PARTYOPS_OLD_DATA_DISK_ACKNOWLEDGED] Explicit unattended ' +
            'missing-data flag; old data is not recovered, deleted or migrated.');
        end
        else
        begin
          ReportWizardError('[PARTYOPS_OLD_DATA_DISK_MISSING] 无人值守安装缺少 ' +
            '/ALLOWMISSINGDATA=1 明确授权；旧业务数据不受影响，安装已停止。');
          Result := False;
        end;
      end
      else if MsgBox('[PARTYOPS_OLD_DATA_DISK_MISSING] 旧业务数据目录：' +
        PreviousUnavailableBusinessDataDir + #13#10 +
        '磁盘已不可访问，安装器无法从中恢复原账号、数据库、附件或证书。' +
        '可以选择新的本机数据目录继续安装，但旧数据不会被删除或迁移；' +
        '以后重新接回磁盘或恢复备份时仍需单独导入。' + #13#10 +
        '确认继续使用新数据目录吗？', mbConfirmation, MB_YESNO) = IDYES then
        UnavailableDataAcknowledged := True
      else
        Result := False;
    end;
    exit;
  end;
  if CurPageID <> wpSelectDir then
    exit;
  Detail := ValidateUpgradeLocations;
  if Detail <> '' then
  begin
    ReportWizardError(Detail);
    Result := False;
    exit;
  end;
  if WizardSilent then
  begin
    { All heavy checks remain in PrepareToInstall. Silent mode does not
      need interactive drive classification. No security gate is bypassed. }
    Log('[PARTYOPS_SILENT_INSTALL_PRECHECK_DEFERRED] Mandatory pre-extraction ' +
      'path, reparse and ACL checks remain enabled in PrepareToInstall.');
    exit;
  end;
  { Keep interactive navigation lightweight. Only classify the selected
    drive and path here; full recursive identity/reparse/ACL checks run
    in PrepareToInstall before service changes or payload extraction. }
  AppDir := WizardDirValue;
  if not IsAvailableFixedDiskPath(AppDir) then
  begin
    ReportWizardError('所选 PartyOps 程序目录无法使用：' + #13#10 +
      '[INSTALL_DIR_INVALID] 请返回当前页面改选本机固定磁盘中的目录，例如 C:\Program Files\PartyOps。');
    Result := False;
    exit;
  end;
  if CompareText(RemoveBackslashUnlessRoot(ExpandFileName(AppDir)),
    Copy(AppDir, 1, 3)) = 0 then
  begin
    ReportWizardError('[INSTALL_DIR_ROOT_DENIED] 程序目录不能直接使用磁盘根目录。');
    Result := False;
    exit;
  end;
  Log('[PARTYOPS_INTERACTIVE_PREFLIGHT_DEFERRED] Full recursive path validation before install.');
end;

procedure CurPageChanged(CurPageID: Integer);
var
  PageName: String;
begin
  if CurPageID = wpWelcome then PageName := 'welcome'
  else if CurPageID = wpSelectDir then PageName := 'program'
  else if CurPageID = DataDirPage.ID then PageName := 'data'
  else if CurPageID = wpReady then PageName := 'ready'
  else PageName := IntToStr(CurPageID);
  Log('[PARTYOPS_WIZARD_PAGE] page=' + PageName);
end;

procedure EnsureInstallPathValidatorExtracted;
begin
  if not FileExists(ExpandConstant('{tmp}\validate-install-path.ps1')) then
  begin
    Log('[PARTYOPS_PATH_VALIDATOR_EXTRACT_BEGIN]');
    ExtractTemporaryFile('validate-install-path.ps1');
    Log('[PARTYOPS_PATH_VALIDATOR_EXTRACT_END]');
  end;
end;

function SetAdministratorOwnerWithFallback(
  Target: String; Recursive: Boolean; var ResultCode: Integer
): Boolean;
var
  IcaParameters, TakeOwnParameters: String;
begin
  IcaParameters := AddQuotes(Target) + ' /setowner *S-1-5-32-544';
  if Recursive then
    IcaParameters := IcaParameters + ' /T /C';
  IcaParameters := IcaParameters + ' /Q';
  Result := Exec(
    ExpandConstant('{sys}\icacls.exe'), IcaParameters,
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  ) and (ResultCode = 0);
  if Result then
    exit;

  { 部分单位电脑会让普通账号先创建 D/E 盘目录，再由另一管理员账号
    确认 UAC。icacls 不能直接改写这种目录的所有者时，使用 Windows
    自带 takeown 取得管理员组所有权，再按同一 SID 精确复核；最终 DACL
    与完整性级别门禁仍全部执行，不因兼容回退而降低保护。 }
  TakeOwnParameters := '/F ' + AddQuotes(Target) + ' /A';
  if Recursive then
    TakeOwnParameters := TakeOwnParameters + ' /R /D Y';
  if (not Exec(
    ExpandConstant('{sys}\takeown.exe'), TakeOwnParameters,
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  )) or (ResultCode <> 0) then
  begin
    Result := False;
    exit;
  end;
  Result := Exec(
    ExpandConstant('{sys}\icacls.exe'), IcaParameters,
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  ) and (ResultCode = 0);
end;

function ValidateAndSecureInstallDirectory: String;
var
  AppDir, Validator, PowerShell, Parameters, DiagnosticFile: String;
  ResultCode: Integer;
begin
  Result := '';
  AppDir := ExpandConstant('{app}');
  EnsureInstallPathValidatorExtracted;
  Validator := ExpandConstant('{tmp}\validate-install-path.ps1');
  PowerShell := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  DiagnosticFile := ExpandConstant('{tmp}\partyops-install-path-diagnostic.txt');
  DeleteFile(DiagnosticFile);
  Parameters := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File ' +
    AddQuotes(Validator) + ' -Path ' + AddQuotes(AppDir) +
    ' -DiagnosticFile ' + AddQuotes(DiagnosticFile);
  ResultCode := 5;
  if not FileExists(PowerShell) then
  begin
    Result := '[INSTALL_DIR_CHECK_FAILED] 系统缺少 Windows PowerShell，无法安全配置自定义程序目录。';
    exit;
  end;
  if (not RunInstallPathValidator(PowerShell, Parameters, ResultCode)) or
     (ResultCode <> 0) then
  begin
    Result := ReadInstallPathDiagnostic(DiagnosticFile, ResultCode);
    exit;
  end;
  if not ForceDirectories(AppDir) then
  begin
    Result := '[INSTALL_DIR_CREATE_FAILED] 无法创建所选程序目录，请检查磁盘和权限。';
    exit;
  end;
  { 新建目录后再次检查，收窄普通用户在首次检查与目录创建之间替换路径的窗口。 }
  if (not RunInstallPathValidator(PowerShell, Parameters, ResultCode)) or
     (ResultCode <> 0) then
  begin
    Result := ReadInstallPathDiagnostic(DiagnosticFile, ResultCode);
    exit;
  end;
  { 先只处理根目录。旧实现把 /T 的任一子文件失败都误报成“程序目录
    所有权失败”，也会让可安全修复的旧安装无法升级。子项在根 DACL
    收敛后单独处理并使用更精确的诊断码。 }
  if not SetAdministratorOwnerWithFallback(AppDir, False, ResultCode) then
  begin
    Result := '[INSTALL_DIR_ACL_DENIED] 无法把程序目录所有权交给管理员，安装已停止。';
    exit;
  end;
  { Rebuild the exact protected root DACL. Additive icacls grants may
    preserve unrelated explicit ACEs on Windows ARM64 and custom volumes.
    The validator repeats all old-content and reparse checks before mutation. }
  if (not RunInstallPathValidator(
    PowerShell, Parameters + ' -NormalizeTargetAcl', ResultCode
  )) or (ResultCode <> 0) then
  begin
    Result := ReadInstallPathDiagnostic(DiagnosticFile, ResultCode);
    exit;
  end;
  { (OI)(CI) 是目录继承标记，不能用 /T 直接递归写到普通文件；否则文件会
    变成受保护但没有有效访问 ACE，连管理员也无法读取或执行。根目录先固定
    ACL，再把已存在的载荷重置为继承根目录权限。空的新目录无需执行此步骤。 }
  if FileExists(AddBackslash(AppDir) + 'PartyOps.exe') then
  begin
    if not SetAdministratorOwnerWithFallback(AppDir, True, ResultCode) then
    begin
      Result := '[INSTALL_DIR_TREE_OWNER_DENIED] 无法保护旧版程序文件所有权，安装已停止。';
      exit;
    end;
    if (not Exec(
      ExpandConstant('{sys}\icacls.exe'),
      AddQuotes(AddBackslash(AppDir) + '*') + ' /reset /T /C /Q',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode
    )) or (ResultCode <> 0) then
    begin
      Result := '[INSTALL_DIR_TREE_ACL_DENIED] 无法让程序文件安全继承目录权限，安装已停止。';
      exit;
    end;
    if FileExists(AddBackslash(AppDir) + 'PartyOpsService.exe') and
       (GetSHA256OfFile(AddBackslash(AppDir) + 'PartyOpsService.exe') = '') then
    begin
      Result := '[INSTALL_DIR_TREE_ACL_VERIFY_FAILED] 程序文件权限回读失败，安装已停止。';
      exit;
    end;
  end;
  { 自定义磁盘的上级目录可能保留面向日常文件的宽松 DACL。最终程序目录除
    收敛 DACL 外再设置高完整性标签：普通桌面进程仍可读取/执行，但不能通过
    父目录的通用写权限替换由管理员和 SYSTEM 使用的程序文件。/T 同时覆盖
    本次刚释放的全部载荷，避免只保护根目录。 }
  if (not Exec(
    ExpandConstant('{sys}\icacls.exe'),
    AddQuotes(AppDir) + ' /setintegritylevel (OI)(CI)H /T /C /Q',
    '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  )) or (ResultCode <> 0) then
  begin
    Result := '[INSTALL_DIR_INTEGRITY_DENIED] 无法保护自定义程序目录的完整性级别，安装已停止。';
    exit;
  end;
  { ACL 收敛后最后回查；普通用户仍可读取并执行，但不能替换服务二进制。 }
  if (not RunInstallPathValidator(
    PowerShell,
    Parameters + ' -VerifyTargetAcl',
    ResultCode
  )) or
     (ResultCode <> 0) then
    Result := ReadInstallPathDiagnostic(DiagnosticFile, ResultCode);
end;

function VerifyExtractedInstallDirectory: String;
var
  AppDir, Validator, PowerShell, Parameters, DiagnosticFile: String;
  ResultCode: Integer;
begin
  Result := '';
  { The full repair with recursive icacls /setowner, /reset and integrity
    propagation was already performed before any payload was released.
    Repeating those expensive 16k-file rewrites AFTER extraction causes
    unnecessary per-file antivirus/I/O churn and overwrites correctly
    inherited DACLs. Do a separate FAIL-CLOSED read-only post-extraction
    check instead: fixed volume, every path component + payload reparse
    protection, the installed main binary and protected root ownership/DACL.
    New Inno files inherit the secure parent DACL and OI/CI high-integrity
    label applied before extraction. Never skip the original preflight. }
  if not ProgramDirectorySecuredBeforeExtraction then
  begin
    Result := '[INSTALL_DIR_PRE_SECURE_NOT_RUN] 安装前目录安全保护尚未完成。';
    exit;
  end;
  AppDir := ExpandConstant('{app}');
  if not FileExists(AddBackslash(AppDir) + 'PartyOps.exe') then
  begin
    Result := '[INSTALL_DIR_PAYLOAD_MISSING] 新版本主程序未被完整写入。';
    exit;
  end;
  if not FileExists(AddBackslash(AppDir) + 'release-manifest.json') then
  begin
    Result := '[RUNTIME_DEPENDENCY_MISSING] 新版程序 release-manifest.json ' +
      '未释放到目标安装目录，无法完成安全验收；安装将失败并回滚，而不是' +
      '让用户首次启动时才发现清单缺失。程序目录：' + AppDir;
    exit;
  end;
  EnsureInstallPathValidatorExtracted;
  Validator := ExpandConstant('{tmp}\validate-install-path.ps1');
  PowerShell := ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe');
  DiagnosticFile := ExpandConstant('{tmp}\partyops-postinstall-path-diagnostic.txt');
  DeleteFile(DiagnosticFile);
  Parameters := '-NoLogo -NoProfile -NonInteractive -ExecutionPolicy Bypass -File ' +
    AddQuotes(Validator) + ' -Path ' + AddQuotes(AppDir) +
    ' -DiagnosticFile ' + AddQuotes(DiagnosticFile) + ' -VerifyTargetAcl';
  ResultCode := 5;
  if (not FileExists(PowerShell)) or
     (not RunInstallPathValidator(PowerShell, Parameters, ResultCode)) or
     (ResultCode <> 0) then
    Result := ReadInstallPathDiagnostic(DiagnosticFile, ResultCode);
end;

function PrepareToInstall(var NeedsRestart: Boolean): String;
#ifdef PartyOpsLegacy
var
  RegistryError: String;
#else
#ifdef PartyOpsArm64Win10QA
var
  RegistryError: String;
#endif
#endif
begin
  Result := ValidateUpgradeLocations;
  if Result <> '' then
    exit;
#ifdef PartyOpsArm64Win10QA
  if not ValidateWindows10Arm64Prerequisites(RegistryError) then
  begin
    Result := RegistryError;
    exit;
  end;
#endif
  if (PreviousUnavailableBusinessDataDir <> '') and
     not (UnavailableDataAcknowledged or
       (CompareText(ExpandConstant('{param:ALLOWMISSINGDATA|0}'), '1') = 0)) then
  begin
    Result := '[PARTYOPS_OLD_DATA_DISK_MISSING] 旧数据盘已断开：' +
      PreviousUnavailableBusinessDataDir +
      '。请在安装向导确认选择新数据目录；无人值守安装须显式传入' +
      ' /ALLOWMISSINGDATA=1，绝不能假装已恢复旧数据。';
    exit;
  end;
  Result := EnsureDotNet48(NeedsRestart);
  if Result <> '' then
    exit;
#ifdef PartyOpsArm64Win10QA
  if not EnsureWindowsArm64VCRuntime(NeedsRestart, RegistryError) then
  begin
    Result := RegistryError;
    exit;
  end;
#endif
#ifdef PartyOpsLegacy
  if not ValidateWindows7Prerequisites(RegistryError) then
  begin
    Result := RegistryError;
    exit;
  end;
#endif
  WizardForm.StatusLabel.Caption := '正在检查并保护自定义程序目录…';
  Log('[PARTYOPS_INSTALL_SECURITY_CHECK_BEGIN]');
  Result := ValidateAndSecureInstallDirectory;
  Log('[PARTYOPS_INSTALL_SECURITY_CHECK_END] ' + Result);
  if Result <> '' then
    exit;
  ProgramDirectorySecuredBeforeExtraction := True;
  HostServiceExistedBeforeInstall := ServiceExists('PartyOpsHost');
  UpdateServiceExistedBeforeInstall := ServiceExists('PartyOpsUpdateService');
  ConfiguredPersonalModeBeforeInstall := IsConfiguredPersonalMode;
  ConfiguredHostModeBeforeInstall :=
    (not ConfiguredPersonalModeBeforeInstall) and IsConfiguredHostMode;
  HostServiceRunningBeforeInstall :=
    HostServiceExistedBeforeInstall and ServiceIsRunning('PartyOpsHost');
  UpdateServiceRunningBeforeInstall :=
    UpdateServiceExistedBeforeInstall and ServiceIsRunning('PartyOpsUpdateService');
  SnapshotServiceConfiguration(
    'PartyOpsHost', HostServiceStartTypeBeforeInstall, HostServiceDelayedBeforeInstall
  );
  SnapshotServiceConfiguration(
    'PartyOpsUpdateService', UpdateServiceStartTypeBeforeInstall,
    UpdateServiceDelayedBeforeInstall
  );
  WizardForm.StatusLabel.Caption := '正在安全停止旧版 PartyOps 服务…';
  { URL 协议改由原始桌面账号在 PartyOpsLauncher 启动时写入 HKCU。
    安装不再因单位策略拒绝 HKLM\Software\Classes 而整体回滚。 }
  RestartPreviousServicesOnExit :=
    HostServiceExistedBeforeInstall or UpdateServiceExistedBeforeInstall;
  Result := StopServiceBeforeUpgrade(
    'PartyOpsHost', 'PartyOpsService.exe', 'PartyOps 主机服务'
  );
  if Result <> '' then
    exit;
  if not InAppServiceUpdate then
    Result := StopServiceBeforeUpgrade(
      'PartyOpsUpdateService', 'PartyOpsUpdaterService.exe', 'PartyOps 更新服务'
    );
end;

procedure RemoveOwnedProtocol(RootKey: Integer; ProtocolName: String);
var
  BaseKey, AppIdValue, InstallPathValue: String;
begin
  BaseKey := ClassesPrefix + ProtocolName;
  if not RegKeyExists(RootKey, BaseKey) then
    exit;
  AppIdValue := '';
  InstallPathValue := '';
  RegQueryStringValue(RootKey, BaseKey, 'PartyOps.AppId', AppIdValue);
  RegQueryStringValue(RootKey, BaseKey, 'PartyOps.InstallPath', InstallPathValue);
  { 只清理由当前 AppId 且当前安装路径共同证明归属的键，避免删除外部同名协议。 }
  if (CompareText(AppIdValue, PartyOpsAppId) = 0) and
     (CompareText(InstallPathValue, ExpandConstant('{app}')) = 0) then
    RegDeleteKeyIncludingSubkeys(RootKey, BaseKey);
end;

function RunDataCleanup(Scope: String; CheckOnly: Boolean): Boolean;
var
  Parameters: String;
  ResultCode: Integer;
begin
  Parameters := '--scope ' + Scope;
  if CheckOnly then
    Parameters := Parameters + ' --check';
  ResultCode := -1;
  { ExecAsOriginalUser 官方不支持卸载阶段。清理器以提升后的卸载令牌运行，
    并自行枚举已登记配置目录与已加载用户启动项，同时逐项核验归属。 }
  Result := Exec(
    ExpandConstant('{app}\PartyOpsDataCleanup.exe'),
    Parameters, '', SW_HIDE, ewWaitUntilTerminated, ResultCode
  );
  Result := Result and (ResultCode = 0);
end;

function UninstallDataActionParameter: String;
var
  I: Integer;
  Argument, Prefix: String;
begin
  Result := '';
  Prefix := '/DATAACTION=';
  for I := 1 to ParamCount do
  begin
    Argument := ParamStr(I);
    if CompareText(Copy(Argument, 1, Length(Prefix)), Prefix) = 0 then
    begin
      Result := Lowercase(Trim(Copy(Argument, Length(Prefix) + 1, Length(Argument))));
      exit;
    end;
  end;
end;

function InitializeUninstall(): Boolean;
var
  Choice: Integer;
  DataAction: String;
begin
  DeleteAllDataOnUninstall := False;
  DataAction := UninstallDataActionParameter;
  if (DataAction <> '') and (DataAction <> 'preserve') and
     (DataAction <> 'delete') then
  begin
    if UninstallSilent then
      Log('[UNINSTALL_DATAACTION_INVALID] /DATAACTION 只能使用 preserve 或 delete。')
    else
      MsgBox(
        '[UNINSTALL_DATAACTION_INVALID] /DATAACTION 只能使用 preserve 或 delete。',
        mbError, MB_OK
      );
    Result := False;
    exit;
  end;
  { 静默卸载不能让被抑制的 Yes/No 对话框默认选择不可恢复的数据删除。
    默认只删除程序；自动化只有显式 DATAACTION=delete 才能请求彻底清理。 }
  if UninstallSilent or (DataAction <> '') then
  begin
    if DataAction = 'delete' then
      Choice := IDYES
    else
      Choice := IDNO;
  end
  else
    Choice := MsgBox(
      '请选择卸载方式：' + #13#10 + #13#10 +
      '“是”＝彻底卸载：删除程序、服务、当前账号配置以及经 PartyOps 标记的数据库、附件、备份、证书、模型、缓存和日志。此操作不可恢复，请先确认备份可用。' + #13#10 + #13#10 +
      '“否”＝仅删除程序：保留全部业务数据，方便以后重装继续使用。' + #13#10 + #13#10 +
      '“取消”＝暂不卸载。',
      mbConfirmation, MB_YESNOCANCEL
    );
  if Choice = IDCANCEL then
  begin
    Result := False;
    exit;
  end;
  DeleteAllDataOnUninstall := Choice = IDYES;
  if DeleteAllDataOnUninstall then
  begin
    if not RunDataCleanup('all', True) then
    begin
      DeleteAllDataOnUninstall := False;
      if UninstallSilent then
        Log('[UNINSTALL_DATA_PREFLIGHT_FAILED] 数据清理安全检查未通过，' +
          '自动保留全部业务数据并继续卸载程序。')
      else
        MsgBox(
          '[UNINSTALL_DATA_PREFLIGHT_FAILED] 本机 PartyOps 数据目录未通过完整安全检查。' +
          '为防止误删，本次已自动改为“仅删除程序并保留数据”；程序卸载将继续，业务数据不会被删除。',
          mbInformation, MB_OK
        );
    end;
  end;
  Result := True;
end;

procedure CurUninstallStepChanged(CurUninstallStep: TUninstallStep);
begin
  if CurUninstallStep <> usUninstall then
    exit;
  if not RunDataCleanup('runtime', False) then
    RaiseException('[UNINSTALL_RUNTIME_CLEANUP_FAILED] PartyOps 用户进程或自启动项未能安全清理，卸载已停止。');
  if DeleteAllDataOnUninstall then
  begin
    if not RunDataCleanup('all', False) then
      RaiseException('[UNINSTALL_DATA_FAILED] 本机 PartyOps 数据未能按唯一清单安全删除，卸载已停止。');
  end;
  RemoveOwnedProtocol(HKA, 'partyops-file');
  RemoveOwnedProtocol(HKA, 'partyops-client');
  RemoveOwnedProtocol(HKCU, 'partyops-file');
  RemoveOwnedProtocol(HKCU, 'partyops-client');
end;

procedure RunChecked(FileName, Parameters, Description: String);
var
  ResultCode: Integer;
begin
  if (not Exec(FileName, Parameters, '', SW_HIDE, ewWaitUntilTerminated, ResultCode)) or
     (ResultCode <> 0) then
  begin
    ServiceSetupFailed := True;
    RaiseException(Description + '失败，退出码：' + IntToStr(ResultCode));
  end;
end;

procedure RunRuntimeStartupSelfTest;
var
  ResultCode: Integer;
begin
  ResultCode := 2;
  WizardForm.StatusLabel.Caption := '正在验证本机 PartyOps 完整启动链…';
  { 在真正的目标 Windows 上启动刚释放的冻结主程序。构建机自检和 PE
    静态扫描无法替代 Win7 的 Loader、UCRT、CPU、RSA 与 SQLite 动态行为。 }
  if (not ExecAndLogOutput(
    ExpandConstant('{app}\PartyOps.exe'),
    '--startup-self-test',
    ExpandConstant('{app}'),
    SW_HIDE,
    ewWaitUntilTerminated,
    ResultCode,
    nil
  )) or (ResultCode <> 0) then
  begin
    ServiceSetupFailed := True;
    RaiseException(
      '[PACKAGE_RUNTIME_STARTUP_SELFTEST_FAILED] 当前电脑上的 PartyOps 主程序、' +
      'RSA/Fernet、SQLite/FTS5、数据库迁移、健康端点或首页未通过真实启动验证。' +
      '安装已回滚；请复制本安装日志给技术支持。退出码：' + IntToStr(ResultCode)
    );
  end;
  ResultCode := 3;
  WizardForm.StatusLabel.Caption := '正在验证桌面账号可以读取并启动 PartyOps…';
  { 管理员令牌通过不能证明原桌面账号拥有程序树 RX。使用原始账号再执行
    轻量权限探针，失败时在安装完成前回滚，避免安装成功后首次双击才出现
    RUNTIME_PERMISSION_DENIED。 }
  if (not ExecAsOriginalUser(
    ExpandConstant('{app}\PartyOps.exe'),
    '--startup-desktop-user-self-test',
    ExpandConstant('{app}'),
    SW_HIDE,
    ewWaitUntilTerminated,
    ResultCode
  )) or (ResultCode <> 0) then
  begin
    ServiceSetupFailed := True;
    RaiseException(
      '[PACKAGE_DESKTOP_RUNTIME_STARTUP_SELFTEST_FAILED] 原桌面账号未能完整启动 ' +
      'PartyOps 个人进程、SQLite/FTS5、数据库迁移、健康端点或首页。安装已回滚；' +
      '请检查终端安全策略、杀毒软件和所选程序目录。退出码：' + IntToStr(ResultCode)
    );
  end;
  ResultCode := 5;
  WizardForm.StatusLabel.Caption := '正在验证原个人数据目录读写权限…';
  { 完整启动探针使用隔离临时数据，不能覆盖升级前 personal.env 指向的真实
    数据目录。以原桌面账号执行真实配置的无副作用探针，避免安装完成后首次
    启动才出现 RUNTIME_PERMISSION_DENIED。 }
  if (not ExecAsOriginalUser(
    ExpandConstant('{app}\PartyOps.exe'),
    '--startup-configured-personal-permission-self-test',
    ExpandConstant('{app}'),
    SW_HIDE,
    ewWaitUntilTerminated,
    ResultCode
  )) or (ResultCode <> 0) then
  begin
    ServiceSetupFailed := True;
    RaiseException(
      '[PACKAGE_PERSONAL_DATA_PERMISSION_SELFTEST_FAILED] 当前桌面账号无法读取个人配置、' +
      '写入原个人数据目录或启动完整运行时。安装已回滚，业务数据未改动；请检查数据目录 ' +
      'ACL、安全软件与磁盘状态。退出码：' + IntToStr(ResultCode)
    );
  end;
end;

procedure RollbackInstallerCache;
begin
  if not InstallerCacheTransactionActive then
    exit;
  DeleteFile(InstallerCachePath);
  DeleteFile(InstallerCacheHashPath);
  if InstallerCacheHadPrevious and FileExists(InstallerCachePreviousPath) then
    RenameFile(InstallerCachePreviousPath, InstallerCachePath)
  else
    DeleteFile(InstallerCachePreviousPath);
  if InstallerCacheHashHadPrevious and FileExists(InstallerCacheHashPreviousPath) then
    RenameFile(InstallerCacheHashPreviousPath, InstallerCacheHashPath)
  else
    DeleteFile(InstallerCacheHashPreviousPath);
  DeleteFile(InstallerCacheIncomingPath);
  DeleteFile(InstallerCacheHashIncomingPath);
  InstallerCacheTransactionActive := False;
end;

procedure BeginInstallerCacheTransaction;
var
  SystemRoot, CacheDirectory, SourceInstaller, SourceHash, IncomingHash: String;
begin
  { 回滚安装器会被 SYSTEM 执行，必须与普通用户可写的自定义业务数据隔离。 }
  SystemRoot := ExpandConstant('{commonappdata}\PartyOps-System');
  CacheDirectory := AddBackslash(SystemRoot) + 'installer-cache';
  if not ForceDirectories(CacheDirectory) then
    RaiseException('[INSTALLER_CACHE_DENIED] 无法创建升级回滚缓存目录：' + CacheDirectory);
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    '"' + SystemRoot + '" /inheritance:r /grant:r ' +
      '*S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F',
    '保护 PartyOps 系统事务目录权限'
  );
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    '"' + CacheDirectory + '" /inheritance:r /grant:r ' +
      '*S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F',
    '保护安装器回滚缓存权限'
  );
  InstallerCachePath := AddBackslash(CacheDirectory) + 'current.exe';
  InstallerCachePreviousPath := InstallerCachePath + '.previous';
  InstallerCacheIncomingPath := InstallerCachePath + '.incoming';
  InstallerCacheHashPath := InstallerCachePath + '.sha256';
  InstallerCacheHashPreviousPath := InstallerCacheHashPath + '.previous';
  InstallerCacheHashIncomingPath := InstallerCacheHashPath + '.incoming';
  SourceInstaller := ExpandConstant('{srcexe}');
  DeleteFile(InstallerCacheIncomingPath);
  DeleteFile(InstallerCacheHashIncomingPath);
  { 如果上次被外部强制中断，优先保留 current；只有 current 缺失时才
    恢复 previous，避免把一个已经提交的新缓存意外降级。 }
  if (not FileExists(InstallerCachePath)) and FileExists(InstallerCachePreviousPath) then
    RenameFile(InstallerCachePreviousPath, InstallerCachePath)
  else
    DeleteFile(InstallerCachePreviousPath);
  if (not FileExists(InstallerCacheHashPath)) and FileExists(InstallerCacheHashPreviousPath) then
    RenameFile(InstallerCacheHashPreviousPath, InstallerCacheHashPath)
  else
    DeleteFile(InstallerCacheHashPreviousPath);
  if not CopyFile(SourceInstaller, InstallerCacheIncomingPath, False) then
    RaiseException('[INSTALLER_CACHE_COPY_FAILED] 无法保存当前安装器，已拒绝不可回滚安装。');
  SourceHash := GetSHA256OfFile(SourceInstaller);
  IncomingHash := GetSHA256OfFile(InstallerCacheIncomingPath);
  if (SourceHash = '') or (CompareText(SourceHash, IncomingHash) <> 0) then
  begin
    DeleteFile(InstallerCacheIncomingPath);
    RaiseException('[INSTALLER_CACHE_VERIFY_FAILED] 安装器回滚缓存校验失败，安装已停止。');
  end;
  if not SaveStringToFile(InstallerCacheHashIncomingPath, Lowercase(SourceHash), False) then
  begin
    DeleteFile(InstallerCacheIncomingPath);
    RaiseException('[INSTALLER_CACHE_VERIFY_FAILED] 无法保存安装器校验值，安装已停止。');
  end;
  InstallerCacheHadPrevious := FileExists(InstallerCachePath);
  InstallerCacheHashHadPrevious := FileExists(InstallerCacheHashPath);
  if InstallerCacheHadPrevious and
     (not RenameFile(InstallerCachePath, InstallerCachePreviousPath)) then
  begin
    DeleteFile(InstallerCacheIncomingPath);
    DeleteFile(InstallerCacheHashIncomingPath);
    RaiseException('[INSTALLER_CACHE_SWITCH_FAILED] 无法保护旧版安装器缓存，安装已停止。');
  end;
  if InstallerCacheHashHadPrevious and
     (not RenameFile(InstallerCacheHashPath, InstallerCacheHashPreviousPath)) then
  begin
    if InstallerCacheHadPrevious then
      RenameFile(InstallerCachePreviousPath, InstallerCachePath);
    DeleteFile(InstallerCacheIncomingPath);
    DeleteFile(InstallerCacheHashIncomingPath);
    RaiseException('[INSTALLER_CACHE_SWITCH_FAILED] 无法保护旧版安装器校验值，安装已停止。');
  end;
  if not RenameFile(InstallerCacheIncomingPath, InstallerCachePath) then
  begin
    if InstallerCacheHadPrevious then
      RenameFile(InstallerCachePreviousPath, InstallerCachePath);
    if InstallerCacheHashHadPrevious then
      RenameFile(InstallerCacheHashPreviousPath, InstallerCacheHashPath);
    DeleteFile(InstallerCacheIncomingPath);
    DeleteFile(InstallerCacheHashIncomingPath);
    RaiseException('[INSTALLER_CACHE_SWITCH_FAILED] 无法原子切换安装器缓存，安装已停止。');
  end;
  if not RenameFile(InstallerCacheHashIncomingPath, InstallerCacheHashPath) then
  begin
    DeleteFile(InstallerCachePath);
    if InstallerCacheHadPrevious then
      RenameFile(InstallerCachePreviousPath, InstallerCachePath);
    if InstallerCacheHashHadPrevious then
      RenameFile(InstallerCacheHashPreviousPath, InstallerCacheHashPath);
    DeleteFile(InstallerCacheHashIncomingPath);
    RaiseException('[INSTALLER_CACHE_SWITCH_FAILED] 无法原子切换安装器校验值，安装已停止。');
  end;
  InstallerCacheTransactionActive := True;
end;

procedure RollbackDataMarker;
begin
  if not DataMarkerTransactionActive then
    exit;
  DeleteFile(DataMarkerPath);
  if DataMarkerHadPrevious and FileExists(DataMarkerPreviousPath) then
    RenameFile(DataMarkerPreviousPath, DataMarkerPath)
  else
    DeleteFile(DataMarkerPreviousPath);
  DataMarkerTransactionActive := False;
end;

procedure BeginDataMarkerTransaction;
var
  SelectedDataDir: TArrayOfString;
begin
  if not ForceDirectories(ExpandConstant('{commonappdata}\PartyOps')) then
    RaiseException('[DATA_MARKER_DENIED] 无法创建 PartyOps 系统引导目录。');
  DataMarkerPath := ExpandConstant('{commonappdata}\PartyOps\install-data-dir.txt');
  DataMarkerPreviousPath := DataMarkerPath + '.previous';
  { An interrupted previous upgrade may have left the original business
    data pointer in .previous. Never discard the only valid old location.
    Recover that value BEFORE beginning a new transaction. A previous file
    remaining after a crash means the last change was not cleanly committed. }
  if FileExists(DataMarkerPreviousPath) then
  begin
    if FileExists(DataMarkerPath) and
       (not DeleteFile(DataMarkerPath)) then
      RaiseException('[DATA_MARKER_INTERRUPTED_RECOVERY_FAILED] ' +
        '无法保护上次升级前的数据目录标记，安装已停止，原数据未修改。');
    if not RenameFile(DataMarkerPreviousPath, DataMarkerPath) then
      RaiseException('[DATA_MARKER_INTERRUPTED_RECOVERY_FAILED] ' +
        '无法从上次未完成的升级恢复原数据目录标记，安装已停止。');
  end;
  DataMarkerHadPrevious := FileExists(DataMarkerPath);
  if DataMarkerHadPrevious and
     (not RenameFile(DataMarkerPath, DataMarkerPreviousPath)) then
    RaiseException('[DATA_MARKER_BACKUP_FAILED] 无法保护原数据目录配置，安装已停止。');
  SetArrayLength(SelectedDataDir, 1);
  SelectedDataDir[0] := DataDirPage.Values[0];
  if not SaveStringsToUTF8File(DataMarkerPath, SelectedDataDir, False) then
  begin
    if DataMarkerHadPrevious then
      RenameFile(DataMarkerPreviousPath, DataMarkerPath);
    RaiseException('[DATA_MARKER_WRITE_FAILED] 保存主机数据目录预选项失败。');
  end;
  DataMarkerTransactionActive := True;
end;

procedure CommitPostInstallTransactions;
var
  InstallRootLines: TArrayOfString;
begin
  { 给旧版配置向导一个受控的当前安装根路径；升级后从旧快捷方式进入时，
    PartyOps 仍能找到新版本 PartyOpsLauncher.exe。该标记只含本机路径，
    不包含用户数据、凭据或网络地址。 }
  SetArrayLength(InstallRootLines, 1);
  InstallRootLines[0] := ExpandConstant('{app}');
  SaveStringsToUTF8File(
    ExpandConstant('{commonappdata}\PartyOps\install-root.txt'),
    InstallRootLines,
    False
  );
  DeleteFile(InstallerCachePreviousPath);
  DeleteFile(InstallerCacheIncomingPath);
  DeleteFile(InstallerCacheHashPreviousPath);
  DeleteFile(InstallerCacheHashIncomingPath);
  DeleteFile(DataMarkerPreviousPath);
  InstallerCacheTransactionActive := False;
  DataMarkerTransactionActive := False;
end;

procedure RollbackPostInstall;
var
  ResultCode: Integer;
  HostExecutable, UpdateExecutable: String;
begin
  RollbackDataMarker;
  RollbackInstallerCache;
  if ProtocolRegistryWritten then
    RollbackProtocolRegistry;
  HostExecutable := ExpandConstant('{app}\PartyOpsService.exe');
  UpdateExecutable := ExpandConstant('{app}\PartyOpsUpdaterService.exe');
  if FileExists(UpdateExecutable) then
  begin
    if not UpdateServiceExistedBeforeInstall then
    begin
      Exec(UpdateExecutable, '--wait=15 stop', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
      Exec(UpdateExecutable, 'remove', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
    end;
  end;
  if FileExists(HostExecutable) then
  begin
    if not HostServiceExistedBeforeInstall then
    begin
      Exec(HostExecutable, '--wait=15 stop', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
      Exec(HostExecutable, 'remove', '', SW_HIDE, ewWaitUntilTerminated, ResultCode);
    end;
  end;
  RestoreServiceStartup(
    'PartyOpsHost', HostServiceExistedBeforeInstall,
    HostServiceStartTypeBeforeInstall, HostServiceDelayedBeforeInstall
  );
  RestoreServiceStartup(
    'PartyOpsUpdateService', UpdateServiceExistedBeforeInstall,
    UpdateServiceStartTypeBeforeInstall, UpdateServiceDelayedBeforeInstall
  );
end;

function GetCustomSetupExitCode: Integer;
begin
  if ServiceSetupFailed then
    Result := 1
  else
    Result := 0;
end;

function ServiceInstallAction(ServiceName: String): String;
var
  ResultCode: Integer;
begin
  if Exec(ExpandConstant('{sys}\sc.exe'), 'query ' + ServiceName, '', SW_HIDE,
      ewWaitUntilTerminated, ResultCode) and (ResultCode = 0) then
    Result := 'update'
  else
    Result := 'install';
end;

procedure ProtectSystemControlDirectories;
var
  ControlRoot, TransactionRoot: String;
begin
  ControlRoot := ExpandConstant('{commonappdata}\PartyOps');
  TransactionRoot := ExpandConstant('{commonappdata}\PartyOps-System');
  if not ForceDirectories(ControlRoot) then
    RaiseException('[CONTROL_DIR_CREATE_FAILED] 无法创建 PartyOps 系统控制目录');
  if not ForceDirectories(TransactionRoot) then
    RaiseException('[TRANSACTION_DIR_CREATE_FAILED] 无法创建 PartyOps 系统事务目录');
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    '"' + ControlRoot + '" /setowner *S-1-5-32-544 /T /C /Q',
    '保护 PartyOps 系统控制目录所有权'
  );
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    '"' + ControlRoot + '" /inheritance:r /grant:r ' +
      '*S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F ' +
      '*S-1-5-32-545:(OI)(CI)RX',
    '保护 PartyOps 系统控制目录写权限'
  );
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    AddQuotes(AddBackslash(ControlRoot) + '*') + ' /reset /T /C /Q',
    '规范 PartyOps 系统控制目录子项权限'
  );
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    '"' + TransactionRoot + '" /setowner *S-1-5-32-544 /T /C /Q',
    '保护 PartyOps 系统事务目录所有权'
  );
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    '"' + TransactionRoot + '" /inheritance:r /grant:r ' +
      '*S-1-5-18:(OI)(CI)F *S-1-5-32-544:(OI)(CI)F',
    '保护 PartyOps 系统事务目录写权限'
  );
  RunChecked(
    ExpandConstant('{sys}\icacls.exe'),
    AddQuotes(AddBackslash(TransactionRoot) + '*') + ' /reset /T /C /Q',
    '规范 PartyOps 系统事务目录子项权限'
  );
end;

procedure MarkServiceOwnership(ServiceName, ServiceExecutable: String);
var
  ServiceKey, Verified: String;
begin
  ServiceKey := 'SYSTEM\CurrentControlSet\Services\' + ServiceName;
  if (not RegWriteStringValue(HKLM, ServiceKey, 'PartyOps.AppId', PartyOpsAppId)) or
     (not RegWriteStringValue(
       HKLM, ServiceKey, 'PartyOps.Executable', ServiceExecutable
     )) then
    RaiseException('[SERVICE_OWNERSHIP_MARK_FAILED] 无法写入 PartyOps 服务归属标识。');
  Verified := '';
  if (not RegQueryStringValue(HKLM, ServiceKey, 'PartyOps.AppId', Verified)) or
     (CompareText(Verified, PartyOpsAppId) <> 0) then
    RaiseException('[SERVICE_OWNERSHIP_VERIFY_FAILED] PartyOps 服务归属标识回读失败。');
end;

procedure CurStepChanged(CurStep: TSetupStep);
var
  ResultCode: Integer;
  ErrorMessage, HostServiceStartup, UpdateServiceStartup: String;
begin
  if CurStep = ssDone then
  begin
    CommitPostInstallTransactions;
    InstallCompletedSuccessfully := True;
    RestartPreviousServicesOnExit := False;
    exit;
  end;
  if CurStep <> ssPostInstall then
    exit;
  try
    { 文件释放后再次检查重解析点与最终 ACL，再注册 LocalSystem 服务。 }
    WizardForm.StatusLabel.Caption := '正在复核自定义程序目录与安装文件…';
    ErrorMessage := VerifyExtractedInstallDirectory;
    if ErrorMessage <> '' then
      RaiseException(ErrorMessage);
    RunRuntimeStartupSelfTest;
    ProtectSystemControlDirectories;
    HostServiceStartup := HostServiceStartupArgument(
      HostServiceExistedBeforeInstall,
      ConfiguredHostModeBeforeInstall,
      ConfiguredPersonalModeBeforeInstall,
      HostServiceStartTypeBeforeInstall,
      HostServiceDelayedBeforeInstall
    );
    UpdateServiceStartup := ServiceStartupArgument(
      UpdateServiceExistedBeforeInstall,
      ConfiguredHostModeBeforeInstall,
      UpdateServiceStartTypeBeforeInstall,
      UpdateServiceDelayedBeforeInstall
    );
    RunChecked(
      ExpandConstant('{app}\PartyOpsService.exe'),
      HostServiceStartup + ServiceInstallAction('PartyOpsHost'),
      '安装 PartyOps 主机服务'
    );
    MarkServiceOwnership('PartyOpsHost', 'PartyOpsService.exe');
    RunChecked(
      ExpandConstant('{sys}\sc.exe'),
      'failure PartyOpsHost reset= 86400 actions= restart/5000/restart/15000/',
      '配置 PartyOps 主机服务恢复策略'
    );
    RunChecked(
      ExpandConstant('{sys}\sc.exe'),
      'sdset PartyOpsHost "D:(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;SY)(A;;CCDCLCSWRPWPDTLOCRSDRCWDWO;;;BA)(A;;CCLCSWRPLOCRRC;;;IU)(A;;CCLCSWLOCRRC;;;SU)"',
      '配置 PartyOps 主机服务启动权限'
    );
    RunChecked(
      ExpandConstant('{app}\PartyOpsUpdaterService.exe'),
      UpdateServiceStartup + ServiceInstallAction('PartyOpsUpdateService'),
      '安装 PartyOps 更新服务'
    );
    MarkServiceOwnership('PartyOpsUpdateService', 'PartyOpsUpdaterService.exe');
    RunChecked(
      ExpandConstant('{sys}\sc.exe'),
      'failure PartyOpsUpdateService reset= 86400 actions= restart/5000/restart/15000/',
      '配置 PartyOps 更新服务恢复策略'
    );
    { 当前安装器和数据目录标记都采用同目录临时文件 + 旧值保留。
      只有 Inno 进入 ssDone 才提交，后续任一步失败都会恢复原值。 }
    BeginInstallerCacheTransaction;
    BeginDataMarkerTransaction;
    Exec(
      ExpandConstant('{sys}\netsh.exe'),
      'advfirewall firewall delete rule name="党建智办主机"',
      '', SW_HIDE, ewWaitUntilTerminated, ResultCode
    );
    if (not ConfiguredPersonalModeBeforeInstall) and
       (HostServiceRunningBeforeInstall or
        (ConfiguredHostModeBeforeInstall and not HostServiceExistedBeforeInstall)) then
      RunChecked(
        ExpandConstant('{sys}\sc.exe'), 'start PartyOpsHost',
        '恢复升级前运行的 PartyOps 主机服务'
      );
    if (UpdateServiceRunningBeforeInstall or
        (ConfiguredHostModeBeforeInstall and not UpdateServiceExistedBeforeInstall)) and
       not InAppServiceUpdate then
      RunChecked(
        ExpandConstant('{sys}\sc.exe'), 'start PartyOpsUpdateService',
        '恢复升级前运行的 PartyOps 更新服务'
      );
  except
    ErrorMessage := GetExceptionMessage;
    RollbackPostInstall;
    RaiseException(ErrorMessage);
  end;
end;

procedure DeinitializeSetup;
var
  ResultCode: Integer;
begin
  { 只有在 Inno 完成自身文件回滚后才恢复升级前已有服务，避免服务过早
    启动并锁住正在还原的旧二进制。新安装创建的服务已在异常处理中删除。 }
  if RestartPreviousServicesOnExit and not InstallCompletedSuccessfully then
  begin
    RollbackDataMarker;
    RollbackInstallerCache;
    RestoreServiceStartup(
      'PartyOpsHost', HostServiceExistedBeforeInstall,
      HostServiceStartTypeBeforeInstall, HostServiceDelayedBeforeInstall
    );
    RestoreServiceStartup(
      'PartyOpsUpdateService', UpdateServiceExistedBeforeInstall,
      UpdateServiceStartTypeBeforeInstall, UpdateServiceDelayedBeforeInstall
    );
    if HostServiceRunningBeforeInstall then
      Exec(ExpandConstant('{sys}\sc.exe'), 'start PartyOpsHost', '', SW_HIDE,
        ewWaitUntilTerminated, ResultCode);
    if UpdateServiceRunningBeforeInstall then
      Exec(ExpandConstant('{sys}\sc.exe'), 'start PartyOpsUpdateService', '', SW_HIDE,
        ewWaitUntilTerminated, ResultCode);
  end;
end;

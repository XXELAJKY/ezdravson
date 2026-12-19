; ==========================================================================
;  Inštalátor PZS (eZdravie) – sprievodca v štýle Inno Setup
;  Krok 1: SafeNet Minidriver x64 (tichá inštalácia MSI)
;  Krok 2: Certifikáty NCZI
;          - Root CA            -> Dôveryhodné koreňové CA – Podnik (certutil -enterprise Root)
;          - koncový certifikát -> Aktuálny používateľ \ Iní ľudia (AddressBook)
;          - ostatné (CA)       -> Aktuálny používateľ \ Sprostredkujúce CA (CA)
;  Krok 3: Úprava opakovaného vyžiadania PIN
;          - HKLM\Software\(Wow6432Node\)Microsoft\Cryptography\Calais
;            CardDisconnectPowerDownDelay = 28800 (DWORD, 8 h), potom reštart služby SCardSvr
;            (kľúč nie je dokumentovaný Microsoftom)
;
;  Súbor patrí do priečinka "install PZS\install PZS" (vedľa Certifikaty\ a SafeNet-...).
;  Pre Inno Setup 7.x (pri 6.x zmaž riadok SetupArchitecture a odkomentuj Architectures*).
; ==========================================================================

#define AppName      "Inštalácia PZS – SafeNet a certifikáty"
#define AppVersion   "1.0"
; dátum zostavenia – doplní sa automaticky pri kompilácii
#define BuildDate    GetDateTimeString('dd/mm/yyyy', '.', ':')
#define BuildStamp   GetDateTimeString('yyyy/mm/dd', '-', ':')
#define BuildVer     GetDateTimeString('yyyy/mm/dd', '.', ':')
#define SafeNetDir   "SafeNet-Minidriver R6 Post GA\MSI\X64"
#define SafeNetMsi   "SafeNet-Minidriver-x64-10.8-R6.msi"
#define RootCert     "NCZI_RootCA-1.crt"
#define LeafCert     "services.infra.npz.sk.der"

[Setup]
AppId={{6B0F3E52-8C1D-4F7A-9E2B-5D4C3A1B0F21}
AppName={#AppName}
AppVersion={#AppVersion} ({#BuildDate})
AppVerName={#AppName} – zostavené {#BuildDate}
VersionInfoVersion={#BuildVer}.0
VersionInfoProductVersion={#BuildVer}.0
VersionInfoDescription=Inštalátor PZS eZdravie, zostavené {#BuildDate}
AppPublisher=VIAIMAGIA.COM
AppPublisherURL=https://viaimagia.com
VersionInfoCompany=VIAIMAGIA.COM
AppCopyright=© VIAIMAGIA.COM
SetupArchitecture=x64
; Inno Setup 6.x:
;ArchitecturesAllowed=x64compatible
;ArchitecturesInstallIn64BitMode=x64compatible
PrivilegesRequired=admin
CreateAppDir=no
Uninstallable=no
DisableProgramGroupPage=yes
DisableWelcomePage=no
ShowLanguageDialog=no
WizardStyle=modern
SetupIconFile=Grafika\PZS-Instalator.ico
WizardImageFile=Grafika\WizardImage-100.bmp,Grafika\WizardImage-125.bmp,Grafika\WizardImage-150.bmp,Grafika\WizardImage-175.bmp,Grafika\WizardImage-200.bmp
WizardSmallImageFile=Grafika\WizardSmall-100.bmp,Grafika\WizardSmall-125.bmp,Grafika\WizardSmall-150.bmp,Grafika\WizardSmall-175.bmp,Grafika\WizardSmall-200.bmp
WizardImageStretch=no
WizardImageBackColor=$FBF7F3
SetupLogging=yes
RestartIfNeededByRun=no
AlwaysRestart=no
OutputDir=Output
OutputBaseFilename=PZS-Instalator-{#BuildStamp}
Compression=lzma2
SolidCompression=yes

[Languages]
#ifexist AddBackslash(CompilerPath) + "Languages\Slovak.isl"
Name: "sk"; MessagesFile: "compiler:Languages\Slovak.isl"
#else
; Slovak.isl nie je v inštalácii Inno Setup – použije sa čeština.
; (Slovenčinu stiahneš z jrsoftware.org/files/istrans a dáš do Languages\)
Name: "cs"; MessagesFile: "compiler:Languages\Czech.isl"
#endif

[Messages]
BeveledLabel=VIAIMAGIA.COM  ·  zostavené {#BuildDate}
WelcomeLabel1=Inštalácia PZS pre eZdravie
WelcomeLabel2=Sprievodca vykoná tieto kroky:%n%n  1. SafeNet Minidriver x64 (ovládač čipovej karty / tokenu)%n  2. Certifikáty NCZI%n  3. Úprava opakovaného vyžiadania PIN%n%nVerzia balíka: zostavené {#BuildDate}%n%nDÔLEŽITÉ: pred pokračovaním vyberte čipovú kartu z čítačky a zatvorte prehliadače.
SelectTasksDesc=Ktoré kroky sa majú vykonať?
SelectTasksLabel2=Vyberte kroky inštalácie a kliknite na Ďalej.

[Tasks]
Name: "safenet"; Description: "Krok 1: SafeNet Minidriver x64 10.8 R6"; GroupDescription: "Kroky inštalácie:"
Name: "certs";   Description: "Krok 2: Certifikáty NCZI (Root CA vždy do podnikových)"; GroupDescription: "Kroky inštalácie:"
Name: "certs\user";    Description: "do prihláseného používateľa (odporúčané)"; Flags: exclusive
Name: "certs\machine"; Description: "do počítača – pre všetkých používateľov tohto PC"; Flags: exclusive unchecked
Name: "pin";     Description: "Krok 3: Úprava opakovaného vyžiadania PIN (karta ostane aktívna 8 h)"; GroupDescription: "Kroky inštalácie:"

[Files]
Source: "{#SafeNetDir}\{#SafeNetMsi}"; DestDir: "{tmp}"; Flags: deleteafterinstall; Tasks: safenet
; certifikáty do ProgramData, aby ich prečítal aj prihlásený (neadmin) používateľ
Source: "Certifikaty\*"; DestDir: "{commonappdata}\PZS-Instalator\Certifikaty"; Flags: ignoreversion; Tasks: certs
; pomocný skript: import do prihláseného používateľa a reštart SCardSvr
Source: "pzs-helper.ps1"; DestDir: "{commonappdata}\PZS-Instalator"; Flags: ignoreversion

[Dirs]
; prihlásený používateľ musí vedieť čítať certifikáty a zapisovať do logu
Name: "{commonappdata}\PZS-Instalator"; Permissions: users-modify

[Registry]
; Krok 3 – podľa dokumentu "Úprava registry kľúča": 64-bit aj 32-bit (Wow6432Node) vetva
Root: HKLM64; Subkey: "Software\Microsoft\Cryptography\Calais"; ValueType: dword; ValueName: "CardDisconnectPowerDownDelay"; ValueData: "28800"; Tasks: pin
Root: HKLM32; Subkey: "Software\Microsoft\Cryptography\Calais"; ValueType: dword; ValueName: "CardDisconnectPowerDownDelay"; ValueData: "28800"; Tasks: pin

[Code]
var
  NeedsRestart: Boolean;
  Errors: String;
  Warnings: String;

procedure SetStatus(const S: String);
begin
  WizardForm.StatusLabel.Caption := S;
  WizardForm.FilenameLabel.Caption := '';
  Log(S);
end;

procedure AddError(const S: String);
begin
  Errors := Errors + '• ' + S + #13#10;
  Log('CHYBA: ' + S);
end;

{ ---------------- Krok 1: SafeNet ---------------- }
procedure InstallSafeNet;
var
  rc: Integer;
  Params: String;
begin
  { Windows na ARM (napr. Parallels na Macu s Apple čipom): x64 ovládač SafeNet IDPrime
    nemá podpis od Microsoftu a vynútená integrita kódu ho odmietne (setupapi 0x800B0109) }
  if IsArm64 then
  begin
    Log('ARM64 Windows – SafeNet x64 preskočený');
    Warnings := Warnings + 'SafeNet sa nenainštaloval: tento počítač má Windows pre ARM (napr. Mac s Apple čipom) a dodaná verzia SafeNet je len pre x64 počítače. Certifikáty a nastavenie PIN sú hotové.' + #13#10#13#10;
    Exit;
  end;
  SetStatus('Krok 1/3: Inštalujem SafeNet Minidriver x64…');
  Params := '/i "' + ExpandConstant('{tmp}\{#SafeNetMsi}') + '" /qn /norestart /l*v "' +
            ExpandConstant('{%TEMP}\safenet-install.log') + '"';
  if not Exec(ExpandConstant('{sys}\msiexec.exe'), Params, '', SW_HIDE, ewWaitUntilTerminated, rc) then
    AddError('SafeNet: msiexec sa nepodarilo spustiť (' + SysErrorMessage(rc) + ')')
  else
    case rc of
      0:    Log('SafeNet nainštalovaný');
      3010: NeedsRestart := True;
      1638: Log('SafeNet už je nainštalovaný (iná verzia)');
    else
      AddError('SafeNet: msiexec skončil s kódom ' + IntToStr(rc) + ' (log: %TEMP%\safenet-install.log)');
    end;
end;

{ ---------------- pomocný PowerShell ---------------- }
function RunHelper(const Args: String): Integer;
var
  rc: Integer;
begin
  if not Exec(ExpandConstant('{sys}\WindowsPowerShell\v1.0\powershell.exe'),
      '-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File "' + ExpandConstant('{commonappdata}\PZS-Instalator\pzs-helper.ps1') + '" ' + Args +
      ' -Log "' + ExpandConstant('{commonappdata}\PZS-Instalator\pzs-instalator.log') + '"',
      '', SW_HIDE, ewWaitUntilTerminated, rc) then
    rc := -1;
  Result := rc;
end;

{ ---------------- Krok 2: Certifikáty ---------------- }
procedure ImportCerts;
var
  rc: Integer;
  Dir: String;
begin
  Dir := ExpandConstant('{commonappdata}\PZS-Instalator\Certifikaty');
  { Root CA -> Dôveryhodné koreňové CA (podnik), ako admin }
  SetStatus('Krok 2/3: {#RootCert} → Dôveryhodné koreňové CA (podnik)');
  if not Exec(ExpandConstant('{sys}\certutil.exe'), '-enterprise -f -addstore Root "' + Dir + '\{#RootCert}"', '', SW_HIDE, ewWaitUntilTerminated, rc) or (rc <> 0) then
    AddError('{#RootCert}: certutil kód ' + IntToStr(rc));
  if WizardIsTaskSelected('certs\machine') then
  begin
    { ostatné -> počítač (LocalMachine): CA -> Sprostredkujúce CA, koncový -> Iní ľudia; platí pre všetkých používateľov }
    SetStatus('Krok 2/3: Certifikáty NCZI → počítač (všetci používatelia)…');
    rc := RunHelper('-Mode MachineCerts -CertDir "' + Dir + '" -LeafCert "{#LeafCert}" -RootCert "{#RootCert}"');
    if rc <> 0 then
      AddError('Import certifikátov do počítača zlyhal (kód ' + IntToStr(rc) + '). Log: ' + ExpandConstant('{commonappdata}\PZS-Instalator\pzs-instalator.log'));
  end
  else
  begin
    { ostatné -> prihlásený používateľ (aj keď setup beží pod iným admin účtom) }
    SetStatus('Krok 2/3: Certifikáty NCZI → prihlásený používateľ…');
    rc := RunHelper('-Mode UserCerts -CertDir "' + Dir + '" -LeafCert "{#LeafCert}" -RootCert "{#RootCert}"');
    if rc <> 0 then
      AddError('Import certifikátov do prihláseného používateľa zlyhal (kód ' + IntToStr(rc) + '). Log: ' + ExpandConstant('{commonappdata}\PZS-Instalator\pzs-instalator.log'));
  end;
end;

{ ---------------- Krok 3: PIN – reštart služby Smart Card ---------------- }
procedure RestartSmartCardService;
var
  rc: Integer;
begin
  SetStatus('Krok 3/3: Reštartujem službu Smart Card (SCardSvr)…');
  rc := RunHelper('-Mode SCard');
  if rc <> 0 then
    Warnings := Warnings + 'Nastavenie PIN je zapísané. Službu čítačky kariet sa nepodarilo reštartovať hneď, nastavenie sa prejaví po vytiahnutí karty alebo po reštarte PC.';
end;

{ po skončení zmazať certifikáty a skript, log nechať }
procedure Cleanup;
begin
  DelTree(ExpandConstant('{commonappdata}\PZS-Instalator\Certifikaty'), True, True, True);
  DeleteFile(ExpandConstant('{commonappdata}\PZS-Instalator\pzs-helper.ps1'));
end;

procedure CurStepChanged(CurStep: TSetupStep);
begin
  if CurStep = ssPostInstall then
  begin
    WizardForm.ProgressGauge.Style := npbstMarquee;
    if WizardIsTaskSelected('safenet') then InstallSafeNet;
    if WizardIsTaskSelected('certs') then ImportCerts;
    if WizardIsTaskSelected('pin') then RestartSmartCardService;
    Cleanup;
    WizardForm.ProgressGauge.Style := npbstNormal;
    if Errors <> '' then
      SuppressibleMsgBox('Inštalácia skončila s chybami:' + #13#10#13#10 + Errors, mbError, MB_OK, IDOK);
  end;
end;

{ Reštart PC sa nikdy neponúka ani nevykonáva – iba sa odporučí na poslednej stránke }
procedure CurPageChanged(CurPageID: Integer);
begin
  if (CurPageID = wpFinished) and NeedsRestart then
    WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 +
      'SafeNet odporúča reštart počítača. Nemusíte ho robiť hneď – reštartujte PC neskôr, keď sa vám to hodí.';
  if (CurPageID = wpFinished) and (Warnings <> '') then
    WizardForm.FinishedLabel.Caption := WizardForm.FinishedLabel.Caption + #13#10#13#10 + Warnings;
end;

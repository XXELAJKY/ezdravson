# Instalacia PZS: SafeNet Minidriver x64 + certifikaty NCZI + uprava opakovaneho vyziadania PIN
#  - Root certifikat (subject = issuer)  -> LocalMachine "Doveryhodne korenove CA - Podnik" (certutil -enterprise Root)  [admin]
#  - CA (intermediate) certifikaty       -> CurrentUser "Intermediate Certification Authorities" (CA)
#  - ostatne (koncove) certifikaty       -> CurrentUser "Other People" (AddressBook)
param([ValidateSet('All','Admin')][string]$Mode = 'All')

$ErrorActionPreference = 'Stop'
$Root    = Split-Path -Parent $MyInvocation.MyCommand.Path
$CertDir = Join-Path $Root 'Certifikaty'
$LogFile = Join-Path $env:TEMP ("install-pzs-{0}.log" -f $Mode)
try { Start-Transcript -Path $LogFile -Append | Out-Null } catch {}

function Get-CertFiles {
    Get-ChildItem -Path $CertDir -File | Where-Object { $_.Extension -in '.crt','.cer','.der','.pem' }
}
function Test-IsRoot($file) {
    $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 $file.FullName
    return ($c.Subject -eq $c.Issuer)
}
function Test-IsCA($file) {
    $c = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 $file.FullName
    $bc = $c.Extensions | Where-Object { $_ -is [System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension] }
    return ($bc -and $bc.CertificateAuthority)
}
function Invoke-Certutil([string[]]$a) {
    & certutil.exe @a | Out-Null
    if ($LASTEXITCODE -ne 0) { Write-Warning "certutil $($a -join ' ') skoncil s kodom $LASTEXITCODE" } else { Write-Host "   OK" }
}

if ($Mode -eq 'All') {
    # ---- 1) Certifikaty do aktualneho pouzivatela (bez admin prav, aby isli k prihlasenemu uzivatelovi) ----
    Write-Host "`n[1/2] Import certifikatov do aktualneho pouzivatela ($env:USERNAME)" -ForegroundColor Cyan
    foreach ($f in Get-CertFiles) {
        if (Test-IsRoot $f) { continue }
        $store = if (Test-IsCA $f) { 'CA' } else { 'AddressBook' }
        Write-Host " - $($f.Name) -> CurrentUser\$store"
        Invoke-Certutil @('-user','-f','-addstore',$store,$f.FullName)
    }

    # ---- 2) Spustit admin cast (UAC) ----
    Write-Host "`n[2/2] Spustam instalaciu SafeNet a Root certifikatu (potvrdte UAC okno)..." -ForegroundColor Cyan
    try {
        $p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -Wait -PassThru `
             -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"",'-Mode','Admin')
        $code = $p.ExitCode
    } catch { Write-Host "UAC bolo zamietnute - SafeNet a Root certifikat sa NEnainstalovali." -ForegroundColor Red; $code = 1223 }
    try { Stop-Transcript | Out-Null } catch {}
    if ($code -eq 0) { Write-Host "`nHOTOVO. Log: $LogFile" -ForegroundColor Green }
    elseif ($code -eq 3010) { Write-Host "`nHOTOVO - je potrebny RESTART pocitaca. Log: $LogFile" -ForegroundColor Yellow }
    else { Write-Host "`nCHYBA v admin casti (kod $code). Pozrite logy v $env:TEMP (install-pzs-*.log, safenet-install.log)" -ForegroundColor Red }
    exit $code
}

# ===================== Admin cast =====================
$rc = 0
try {
    # ---- SafeNet Minidriver x64 ----
    $arch = if ([Environment]::Is64BitOperatingSystem) { 'X64' } else { 'X32' }
    $msi  = Get-ChildItem -Path (Join-Path $Root "SafeNet-Minidriver R6 Post GA\MSI\$arch") -Filter '*.msi' | Select-Object -First 1
    if (-not $msi) { throw "Nenasiel som SafeNet MSI pre $arch" }
    Write-Host "`n - Instalujem $($msi.Name) ..." -ForegroundColor Cyan
    $msiLog = Join-Path $env:TEMP 'safenet-install.log'
    $p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList @('/i',"`"$($msi.FullName)`"",'/qn','/norestart','/l*v',"`"$msiLog`"")
    switch ($p.ExitCode) {
        0    { Write-Host "   SafeNet nainstalovany" }
        3010 { Write-Host "   SafeNet nainstalovany, treba restart"; $rc = 3010 }
        1638 { Write-Host "   SafeNet uz je nainstalovany (ina verzia)" }
        default { Write-Warning "   msiexec kod $($p.ExitCode), log: $msiLog"; $rc = $p.ExitCode }
    }

    # ---- Uprava opakovaneho vyziadania PIN (CardDisconnectPowerDownDelay = 28800 s) ----
    Write-Host " - Uprava opakovaneho vyziadania PIN (registry Calais)"
    $paths = @('HKLM:\Software\Microsoft\Cryptography\Calais')
    if ([Environment]::Is64BitOperatingSystem) { $paths += 'HKLM:\Software\Wow6432Node\Microsoft\Cryptography\Calais' }
    foreach ($k in $paths) {
        if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null }
        Set-ItemProperty -Path $k -Name 'CardDisconnectPowerDownDelay' -Value 28800 -Type DWord
        Write-Host "   $k = $((Get-ItemProperty $k).CardDisconnectPowerDownDelay)"
    }
    try { Restart-Service SCardSvr -Force; Write-Host "   Sluzba SCardSvr restartovana" } catch { Write-Warning "   SCardSvr sa nepodarilo restartovat: $_" }

    # ---- Root certifikat -> Enterprise Trusted Root ----
    foreach ($f in Get-CertFiles) {
        if (-not (Test-IsRoot $f)) { continue }
        Write-Host " - $($f.Name) -> Doveryhodne korenove CA (Podnik)"
        Invoke-Certutil @('-enterprise','-f','-addstore','Root',$f.FullName)
    }
} catch {
    Write-Host "CHYBA: $_" -ForegroundColor Red
    $rc = 1
}
try { Stop-Transcript | Out-Null } catch {}
Start-Sleep -Seconds 3
exit $rc

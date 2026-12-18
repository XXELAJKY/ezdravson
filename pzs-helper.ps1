# Pomocny skript instalatora PZS (spusta ho PZS-Instalator.exe s admin pravami)
#  -Mode UserCerts : importuje CA certifikaty do PRIHLASENEHO pouzivatela, aj ked setup bezi pod inym (admin) uctom
#  -Mode Import    : samotny import (bezi uz ako prihlaseny pouzivatel cez naplanovanu ulohu)
#  -Mode MachineCerts : importuje CA certifikaty do pocitaca (LocalMachine) pre vsetkych pouzivatelov
#  -Mode SCard     : restart sluzby Smart Card (SCardSvr) s cakanim a opakovanim
# Navratove kody: 0 = OK, 10 = varovanie (pozri log), ine = chyba
param(
  [ValidateSet('UserCerts','MachineCerts','Import','SCard')][string]$Mode,
  [string]$CertDir,
  [string]$LeafCert = 'services.infra.npz.sk.der',
  [string]$RootCert = 'NCZI_RootCA-1.crt',
  [string]$Log
)
function W($t) { $l = "{0:HH:mm:ss} {1}" -f (Get-Date), $t; if ($Log) { Add-Content -Path $Log -Value $l -Encoding UTF8 } }

function Import-Certs([switch]$Machine) {
  $rc = 0
  foreach ($f in Get-ChildItem -Path $CertDir -File) {
    if ($f.Name -ieq $RootCert) { continue }
    $store = if ($f.Name -ieq $LeafCert) { 'AddressBook' } else { 'CA' }
    if ($Machine) { $out = & certutil.exe -f -addstore $store $f.FullName 2>&1; $who = 'Pocitac' }
    else { $out = & certutil.exe -user -f -addstore $store $f.FullName 2>&1; $who = "$env:USERDOMAIN\$env:USERNAME" }
    if ($LASTEXITCODE -ne 0) { $rc = 1; W "CHYBA $($f.Name) -> $store : $($out | Select-Object -Last 1)" }
    else { W "OK $($f.Name) -> $who \ $store" }
  }
  return $rc
}

function Get-LoggedOnUser {
  # vlastnik explorer.exe v tej istej Windows relacii, v ktorej bezi setup
  # ("Spustit ako spravca" necha setup v relacii prihlaseneho pouzivatela)
  $sess = (Get-Process -Id $PID).SessionId
  $owners = Get-CimInstance Win32_Process -Filter "Name='explorer.exe'" | ForEach-Object {
    $o = Invoke-CimMethod -InputObject $_ -MethodName GetOwner
    if ($o.ReturnValue -eq 0) { [pscustomobject]@{ Id = "$($o.Domain)\$($o.User)"; Session = $_.SessionId } }
  }
  $m = @($owners | Where-Object { $_.Session -eq $sess })
  if ($m.Count -gt 0) { return $m[0].Id }
  return $null
}

switch ($Mode) {
  'Import' { exit (Import-Certs) }
  'MachineCerts' { W 'Import do pocitaca (LocalMachine)'; exit (Import-Certs -Machine) }

  'UserCerts' {
    $me = [Security.Principal.WindowsIdentity]::GetCurrent().Name
    $target = Get-LoggedOnUser
    W "Setup bezi ako: $me ; prihlaseny pouzivatel: $target"
    if (-not $target -or $target -ieq $me) { W 'Importujem priamo (ten isty ucet).'; exit (Import-Certs) }

    # import ako prihlaseny pouzivatel: jednorazova naplanovana uloha s interaktivnym prihlasenim (bez hesla)
    $task = 'PZS-Import-Certifikatov'
    $taskArgs = "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" -Mode Import -CertDir `"$CertDir`" -LeafCert `"$LeafCert`" -RootCert `"$RootCert`" -Log `"$Log`""
    try {
      $a = New-ScheduledTaskAction -Execute 'powershell.exe' -Argument $taskArgs
      $p = New-ScheduledTaskPrincipal -UserId $target -LogonType Interactive -RunLevel Limited
      Register-ScheduledTask -TaskName $task -Action $a -Principal $p -Force -ErrorAction Stop | Out-Null
      Start-ScheduledTask -TaskName $task -ErrorAction Stop
      $t0 = Get-Date
      Start-Sleep -Seconds 1
      while ((Get-ScheduledTask -TaskName $task).State -eq 'Running' -and ((Get-Date) - $t0).TotalSeconds -lt 90) { Start-Sleep -Milliseconds 500 }
      $res = (Get-ScheduledTaskInfo -TaskName $task).LastTaskResult
      W "Import u pouzivatela $target skoncil s kodom $res"
      Unregister-ScheduledTask -TaskName $task -Confirm:$false
      if ($res -eq 0) { exit 0 } else { exit 1 }
    } catch {
      W "CHYBA naplanovanej ulohy: $($_.Exception.Message)"
      try { Unregister-ScheduledTask -TaskName $task -Confirm:$false -ErrorAction SilentlyContinue } catch {}
      exit 2
    }
  }

  'SCard' {
    for ($i = 1; $i -le 2; $i++) {
      try {
        $svc = Get-Service SCardSvr -ErrorAction Stop
        W "Pokus $i : stav $($svc.Status), zavisle sluzby: $((Get-Service SCardSvr -DependentServices | ForEach-Object Name) -join ', ')"
        if ($svc.Status -ne 'Stopped') { Stop-Service SCardSvr -Force -ErrorAction Stop; $svc.WaitForStatus('Stopped', '00:00:20') }
        Start-Service SCardSvr -ErrorAction Stop; (Get-Service SCardSvr).WaitForStatus('Running', '00:00:20')
        W 'SCardSvr restartovana'; exit 0
      } catch { W "Pokus $i zlyhal: $($_.Exception.Message)"; Start-Sleep -Seconds 3 }
    }
    # sluzba je trigger-start: ak nebezi, Windows ju spusti sam pri dalsom pouziti karty
    try { Start-Service SCardSvr -ErrorAction SilentlyContinue } catch {}
    exit 10
  }
}

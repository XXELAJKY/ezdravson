# PZS instalator - okno s 3 krokmi: 1) SafeNet Minidriver x64, 2) certifikaty NCZI, 3) PIN
#  Krok 3: Uprava opakovaneho vyziadania PIN (CardDisconnectPowerDownDelay=28800, restart SCardSvr)
#  Krok 2: CA certifikaty -> CurrentUser\CA, koncove -> CurrentUser\AddressBook (bez admin prav)
#          Root (subject = issuer) -> Doveryhodne korenove CA - Podnik (certutil -enterprise, cez UAC)
param([ValidateSet('Gui','SafeNet','Root','Pin')][string]$Mode = 'Gui')

$Root    = Split-Path -Parent $MyInvocation.MyCommand.Path
$CertDir = Join-Path $Root 'Certifikaty'

function Get-CertFiles { Get-ChildItem -Path $CertDir -File | Where-Object { $_.Extension -in '.crt','.cer','.der','.pem' } }
function Get-Cert($f)  { New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 $f.FullName }
function Test-IsRoot($f) { $c = Get-Cert $f; $c.Subject -eq $c.Issuer }
function Test-IsCA($f) {
    $bc = (Get-Cert $f).Extensions | Where-Object { $_ -is [System.Security.Cryptography.X509Certificates.X509BasicConstraintsExtension] }
    [bool]($bc -and $bc.CertificateAuthority)
}

# ---------- Admin casti (spustane cez UAC z okna) ----------
if ($Mode -eq 'SafeNet') {
    $arch = if ([Environment]::Is64BitOperatingSystem) { 'X64' } else { 'X32' }
    $msi  = Get-ChildItem -Path (Join-Path $Root "SafeNet-Minidriver R6 Post GA\MSI\$arch") -Filter '*.msi' | Select-Object -First 1
    if (-not $msi) { exit 2 }
    $log = Join-Path $env:TEMP 'safenet-install.log'
    $p = Start-Process msiexec.exe -Wait -PassThru -ArgumentList @('/i',"`"$($msi.FullName)`"",'/qn','/norestart','/l*v',"`"$log`"")
    exit $p.ExitCode
}
if ($Mode -eq 'Pin') {
    $paths = @('HKLM:\Software\Microsoft\Cryptography\Calais')
    if ([Environment]::Is64BitOperatingSystem) { $paths += 'HKLM:\Software\Wow6432Node\Microsoft\Cryptography\Calais' }
    try {
        foreach ($k in $paths) {
            if (-not (Test-Path $k)) { New-Item -Path $k -Force | Out-Null }
            Set-ItemProperty -Path $k -Name 'CardDisconnectPowerDownDelay' -Value 28800 -Type DWord -ErrorAction Stop
        }
    } catch { exit 1 }
    try { Restart-Service SCardSvr -Force -ErrorAction Stop } catch { exit 2 }
    exit 0
}
if ($Mode -eq 'Root') {
    $rc = 0
    foreach ($f in Get-CertFiles) {
        if (Test-IsRoot $f) { & certutil.exe -enterprise -f -addstore Root $f.FullName | Out-Null; if ($LASTEXITCODE) { $rc = $LASTEXITCODE } }
    }
    exit $rc
}

# ---------- GUI ----------
Add-Type -AssemblyName System.Windows.Forms, System.Drawing
[System.Windows.Forms.Application]::EnableVisualStyles()

function Invoke-Elevated([string]$m) {
    try {
        $p = Start-Process -FilePath 'powershell.exe' -Verb RunAs -PassThru -WindowStyle Hidden `
             -ArgumentList @('-NoProfile','-ExecutionPolicy','Bypass','-File',"`"$PSCommandPath`"",'-Mode',$m)
        $null = $p.Handle
        while (-not $p.HasExited) { [System.Windows.Forms.Application]::DoEvents(); Start-Sleep -Milliseconds 150 }
        return $p.ExitCode
    } catch { return 1223 }   # UAC zamietnute
}
function Test-SafeNetInstalled {
    $keys = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*','HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    [bool](Get-ItemProperty $keys -ErrorAction SilentlyContinue | Where-Object { $_.DisplayName -like '*SafeNet*' })
}

$font  = New-Object System.Drawing.Font('Segoe UI', 10)
$bold  = New-Object System.Drawing.Font('Segoe UI', 11, [System.Drawing.FontStyle]::Bold)
$green = [System.Drawing.Color]::FromArgb(16,124,16)
$red   = [System.Drawing.Color]::FromArgb(196,43,28)

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Inštalácia PZS – eZdravie'
$form.ClientSize = New-Object System.Drawing.Size(520, 480)
$form.StartPosition = 'CenterScreen'; $form.FormBorderStyle = 'FixedDialog'; $form.MaximizeBox = $false
$form.Font = $font; $form.BackColor = [System.Drawing.Color]::White

$title = New-Object System.Windows.Forms.Label
$title.Text = 'Inštalácia v troch krokoch'; $title.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
$title.Location = (New-Object System.Drawing.Point(20, 15)); $title.AutoSize = $true; $form.Controls.Add($title)

function New-Step($y, $head, $desc, $btnText) {
    $h = New-Object System.Windows.Forms.Label; $h.Text = $head; $h.Font = $bold; $h.Location = (New-Object System.Drawing.Point(20, $y)); $h.AutoSize = $true
    $d = New-Object System.Windows.Forms.Label; $d.Text = $desc; $d.Location = (New-Object System.Drawing.Point(20, $($y+24))); $d.Size = (New-Object System.Drawing.Size(330, 40)); $d.ForeColor = [System.Drawing.Color]::DimGray
    $b = New-Object System.Windows.Forms.Button; $b.Text = $btnText; $b.Location = (New-Object System.Drawing.Point(370, $($y+8))); $b.Size = (New-Object System.Drawing.Size(130, 34))
    $s = New-Object System.Windows.Forms.Label; $s.Text = 'Čaká'; $s.Location = (New-Object System.Drawing.Point(370, $($y+46))); $s.Size = (New-Object System.Drawing.Size(140, 20)); $s.ForeColor = [System.Drawing.Color]::Gray
    $form.Controls.AddRange(@($h,$d,$b,$s))
    @{ Button = $b; Status = $s }
}
$step1 = New-Step 60  'Krok 1 – SafeNet (x64)' 'Ovládač pre čipovú kartu / token. Vyžaduje potvrdenie správcu (UAC).' 'Inštalovať'
$step2 = New-Step 140 'Krok 2 – Certifikáty' 'Certifikáty NCZI do používateľa, Root CA do dôveryhodných podnikových.' 'Inštalovať'
$step2.Button.Enabled = $false
$step3 = New-Step 220 'Krok 3 – Opakované vyžiadanie PIN' 'Karta ostane aktívna 8 hodín (registry Calais) a reštartuje sa služba Smart Card.' 'Nastaviť'

$logBox = New-Object System.Windows.Forms.TextBox
$logBox.Multiline = $true; $logBox.ReadOnly = $true; $logBox.ScrollBars = 'Vertical'
$logBox.Location = (New-Object System.Drawing.Point(20, 300)); $logBox.Size = (New-Object System.Drawing.Size(480, 125)); $logBox.Font = New-Object System.Drawing.Font('Segoe UI', 9)
$form.Controls.Add($logBox)

$close = New-Object System.Windows.Forms.Button; $close.Text = 'Zavrieť'; $close.Location = (New-Object System.Drawing.Point(400, 435)); $close.Size = (New-Object System.Drawing.Size(100, 32))
$close.Add_Click({ $form.Close() }); $form.Controls.Add($close)

function Write-Log($t) { $logBox.AppendText("$t`r`n"); [System.Windows.Forms.Application]::DoEvents() }
function Set-Status($step, $t, $color) { $step.Status.Text = $t; $step.Status.ForeColor = $color }

if (Test-SafeNetInstalled) {
    Set-Status $step1 '✔ Už nainštalovaný' $green; $step1.Button.Text = 'Preinštalovať'; $step2.Button.Enabled = $true
    Write-Log 'SafeNet je už nainštalovaný – môžete pokračovať krokom 2.'
}

$step1.Button.Add_Click({
    $step1.Button.Enabled = $false; Set-Status $step1 'Inštalujem…' ([System.Drawing.Color]::DarkOrange)
    Write-Log 'Krok 1: inštalujem SafeNet Minidriver (potvrďte UAC)…'
    $rc = Invoke-Elevated 'SafeNet'
    switch ($rc) {
        0     { Set-Status $step1 '✔ Hotovo' $green; Write-Log '  SafeNet nainštalovaný.' }
        3010  { Set-Status $step1 '✔ Hotovo (reštart)' $green; Write-Log '  SafeNet nainštalovaný – po dokončení reštartujte PC.' }
        1638  { Set-Status $step1 '✔ Už nainštalovaný' $green; Write-Log '  SafeNet už je nainštalovaný (iná verzia).' }
        1223  { Set-Status $step1 '✖ Zrušené' $red; Write-Log '  UAC bolo zamietnuté.' }
        default { Set-Status $step1 "✖ Chyba $rc" $red; Write-Log "  Chyba msiexec $rc – log: $env:TEMP\safenet-install.log" }
    }
    $step1.Button.Enabled = $true
    if ($rc -in 0,3010,1638) { $step2.Button.Enabled = $true; $step2.Button.Focus() }
})

$step2.Button.Add_Click({
    $step2.Button.Enabled = $false; Set-Status $step2 'Importujem…' ([System.Drawing.Color]::DarkOrange)
    Write-Log 'Krok 2: certifikáty do používateľa…'
    $ok = $true
    foreach ($f in Get-CertFiles) {
        try { if (Test-IsRoot $f) { continue }; $store = if (Test-IsCA $f) { 'CA' } else { 'AddressBook' } }
        catch { Write-Log "  ✖ $($f.Name): nedá sa načítať"; $ok = $false; continue }
        & certutil.exe -user -f -addstore $store $f.FullName | Out-Null
        if ($LASTEXITCODE) { $ok = $false; Write-Log "  ✖ $($f.Name) (kód $LASTEXITCODE)" } else { Write-Log "  ✔ $($f.Name) → $store" }
    }
    Write-Log 'Krok 2: Root CA do dôveryhodných podnikových (potvrďte UAC)…'
    $rc = Invoke-Elevated 'Root'
    if ($rc -eq 0) { Write-Log '  ✔ Root CA pridaný.' } elseif ($rc -eq 1223) { Write-Log '  ✖ UAC zamietnuté – Root CA nepridaný.'; $ok = $false } else { Write-Log "  ✖ certutil kód $rc"; $ok = $false }
    if ($ok) { Set-Status $step2 '✔ Hotovo' $green; Write-Log 'Všetko hotové.' } else { Set-Status $step2 '✖ S chybami' $red }
    $step2.Button.Enabled = $true
})

$step3.Button.Add_Click({
    $step3.Button.Enabled = $false; Set-Status $step3 'Nastavujem…' ([System.Drawing.Color]::DarkOrange)
    Write-Log 'Krok 3: CardDisconnectPowerDownDelay = 28800 (potvrďte UAC)…'
    $rc = Invoke-Elevated 'Pin'
    switch ($rc) {
        0     { Set-Status $step3 '✔ Hotovo' $green; Write-Log '  ✔ Registry nastavené, služba Smart Card reštartovaná.' }
        2     { Set-Status $step3 '✔ Hotovo (reštart PC)' $green; Write-Log '  Registry nastavené, službu SCardSvr sa nepodarilo reštartovať – reštartujte PC.' }
        1223  { Set-Status $step3 '✖ Zrušené' $red; Write-Log '  UAC bolo zamietnuté.' }
        default { Set-Status $step3 "✖ Chyba $rc" $red; Write-Log "  Nepodarilo sa zapísať registry (kód $rc)." }
    }
    $step3.Button.Enabled = $true
})

[void]$form.ShowDialog()

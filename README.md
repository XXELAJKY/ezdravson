# Inštalátor PZS (eZdravie)

Inno Setup sprievodca v troch krokoch:

1. **SafeNet Minidriver x64 10.8 R6** – tichá inštalácia MSI
2. **Certifikáty NCZI**
   - `NCZI_RootCA-1.crt` → Dôveryhodné koreňové CA – Podnik (`certutil -enterprise -addstore Root`)
   - `services.infra.npz.sk.der` → Aktuálny používateľ \ Iní ľudia
   - ostatné CA → Aktuálny používateľ \ Sprostredkujúce CA (spúšťa sa ako prihlásený používateľ)
3. **Úprava opakovaného vyžiadania PIN**
   - `HKLM\Software\Microsoft\Cryptography\Calais` a `...\Wow6432Node\...\Calais`: `CardDisconnectPowerDownDelay` = `28800` (DWORD)
   - potom reštart služby `SCardSvr`
   - pozor: kľúč nie je dokumentovaný Microsoftom

## Súbory

| Súbor | Čo to je |
|---|---|
| `PZS-Instalator.iss` | Inno Setup 7 skript (grafický wizard) |
| `INSTALUJ.cmd` + `PZS-Instalator.ps1` | jednoduché okno v PowerShelli (bez kompilácie) |
| `INSTALUJ-bez-okna.cmd` + `install-pzs.ps1` | to isté bez okna, výpis v konzole |
| `Certifikaty/` | certifikáty NCZI |
| `Grafika/` | ikona a obrázky sprievodcu (eZdravie, 100–200 % DPI) |

## Pred kompiláciou

MSI od SafeNet nie je v repe (licencia výrobcu, repo je verejné). Skopíruj ho sem:

```
SafeNet-Minidriver R6 Post GA\MSI\X64\SafeNet-Minidriver-x64-10.8-R6.msi
```

Potom otvor `PZS-Instalator.iss` v Inno Setup 7 a skompiluj. Výsledok bude v `Output\PZS-Instalator-RRRR-MM-DD.exe` (dátum zostavenia je aj v sprievodcovi a vo vlastnostiach .exe).
Ak nemáš `Languages\Slovak.isl`, skript použije češtinu.

## Automatické aktualizácie

Sprievodca po kliknutí na **Ďalej** na úvodnej stránke stiahne malý súbor
`latest.txt` z vydania `latest-build` tohto repozitára:

```
https://github.com/XXELAJKY/ezdravson/releases/download/latest-build/latest.txt
```

Ak je tam novšia verzia (číslo `RRRRMMDDHHMM`), ponúkne jej stiahnutie, overí SHA-256,
spustí novú verziu a sám sa zatvorí. Bez internetu alebo pri chybe pokračuje so svojou verziou
(chyba je len v logu). Kontrolu vypne parameter `/NOUPDATE`; v tichom režime sa nekontroluje.

`latest.txt` vyzerá takto:

```
version=202612211830
date=21.12.2026 18:30
file=PZS-Instalator.exe
sha256=…
```

Vydanie robí workflow **Vydanie inštalátora** (`.github/workflows/vydanie.yml`), spúšťa sa
**len ručne** (Actions → Vydanie inštalátora → Run workflow). Zostaví `.exe`, `.zip` a `latest.txt`
a nahradí nimi vydanie `latest-build`. SafeNet MSI si stiahne z oficiálneho balíka `install_PZS.zip`
na stránke NCZI (odkaz hľadá na stránke, takže zvládne aj novšiu verziu balíka). Nepovinný secret
`SAFENET_MSI_URL` slúži ako náhradná priama adresa MSI.

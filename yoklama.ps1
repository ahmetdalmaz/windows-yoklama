# GitHub'in Windows makinesi Jarvis okuluna uygun mu? (yoklama; Jarvis kodu icermez)
# Yalnizca GITHUB_ACTIONS ortaminda pencere acar ve yazi yazar; baska yerde salt okuma yapar.
param([string]$Cikti = "rapor")
$ErrorActionPreference = "Continue"
New-Item -ItemType Directory -Force $Cikti | Out-Null
$ci = [bool]$env:GITHUB_ACTIONS
$r = [ordered]@{}
function Adim($ad, [scriptblock]$is) { try { $r[$ad] = & $is } catch { $r[$ad] = "HATA: $($_.Exception.Message)" } }

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing

Adim "isletim_sistemi" { $o = Get-CimInstance Win32_OperatingSystem; "$($o.Caption) | surum $($o.Version) | $($env:PROCESSOR_ARCHITECTURE)" }
Adim "oturum" { "kimlik=$([Diagnostics.Process]::GetCurrentProcess().SessionId) etkilesimli=$([Environment]::UserInteractive) ad=$($env:SESSIONNAME) kullanici=$($env:USERNAME)" }
Adim "ekran" { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; "$($b.Width)x$($b.Height)" }
Adim "bellek_cekirdek" { $c = Get-CimInstance Win32_ComputerSystem; "$([math]::Round($c.TotalPhysicalMemory/1GB,1)) GB, $($c.NumberOfLogicalProcessors) cekirdek" }
Adim "paketler" { (Get-AppxPackage | Where-Object { $_.Name -match "Notepad|Calculator|Paint|ScreenSketch|WindowsAlarms|immersivecontrolpanel|WindowsTerminal" } | ForEach-Object { "$($_.Name) $($_.Version)" }) -join "; " }
Adim "komutlar" { (@("notepad", "calc", "mspaint", "chrome", "msedge", "python", "wt", "taskmgr") | ForEach-Object { $k = Get-Command $_ -ErrorAction SilentlyContinue; "$_=" + $(if ($k) { "var" } else { "yok" }) }) -join " " }
Adim "chrome_yolu" { @("$env:ProgramFiles\Google\Chrome\Application\chrome.exe", "${env:ProgramFiles(x86)}\Google\Chrome\Application\chrome.exe") | Where-Object { Test-Path $_ } }
Adim "tema" { (Get-ItemProperty "HKCU:\Software\Microsoft\Windows\CurrentVersion\Themes\Personalize" -ErrorAction Stop).AppsUseLightTheme }
Adim "gece_isigi_kaydi" { $d = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.bluelightreduction.bluelightreductionstate\windows.data.bluelightreduction.bluelightreductionstate' -ErrorAction Stop).Data; "uzunluk=$($d.Length) bayt18=$($d[18])" }
Adim "internet" { (Invoke-WebRequest "https://example.com" -UseBasicParsing -TimeoutSec 20).StatusCode }

function Pencereler { [Windows.Automation.AutomationElement]::RootElement.FindAll([Windows.Automation.TreeScope]::Children, [Windows.Automation.Condition]::TrueCondition) | ForEach-Object { "$($_.Current.Name) [$($_.Current.ClassName)]" } }
function Dokum($baslikDeseni, $en = 60) {
    $kok = [Windows.Automation.AutomationElement]::RootElement.FindAll([Windows.Automation.TreeScope]::Children, [Windows.Automation.Condition]::TrueCondition) | Where-Object { $_.Current.Name -match $baslikDeseni } | Select-Object -First 1
    if (-not $kok) { return "pencere bulunamadi: $baslikDeseni" }
    $hepsi = $kok.FindAll([Windows.Automation.TreeScope]::Descendants, [Windows.Automation.Condition]::TrueCondition)
    $satir = @("oge sayisi=$($hepsi.Count)")
    $hepsi | Select-Object -First $en | ForEach-Object { $satir += "$($_.Current.ControlType.ProgrammaticName -replace 'ControlType\.','') | $($_.Current.Name)" }
    $satir
}
function Goruntu($ad) {
    $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds
    $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height
    $g = [Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size)
    $yol = Join-Path $Cikti "$ad.png"; $bmp.Save($yol); $g.Dispose(); $bmp.Dispose()
    "kaydedildi $yol ($((Get-Item $yol).Length) bayt)"
}

Adim "acik_pencereler" { Pencereler }
if ($ci) {
    Adim "goruntu_bos" { Goruntu "1_masaustu" }
    Adim "notepad_baslat" { Start-Process notepad; Start-Sleep 5; (Get-Process notepad -ErrorAction Stop | ForEach-Object { "pid=$($_.Id) baslik=$($_.MainWindowTitle)" }) -join "; " }
    Adim "notepad_ogeler" { Dokum "Not Defteri|Notepad|Ads.z|Untitled" }
    Adim "notepad_yaz" { [Windows.Forms.SendKeys]::SendWait("merhaba jarvis"); Start-Sleep 2; (Get-Process notepad | ForEach-Object { $_.MainWindowTitle }) -join "; " }
    Adim "notepad_ogeler_sonra" { Dokum "Not Defteri|Notepad|Ads.z|Untitled|merhaba" 25 }
    Adim "goruntu_notepad" { Goruntu "2_notepad" }
    Adim "ayarlar_gece_isigi" { Start-Process "ms-settings:nightlight"; Start-Sleep 8; (Get-Process SystemSettings -ErrorAction Stop | ForEach-Object { "pid=$($_.Id) baslik=$($_.MainWindowTitle)" }) -join "; " }
    Adim "ayarlar_ogeler" { Dokum "Ayarlar|Settings" 80 }
    Adim "goruntu_ayarlar" { Goruntu "3_ayarlar" }
    Adim "hesap_makinesi" { Start-Process calc; Start-Sleep 6; (Get-Process | Where-Object { $_.Name -match "Calculator|calc|win32calc" } | ForEach-Object { "$($_.Name) baslik=$($_.MainWindowTitle)" }) -join "; " }
    Adim "hesap_ogeler" { Dokum "Hesap Makinesi|Calculator" 40 }
    Adim "goruntu_hesap" { Goruntu "4_hesap" }
    Adim "pencereler_son" { Pencereler }
} else {
    $r["not"] = "GITHUB_ACTIONS degil: pencere acilmadi, yazi yazilmadi (yalniz salt okuma adimlari)"
}
$r | ConvertTo-Json -Depth 4 | Out-File (Join-Path $Cikti "rapor.json") -Encoding utf8
$r.GetEnumerator() | ForEach-Object { "=== $($_.Key)"; $_.Value }

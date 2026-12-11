# Ikinci tur: kurulum sayfasini kapat, yeni Not Defteri, gercek tus/fare, cozunurluk, Turkce arayuz.
# Yalnizca GITHUB_ACTIONS ortaminda calisir.
param([string]$Cikti = "rapor")
$ErrorActionPreference = "Continue"
if (-not $env:GITHUB_ACTIONS) { "GITHUB_ACTIONS degil; cikiliyor."; exit 0 }
New-Item -ItemType Directory -Force $Cikti | Out-Null
$r = [ordered]@{}
function Adim($ad, [scriptblock]$is) { try { $r[$ad] = & $is } catch { $r[$ad] = "HATA: $($_.Exception.Message)" }; "=== $ad"; $r[$ad] }

Add-Type -AssemblyName UIAutomationClient, UIAutomationTypes, System.Windows.Forms, System.Drawing
Add-Type @"
using System; using System.Runtime.InteropServices;
public static class Y2 {
  [DllImport("user32.dll")] public static extern bool SetForegroundWindow(IntPtr h);
  [DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr h, int c);
  [DllImport("user32.dll")] public static extern IntPtr GetForegroundWindow();
  [DllImport("user32.dll")] public static extern bool SetCursorPos(int x, int y);
  [DllImport("user32.dll")] public static extern void mouse_event(uint f, uint x, uint y, uint d, UIntPtr e);
  [DllImport("user32.dll")] public static extern void keybd_event(byte k, byte s, uint f, UIntPtr e);
  [StructLayout(LayoutKind.Sequential, CharSet=CharSet.Ansi)]
  public struct DEVMODE { [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string dmDeviceName; public short dmSpecVersion, dmDriverVersion, dmSize, dmDriverExtra; public int dmFields; public int dmPositionX, dmPositionY, dmDisplayOrientation, dmDisplayFixedOutput; public short dmColor, dmDuplex, dmYResolution, dmTTOption, dmCollate; [MarshalAs(UnmanagedType.ByValTStr,SizeConst=32)] public string dmFormName; public short dmLogPixels; public int dmBitsPerPel, dmPelsWidth, dmPelsHeight, dmDisplayFlags, dmDisplayFrequency, dmICMMethod, dmICMIntent, dmMediaType, dmDitherType, dmReserved1, dmReserved2, dmPanningWidth, dmPanningHeight; }
  [DllImport("user32.dll")] public static extern bool EnumDisplaySettingsA(string d, int n, ref DEVMODE m);
  [DllImport("user32.dll")] public static extern int ChangeDisplaySettingsA(ref DEVMODE m, int f);
  public static int Coz(int w, int h) { DEVMODE m = new DEVMODE(); m.dmSize = (short)Marshal.SizeOf(typeof(DEVMODE)); EnumDisplaySettingsA(null, -1, ref m); m.dmPelsWidth = w; m.dmPelsHeight = h; m.dmFields = 0x80000 | 0x100000; return ChangeDisplaySettingsA(ref m, 0); }
}
"@
$AE = [Windows.Automation.AutomationElement]; $TS = [Windows.Automation.TreeScope]; $TC = [Windows.Automation.Condition]::TrueCondition
function Ust { $AE::RootElement.FindAll($TS::Children, $TC) }
function Pencereler { Ust | ForEach-Object { "$($_.Current.Name) [$($_.Current.ClassName)] pid=$($_.Current.ProcessId) $((Get-Process -Id $_.Current.ProcessId -ErrorAction SilentlyContinue).Name)" } }
function Bul($desen) { Ust | Where-Object { $_.Current.Name -match $desen } | Select-Object -First 1 }
function One($el) { $h = [IntPtr]$el.Current.NativeWindowHandle; [Y2]::keybd_event(0x12,0,0,[UIntPtr]::Zero); [Y2]::keybd_event(0x12,0,2,[UIntPtr]::Zero); [void][Y2]::ShowWindow($h, 9); $ok = [Y2]::SetForegroundWindow($h); Start-Sleep -Milliseconds 800; "one_alindi=$ok on_pencere_ayni=$([Y2]::GetForegroundWindow() -eq $h)" }
function Dokum($desen, $en = 60) { $k = Bul $desen; if (-not $k) { return "pencere bulunamadi: $desen" }; $h = $k.FindAll($TS::Descendants, $TC); $s = @("oge sayisi=$($h.Count)"); $h | Select-Object -First $en | ForEach-Object { $s += "$($_.Current.ControlType.ProgrammaticName -replace 'ControlType\.','') | $($_.Current.Name)" }; $s }
function Oge($desen, $adDeseni) { $k = Bul $desen; if (-not $k) { return $null }; $k.FindAll($TS::Descendants, $TC) | Where-Object { $_.Current.Name -match $adDeseni } | Select-Object -First 1 }
function Tikla($el) { $b = $el.Current.BoundingRectangle; $x = [int]($b.X + $b.Width/2); $y = [int]($b.Y + $b.Height/2); [void][Y2]::SetCursorPos($x, $y); Start-Sleep -Milliseconds 200; [Y2]::mouse_event(2,0,0,0,[UIntPtr]::Zero); [Y2]::mouse_event(4,0,0,0,[UIntPtr]::Zero); Start-Sleep -Milliseconds 500; "tiklandi $x,$y" }
function Goruntu($ad) { $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $bmp = New-Object Drawing.Bitmap $b.Width, $b.Height; $g = [Drawing.Graphics]::FromImage($bmp); $g.CopyFromScreen($b.Location, [Drawing.Point]::Empty, $b.Size); $yol = Join-Path $Cikti "$ad.png"; $bmp.Save($yol); $g.Dispose(); $bmp.Dispose(); "kaydedildi $ad ($($b.Width)x$($b.Height), $((Get-Item $yol).Length) bayt)" }
function HesapGosterge { $o = Oge "Calculator|Hesap Makinesi" "^(Display is|G.r.nt.lenen|Ekran)"; if ($o) { $o.Current.Name } else { "gosterge ogesi yok" } }

Adim "pencereler_bas" { Pencereler }
Adim "kurulum_sayfasi_kapat" {
    $s = @()
    Ust | Where-Object { $_.Current.ClassName -match "Shell_OOBEProxy" -or $_.Current.Name -match "^System Properties$|^Microsoft account$" } | ForEach-Object {
        $p = Get-Process -Id $_.Current.ProcessId -ErrorAction SilentlyContinue
        $s += "bulundu: $($_.Current.Name) [$($_.Current.ClassName)] surec=$($p.Name)"
        if ($p -and $p.Name -notmatch "^(explorer|csrss|winlogon|dwm|svchost|System)$") { Stop-Process -Id $p.Id -Force -ErrorAction SilentlyContinue; $s += "sonlandirildi: $($p.Name)" } else { $s += "dokunulmadi: $($p.Name)" }
    }
    Get-Process | Where-Object { $_.Name -match "CloudExperienceHost|WWAHost|UserOOBEBroker|SystemPropertiesComputerName" } | ForEach-Object { $s += "ek surec sonlandirildi: $($_.Name)"; Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue }
    Start-Sleep 4; $s
}
Adim "pencereler_kapatma_sonrasi" { Pencereler }
Adim "goruntu_1" { Goruntu "1_kapatma_sonrasi" }

Adim "cozunurluk" { $s = @(); foreach ($c in @(@(1920,1080), @(1600,900), @(1280,800))) { $k = [Y2]::Coz($c[0], $c[1]); Start-Sleep 2; $b = [Windows.Forms.Screen]::PrimaryScreen.Bounds; $s += "istek=$($c[0])x$($c[1]) kod=$k simdi=$($b.Width)x$($b.Height)"; if ($k -eq 0) { break } }; $s }

Adim "yeni_notepad_baslat" { Start-Process "shell:AppsFolder\Microsoft.WindowsNotepad_8wekyb3d8bbwe!App"; Start-Sleep 7; (Get-Process | Where-Object { $_.Name -match "^notepad$" } | ForEach-Object { "$($_.Name) pid=$($_.Id) baslik=$($_.MainWindowTitle) yol=$($_.Path)" }) -join "; " }
Adim "notepad_one" { One (Bul "Notepad|Not Defteri") }
Adim "notepad_yaz" { [Windows.Forms.SendKeys]::SendWait("merhaba jarvis 123"); Start-Sleep 2; (Bul "Notepad|Not Defteri").Current.Name }
Adim "notepad_metin" { $d = (Bul "Notepad|Not Defteri").FindAll($TS::Descendants, $TC) | Where-Object { $_.Current.ControlType -eq [Windows.Automation.ControlType]::Document -or $_.Current.ControlType -eq [Windows.Automation.ControlType]::Edit } | Select-Object -First 1; $p = $null; if ($d.TryGetCurrentPattern([Windows.Automation.TextPattern]::Pattern, [ref]$p)) { "metin=[" + $p.DocumentRange.GetText(200) + "]" } else { "TextPattern yok; ad=$($d.Current.Name)" } }
Adim "notepad_ogeler" { Dokum "Notepad|Not Defteri" 40 }
Adim "goruntu_2" { Goruntu "2_notepad" }

Adim "hesap_baslat" { Start-Process calc; Start-Sleep 7; (Get-Process | Where-Object { $_.Name -match "Calculator" } | ForEach-Object { $_.Name }) -join "; " }
Adim "hesap_one" { One (Bul "Calculator|Hesap Makinesi") }
Adim "hesap_fare" { $s = @(); foreach ($a in @("^Seven$", "^Plus$", "^Five$", "^Equals$")) { $o = Oge "Calculator|Hesap Makinesi" $a; if ($o) { $s += "$a " + (Tikla $o) } else { $s += "$a bulunamadi" } }; $s += HesapGosterge; $s }
Adim "goruntu_3" { Goruntu "3_hesap" }

Adim "gece_isigi_ac" { Start-Process "ms-settings:nightlight"; Start-Sleep 9; $s = @(One (Bul "^Settings$|^Ayarlar$")); $o = Oge "^Settings$|^Ayarlar$" "^(Turn on now|Turn off now)$"; if ($o) { $s += "once=$($o.Current.Name)"; $s += Tikla $o; Start-Sleep 2; $o2 = Oge "^Settings$|^Ayarlar$" "^(Turn on now|Turn off now)$"; $s += "sonra=$($o2.Current.Name)" } else { $s += "dugme yok" }; $d = (Get-ItemProperty 'HKCU:\Software\Microsoft\Windows\CurrentVersion\CloudStore\Store\DefaultAccount\Current\default$windows.data.bluelightreduction.bluelightreductionstate\windows.data.bluelightreduction.bluelightreductionstate' -ErrorAction SilentlyContinue).Data; $s += "kayit uzunluk=$($d.Length) bayt18=$($d[18])"; $s }
Adim "goruntu_4" { Goruntu "4_gece_isigi" }

Adim "chrome" { Start-Process "$env:ProgramFiles\Google\Chrome\Application\chrome.exe" "--no-first-run --no-default-browser-check https://example.com"; Start-Sleep 10; (Ust | Where-Object { $_.Current.ClassName -match "Chrome_WidgetWin" } | ForEach-Object { $_.Current.Name }) -join "; " }
Adim "goruntu_5" { Goruntu "5_chrome" }

Adim "dil_mevcut" { "ui=$((Get-UICulture).Name) liste=$((Get-WinUserLanguageList | ForEach-Object { $_.LanguageTag }) -join ',') kurulu=$((Get-InstalledLanguage -ErrorAction SilentlyContinue | ForEach-Object { $_.LanguageId }) -join ',')" }
Adim "dil_kur_tr" { $t = Get-Date; $c = Install-Language tr-TR -ErrorAction Stop | Out-String; "sure_sn=$([int]((Get-Date) - $t).TotalSeconds) $c" }
Adim "dil_ayarla" { Set-WinUserLanguageList tr-TR, en-US -Force -WarningAction SilentlyContinue; Set-WinUILanguageOverride tr-TR; Set-Culture tr-TR; "liste=$((Get-WinUserLanguageList | ForEach-Object { $_.LanguageTag }) -join ',') override=$((Get-WinUILanguageOverride).Name)" }
Adim "dil_sonrasi_uygulamalar" { Get-Process | Where-Object { $_.Name -match "CalculatorApp|SystemSettings|^notepad$" } | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep 3; Start-Process calc; Start-Process "ms-settings:nightlight"; Start-Process "shell:AppsFolder\Microsoft.WindowsNotepad_8wekyb3d8bbwe!App"; Start-Sleep 12; Pencereler }
Adim "dil_sonrasi_ayarlar_ogeler" { Dokum "^Settings$|^Ayarlar$" 70 }
Adim "dil_sonrasi_hesap_ogeler" { Dokum "Calculator|Hesap Makinesi" 25 }
Adim "dil_sonrasi_notepad_ogeler" { Dokum "Notepad|Not Defteri" 30 }
Adim "goruntu_6" { Goruntu "6_dil_sonrasi" }
$r | ConvertTo-Json -Depth 4 | Out-File (Join-Path $Cikti "rapor.json") -Encoding utf8

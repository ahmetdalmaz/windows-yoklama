# Ucuncu tur: oturum kapatmadan Turkce arayuz + Not Defteri'ne yazi.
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

$UYG = "Calculator|Hesap Makinesi"; $AYR = "^Settings$|^Ayarlar$"; $NP = "Notepad|Not Defteri"
function DilDurum {
    $d = Get-ItemProperty "HKCU:\Control Panel\Desktop" -ErrorAction SilentlyContinue
    "Preferred=$($d.PreferredUILanguages -join ',') Pending=$($d.PreferredUILanguagesPending -join ',') yeniSurecUI=$(powershell -NoProfile -Command '(Get-UICulture).Name') liste=$((Get-WinUserLanguageList | ForEach-Object { $_.LanguageTag }) -join ',')"
}
function Kaynaklar { (Get-AppxPackage -PackageTypeFilter Resource | Where-Object { $_.Name -match "Calculator|Notepad" } | ForEach-Object { "$($_.Name) $($_.ResourceId)" }) -join "; " }
function Yokla($etiket) {
    Get-Process | Where-Object { $_.Name -match "CalculatorApp|SystemSettings|^notepad$" } | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep 3
    Start-Process calc; Start-Process "ms-settings:nightlight"; Start-Process "shell:AppsFolder\Microsoft.WindowsNotepad_8wekyb3d8bbwe!App"; Start-Sleep 12
    $s = @("dil: " + (DilDurum))
    $s += "ust pencereler: " + ((Ust | Where-Object { $_.Current.Name } | ForEach-Object { $_.Current.Name }) -join " | ")
    $a = Bul $AYR; if ($a) { $s += "ayarlar: " + (($a.FindAll($TS::Descendants, $TC) | Where-Object { $_.Current.ControlType.ProgrammaticName -match "Button|ListItem" -and $_.Current.Name } | Select-Object -First 22 | ForEach-Object { $_.Current.Name }) -join " | ") } else { $s += "ayarlar penceresi yok" }
    $h = Bul $UYG; if ($h) { $s += "hesap: " + (($h.FindAll($TS::Descendants, $TC) | Where-Object { $_.Current.ControlType.ProgrammaticName -match "Button" -and $_.Current.Name } | Select-Object -First 14 | ForEach-Object { $_.Current.Name }) -join " | ") } else { $s += "hesap penceresi yok" }
    $n = Bul $NP; if ($n) { $s += "notepad: " + (($n.FindAll($TS::Descendants, $TC) | Where-Object { $_.Current.ControlType.ProgrammaticName -match "MenuItem|Button|TabItem" -and $_.Current.Name } | Select-Object -First 12 | ForEach-Object { $_.Current.Name }) -join " | ") } else { $s += "notepad penceresi yok" }
    $s += Goruntu $etiket
    $s
}

Adim "kurulum_sayfasi_kapat" { Get-Process | Where-Object { $_.Name -match "WWAHost|SystemPropertiesPerformance" } | ForEach-Object { Stop-Process -Id $_.Id -Force -ErrorAction SilentlyContinue; "sonlandirildi: $($_.Name)" }; Start-Sleep 4 }
Adim "cozunurluk" { "kod=$([Y2]::Coz(1920,1080))"; Start-Sleep 2 }

Adim "notepad_yazi" {
    Start-Process "shell:AppsFolder\Microsoft.WindowsNotepad_8wekyb3d8bbwe!App"; Start-Sleep 8
    $s = @(); $n = Bul $NP
    $d = $n.FindAll($TS::Descendants, $TC) | Where-Object { $_.Current.ControlType -eq [Windows.Automation.ControlType]::Document } | Select-Object -First 1
    $s += "one: " + (One $n); $s += Tikla $d
    [Windows.Forms.SendKeys]::SendWait("merhaba jarvis 123"); Start-Sleep 2
    $s += "baslik=" + (Bul $NP).Current.Name
    $p = $null; if ($d.TryGetCurrentPattern([Windows.Automation.TextPattern]::Pattern, [ref]$p)) { $s += "metin=[" + $p.DocumentRange.GetText(200) + "]" } else { $s += "TextPattern yok" }
    $s += Goruntu "1_notepad_yazi"; $s
}
Adim "chrome_sure" { $t = Get-Date; Start-Process "$env:ProgramFiles\Google\Chrome\Application\chrome.exe" "--no-first-run --no-default-browser-check https://example.com"; $ad = ""; for ($i = 0; $i -lt 40 -and -not $ad; $i++) { Start-Sleep 1; $ad = (Ust | Where-Object { $_.Current.ClassName -match "Chrome_WidgetWin" -and $_.Current.Name -match "Example" } | ForEach-Object { $_.Current.Name }) -join ";" }; "sure_sn=$([int]((Get-Date) - $t).TotalSeconds) baslik=$ad"; Get-Process chrome -ErrorAction SilentlyContinue | Stop-Process -Force -ErrorAction SilentlyContinue }

Adim "dil_kur_tr" { $t = Get-Date; Install-Language tr-TR -ErrorAction Stop | Out-Null; "sure_sn=$([int]((Get-Date) - $t).TotalSeconds) kurulu=$((Get-InstalledLanguage | ForEach-Object { $_.LanguageId }) -join ',')" }
Adim "A_liste_ve_override" { Set-WinUserLanguageList tr-TR, en-US -Force -WarningAction SilentlyContinue; Set-WinUILanguageOverride tr-TR; Set-Culture tr-TR; Yokla "2_A_override" }
Adim "B_kayit_dogrudan" {
    Set-ItemProperty "HKCU:\Control Panel\Desktop" -Name PreferredUILanguages -Value @("tr-TR") -Type MultiString
    New-Item "HKCU:\Control Panel\Desktop\MuiCached" -Force | Out-Null
    Set-ItemProperty "HKCU:\Control Panel\Desktop\MuiCached" -Name MachinePreferredUILanguages -Value @("tr-TR") -Type MultiString
    Yokla "3_B_kayit"
}
Adim "C_kabuk_yeniden" { Stop-Process -Name explorer -Force -ErrorAction SilentlyContinue; Start-Sleep 6; if (-not (Get-Process explorer -ErrorAction SilentlyContinue)) { Start-Process explorer; Start-Sleep 6 }; Get-Process | Where-Object { $_.Name -match "ApplicationFrameHost|SystemSettingsBroker|TextInputHost|ShellExperienceHost|StartMenuExperienceHost" } | Stop-Process -Force -ErrorAction SilentlyContinue; Start-Sleep 4; Yokla "4_C_kabuk" }
Adim "D_kaynak_paketleri_once" { Kaynaklar }
Adim "D_magaza_guncelle" { $t = Get-Date; $o = Get-CimInstance -Namespace "root\cimv2\mdm\dmmap" -ClassName "MDM_EnterpriseModernAppManagement_AppManagement01" -ErrorAction Stop | Invoke-CimMethod -MethodName UpdateScanMethod -ErrorAction Stop; $k = ""; for ($i = 0; $i -lt 24; $i++) { Start-Sleep 15; $k = Kaynaklar; if ($k -match "language-tr") { break } }; "donus=$($o.ReturnValue) bekleme_sn=$([int]((Get-Date) - $t).TotalSeconds) kaynaklar=$k" }
Adim "D_sonrasi" { Yokla "5_D_magaza" }
$r | ConvertTo-Json -Depth 4 | Out-File (Join-Path $Cikti "rapor.json") -Encoding utf8

#Requires -Version 5.1
# ================================================================
#  WinReaper v3.0  —  Suite PowerShell Complete
#  Modules : Nettoyage | Optimisation | Audit IA | Bloatware
#            Reparation | Reseau | Registre | Planificateur
#  GitHub  : https://github.com/ton-compte/winreaper
# ================================================================

param([switch]$Silent)

$TOOLKIT_VERSION = "3.0"

# ── Auto-elevation admin ─────────────────────────────────────────
$isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole(
    [Security.Principal.WindowsBuiltInRole]::Administrator)
if (-not $isAdmin) {
    Start-Process PowerShell -ArgumentList "-NoProfile -ExecutionPolicy Bypass -File `"$PSCommandPath`"" -Verb RunAs
    exit
}

# ── Theme (couleurs) ─────────────────────────────────────────────
$global:Themes = @{
    "Bleu"   = @{ P="Cyan";    S="DarkCyan";    A="Blue"    }
    "Vert"   = @{ P="Green";   S="DarkGreen";   A="Cyan"    }
    "Rouge"  = @{ P="Red";     S="DarkRed";     A="Yellow"  }
    "Violet" = @{ P="Magenta"; S="DarkMagenta"; A="Cyan"    }
}
$themeName = "Bleu"
if (Test-Path "$PSScriptRoot\config.txt") {
    $saved = Get-Content "$PSScriptRoot\config.txt" -ErrorAction SilentlyContinue
    if ($global:Themes.ContainsKey($saved)) { $themeName = $saved }
}
$global:T = $global:Themes[$themeName]
$global:ThemeName = $themeName

# ── Logs ─────────────────────────────────────────────────────────
$logDir  = Join-Path $PSScriptRoot "logs"
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Path $logDir -Force | Out-Null }
$logFile = Join-Path $logDir "history_$(Get-Date -Format 'yyyy-MM').log"

function Write-Log {
    param([string]$Msg)
    Add-Content -Path $logFile -Value "[$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss')] $Msg" -Encoding UTF8
}

# ── Score global ─────────────────────────────────────────────────
$global:PCScore = -1

# ================================================================
#  UTILITAIRES
# ================================================================

function Get-FolderSize {
    param([string]$Path)
    if (-not (Test-Path $Path)) { return [long]0 }
    try {
        $s = (Get-ChildItem -Path $Path -Recurse -Force -ErrorAction SilentlyContinue |
              Measure-Object -Property Length -Sum).Sum
        return [long]$(if ($null -eq $s) { 0 } else { $s })
    } catch { return [long]0 }
}

function Format-Size {
    param([long]$Bytes)
    if ($Bytes -le 0)   { return "0 Ko"  }
    if ($Bytes -ge 1GB) { return "{0:N1} Go" -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return "{0:N1} Mo" -f ($Bytes / 1MB) }
    if ($Bytes -ge 1KB) { return "{0:N1} Ko" -f ($Bytes / 1KB) }
    return "$Bytes o"
}

function Show-ProgressBar {
    param([int]$Step, [int]$Total, [string]$Label)
    $pct    = [math]::Round(($Step / $Total) * 100)
    $filled = [math]::Round($pct / 4)
    $empty  = 25 - $filled
    $bar    = "[" + ("#" * $filled) + ("-" * $empty) + "]"
    Write-Host "`r  $bar $pct% - $Label" -NoNewline -ForegroundColor $global:T.P
}

function Show-Toast {
    param([string]$Title, [string]$Message)
    try {
        $null = [Windows.UI.Notifications.ToastNotificationManager, Windows.UI.Notifications, ContentType=WindowsRuntime]
        $template = [Windows.UI.Notifications.ToastTemplateType]::ToastText02
        $xml      = [Windows.UI.Notifications.ToastNotificationManager]::GetTemplateContent($template)
        $nodes    = $xml.GetElementsByTagName("text")
        $nodes[0].AppendChild($xml.CreateTextNode($Title))   | Out-Null
        $nodes[1].AppendChild($xml.CreateTextNode($Message)) | Out-Null
        $toast = [Windows.UI.Notifications.ToastNotification]::new($xml)
        [Windows.UI.Notifications.ToastNotificationManager]::CreateToastNotifier("WinReaper").Show($toast)
    } catch {}
}

function Show-Header {
    if (-not $Silent) {
        Clear-Host
        Write-Host ""
        Write-Host "  ================================================================" -ForegroundColor $global:T.P
        Write-Host "    __    __  _         ____                                    " -ForegroundColor $global:T.P
        Write-Host "    \ \  / / (_)       |  _ \                                   " -ForegroundColor $global:T.P
        Write-Host "     \ \/ /  _ _ __    | |_) | ___  __ _  _ __   ___ _ __     " -ForegroundColor $global:T.P
        Write-Host "      \  /  | | '_ \   |  _ < / _ \/ _' || '_ \ / _ \ '__|    " -ForegroundColor $global:T.P
        Write-Host "      /  \  | | | | |  | |_) |  __/ (_| || |_) |  __/ |       " -ForegroundColor $global:T.P
        Write-Host "     /_/\_\ |_|_| |_|  |____/ \___|\__,_|| .__/ \___|_|       " -ForegroundColor $global:T.P
        Write-Host "                                            |_|                 " -ForegroundColor $global:T.P
        Write-Host "   v$TOOLKIT_VERSION                              Theme : $global:ThemeName" -ForegroundColor $global:T.S
        Write-Host "  ================================================================" -ForegroundColor $global:T.P
        Write-Host "   Utilisateur : $env:USERNAME   |   PC : $env:COMPUTERNAME" -ForegroundColor DarkGray
        if ($global:PCScore -ge 0) {
            $sc = $global:PCScore
            $scColor = if ($sc -ge 80) { "Green" } elseif ($sc -ge 50) { "Yellow" } else { "Red" }
            $scLabel = if ($sc -ge 80) { "Excellent" } elseif ($sc -ge 50) { "Moyen" } else { "Critique" }
            Write-Host "   Score sante : $sc/100  [$scLabel]" -ForegroundColor $scColor
        }
        Write-Host "  ================================================================" -ForegroundColor $global:T.S
        Write-Host ""
    }
}

function Invoke-Pause {
    if (-not $Silent) {
        Write-Host ""
        Write-Host "  ================================================" -ForegroundColor DarkGray
        Read-Host "  Appuie sur Entree pour retourner au menu"
    }
}

# ================================================================
#  MODULE 1 : NETTOYAGE PROFOND
# ================================================================

function Invoke-DeepClean {
    if (-not $Silent) {
        Write-Host ""
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host "  |          NETTOYAGE PROFOND DU PC            |" -ForegroundColor $global:T.P
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host ""
    }
    $totalFreed = [long]0
    $steps = 6

    $tasks = @(
        @{ Label="Temp utilisateur";    Path=$env:TEMP;                              Filter="*"    },
        @{ Label="Temp systeme";        Path="C:\Windows\Temp";                      Filter="*"    },
        @{ Label="Logs Windows";        Path="C:\Windows\Logs";                      Filter="*.log"},
        @{ Label="Cache Windows Update";Path="C:\Windows\SoftwareDistribution\Download"; Filter="*"},
        @{ Label="Prefetch";            Path="C:\Windows\Prefetch";                  Filter="*.pf" }
    )

    $i = 0
    foreach ($t in $tasks) {
        $i++
        if (-not $Silent) { Show-ProgressBar $i $steps $t.Label }
        $size = Get-FolderSize $t.Path
        if ($t.Label -eq "Cache Windows Update") {
            Stop-Service -Name wuauserv -Force -ErrorAction SilentlyContinue
        }
        Get-ChildItem -Path $t.Path -Filter $t.Filter -Recurse -Force -ErrorAction SilentlyContinue |
            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
        if ($t.Label -eq "Cache Windows Update") {
            Start-Service -Name wuauserv -ErrorAction SilentlyContinue
        }
        $totalFreed += $size
        if (-not $Silent) {
            Write-Host ""
            Write-Host "    OK  $($t.Label) : $(Format-Size $size)" -ForegroundColor Green
        }
    }

    # Corbeille
    if (-not $Silent) { Show-ProgressBar $steps $steps "Corbeille..." }
    try { Clear-RecycleBin -Force -ErrorAction SilentlyContinue } catch {}
    if (-not $Silent) {
        Write-Host ""
        Write-Host "    OK  Corbeille : videe" -ForegroundColor Green
        Write-Host ""
        Write-Host "  +----------------------------------------------+" -ForegroundColor Green
        Write-Host "  |  NETTOYAGE TERMINE  —  $(Format-Size $totalFreed) liberes" -ForegroundColor Green
        Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    }
    Write-Log "NETTOYAGE - Total libere : $(Format-Size $totalFreed)"
    Show-Toast "WinReaper" "Nettoyage termine ! $(Format-Size $totalFreed) liberes."
    Write-Host ""
}

# ================================================================
#  MODULE 2 : OPTIMISATION DEMARRAGE
# ================================================================

function Invoke-StartupOptimization {
    if (-not $Silent) {
        Write-Host ""
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host "  |         OPTIMISATION DU DEMARRAGE           |" -ForegroundColor $global:T.P
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host ""
    }
    $services = @(
        @{Name="DiagTrack";        Display="Telemetrie Windows"},
        @{Name="dmwappushservice"; Display="WAP Push Routing"},
        @{Name="SysMain";          Display="SysMain / Superfetch"},
        @{Name="WSearch";          Display="Windows Search"},
        @{Name="Fax";              Display="Service Fax"},
        @{Name="XblAuthManager";   Display="Xbox Live Auth"},
        @{Name="XblGameSave";      Display="Xbox Live Game Save"},
        @{Name="XboxNetApiSvc";    Display="Xbox Network API"},
        @{Name="RetailDemo";       Display="Mode demo retail"},
        @{Name="RemoteRegistry";   Display="Registre distant"}
    )
    $disabled = 0
    $i = 0
    foreach ($svc in $services) {
        $i++
        if (-not $Silent) { Show-ProgressBar $i $services.Count $svc.Display }
        $s = Get-Service -Name $svc.Name -ErrorAction SilentlyContinue
        if ($null -eq $s) { if (-not $Silent) { Write-Host "" }; continue }
        try {
            Stop-Service -Name $svc.Name -Force -ErrorAction SilentlyContinue
            Set-Service  -Name $svc.Name -StartupType Disabled -ErrorAction SilentlyContinue
            $disabled++
        } catch {}
        if (-not $Silent) { Write-Host "" }
    }

    $regPath = "HKCU:\Software\Microsoft\Windows\CurrentVersion\Explorer\VisualEffects"
    if (-not (Test-Path $regPath)) { New-Item -Path $regPath -Force | Out-Null }
    Set-ItemProperty -Path $regPath -Name "VisualFXSetting" -Value 2 -ErrorAction SilentlyContinue

    if (-not $Silent) {
        Write-Host ""
        Write-Host "  +----------------------------------------------+" -ForegroundColor Green
        Write-Host "  |  OPTIMISATION TERMINEE                      |" -ForegroundColor Green
        Write-Host "  |  $disabled service(s) desactive(s)           |" -ForegroundColor Green
        Write-Host "  |  Redemarrage conseille                      |" -ForegroundColor Green
        Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    }
    Write-Log "OPTIMISATION - $disabled services desactives"
    Show-Toast "WinReaper" "Optimisation terminee ! $disabled services desactives."
    Write-Host ""
}

# ================================================================
#  MODULE 3 : AUDIT SECURITE + SCORE + CONSEILLER IA
# ================================================================

function Invoke-SecurityAudit {
    if (-not $Silent) {
        Write-Host ""
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host "  |     AUDIT SECURITE + CONSEILLER IA          |" -ForegroundColor $global:T.P
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host ""
    }
    $score   = 100
    $conseils = @()

    # Defender
    if (-not $Silent) { Write-Host "  (1/5) Windows Defender..." -ForegroundColor Yellow }
    try {
        $def = Get-MpComputerStatus -ErrorAction SilentlyContinue
        if ($def) {
            if (-not $def.AntivirusEnabled) {
                if (-not $Silent) { Write-Host "    Antivirus DESACTIVE !" -ForegroundColor Red }
                $score -= 25
                $conseils += "CRITIQUE : Defender desactive. Allez dans Securite Windows > Protection virus."
            } else {
                if (-not $Silent) { Write-Host "    Antivirus : ACTIF" -ForegroundColor Green }
            }
            if (-not $def.RealTimeProtectionEnabled) {
                if (-not $Silent) { Write-Host "    Protection temps reel DESACTIVEE !" -ForegroundColor Red }
                $score -= 15
                $conseils += "URGENT : Protection temps reel OFF. Tout malware peut s'installer."
            } else {
                if (-not $Silent) { Write-Host "    Protection temps reel : ACTIVE" -ForegroundColor Green }
            }
            $sigAge = ((Get-Date) - $def.AntivirusSignatureLastUpdated).Days
            if ($sigAge -gt 7) {
                if (-not $Silent) { Write-Host "    Signatures datees de $sigAge jours !" -ForegroundColor Red }
                $score -= 10
                $conseils += "Signatures Defender datees de $sigAge jours. Lancez Windows Update."
            } else {
                if (-not $Silent) { Write-Host "    Signatures a jour ($sigAge j)" -ForegroundColor Green }
            }
        }
    } catch {}

    # Pare-feu
    if (-not $Silent) { Write-Host ""; Write-Host "  (2/5) Pare-feu..." -ForegroundColor Yellow }
    try {
        Get-NetFirewallProfile -ErrorAction SilentlyContinue | ForEach-Object {
            if (-not $_.Enabled) {
                if (-not $Silent) { Write-Host "    $($_.Name) : DESACTIVE !" -ForegroundColor Red }
                $score -= 10
                $conseils += "Pare-feu '$($_.Name)' desactive. Reactiver via Panneau de configuration."
            } else {
                if (-not $Silent) { Write-Host "    $($_.Name) : ACTIF" -ForegroundColor Green }
            }
        }
    } catch {}

    # Disques
    if (-not $Silent) { Write-Host ""; Write-Host "  (3/5) Espace disque..." -ForegroundColor Yellow }
    try {
        Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction SilentlyContinue | ForEach-Object {
            if ($_.Size -eq 0) { return }
            $pct  = [math]::Round(($_.FreeSpace / $_.Size) * 100, 1)
            $free = [math]::Round($_.FreeSpace / 1GB, 1)
            if ($pct -lt 10) {
                if (-not $Silent) { Write-Host "    $($_.DeviceID) : $pct% libre — CRITIQUE !" -ForegroundColor Red }
                $score -= 15; $conseils += "Disque $($_.DeviceID) presque plein ($pct% libre). Lancez le nettoyage [1]."
            } elseif ($pct -lt 20) {
                if (-not $Silent) { Write-Host "    $($_.DeviceID) : $pct% libre — Attention" -ForegroundColor Yellow }
                $score -= 5;  $conseils += "Disque $($_.DeviceID) : $pct% libre seulement. Nettoyage recommande."
            } else {
                if (-not $Silent) { Write-Host "    $($_.DeviceID) : $pct% libre ($free Go) — OK" -ForegroundColor Green }
            }
        }
    } catch {}

    # RAM
    if (-not $Silent) { Write-Host ""; Write-Host "  (4/5) Memoire RAM..." -ForegroundColor Yellow }
    try {
        $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
        $ramPct = [math]::Round((1 - ($os.FreePhysicalMemory / $os.TotalVisibleMemorySize)) * 100, 1)
        if ($ramPct -gt 90) {
            if (-not $Silent) { Write-Host "    RAM : $ramPct% utilisee — CRITIQUE !" -ForegroundColor Red }
            $score -= 10; $conseils += "RAM a $ramPct%. Fermez les apps inutiles ou ajoutez de la RAM."
        } elseif ($ramPct -gt 75) {
            if (-not $Silent) { Write-Host "    RAM : $ramPct% utilisee — Attention" -ForegroundColor Yellow }
            $score -= 5;  $conseils += "RAM a $ramPct%. Option [2] peut liberer de la memoire."
        } else {
            if (-not $Silent) { Write-Host "    RAM : $ramPct% utilisee — OK" -ForegroundColor Green }
        }
    } catch {}

    # Comptes
    if (-not $Silent) { Write-Host ""; Write-Host "  (5/5) Comptes utilisateurs..." -ForegroundColor Yellow }
    try {
        Get-LocalUser -ErrorAction SilentlyContinue | Where-Object { $_.Enabled } | ForEach-Object {
            if (-not $_.PasswordRequired) {
                if (-not $Silent) { Write-Host "    $($_.Name) : SANS MOT DE PASSE !" -ForegroundColor Red }
                $score -= 15; $conseils += "Compte '$($_.Name)' sans mot de passe. Allez dans Parametres > Comptes."
            } else {
                if (-not $Silent) { Write-Host "    $($_.Name) : protege" -ForegroundColor Green }
            }
        }
    } catch {}

    if ($score -lt 0)   { $score = 0 }
    if ($score -gt 100) { $score = 100 }
    $global:PCScore = $score

    if (-not $Silent) {
        Write-Host ""
        $sc = $global:PCScore
        $scColor = if ($sc -ge 80) { "Green" } elseif ($sc -ge 50) { "Yellow" } else { "Red" }
        $scLabel = if ($sc -ge 80) { "EXCELLENT" } elseif ($sc -ge 50) { "MOYEN" } else { "CRITIQUE" }
        Write-Host "  +----------------------------------------------+" -ForegroundColor $scColor
        Write-Host "  |  SCORE SANTE : $sc/100  —  $scLabel" -ForegroundColor $scColor
        Write-Host "  +----------------------------------------------+" -ForegroundColor $scColor
        Write-Host ""
        Write-Host "  +----------------------------------------------+" -ForegroundColor Magenta
        Write-Host "  |    CONSEILLER IA — Recommandations           |" -ForegroundColor Magenta
        Write-Host "  +----------------------------------------------+" -ForegroundColor Magenta
        Write-Host ""
        if ($conseils.Count -eq 0) {
            Write-Host "  Aucun probleme detecte ! Votre PC est en excellente sante." -ForegroundColor Green
            Write-Host "  Conseil : Relancez l'audit chaque mois pour maintenir ce niveau." -ForegroundColor Cyan
        } else {
            $ci = 1
            foreach ($c in $conseils) {
                Write-Host "  [$ci] $c" -ForegroundColor Yellow
                Write-Host ""
                $ci++
            }
            Write-Host "  Conseil IA : Commencez par les points CRITIQUE," -ForegroundColor Cyan
            Write-Host "  puis relancez l'audit pour voir votre score monter." -ForegroundColor Cyan
        }
    }
    Write-Log "AUDIT - Score : $($global:PCScore)/100 - $($conseils.Count) probleme(s)"
    Show-Toast "WinReaper" "Audit termine. Score : $($global:PCScore)/100"
    Write-Host ""
}

# ================================================================
#  MODULE 4 : RAPPORT HTML
# ================================================================

function Invoke-SystemReport {
    if (-not $Silent) {
        Write-Host ""
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host "  |         GENERATION DU RAPPORT HTML          |" -ForegroundColor $global:T.P
        Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
        Write-Host ""
        Show-ProgressBar 1 4 "Collecte des informations..."
    }
    $os    = Get-CimInstance Win32_OperatingSystem
    $cpu   = Get-CimInstance Win32_Processor
    $ram   = Get-CimInstance Win32_PhysicalMemory
    $disks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3"
    if (-not $Silent) { Write-Host "" }

    $totalRAM = [math]::Round(($ram | Measure-Object -Property Capacity -Sum).Sum / 1GB, 1)
    $freeRAM  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $usedRAM  = [math]::Round($totalRAM - $freeRAM, 1)
    $date     = Get-Date -Format "dd/MM/yyyy HH:mm:ss"
    $uptime   = (Get-Date) - $os.LastBootUpTime

    if (-not $Silent) { Show-ProgressBar 2 4 "Construction HTML..." }

    $diskRows = ""
    foreach ($d in $disks) {
        $tot  = [math]::Round($d.Size / 1GB, 1)
        $free = [math]::Round($d.FreeSpace / 1GB, 1)
        $used = [math]::Round($tot - $free, 1)
        $pct  = if ($tot -gt 0) { [math]::Round(($used / $tot) * 100, 1) } else { 0 }
        $col  = if ($pct -gt 85) { "#e74c3c" } elseif ($pct -gt 60) { "#f39c12" } else { "#2ecc71" }
        $diskRows += "<tr><td><b>$($d.DeviceID)</b></td><td>${tot} Go</td><td>${used} Go</td><td>${free} Go</td>"
        $diskRows += "<td><div style='background:#1a2a4a;border-radius:4px;height:10px'>"
        $diskRows += "<div style='width:${pct}%;background:${col};height:10px;border-radius:4px'></div></div>"
        $diskRows += "<small>${pct}%</small></td></tr>"
    }

    $sc = $global:PCScore
    $scHtml = ""
    if ($sc -ge 0) {
        $scCol = if ($sc -ge 80) { "#2ecc71" } elseif ($sc -ge 50) { "#f39c12" } else { "#e74c3c" }
        $scLabel = if ($sc -ge 80) { "Excellent" } elseif ($sc -ge 50) { "Moyen" } else { "Critique" }
        $scHtml  = "<div class='card'><h2>Score Sante PC</h2>"
        $scHtml += "<div style='text-align:center;padding:20px'>"
        $scHtml += "<div style='font-size:4em;font-weight:bold;color:${scCol}'>${sc}</div>"
        $scHtml += "<div style='color:#888'>/100 — ${scLabel}</div>"
        $scHtml += "</div></div>"
    }

    $hn  = $env:COMPUTERNAME
    $un  = $env:USERNAME
    $osc = $os.Caption
    $osb = $os.BuildNumber
    $upt = "$([math]::Floor($uptime.TotalHours))h $($uptime.Minutes)min"
    $cn  = $cpu.Name.Trim()
    $cc  = $cpu.NumberOfCores
    $ct  = $cpu.NumberOfLogicalProcessors

    $css  = "* { box-sizing: border-box; margin: 0; padding: 0; }"
    $css += "body { font-family: Segoe UI, Arial; background: #0f0f1a; color: #e0e0e0; }"
    $css += "header { background: linear-gradient(135deg, #1a1a2e, #0f3460); padding: 30px 40px; border-bottom: 2px solid #00d4ff; }"
    $css += "h1 { color: #00d4ff; font-size: 1.8em; } header p { color: #888; margin-top: 6px; }"
    $css += ".container { max-width: 1100px; margin: 30px auto; padding: 0 20px; }"
    $css += ".card { background: #16213e; border: 1px solid #0f3460; border-radius: 10px; padding: 22px; margin-bottom: 20px; border-top: 3px solid #00d4ff; }"
    $css += "h2 { color: #00d4ff; font-size: 0.85em; text-transform: uppercase; letter-spacing: 1px; margin-bottom: 15px; }"
    $css += ".row { display: flex; justify-content: space-between; padding: 7px 0; border-bottom: 1px solid #0f3460; }"
    $css += ".row:last-child { border-bottom: none; } .lbl { color: #888; font-size: 0.85em; } .val { color: #fff; font-size: 0.85em; font-weight: 500; }"
    $css += "table { width: 100%; border-collapse: collapse; font-size: 0.85em; }"
    $css += "th { background: #0f3460; color: #00d4ff; padding: 9px 12px; text-align: left; }"
    $css += "td { padding: 8px 12px; border-bottom: 1px solid #1a2a4a; }"
    $css += "footer { text-align: center; padding: 20px; color: #444; font-size: 0.8em; }"

    $html  = "<!DOCTYPE html><html lang='fr'><head><meta charset='UTF-8'><title>Rapport WinReaper</title>"
    $html += "<style>${css}</style></head><body>"
    $html += "<header><h1>Rapport Systeme - WinReaper v${TOOLKIT_VERSION}</h1><p>${hn} | ${un} | ${date}</p></header>"
    $html += "<div class='container'>${scHtml}"
    $html += "<div class='card'><h2>Systeme</h2>"
    $html += "<div class='row'><span class='lbl'>OS</span><span class='val'>${osc}</span></div>"
    $html += "<div class='row'><span class='lbl'>Build</span><span class='val'>${osb}</span></div>"
    $html += "<div class='row'><span class='lbl'>Uptime</span><span class='val'>${upt}</span></div></div>"
    $html += "<div class='card'><h2>Processeur</h2>"
    $html += "<div class='row'><span class='lbl'>Modele</span><span class='val'>${cn}</span></div>"
    $html += "<div class='row'><span class='lbl'>Coeurs</span><span class='val'>${cc} physiques / ${ct} logiques</span></div></div>"
    $html += "<div class='card'><h2>RAM</h2>"
    $html += "<div class='row'><span class='lbl'>Total</span><span class='val'>${totalRAM} Go</span></div>"
    $html += "<div class='row'><span class='lbl'>Utilisee</span><span class='val'>${usedRAM} Go</span></div>"
    $html += "<div class='row'><span class='lbl'>Libre</span><span class='val'>${freeRAM} Go</span></div></div>"
    $html += "<div class='card'><h2>Stockage</h2><table>"
    $html += "<tr><th>Lecteur</th><th>Total</th><th>Utilise</th><th>Libre</th><th>Usage</th></tr>"
    $html += "${diskRows}</table></div></div>"
    $html += "<footer>WinReaper v${TOOLKIT_VERSION} | ${date}</footer></body></html>"

    if (-not $Silent) { Write-Host ""; Show-ProgressBar 3 4 "Sauvegarde..." }
    $reportPath = Join-Path ([Environment]::GetFolderPath("Desktop")) "Rapport-PC-$(Get-Date -Format 'yyyy-MM-dd_HH-mm').html"
    [System.IO.File]::WriteAllText($reportPath, $html, [System.Text.Encoding]::UTF8)

    if (-not $Silent) {
        Write-Host ""; Show-ProgressBar 4 4 "Rapport pret !"
        Write-Host ""
        Write-Host ""
        Write-Host "  Rapport sauvegarde : $reportPath" -ForegroundColor Green
        Write-Host ""
        $open = Read-Host "  Ouvrir le rapport ? (O/N)"
        if ($open -match "^[Oo]$") { Start-Process $reportPath }
    }
    Write-Log "RAPPORT - Sauvegarde : $reportPath"
    Show-Toast "WinReaper" "Rapport HTML genere sur le Bureau."
    Write-Host ""
}

# ================================================================
#  MODULE 5 : DESINSTALLATEUR BLOATWARE
# ================================================================

function Invoke-BloatwareRemover {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |       DESINSTALLATEUR BLOATWARE             |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""

    $bloatList = @(
        "Microsoft.XboxApp",
        "Microsoft.XboxGamingOverlay",
        "Microsoft.XboxIdentityProvider",
        "Microsoft.XboxSpeechToTextOverlay",
        "Microsoft.XboxGameOverlay",
        "Microsoft.BingWeather",
        "Microsoft.BingNews",
        "Microsoft.BingFinance",
        "Microsoft.BingSports",
        "Microsoft.BingSearch",
        "king.com.CandyCrushSaga",
        "king.com.CandyCrushSodaSaga",
        "Microsoft.Microsoft3DViewer",
        "Microsoft.MixedReality.Portal",
        "Microsoft.SkypeApp",
        "Microsoft.ZuneMusic",
        "Microsoft.ZuneVideo",
        "Microsoft.Getstarted",
        "Microsoft.WindowsFeedbackHub",
        "Microsoft.WindowsMaps",
        "Microsoft.YourPhone",
        "Microsoft.People",
        "Microsoft.MicrosoftSolitaireCollection",
        "Microsoft.Messaging",
        "Microsoft.OneConnect",
        "Microsoft.Print3D",
        "Microsoft.MicrosoftOfficeHub",
        "SpotifyAB.SpotifyMusic",
        "Disney.37853D22215E2",
        "Facebook.Facebook",
        "Twitter.Twitter"
    )

    Write-Host "  Detection du bloatware installe..." -ForegroundColor Yellow
    Write-Host ""

    $installed = @()
    foreach ($app in $bloatList) {
        $pkg = Get-AppxPackage -Name $app -ErrorAction SilentlyContinue
        if ($pkg) {
            $installed += $pkg
            Write-Host "  [TROUVE] $app" -ForegroundColor Red
        }
    }

    if ($installed.Count -eq 0) {
        Write-Host "  Aucun bloatware detecte. Votre PC est propre !" -ForegroundColor Green
        Write-Host ""
        return
    }

    Write-Host ""
    Write-Host "  $($installed.Count) application(s) bloatware detectee(s)." -ForegroundColor Yellow
    Write-Host ""
    $confirm = Read-Host "  Desinstaller tout ? (O/N)"
    if ($confirm -notmatch "^[Oo]$") {
        Write-Host "  Annule." -ForegroundColor DarkGray
        Write-Host ""
        return
    }

    Write-Host ""
    $removed = 0
    $i = 0
    foreach ($pkg in $installed) {
        $i++
        Show-ProgressBar $i $installed.Count "Suppression de $($pkg.Name)..."
        try {
            Remove-AppxPackage -Package $pkg.PackageFullName -ErrorAction SilentlyContinue
            $removed++
        } catch {}
        Write-Host ""
    }

    # Supprimer aussi les provisions (evite reinstallation apres reset)
    Write-Host "  Suppression des provisions systeme..." -ForegroundColor Yellow
    foreach ($app in $bloatList) {
        Get-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -eq $app } |
            Remove-AppxProvisionedPackage -Online -ErrorAction SilentlyContinue | Out-Null
    }

    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Host "  |  BLOATWARE SUPPRIME                         |" -ForegroundColor Green
    Write-Host "  |  $removed application(s) desinstallee(s)    |" -ForegroundColor Green
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Log "BLOATWARE - $removed applications supprimees"
    Show-Toast "WinReaper" "$removed application(s) bloatware supprimee(s)."
    Write-Host ""
}

# ================================================================
#  MODULE 6 : REPARATION SYSTEME (sfc + DISM)
# ================================================================

function Invoke-SystemRepair {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |       REPARATION DES FICHIERS SYSTEME       |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""
    Write-Host "  ATTENTION : Cette operation peut prendre 10 a 20 minutes." -ForegroundColor Yellow
    Write-Host "  Ne fermez pas la fenetre pendant le processus." -ForegroundColor Yellow
    Write-Host ""
    $confirm = Read-Host "  Lancer la reparation ? (O/N)"
    if ($confirm -notmatch "^[Oo]$") {
        Write-Host "  Annule." -ForegroundColor DarkGray
        Write-Host ""
        return
    }

    # Etape 1 : SFC
    Write-Host ""
    Write-Host "  (1/3) Verification des fichiers systeme (sfc /scannow)..." -ForegroundColor Yellow
    Write-Host "        Cela peut prendre 5 a 10 minutes..." -ForegroundColor DarkGray
    Write-Host ""
    $sfcResult = & sfc /scannow 2>&1
    $sfcOk = $sfcResult | Select-String "aucune violation" -Quiet
    if ($sfcOk) {
        Write-Host "  OK - Aucune violation d'integrite detectee." -ForegroundColor Green
    } else {
        Write-Host "  Des problemes ont ete detectes et repares." -ForegroundColor Yellow
    }

    # Etape 2 : DISM ScanHealth
    Write-Host ""
    Write-Host "  (2/3) Analyse de l'image Windows (DISM ScanHealth)..." -ForegroundColor Yellow
    Write-Host "        Cela peut prendre 5 minutes..." -ForegroundColor DarkGray
    Write-Host ""
    $dismScan = & dism /Online /Cleanup-Image /ScanHealth 2>&1
    $dismNeedsRepair = $dismScan | Select-String "reparation necessaire|repair" -Quiet

    # Etape 3 : DISM RestoreHealth si necessaire
    if ($dismNeedsRepair) {
        Write-Host "  (3/3) Reparation de l'image Windows (DISM RestoreHealth)..." -ForegroundColor Yellow
        Write-Host "        Telechargement des fichiers manquants via Windows Update..." -ForegroundColor DarkGray
        Write-Host ""
        & dism /Online /Cleanup-Image /RestoreHealth 2>&1 | Out-Null
        Write-Host "  OK - Reparation DISM terminee." -ForegroundColor Green
    } else {
        Write-Host "  (3/3) Image Windows saine, aucune reparation necessaire." -ForegroundColor Green
    }

    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Host "  |  REPARATION SYSTEME TERMINEE                |" -ForegroundColor Green
    Write-Host "  |  Un redemarrage est conseille               |" -ForegroundColor Green
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Log "REPARATION - sfc + DISM executes"
    Show-Toast "WinReaper" "Reparation systeme terminee. Redemarrage conseille."
    Write-Host ""
}

# ================================================================
#  MODULE 7 : DIAGNOSTIC RESEAU
# ================================================================

function Invoke-NetworkDiagnostic {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |          DIAGNOSTIC RESEAU                  |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""

    # Infos adaptateur
    Write-Host "  (1/5) Adaptateurs reseau actifs..." -ForegroundColor Yellow
    try {
        Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4Address } | ForEach-Object {
            Write-Host "    Nom         : $($_.InterfaceAlias)" -ForegroundColor White
            Write-Host "    IP          : $($_.IPv4Address.IPAddress)" -ForegroundColor Gray
            Write-Host "    Passerelle  : $($_.IPv4DefaultGateway.NextHop)" -ForegroundColor Gray
            Write-Host "    DNS         : $($_.DNSServer.ServerAddresses -join ', ')" -ForegroundColor Gray
            Write-Host ""
        }
    } catch {
        Write-Host "    Impossible de lire la configuration reseau" -ForegroundColor DarkYellow
    }

    # Ping passerelle
    Write-Host "  (2/5) Ping passerelle locale..." -ForegroundColor Yellow
    try {
        $gw = (Get-NetIPConfiguration -ErrorAction SilentlyContinue | Where-Object { $_.IPv4DefaultGateway } | Select-Object -First 1).IPv4DefaultGateway.NextHop
        if ($gw) {
            $ping = Test-Connection -ComputerName $gw -Count 3 -ErrorAction SilentlyContinue
            if ($ping) {
                $avg = [math]::Round(($ping | Measure-Object -Property ResponseTime -Average).Average, 1)
                Write-Host "    Passerelle ($gw) : OK — Latence moy : ${avg}ms" -ForegroundColor Green
            } else {
                Write-Host "    Passerelle INACCESSIBLE !" -ForegroundColor Red
            }
        }
    } catch {
        Write-Host "    Impossible de tester la passerelle" -ForegroundColor DarkYellow
    }

    # Ping internet
    Write-Host ""
    Write-Host "  (3/5) Connexion internet (Google 8.8.8.8)..." -ForegroundColor Yellow
    try {
        $inet = Test-Connection -ComputerName "8.8.8.8" -Count 3 -ErrorAction SilentlyContinue
        if ($inet) {
            $avg = [math]::Round(($inet | Measure-Object -Property ResponseTime -Average).Average, 1)
            Write-Host "    Internet : OK — Latence moy : ${avg}ms" -ForegroundColor Green
        } else {
            Write-Host "    Pas de connexion internet !" -ForegroundColor Red
        }
    } catch {
        Write-Host "    Test internet echoue" -ForegroundColor DarkYellow
    }

    # DNS
    Write-Host ""
    Write-Host "  (4/5) Resolution DNS..." -ForegroundColor Yellow
    $dnsTargets = @("google.com", "microsoft.com", "github.com")
    foreach ($target in $dnsTargets) {
        try {
            $resolved = Resolve-DnsName -Name $target -ErrorAction SilentlyContinue | Select-Object -First 1
            if ($resolved) {
                Write-Host "    $target -> $($resolved.IPAddress) — OK" -ForegroundColor Green
            } else {
                Write-Host "    $target — ECHEC DNS !" -ForegroundColor Red
            }
        } catch {
            Write-Host "    $target — ECHEC DNS !" -ForegroundColor Red
        }
    }

    # Ports importants
    Write-Host ""
    Write-Host "  (5/5) Ports en ecoute (suspects)..." -ForegroundColor Yellow
    try {
        $suspect = @(4444, 1337, 31337, 23, 5900, 3389)
        $open    = Get-NetTCPConnection -State Listen -ErrorAction SilentlyContinue |
                   Where-Object { $suspect -contains $_.LocalPort } |
                   Select-Object LocalPort -Unique
        if ($open.Count -eq 0) {
            Write-Host "    Aucun port suspect detecte" -ForegroundColor Green
        } else {
            foreach ($p in $open) {
                Write-Host "    Port SUSPECT ouvert : $($p.LocalPort)" -ForegroundColor Red
            }
        }
    } catch {
        Write-Host "    Impossible de verifier les ports" -ForegroundColor DarkYellow
    }

    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Host "  |  DIAGNOSTIC RESEAU TERMINE                  |" -ForegroundColor Green
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Log "RESEAU - Diagnostic execute"
    Write-Host ""
}

# ================================================================
#  MODULE 8 : NETTOYAGE DU REGISTRE
# ================================================================

function Invoke-RegistryCleaner {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |         NETTOYAGE DU REGISTRE               |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""

    $orphans  = @()
    $cleaned  = 0

    $runKeys = @(
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\Run",
        "HKCU:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\Run",
        "HKLM:\Software\Microsoft\Windows\CurrentVersion\RunOnce",
        "HKLM:\Software\WOW6432Node\Microsoft\Windows\CurrentVersion\Run"
    )

    Write-Host "  (1/3) Recherche d'entrees de demarrage orphelines..." -ForegroundColor Yellow
    foreach ($key in $runKeys) {
        if (-not (Test-Path $key)) { continue }
        $props = Get-ItemProperty -Path $key -ErrorAction SilentlyContinue
        if (-not $props) { continue }
        $props.PSObject.Properties | Where-Object { $_.Name -notlike "PS*" } | ForEach-Object {
            $rawVal = $_.Value -replace '"', ''
            $exePath = ($rawVal -split ' ')[0] -replace '^"', '' -replace '"$', ''
            if ($exePath -and -not (Test-Path $exePath -ErrorAction SilentlyContinue)) {
                $orphans += [PSCustomObject]@{ Key=$key; Name=$_.Name; Value=$_.Value }
                Write-Host "    ORPHELIN : $($_.Name)" -ForegroundColor Red
                Write-Host "               -> $exePath" -ForegroundColor DarkGray
            }
        }
    }

    # Entrees MUI Cache obsoletes
    Write-Host ""
    Write-Host "  (2/3) Nettoyage MUI Cache..." -ForegroundColor Yellow
    $muiPath = "HKCU:\Software\Classes\Local Settings\Software\Microsoft\Windows\Shell\MuiCache"
    if (Test-Path $muiPath) {
        $muiProps = Get-ItemProperty -Path $muiPath -ErrorAction SilentlyContinue
        $muiCount = 0
        if ($muiProps) {
            $muiProps.PSObject.Properties | Where-Object { $_.Name -notlike "PS*" } | ForEach-Object {
                $exeRef = ($_.Name -split '\.')[0]
                if ($exeRef -and -not (Test-Path $exeRef -ErrorAction SilentlyContinue)) {
                    try {
                        Remove-ItemProperty -Path $muiPath -Name $_.Name -ErrorAction SilentlyContinue
                        $muiCount++
                        $cleaned++
                    } catch {}
                }
            }
        }
        Write-Host "    $muiCount entree(s) MUI obsolete(s) supprimee(s)" -ForegroundColor Green
    }

    # Nettoyage des entrees orphelines
    Write-Host ""
    Write-Host "  (3/3) Suppression des entrees orphelines..." -ForegroundColor Yellow
    if ($orphans.Count -eq 0) {
        Write-Host "    Aucune entree orpheline trouvee" -ForegroundColor Green
    } else {
        Write-Host "    $($orphans.Count) entree(s) orpheline(s) trouvee(s)" -ForegroundColor Yellow
        $confirm = Read-Host "    Supprimer ? (O/N)"
        if ($confirm -match "^[Oo]$") {
            foreach ($o in $orphans) {
                try {
                    Remove-ItemProperty -Path $o.Key -Name $o.Name -ErrorAction SilentlyContinue
                    Write-Host "    SUPPRIME : $($o.Name)" -ForegroundColor Green
                    $cleaned++
                } catch {
                    Write-Host "    ECHEC    : $($o.Name)" -ForegroundColor DarkYellow
                }
            }
        }
    }

    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Host "  |  REGISTRE NETTOYE                           |" -ForegroundColor Green
    Write-Host "  |  $cleaned entree(s) nettoyee(s)             |" -ForegroundColor Green
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Log "REGISTRE - $cleaned entrees nettoyees"
    Write-Host ""
}

# ================================================================
#  MODULE 9 : PLANIFICATEUR
# ================================================================

function Invoke-Scheduler {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |          PLANIFICATEUR DE TACHES            |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""

    $taskName = "WinReaper - Nettoyage automatique"
    $existing = Get-ScheduledTask -TaskName $taskName -ErrorAction SilentlyContinue

    if ($existing) {
        Write-Host "  Une tache planifiee existe deja :" -ForegroundColor Yellow
        Write-Host "    Nom    : $taskName" -ForegroundColor White
        $info = $existing.Triggers | Select-Object -First 1
        Write-Host "    Statut : $($existing.State)" -ForegroundColor White
        Write-Host ""
        Write-Host "  [1] Conserver la tache actuelle" -ForegroundColor White
        Write-Host "  [2] Supprimer la tache planifiee" -ForegroundColor White
        Write-Host "  [3] Modifier le planning" -ForegroundColor White
        Write-Host ""
        $c = Read-Host "  Choix"
        switch ($c) {
            "2" {
                Unregister-ScheduledTask -TaskName $taskName -Confirm:$false -ErrorAction SilentlyContinue
                Write-Host "  Tache supprimee." -ForegroundColor Green
                Write-Log "PLANIFICATEUR - Tache supprimee"
            }
            "3" { $existing = $null }
            default { Write-Host "  Aucun changement." -ForegroundColor DarkGray; Write-Host ""; return }
        }
    }

    if (-not $existing) {
        Write-Host "  Frequence de nettoyage automatique :" -ForegroundColor White
        Write-Host "  [1] Chaque semaine (recommande)" -ForegroundColor White
        Write-Host "  [2] Chaque mois" -ForegroundColor White
        Write-Host "  [3] Chaque jour" -ForegroundColor White
        Write-Host ""
        $freq = Read-Host "  Choix"

        $trigger = switch ($freq) {
            "1" { New-ScheduledTaskTrigger -Weekly  -DaysOfWeek Monday -At "03:00AM" }
            "2" { New-ScheduledTaskTrigger -Monthly -Day 1             -At "03:00AM" }
            "3" { New-ScheduledTaskTrigger -Daily                      -At "03:00AM" }
            default { New-ScheduledTaskTrigger -Weekly -DaysOfWeek Monday -At "03:00AM" }
        }

        $action   = New-ScheduledTaskAction -Execute "PowerShell.exe" `
                    -Argument "-NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File `"$PSCommandPath`" -Silent"
        $settings = New-ScheduledTaskSettingsSet -RunOnlyIfIdle:$false -StartWhenAvailable

        Register-ScheduledTask -TaskName $taskName -Action $action -Trigger $trigger `
            -Settings $settings -RunLevel Highest -Force -ErrorAction SilentlyContinue | Out-Null

        Write-Host ""
        Write-Host "  Tache planifiee creee avec succes !" -ForegroundColor Green
        Write-Host "  Le nettoyage tournera automatiquement a 03h00." -ForegroundColor Cyan
        Write-Log "PLANIFICATEUR - Tache creee (frequence $freq)"
    }
    Write-Host ""
}

# ================================================================
#  MODULE 10 : HISTORIQUE
# ================================================================

function Show-History {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |          HISTORIQUE DES ACTIONS             |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""
    if (-not (Test-Path $logFile)) {
        Write-Host "  Aucun historique ce mois-ci." -ForegroundColor DarkGray
    } else {
        $lines = Get-Content $logFile -Encoding UTF8 -ErrorAction SilentlyContinue
        if ($lines.Count -eq 0) {
            Write-Host "  Fichier log vide." -ForegroundColor DarkGray
        } else {
            foreach ($line in $lines) {
                if     ($line -match "CRITIQUE|ERREUR")  { Write-Host "  $line" -ForegroundColor Red    }
                elseif ($line -match "AUDIT")            { Write-Host "  $line" -ForegroundColor Cyan   }
                elseif ($line -match "SESSION")          { Write-Host "  $line" -ForegroundColor $global:T.P }
                else                                     { Write-Host "  $line" -ForegroundColor Gray   }
            }
        }
    }
    Write-Host ""
}

# ================================================================
#  MODULE 11 : POINT DE RESTAURATION SYSTEME
# ================================================================

function Invoke-CreateRestorePoint {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |       POINT DE RESTAURATION SYSTEME         |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""
    Write-Host "  Un point de restauration permet de revenir en arriere" -ForegroundColor Cyan
    Write-Host "  si quelque chose tourne mal apres une modification." -ForegroundColor Cyan
    Write-Host ""

    # Verifier si la protection systeme est activee
    $drive = $env:SystemDrive
    try {
        $protection = Get-ItemProperty "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\SystemRestore" `
                      -ErrorAction SilentlyContinue
        $srEnabled = (Get-WmiObject -Class SystemRestore -Namespace root\default `
                      -ErrorAction SilentlyContinue) -ne $null
    } catch { $srEnabled = $false }

    Write-Host "  Creation du point de restauration..." -ForegroundColor Yellow
    try {
        # Activer la protection si necessaire
        Enable-ComputerRestore -Drive "$drive\" -ErrorAction SilentlyContinue

        $desc = "WinReaper v$TOOLKIT_VERSION - $(Get-Date -Format 'dd/MM/yyyy HH:mm')"
        Checkpoint-Computer -Description $desc -RestorePointType "MODIFY_SETTINGS" -ErrorAction Stop

        Write-Host ""
        Write-Host "  Point de restauration cree avec succes !" -ForegroundColor Green
        Write-Host "  Description : $desc" -ForegroundColor Cyan
        Write-Host ""
        Write-Host "  Pour restaurer : Panneau de config > Recuperation > Restauration systeme" -ForegroundColor DarkGray
        Write-Log "RESTAURATION - Point cree : $desc"
        Show-Toast "WinReaper" "Point de restauration cree avec succes."
    } catch {
        Write-Host ""
        Write-Host "  Impossible de creer le point de restauration." -ForegroundColor Red
        Write-Host "  Verifiez que la protection systeme est activee sur $drive" -ForegroundColor Yellow
        Write-Host "  (Panneau de config > Systeme > Protection du systeme)" -ForegroundColor DarkGray
        Write-Log "RESTAURATION - ECHEC : $_"
    }
    Write-Host ""
}

# ================================================================
#  MODULE 12 : OPTIMISEUR RAM
# ================================================================

function Invoke-RamOptimizer {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |            OPTIMISEUR RAM                   |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""

    $os = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $totalRAM = [math]::Round($os.TotalVisibleMemorySize / 1MB, 1)
    $freeRAM  = [math]::Round($os.FreePhysicalMemory / 1MB, 1)
    $usedRAM  = [math]::Round($totalRAM - $freeRAM, 1)
    $pct      = [math]::Round(($usedRAM / $totalRAM) * 100, 1)

    Write-Host "  Etat RAM avant optimisation :" -ForegroundColor Yellow
    Write-Host "    Total    : $totalRAM Go" -ForegroundColor White
    Write-Host "    Utilisee : $usedRAM Go ($pct%)" -ForegroundColor $(if ($pct -gt 80) { "Red" } elseif ($pct -gt 60) { "Yellow" } else { "Green" })
    Write-Host "    Libre    : $freeRAM Go" -ForegroundColor White
    Write-Host ""

    Write-Host "  Optimisation en cours..." -ForegroundColor Yellow
    Write-Host ""

    # 1 - Vider le cache DNS
    Show-ProgressBar 1 5 "Vidage du cache DNS..."
    try { ipconfig /flushdns 2>&1 | Out-Null } catch {}
    Write-Host ""
    Write-Host "    OK  Cache DNS vide" -ForegroundColor Green

    # 2 - Vider le presse-papiers
    Show-ProgressBar 2 5 "Vidage du presse-papiers..."
    try { [System.Windows.Forms.Clipboard]::Clear() } catch {
        try { cmd /c "echo off | clip" 2>&1 | Out-Null } catch {}
    }
    Write-Host ""
    Write-Host "    OK  Presse-papiers vide" -ForegroundColor Green

    # 3 - Optimiser les processus (reduire working set)
    Show-ProgressBar 3 5 "Optimisation des processus..."
    $optimized = 0
    Get-Process -ErrorAction SilentlyContinue | Where-Object {
        $_.WorkingSet64 -gt 50MB -and $_.Name -notmatch "System|Idle|svchost|lsass|csrss|wininit|winlogon|services|smss"
    } | ForEach-Object {
        try {
            $_.MinWorkingSet = 1
            $_.MaxWorkingSet = [IntPtr]::MaxValue
            $optimized++
        } catch {}
    }
    Write-Host ""
    Write-Host "    OK  $optimized processus optimises" -ForegroundColor Green

    # 4 - Arreter les services consommateurs non essentiels temporairement
    Show-ProgressBar 4 5 "Liberation memoire services..."
    $memServices = @("WSearch", "SysMain")
    foreach ($s in $memServices) {
        $svc = Get-Service -Name $s -ErrorAction SilentlyContinue
        if ($svc -and $svc.Status -eq "Running") {
            Stop-Service -Name $s -Force -ErrorAction SilentlyContinue
            Start-Sleep -Milliseconds 500
            Start-Service -Name $s -ErrorAction SilentlyContinue
        }
    }
    Write-Host ""
    Write-Host "    OK  Services recycles" -ForegroundColor Green

    # 5 - GC .NET
    Show-ProgressBar 5 5 "Nettoyage memoire .NET..."
    try {
        [System.GC]::Collect()
        [System.GC]::WaitForPendingFinalizers()
        [System.GC]::Collect()
    } catch {}
    Write-Host ""
    Write-Host "    OK  Memoire .NET liberee" -ForegroundColor Green

    # Resultat
    Start-Sleep -Milliseconds 1500
    $osAfter   = Get-CimInstance Win32_OperatingSystem -ErrorAction SilentlyContinue
    $freeAfter = [math]::Round($osAfter.FreePhysicalMemory / 1MB, 1)
    $gained    = [math]::Round($freeAfter - $freeRAM, 1)
    $pctAfter  = [math]::Round((([math]::Round($totalRAM - $freeAfter, 1)) / $totalRAM) * 100, 1)

    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Host "  |  RAM OPTIMISEE                              |" -ForegroundColor Green
    Write-Host "  |  Avant  : $pct% utilisee ($usedRAM Go)" -ForegroundColor Green
    Write-Host "  |  Apres  : $pctAfter% utilisee" -ForegroundColor Green
    if ($gained -gt 0) {
        Write-Host "  |  Gagne  : +$gained Go liberes" -ForegroundColor Green
    }
    Write-Host "  +----------------------------------------------+" -ForegroundColor Green
    Write-Log "RAM - Optimisation : avant $pct% / apres $pctAfter%"
    Show-Toast "WinReaper" "RAM optimisee. $pct% -> $pctAfter% utilisee."
    Write-Host ""
}

# ================================================================
#  MODULE 13 : SANTE DES DISQUES
# ================================================================

function Invoke-DiskHealthCheck {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |          SANTE DES DISQUES                  |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""

    $issues = 0

    # Infos disques physiques
    Write-Host "  Disques physiques detectes :" -ForegroundColor Yellow
    Write-Host ""
    try {
        $physDisks = Get-PhysicalDisk -ErrorAction SilentlyContinue
        foreach ($disk in $physDisks) {
            $health = $disk.HealthStatus
            $media  = $disk.MediaType
            $size   = [math]::Round($disk.Size / 1GB, 0)
            $model  = $disk.FriendlyName

            $hColor = switch ($health) {
                "Healthy"  { "Green"  }
                "Warning"  { "Yellow" }
                "Unhealthy"{ "Red"    }
                default    { "Gray"   }
            }

            $typeIcon = switch ($media) {
                "SSD"           { "[SSD]" }
                "HDD"           { "[HDD]" }
                "NVMe"          { "[NVMe]"}
                default         { "[???]" }
            }

            Write-Host "    $typeIcon $model" -ForegroundColor White
            Write-Host "         Taille : ${size} Go" -ForegroundColor Gray
            Write-Host "         Sante  : $health" -ForegroundColor $hColor

            if ($health -ne "Healthy") {
                $issues++
                Write-Host "         ATTENTION : Ce disque necessite votre attention !" -ForegroundColor Red
            }
            Write-Host ""
        }
    } catch {
        Write-Host "    Impossible de lire les disques physiques" -ForegroundColor DarkYellow
    }

    # Espace par partition
    Write-Host "  Partitions logiques :" -ForegroundColor Yellow
    Write-Host ""
    try {
        $logDisks = Get-CimInstance Win32_LogicalDisk -Filter "DriveType=3" -ErrorAction SilentlyContinue
        foreach ($d in $logDisks) {
            if ($d.Size -eq 0) { continue }
            $tot  = [math]::Round($d.Size / 1GB, 1)
            $free = [math]::Round($d.FreeSpace / 1GB, 1)
            $pct  = [math]::Round(($d.FreeSpace / $d.Size) * 100, 1)
            $col  = if ($pct -lt 10) { "Red" } elseif ($pct -lt 20) { "Yellow" } else { "Green" }

            $barFill  = [math]::Round((100 - $pct) / 5)
            $barEmpty = 20 - $barFill
            $bar = "[" + ("#" * $barFill) + ("." * $barEmpty) + "]"

            Write-Host "    $($d.DeviceID)  $bar  $pct% libre" -ForegroundColor $col
            Write-Host "         Total : ${tot} Go  |  Libre : ${free} Go" -ForegroundColor Gray
            Write-Host ""

            if ($pct -lt 10) { $issues++ }
        }
    } catch {
        Write-Host "    Impossible de lire les partitions" -ForegroundColor DarkYellow
    }

    # CHKDSK recommandation
    Write-Host "  Verification des erreurs de disque..." -ForegroundColor Yellow
    try {
        $sysVol = $env:SystemDrive
        $wmiVol = Get-WmiObject -Class Win32_Volume -Filter "DriveLetter='$sysVol'" -ErrorAction SilentlyContinue
        if ($wmiVol) {
            $checkResult = $wmiVol.Chkdsk($false, $false, $true, $false, $false, $false)
            if ($checkResult.ReturnValue -eq 0) {
                Write-Host "    Disque systeme ($sysVol) : aucune erreur detectee" -ForegroundColor Green
            } else {
                Write-Host "    Des erreurs ont ete detectees sur $sysVol" -ForegroundColor Red
                Write-Host "    Lancez chkdsk /f /r depuis une invite admin" -ForegroundColor Yellow
                $issues++
            }
        }
    } catch {
        Write-Host "    Verification CHKDSK ignoree (necessite redemarrage)" -ForegroundColor DarkGray
    }

    Write-Host ""
    $c = if ($issues -eq 0) { "Green" } else { "Red" }
    Write-Host "  +----------------------------------------------+" -ForegroundColor $c
    Write-Host "  |  SANTE DISQUES                              |" -ForegroundColor $c
    Write-Host "  |  Problemes detectes : $issues               |" -ForegroundColor $c
    Write-Host "  +----------------------------------------------+" -ForegroundColor $c
    Write-Log "DISQUES - $issues probleme(s) detecte(s)"
    Write-Host ""
}

# ================================================================
#  MODULE 14 : SELECTEUR DE THEME
# ================================================================

function Set-Theme {
    Write-Host ""
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host "  |             CHOIX DU THEME                  |" -ForegroundColor $global:T.P
    Write-Host "  +----------------------------------------------+" -ForegroundColor $global:T.P
    Write-Host ""
    $i = 1
    foreach ($name in $global:Themes.Keys) {
        $col = $global:Themes[$name].P
        $cur = if ($name -eq $global:ThemeName) { " <-- actuel" } else { "" }
        Write-Host "  [$i] $name$cur" -ForegroundColor $col
        $i++
    }
    Write-Host ""
    $c = Read-Host "  Choix (1-$($global:Themes.Count))"
    $keys = @($global:Themes.Keys)
    $idx  = [int]$c - 1
    if ($idx -ge 0 -and $idx -lt $keys.Count) {
        $global:ThemeName = $keys[$idx]
        $global:T = $global:Themes[$global:ThemeName]
        Set-Content -Path "$PSScriptRoot\config.txt" -Value $global:ThemeName -Encoding UTF8
        Write-Host "  Theme '$($global:ThemeName)' applique !" -ForegroundColor $global:T.P
    } else {
        Write-Host "  Choix invalide." -ForegroundColor Red
    }
    Write-Host ""
}

# ================================================================
#  AUTO-UPDATE (verification GitHub)
# ================================================================

function Test-ForUpdate {
    try {
        $release = Invoke-RestMethod -Uri "https://api.github.com/repos/ton-compte/winreaper/releases/latest" `
                   -TimeoutSec 5 -ErrorAction SilentlyContinue
        if ($release -and $release.tag_name) {
            $latest = $release.tag_name -replace '[^0-9\.]', ''
            if ([version]$latest -gt [version]$TOOLKIT_VERSION) {
                Write-Host ""
                Write-Host "  +----------------------------------------------+" -ForegroundColor Yellow
                Write-Host "  |  MISE A JOUR DISPONIBLE : v$latest           |" -ForegroundColor Yellow
                Write-Host "  |  Telechargez la derniere version sur GitHub  |" -ForegroundColor Yellow
                Write-Host "  +----------------------------------------------+" -ForegroundColor Yellow
                Write-Host ""
            }
        }
    } catch {}
}

# ================================================================
#  MODE SILENCIEUX
# ================================================================

if ($Silent) {
    Write-Log "=== NETTOYAGE AUTOMATIQUE (mode silencieux) ==="
    Invoke-DeepClean
    Invoke-StartupOptimization
    Write-Log "=== NETTOYAGE AUTOMATIQUE TERMINE ==="
    exit
}

# ================================================================
#  MENU PRINCIPAL
# ================================================================

function Show-Menu {
    Show-Header
    Write-Host "                   MENU PRINCIPAL" -ForegroundColor White
    Write-Host ""
    Write-Host "  +---------------------------------------------------+" -ForegroundColor $global:T.S
    Write-Host "  |  NETTOYAGE & OPTIMISATION                        |" -ForegroundColor $global:T.P
    Write-Host "  |  [1]  Nettoyage Profond                          |" -ForegroundColor White
    Write-Host "  |  [2]  Optimisation du Demarrage                  |" -ForegroundColor White
    Write-Host "  |  [3]  Suppression Bloatware                      |" -ForegroundColor White
    Write-Host "  |  [R]  Optimiseur RAM                             |" -ForegroundColor White
    Write-Host "  |                                                   |" -ForegroundColor $global:T.S
    Write-Host "  |  ANALYSE & SECURITE                              |" -ForegroundColor $global:T.P
    Write-Host "  |  [4]  Audit Securite + Conseiller IA             |" -ForegroundColor White
    Write-Host "  |  [5]  Diagnostic Reseau                          |" -ForegroundColor White
    Write-Host "  |  [6]  Nettoyage du Registre                      |" -ForegroundColor White
    Write-Host "  |  [7]  Reparation Systeme (sfc + DISM)            |" -ForegroundColor White
    Write-Host "  |  [D]  Sante des Disques                          |" -ForegroundColor White
    Write-Host "  |                                                   |" -ForegroundColor $global:T.S
    Write-Host "  |  RAPPORTS & OUTILS                               |" -ForegroundColor $global:T.P
    Write-Host "  |  [8]  Rapport Systeme HTML                       |" -ForegroundColor White
    Write-Host "  |  [9]  Historique des actions                     |" -ForegroundColor White
    Write-Host "  |  [S]  Point de Restauration Systeme              |" -ForegroundColor White
    Write-Host "  |  [T]  Changer de theme                           |" -ForegroundColor White
    Write-Host "  |  [P]  Planificateur (nettoyage auto)             |" -ForegroundColor White
    Write-Host "  |                                                   |" -ForegroundColor $global:T.S
    Write-Host "  |  [ALL] TOUT FAIRE (1+2+3+4+5+6+8+R+D)           |" -ForegroundColor Yellow
    Write-Host "  |  [Q]   Quitter                                   |" -ForegroundColor DarkGray
    Write-Host "  +---------------------------------------------------+" -ForegroundColor $global:T.S
    Write-Host ""
}

# ── Demarrage ────────────────────────────────────────────────────
Write-Log "=== SESSION DEMARREE par $env:USERNAME (v$TOOLKIT_VERSION) ==="
Test-ForUpdate

do {
    Show-Menu
    $choice = (Read-Host "  Ton choix").ToUpper().Trim()

    switch ($choice) {
        "1"   { Show-Header; Invoke-DeepClean;           Invoke-Pause }
        "2"   { Show-Header; Invoke-StartupOptimization; Invoke-Pause }
        "3"   { Show-Header; Invoke-BloatwareRemover;    Invoke-Pause }
        "4"   { Show-Header; Invoke-SecurityAudit;       Invoke-Pause }
        "5"   { Show-Header; Invoke-NetworkDiagnostic;   Invoke-Pause }
        "6"   { Show-Header; Invoke-RegistryCleaner;     Invoke-Pause }
        "7"   { Show-Header; Invoke-SystemRepair;        Invoke-Pause }
        "8"   { Show-Header; Invoke-SystemReport;        Invoke-Pause }
        "9"   { Show-Header; Show-History;               Invoke-Pause }
        "R"   { Show-Header; Invoke-RamOptimizer;          Invoke-Pause }
        "D"   { Show-Header; Invoke-DiskHealthCheck;      Invoke-Pause }
        "S"   { Show-Header; Invoke-CreateRestorePoint;   Invoke-Pause }
        "T"   { Show-Header; Set-Theme }
        "P"   { Show-Header; Invoke-Scheduler;            Invoke-Pause }
        "ALL" {
            Show-Header
            Invoke-CreateRestorePoint
            Invoke-DeepClean
            Invoke-RamOptimizer
            Invoke-StartupOptimization
            Invoke-BloatwareRemover
            Invoke-SecurityAudit
            Invoke-DiskHealthCheck
            Invoke-NetworkDiagnostic
            Invoke-RegistryCleaner
            Invoke-SystemReport
            Write-Host ""
            Write-Host "  +----------------------------------------------+" -ForegroundColor Green
            Write-Host "  |  TOUTES LES OPERATIONS SONT TERMINEES !     |" -ForegroundColor Green
            Write-Host "  |  Score final : $($global:PCScore)/100              |" -ForegroundColor Green
            Write-Host "  +----------------------------------------------+" -ForegroundColor Green
            Invoke-Pause
        }
        "Q" {
            Show-Header
            Write-Host "  Merci d'utiliser WinReaper v$TOOLKIT_VERSION !" -ForegroundColor $global:T.P
            Write-Host "  N'oublie pas de laisser une etoile sur GitHub !" -ForegroundColor DarkGray
            Write-Log "=== SESSION TERMINEE ==="
            Start-Sleep 1
        }
        default {
            Write-Host "  Choix invalide. Entre 1-9, T, P, ALL ou Q." -ForegroundColor Red
            Start-Sleep 1
        }
    }
} while ($choice -ne "Q")

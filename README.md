# WinReaper — Suite PowerShell v3.0

![PowerShell](https://img.shields.io/badge/PowerShell-5.1%2B-blue?logo=powershell&logoColor=white)
![Windows](https://img.shields.io/badge/Windows-10%2F11-0078D6?logo=windows&logoColor=white)
![License](https://img.shields.io/badge/License-MIT-green?logo=opensourceinitiative)
![Version](https://img.shields.io/badge/Version-3.0-orange)
![Free](https://img.shields.io/badge/Price-Free-brightgreen)

> **FR** | Suite d'outils PowerShell tout-en-un pour nettoyer, optimiser, auditer et reparer votre PC Windows — avec IA integree et score de sante.

> **EN** | All-in-one PowerShell toolkit to clean, optimize, audit and repair your Windows PC — with built-in AI advisor and health score.

---

## Preview

```
  ================================================================
    _____   _____   _______   ____    ____   _   _  _  _______
   |  __ \ / ____| |__   __| / __ \  / __ \ | | | || ||__   __|
   | |__) | |          | |   | |  | || |  | || | | || |   | |
   | |    | |____      | |   | |__| || |__| || |_| || |   | |
   |_|     \_____|     |_|    \____/  \____/  \___/ |_|   |_|
   v3.0                                        Theme : Bleu
  ================================================================
   Utilisateur : BLVCK   |   PC : BLVCK-PC
   Score sante : 94/100  [Excellent]
  ================================================================

  MENU PRINCIPAL

  +---------------------------------------------------+
  |  NETTOYAGE & OPTIMISATION                        |
  |  [1]  Nettoyage Profond                          |
  |  [2]  Optimisation du Demarrage                  |
  |  [3]  Suppression Bloatware                      |
  |  [R]  Optimiseur RAM                             |
  |                                                   |
  |  ANALYSE & SECURITE                              |
  |  [4]  Audit Securite + Conseiller IA             |
  |  [5]  Diagnostic Reseau                          |
  |  [6]  Nettoyage du Registre                      |
  |  [7]  Reparation Systeme (sfc + DISM)            |
  |  [D]  Sante des Disques                          |
  |                                                   |
  |  RAPPORTS & OUTILS                               |
  |  [8]  Rapport Systeme HTML                       |
  |  [9]  Historique des actions                     |
  |  [S]  Point de Restauration Systeme              |
  |  [T]  Changer de theme                           |
  |  [P]  Planificateur (nettoyage auto)             |
  |                                                   |
  |  [ALL] TOUT FAIRE (1+2+3+4+5+6+8+R+D)           |
  |  [Q]   Quitter                                   |
  +---------------------------------------------------+
```

---

## Fonctionnalites / Features

### FR — Ce que fait WinReaper

| Module | Description |
|--------|-------------|
| Nettoyage Profond | Temp, cache, corbeille, logs, Windows Update, Prefetch |
| Optimisation Demarrage | Desactive 10+ services inutiles, optimise les effets visuels |
| Suppression Bloatware | Supprime 30+ apps preinstallees (Xbox, Candy Crush, etc.) |
| Optimiseur RAM | Vide DNS, presse-papiers, optimise les processus |
| Audit Securite + IA | Defender, pare-feu, disques, RAM, comptes — score /100 + conseils |
| Diagnostic Reseau | IP, ping, DNS, ports suspects |
| Nettoyage Registre | Entrees orphelines, MUI cache |
| Reparation Systeme | sfc /scannow + DISM complet |
| Sante des Disques | Etat physique SSD/HDD/NVMe, partitions |
| Rapport HTML | Rapport complet avec score, CPU, RAM, disques |
| Point de Restauration | Cree un point de retour avant modifications |
| Planificateur | Nettoyage automatique hebdo/mensuel a 3h du matin |
| Themes | 4 themes de couleurs (Bleu, Vert, Rouge, Violet) |
| Historique | Journal mensuel de toutes les operations |

### EN — What WinReaper does

| Module | Description |
|--------|-------------|
| Deep Clean | Temp files, cache, recycle bin, logs, Windows Update, Prefetch |
| Startup Optimizer | Disables 10+ unnecessary services, optimizes visual effects |
| Bloatware Remover | Removes 30+ preinstalled apps (Xbox, Candy Crush, etc.) |
| RAM Optimizer | Flushes DNS, clipboard, optimizes process working sets |
| Security Audit + AI | Defender, firewall, disks, RAM, accounts — score /100 + tips |
| Network Diagnostic | IP, ping, DNS resolution, suspicious ports |
| Registry Cleaner | Orphaned startup entries, MUI cache |
| System Repair | sfc /scannow + full DISM pipeline |
| Disk Health | Physical SSD/HDD/NVMe status, partition bars |
| HTML Report | Full system report with score, CPU, RAM, disks |
| Restore Point | Creates a Windows restore point before changes |
| Scheduler | Auto-clean weekly/monthly at 3:00 AM (silent mode) |
| Themes | 4 color themes (Blue, Green, Red, Purple) |
| History | Monthly log of all operations |

---

## Installation

### FR
1. Clique sur **Code > Download ZIP**
2. Extrais le dossier ou tu veux (Bureau recommande)
3. Double-clique sur **`LANCER WinReaper.bat`**

Le script s'eleve automatiquement en administrateur.

### EN
1. Click **Code > Download ZIP**
2. Extract anywhere (Desktop recommended)
3. Double-click **`LANCER WinReaper.bat`**

The script auto-elevates to administrator.

### Git Clone
```bash
git clone https://github.com/ton-compte/winreaper.git
cd winreaper
```

### PowerShell direct
```powershell
Set-ExecutionPolicy -Scope CurrentUser -ExecutionPolicy RemoteSigned
.\WinReaper.ps1
```

### Silent mode (scheduled tasks / background)
```powershell
.\WinReaper.ps1 -Silent
```

---

## Structure

```
WinReaper/
├── WinReaper.ps1            Main script (all-in-one, no dependencies)
├── LANCER WinReaper.bat     Launcher with auto-admin elevation
├── README.md                This file
├── LICENSE                  MIT License
├── CHANGELOG.md             Version history
├── .gitignore               Git exclusions
└── logs/
    └── history_YYYY-MM.log  Monthly operation log (auto-generated)
```

---

## Compatibilite / Compatibility

| System | Status |
|--------|--------|
| Windows 11 | Fully supported |
| Windows 10 | Fully supported |
| Windows 8.1 | Partial |
| PowerShell 5.1+ | Required |
| PowerShell 7+ | Compatible |

---

## Securite / Security

- Le script ne modifie **aucun fichier personnel**
- Aucune connexion internet requise (sauf auto-update optionnel)
- Aucune donnee envoyee a l'exterieur — 100% local
- Code source entierement lisible et ouvert
- Cree un point de restauration avant toute modification majeure

---

## Contribuer / Contributing

Contributions are welcome!

1. Fork the project
2. Create your branch: `git checkout -b feature/my-feature`
3. Commit: `git commit -m "Add: my feature"`
4. Push: `git push origin feature/my-feature`
5. Open a Pull Request

**Ideas / Idees:**
- English translation of all UI strings
- macOS / Linux support via PowerShell Core
- GPU temperature monitoring
- Wi-Fi diagnostic module
- Driver update checker
- Dark/light HTML report toggle

---

## License

MIT License — free to use, modify and distribute.
See [LICENSE](LICENSE) for details.

---

## Auteur / Author

Made with passion by **BLVCK-C13**

Si ce projet t'a aide, laisse une **etoile** sur GitHub!
If this helped you, please give it a **star** on GitHub!

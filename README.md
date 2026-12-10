# PowerShell Workstation Baseline

A practical PowerShell toolkit for network engineers and MSP technicians who
prepare, standardize, inventory, and troubleshoot Windows workstations.

The scripts are modular. Run the full baseline, or run only the step needed for
a ticket. Mutating scripts support `-WhatIf`, require elevation, and avoid
silent destructive defaults.

## What is included

| Script | Purpose |
| --- | --- |
| `00-Invoke-WorkstationBaseline.ps1` | Runs the baseline in sequence and exports inventory and compliance reports |
| `01-Remove-DellBloatware.ps1` | Removes Dell SupportAssist, Digital Delivery, Customer Connect, Mobile Connect, Optimizer, and similar bloat |
| `02-Remove-WindowsBloatware.ps1` | Removes consumer Windows apps while preserving core workstation tools |
| `03-Set-WorkstationPowerSettings.ps1` | Sets power plan, display, sleep, hibernate, disk, USB, and PCIe power behavior |
| `04-Disable-WindowsFirewall.ps1` | Backs up firewall profile state, then disables selected profiles |
| `05-Enable-WindowsFirewall.ps1` | Re-enables selected firewall profiles |
| `06-Set-NetworkBaseline.ps1` | Optional network category, DNS, ICMP, LLMNR, SMBv1, and IPv6 binding controls |
| `07-Get-WorkstationInventory.ps1` | Exports hardware, OS, disk, network, TPM, Secure Boot, BitLocker, and firewall inventory |
| `08-Test-NetworkConnectivity.ps1` | Tests gateway, DNS, ping targets, and TCP services |
| `09-Set-RemoteManagementBaseline.ps1` | Optional RDP with NLA and WinRM configuration |
| `10-Install-NetworkEngineerTools.ps1` | Installs PowerShell 7, VS Code, Git, Wireshark, Nmap, PuTTY, and Sysinternals with winget |
| `11-Set-WindowsUpdateBaseline.ps1` | Sets active hours, reports reboot state, and optionally starts a scan |
| `12-Export-BaselineComplianceReport.ps1` | Exports a post-build compliance snapshot |
| `13-Set-WorkstationIdentity.ps1` | Sets computer name, time zone, and optional domain membership |

## Requirements

- Windows 10 or Windows 11
- Windows PowerShell 5.1 or PowerShell 7
- Local administrator rights for configuration scripts
- Microsoft App Installer / winget for the optional tool installer

## Quick start

Open PowerShell as administrator, move into the repository, and preview first:

```powershell
Set-ExecutionPolicy -Scope Process -ExecutionPolicy Bypass
cd .\powershell-workstation-baseline
.\scripts\00-Invoke-WorkstationBaseline.ps1 -WhatIf
```

Run the default baseline:

```powershell
.\scripts\00-Invoke-WorkstationBaseline.ps1 -CreateRestorePoint -Confirm:$false
```

The default run removes Dell and Windows consumer bloat, applies High
Performance power settings, disables USB selective suspend and PCIe link-state
power management, then exports inventory and compliance JSON files to:

```text
C:\ProgramData\WorkstationBaseline
```

## Windows Firewall

Firewall changes are deliberately opt-in. The orchestrator does not disable
Windows Firewall unless `-DisableFirewall` is supplied:

```powershell
.\scripts\00-Invoke-WorkstationBaseline.ps1 -DisableFirewall -Confirm:$false
```

Or run the dedicated script:

```powershell
.\scripts\04-Disable-WindowsFirewall.ps1 -Profile Domain,Private,Public -Confirm:$false
```

The dedicated script saves the prior profile state to JSON before changing it.
Re-enable profiles with:

```powershell
.\scripts\05-Enable-WindowsFirewall.ps1 -Confirm:$false
```

Use targeted inbound rules instead of disabling the firewall whenever the
environment allows it. Only disable profiles where the workstation standard,
network design, and security policy explicitly require it.

## Useful examples

Remove only Dell bloat, keeping Dell Optimizer:

```powershell
.\scripts\01-Remove-DellBloatware.ps1 -KeepDellOptimizer -Confirm:$false
```

Use Balanced power with a 30-minute plugged-in sleep timeout:

```powershell
.\scripts\03-Set-WorkstationPowerSettings.ps1 -Plan Balanced -AcSleepMinutes 30
```

Set DNS and harden legacy name-resolution protocols:

```powershell
.\scripts\06-Set-NetworkBaseline.ps1 `
  -DnsServerAddresses 10.0.0.10,10.0.0.11 `
  -DisableLlmnr `
  -DisableSmb1
```

Collect inventory for a ticket:

```powershell
.\scripts\07-Get-WorkstationInventory.ps1 `
  -OutputPath C:\Temp\$env:COMPUTERNAME-inventory.json `
  -IncludeInstalledPrograms
```

Test gateway, DNS, and domain services:

```powershell
.\scripts\08-Test-NetworkConnectivity.ps1 `
  -DnsName intranet.contoso.com `
  -TcpTarget dc01.contoso.com:389,dc01.contoso.com:445,fileserver01.contoso.com:445
```

Install the network engineer toolset:

```powershell
.\scripts\10-Install-NetworkEngineerTools.ps1 -Confirm:$false
```

## Design rules

- Preview with `-WhatIf` before production use.
- Test on one workstation model before fleet deployment.
- Dell drivers, firmware, Dell Command | Update, and Dell Command | Configure
  are preserved by default.
- Microsoft Store, Windows Terminal, Calculator, Photos, Snipping Tool, work
  Teams, and security components are preserved by the Windows debloat script.
- IPv6, RDP, WinRM, domain join, and firewall changes are explicit opt-ins.
- No credentials, customer names, IP plans, or environment secrets belong in
  this repository.

## Validation

Parse every script without executing it:

```powershell
.\tests\Validate-Scripts.ps1
```

## License

MIT. See [LICENSE](LICENSE).

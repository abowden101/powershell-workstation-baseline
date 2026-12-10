# Safety and deployment notes

## Before deployment

1. Test on one representative workstation.
2. Run each mutating script with `-WhatIf`.
3. Confirm the debloat lists against the applications your organization uses.
4. Create a restore point or confirm the workstation can be reimaged.
5. Record the pre-change inventory and firewall state.
6. Deploy through your RMM or management platform in a small pilot group.

## High-impact controls

### Windows Firewall

Disabling firewall profiles removes a host-level control. Prefer scoped
inbound rules for RDP, WinRM, file sharing, management agents, and line-of-
business applications. If policy requires disabled profiles, document the
compensating controls: perimeter firewall, network segmentation, endpoint
protection, patching, and restricted local administrator access.

### Debloat

Appx removal affects installed packages and provisioned packages. Provisioned
removal prevents the app from being installed automatically for new profiles.
Review specialized workstations before removing Xbox, Teams consumer, Quick
Assist, Power Automate Desktop, or vendor utilities.

Dell Command | Update is preserved by default because it remains useful for
driver, BIOS, and firmware maintenance. Remove it only when another platform
fully owns Dell updates.

### Network changes

- DNS changes can break Active Directory, VPN, and split-horizon name
  resolution if the wrong servers are assigned.
- Disabling IPv6 bindings can break Windows features and some applications.
- Disabling SMBv1 is recommended, but old scanners, NAS devices, and legacy
  applications may still depend on it.
- LLMNR disablement should be tested where local name resolution is used.

### Remote management

- Keep RDP Network Level Authentication enabled.
- Restrict RDP and WinRM by firewall scope, group policy, VPN, or jump host.
- Avoid broad WinRM TrustedHosts values, especially `*`, outside isolated labs.
- Domain-join credentials are prompted interactively and must never be stored
  in scripts, transcripts, tickets, or source control.

## Rollback

- Re-enable firewall profiles with `05-Enable-WindowsFirewall.ps1`.
- Reinstall removed Appx packages from Microsoft Store or your software catalog.
- Reinstall Dell utilities from Dell support or your RMM software library.
- Restore power settings by selecting the prior plan in Windows Settings or
  with `powercfg /setactive`.
- Use the JSON inventory, compliance report, transcript, and firewall-state
  backup in `C:\ProgramData\WorkstationBaseline` to document the change.

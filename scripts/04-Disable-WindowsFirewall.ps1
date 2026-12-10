<#
.SYNOPSIS
Disables selected Windows Defender Firewall profiles.

.DESCRIPTION
Saves the current profile state to JSON, then disables the selected profiles.
This is intentionally explicit and high-impact. Use it only where the
workstation standard, network design, and security policy require it, such as
behind a managed perimeter firewall with compensating endpoint controls.

Prefer targeted inbound rules over disabling the firewall when possible.

.EXAMPLE
.\04-Disable-WindowsFirewall.ps1 -WhatIf

.EXAMPLE
.\04-Disable-WindowsFirewall.ps1 -Profile Domain,Private -Confirm:$false
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidateSet('Domain', 'Private', 'Public')]
    [string[]]$Profile = @('Domain', 'Private', 'Public'),

    [string]$StateBackupPath
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

$currentState = Get-NetFirewallProfile -Profile $Profile |
    Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction,
        AllowInboundRules, AllowLocalFirewallRules, AllowLocalIPsecRules,
        NotifyOnListen, EnableStealthModeForIPsec, LogFileName,
        LogMaxSizeKilobytes, LogAllowed, LogBlocked, LogIgnored

if (-not $StateBackupPath) {
    $outputDirectory = Get-BaselineOutputDirectory
    $StateBackupPath = Join-Path $outputDirectory ("firewall-state-{0}.json" -f (Get-Date -Format 'yyyyMMdd-HHmmss'))
}

if ($PSCmdlet.ShouldProcess($StateBackupPath, 'Save current firewall profile state')) {
    $parent = Split-Path -Parent $StateBackupPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $currentState | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $StateBackupPath -Encoding UTF8
    Write-BaselineLog "Saved prior firewall state to $StateBackupPath"
}

foreach ($profileName in $Profile) {
    if ($PSCmdlet.ShouldProcess($profileName, 'Disable Windows Defender Firewall profile')) {
        Set-NetFirewallProfile -Profile $profileName -Enabled False
        Write-BaselineLog "Disabled firewall profile: $profileName" -Level Warning
    }
}

Get-NetFirewallProfile -Profile $Profile |
    Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction |
    Format-Table -AutoSize

<#
.SYNOPSIS
Re-enables Windows Defender Firewall profiles.

.EXAMPLE
.\05-Enable-WindowsFirewall.ps1 -Confirm:$false
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [ValidateSet('Domain', 'Private', 'Public')]
    [string[]]$Profile = @('Domain', 'Private', 'Public')
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

foreach ($profileName in $Profile) {
    if ($PSCmdlet.ShouldProcess($profileName, 'Enable Windows Defender Firewall profile')) {
        Set-NetFirewallProfile -Profile $profileName -Enabled True
        Write-BaselineLog "Enabled firewall profile: $profileName" -Level Success
    }
}

Get-NetFirewallProfile -Profile $Profile |
    Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction |
    Format-Table -AutoSize

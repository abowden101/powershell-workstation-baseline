<#
.SYNOPSIS
Configures optional RDP and WinRM remote management.

.DESCRIPTION
All changes are opt-in. RDP Network Level Authentication stays enabled.
WinRM TrustedHosts is changed only when explicit hosts are supplied.

.EXAMPLE
.\09-Set-RemoteManagementBaseline.ps1 -EnableRdp -EnableWinRm
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [switch]$EnableRdp,
    [switch]$DisableRdp,
    [switch]$EnableWinRm,
    [string[]]$WinRmTrustedHosts
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

if ($EnableRdp -and $DisableRdp) {
    throw 'Choose either -EnableRdp or -DisableRdp, not both.'
}

if ($EnableRdp) {
    Set-RegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' `
        -Name 'fDenyTSConnections' -Value 0 -Type DWord
    Set-RegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server\WinStations\RDP-Tcp' `
        -Name 'UserAuthentication' -Value 1 -Type DWord

    if ($PSCmdlet.ShouldProcess('Remote Desktop firewall rule group', 'Enable')) {
        Enable-NetFirewallRule -DisplayGroup 'Remote Desktop' -ErrorAction SilentlyContinue
    }

    if ($PSCmdlet.ShouldProcess('TermService', 'Set startup type to Automatic and start service')) {
        Set-Service -Name TermService -StartupType Automatic
        Start-Service -Name TermService -ErrorAction SilentlyContinue
    }

    Write-BaselineLog 'RDP enabled with Network Level Authentication.' -Level Success
}

if ($DisableRdp) {
    Set-RegistryValue -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' `
        -Name 'fDenyTSConnections' -Value 1 -Type DWord
    Write-BaselineLog 'RDP disabled.' -Level Warning
}

if ($EnableWinRm) {
    if ($PSCmdlet.ShouldProcess('WinRM', 'Enable PowerShell remoting')) {
        Enable-PSRemoting -Force -SkipNetworkProfileCheck | Out-Null
        Set-Service -Name WinRM -StartupType Automatic
        Start-Service -Name WinRM
    }
    Write-BaselineLog 'WinRM enabled.' -Level Success
}

if ($WinRmTrustedHosts) {
    $value = $WinRmTrustedHosts -join ','
    if ($PSCmdlet.ShouldProcess('WSMan TrustedHosts', "Set to $value")) {
        Set-Item -Path WSMan:\localhost\Client\TrustedHosts -Value $value -Force
    }
    Write-BaselineLog "WinRM TrustedHosts set to $value" -Level Warning
}

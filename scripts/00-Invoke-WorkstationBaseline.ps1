<#
.SYNOPSIS
Runs the workstation baseline in a controlled sequence.

.DESCRIPTION
Default run:
- Dell bloatware removal
- Windows consumer bloatware removal
- High Performance power settings
- Inventory export
- Compliance report export

Windows Firewall is not disabled unless -DisableFirewall is explicitly used.
Network, remote management, tools, and Windows Update changes are also opt-in.

.EXAMPLE
.\00-Invoke-WorkstationBaseline.ps1 -WhatIf

.EXAMPLE
.\00-Invoke-WorkstationBaseline.ps1 -DisableFirewall -Confirm:$false

.EXAMPLE
.\00-Invoke-WorkstationBaseline.ps1 -CreateRestorePoint -InstallTools -EnableRdp -EnableWinRm
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [switch]$SkipDellDebloat,
    [switch]$SkipWindowsDebloat,
    [switch]$SkipPowerSettings,
    [switch]$DisableFirewall,
    [switch]$ConfigureNetwork,
    [switch]$EnableRdp,
    [switch]$EnableWinRm,
    [switch]$InstallTools,
    [switch]$ConfigureWindowsUpdate,
    [switch]$CreateRestorePoint,
    [string]$OutputDirectory
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

$output = Get-BaselineOutputDirectory -Path $OutputDirectory
$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$transcriptPath = Join-Path $output "baseline-$timestamp.log"

if (-not $WhatIfPreference) {
    Start-Transcript -Path $transcriptPath -Append | Out-Null
}

try {
    Write-BaselineLog "Starting workstation baseline on $env:COMPUTERNAME"
    Write-BaselineLog "Output directory: $output"

    if ($CreateRestorePoint) {
        if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Create system restore point')) {
            try {
                Enable-ComputerRestore -Drive $env:SystemDrive -ErrorAction SilentlyContinue
                Checkpoint-Computer -Description "Before workstation baseline $timestamp" `
                    -RestorePointType MODIFY_SETTINGS -ErrorAction Stop
                Write-BaselineLog 'System restore point created.' -Level Success
            }
            catch {
                Write-BaselineLog "Restore point was not created: $($_.Exception.Message)" -Level Warning
            }
        }
    }

    $common = @{}
    if ($WhatIfPreference) { $common.WhatIf = $true }
    if ($ConfirmPreference -eq 'None') { $common.Confirm = $false }

    if (-not $SkipDellDebloat) {
        & (Join-Path $PSScriptRoot '01-Remove-DellBloatware.ps1') @common
    }

    if (-not $SkipWindowsDebloat) {
        & (Join-Path $PSScriptRoot '02-Remove-WindowsBloatware.ps1') @common
    }

    if (-not $SkipPowerSettings) {
        & (Join-Path $PSScriptRoot '03-Set-WorkstationPowerSettings.ps1') `
            -DisableUsbSelectiveSuspend -DisablePcieLinkStatePowerManagement @common
    }

    if ($DisableFirewall) {
        & (Join-Path $PSScriptRoot '04-Disable-WindowsFirewall.ps1') @common
    }
    else {
        Write-BaselineLog 'Windows Firewall left unchanged. Use -DisableFirewall only where policy requires it.'
    }

    if ($ConfigureNetwork) {
        & (Join-Path $PSScriptRoot '06-Set-NetworkBaseline.ps1') `
            -NetworkCategory Private -AllowIcmpEcho -FlushDnsCache @common
    }

    if ($EnableRdp -or $EnableWinRm) {
        & (Join-Path $PSScriptRoot '09-Set-RemoteManagementBaseline.ps1') `
            -EnableRdp:$EnableRdp -EnableWinRm:$EnableWinRm @common
    }

    if ($InstallTools) {
        & (Join-Path $PSScriptRoot '10-Install-NetworkEngineerTools.ps1') @common
    }

    if ($ConfigureWindowsUpdate) {
        & (Join-Path $PSScriptRoot '11-Set-WindowsUpdateBaseline.ps1') -StartScan @common
    }

    if (-not $WhatIfPreference) {
        & (Join-Path $PSScriptRoot '07-Get-WorkstationInventory.ps1') `
            -OutputPath (Join-Path $output "inventory-$timestamp.json") | Out-Null

        & (Join-Path $PSScriptRoot '12-Export-BaselineComplianceReport.ps1') `
            -OutputPath (Join-Path $output "compliance-$timestamp.json") | Out-Null
    }

    Write-BaselineLog 'Workstation baseline complete. Review the transcript and reports before handoff.' -Level Success
}
finally {
    if (-not $WhatIfPreference) {
        try { Stop-Transcript | Out-Null } catch { }
    }
}

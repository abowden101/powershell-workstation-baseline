<#
.SYNOPSIS
Sets Windows Update active hours and optionally starts an update scan.

.DESCRIPTION
This script does not install third-party modules and does not force updates.
It configures active hours through the Windows Update UX policy registry keys,
reports reboot-pending state, and can trigger a scan with UsoClient.

.EXAMPLE
.\11-Set-WindowsUpdateBaseline.ps1 -ActiveHoursStart 7 -ActiveHoursEnd 19 -StartScan
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [ValidateRange(0, 23)][int]$ActiveHoursStart = 7,
    [ValidateRange(0, 23)][int]$ActiveHoursEnd = 19,
    [switch]$StartScan
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

if ($ActiveHoursStart -eq $ActiveHoursEnd) {
    throw 'Active hours start and end cannot be the same hour.'
}

$path = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\UX\Settings'
Set-RegistryValue -Path $path -Name 'ActiveHoursStart' -Value $ActiveHoursStart -Type DWord
Set-RegistryValue -Path $path -Name 'ActiveHoursEnd' -Value $ActiveHoursEnd -Type DWord
Set-RegistryValue -Path $path -Name 'IsActiveHoursEnabled' -Value 1 -Type DWord

$rebootRequired = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
Write-BaselineLog "Windows Update active hours: $ActiveHoursStart`:00 to $ActiveHoursEnd`:00"
Write-BaselineLog "Reboot required: $rebootRequired"

if ($StartScan -and $PSCmdlet.ShouldProcess('Windows Update', 'Start update scan')) {
    & "$env:SystemRoot\System32\UsoClient.exe" StartScan
    Write-BaselineLog 'Windows Update scan requested.'
}

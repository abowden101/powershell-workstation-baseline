<#
.SYNOPSIS
Exports a workstation baseline compliance report.

.DESCRIPTION
Checks power plan, firewall profile state, known bloatware presence, disk
free space, reboot state, RDP, WinRM, and network configuration. The report
is informational and does not change the workstation.

.EXAMPLE
.\12-Export-BaselineComplianceReport.ps1 -OutputPath C:\Temp\baseline-report.json
#>
[CmdletBinding()]
param(
    [string]$OutputPath,
    [ValidateRange(1, 99)][int]$MinimumFreeDiskPercent = 15
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force

$bloatNames = @(
    'Dell SupportAssist',
    'Dell Digital Delivery',
    'Dell Customer Connect',
    'Dell Mobile Connect',
    'Dell Optimizer'
)

$installed = Get-InstalledPrograms
$foundBloat = @($installed | Where-Object {
    $name = $_.DisplayName
    @($bloatNames | Where-Object { $name -like "*$_*" }).Count -gt 0
} | Select-Object DisplayName, DisplayVersion)

$disks = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' | ForEach-Object {
    $freePercent = if ($_.Size) { [math]::Round(($_.FreeSpace / $_.Size) * 100, 2) } else { 0 }
    [pscustomobject]@{
        DeviceID     = $_.DeviceID
        SizeGB       = [math]::Round($_.Size / 1GB, 2)
        FreeGB       = [math]::Round($_.FreeSpace / 1GB, 2)
        FreePercent  = $freePercent
        MeetsMinimum = $freePercent -ge $MinimumFreeDiskPercent
    }
})

$rdpDenied = (Get-ItemProperty `
    -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Terminal Server' `
    -Name fDenyTSConnections -ErrorAction SilentlyContinue).fDenyTSConnections

$winRm = Get-Service -Name WinRM -ErrorAction SilentlyContinue

$report = [ordered]@{
    CollectedAt       = (Get-Date).ToString('o')
    ComputerName      = $env:COMPUTERNAME
    PowerPlan         = (& powercfg.exe /getactivescheme)
    FirewallProfiles  = @(Get-NetFirewallProfile |
        Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction)
    KnownBloatware    = $foundBloat
    Disks             = $disks
    RebootRequired    = Test-Path 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired'
    RdpEnabled        = ($rdpDenied -eq 0)
    WinRmStatus       = if ($winRm) { $winRm.Status.ToString() } else { 'NotFound' }
    WinRmStartType    = if ($winRm) { $winRm.StartType.ToString() } else { 'NotFound' }
    NetworkAdapters   = @(Get-NetAdapter -Physical |
        Select-Object Name, InterfaceDescription, Status, MacAddress, LinkSpeed)
}

if ($OutputPath) {
    $parent = Split-Path -Parent $OutputPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $report | ConvertTo-Json -Depth 7 | Set-Content -LiteralPath $OutputPath -Encoding UTF8
    Write-BaselineLog "Compliance report written to $OutputPath" -Level Success
}

[pscustomobject]$report

<#
.SYNOPSIS
Applies workstation power settings for managed office PCs.

.DESCRIPTION
Activates the selected Windows power plan and configures display, sleep,
hibernation, disk, USB selective suspend, and PCIe link-state settings.

Defaults keep a plugged-in workstation awake while still turning the display
off after 15 minutes. Battery settings are more conservative.

.EXAMPLE
.\03-Set-WorkstationPowerSettings.ps1

.EXAMPLE
.\03-Set-WorkstationPowerSettings.ps1 -Plan Balanced -AcSleepMinutes 30
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [ValidateSet('HighPerformance', 'Balanced', 'UltimatePerformance')]
    [string]$Plan = 'HighPerformance',

    [ValidateRange(0, 1440)][int]$AcDisplayMinutes = 15,
    [ValidateRange(0, 1440)][int]$DcDisplayMinutes = 10,
    [ValidateRange(0, 1440)][int]$AcSleepMinutes = 0,
    [ValidateRange(0, 1440)][int]$DcSleepMinutes = 30,
    [ValidateRange(0, 1440)][int]$AcHibernateMinutes = 0,
    [ValidateRange(0, 1440)][int]$DcHibernateMinutes = 0,
    [ValidateRange(0, 1440)][int]$AcDiskMinutes = 0,
    [ValidateRange(0, 1440)][int]$DcDiskMinutes = 0,

    [switch]$DisableUsbSelectiveSuspend,
    [switch]$DisablePcieLinkStatePowerManagement,
    [switch]$DisableFastStartup
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

$planGuids = @{
    HighPerformance     = '8c5e7fda-e8bf-4a96-9a85-a6e23a8c635c'
    Balanced            = '381b4222-f694-41f0-9685-ff5bb260df2e'
    UltimatePerformance = 'e9a42b02-d5df-448d-aa00-03f14749eb61'
}

function Invoke-PowerCfg {
    [CmdletBinding(SupportsShouldProcess)]
    param([Parameter(Mandatory)][string[]]$Arguments)

    if ($PSCmdlet.ShouldProcess("powercfg $($Arguments -join ' ')", 'Apply power setting')) {
        & powercfg.exe @Arguments
        if ($LASTEXITCODE -ne 0) {
            throw "powercfg failed with exit code $LASTEXITCODE`: $($Arguments -join ' ')"
        }
    }
}

$planGuid = $planGuids[$Plan]

if ($Plan -eq 'UltimatePerformance') {
    $availablePlans = & powercfg.exe /list
    if (($availablePlans -join "`n") -notmatch [regex]::Escape($planGuid)) {
        Invoke-PowerCfg -Arguments @('/duplicatescheme', $planGuid)
    }
}

Invoke-PowerCfg -Arguments @('/setactive', $planGuid)
Invoke-PowerCfg -Arguments @('/change', 'monitor-timeout-ac', $AcDisplayMinutes)
Invoke-PowerCfg -Arguments @('/change', 'monitor-timeout-dc', $DcDisplayMinutes)
Invoke-PowerCfg -Arguments @('/change', 'standby-timeout-ac', $AcSleepMinutes)
Invoke-PowerCfg -Arguments @('/change', 'standby-timeout-dc', $DcSleepMinutes)
Invoke-PowerCfg -Arguments @('/change', 'hibernate-timeout-ac', $AcHibernateMinutes)
Invoke-PowerCfg -Arguments @('/change', 'hibernate-timeout-dc', $DcHibernateMinutes)
Invoke-PowerCfg -Arguments @('/change', 'disk-timeout-ac', $AcDiskMinutes)
Invoke-PowerCfg -Arguments @('/change', 'disk-timeout-dc', $DcDiskMinutes)

if ($DisableUsbSelectiveSuspend) {
    $usbSubgroup = '2a737441-1930-4402-8d77-b2bebba308a3'
    $usbSetting = '48e6b7a6-50f5-4782-a5d4-53bb8f07e226'
    Invoke-PowerCfg -Arguments @('/setacvalueindex', 'SCHEME_CURRENT', $usbSubgroup, $usbSetting, '0')
    Invoke-PowerCfg -Arguments @('/setdcvalueindex', 'SCHEME_CURRENT', $usbSubgroup, $usbSetting, '0')
    Invoke-PowerCfg -Arguments @('/setactive', 'SCHEME_CURRENT')
}

if ($DisablePcieLinkStatePowerManagement) {
    $pcieSubgroup = '501a4d13-42af-4429-9fd1-a8218c268e20'
    $pcieSetting = 'ee12f906-d277-404b-b6da-e5fa1a576df5'
    Invoke-PowerCfg -Arguments @('/setacvalueindex', 'SCHEME_CURRENT', $pcieSubgroup, $pcieSetting, '0')
    Invoke-PowerCfg -Arguments @('/setdcvalueindex', 'SCHEME_CURRENT', $pcieSubgroup, $pcieSetting, '0')
    Invoke-PowerCfg -Arguments @('/setactive', 'SCHEME_CURRENT')
}

if ($DisableFastStartup) {
    Set-RegistryValue `
        -Path 'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Power' `
        -Name 'HiberbootEnabled' -Value 0 -Type DWord
}

Write-BaselineLog "Power baseline applied: $Plan. A timeout of 0 means never." -Level Success
& powercfg.exe /getactivescheme

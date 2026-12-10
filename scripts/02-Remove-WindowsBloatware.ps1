<#
.SYNOPSIS
Removes common consumer Windows Appx bloatware.

.DESCRIPTION
Removes installed and provisioned consumer apps while preserving Microsoft
Store, Windows Terminal, Calculator, Photos, Snipping Tool, company portal,
security components, and other core workstation tools.

Review the list before using this on specialized workstations. Use -WhatIf first.

.EXAMPLE
.\02-Remove-WindowsBloatware.ps1 -WhatIf
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [string[]]$AdditionalPackageNames = @(),
    [switch]$KeepXbox,
    [switch]$KeepTeamsConsumer
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

$packageNames = @(
    'Clipchamp.Clipchamp',
    'Microsoft.BingNews',
    'Microsoft.BingSearch',
    'Microsoft.BingWeather',
    'Microsoft.GetHelp',
    'Microsoft.Getstarted',
    'Microsoft.MicrosoftOfficeHub',
    'Microsoft.MicrosoftSolitaireCollection',
    'Microsoft.People',
    'Microsoft.PowerAutomateDesktop',
    'Microsoft.Todos',
    'Microsoft.WindowsFeedbackHub',
    'Microsoft.WindowsMaps',
    'Microsoft.ZuneMusic',
    'Microsoft.ZuneVideo',
    'MicrosoftCorporationII.QuickAssist',
    'SpotifyAB.SpotifyMusic',
    'Disney.37853FC22B2CE',
    'king.com.CandyCrushSaga',
    'king.com.CandyCrushSodaSaga'
)

if (-not $KeepXbox) {
    $packageNames += @(
        'Microsoft.GamingApp',
        'Microsoft.Xbox.TCUI',
        'Microsoft.XboxGameOverlay',
        'Microsoft.XboxGamingOverlay',
        'Microsoft.XboxIdentityProvider',
        'Microsoft.XboxSpeechToTextOverlay'
    )
}

if (-not $KeepTeamsConsumer) {
    # MicrosoftTeams is the consumer/chat package. MSTeams is the work/school client and is preserved.
    $packageNames += 'MicrosoftTeams'
}

$packageNames += $AdditionalPackageNames
$packageNames = $packageNames | Sort-Object -Unique

foreach ($name in $packageNames) {
    $installed = Get-AppxPackage -AllUsers -Name $name -ErrorAction SilentlyContinue
    foreach ($package in $installed) {
        if ($PSCmdlet.ShouldProcess($package.PackageFullName, 'Remove Appx package for all users')) {
            try {
                Remove-AppxPackage -Package $package.PackageFullName -AllUsers -ErrorAction Stop
                Write-BaselineLog "Removed: $($package.Name)" -Level Success
            }
            catch {
                Write-BaselineLog "Failed to remove $($package.Name): $($_.Exception.Message)" -Level Warning
            }
        }
    }

    $provisioned = Get-AppxProvisionedPackage -Online |
        Where-Object { $_.DisplayName -eq $name }
    foreach ($package in $provisioned) {
        if ($PSCmdlet.ShouldProcess($package.PackageName, 'Remove provisioned Appx package')) {
            try {
                Remove-AppxProvisionedPackage -Online -PackageName $package.PackageName -ErrorAction Stop | Out-Null
                Write-BaselineLog "Removed provisioned package: $($package.DisplayName)" -Level Success
            }
            catch {
                Write-BaselineLog "Failed to remove provisioned $($package.DisplayName): $($_.Exception.Message)" -Level Warning
            }
        }
    }
}

Write-BaselineLog 'Windows consumer debloat complete.' -Level Success

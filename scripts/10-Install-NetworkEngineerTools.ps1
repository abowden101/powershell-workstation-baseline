<#
.SYNOPSIS
Installs a network engineer toolset with Windows Package Manager.

.DESCRIPTION
Uses winget package IDs. Review the list for your environment and licensing
requirements before deployment. Existing packages are upgraded when possible.

.EXAMPLE
.\10-Install-NetworkEngineerTools.ps1 -WhatIf

.EXAMPLE
.\10-Install-NetworkEngineerTools.ps1 -PackageId Git.Git,WiresharkFoundation.Wireshark
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'Medium')]
param(
    [string[]]$PackageId = @(
        'Microsoft.PowerShell',
        'Microsoft.VisualStudioCode',
        'Git.Git',
        'WiresharkFoundation.Wireshark',
        'Insecure.Nmap',
        'PuTTY.PuTTY',
        'Microsoft.Sysinternals.Suite'
    )
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

$winget = Get-Command winget.exe -ErrorAction SilentlyContinue
if (-not $winget) {
    throw 'winget.exe was not found. Install or repair Microsoft App Installer first.'
}

foreach ($id in $PackageId) {
    if (-not $PSCmdlet.ShouldProcess($id, 'Install or upgrade with winget')) {
        continue
    }

    Write-BaselineLog "Installing or upgrading $id"
    & winget.exe install --id $id --exact --silent `
        --accept-package-agreements --accept-source-agreements `
        --disable-interactivity

    # winget returns non-zero for some already-current and no-upgrade states.
    if ($LASTEXITCODE -notin 0, -1978335189, -1978335212) {
        Write-BaselineLog "winget returned exit code $LASTEXITCODE for $id." -Level Warning
    }
}

Write-BaselineLog 'Network engineer tool installation pass complete.' -Level Success

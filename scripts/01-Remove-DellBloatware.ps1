<#
.SYNOPSIS
Removes common Dell consumer and support bloatware from a workstation.

.DESCRIPTION
Removes selected Dell Appx packages and Win32 programs. Dell drivers, firmware,
Dell Command | Update, and Dell Command | Configure are preserved by default
because they are useful for managed workstation maintenance.

Use -IncludeDellCommandUpdate only when another patching platform fully owns
Dell driver and firmware updates.

.EXAMPLE
.\01-Remove-DellBloatware.ps1 -WhatIf

.EXAMPLE
.\01-Remove-DellBloatware.ps1 -Confirm:$false
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [switch]$IncludeDellCommandUpdate,
    [switch]$KeepDellOptimizer
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

$appxPatterns = @(
    'DellInc.DellDigitalDelivery',
    'DellInc.DellSupportAssistforPCs',
    'DellInc.DellCustomerConnect',
    'DellInc.DellMobileConnect',
    'DellInc.DellCinemaGuide',
    'DellInc.DellCinemaColor',
    'DellInc.DellPowerManager',
    'DellInc.PartnerPromo'
)

if (-not $KeepDellOptimizer) {
    $appxPatterns += 'DellInc.DellOptimizer'
}

$programPatterns = @(
    '^Dell SupportAssist$',
    '^Dell SupportAssist OS Recovery Plugin for Dell Update$',
    '^Dell Digital Delivery',
    '^Dell Customer Connect$',
    '^Dell Mobile Connect',
    '^Dell Cinema Guide$',
    '^Dell Power Manager',
    '^Dell Update - SupportAssist Update Plugin$',
    '^Dell Core Services$',
    '^Dell TechHub$'
)

if (-not $KeepDellOptimizer) {
    $programPatterns += '^Dell Optimizer'
}

if ($IncludeDellCommandUpdate) {
    $programPatterns += '^Dell Command \| Update'
}

Write-BaselineLog 'Searching for Dell Appx packages...'
foreach ($pattern in $appxPatterns) {
    $packages = Get-AppxPackage -AllUsers -Name $pattern -ErrorAction SilentlyContinue
    foreach ($package in $packages) {
        if ($PSCmdlet.ShouldProcess($package.PackageFullName, 'Remove Appx package for all users')) {
            try {
                Remove-AppxPackage -Package $package.PackageFullName -AllUsers -ErrorAction Stop
                Write-BaselineLog "Removed Appx package: $($package.Name)" -Level Success
            }
            catch {
                Write-BaselineLog "Failed to remove $($package.Name): $($_.Exception.Message)" -Level Warning
            }
        }
    }

    $provisioned = Get-AppxProvisionedPackage -Online |
        Where-Object { $_.DisplayName -eq $pattern }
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

Write-BaselineLog 'Searching for Dell Win32 programs...'
$programs = Get-InstalledPrograms | Where-Object {
    $displayName = $_.DisplayName
    @($programPatterns | Where-Object { $displayName -match $_ }).Count -gt 0
} | Sort-Object DisplayName -Unique

foreach ($program in $programs) {
    if (-not $PSCmdlet.ShouldProcess($program.DisplayName, 'Uninstall program')) {
        continue
    }

    try {
        if ($program.QuietUninstallString) {
            Write-BaselineLog "Running quiet uninstaller for $($program.DisplayName)"
            $process = Start-Process -FilePath 'cmd.exe' `
                -ArgumentList "/c $($program.QuietUninstallString)" -Wait -PassThru -WindowStyle Hidden
        }
        elseif ($program.PSChildName -match '^\{[0-9A-Fa-f-]{36}\}$') {
            Write-BaselineLog "Running MSI uninstaller for $($program.DisplayName)"
            $process = Start-Process -FilePath 'msiexec.exe' `
                -ArgumentList "/x $($program.PSChildName) /qn /norestart" -Wait -PassThru -WindowStyle Hidden
        }
        else {
            Write-BaselineLog "No safe silent uninstall command found for $($program.DisplayName). Remove it manually or through your RMM." -Level Warning
            continue
        }

        if ($process.ExitCode -in 0, 1605, 1614, 1641, 3010) {
            Write-BaselineLog "Uninstalled: $($program.DisplayName) (exit code $($process.ExitCode))" -Level Success
        }
        else {
            Write-BaselineLog "Uninstaller for $($program.DisplayName) returned exit code $($process.ExitCode)." -Level Warning
        }
    }
    catch {
        Write-BaselineLog "Failed to uninstall $($program.DisplayName): $($_.Exception.Message)" -Level Warning
    }
}

Write-BaselineLog 'Dell debloat complete. Dell drivers and firmware were not removed.' -Level Success

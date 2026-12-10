<#
.SYNOPSIS
Sets workstation name, time zone, and optional domain membership.

.DESCRIPTION
Domain join requires credentials and normally requires a restart. Credentials
are prompted securely and are never written to disk by this script.

.EXAMPLE
.\13-Set-WorkstationIdentity.ps1 -NewComputerName WS-ORL-001 -TimeZoneId 'Eastern Standard Time'

.EXAMPLE
.\13-Set-WorkstationIdentity.ps1 -DomainName contoso.local -Restart
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidatePattern('^[A-Za-z0-9-]{1,15}$')]
    [string]$NewComputerName,

    [string]$TimeZoneId,
    [string]$DomainName,
    [string]$OrganizationalUnitPath,
    [switch]$Restart
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

if ($TimeZoneId -and $PSCmdlet.ShouldProcess($TimeZoneId, 'Set workstation time zone')) {
    Set-TimeZone -Id $TimeZoneId
    Write-BaselineLog "Time zone set to $TimeZoneId" -Level Success
}

if ($NewComputerName -and $NewComputerName -ne $env:COMPUTERNAME) {
    if ($PSCmdlet.ShouldProcess($env:COMPUTERNAME, "Rename computer to $NewComputerName")) {
        Rename-Computer -NewName $NewComputerName -Force
        Write-BaselineLog "Computer rename to $NewComputerName queued. Restart required." -Level Warning
    }
}

if ($DomainName) {
    $credential = Get-Credential -Message "Enter credentials authorized to join $DomainName"
    $joinParameters = @{
        DomainName = $DomainName
        Credential = $credential
        Force      = $true
    }

    if ($OrganizationalUnitPath) {
        $joinParameters.OUPath = $OrganizationalUnitPath
    }

    if ($PSCmdlet.ShouldProcess($DomainName, 'Join workstation to domain')) {
        Add-Computer @joinParameters
        Write-BaselineLog "Domain join to $DomainName queued. Restart required." -Level Warning
    }
}

if ($Restart -and $PSCmdlet.ShouldProcess($env:COMPUTERNAME, 'Restart workstation')) {
    Restart-Computer -Force
}

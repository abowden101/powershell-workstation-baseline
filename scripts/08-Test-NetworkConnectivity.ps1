<#
.SYNOPSIS
Runs a repeatable workstation network connectivity test.

.DESCRIPTION
Tests the default gateway, DNS resolution, internet reachability, and selected
TCP services. Results are returned as objects and can be exported to JSON.

.EXAMPLE
.\08-Test-NetworkConnectivity.ps1 -DnsName intranet.contoso.com -TcpTarget dc01.contoso.com:389,dc01.contoso.com:445
#>
[CmdletBinding()]
param(
    [string[]]$DnsName = @('www.microsoft.com'),
    [string[]]$PingTarget = @('1.1.1.1', '8.8.8.8'),
    [string[]]$TcpTarget = @(),
    [string]$OutputPath
)

$ErrorActionPreference = 'Continue'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force

$results = New-Object System.Collections.Generic.List[object]

function Add-Result {
    param(
        [string]$Category,
        [string]$Target,
        [bool]$Success,
        [string]$Detail
    )

    $results.Add([pscustomobject]@{
        Timestamp = Get-Date
        Category  = $Category
        Target    = $Target
        Success   = $Success
        Detail    = $Detail
    })
}

$configs = Get-NetIPConfiguration |
    Where-Object { $_.IPv4DefaultGateway -and $_.NetAdapter.Status -eq 'Up' }

foreach ($config in $configs) {
    foreach ($gateway in $config.IPv4DefaultGateway.NextHop) {
        $ping = Test-Connection -ComputerName $gateway -Count 2 -Quiet -ErrorAction SilentlyContinue
        Add-Result -Category 'GatewayPing' -Target $gateway -Success ([bool]$ping) `
            -Detail "Interface $($config.InterfaceAlias)"
    }
}

foreach ($name in $DnsName) {
    try {
        $records = Resolve-DnsName -Name $name -ErrorAction Stop
        $addresses = ($records | Where-Object IPAddress | Select-Object -ExpandProperty IPAddress) -join ', '
        Add-Result -Category 'Dns' -Target $name -Success $true -Detail $addresses
    }
    catch {
        Add-Result -Category 'Dns' -Target $name -Success $false -Detail $_.Exception.Message
    }
}

foreach ($target in $PingTarget) {
    $ping = Test-Connection -ComputerName $target -Count 2 -Quiet -ErrorAction SilentlyContinue
    Add-Result -Category 'Ping' -Target $target -Success ([bool]$ping) -Detail ''
}

foreach ($target in $TcpTarget) {
    if ($target -notmatch '^(.+):(\d+)$') {
        Add-Result -Category 'Tcp' -Target $target -Success $false -Detail 'Use host:port format.'
        continue
    }

    $hostName = $Matches[1]
    $port = [int]$Matches[2]
    $test = Test-NetConnection -ComputerName $hostName -Port $port -WarningAction SilentlyContinue
    Add-Result -Category 'Tcp' -Target $target -Success ([bool]$test.TcpTestSucceeded) `
        -Detail "RemoteAddress $($test.RemoteAddress)"
}

if ($OutputPath) {
    $parent = Split-Path -Parent $OutputPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $results | ConvertTo-Json -Depth 4 | Set-Content -LiteralPath $OutputPath -Encoding UTF8
    Write-BaselineLog "Connectivity results written to $OutputPath"
}

$results | Format-Table Timestamp, Category, Target, Success, Detail -AutoSize

if ($results.Success -contains $false) {
    exit 1
}

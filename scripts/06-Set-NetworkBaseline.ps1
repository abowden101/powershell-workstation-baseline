<#
.SYNOPSIS
Applies optional network settings to active physical workstation adapters.

.DESCRIPTION
Every change is opt-in. The script can set the network profile category,
assign DNS servers, flush and register DNS, allow ICMP echo, disable LLMNR,
disable SMBv1, or disable IPv6 bindings on selected adapters.

Disabling IPv6 can break Windows features and should not be a default baseline.

.EXAMPLE
.\06-Set-NetworkBaseline.ps1 -NetworkCategory Private -AllowIcmpEcho

.EXAMPLE
.\06-Set-NetworkBaseline.ps1 -DnsServerAddresses 10.0.0.10,10.0.0.11 -DisableLlmnr -DisableSmb1
#>
[CmdletBinding(SupportsShouldProcess, ConfirmImpact = 'High')]
param(
    [ValidateSet('Private', 'Public')]
    [string]$NetworkCategory,

    [string[]]$DnsServerAddresses,
    [string[]]$AdapterName,
    [switch]$AllowIcmpEcho,
    [switch]$DisableLlmnr,
    [switch]$DisableSmb1,
    [switch]$DisableIpv6Bindings,
    [switch]$FlushDnsCache,
    [switch]$RegisterDns
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force
Assert-Administrator

$adapters = Get-NetAdapter -Physical | Where-Object Status -eq 'Up'
if ($AdapterName) {
    $adapters = $adapters | Where-Object Name -in $AdapterName
}

if (-not $adapters) {
    throw 'No matching active physical network adapters were found.'
}

foreach ($adapter in $adapters) {
    Write-BaselineLog "Adapter: $($adapter.Name) [$($adapter.InterfaceDescription)] MAC $($adapter.MacAddress)"

    if ($NetworkCategory) {
        $profile = Get-NetConnectionProfile -InterfaceIndex $adapter.ifIndex -ErrorAction SilentlyContinue
        if ($profile -and $profile.NetworkCategory -ne 'DomainAuthenticated') {
            if ($PSCmdlet.ShouldProcess($adapter.Name, "Set network category to $NetworkCategory")) {
                Set-NetConnectionProfile -InterfaceIndex $adapter.ifIndex -NetworkCategory $NetworkCategory
            }
        }
        elseif ($profile) {
            Write-BaselineLog 'Domain-authenticated profile left unchanged.'
        }
    }

    if ($DnsServerAddresses) {
        if ($PSCmdlet.ShouldProcess($adapter.Name, "Set DNS servers to $($DnsServerAddresses -join ', ')")) {
            Set-DnsClientServerAddress -InterfaceIndex $adapter.ifIndex -ServerAddresses $DnsServerAddresses
        }
    }

    if ($DisableIpv6Bindings) {
        if ($PSCmdlet.ShouldProcess($adapter.Name, 'Disable IPv6 binding')) {
            Disable-NetAdapterBinding -Name $adapter.Name -ComponentID ms_tcpip6 -Confirm:$false
            Write-BaselineLog "IPv6 binding disabled on $($adapter.Name)." -Level Warning
        }
    }
}

if ($AllowIcmpEcho) {
    $rules = Get-NetFirewallRule -DisplayGroup 'File and Printer Sharing' -ErrorAction SilentlyContinue |
        Where-Object DisplayName -match 'Echo Request'
    foreach ($rule in $rules) {
        if ($PSCmdlet.ShouldProcess($rule.DisplayName, 'Enable ICMP echo firewall rule')) {
            Enable-NetFirewallRule -Name $rule.Name
        }
    }
}

if ($DisableLlmnr) {
    Set-RegistryValue `
        -Path 'HKLM:\SOFTWARE\Policies\Microsoft\Windows NT\DNSClient' `
        -Name 'EnableMulticast' -Value 0 -Type DWord
    Write-BaselineLog 'LLMNR disabled by policy registry value.'
}

if ($DisableSmb1) {
    if ($PSCmdlet.ShouldProcess('SMB1Protocol', 'Disable Windows optional feature')) {
        Disable-WindowsOptionalFeature -Online -FeatureName SMB1Protocol -NoRestart | Out-Null
        Write-BaselineLog 'SMBv1 disabled. A restart may be required.' -Level Warning
    }
}

if ($FlushDnsCache -and $PSCmdlet.ShouldProcess('DNS client cache', 'Clear cache')) {
    Clear-DnsClientCache
}

if ($RegisterDns -and $PSCmdlet.ShouldProcess('DNS client', 'Register DNS records')) {
    Register-DnsClient
}

$adapters | ForEach-Object {
    Get-NetIPConfiguration -InterfaceIndex $_.ifIndex |
        Select-Object InterfaceAlias, IPv4Address, IPv4DefaultGateway, DNSServer
} | Format-List

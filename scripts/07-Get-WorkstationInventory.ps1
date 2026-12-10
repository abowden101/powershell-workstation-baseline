<#
.SYNOPSIS
Collects a workstation inventory snapshot for tickets and asset records.

.EXAMPLE
.\07-Get-WorkstationInventory.ps1 -OutputPath C:\Temp\inventory.json
#>
[CmdletBinding()]
param(
    [string]$OutputPath,
    [switch]$IncludeInstalledPrograms
)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\src\WorkstationBaseline.Common.psm1') -Force

$computer = Get-CimInstance Win32_ComputerSystem
$os = Get-CimInstance Win32_OperatingSystem
$bios = Get-CimInstance Win32_BIOS
$cpu = Get-CimInstance Win32_Processor | Select-Object -First 1

$rebootPending = $false
$rebootPaths = @(
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing\RebootPending',
    'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\WindowsUpdate\Auto Update\RebootRequired',
    'HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager'
)
foreach ($path in $rebootPaths) {
    if (Test-Path -LiteralPath $path) {
        if ($path -like '*Session Manager') {
            $pending = Get-ItemProperty -Path $path -Name PendingFileRenameOperations -ErrorAction SilentlyContinue
            if ($pending) { $rebootPending = $true }
        }
        else {
            $rebootPending = $true
        }
    }
}

$secureBoot = $null
try { $secureBoot = Confirm-SecureBootUEFI -ErrorAction Stop } catch { $secureBoot = $null }

$tpm = $null
try {
    $tpmObject = Get-Tpm -ErrorAction Stop
    $tpm = [ordered]@{
        Present = $tpmObject.TpmPresent
        Ready   = $tpmObject.TpmReady
        Enabled = $tpmObject.TpmEnabled
        Owned   = $tpmObject.TpmOwned
    }
}
catch {
    $tpm = $null
}

$bitLocker = @()
try {
    $bitLocker = Get-BitLockerVolume -ErrorAction Stop |
        Select-Object MountPoint, VolumeStatus, ProtectionStatus, EncryptionPercentage, EncryptionMethod
}
catch {
    $bitLocker = @()
}

$inventory = [ordered]@{
    CollectedAt       = (Get-Date).ToString('o')
    ComputerName      = $env:COMPUTERNAME
    Domain            = $computer.Domain
    Manufacturer      = $computer.Manufacturer
    Model             = $computer.Model
    SerialNumber      = $bios.SerialNumber
    BiosVersion       = $bios.SMBIOSBIOSVersion
    OperatingSystem   = $os.Caption
    OsVersion         = $os.Version
    OsBuild           = $os.BuildNumber
    InstallDate       = $os.InstallDate
    LastBootUpTime    = $os.LastBootUpTime
    Cpu               = $cpu.Name
    LogicalProcessors = $computer.NumberOfLogicalProcessors
    MemoryGB          = [math]::Round($computer.TotalPhysicalMemory / 1GB, 2)
    RebootPending     = $rebootPending
    SecureBoot        = $secureBoot
    Tpm               = $tpm
    BitLocker         = $bitLocker
    Disks             = @(Get-CimInstance Win32_LogicalDisk -Filter 'DriveType=3' |
        Select-Object DeviceID, VolumeName,
            @{Name = 'SizeGB'; Expression = { [math]::Round($_.Size / 1GB, 2) } },
            @{Name = 'FreeGB'; Expression = { [math]::Round($_.FreeSpace / 1GB, 2) } })
    NetworkAdapters   = @(Get-NetAdapter -Physical | ForEach-Object {
        $config = Get-NetIPConfiguration -InterfaceIndex $_.ifIndex -ErrorAction SilentlyContinue
        [ordered]@{
            Name        = $_.Name
            Description = $_.InterfaceDescription
            Status      = $_.Status
            MacAddress  = $_.MacAddress
            LinkSpeed   = $_.LinkSpeed
            IPv4        = @($config.IPv4Address.IPAddress)
            Gateway     = @($config.IPv4DefaultGateway.NextHop)
            DnsServers  = @($config.DNSServer.ServerAddresses)
        }
    })
    FirewallProfiles  = @(Get-NetFirewallProfile |
        Select-Object Name, Enabled, DefaultInboundAction, DefaultOutboundAction)
    PowerPlan         = (& powercfg.exe /getactivescheme)
}

if ($IncludeInstalledPrograms) {
    $inventory['InstalledPrograms'] = @(Get-InstalledPrograms |
        Sort-Object DisplayName |
        Select-Object DisplayName, DisplayVersion, Publisher, InstallDate)
}

if ($OutputPath) {
    $parent = Split-Path -Parent $OutputPath
    if ($parent -and -not (Test-Path -LiteralPath $parent)) {
        New-Item -ItemType Directory -Path $parent -Force | Out-Null
    }
    $inventory | ConvertTo-Json -Depth 8 | Set-Content -LiteralPath $OutputPath -Encoding UTF8
    Write-BaselineLog "Inventory written to $OutputPath" -Level Success
}

[pscustomobject]$inventory

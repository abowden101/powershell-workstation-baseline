<#
.SYNOPSIS
Parses every PowerShell script and module in the repository without running it.
#>
[CmdletBinding()]
param()

$ErrorActionPreference = 'Stop'
$repoRoot = Split-Path -Parent $PSScriptRoot
$files = Get-ChildItem -Path $repoRoot -Recurse -File |
    Where-Object Extension -in '.ps1', '.psm1'

$failures = @()

foreach ($file in $files) {
    $tokens = $null
    $errors = $null
    [System.Management.Automation.Language.Parser]::ParseFile(
        $file.FullName,
        [ref]$tokens,
        [ref]$errors
    ) | Out-Null

    if ($errors.Count -gt 0) {
        $failures += [pscustomobject]@{
            File   = $file.FullName
            Errors = ($errors | ForEach-Object Message) -join '; '
        }
    }
    else {
        Write-Host "PASS $($file.FullName.Substring($repoRoot.Length + 1))"
    }
}

if ($failures.Count -gt 0) {
    $failures | Format-List
    throw "$($failures.Count) PowerShell file(s) failed syntax validation."
}

Write-Host "All $($files.Count) PowerShell files passed syntax validation."

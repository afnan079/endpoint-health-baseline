<#
.SYNOPSIS
Checks a Windows endpoint against config/baseline.json. Read-only: it never changes the device.
.EXAMPLE
./Test-Endpoint.ps1
.EXAMPLE
./Test-Endpoint.ps1 -SnapshotPath ./samples/unhealthy.json
#>
[CmdletBinding()]
param([string]$BaselinePath = "$PSScriptRoot/config/baseline.json", [string]$SnapshotPath, [switch]$AsJson)
$ErrorActionPreference = 'Stop'
Import-Module "$PSScriptRoot/src/EndpointHealth.psm1" -Force
$baseline = Get-Content $BaselinePath -Raw | ConvertFrom-Json
$snapshot = if ($SnapshotPath) { Get-Content $SnapshotPath -Raw | ConvertFrom-Json } else { Get-EndpointSnapshot }
$result = @(Test-EndpointHealth -Snapshot $snapshot -Baseline $baseline)
if ($AsJson) { [pscustomobject]@{ Computer = $snapshot.ComputerName; Results = $result } | ConvertTo-Json -Depth 4 }
else {
    "Endpoint: $($snapshot.ComputerName)"
    foreach ($r in $result) {
        "[{0,-7}] {1} (actual: {2}, expected: {3})" -f $r.Status, $r.Check, $r.Actual, $r.Expected
        if ($r.NextStep) { "          -> $($r.NextStep)" }
    }
}
exit (Get-HealthExitCode -Result $result)

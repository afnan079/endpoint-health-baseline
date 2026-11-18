Set-StrictMode -Version Latest

function Get-EndpointSnapshot {
    <# .SYNOPSIS Collects health data from the local Windows 10/11 device. Run elevated for BitLocker. #>
    [CmdletBinding()] param()
    # A check that cannot run returns $null and is reported as Unknown, never as a pass.
    $try = { param($block) try { & $block } catch { Write-Verbose $_.Exception.Message; $null } }
    $os = & $try { Get-CimInstance Win32_OperatingSystem -ErrorAction Stop }
    $disk = & $try { Get-CimInstance Win32_LogicalDisk -Filter "DeviceID='$env:SystemDrive'" -ErrorAction Stop }
    $mp = & $try { Get-MpComputerStatus -ErrorAction Stop }
    [pscustomobject]@{
        ComputerName         = $env:COMPUTERNAME
        OsBuild              = if ($os) { [int]$os.BuildNumber } else { $null }
        UptimeDays           = if ($os) { [math]::Round(((Get-Date) - $os.LastBootUpTime).TotalDays, 1) } else { $null }
        FreeDiskPercent      = if ($disk -and $disk.Size) { [math]::Round(100 * $disk.FreeSpace / $disk.Size, 1) } else { $null }
        BitLockerOn          = & $try { (Get-BitLockerVolume -MountPoint $env:SystemDrive -ErrorAction Stop).ProtectionStatus -eq 'On' }
        DefenderRealTime     = if ($mp) { [bool]$mp.RealTimeProtectionEnabled } else { $null }
        SignatureAgeDays     = if ($mp) { [int]$mp.AntivirusSignatureAge } else { $null }
        FirewallAllProfiles  = & $try { @(Get-NetFirewallProfile -ErrorAction Stop | Where-Object { $_.Enabled -ne 'True' }).Count -eq 0 }
        DaysSinceLastUpdate  = & $try {
            $last = Get-HotFix -ErrorAction Stop | Where-Object InstalledOn | Sort-Object InstalledOn | Select-Object -Last 1
            if ($last) { [int]((Get-Date) - $last.InstalledOn).TotalDays }
        }
        LocalAdministrators  = & $try { @(Get-LocalGroupMember -SID 'S-1-5-32-544' -ErrorAction Stop).Count }
    }
}

function Test-EndpointHealth {
    <# .SYNOPSIS Compares a snapshot with the baseline and returns Pass, Fail or Unknown per check. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)]$Snapshot, [Parameter(Mandatory)]$Baseline)
    foreach ($c in $Baseline.Checks) {
        $prop = $Snapshot.PSObject.Properties[$c.Property]
        $actual = if ($prop) { $prop.Value } else { $null }
        $status = if ($null -eq $actual) { 'Unknown' }
        else {
            $ok = switch ($c.Operator) {
                'eq' { $actual -eq $c.Expected }
                'le' { $actual -le $c.Expected }
                'ge' { $actual -ge $c.Expected }
                default { throw "Baseline check '$($c.Property)' has unknown operator '$($c.Operator)'" }
            }
            if ($ok) { 'Pass' } else { 'Fail' }
        }
        [pscustomobject]@{
            Check = $c.Name; Status = $status; Severity = $c.Severity
            Expected = "$($c.Operator) $($c.Expected)"; Actual = $actual
            NextStep = if ($status -eq 'Pass') { '' } else { $c.NextStep }
        }
    }
}

function Get-HealthExitCode {
    <# .SYNOPSIS 0 = compliant, 1 = remediation needed. Matches Intune detection script behaviour. #>
    [CmdletBinding()]
    param([Parameter(Mandatory)][object[]]$Result)
    if (@($Result | Where-Object { $_.Status -ne 'Pass' -and $_.Severity -eq 'High' }).Count) { 1 } else { 0 }
}

Export-ModuleMember -Function Get-EndpointSnapshot, Test-EndpointHealth, Get-HealthExitCode

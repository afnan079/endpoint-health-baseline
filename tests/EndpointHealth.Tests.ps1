Describe 'EndpointHealth' {
    BeforeAll {
        $root = Split-Path $PSScriptRoot
        Import-Module "$root/src/EndpointHealth.psm1" -Force
        $base = Get-Content "$root/config/baseline.json" -Raw | ConvertFrom-Json
        $good = Get-Content "$root/samples/healthy.json" -Raw | ConvertFrom-Json
        $bad = Get-Content "$root/samples/unhealthy.json" -Raw | ConvertFrom-Json
    }
    It 'passes a healthy device' {
        $r = @(Test-EndpointHealth $good $base)
        @($r | Where-Object Status -ne 'Pass').Count | Should -Be 0
        Get-HealthExitCode $r | Should -Be 0
    }
    It 'fails an unhealthy device and gives a next step for every problem' {
        $r = @(Test-EndpointHealth $bad $base)
        Get-HealthExitCode $r | Should -Be 1
        @($r | Where-Object { $_.Status -ne 'Pass' -and -not $_.NextStep }).Count | Should -Be 0
    }
    It 'reports unreadable data as Unknown, not Pass' {
        (Test-EndpointHealth $bad $base | Where-Object Check -like 'BitLocker*').Status | Should -Be 'Unknown'
    }
    It 'does not request remediation for low severity problems alone' {
        $s = $good.PSObject.Copy(); $s.FreeDiskPercent = 2
        Get-HealthExitCode @(Test-EndpointHealth $s $base) | Should -Be 0
    }
    It 'treats the threshold itself as a pass' {
        $s = $good.PSObject.Copy(); $s.SignatureAgeDays = 3
        (Test-EndpointHealth $s $base | Where-Object Check -like '*signature*').Status | Should -Be 'Pass'
    }
    It 'rejects a baseline typo instead of ignoring it' {
        $b = [pscustomobject]@{ Checks = @([pscustomobject]@{ Name='x'; Property='UptimeDays'; Operator='lt'; Expected=1; Severity='Low'; NextStep='' }) }
        { Test-EndpointHealth $good $b } | Should -Throw
    }
}

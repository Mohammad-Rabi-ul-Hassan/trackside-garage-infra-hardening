$ErrorActionPreference = "Continue"
$passed = 0
$failed = 0

function Assert-Test {
    param(
        [string]$Name,
        [bool]$Condition,
        [string]$Detail
    )
    if ($Condition) {
        Write-Host "[PASS] $Name - $Detail" -ForegroundColor Green
        $script:passed++
    } else {
        Write-Host "[FAIL] $Name - $Detail" -ForegroundColor Red
        $script:failed++
    }
}

$tokenPath = Join-Path $PSScriptRoot "..\secrets\pitwall_token"
if (-not (Test-Path $tokenPath)) {
    Write-Host "[ERROR] Runtime secret not found at $tokenPath. Run 'terraform apply' first." -ForegroundColor Red
    exit 1
}
$token = (Get-Content $tokenPath -Raw).Trim()

Write-Host "`n=== F1 Trackside Garage Security & Segmentation Verification ===`n" -ForegroundColor Cyan

# 1. Guest/Media -> Garage Telemetry MUST be blocked
docker exec f1-guest-media nc -z -w 2 172.30.10.10 8080 2>$null
Assert-Test "Guest/Media -> Garage Telemetry VLAN" ($LASTEXITCODE -ne 0) "Cross-VLAN lateral movement blocked"

# 2. Guest/Media -> Factory DMZ MUST be blocked
docker exec f1-guest-media nc -z -w 2 172.30.40.10 8080 2>$null
Assert-Test "Guest/Media -> Factory Cloud DMZ" ($LASTEXITCODE -ne 0) "Direct DMZ access blocked"

# 3. Engineering Laptop -> Factory DMZ direct bypass MUST be blocked
docker exec f1-engineering-laptop nc -z -w 2 172.30.40.10 8080 2>$null
Assert-Test "Engineering Laptop -> Factory DMZ Bypass" ($LASTEXITCODE -ne 0) "Workstation cannot bypass telemetry gateway"

# 4. Engineering Laptop -> Garage Telemetry WITHOUT token MUST return HTTP 403
$unauthCode = docker exec f1-engineering-laptop curl -s -o /dev/null -w "%{http_code}" --max-time 3 http://172.30.20.20:8080/telemetry
Assert-Test "Unauthenticated Telemetry Probe" ($unauthCode -eq "403") "Returned HTTP $unauthCode (logged to SIEM)"

# 5. Engineering Laptop -> Garage Telemetry WITH runtime token MUST return HTTP 200 + non-root + read-only
$authBody = docker exec f1-engineering-laptop curl -s --max-time 3 -H "X-PitWall-Token: $token" http://172.30.20.20:8080/telemetry
$authOk = ($authBody -match '"rootfs_readonly": true') -and ($authBody -match '"uid": 10001')
Assert-Test "Authorized Engineering Telemetry Read" $authOk "HTTP 200 with uid=10001 and rootfs_readonly=true"

# 6. Garage Telemetry -> Factory DMZ uplink MUST succeed
$uplink = docker exec f1-garage-telemetry python -c "import urllib.request; print(urllib.request.urlopen('http://172.30.40.10:8080/health', timeout=2).status)" 2>$null
Assert-Test "Garage Telemetry -> Factory DMZ Uplink" ($uplink -eq "200") "Authorized uplink returned HTTP $uplink"

# 7. Garage Telemetry -> Public Internet MUST be blocked (internal-only VLAN)
docker exec f1-garage-telemetry python -c "import socket; s=socket.create_connection(('1.1.1.1', 443), timeout=2)" 2>$null
Assert-Test "Garage Telemetry Internet Egress Block" ($LASTEXITCODE -ne 0) "Zero outbound route on internal VLAN"

# 8. Read-only root filesystem tamper test MUST fail
docker exec f1-garage-telemetry sh -c "touch /app/tamper_test" 2>$null
Assert-Test "Read-Only RootFS Immutability" ($LASTEXITCODE -ne 0) "Write attempt rejected by kernel"

Write-Host "`nResult: $passed passed, $failed failed.`n" -ForegroundColor Cyan
if ($failed -gt 0) { exit 1 }

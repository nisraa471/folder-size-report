# Dependency-free test runner: builds a temp folder tree, checks the module's output.
# Usage: powershell -NoProfile -File tests/run-tests.ps1   (exit code 0 = all passed)

$ErrorActionPreference = 'Stop'
Import-Module (Join-Path $PSScriptRoot '..\FolderSizeReport.psm1') -Force

$script:passed = 0
$script:failed = 0
function Assert-Equal($Actual, $Expected, [string]$Name) {
    if ($Actual -eq $Expected) { $script:passed++; Write-Host "  PASS $Name" }
    else { $script:failed++; Write-Host "  FAIL $Name (expected '$Expected', got '$Actual')" -ForegroundColor Red }
}

# --- Format-ByteSize ---
Write-Host 'Format-ByteSize'
Assert-Equal (Format-ByteSize 0) '0 B' 'zero bytes'
Assert-Equal (Format-ByteSize 1023) '1023 B' 'just under 1 KB'
Assert-Equal (Format-ByteSize 1024) '1.0 KB' 'exactly 1 KB'
Assert-Equal (Format-ByteSize 1572864) '1.5 MB' '1.5 MB'
Assert-Equal (Format-ByteSize ([long]5 * 1TB)) '5.0 TB' '5 TB'
Assert-Equal ((2048 | Format-ByteSize)) '2.0 KB' 'pipeline input'

# --- Build a fixture tree ---
$tmp = Join-Path ([IO.Path]::GetTempPath()) ("fsr-test-" + [guid]::NewGuid().ToString('N'))
New-Item -ItemType Directory -Path "$tmp\big\nested" -Force | Out-Null
New-Item -ItemType Directory -Path "$tmp\small" -Force | Out-Null
New-Item -ItemType Directory -Path "$tmp\empty" -Force | Out-Null
[IO.File]::WriteAllBytes("$tmp\big\a.bin", (New-Object byte[] 3000))
[IO.File]::WriteAllBytes("$tmp\big\nested\b.bin", (New-Object byte[] 1000))
[IO.File]::WriteAllBytes("$tmp\small\c.bin", (New-Object byte[] 500))
[IO.File]::WriteAllBytes("$tmp\loose.txt", (New-Object byte[] 500))

try {
    # --- Get-FolderSize ---
    Write-Host 'Get-FolderSize'
    $rows = @(Get-FolderSize $tmp)
    Assert-Equal $rows.Count 4 'one row per direct child'
    Assert-Equal $rows[0].Name 'big' 'largest item first'
    Assert-Equal $rows[0].Bytes 4000 'recursive folder size'
    Assert-Equal $rows[0].Files 2 'recursive file count'
    Assert-Equal $rows[0].Percent 80 'percent of total'
    Assert-Equal $rows[1].Name 'loose.txt' 'ties sorted by name (loose.txt before small)'
    Assert-Equal ($rows | Where-Object Name -eq 'empty').Bytes 0 'empty folder is 0 bytes'
    Assert-Equal ($rows | Where-Object Name -eq 'loose.txt').Type 'File' 'files typed as File'

    $threw = $false
    try { Get-FolderSize "$tmp\loose.txt" | Out-Null } catch { $threw = $true }
    Assert-Equal $threw $true 'rejects a file path'

    # --- Show-FolderSizeReport ---
    Write-Host 'Show-FolderSizeReport'
    $report = @(Show-FolderSizeReport $tmp -Top 2 -BarWidth 10)
    Assert-Equal $report[1] 'Total:  4.9 KB in 4 item(s)' 'total line (5000 bytes)'
    Assert-Equal ($report[3] -like 'big\*##########') $true 'largest item gets a full bar'
    Assert-Equal ($report[4] -like 'loose.txt*#.........') $true 'smaller item gets a scaled bar'
    Assert-Equal $report[-1] '... and 2 more item(s)' 'overflow line'

    $json = Show-FolderSizeReport $tmp -Top 1 -AsJson | ConvertFrom-Json
    Assert-Equal $json.totalBytes 5000 'json total'
    Assert-Equal @($json.items).Count 1 'json respects -Top'
    Assert-Equal $json.items[0].name 'big' 'json item name'

    $emptyReport = @(Show-FolderSizeReport "$tmp\empty")
    Assert-Equal $emptyReport[-1] '(empty)' 'empty folder report'
}
finally {
    Remove-Item -LiteralPath $tmp -Recurse -Force
}

Write-Host ''
Write-Host "$script:passed passed, $script:failed failed"
if ($script:failed -gt 0) { exit 1 }

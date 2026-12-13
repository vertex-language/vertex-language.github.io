# A tampered checksum must stop the install before anything is copied.
$bad = (Get-Content -Raw install.ps1) -replace '\$got = \(Get-FileHash', '$got = "bad"; $null = (Get-FileHash'
if ($bad -notmatch '\$got = "bad"') { throw "the test's replacement didn't apply" }
$env:VERTEX_HOME = Join-Path $env:RUNNER_TEMP "bad"
$env:VERTEX_NO_MODIFY_PATH = "1"
$failed = $false
try { $bad | Invoke-Expression } catch { $failed = $true; Write-Output $_.Exception.Message }
if (-not $failed) { throw "installed despite a bad checksum" }
if (Test-Path (Join-Path $env:VERTEX_HOME "bin\vertex.exe")) { throw "files were installed" }

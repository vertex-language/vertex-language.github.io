# v0.1.0 is from before Windows support: install.ps1 must stop and say so,
# instead of failing obscurely.
$env:VERTEX_NO_MODIFY_PATH = "1"
$env:VERTEX_VERSION = "v0.1.0"
$msg = $null
try { Get-Content -Raw install.ps1 | Invoke-Expression } catch { $msg = $_.Exception.Message }
Write-Output $msg
if (-not $msg -or $msg -notmatch "no Windows build") { throw "expected the installer to stop: v0.1.0 has no Windows build" }

# Without a Windows build in the release, install.ps1 must stop and point at WSL.
$env:VERTEX_NO_MODIFY_PATH = "1"
$msg = $null
try { Get-Content -Raw install.ps1 | Invoke-Expression } catch { $msg = $_.Exception.Message }
Write-Output $msg
if (-not $msg -or $msg -notmatch "WSL") { throw "expected the installer to stop and point at WSL" }

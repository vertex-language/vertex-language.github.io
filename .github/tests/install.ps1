# Installs the way `irm … | iex` does.
$env:VERTEX_NO_MODIFY_PATH = "1"
Get-Content -Raw install.ps1 | Invoke-Expression

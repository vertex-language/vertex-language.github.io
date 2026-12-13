# Builds and runs a program: vsc links it itself, with no Visual Studio environment.
$ErrorActionPreference = "Stop"
$bin = Join-Path $HOME ".vertex\bin"
& "$bin\vertex.exe" --version
$smoke = Join-Path $env:RUNNER_TEMP "smoke"
New-Item -ItemType Directory -Force $smoke | Out-Null
Set-Location $smoke
Set-Content -Path hello.vs -Value "package main`n`nfunc main() {`n    println(`"Hello, Vertex!`")`n}`n" -NoNewline
$out = & "$bin\vertex.exe" run hello.vs
if ($LASTEXITCODE -ne 0) { exit $LASTEXITCODE }
Write-Output $out
if ("$out".Trim() -ne "Hello, Vertex!") { throw "unexpected output: $out" }

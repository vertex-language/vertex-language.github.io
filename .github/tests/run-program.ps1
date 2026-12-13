# vsc runs `link.exe` from PATH: load the MSVC environment ($env:VSARCH: x64 or arm64) first.
$ErrorActionPreference = "Stop"
$vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
$vs = & $vswhere -latest -products * -property installationPath
cmd /c "`"$vs\VC\Auxiliary\Build\vcvarsall.bat`" $env:VSARCH > nul && set" | ForEach-Object {
    if ($_ -match "^([^=]+)=(.*)$") { Set-Item -Path "env:$($Matches[1])" -Value $Matches[2] }
}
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

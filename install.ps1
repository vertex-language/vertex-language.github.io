# Installs Vertex (the `vertex` and `vsc` commands and the standard library)
# on Windows, from PowerShell 5.1 or 7+:
#
#     irm https://vertex-language.github.io/install.ps1 | iex
#
# Settings, all optional:
#     $env:VERTEX_VERSION = "v0.1.0"     a release tag (default: the latest release)
#     $env:VERTEX_HOME = "C:\vertex"     where to install (default: $HOME\.vertex)
#     $env:VERTEX_NO_MODIFY_PATH = "1"   don't add VERTEX_HOME\bin to your user PATH
#
# The archive is checked against the release's SHA256SUMS.txt before anything
# is installed. Source: https://github.com/vertex-language/vertex-language.github.io

function Install-Vertex {
    $ErrorActionPreference = "Stop"
    $ProgressPreference = "SilentlyContinue"   # Invoke-WebRequest is far faster without the progress bar.
    [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12

    $repo = "vertex-language/vertex"
    function Say([string] $msg) { Write-Host "vertex-install: $msg" }

    # The OS's architecture, not this PowerShell's (x64 PowerShell runs emulated on ARM64).
    $osArch = $null
    try { $osArch = [System.Runtime.InteropServices.RuntimeInformation]::OSArchitecture.ToString() } catch {}
    if (-not $osArch) {
        $osArch = if ($env:PROCESSOR_ARCHITEW6432) { $env:PROCESSOR_ARCHITEW6432 } else { $env:PROCESSOR_ARCHITECTURE }
    }
    switch -Regex ($osArch) {
        "^(X64|AMD64)$" { $arch = "x86_64" }
        "^(Arm64|ARM64)$" { $arch = "aarch64" }
        default { throw "vertex-install: no Vertex release for $osArch yet" }
    }

    $version = if ($env:VERTEX_VERSION) { $env:VERTEX_VERSION } else { "latest" }
    $home_ = if ($env:VERTEX_HOME) { $env:VERTEX_HOME } else { Join-Path $HOME ".vertex" }
    $name = "vertex-windows-$arch"
    $archive = "$name.zip"
    $base = if ($version -eq "latest") {
        "https://github.com/$repo/releases/latest/download"
    } else {
        "https://github.com/$repo/releases/download/$version"
    }

    $tmp = Join-Path ([IO.Path]::GetTempPath()) ("vertex-install-" + [Guid]::NewGuid().ToString("N"))
    New-Item -ItemType Directory -Path $tmp | Out-Null
    try {
        Say "downloading $archive ($version)"
        try {
            Invoke-WebRequest -UseBasicParsing -Uri "$base/$archive" -OutFile (Join-Path $tmp $archive)
            Invoke-WebRequest -UseBasicParsing -Uri "$base/SHA256SUMS.txt" -OutFile (Join-Path $tmp "SHA256SUMS.txt")
        } catch {
            if ($arch -eq "aarch64" -and -not $env:VERTEX_VERSION) {
                Say "no ARM64 build in this release; trying the x64 build, which Windows runs emulated"
                $arch = "x86_64"; $name = "vertex-windows-x86_64"; $archive = "$name.zip"
                try {
                    Invoke-WebRequest -UseBasicParsing -Uri "$base/$archive" -OutFile (Join-Path $tmp $archive)
                    Invoke-WebRequest -UseBasicParsing -Uri "$base/SHA256SUMS.txt" -OutFile (Join-Path $tmp "SHA256SUMS.txt")
                } catch {
                    throw ("vertex-install: release $version has no Windows build yet: vsc can't link programs on Windows so far. " +
                        "Use Vertex in WSL for now: run 'wsl --install', then in the Linux shell: " +
                        "curl -fsSL https://vertex-language.github.io/install.sh | sh")
                }
            } else {
                $status = $null
                try { $status = [int] $_.Exception.Response.StatusCode } catch {}
                if ($status -eq 404) {
                    throw ("vertex-install: release $version has no Windows build yet: vsc can't link programs on Windows so far. " +
                        "Use Vertex in WSL for now: run 'wsl --install', then in the Linux shell: " +
                        "curl -fsSL https://vertex-language.github.io/install.sh | sh")
                }
                throw "vertex-install: couldn't download $base/$archive ($($_.Exception.Message))"
            }
        }

        $want = $null
        foreach ($line in Get-Content (Join-Path $tmp "SHA256SUMS.txt")) {
            $parts = $line -split "\s+", 2
            if ($parts.Count -eq 2 -and $parts[1].TrimStart("*") -eq $archive) { $want = $parts[0].ToLower() }
        }
        if (-not $want) { throw "vertex-install: SHA256SUMS.txt has no entry for $archive" }
        $got = (Get-FileHash -Algorithm SHA256 -Path (Join-Path $tmp $archive)).Hash.ToLower()
        if ($want -ne $got) { throw "vertex-install: checksum mismatch for $archive (expected $want, got $got): not installing" }
        Say "checksum ok"

        Expand-Archive -Path (Join-Path $tmp $archive) -DestinationPath $tmp -Force
        $src = Join-Path $tmp $name
        foreach ($exe in "vsc.exe", "vertex.exe") {
            if (-not (Test-Path (Join-Path $src "bin\$exe"))) { throw "vertex-install: $archive doesn't hold bin\$exe" }
        }

        # Replace the binaries and the library; keep VERTEX_HOME\git (fetched modules).
        $bin = Join-Path $home_ "bin"
        $lib = Join-Path $home_ "lib\vsc"
        New-Item -ItemType Directory -Force -Path $bin, $lib | Out-Null
        foreach ($old in (Join-Path $lib "library"), (Join-Path $lib "cache")) {
            if (Test-Path $old) { Remove-Item -Recurse -Force $old }
        }
        foreach ($exe in "vsc.exe", "vertex.exe") {
            Copy-Item -Force (Join-Path $src "bin\$exe") (Join-Path $bin $exe)
        }
        Copy-Item -Recurse (Join-Path $src "lib\vsc\library") (Join-Path $lib "library")

        # Build the standard library's metadata now, as `.\x.ps1 install` does.
        Say "building the standard library's metadata"
        $probe = Join-Path $tmp "probe"
        New-Item -ItemType Directory -Path $probe | Out-Null
        Set-Content -Path (Join-Path $probe "main.vs") -Value "package main`n`nfunc main() {}`n" -NoNewline
        & (Join-Path $bin "vsc.exe") --emit=metadata --module-type bin -o (Join-Path $probe "main.vmeta") (Join-Path $probe "main.vs")
        if ($LASTEXITCODE -ne 0) { Say "warning: vsc couldn't build the standard library's metadata; it will try again on first use" }

        $ver = & (Join-Path $bin "vertex.exe") --version 2> $null
        Say "installed $ver in $home_"
    } finally {
        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue $tmp
    }

    # vsc links with the MSVC linker (link.exe), from Visual Studio or its Build Tools.
    $vswhere = Join-Path ${env:ProgramFiles(x86)} "Microsoft Visual Studio\Installer\vswhere.exe"
    $hasMsvc = (Get-Command link.exe -ErrorAction SilentlyContinue) -or
        ((Test-Path $vswhere) -and (& $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath))
    if (-not $hasMsvc) {
        Say "warning: vertex links programs with the MSVC linker, which isn't installed. Install the Visual Studio Build Tools with the C++ workload:"
        Say "    winget install Microsoft.VisualStudio.2022.BuildTools --override `"--add Microsoft.VisualStudio.Workload.VCTools --includeRecommended --passive`""
    }

    $userPath = [Environment]::GetEnvironmentVariable("Path", "User")
    $entries = @(); if ($userPath) { $entries = $userPath -split ";" | Where-Object { $_ } }
    if ($entries -notcontains $bin) {
        if ($env:VERTEX_NO_MODIFY_PATH -eq "1") {
            Say "add $bin to your PATH"
        } else {
            [Environment]::SetEnvironmentVariable("Path", (@($bin) + $entries) -join ";", "User")
            Say "added $bin to your user PATH"
        }
    }
    if (($env:Path -split ";") -notcontains $bin) { $env:Path = "$bin;$env:Path" }
    Say "done: run 'vertex --version' (new terminals pick up the PATH too)"
}

Install-Vertex

# MPayne2-nx: the Switch NRO from your own Max Payne 2 disc, in one command. BUILD.md says what to install first and
# what each step does.
#
#   build_nro.bat "D:\Games\Max Payne 2.iso"          (or drag the .iso, or the disc's folder, onto build_nro.bat)
#   powershell -ExecutionPolicy Bypass -File build_nro.ps1 -Game <.iso or folder> [-Out <folder>] [-Jobs N]
#                                                          [-NoGameFiles] [-DevkitPro C:\devkitPro]
#
# It checks the tools, takes default.xbe from your disc (the supported NTSC-U one, TT-012, checked by its SHA-256),
# recompiles it to C++ (ferramentas\recompilar.ps1), builds the deko3d NRO with devkitPro (ferramentas\build_switch.sh)
# and lays out the SD card folder <Out>\switch\MPayne2-nx\: MPayne2-nx.nro, MPayne2-nx.toml (the shipped settings) and
# game\ (your disc's files; -NoGameFiles leaves them out). Out is the sd folder here unless given. Run it again after
# an update (git pull): it rebuilds only what changed and keeps the extracted disc.
#
# The NRO holds the game's recompiled code: it is for your own console. Never share it.
param(
    [Parameter(Position = 0)][string]$Game = '',
    [string]$Out = '',
    [int]$Jobs = 0,
    [switch]$NoGameFiles,
    [string]$DevkitPro = 'C:\devkitPro'
)
$ErrorActionPreference = 'Stop'
$root = $PSScriptRoot
$port = 'MPayne2-nx'
$buildDir = Join-Path $root 'build\mp2-dk'
$started = Get-Date

function Write-Step([string]$text) { Write-Host ''; Write-Host "== $text" -ForegroundColor Cyan }
function Stop-Build([string]$text) {
    Write-Host ''
    Write-Host "STOPPED: $text" -ForegroundColor Red
    Write-Host 'BUILD.md (Troubleshooting) has the usual causes.'
    exit 1
}
function ConvertTo-Posix([string]$p) {  # C:\a\b -> /c/a/b, for devkitPro's bash
    $p = $p -replace '\\', '/'
    if ($p -match '^([A-Za-z]):(.*)$') { $p = '/' + $Matches[1].ToLower() + $Matches[2] }
    $p
}
function Find-Python {  # a real Python 3.8+ (not the Microsoft Store stub that only opens the Store)
    foreach ($t in @('py -3', 'python', 'python3')) {
        $parts = $t.Split(' ')
        $cmd = Get-Command $parts[0] -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1
        if (-not $cmd) { continue }
        # no double quotes in the code: Windows PowerShell passes them to a program unescaped
        $a = @($parts | Select-Object -Skip 1) + @('-c', 'import sys; print(sys.executable if sys.version_info >= (3, 8) else str())')
        $exe = $null
        try { $exe = & $cmd.Source @a 2>$null | Select-Object -First 1 } catch { $exe = $null }
        if ($exe) { $exe = "$exe".Trim() }
        if ($exe -and (Test-Path -LiteralPath $exe)) { return $exe }
    }
    return $null
}

Write-Host "MPayne2-nx: building the Switch NRO from your own disc" -ForegroundColor Cyan

# ---- 1. the tools ------------------------------------------------------------------------------------------------
Write-Step 'Step 1 of 5: checking the tools'
if ($root -match '[^\x00-\x7F]') {
    Stop-Build ("this folder's path has an accented or special character: $root`n" +
                "Move the MPayne2-nx folder to a plain path such as C:\MPayne2-nx (the recompiler opens files with ANSI paths).")
}
$missing = @()
$packages = @()
$vs = $null
$vswhere = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer\vswhere.exe"
if (Test-Path -LiteralPath $vswhere) {
    $vs = & $vswhere -latest -products * -requires Microsoft.VisualStudio.Component.VC.Tools.x86.x64 -property installationPath |
          Select-Object -First 1
}
if (-not $vs) {
    $missing += "Visual Studio 2022 Build Tools with the workload 'Desktop development with C++'"
} elseif (-not (Test-Path -LiteralPath "$vs\VC\Tools\Llvm\x64\bin\clang-cl.exe") -and
          -not (Test-Path -LiteralPath 'C:\Program Files\LLVM\bin\clang-cl.exe')) {
    $missing += "Visual Studio's component 'C++ Clang tools for Windows' (Visual Studio Installer > Modify > Individual components)"
}
if (-not (Test-Path -LiteralPath "$DevkitPro\msys2\usr\bin\bash.exe")) {
    $missing += "devkitPro in $DevkitPro (its Windows installer, with 'Switch Development'; or give -DevkitPro <folder>)"
} else {
    if (-not (Test-Path -LiteralPath "$DevkitPro\devkitA64\bin\aarch64-none-elf-g++.exe") -or
        -not (Test-Path -LiteralPath "$DevkitPro\libnx\lib\libnx.a") -or
        -not (Test-Path -LiteralPath "$DevkitPro\cmake\Switch.cmake")) { $packages += 'switch-dev' }
    if (-not (Test-Path -LiteralPath "$DevkitPro\libnx\lib\libdeko3d.a")) { $packages += 'deko3d' }
    if (-not (Test-Path -LiteralPath "$DevkitPro\msys2\usr\bin\cmake.exe")) { $packages += 'cmake' }
    if (-not (Test-Path -LiteralPath "$DevkitPro\msys2\usr\bin\make.exe")) { $packages += 'make' }
    if ($packages) { $missing += "devkitPro packages: $($packages -join ', ')" }
}
$py = Find-Python
if (-not $py) { $missing += "Python 3 (python.org; tick 'Add python.exe to PATH' in its installer)" }
foreach ($f in @('glslang\CMakeLists.txt', 'imgui\imgui.cpp', 'tomlplusplus\include\toml++\toml.hpp',
                 'uam\uam_api.h', 'spirv-cross\spirv_glsl.cpp')) {
    if (-not (Test-Path -LiteralPath "$root\third_party\$f")) {
        $missing += "third_party\${f}: this copy of the source is incomplete; download it again (git clone, or Code > Download ZIP)"
        break
    }
}
if ($missing) {
    Write-Host 'Missing:' -ForegroundColor Yellow
    foreach ($m in $missing) { Write-Host "  - $m" }
    if ($packages) {
        Write-Host ''
        Write-Host "Open 'MSYS2' from the devkitPro folder in the Start menu and run:"
        Write-Host '  pacman -S --needed switch-dev deko3d cmake make'
    }
    Stop-Build 'install what is missing (BUILD.md, step 1), then run this again.'
}
$ramGB = [math]::Floor((Get-CimInstance Win32_ComputerSystem).TotalPhysicalMemory / 1GB)
$cores = [Environment]::ProcessorCount
if ($Jobs -le 0) { $Jobs = [int][math]::Max(2, [math]::Min($cores, [math]::Floor($ramGB / 2.5))) }
$freeGB = [math]::Floor((New-Object System.IO.DriveInfo ([IO.Path]::GetPathRoot($root))).AvailableFreeSpace / 1GB)
Write-Host "  Visual Studio: $vs"
Write-Host "  devkitPro:     $DevkitPro"
Write-Host "  Python:        $py"
Write-Host "  This PC:       $ramGB GB of memory, $cores threads: $Jobs files compiled at a time; $freeGB GB free"
if ($ramGB -lt 12) { Write-Host '  Less than 12 GB of memory: if the build dies without a message, run again with -Jobs 2.' -ForegroundColor Yellow }
if ($freeGB -lt 6) { Write-Host '  Under 6 GB free on this drive: the build needs about 2 GB and the disc files 1.7 GB.' -ForegroundColor Yellow }

# ---- 2. the disc ---------------------------------------------------------------------------------------------------
Write-Step 'Step 2 of 5: reading your disc'
if (-not $Game) {
    Write-Host 'Your Max Payne 2 disc (Xbox, NTSC-U): drag its .iso, or the folder it was extracted to, into this window and press Enter.'
    $Game = Read-Host 'Disc'
}
$Game = $Game.Trim().Trim('"')
if (-not $Game -or -not (Test-Path -LiteralPath $Game)) { Stop-Build "not found: $Game" }
$Game = (Resolve-Path -LiteralPath $Game).Path
$isIso = -not (Test-Path -LiteralPath $Game -PathType Container)
if ($isIso -and [IO.Path]::GetExtension($Game) -ne '.iso') { Stop-Build "expected an .iso file or the disc's folder: $Game" }
if (-not $Out) { $Out = Join-Path $root 'sd' }
New-Item -ItemType Directory -Force $Out | Out-Null
$Out = (Resolve-Path -LiteralPath $Out).Path
$sdDir = Join-Path $Out "switch\$port"
New-Item -ItemType Directory -Force $sdDir | Out-Null
New-Item -ItemType Directory -Force (Join-Path $root 'build') | Out-Null
$want = ((Get-Content -Raw -LiteralPath "$root\installer\release\manifest.json" | ConvertFrom-Json).builds[0].exe_sha256).ToLower()

if ($NoGameFiles) {
    if ($isIso) { $discDir = Join-Path $root 'build\disc' } else { $discDir = $Game }
} else {
    $discDir = Join-Path $sdDir 'game'
}
if ($isIso) {
    $iso = Get-Item -LiteralPath $Game
    $marker = Join-Path $root 'build\disc_extracted.txt'
    $stamp = "$($iso.FullName)|$($iso.Length)|$($iso.LastWriteTimeUtc.Ticks)|$discDir|$([bool]$NoGameFiles)"
    $done = (Test-Path -LiteralPath $marker) -and ((Get-Content -Raw -LiteralPath $marker).Trim() -eq $stamp) -and
            (Test-Path -LiteralPath (Join-Path $discDir 'default.xbe'))
    if ($done) {
        Write-Host "  Already extracted to $discDir"
    } else {
        if ($NoGameFiles) {
            Write-Host "  Taking default.xbe from $($iso.Name)"
            & $py -I "$root\tools\extract_xiso.py" $Game $discDir --only default.xbe
        } else {
            Write-Host "  Extracting $($iso.Name) to $discDir (about 1.7 GB)"
            & $py -I "$root\tools\extract_xiso.py" $Game $discDir
        }
        if ($LASTEXITCODE -ne 0) { Stop-Build "could not read $Game as an Xbox disc image." }
        Set-Content -LiteralPath $marker -Value $stamp -Encoding ascii
    }
} else {
    if (-not $NoGameFiles -and ($Game.TrimEnd('\') -ne $discDir.TrimEnd('\'))) {
        Write-Host "  Copying the disc's files to $discDir"
        & robocopy $Game $discDir /E /NFL /NDL /NJH /NJS /NP /R:1 /W:1 | Out-Null
        if ($LASTEXITCODE -ge 8) { Stop-Build "copying $Game to $discDir failed (robocopy $LASTEXITCODE)." }
    }
}
$xbe = Join-Path $discDir 'default.xbe'
if (-not (Test-Path -LiteralPath $xbe)) { Stop-Build "no default.xbe in ${discDir}: is this the Max Payne 2 disc?" }
if (-not $NoGameFiles -and -not (Test-Path -LiteralPath (Join-Path $discDir 'DATA.RAS'))) {
    Stop-Build "no DATA.RAS in ${discDir}: the disc's files are incomplete."
}
$have = (Get-FileHash -LiteralPath $xbe -Algorithm SHA256).Hash.ToLower()
if ($have -ne $want) {
    Stop-Build ("this default.xbe is not the version the port supports (Max Payne 2, Xbox, NTSC-U, TT-012).`n" +
                "  yours:     $have`n  supported: $want")
}
Write-Host '  default.xbe is the supported version (NTSC-U, TT-012).'
New-Item -ItemType Directory -Force "$root\exemplos\mp2\assets" | Out-Null
$assetXbe = "$root\exemplos\mp2\assets\default.xbe"
if (-not (Test-Path -LiteralPath $assetXbe) -or (Get-FileHash -LiteralPath $assetXbe -Algorithm SHA256).Hash.ToLower() -ne $want) {
    Copy-Item -LiteralPath $xbe $assetXbe -Force  # only when it differs: a rerun rebuilds nothing it need not
}

# ---- 3. the recompile ---------------------------------------------------------------------------------------------
Write-Step 'Step 3 of 5: recompiling default.xbe to C++ (a minute or two)'
# Visual Studio's VsDevCmd.bat looks for vswhere.exe on the PATH and says so when it is not there
$env:PATH = "${env:ProgramFiles(x86)}\Microsoft Visual Studio\Installer;$env:PATH"
try {
    & "$root\ferramentas\recompilar.ps1" -Jogo "$root\exemplos\mp2" -VsDir $vs
} catch {
    Stop-Build "the recompile failed: $($_.Exception.Message)"
}

# ---- 4. the NRO ---------------------------------------------------------------------------------------------------
Write-Step "Step 4 of 5: building the NRO with devkitPro ($Jobs files at a time: about 4 minutes on a 16-core PC, longer on fewer cores)"
$env:PYTHON_EXECUTABLE = ConvertTo-Posix $py
$env:CMAKE_EXTRA = '-DPORT_RENDERER=dk'
$env:JOBS = "$Jobs"
$env:BUILD_DIR = ConvertTo-Posix $buildDir
$env:CHERE_INVOKING = '1'  # the login shell stays in this folder
$env:MSYSTEM = 'MSYS'       # devkitPro's own environment, whichever shell started this one (Git Bash sets MINGW64)
Remove-Item Env:PWD, Env:OLDPWD -ErrorAction SilentlyContinue  # another shell's folder, which bash would take as its own
Push-Location -LiteralPath $root
try {
    & "$DevkitPro\msys2\usr\bin\bash.exe" -lc 'bash ./ferramentas/build_switch.sh exemplos/mp2 2>&1 | tee build/build_nro.log; exit ${PIPESTATUS[0]}'
    $rc = $LASTEXITCODE
} finally {
    Pop-Location
}
if ($rc -ne 0) { Stop-Build "the build failed (exit $rc): the end of build\build_nro.log says why." }
$nro = Join-Path $buildDir "$port.nro"
if (-not (Test-Path -LiteralPath $nro)) { Stop-Build "the build ended without $nro (build\build_nro.log)." }
$renderer = (Select-String -LiteralPath "$buildDir\CMakeCache.txt" -Pattern '^PORT_RENDERER:STRING=(.*)$').Matches[0].Groups[1].Value
if ($renderer -ne 'dk') { Stop-Build "the build used the '$renderer' renderer, not deko3d (dk)." }

# ---- 5. the SD card folder ----------------------------------------------------------------------------------------
Write-Step 'Step 5 of 5: laying out the SD card folder'
Copy-Item -LiteralPath $nro $sdDir -Force
Copy-Item -LiteralPath "$root\package\$port.toml" $sdDir -Force
$sha = (Get-FileHash -LiteralPath (Join-Path $sdDir "$port.nro") -Algorithm SHA256).Hash.Substring(0, 8).ToLower()
$mins = [math]::Round(((Get-Date) - $started).TotalMinutes)

Write-Host ''
Write-Host "Done in $mins minutes." -ForegroundColor Green
Write-Host "  The port:  $sdDir\$port.nro ($sha)"
Write-Host "  SD card:   copy the folder $Out\switch to the root of your SD card (it merges with the switch folder there)."
if ($NoGameFiles) {
    Write-Host "             The disc's files were left out: the card needs them in switch\$port\game\ (BUILD.md, step 4)."
}
Write-Host "             Already have the port on the card? Copy only $port.nro over the old one: your settings"
Write-Host "             ($port.toml) and your saves (the hdd folder) stay as they are."
Write-Host '  To play:   on the Switch, hold R while starting any installed game, then pick MPayne2-nx in hbmenu.'
Write-Host ''
Write-Host 'This NRO holds the game''s recompiled code: it is for your own console. Never share it.' -ForegroundColor Yellow
exit 0

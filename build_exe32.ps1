# Builds the 32-bit (x86) Windows release: two standalone .exe files (no Python needed) packed
# in a zip. Runs on 32-bit Windows as well as on 64-bit Windows.
#
#   powershell -ExecutionPolicy Bypass -File build_exe32.ps1
#   powershell -ExecutionPolicy Bypass -File build_exe32.ps1 -Python C:\Python313-32\python.exe
#
# PyInstaller builds for the bitness of the Python it runs in, so this needs a 32-bit Python
# (python.org installer "Windows installer (32-bit)"). Without -Python the newest 32-bit Python
# known to the py launcher is used.
#
# The version comes from kkl/__init__.py (__version__); the GitHub release tag must be v<version>.
# PyInstaller works in %TEMP%\mitsu-kkl-build32; the finished folder and zip are copied to .\dist
# (ignored by git).
param([string]$Python)
$ErrorActionPreference = "Stop"

if (-not $Python) {
    $line = py -0p 2>$null | Where-Object { $_ -match '-32' } | Select-Object -First 1
    if (-not $line) { throw "no 32-bit Python found (py -0p); install one or pass -Python <path>" }
    $Python = ($line -replace '^\s*-V:\S+\s+(\*\s+)?', '').Trim()
}
$bits = & $Python -c "import struct; print(struct.calcsize('P') * 8)"
if ($bits -ne "32") { throw "$Python is $bits-bit, a 32-bit Python is needed" }
Write-Output "using $Python"

$src = $PSScriptRoot
$m = Select-String -Path (Join-Path $src "kkl\__init__.py") -Pattern '__version__\s*=\s*"([^"]+)"'
if (-not $m) { throw "__version__ not found in kkl\__init__.py" }
$Version = $m.Matches[0].Groups[1].Value
$work = Join-Path $env:TEMP "mitsu-kkl-build32"
$dist = Join-Path $work "dist"

& $Python -m pip install --quiet --upgrade pyinstaller pyserial
if ($LASTEXITCODE) { throw "pip install failed" }

# The GUI carries its welcome texts (welcome\pl.md, welcome\en.md) inside the .exe.
$readmes = @("--add-data", "$src\welcome;welcome")
$apps = @(
    @{ Name = "mut_gui";   Mode = "--windowed"; Extra = $readmes },   # GUI, no console window
    @{ Name = "kkl_probe"; Mode = "--console";  Extra = @() }         # command-line probe
)
foreach ($app in $apps) {
    $extra = $app.Extra
    & $Python -m PyInstaller --noconfirm --clean --onefile $app.Mode --name $app.Name @extra `
        --distpath $dist --workpath (Join-Path $work "build") --specpath $work `
        (Join-Path $src "$($app.Name).py")
    if ($LASTEXITCODE) { throw "PyInstaller failed for $($app.Name)" }
}

$name = "mitsu-kkl-$Version-windows-x86"
$pkg = Join-Path $work $name
if (Test-Path $pkg) { Remove-Item $pkg -Recurse -Force }
New-Item -ItemType Directory $pkg | Out-Null
Copy-Item (Join-Path $dist "mut_gui.exe"), (Join-Path $dist "kkl_probe.exe") $pkg
foreach ($f in "README.md", "README.pl.md", "INSTRUKCJA.md", "PID_znaczenia.md", "LICENSE", "dtc_definitions.csv") {
    Copy-Item (Join-Path $src $f) $pkg
}

# Ship the PID names found so far, with only a short basic list switched on
# (all ~170 PIDs on the list would make one polling cycle take ~0.8 s).
$env:PYTHONPATH = $src
& $Python -c @"
from kkl import piddefs
defs, problems, keep, _ = piddefs.load_defs(r'$src\pid_definicje.csv')
basic = {0x07, 0x10, 0x11, 0x14, 0x15, 0x17, 0x21, 0x24, 0x40, 0x45}
for pid, d in defs.items():
    d.active = pid in basic
piddefs.save_defs(r'$pkg\pid_definitions.csv', defs, keep)
"@
if ($LASTEXITCODE) { throw "writing pid_definitions.csv failed" }

$zip = Join-Path $work "$name.zip"
if (Test-Path $zip) { Remove-Item $zip -Force }
Compress-Archive -Path (Join-Path $pkg "*") -DestinationPath $zip

$out = Join-Path $src "dist"
New-Item -ItemType Directory $out -Force | Out-Null
if (Test-Path (Join-Path $out $name)) { Remove-Item (Join-Path $out $name) -Recurse -Force }
Copy-Item $pkg $out -Recurse
Copy-Item $zip $out -Force
Write-Output "built: $(Join-Path $out "$name.zip")"
Write-Output "exe:   $(Join-Path $out $name)"

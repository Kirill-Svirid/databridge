param(
    [switch]$Debug,
    [switch]$Objdump,
    [switch]$Serve,
    [int]$Port = 8000
)

function Invoke-Step {
    param([string]$Name, [string]$Target, [scriptblock]$Action)
    Write-Host "==> $Name : $Target" -ForegroundColor Cyan
    & $Action
    if ($LASTEXITCODE -ne 0) { throw "$Name failed (exit $LASTEXITCODE)" }
}

$ErrorActionPreference = "Stop"
$Bin = "bin"
$Src = "src"
New-Item -ItemType Directory -Force -Path $Bin | Out-Null

$mainObj = "$Bin\main.o"
$sqliteObj = "$Bin\sqlite3_wasm.o"
$outPath = "$Bin\sqlite_plugin.wasm"
$dumpPath = "$Bin\dump.txt"

$odinArgs = @(
    "-target:freestanding_wasm32"
    "-build-mode:obj"
    "-out:$mainObj"
)
if ($Debug) {
    $odinArgs += @("-o:none", "-debug")
}
else {
    $odinArgs += "-o:speed"
}

Invoke-Step "odin build" $mainObj { odin build $Src @odinArgs }

$wasmldArgs = @(
    "-o", $outPath
    "--no-entry"
    "--export-table"
)
if (!$Debug) {
    $wasmldArgs += "--strip-debug"
}

Invoke-Step "wasm-ld" $outPath { wasm-ld $mainObj $sqliteObj @wasmldArgs }

if ($Objdump) {
    Invoke-Step "wasm-objdump" $dumpPath { wasm-objdump -x $outPath *> $dumpPath }
}

if ($Serve) {
    $html = Get-Content -Path ".\index.html"
    Set-Content -Path "$Bin\index.html" -Value $html -Encoding UTF8

    Write-Host "Serving $Bin at http://localhost:$Port" -ForegroundColor Green
    Write-Host "Open http://localhost:$Port/index.html and F12 for DevTools" -ForegroundColor Green
    & python -m http.server $Port -d $Bin
}
param(
    [switch]$Debug,
    [switch]$Objdump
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
    "-o" , $outPath
    "--no-entry"
    "--export-table"
)
if (!$Debug) { $wasmldArgs += @("--strip-debug") }


Invoke-Step "wasm-ld" $outPath { wasm-ld $mainObj $sqliteObj @wasmldArgs }

if ($Objdump) {
    Invoke-Step "wasm-objdump" $dumpPath { wasm-objdump -x $outPath *> $dumpPath }
}

Write-Host "Plugin build OK -> $outPath" -ForegroundColor Green
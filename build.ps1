$ErrorActionPreference = "Stop"
$Bin = "bin"
New-Item -ItemType Directory -Force -Path $Bin | Out-Null

$outPath = "$Bin\plugin.wasm"

$odinArgs = @(
    "-target:freestanding_wasm32"
    "-o:speed"
    "-build-mode:obj"
    "-out:$Bin\main.o"
)

odin build . @odinArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "Odin compile failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
}




wasm-ld `
    "bin\main.o" `
    "bin\sqlite3_wasm.o" `
    "-o" "bin\plugin.wasm" `
    "--no-entry" `
     "--export-table" `
    "--export=get_sqlite_version" `
    "--export=check_db" `
    # "--initial-memory=33554432" `

Write-Host "Plugin build OK -> $outPath" -ForegroundColor Green


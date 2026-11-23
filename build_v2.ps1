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

& odin build . @odinArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "Odin compile failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
}

& wasm-ld `
    "$Bin\main.o" `
    "$Bin\sqlite3_wasm.o" `
    "-o" $outPath `
    "--no-entry" `
    "--export-table" `
    "--export=get_version" `
    "--export=check_db" `
    "--export=hello_world" `

if ($LASTEXITCODE -ne 0) {
    Write-Host "wasm-ld failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
}

& wasm-objdump -x $outPath *> "$Bin\dump.txt"
if ($LASTEXITCODE -ne 0) {
    Write-Host "wasm-objdump failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
}

Write-Host "Plugin build OK -> $outPath" -ForegroundColor Green
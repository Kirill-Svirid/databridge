$ErrorActionPreference = "Stop"
$Bin = "bin"
$Src = "src"
New-Item -ItemType Directory -Force -Path $Bin | Out-Null

$outPath = "$Bin\sqlite_plugin.wasm"

$odinArgs = @(
    "-target:freestanding_wasm32"
    "-o:speed"
    "-build-mode:obj"
    "-out:$Bin\main.o"
)

& odin build $Src @odinArgs
if ($LASTEXITCODE -ne 0) {
    Write-Host "Odin compile failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
} 


$wasmExports = @(
    "get_version"
    "check_db"
    "hello_world"
)

$wasmldArgs = @(
    "--no-entry" 
    "--export-table" 
)


foreach ($e in $wasmExports) {
    $wasmldArgs += "--export=$e"
}

& wasm-ld "$Bin\main.o" "$Bin\sqlite3_wasm.o" "-o" $outPath @wasmldArgs

if ($LASTEXITCODE -ne 0) {
    Write-Host "wasm-ld failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
}
else {
    Write-Host "wasm-ld OK" -ForegroundColor Green
}

& wasm-objdump -x $outPath *> "$Bin\dump.txt"
if ($LASTEXITCODE -ne 0) {
    Write-Host "wasm-objdump failed (exit $LASTEXITCODE)" -ForegroundColor Red
    exit $LASTEXITCODE
}
else {
    Write-Host "wasm objdump OK -> $Bin\dump.txt" -ForegroundColor Green
}

Write-Host "Plugin build OK -> $outPath" -ForegroundColor Green
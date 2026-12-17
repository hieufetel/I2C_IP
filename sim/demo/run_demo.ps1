# Runs the Icarus demo (write 2 bytes to a target at 0x50, read them back) and renders the waveform.
# Usage (from this folder):  .\run_demo.ps1
# Needs iverilog/vvp on PATH (or set $env:IVERILOG_BIN to their folder).
# The PNG needs Python with Pillow (python on PATH, or set $env:DEMO_PYTHON).
$ErrorActionPreference = "Stop"
$here = $PSScriptRoot
$rtl = Join-Path $here "..\..\rtl"
if ($env:IVERILOG_BIN) { $env:PATH = "$env:IVERILOG_BIN;$env:PATH" }
$python = if ($env:DEMO_PYTHON) { $env:DEMO_PYTHON } else { "python" }
Push-Location $here
try {
    iverilog -g2012 -o demo.vvp demo_tb.sv "$rtl\i2c_fifo.sv" "$rtl\i2c_filter.sv" "$rtl\i2c_regs.sv" `
        "$rtl\i2c_master.sv" "$rtl\i2c_top.sv"
    vvp -n demo.vvp | Tee-Object -FilePath demo.log
    try { & $python wave.py demo.vcd demo_wave.png }
    catch { Write-Host "No Python with Pillow: open demo.vcd in a waveform viewer instead." }
} finally { Pop-Location }

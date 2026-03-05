# Run Habitlist in desktop mode
# Usage: .\scripts\run-desktop.ps1

$env:HABITLIST_DESKTOP = "1"
& mix run --no-halt

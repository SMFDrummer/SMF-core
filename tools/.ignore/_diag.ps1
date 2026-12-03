$ErrorActionPreference = 'Continue'
Set-StrictMode -Version Latest
Add-Type -AssemblyName System.Drawing

$path = Join-Path $PSScriptRoot 'build-qubit.ps1'
$tokens = $null
$errors = $null
$ast = [System.Management.Automation.Language.Parser]::ParseFile($path, [ref]$tokens, [ref]$errors)

# Run the script with the error traceback printed.
try {
    & $path
}
catch {
    "MESSAGE : " + $_.Exception.Message
    "POSITION: line " + $_.InvocationInfo.ScriptLineNumber + " char " + $_.InvocationInfo.OffsetInLine
    "TEXT    : " + $_.InvocationInfo.Line.Trim()
    "STACK   :"
    $_.ScriptStackTrace -split "`n" | Select-Object -First 6 | ForEach-Object { "   $_" }
}

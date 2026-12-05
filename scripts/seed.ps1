[CmdletBinding()]
param(
    [ValidateSet('accounts', 'demo')]
    [string]$Mode = 'demo'
)

$ErrorActionPreference = 'Stop'
$fileName = if ($Mode -eq 'demo') { 'seed_demo.sql' } else { 'seed.sql' }
$seed = Get-Item -LiteralPath (Join-Path $PSScriptRoot "../supabase/$fileName") -ErrorAction Stop
if ($seed.PSIsContainer -or [string]::IsNullOrWhiteSpace([IO.File]::ReadAllText($seed.FullName))) {
    throw "Expected a non-empty SQL file at $($seed.FullName)."
}

if ([string]::IsNullOrWhiteSpace($env:DATABASE_URL)) {
    Write-Output "In the target Supabase project's SQL Editor, paste the full contents of supabase/$fileName into a new query and click Run."
    return
}

$psql = (Get-Command psql -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1).Source
if (-not $psql -and $env:ProgramFiles) {
    $psql = Get-ChildItem -Path "$env:ProgramFiles/PostgreSQL/*/bin/psql.exe" -ErrorAction SilentlyContinue |
        Sort-Object { $_.VersionInfo.FileMajorPart } -Descending | Select-Object -First 1 -ExpandProperty FullName
}
if (-not $psql) {
    throw 'Install the PostgreSQL command-line tools and add psql to PATH to seed via DATABASE_URL.'
}

$previousEncoding = $env:PGCLIENTENCODING
try {
    $env:PGCLIENTENCODING = 'UTF8'
    & $psql -X --no-password --set=ON_ERROR_STOP=1 --single-transaction --dbname $env:DATABASE_URL --file $seed.FullName
    if ($LASTEXITCODE -ne 0) { throw "psql failed to apply $fileName (exit code $LASTEXITCODE)." }
    Write-Output "Applied $fileName ($Mode mode)."
} finally {
    $env:PGCLIENTENCODING = $previousEncoding
}

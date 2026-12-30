# Restart the local preview created in build/, without changing server/.env.
# A clean checkout can use a separate PostgreSQL instance as described in docs/backend/core-api.md.
[CmdletBinding()]
param([switch] $Tests, [switch] $Migrate)
$ErrorActionPreference = 'Stop'
$root = Split-Path -Parent $PSScriptRoot
$build = Join-Path $root 'build'
$data = Join-Path $build 'core-pg-data'
$passwordFile = Join-Path $build 'core-pg.key'
$control = Join-Path $build 'pg-for-laravel/node_modules/@embedded-postgres/windows-x64/native/bin/pg_ctl.exe'
foreach ($file in @($passwordFile, $control, (Join-Path $data 'PG_VERSION'))) {
    if (!(Test-Path -LiteralPath $file -PathType Leaf)) {
        throw 'The local test cluster is unavailable. See docs/backend/core-api.md to use a new development database.'
    }
}
$port = if ($Tests) { 18082 } else { 18083 }
$database = if ($Tests) { 'postgres' } else { 'meeting_demo' }
& $control -D $data status *> $null
if ($LASTEXITCODE -ne 0) {
    & $control -D $data -l (Join-Path $build 'core-postgres.log') -o '-h 127.0.0.1 -p 55439' -w start
    if ($LASTEXITCODE -ne 0) { throw 'Could not start the local database.' }
}
$old = @{}
foreach ($key in 'DATABASE_URL','APP_URL','APP_ENV','SESSION_DRIVER','CACHE_STORE','CORE_API_ENABLED') {
    $old[$key] = [Environment]::GetEnvironmentVariable($key, 'Process')
}
Push-Location (Join-Path $root 'server')
try {
    $secret = [IO.File]::ReadAllText($passwordFile).Trim()
    $env:DATABASE_URL = "postgres://meeting_core:$secret@127.0.0.1:55439/${database}?sslmode=disable"
    $env:APP_URL = "http://127.0.0.1:$port"
    $env:APP_ENV = 'local'
    $env:SESSION_DRIVER = 'memory'
    $env:CACHE_STORE = 'memory'
    $env:CORE_API_ENABLED = 'true'
    if ($Migrate) {
        go run . migrate
        if ($LASTEXITCODE -ne 0) { throw 'Migration failed.' }
    }
    go run . serve --host 127.0.0.1 --port $port
    if ($LASTEXITCODE -ne 0) { throw 'Could not start the local preview.' }
} finally {
    Pop-Location
    foreach ($key in $old.Keys) {
        [Environment]::SetEnvironmentVariable($key, $old[$key], 'Process')
    }
}

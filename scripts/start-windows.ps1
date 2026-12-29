# Starts PostgreSQL (port 5433), Redis, the Rails API, Sidekiq and the frontend, then opens the browser.
# Services that are already running are left alone.
$ErrorActionPreference = "Stop"
$root = Split-Path $PSScriptRoot -Parent
$data = Join-Path $HOME ".meridian-dev"
$logs = Join-Path $data "logs"
$pgBin = "C:\Program Files\PostgreSQL\17\bin"
$ruby = "C:\Ruby33-x64\bin"
$redis = Join-Path $data "memurai\Memurai\memurai.exe"
$env:PATH = "$ruby;$pgBin;$env:PATH"
$env:POSTGRES_HOST = "127.0.0.1"
$env:POSTGRES_PORT = "5433"
$env:POSTGRES_USER = "meridian"
$env:POSTGRES_PASSWORD = "meridian_dev_password"
$env:REDIS_URL = "redis://127.0.0.1:6379/0"
$env:RAILS_ENV = "development"

foreach ($path in "$ruby\ruby.exe", "$pgBin\postgres.exe", $redis) {
    if (-not (Test-Path $path)) { throw "Missing $path - see 'Windows, one command' in README.md" }
}
New-Item -ItemType Directory -Force $logs, "$data\redisdata" | Out-Null

function Test-Port($port) {
    [bool](Get-NetTCPConnection -State Listen -LocalPort $port -ErrorAction SilentlyContinue)
}
function Wait-Port($port, $name) {
    for ($i = 0; $i -lt 60; $i++) { if (Test-Port $port) { return }; Start-Sleep -Milliseconds 500 }
    throw "$name did not start - see $logs"
}
function Start-Background($name, $file, $arguments, $dir) {
    Write-Host "Starting $name..."
    $p = Start-Process $file -ArgumentList $arguments -WorkingDirectory $dir -WindowStyle Hidden -PassThru `
        -RedirectStandardOutput "$logs\$name.log" -RedirectStandardError "$logs\$name.err.log"
    Set-Content "$data\$name.pid" $p.Id
}

if (-not (Test-Path "$data\pgdata\PG_VERSION")) {
    $pw = "$data\pw.txt"
    [IO.File]::WriteAllText($pw, $env:POSTGRES_PASSWORD)
    & "$pgBin\initdb.exe" -D "$data\pgdata" -U meridian -A scram-sha-256 --pwfile=$pw -E UTF8 --locale=C | Out-Null
    Remove-Item $pw
}
if (-not (Test-Port 5433)) {
    Start-Background "postgres" "$pgBin\postgres.exe" "-D `"$data\pgdata`" -p 5433 -c listen_addresses=127.0.0.1" $data
}
if (-not (Test-Port 6379)) {
    Start-Background "redis" $redis "--port 6379 --bind 127.0.0.1" "$data\redisdata"
}
Wait-Port 5433 "PostgreSQL"
Wait-Port 6379 "Redis"
Start-Sleep 1

$api = Join-Path $root "backend"
if (-not (Test-Port 3000)) {
    Push-Location $api
    try {
        & "$ruby\bundle.bat" install --quiet
        & "$ruby\bundle.bat" exec rails db:create db:migrate db:seed
        if ($LASTEXITCODE -ne 0) { throw "Database setup failed" }
    } finally { Pop-Location }
    Start-Background "api" "$ruby\ruby.exe" "-S bundle exec puma -C config/puma.rb" $api
    Start-Background "sidekiq" "$ruby\ruby.exe" "-S bundle exec sidekiq -C config/sidekiq.yml" $api
}
$web = Join-Path $root "frontend"
if (-not (Test-Port 5173)) {
    if (-not (Test-Path "$web\node_modules")) { Push-Location $web; npm.cmd install; Pop-Location }
    Start-Background "frontend" "node.exe" "node_modules\vite\bin\vite.js --host 127.0.0.1" $web
}
Wait-Port 3000 "API"
Wait-Port 5173 "Frontend"
Write-Host "Ready: http://127.0.0.1:5173  (demo@meridian.local / DemoPass123!)"
Start-Process "http://127.0.0.1:5173"

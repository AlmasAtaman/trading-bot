# Stops only the processes that start-windows.ps1 started.
$data = Join-Path $HOME ".meridian-dev"
$expected = @{ frontend = "node"; sidekiq = "ruby"; api = "ruby"; redis = "memurai"; postgres = "postgres" }
foreach ($name in "frontend", "sidekiq", "api", "redis", "postgres") {
    $file = "$data\$name.pid"
    if (-not (Test-Path $file)) { continue }
    $id = [int](Get-Content $file)
    $proc = Get-Process -Id $id -ErrorAction SilentlyContinue
    # The id may have been reused since, so check it is still the same program.
    if ($proc -and $proc.ProcessName -eq $expected[$name]) {
        if ($name -eq "postgres") {
            & "C:\Program Files\PostgreSQL\17\bin\pg_ctl.exe" stop -D "$data\pgdata" -m fast | Out-Null
        } else {
            taskkill /PID $id /T /F | Out-Null
        }
        Write-Host "Stopped $name"
    }
    Remove-Item $file
}

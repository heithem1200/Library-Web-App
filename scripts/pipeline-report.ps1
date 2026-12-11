param(
    [string]$Result = 'UNKNOWN'
)

$ErrorActionPreference = 'Continue'
$OutDir = if ($env:REPORT_DIR) { $env:REPORT_DIR } else { 'reports' }
$Out = Join-Path $OutDir 'pipeline-report.txt'
New-Item -ItemType Directory -Force -Path $OutDir | Out-Null

$Status = if ($Result -eq 'SUCCESS') { 'PASSED' } else { 'FAILED' }

# Login Jenkins (user + API token), mawjoudin ken el pipeline 3ayet lel script b withCredentials
$Headers = @{}
if ($env:JENKINS_USER -and $env:JENKINS_TOKEN) {
    $pair = $env:JENKINS_USER + ':' + $env:JENKINS_TOKEN
    $Headers['Authorization'] = 'Basic ' + [Convert]::ToBase64String([System.Text.Encoding]::ASCII.GetBytes($pair))
}

function Verdict([string]$s) {
    switch ($s) {
        'success'   { 'PASSED' }
        'failure'   { 'FAILED' }
        'skipped'   { 'SKIPPED' }
        'not_built' { 'SKIPPED' }
        default     { if ($s) { $s.ToUpper() } else { 'UNKNOWN' } }
    }
}

function Secs($ms) {
    if (-not $ms) { $ms = 0 }
    return ('{0} s' -f [math]::Floor($ms / 1000))
}

# Cause du declenchement
$Cause = ''
try {
    $j = Invoke-RestMethod -UseBasicParsing -TimeoutSec 10 -Headers $Headers -Uri ($env:BUILD_URL + 'api/json?tree=actions[causes[shortDescription]]')
    $Cause = (@($j.actions | ForEach-Object { $_.causes } | ForEach-Object { $_.shortDescription } | Where-Object { $_ }) -join ', ')
} catch { }
if (-not $Cause) { $Cause = 'inconnu' }

$JobName = if ($env:JOB_NAME) { $env:JOB_NAME } else { 'local' }
$BuildNum = if ($env:BUILD_NUMBER) { $env:BUILD_NUMBER } else { '0' }
$Version = if ($env:APP_VERSION) { $env:APP_VERSION } else { 'dev' }
$Commit = (git log -1 --format='%h %s') 2>$null
$Date = Get-Date -Format 'yyyy-MM-dd HH:mm:ss'

$lines = New-Object System.Collections.Generic.List[string]
$lines.Add('RAPPORT DE PIPELINE')
$lines.Add('===================')
$lines.Add(('{0,-13} {1}' -f 'Job', $JobName))
$lines.Add(('{0,-13} {1}' -f 'Build', "#$BuildNum"))
$lines.Add(('{0,-13} {1}' -f 'Declencheur', $Cause))
$lines.Add(('{0,-13} {1}' -f 'Version', $Version))
$lines.Add(('{0,-13} {1}' -f 'Commit', $Commit))
$lines.Add(('{0,-13} {1}' -f 'Date', $Date))
$lines.Add(('{0,-13} {1}' -f 'Statut', "$Status ($Result)"))
$lines.Add('')
$lines.Add('STATUT DES STAGES')
$lines.Add('-----------------')

try {
    $tree = Invoke-RestMethod -UseBasicParsing -TimeoutSec 10 -Headers $Headers -Uri ($env:BUILD_URL + 'stages/tree')
    foreach ($s in $tree.data.stages) {
        if ($s.name -eq 'Post Actions') { continue }
        $lines.Add(('{0,-22} {1,-8} {2}' -f $s.name, (Verdict $s.state), (Secs $s.totalDurationMillis)))
        foreach ($c in @($s.children)) {
            if ($c) {
                $lines.Add(('{0,-22} {1,-8} {2}' -f ('  - ' + $c.name), (Verdict $c.state), (Secs $c.totalDurationMillis)))
            }
        }
    }
} catch {
    $lines.Add('(stages indisponibles : API Jenkins non accessible)')
}

$lines.Add('')
$lines.Add('SMOKE TESTS')
$lines.Add('-----------')
Get-ChildItem -Path $OutDir -Filter 'smoke-*.txt' -File -ErrorAction SilentlyContinue | ForEach-Object {
    $lines.Add((Get-Content $_.FullName | Select-Object -Last 1))
}

$lines.Add('')
$lines.Add('ARTEFACTS')
$lines.Add('---------')
foreach ($d in @($OutDir, 'dist')) {
    if (Test-Path $d) {
        Get-ChildItem -Path $d -Recurse -File -ErrorAction SilentlyContinue |
            Where-Object { $_.Name -notlike '.*' } |
            Sort-Object FullName |
            ForEach-Object { $lines.Add((Resolve-Path -Relative $_.FullName)) }
    }
}

[System.IO.File]::WriteAllLines((Join-Path (Get-Location) $Out), $lines, (New-Object System.Text.UTF8Encoding($false)))
$lines | ForEach-Object { Write-Host $_ }
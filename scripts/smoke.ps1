param(
    [Parameter(Mandatory = $true)][string]$BaseUrl,
    [string]$Label = 'local',
    [string]$ExpectedVersion = '',
    [string]$ExpectedNode = ''
)

$ErrorActionPreference = 'Stop'
$OutDir = if ($env:REPORT_DIR) { $env:REPORT_DIR } else { 'reports' }
$Txt = Join-Path $OutDir "smoke-$Label.txt"
$Xml = Join-Path $OutDir "smoke-$Label.xml"

New-Item -ItemType Directory -Force -Path $OutDir | Out-Null
$script:Passed = 0
$script:Failed = 0
$script:Cases = ''
$script:Code = 0
$script:Raw = ''
$script:Body = $null

$header = "Smoke tests [$Label] sur $BaseUrl"
Write-Host $header
Set-Content -Path $Txt -Value $header -Encoding UTF8

function Esc([string]$s) {
    return [System.Security.SecurityElement]::Escape($s)
}

function Record([string]$Name, [bool]$Ok, [string]$Detail) {
    $escName = Esc $Name
    $escDetail = Esc $Detail
    if ($Ok) {
        $script:Passed++
        $line = '[PASSED] [{0}] {1,-26} {2}' -f $Label, $Name, $Detail
        $script:Cases += "<testcase classname=`"smoke.$Label`" name=`"$escName`"/>"
    } else {
        $script:Failed++
        $line = '[FAILED] [{0}] {1,-26} {2}' -f $Label, $Name, $Detail
        $script:Cases += "<testcase classname=`"smoke.$Label`" name=`"$escName`"><failure message=`"$escDetail`"/></testcase>"
    }
    Write-Host $line
    Add-Content -Path $Txt -Value $line -Encoding UTF8
}

function Call([string]$Method, [string]$Path, [string]$Json = '') {
    $p = @{
        Uri             = "$BaseUrl$Path"
        Method          = $Method
        UseBasicParsing = $true
        TimeoutSec      = 10
        ContentType     = 'application/json'
    }
    if ($Json -ne '') { $p.Body = [System.Text.Encoding]::UTF8.GetBytes($Json) }
    $script:Raw = ''
    try {
        $r = Invoke-WebRequest @p
        $script:Code = [int]$r.StatusCode
        $script:Raw = [string]$r.Content
    } catch {
        if ($_.Exception.Response) { $script:Code = [int]$_.Exception.Response.StatusCode }
        else { $script:Code = 0 }
    }
    try { $script:Body = $script:Raw | ConvertFrom-Json } catch { $script:Body = $null }
}

# 1. Frontend
Call 'GET' '/'
Record 'Frontend accessible' (($script:Code -eq 200) -and ($script:Raw -like '*Gestion de Biblioth*')) "GET / -> HTTP $($script:Code)"

# 2. API health
Call 'GET' '/api/health'
Record 'API health' (($script:Code -eq 200) -and ($script:Body.status -eq 'ok')) "GET /api/health -> HTTP $($script:Code)"
$Version = $script:Body.version
$Node = $script:Body.node

if ($ExpectedVersion -ne '') {
    Record "Version de l'application" ($Version -eq $ExpectedVersion) "attendu $ExpectedVersion, obtenu $Version"
}

if ($ExpectedNode -ne '') {
    $okNode = ($Node -is [string]) -and $Node.StartsWith("v$ExpectedNode.")
    Record 'Runtime Node.js' $okNode "attendu v$ExpectedNode.x, obtenu $Node"
}

# 3. CRUD
$Stamp = [DateTimeOffset]::UtcNow.ToUnixTimeSeconds()
$Title = "Livre smoke $Label $Stamp"
$payload = @{ title = $Title; author = 'Jenkins' } | ConvertTo-Json -Compress
Call 'POST' '/api/books' $payload
$Id = $script:Body._id
Record "Ajout d'un livre" (($script:Code -eq 201) -and (-not [string]::IsNullOrEmpty($Id))) "POST /api/books -> HTTP $($script:Code)"

Call 'GET' '/api/books'
$found = @($script:Body | Where-Object { $_._id -eq $Id }).Count -gt 0
Record 'Liste des livres' (($script:Code -eq 200) -and $found) "GET /api/books -> HTTP $($script:Code)"

Call 'GET' "/api/books?q=$Stamp"
$found = @($script:Body | Where-Object { $_._id -eq $Id }).Count -gt 0
Record "Recherche d'un livre" (($script:Code -eq 200) -and $found) "GET /api/books?q=$Stamp -> HTTP $($script:Code)"

Call 'PUT' "/api/books/$Id" '{"available":false}'
Record "Emprunt d'un livre" (($script:Code -eq 200) -and ($script:Body.available -eq $false)) "PUT /api/books/:id -> HTTP $($script:Code)"

Call 'POST' '/api/books' '{"title":"Sans auteur"}'
Record 'Validation des champs' ($script:Code -eq 400) "POST sans auteur -> HTTP $($script:Code)"

Call 'DELETE' "/api/books/$Id"
Record "Suppression d'un livre" ($script:Code -eq 204) "DELETE /api/books/:id -> HTTP $($script:Code)"

# 4. Resume + JUnit XML
$Total = $script:Passed + $script:Failed
$Status = if ($script:Failed -eq 0) { 'PASSED' } else { 'FAILED' }
$summary = "-----`nResultat [$Label] : $($script:Passed)/$Total verifications OK -> $Status"
Write-Host $summary
Add-Content -Path $Txt -Value $summary -Encoding UTF8

$xmlText = "<?xml version=`"1.0`" encoding=`"UTF-8`"?>`n<testsuite name=`"smoke-$Label`" tests=`"$Total`" failures=`"$($script:Failed)`">$($script:Cases)</testsuite>`n"
[System.IO.File]::WriteAllText((Join-Path (Get-Location) $Xml), $xmlText, (New-Object System.Text.UTF8Encoding($false)))

if ($script:Failed -eq 0) { exit 0 } else { exit 1 }
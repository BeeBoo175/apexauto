# Read-only apart from one sample sign-in. It must pass before the previous snapshot's photos are deleted.
param(
    [Parameter(Mandatory)]
    [string]$ApiBaseUrl
)

$ErrorActionPreference = 'Stop'

$api = $ApiBaseUrl.TrimEnd('/')
$ready = $false
$deadline = (Get-Date).AddMinutes(3)

# A sleeping free host needs about a minute to answer.
while (!$ready -and (Get-Date) -lt $deadline) {
    try {
        $ready = (Invoke-RestMethod -Uri "$api/health/ready" -TimeoutSec 30).status -eq 'ready'
    }
    catch {
        Start-Sleep -Seconds 10
    }
}

if (!$ready) {
    throw 'The API did not report ready.'
}

$accountsPath = Join-Path $PSScriptRoot '../../../frontend/src/app/(public)/login/demo-accounts.ts'
$accounts = Get-Content -LiteralPath $accountsPath -Raw
$password = [regex]::Match($accounts, 'const password = "([^"]+)"').Groups[1].Value
$email = [regex]::Match($accounts, 'email: "([^"]+)"').Groups[1].Value
$credentials = @{ loginKey = [guid]::NewGuid(); email = $email; password = $password } | ConvertTo-Json

$null = Invoke-RestMethod -Uri "$api/api/auth/login" -Method Post -ContentType 'application/json' `
    -Body $credentials -TimeoutSec 60

$catalogue = Invoke-RestMethod -Uri "$api/api/vehicles" -TimeoutSec 60
$listing = @($catalogue.items | Where-Object { $_.coverPhotoId })[0]

if ($null -eq $listing) {
    throw 'The vehicle list has no listing with a photo.'
}

$photo = Invoke-WebRequest -Uri "$api/api/vehicles/$($listing.id)/photos/$($listing.coverPhotoId)" `
    -UseBasicParsing -TimeoutSec 60

if ($photo.RawContentLength -le 0) {
    throw 'The listing photo is empty.'
}

Write-Host 'The demo is ready: sample sign-in, vehicle list and listing photo all answered.'

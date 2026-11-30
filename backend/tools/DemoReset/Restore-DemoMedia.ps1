$ErrorActionPreference = 'Stop'

$mediaDirectory = [IO.Path]::GetFullPath(
    (Join-Path $PSScriptRoot '../../src/Dealership.Infrastructure/Development/Media'))
$manifest = Get-Content -LiteralPath (Join-Path $mediaDirectory 'attribution.json') -Raw | ConvertFrom-Json

foreach ($asset in $manifest) {
    if ([IO.Path]::GetFileName($asset.file) -ne $asset.file -or $asset.file -notmatch '\.(jpg|png)$') {
        throw 'The demo media manifest requires plain JPEG or PNG filenames.'
    }

    $url = [Uri]$asset.downloaded

    if ($url.Scheme -ne 'https' -or $url.Host -ne 'thumb.wikimedia.org') {
        throw 'Demo media downloads require an HTTPS Wikimedia thumbnail address.'
    }

    $path = Join-Path $mediaDirectory $asset.file

    if (!(Test-Path -LiteralPath $path -PathType Leaf)) {
        Invoke-WebRequest -Uri $url -OutFile $path -UseBasicParsing -TimeoutSec 30 -Headers @{
            'User-Agent' = 'ApexAutoDevelopmentMedia/1.0 (portfolio demo asset restoration)'
        }
    }

    if ((Get-FileHash -LiteralPath $path -Algorithm SHA256).Hash -ne $asset.sha256) {
        throw "Demo image has an unexpected checksum: $($asset.file)"
    }
}

Write-Host 'Demo media is verified and ready.'

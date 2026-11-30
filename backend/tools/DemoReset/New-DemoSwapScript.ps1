# Wraps a plain pg_dump of a freshly seeded database into the script that replaces the hosted demo.
# Run the result with: psql --single-transaction -v ON_ERROR_STOP=1 -f <output>
param(
    [Parameter(Mandatory)]
    [string]$DumpPath,

    [Parameter(Mandatory)]
    [string]$OutputPath,

    [Parameter(Mandatory)]
    [ValidatePattern('^[a-z_][a-z0-9_]*$')]
    [string]$RuntimeRole
)

$ErrorActionPreference = 'Stop'

$utf8 = New-Object System.Text.UTF8Encoding($false)
$dump = [IO.File]::ReadAllText((Resolve-Path -LiteralPath $DumpPath).Path, $utf8)

function Edit-DumpSetting {
    param([string]$Text, [string]$Original, [string]$Replacement)

    $first = $Text.IndexOf($Original, [StringComparison]::Ordinal)

    if ($first -lt 0) {
        throw "The dump no longer contains the expected setting: $Original"
    }

    return $Text.Remove($first, $Original.Length).Insert($first, $Replacement)
}

# Some constraint functions call others without a schema name, so the dump's empty search_path fails the load.
$dump = Edit-DumpSetting -Text $dump `
    -Original "SELECT pg_catalog.set_config('search_path', '', false);" `
    -Replacement 'SET search_path = public;'

# Keeps the dump from lifting the limit on waiting for the running API to release its locks.
$dump = Edit-DumpSetting -Text $dump -Original 'SET lock_timeout = 0;' -Replacement "SET lock_timeout = '15s';"

$prelude = @"
SET client_min_messages = warning;
SET lock_timeout = '15s';
DROP SCHEMA public CASCADE;
CREATE SCHEMA public;

"@

# The runtime role keeps SELECT, INSERT and UPDATE only.
$grants = @"

GRANT USAGE ON SCHEMA public TO "$RuntimeRole";
GRANT SELECT, INSERT, UPDATE ON ALL TABLES IN SCHEMA public TO "$RuntimeRole";
GRANT USAGE, SELECT ON ALL SEQUENCES IN SCHEMA public TO "$RuntimeRole";
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT SELECT, INSERT, UPDATE ON TABLES TO "$RuntimeRole";
ALTER DEFAULT PRIVILEGES IN SCHEMA public GRANT USAGE, SELECT ON SEQUENCES TO "$RuntimeRole";
"@

$target = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputPath)
[IO.File]::WriteAllText($target, $prelude + $dump + $grants + "`n", $utf8)

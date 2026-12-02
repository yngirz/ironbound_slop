$ErrorActionPreference = 'Stop'
$env:PSModulePath = Join-Path $PSHOME 'Modules'
$directory = Split-Path -Parent $gameExe
$work = Join-Path $directory ('.ironbound-update-' + $gamePid)
$names = @('IRONBOUND_IV.exe', 'IRONBOUND_IV.pck')
$targets = @{
    'IRONBOUND_IV.exe' = $gameExe
    'IRONBOUND_IV.pck' = [IO.Path]::ChangeExtension($gameExe, '.pck')
}
$errorLog = Join-Path (Split-Path -Parent $archive) 'ironbound-update-error.log'
$changed = @()
$canStart = $false
$cleanup = $true

try {
    $gameProcess = Get-Process -Id $gamePid -ErrorAction SilentlyContinue
    if ($gameProcess -and -not $gameProcess.WaitForExit(20000)) { throw 'The game is still running.' }
    $canStart = $true
    $stream = [IO.File]::OpenRead($archive)
    $hasher = [Security.Cryptography.SHA256]::Create()
    try { $actualSha = [BitConverter]::ToString($hasher.ComputeHash($stream)).Replace('-','') }
    finally { $hasher.Dispose(); $stream.Dispose() }
    if ($actualSha -ine $expectedSha) { throw 'Checksum mismatch.' }
    if ([IO.Path]::GetExtension($gameExe) -ine '.exe' -or
        -not [IO.File]::Exists($targets[$names[0]]) -or -not [IO.File]::Exists($targets[$names[1]])) {
        throw 'The installed EXE or its matching PCK could not be found.'
    }
    New-Item -ItemType Directory -Path $work | Out-Null
    Add-Type -AssemblyName System.IO.Compression.FileSystem
    $zip = [IO.Compression.ZipFile]::OpenRead($archive)
    try {
        if ($zip.Entries.Count -ne $names.Count) { throw 'Unexpected archive contents.' }
        foreach ($name in $names) {
            $entry = $zip.GetEntry($name)
            if (-not $entry -or $entry.Length -le 0 -or $entry.Length -gt 300000000) { throw 'Invalid release entry.' }
            [IO.Compression.ZipFileExtensions]::ExtractToFile($entry, (Join-Path $work $name))
            $staged = Join-Path $work $name
            $stream = [IO.File]::OpenRead($staged)
            try {
                $magic = New-Object byte[] 4
                $null = $stream.Read($magic,0,4)
                $header = [Text.Encoding]::ASCII.GetString($magic)
                if (($name -eq $names[0] -and -not $header.StartsWith('MZ')) -or
                    ($name -eq $names[1] -and $header -ne 'GDPC')) { throw 'Invalid release file.' }
            } finally { $stream.Dispose() }
        }
    } finally { $zip.Dispose() }
    foreach ($name in $names) {
        [IO.File]::Replace((Join-Path $work $name),$targets[$name],(Join-Path $work ($name + '.previous')))
        $changed += $name
    }
    Start-Process -FilePath $gameExe -WorkingDirectory $directory -ArgumentList @('--','--ironbound-skip-update')
    $canStart = $false
} catch {
    try { [IO.File]::WriteAllText($errorLog,($_ | Out-String)) } catch {}
    foreach ($name in $changed) {
        try {
            [IO.File]::Replace((Join-Path $work ($name + '.previous')),$targets[$name],(Join-Path $work ($name + '.failed')))
        } catch {
            $cleanup = $false
        }
    }
    if ($canStart -and $cleanup) {
        Start-Process -FilePath $gameExe -WorkingDirectory $directory -ArgumentList @('--','--ironbound-update-failed')
    }
} finally {
    if ($cleanup) {
        foreach ($name in $names) {
            foreach ($part in @($name, ($name + '.previous'), ($name + '.failed'))) {
                $file = Join-Path $work $part
                if (Test-Path -LiteralPath $file) { Remove-Item -LiteralPath $file }
            }
        }
        if (Test-Path -LiteralPath $work) { Remove-Item -LiteralPath $work }
    }
    if (Test-Path -LiteralPath $archive) { Remove-Item -LiteralPath $archive }
}

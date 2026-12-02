param(
    [Parameter(Mandatory)] [string] $Version,
    [Parameter(Mandatory)] [string] $Repository,
    [string] $Directory = '.'
)

$ErrorActionPreference = 'Stop'
if ($Version -notmatch '^v\d+\.\d+\.\d+$' -or
    $Repository -notmatch '^[A-Za-z0-9][A-Za-z0-9-]*/[A-Za-z0-9][A-Za-z0-9_.-]*$') {
    throw 'Use vX.Y.Z and OWNER/REPOSITORY.'
}
$zip = Get-Item -LiteralPath (Join-Path $Directory 'IRONBOUND-Windows.zip')
$sha = (Get-FileHash -LiteralPath $zip.FullName -Algorithm SHA256).Hash.ToLowerInvariant()
$manifest = @{
    draft = $false
    prerelease = $false
    tag_name = $Version
    assets = @(@{
        name = $zip.Name
        size = $zip.Length
        digest = "sha256:$sha"
        browser_download_url = "https://github.com/$Repository/releases/download/$Version/$($zip.Name)"
    })
} | ConvertTo-Json -Depth 4
[IO.File]::WriteAllText((Join-Path $zip.DirectoryName 'ironbound-release.json'),$manifest,[Text.UTF8Encoding]::new($false))

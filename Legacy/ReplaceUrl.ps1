function Replace-TextInFile {
    Param(
        [string]$FilePath,
        [string]$Pattern,
        [string]$Replacement
    )
    [System.IO.File]::WriteAllText(
        $FilePath,
        ([System.IO.File]::ReadAllText($FilePath) -replace $Pattern, $Replacement)
    )
}
Get-ChildItem -Recurse -Directory -Hidden -Filter .git | ForEach-Object {
    $parentDirectory = $(Split-Path $_.FullName);
    echo "Executing commands at $parentDirectory"
    Get-ChildItem -Path $parentDirectory -Force -Recurse -File -Filter config |
        ForEach-Object {
                echo "Executing commands in $($_.FullName)"
                Replace-TextInFile $($_.FullName) "http://g\.hiddens\.link:8929" "https://git.bkb.network"
                Replace-TextInFile $($_.FullName) "http://g\.hiddens\.link:8929" "https://git.bkb.network"
        }
}
pause
$BundleToolPath = "C:\Projects\Builds\bundletool-all-1.11.2.jar"
$KeystorePath = "C:\Projects\Keystores\nft9.keystore"
$KeystoreAlias = "nft9"
$KeystorePassword = "wenft9"

$AabPath = Join-Path -Path $pwd -ChildPath "Gun3D.aab"
$ApksOutPath = Join-Path -Path $pwd -ChildPath "Gun3D.apks"
$ApkOutPath = Join-Path -Path $pwd -ChildPath "Gun3D-Universal.apk"

java -jar $BundleToolPath build-apks --bundle $AabPath --output $ApksOutPath --mode=universal --ks $KeystorePath --ks-key-alias $KeystoreAlias --ks-pass pass:$KeystorePassword --overwrite | Out-Null

if($error.count -ne 0) {
    Return
}

Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [IO.Compression.ZipFile]::OpenRead($ApksOutPath)

$entries = $zip.Entries | Where-Object { $_.FullName -eq "universal.apk" }
$entries | ForEach-Object { [IO.Compression.ZipFileExtensions]::ExtractToFile($_, $ApkOutPath, $true) }
(Get-Item $ApkOutPath).LastWriteTime = Get-Date

$zip.Dispose()
Remove-Item $ApksOutPath

Invoke-Item $ApkOutPath
pause
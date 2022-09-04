if (!([Security.Principal.WindowsPrincipal] [Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole] 'Administrator')) {
    Start-Process -FilePath PowerShell.exe -Verb Runas -ArgumentList "-File `"$($MyInvocation.MyCommand.Path)`"  `"$($MyInvocation.MyCommand.UnboundArguments)`""
    Exit
}
Push-Location $PSScriptRoot

# Define an array of Java JDK paths
$jdkPaths = @(
    "C:\Coding\Eclipse Adoptium\jdk-8.0.442.6-hotspot",
    "C:\Program Files\Microsoft\jdk-11.0.16.101-hotspot",
    "C:\Coding\Eclipse Adoptium\jdk-17.0.14.7-hotspot",
    "C:\Coding\Eclipse Adoptium\jdk-21.0.2.13-hotspot"
)

# Display the available Java versions to the user
Write-Host "Select the Java version to set as JAVA_HOME:"
for ($i = 0; $i -lt $jdkPaths.Length; $i++) {
    Write-Host "$($i + 1): $($jdkPaths[$i])"
}

# Prompt the user for their choice
$choice = Read-Host "Enter the number of your choice (1, 2, or 3)"

# Validate user input
if ($choice -match '^[1-3]$') {
    $selectedIndex = [int]$choice - 1
    $javaJdkPath = $jdkPaths[$selectedIndex]

    # Setting JAVA_HOME permanently
    [Environment]::SetEnvironmentVariable("JAVA_HOME", $javaJdkPath, [EnvironmentVariableTarget]::Machine)
    Write-Host "Setting JAVA_HOME to $javaJdkPath"

    # Updating PATH permanently
    $currentPath = [Environment]::GetEnvironmentVariable("PATH", [EnvironmentVariableTarget]::Machine)

    # Remove any existing Java paths from the PATH variable
    foreach ($path in $jdkPaths) {
        $currentPath = $currentPath -replace [regex]::Escape("$path\bin"), "" -replace ';;', ';' -replace '^;|;$', ''
    }

    # Add the new Java path
    $javaBinPath = "$javaJdkPath\bin"
    $newPath = "$javaBinPath;$currentPath"
    [Environment]::SetEnvironmentVariable("PATH", $newPath, [EnvironmentVariableTarget]::Machine)
    Write-Host "Updated PATH: $newPath"

    # Refresh the environment and display Java version in a new process
    Start-Process -FilePath "java" -ArgumentList "-version" -NoNewWindow -Wait
} else {
    Write-Host "Invalid choice. Please run the script again and select a valid option."
}

# Pause to keep the window open (optional)
Read-Host -Prompt "Press Enter to continue..."
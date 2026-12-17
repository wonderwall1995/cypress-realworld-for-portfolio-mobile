param(
    [Parameter(Mandatory = $true)][string]$SdkPath,
    [Parameter(Mandatory = $true)][ValidatePattern('^rwa-farm-api[0-9]{1,2}-[1-8]$')][string]$AvdName,
    [Parameter(Mandatory = $true)][ValidateRange(5554, 5682)][int]$ConsolePort
)

$ErrorActionPreference = 'Stop'
$expectedExecutable = (Resolve-Path -LiteralPath (Join-Path $SdkPath 'emulator/emulator.exe')).ProviderPath
$namePattern = '(?:^|\s)-avd\s+"?' + [regex]::Escape($AvdName) + '(?:"|\s|$)'
$portPattern = '(?:^|\s)-port\s+' + $ConsolePort + '(?:\s|$)'
$ownedProcesses = Get-CimInstance Win32_Process -Filter "name='emulator.exe'" | Where-Object {
    $_.ExecutablePath -eq $expectedExecutable -and $_.CommandLine -match $namePattern -and $_.CommandLine -match $portPattern
}
foreach ($ownedProcess in $ownedProcesses) {
    & taskkill.exe /PID $ownedProcess.ProcessId /T /F | Out-Null
    if ($LASTEXITCODE -ne 0) { throw 'Managed emulator process could not be terminated.' }
    Write-Output ('Stopped managed emulator: ' + $AvdName)
}

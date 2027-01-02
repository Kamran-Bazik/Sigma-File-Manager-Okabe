# Temporary: tries the steps of drive.mjs on upstream's official portable zip.
gh release download v2.4.0 -R aleksey-hoffman/sigma-file-manager -p '*ortable*.zip' -D dl
Expand-Archive (Get-ChildItem dl/*.zip | Select-Object -First 1) app; $exe = (Get-ChildItem app -Recurse -Filter *.exe | Select-Object -First 1).FullName
$k = 'HKLM:\Software\Policies\Microsoft\Edge\WebView2\AdditionalBrowserArguments'
New-Item $k -Force | Out-Null; New-ItemProperty $k -Name (Split-Path $exe -Leaf) -Value '--remote-debugging-port=9222 --remote-allow-origins=*' | Out-Null
$work = Join-Path $env:RUNNER_TEMP 'sigma-test'; New-Item -ItemType Directory $work, "$work\a&md,pwned" | Out-Null
'okabe quick view text' | Set-Content "$work\note.txt"
$p = Start-Process $exe -ArgumentList "`"$work`"" -WorkingDirectory (Split-Path $exe) -PassThru; Start-Sleep 20
Write-Host '-- dirs'; node okabe/drive.mjs dirs
Write-Host '-- quickview'; node okabe/drive.mjs quickview note.txt
Write-Host '-- terminal'; node okabe/drive.mjs terminal "$work\a&md,pwned"; Start-Sleep 3
Get-CimInstance Win32_Process -Filter "Name='cmd.exe'" | ForEach-Object { Write-Host "$($_.ParentProcessId) $($p.Id) $($_.CommandLine)" }
Write-Host "pwned folders: $(Get-ChildItem $work, (Split-Path $exe) -Recurse -Directory -Filter pwned | ForEach-Object FullName)"
Write-Host '-- about (must fail here)'; node okabe/drive.mjs about
Write-Host '-- extensions-before (must fail here)'; node okabe/drive.mjs extensions-before
Write-Host '-- extensions'; node okabe/drive.mjs extensions
exit 0

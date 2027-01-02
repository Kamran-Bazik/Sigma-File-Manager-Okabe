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
exit 0

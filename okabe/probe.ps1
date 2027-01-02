# Temporary: which way of opening the DevTools port works, tried on upstream's official portable zip.
gh release download v2.4.0 -R aleksey-hoffman/sigma-file-manager -p '*ortable*.zip' -D dl
$z = Get-ChildItem dl/*.zip | Select-Object -First 1; Get-FileHash $z | Format-List
Expand-Archive $z app; $exe = (Get-ChildItem app -Recurse -Filter *.exe | Select-Object -First 1).FullName
$a = '--remote-debugging-port=9222 --remote-allow-origins=*'
function Look($n) {
  Write-Host "== $n"
  $p = Start-Process $exe -PassThru; Start-Sleep 20
  Get-CimInstance Win32_Process -Filter "Name='msedgewebview2.exe'" | Where-Object CommandLine -notmatch '--type=' | ForEach-Object { Write-Host $_.CommandLine }
  try { (Invoke-WebRequest http://127.0.0.1:9222/json -TimeoutSec 5).Content | Write-Host } catch { Write-Host "no port: $_" }
  $p.Kill($true); $p.WaitForExit(); Start-Sleep 4
}
$env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS = $a; Look 'environment'
Remove-Item Env:WEBVIEW2_ADDITIONAL_BROWSER_ARGUMENTS
foreach ($root in 'HKCU:', 'HKLM:') {
  $k = "$root\Software\Policies\Microsoft\Edge\WebView2\AdditionalBrowserArguments"
  New-Item $k -Force | Out-Null; New-ItemProperty $k -Name (Split-Path $exe -Leaf) -Value $a | Out-Null
  Look "policy $root"; Remove-Item $k -Recurse
}
exit 0

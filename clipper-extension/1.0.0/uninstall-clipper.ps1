# ============================================================
# Knownest Web Clipper 卸载（移除本扩展的 Forcelist 策略条目）
# 只动属于本扩展的条目；其余既有条目保留并重排序号保持连续
# 用法：powershell -ExecutionPolicy Bypass -File uninstall-clipper.ps1 [-Browser chrome|edge|both]
#       若系统对策略蜂巢加固（当前用户只读），会引导一次 UAC 提权。
# ============================================================
param(
  [ValidateSet('chrome', 'edge', 'both')]
  [string]$Browser = 'both',
  [switch]$Elevated
)

$ErrorActionPreference = 'Stop'
$ExtId = 'bbmhpdjeodgebananckocamcbodiddfh'

function Remove-ForceList([string]$base) {
  $keyPath = "$base\ExtensionInstallForcelist"
  if (-not (Test-Path $keyPath)) { Write-Host "[$base] 无策略键，跳过"; return }

  $kept = @{}
  $ours = @()
  foreach ($p in (Get-ItemProperty -Path $keyPath).PSObject.Properties) {
    if ($p.Name -match '^\d+$') {
      if ($p.Value -like "$ExtId;*") { $ours += $p.Name }
      else { $kept[[int]$p.Name] = $p.Value }
    }
  }
  if ($ours.Count -eq 0) { Write-Host "[$base] 未发现本扩展条目，跳过"; return }

  foreach ($n in $ours) { Remove-ItemProperty -Path $keyPath -Name $n }

  # 重排剩余条目序号（浏览器按 1,2,3… 连续枚举，断档可能截断后续条目）
  # 升序处理保证写入目标序号必然空闲（第 i 小的键名 ≥ i），无覆盖碰撞
  $i = 1
  foreach ($v in ($kept.Keys | Sort-Object)) {
    if ($i -ne $v) {
      Remove-ItemProperty -Path $keyPath -Name ([string]$v)
      New-ItemProperty -Path $keyPath -Name ([string]$i) -Value $kept[$v] -PropertyType String -Force | Out-Null
    }
    $i++
  }
  Write-Host "[$base] 已移除本扩展条目（其余策略条目已保留重排）"
}

$Targets = switch ($Browser) {
  'chrome' { , 'HKCU:\Software\Policies\Google\Chrome' }
  'edge' { , 'HKCU:\Software\Policies\Microsoft\Edge' }
  default { 'HKCU:\Software\Policies\Google\Chrome', 'HKCU:\Software\Policies\Microsoft\Edge' }
}

try {
  foreach ($base in $Targets) { Remove-ForceList $base }
}
catch [System.UnauthorizedAccessException], [System.Security.SecurityException] {
  if ($Elevated) { throw }
  Write-Host '本机对注册表策略蜂巢做了加固（当前用户只读），需要一次管理员授权。'
  Write-Host '即将弹出 UAC 提权窗口，请在弹窗中点「是」……'
  $argList = @('-NoProfile', '-ExecutionPolicy', 'Bypass', '-File', "`"$PSCommandPath`"", '-Browser', $Browser, '-Elevated')
  $proc = Start-Process powershell -Verb RunAs -ArgumentList $argList -Wait -PassThru
  if ($proc.ExitCode -ne 0) {
    Write-Host '提权后仍失败，请手动到注册表删除对应条目。'
    exit 1
  }
  exit 0
}

Write-Host ''
Write-Host '完成。请完全退出并重新打开浏览器，扩展将随策略移除而卸载。'

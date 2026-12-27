# ColorOS 17 (venus) One-Click Flasher - WPF (Windows 11 style) UI
# v2: background job (no UI freeze), live step progress, anti-interference (sleep/lock/topmost)
Add-Type -AssemblyName PresentationFramework
Add-Type -AssemblyName PresentationCore
Add-Type -AssemblyName WindowsBase
Add-Type -AssemblyName System.Windows.Forms

Add-Type @"
using System;
using System.Runtime.InteropServices;
public static class PowerUtil {
    [DllImport("kernel32.dll", SetLastError = true)]
    public static extern uint SetThreadExecutionState(uint esFlags);
}
"@

$base = $PSScriptRoot
if (-not $base) { $base = (Get-Location).Path }

$xaml = @'
<Window xmlns="http://schemas.microsoft.com/winfx/2006/xaml/presentation"
        xmlns:x="http://schemas.microsoft.com/winfx/2006/xaml"
        Title="ColorOS 17 一键刷机 · 小米 11 (venus)"
        Height="700" Width="860" Background="#F3F3F3"
        WindowStartupLocation="CenterScreen" ResizeMode="CanMinimize"
        FontFamily="Microsoft YaHei UI">
  <Window.Resources>
    <Style x:Key="Accent" TargetType="Button">
      <Setter Property="Background" Value="#0067C0"/>
      <Setter Property="Foreground" Value="White"/>
      <Setter Property="FontSize" Value="14"/>
      <Setter Property="Padding" Value="18,9"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}" CornerRadius="6" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
    <Style x:Key="Ghost" TargetType="Button">
      <Setter Property="Background" Value="#FFFFFF"/>
      <Setter Property="Foreground" Value="#1F1F1F"/>
      <Setter Property="FontSize" Value="13"/>
      <Setter Property="Padding" Value="14,8"/>
      <Setter Property="BorderThickness" Value="0"/>
      <Setter Property="Cursor" Value="Hand"/>
      <Setter Property="Template">
        <Setter.Value>
          <ControlTemplate TargetType="Button">
            <Border Background="{TemplateBinding Background}" CornerRadius="6" BorderBrush="#E5E5E5" BorderThickness="1" Padding="{TemplateBinding Padding}">
              <ContentPresenter HorizontalAlignment="Center" VerticalAlignment="Center"/>
            </Border>
          </ControlTemplate>
        </Setter.Value>
      </Setter>
    </Style>
  </Window.Resources>

  <Grid Margin="22">
    <Grid.RowDefinitions>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="Auto"/>
      <RowDefinition Height="*"/>
    </Grid.RowDefinitions>

    <StackPanel Grid.Row="0" Margin="4,0,0,14">
      <TextBlock Text="ColorOS 17 一键刷机" FontSize="26" FontWeight="SemiBold" Foreground="#1F1F1F"/>
      <TextBlock Text="小米 11 (venus / M2011K2C) · 需要已解锁 Bootloader" FontSize="13" Foreground="#5F5F5F" Margin="0,4,0,0"/>
    </StackPanel>

    <Border Grid.Row="1" Background="White" CornerRadius="8" Padding="16" Margin="0,0,0,12">
      <Grid>
        <Grid.ColumnDefinitions>
          <ColumnDefinition Width="Auto"/>
          <ColumnDefinition Width="*"/>
          <ColumnDefinition Width="Auto"/>
        </Grid.ColumnDefinitions>
        <Ellipse x:Name="DevDot" Grid.Column="0" Width="12" Height="12" Fill="#C42B1C" VerticalAlignment="Center" Margin="0,0,10,0"/>
        <StackPanel Grid.Column="1" VerticalAlignment="Center">
          <TextBlock Text="设备状态" FontSize="12" Foreground="#5F5F5F"/>
          <TextBlock x:Name="DevText" Text="未检测到 fastboot 设备" FontSize="14" Foreground="#1F1F1F" Margin="0,2,0,0"/>
        </StackPanel>
        <Button x:Name="BtnRefresh" Grid.Column="2" Content="刷新设备" Style="{StaticResource Ghost}"/>
      </Grid>
    </Border>

    <Border Grid.Row="2" Background="White" CornerRadius="8" Padding="16" Margin="0,0,0,12">
      <StackPanel>
        <Grid>
          <TextBlock x:Name="StepText" Text="就绪" FontSize="13" Foreground="#1F1F1F" HorizontalAlignment="Left"/>
          <TextBlock x:Name="PctText" Text="" FontSize="13" Foreground="#0067C0" HorizontalAlignment="Right"/>
        </Grid>
        <ProgressBar x:Name="PBar" Height="10" Margin="0,10,0,0" Minimum="0" Maximum="100" Value="0"
                     Foreground="#0067C0" Background="#E6E6E6" BorderThickness="0"/>
      </StackPanel>
    </Border>

    <Border Grid.Row="3" Background="White" CornerRadius="8" Padding="16" Margin="0,0,0,12">
      <StackPanel>
        <CheckBox x:Name="ChkWipe" Content="刷机后清空数据 (userdata / metadata)" FontSize="13" Foreground="#1F1F1F" IsChecked="True"/>
        <TextBlock Text="刷机时请勿拔线；脚本会自动切到 fastbootd 并用 8MB 分块刷 super（约 3~6 分钟）。" FontSize="12" Foreground="#5F5F5F" Margin="0,8,0,0" TextWrapping="Wrap"/>
      </StackPanel>
    </Border>

    <StackPanel Grid.Row="4" Orientation="Horizontal" Margin="0,0,0,12">
      <Button x:Name="BtnFlash" Content="开始刷机" Style="{StaticResource Accent}" Width="180"/>
      <Button x:Name="BtnClose" Content="关闭" Style="{StaticResource Ghost}" Width="100" Margin="12,0,0,0"/>
    </StackPanel>

    <Border Grid.Row="5" Background="#1E1E1E" CornerRadius="8" Padding="10">
      <TextBox x:Name="LogBox" Background="Transparent" Foreground="#D4D4D4" BorderThickness="0"
               IsReadOnly="True" TextWrapping="Wrap" VerticalScrollBarVisibility="Auto"
               FontFamily="Consolas" FontSize="12"/>
    </Border>
  </Grid>
</Window>
'@

$reader = [System.Xml.XmlReader]::Create([System.IO.StringReader]::new($xaml))
$win = [Windows.Markup.XamlReader]::Load($reader)

$DevDot = $win.FindName('DevDot')
$DevText = $win.FindName('DevText')
$BtnRefresh = $win.FindName('BtnRefresh')
$BtnFlash = $win.FindName('BtnFlash')
$BtnClose = $win.FindName('BtnClose')
$ChkWipe = $win.FindName('ChkWipe')
$PBar = $win.FindName('PBar')
$PctText = $win.FindName('PctText')
$StepText = $win.FindName('StepText')
$LogBox = $win.FindName('LogBox')

$script:fb = $null
$cands = @((Join-Path $base 'tools\fastboot.exe'), (Join-Path $base 'fastboot.exe'), (Join-Path $base 'tools\platform-tools\fastboot.exe'))
foreach ($c in $cands) { if (Test-Path $c) { $script:fb = $c; break } }
if (-not $script:fb) {
    $cmd = Get-Command fastboot.exe -ErrorAction SilentlyContinue
    if ($cmd) { $script:fb = $cmd.Source }
}

$script:serial = $null
$script:running = $false
$script:job = $null
$logDir = Join-Path $base 'logs'
if (-not (Test-Path $logDir)) { New-Item -ItemType Directory -Force -Path $logDir | Out-Null }
$script:logFile = Join-Path $logDir 'flash_job.log'
$script:progFile = Join-Path $logDir 'flash_progress.txt'

function UiLog([string]$m) {
    $LogBox.AppendText(('[{0}] {1}' -f (Get-Date -Format 'HH:mm:ss'), $m) + "`r`n")
    $LogBox.ScrollToEnd()
}

function Detect-Device {
    if (-not $script:fb) {
        $DevText.Text = '找不到 fastboot.exe（请把 fastboot-tools.zip 解压到本目录）'
        $DevDot.Fill = [System.Windows.Media.Brushes]::OrangeRed
        $script:serial = $null
        return $null
    }
    $out = & $script:fb devices 2>&1
    $dev = @($out | Where-Object { $_ -match 'fastboot\s*$' } | ForEach-Object { ($_.Trim() -split '\s+')[0] })
    if ($dev.Count -eq 0) {
        $DevText.Text = '未检测到 fastboot 设备（关机 → 音量下 + 电源 → 插 USB）'
        $DevDot.Fill = [System.Windows.Media.Brushes]::OrangeRed
        $script:serial = $null
        return $null
    }
    $script:serial = $dev[0]
    $DevText.Text = '已连接: ' + ($dev -join ', ')
    $DevDot.Fill = [System.Windows.Media.Brushes]::LimeGreen
    return $dev[0]
}

$BtnRefresh.Add_Click({ [void](Detect-Device) })

$BtnClose.Add_Click({ $win.Close() })

$win.Add_Closing({ param($s, $e) if ($script:running) { $e.Cancel = $true; [System.Windows.MessageBox]::Show('正在刷机，请等待完成后再关闭。', '刷机进行中') } })

$BtnFlash.Add_Click({
    if ($script:running) { return }
    if (-not $script:fb) { [System.Windows.MessageBox]::Show('找不到 fastboot.exe'); return }
    $serial = Detect-Device
    if (-not $serial) {
        [System.Windows.MessageBox]::Show('没有检测到 fastboot 设备。请关机后按住 音量下+电源 进入 fastboot，并插入电脑。')
        return
    }
    $wipe = $ChkWipe.IsChecked
    $ans = [System.Windows.MessageBox]::Show(
        "将刷入 ColorOS 17 到设备 $serial。`n`n" + $(if ($wipe) { '⚠ 会清空全部数据 (userdata/metadata)' } else { '保留数据' }) + "`n`n确定继续?",
        '确认刷机', [System.Windows.MessageBoxButton]::OKCancel, [System.Windows.MessageBoxImage]::Warning)
    if ($ans -ne [System.Windows.MessageBoxResult]::OK) { return }

    # reset logs
    Set-Content $script:logFile '' -Encoding UTF8
    Set-Content $script:progFile '0|0|准备中' -Encoding UTF8
    $LogBox.Text = ''
    $PBar.Value = 0
    $PctText.Text = ''
    $StepText.Text = '准备中...'

    $BtnFlash.IsEnabled = $false
    $BtnRefresh.IsEnabled = $false
    $script:running = $true
    $win.Topmost = $true
    [void][PowerUtil]::SetThreadExecutionState(0x80000001)   # prevent sleep while flashing

    $jobScript = {
        param($base, $serial, $wipe, $logFile, $progFile)
        function JLog($m) { Add-Content $logFile ("[" + (Get-Date -Format 'HH:mm:ss') + "] " + $m) -Encoding UTF8 }
        function JProg($step, $pct, $text) { Set-Content $progFile ("$step|$pct|$text") -Encoding UTF8 }
        $fb = Join-Path $base 'tools\fastboot.exe'
        if (-not (Test-Path $fb)) { $fb = Join-Path $base 'fastboot.exe' }
        if (-not (Test-Path $fb)) { $fb = 'fastboot' }
        $img = Join-Path $base 'images'
        try {
            JLog '检查模式 ...'
            $u = (& $fb -s $serial getvar is-userspace 2>&1) -join ' '
            if ($u -notmatch 'is-userspace: yes') {
                JLog '切换到 fastbootd ...'
                & $fb -s $serial reboot fastboot 2>&1 | Out-Null
                for ($i = 0; $i -lt 40; $i++) {
                    Start-Sleep -Seconds 3
                    $u = (& $fb -s $serial getvar is-userspace 2>&1) -join ' '
                    if ($u -match 'is-userspace: yes') { break }
                }
            }
            if ($u -notmatch 'is-userspace: yes') { JLog 'ERROR: 进不了 fastbootd'; JProg 0 0 '失败: 进不了 fastbootd'; exit 1 }
            JProg 1 5 '进入 fastbootd'
            JLog 'fastbootd OK'

            JProg 2 8 '刷入启动链'
            JLog '刷入 boot / vendor_boot / dtbo ...'
            foreach ($p in @(@('boot', 'boot-510.img'), @('vendor_boot', 'vendor_boot-erofs.img'), @('dtbo', 'dtbo.img'))) {
                JLog ("flash " + $p[0])
                & $fb -s $serial flash $p[0] (Join-Path $img $p[1]) 2>&1 | ForEach-Object { if ("$_" -match '\S') { JLog "$_" } }
            }
            JLog '刷入 vbmeta (disable verity/verification) ...'
            & $fb -s $serial --disable-verity --disable-verification flash vbmeta (Join-Path $img 'vbmeta.img') 2>&1 | ForEach-Object { if ("$_" -match '\S') { JLog "$_" } }
            & $fb -s $serial erase misc 2>&1 | Out-Null
            JProg 3 12 '启动链完成'

            $super = Join-Path $img 'cos17_super.img'
            if (-not (Test-Path $super)) {
                $parts = @(Get-ChildItem (Join-Path $img 'cos17_super.img.part*') -ErrorAction SilentlyContinue | Sort-Object Name)
                if ($parts.Count -eq 0) { JLog 'ERROR: 找不到 cos17_super.img'; JProg 0 0 '失败: 缺少 super'; exit 1 }
                JLog ('合并 super 分卷 (' + $parts.Count + ') ...')
                $o = [System.IO.File]::Open($super, 'Create')
                foreach ($pp in $parts) { $i2 = [System.IO.File]::OpenRead($pp.FullName); $i2.CopyTo($o); $i2.Close() }
                $o.Close()
            }
            JLog '刷入 super (8MB 分块，约 3~6 分钟) ...'
            $total = 0; $cur = 0
            & $fb -s $serial -S 8388608 flash super $super 2>&1 | ForEach-Object {
                if ("$_" -match '\S') {
                    JLog "$_"
                    if ("$_" -match "(\d+)/(\d+)\s*\(") { $cur = [int]$Matches[1]; $total = [int]$Matches[2] }
                }
                if ($total -gt 0) { $pct = [int](12 + ($cur * 76.0 / $total)); JProg 4 $pct ('刷入 super ' + $cur + '/' + $total) }
            }
            JProg 5 88 'super 完成'

            if ($wipe) {
                JProg 6 92 '清空数据'
                JLog '清空 userdata / metadata ...'
                & $fb -s $serial erase userdata 2>&1 | Out-Null
                & $fb -s $serial erase metadata 2>&1 | Out-Null
            }
            JProg 7 96 '重启'
            & $fb -s $serial set_active a 2>&1 | Out-Null
            & $fb -s $serial reboot 2>&1 | Out-Null
            JLog '=== 刷机完成! 首次开机约 2-4 分钟 ==='
            JProg 8 100 '完成 - 等待开机'
        } catch {
            JLog ("ERROR: " + $_.Exception.Message)
            JProg 0 0 ('失败: ' + $_.Exception.Message)
            try {
                $errFile = Join-Path (Split-Path $logFile -Parent) 'error.log'
                Add-Content $errFile ("[" + (Get-Date -Format 'yyyy-MM-dd HH:mm:ss') + "] " + $_.Exception.ToString()) -Encoding UTF8
            } catch {}
        }
    }

    $script:job = Start-Job -ScriptBlock $jobScript -ArgumentList $base, $serial, $wipe, $script:logFile, $script:progFile
    $script:logPos = 0
})

$timer = New-Object System.Windows.Threading.DispatcherTimer
$timer.Interval = [TimeSpan]::FromMilliseconds(300)
$timer.Add_Tick({
    if ($script:running) {
        # progress
        try {
            $p = (Get-Content $script:progFile -ErrorAction SilentlyContinue | Select-Object -First 1)
            if ($p) {
                $a = $p -split '\|', 3
                if ($a.Count -ge 3) {
                    $PBar.Value = [double]$a[1]
                    $PctText.Text = $a[1] + '%'
                    $StepText.Text = $a[2]
                }
            }
        } catch {}
        # job log lines
        try {
            $lines = Get-Content $script:logFile -ErrorAction SilentlyContinue
            if ($lines) {
                for ($i = $script:logPos; $i -lt $lines.Count; $i++) { $LogBox.AppendText($lines[$i] + "`r`n") }
                if ($lines.Count -ne $script:logPos) { $LogBox.ScrollToEnd() }
                $script:logPos = $lines.Count
            }
        } catch {}
        # done?
        if ($script:job -and $script:job.State -in @('Completed','Failed','Stopped')) {
            $script:running = $false
            $win.Topmost = $false
            [void][PowerUtil]::SetThreadExecutionState(0x80000000)
            $BtnFlash.IsEnabled = $true
            $BtnRefresh.IsEnabled = $true
            $PctText.Text = '100%'
            [void](Detect-Device)
        }
    }
})
$timer.Start()

$form2 = $null
$win.Add_Loaded({
    $LogBox.AppendText('就绪：1) 手机进 fastboot 2) 点“刷新设备” 3) 点“开始刷机”' + "`r`n")
    $LogBox.AppendText(("fastboot: " + $script:fb) + "`r`n")
    [void](Detect-Device)
})
[void]$win.ShowDialog()

# Roblox Anti-AFK - PowerShell 5.1+
# Solo envia W cuando Roblox esta en primer plano.
# Ejecutar con: powershell.exe -STA -ExecutionPolicy Bypass -File .\Roblox-AntiAFK.ps1

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

if (-not ('AntiAfkNative' -as [type])) {
    Add-Type @"
using System;
using System.Runtime.InteropServices;

public static class AntiAfkNative {
    [DllImport("user32.dll")]
    public static extern void keybd_event(byte bVk, byte bScan, uint dwFlags, UIntPtr dwExtraInfo);

    [DllImport("user32.dll")]
    public static extern IntPtr GetForegroundWindow();

    [DllImport("user32.dll")]
    public static extern uint GetWindowThreadProcessId(IntPtr hWnd, out uint lpdwProcessId);

    public const byte VK_W = 0x57;
    public const uint KEYEVENTF_KEYUP = 0x0002;

    public static void TapW(int holdMs) {
        keybd_event(VK_W, 0, 0, UIntPtr.Zero);
        try {
            System.Threading.Thread.Sleep(holdMs);
        }
        finally {
            keybd_event(VK_W, 0, KEYEVENTF_KEYUP, UIntPtr.Zero);
        }
    }

    public static bool IsRobloxForeground() {
        IntPtr hwnd = GetForegroundWindow();
        if (hwnd == IntPtr.Zero) return false;
        uint pid;
        GetWindowThreadProcessId(hwnd, out pid);
        try {
            using (System.Diagnostics.Process p = System.Diagnostics.Process.GetProcessById((int)pid)) {
                string n = p.ProcessName.ToLowerInvariant();
                return n == "robloxplayerbeta" || n == "robloxplayer";
            }
        } catch {
            return false;
        }
    }
}
"@
}

$form = New-Object System.Windows.Forms.Form
$form.Text = 'Roblox Anti-AFK'
$form.Size = New-Object System.Drawing.Size(430, 390)
$form.StartPosition = 'CenterScreen'
$form.FormBorderStyle = 'FixedDialog'
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(23, 25, 32)
$form.ForeColor = [System.Drawing.Color]::White
$form.Font = New-Object System.Drawing.Font('Segoe UI', 10)

$title = New-Object System.Windows.Forms.Label
$title.Text = 'ROBLOX ANTI-AFK'
$title.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 17)
$title.Location = New-Object System.Drawing.Point(22, 18)
$title.Size = New-Object System.Drawing.Size(360, 34)
$form.Controls.Add($title)

$subtitle = New-Object System.Windows.Forms.Label
$subtitle.Text = 'Pulsaciones automaticas de W, solo con Roblox en primer plano.'
$subtitle.ForeColor = [System.Drawing.Color]::FromArgb(170, 178, 192)
$subtitle.Location = New-Object System.Drawing.Point(24, 57)
$subtitle.Size = New-Object System.Drawing.Size(375, 35)
$form.Controls.Add($subtitle)

$status = New-Object System.Windows.Forms.Label
$status.Text = 'Estado: detenido'
$status.ForeColor = [System.Drawing.Color]::FromArgb(255, 190, 90)
$status.Location = New-Object System.Drawing.Point(25, 105)
$status.Size = New-Object System.Drawing.Size(360, 25)
$form.Controls.Add($status)

$robloxStatus = New-Object System.Windows.Forms.Label
$robloxStatus.Text = 'Roblox: buscando...'
$robloxStatus.ForeColor = [System.Drawing.Color]::FromArgb(170, 178, 192)
$robloxStatus.Location = New-Object System.Drawing.Point(25, 132)
$robloxStatus.Size = New-Object System.Drawing.Size(360, 25)
$form.Controls.Add($robloxStatus)

$intervalLabel = New-Object System.Windows.Forms.Label
$intervalLabel.Text = 'Intervalo entre pulsaciones (segundos)'
$intervalLabel.Location = New-Object System.Drawing.Point(25, 178)
$intervalLabel.Size = New-Object System.Drawing.Size(280, 24)
$form.Controls.Add($intervalLabel)

$interval = New-Object System.Windows.Forms.NumericUpDown
$interval.Location = New-Object System.Drawing.Point(310, 175)
$interval.Size = New-Object System.Drawing.Size(80, 27)
$interval.Minimum = 10
$interval.Maximum = 3600
$interval.Value = 60
$form.Controls.Add($interval)

$holdLabel = New-Object System.Windows.Forms.Label
$holdLabel.Text = 'Duracion de W (milisegundos)'
$holdLabel.Location = New-Object System.Drawing.Point(25, 218)
$holdLabel.Size = New-Object System.Drawing.Size(280, 24)
$form.Controls.Add($holdLabel)

$hold = New-Object System.Windows.Forms.NumericUpDown
$hold.Location = New-Object System.Drawing.Point(310, 215)
$hold.Size = New-Object System.Drawing.Size(80, 27)
$hold.Minimum = 30
$hold.Maximum = 1000
$hold.Value = 100
$form.Controls.Add($hold)

$start = New-Object System.Windows.Forms.Button
$start.Text = 'Iniciar'
$start.Location = New-Object System.Drawing.Point(25, 270)
$start.Size = New-Object System.Drawing.Size(175, 42)
$start.FlatStyle = 'Flat'
$start.BackColor = [System.Drawing.Color]::FromArgb(50, 145, 95)
$start.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($start)

$stop = New-Object System.Windows.Forms.Button
$stop.Text = 'Detener'
$stop.Location = New-Object System.Drawing.Point(215, 270)
$stop.Size = New-Object System.Drawing.Size(175, 42)
$stop.FlatStyle = 'Flat'
$stop.BackColor = [System.Drawing.Color]::FromArgb(65, 70, 82)
$stop.ForeColor = [System.Drawing.Color]::White
$stop.Enabled = $false
$form.Controls.Add($stop)

$log = New-Object System.Windows.Forms.Label
$log.Text = 'Listo. Inicia el programa y vuelve a Roblox.'
$log.ForeColor = [System.Drawing.Color]::FromArgb(170, 178, 192)
$log.Location = New-Object System.Drawing.Point(25, 326)
$log.Size = New-Object System.Drawing.Size(375, 25)
$form.Controls.Add($log)

$script:running = $false
$script:nextTap = [DateTime]::MaxValue

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000

$timer.Add_Tick({
    $players = @(Get-Process -Name 'RobloxPlayerBeta','RobloxPlayer' -ErrorAction SilentlyContinue)
    if ($players.Count -gt 0) {
        $robloxStatus.Text = 'Roblox: detectado'
        $robloxStatus.ForeColor = [System.Drawing.Color]::FromArgb(100, 210, 140)
    } else {
        $robloxStatus.Text = 'Roblox: no esta abierto'
        $robloxStatus.ForeColor = [System.Drawing.Color]::FromArgb(255, 190, 90)
    }

    if (-not $script:running -or [DateTime]::Now -lt $script:nextTap) { return }

    if ($players.Count -eq 0) {
        $log.Text = 'Esperando a que abras Roblox...'
        return
    }

    if ([AntiAfkNative]::IsRobloxForeground()) {
        try {
            [AntiAfkNative]::TapW([int]$hold.Value)
            $log.Text = 'W enviada: ' + (Get-Date -Format 'HH:mm:ss')
            $script:nextTap = [DateTime]::Now.AddSeconds([double]$interval.Value)
        } catch {
            $log.Text = 'No se pudo enviar W: ' + $_.Exception.Message
            $script:nextTap = [DateTime]::Now.AddSeconds(5)
        }
    } else {
        $log.Text = 'Roblox esta abierto, pero no esta en primer plano.'
        # Reintenta pronto; no envia teclas a otras aplicaciones.
        $script:nextTap = [DateTime]::Now.AddSeconds(5)
    }
})

$start.Add_Click({
    $script:running = $true
    $script:nextTap = [DateTime]::Now.AddSeconds([double]$interval.Value)
    $timer.Start()
    $status.Text = 'Estado: activo'
    $status.ForeColor = [System.Drawing.Color]::FromArgb(100, 210, 140)
    $start.Enabled = $false
    $stop.Enabled = $true
    $interval.Enabled = $false
    $hold.Enabled = $false
    $log.Text = 'Activo. La primera W se enviara al cumplirse el intervalo.'
})

$stop.Add_Click({
    $script:running = $false
    $timer.Stop()
    # Garantiza que W quede liberada al detener el programa.
    [AntiAfkNative]::keybd_event([AntiAfkNative]::VK_W, 0, [AntiAfkNative]::KEYEVENTF_KEYUP, [UIntPtr]::Zero)
    $status.Text = 'Estado: detenido'
    $status.ForeColor = [System.Drawing.Color]::FromArgb(255, 190, 90)
    $start.Enabled = $true
    $stop.Enabled = $false
    $interval.Enabled = $true
    $hold.Enabled = $true
    $log.Text = 'Programa detenido.'
})

$form.Add_FormClosing({
    $script:running = $false
    $timer.Stop()
    [AntiAfkNative]::keybd_event([AntiAfkNative]::VK_W, 0, [AntiAfkNative]::KEYEVENTF_KEYUP, [UIntPtr]::Zero)
})

[void]$form.ShowDialog()

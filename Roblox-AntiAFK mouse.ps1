
# ============================================================
# ROBLOX ANTI-AFK
# Windows 10 / Windows 11
# PowerShell 5.1+
# ============================================================

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

# Native Windows mouse input
if (-not ("MouseNative" -as [type])) {
    Add-Type -TypeDefinition @'
using System;
using System.Runtime.InteropServices;

public static class MouseNative
{
    [StructLayout(LayoutKind.Sequential)]
    public struct INPUT
    {
        public uint type;
        public MOUSEINPUT mi;
    }

    [StructLayout(LayoutKind.Sequential)]
    public struct MOUSEINPUT
    {
        public int dx;
        public int dy;
        public uint mouseData;
        public uint dwFlags;
        public uint time;
        public IntPtr dwExtraInfo;
    }

    [DllImport("user32.dll", SetLastError = true)]
    public static extern uint SendInput(
        uint nInputs,
        INPUT[] pInputs,
        int cbSize
    );

    public static void Move(int x, int y)
    {
        INPUT[] inputs = new INPUT[1];

        inputs[0].type = 0;
        inputs[0].mi.dx = x;
        inputs[0].mi.dy = y;
        inputs[0].mi.dwFlags = 0x0001;

        SendInput(1, inputs, Marshal.SizeOf(typeof(INPUT)));
    }
}
'@
}

# ---------------- CONFIGURATION ----------------

$script:Interval = 60
$script:Distance = 3
$script:Running = $false
$script:RobloxDetected = $false
$script:LastMovement = Get-Date
$script:ReturnTimer = $null

# ---------------- INTERFACE ----------------

$form = New-Object System.Windows.Forms.Form
$form.Text = "Roblox Anti-AFK"
$form.Size = New-Object System.Drawing.Size(440, 430)
$form.StartPosition = "CenterScreen"
$form.FormBorderStyle = "FixedSingle"
$form.MaximizeBox = $false
$form.BackColor = [System.Drawing.Color]::FromArgb(19, 21, 29)
$form.ForeColor = [System.Drawing.Color]::White

function New-Label($text, $x, $y, $size = 10) {
    $label = New-Object System.Windows.Forms.Label
    $label.Text = $text
    $label.Location = New-Object System.Drawing.Point($x, $y)
    $label.AutoSize = $true
    $label.ForeColor = [System.Drawing.Color]::White
    $label.Font = New-Object System.Drawing.Font(
        "Segoe UI", $size
    )
    $form.Controls.Add($label)
    return $label
}

function New-Button($text, $x, $y, $w, $h) {
    $button = New-Object System.Windows.Forms.Button
    $button.Text = $text
    $button.Location = New-Object System.Drawing.Point($x, $y)
    $button.Size = New-Object System.Drawing.Size($w, $h)
    $button.FlatStyle = "Flat"
    $button.FlatAppearance.BorderSize = 0
    $button.BackColor = [System.Drawing.Color]::FromArgb(55, 105, 230)
    $button.ForeColor = [System.Drawing.Color]::White
    $button.Font = New-Object System.Drawing.Font(
        "Segoe UI", 10, [System.Drawing.FontStyle]::Bold
    )
    $form.Controls.Add($button)
    return $button
}

$title = New-Label "ROBLOX ANTI-AFK" 25 20 19
$subtitle = New-Label "Automatic inactivity controller" 27 58 9

$status = New-Label "Status: STOPPED" 27 105 12
$gameStatus = New-Label "Roblox: Not detected" 27 140 10
$countdown = New-Label "Next movement: --" 27 170 10
$lastAction = New-Label "Last movement: --" 27 195 9

$intervalLabel = New-Label "Movement interval (seconds)" 27 245 9

$intervalBox = New-Object System.Windows.Forms.NumericUpDown
$intervalBox.Location = New-Object System.Drawing.Point(285, 242)
$intervalBox.Size = New-Object System.Drawing.Size(110, 25)
$intervalBox.Minimum = 10
$intervalBox.Maximum = 3600
$intervalBox.Value = 60
$intervalBox.BackColor = [System.Drawing.Color]::FromArgb(35, 38, 48)
$intervalBox.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($intervalBox)

$distanceLabel = New-Label "Mouse displacement (pixels)" 27 285 9

$distanceBox = New-Object System.Windows.Forms.NumericUpDown
$distanceBox.Location = New-Object System.Drawing.Point(285, 282)
$distanceBox.Size = New-Object System.Drawing.Size(110, 25)
$distanceBox.Minimum = 1
$distanceBox.Maximum = 20
$distanceBox.Value = 3
$distanceBox.BackColor = [System.Drawing.Color]::FromArgb(35, 38, 48)
$distanceBox.ForeColor = [System.Drawing.Color]::White
$form.Controls.Add($distanceBox)

$startButton = New-Button "START" 27 335 180 42
$stopButton = New-Button "STOP" 220 335 175 42
$stopButton.Enabled = $false
$stopButton.BackColor = [System.Drawing.Color]::FromArgb(120, 45, 55)

# ---------------- MOUSE RETURN ----------------

function Invoke-MouseMovement {

    $distance = [int]$script:Distance

    # Small alternating horizontal movement
    $direction = if ((Get-Random -Minimum 0 -Maximum 2) -eq 0) {
        $distance
    } else {
        -$distance
    }

    [MouseNative]::Move($direction, 0)

    # Return cursor only if the user has not moved it
    $script:ReturnTimer = New-Object System.Windows.Forms.Timer
    $script:ReturnTimer.Interval = 150

    $script:ReturnTimer.Add_Tick({
        $script:ReturnTimer.Stop()

        [MouseNative]::Move(-$direction, 0)

        $script:ReturnTimer.Dispose()
        $script:ReturnTimer = $null
    })

    $script:ReturnTimer.Start()

    $script:LastMovement = Get-Date
    $lastAction.Text = "Last movement: " +
        (Get-Date).ToString("HH:mm:ss")
}

# ---------------- MAIN TIMER ----------------

$timer = New-Object System.Windows.Forms.Timer
$timer.Interval = 1000

$timer.Add_Tick({

    $process = Get-Process -Name "RobloxPlayerBeta" `
        -ErrorAction SilentlyContinue

    $detected = ($null -ne $process)

    if ($detected) {
        $gameStatus.Text = "Roblox: DETECTED"
        $gameStatus.ForeColor = [System.Drawing.Color]::LightGreen
    }
    else {
        $gameStatus.Text = "Roblox: Not detected"
        $gameStatus.ForeColor = [System.Drawing.Color]::Orange
    }

    if (-not $script:Running) {
        return
    }

    if (-not $detected) {
        $status.Text = "Status: WAITING FOR ROBLOX"
        $countdown.Text = "Next movement: --"
        return
    }

    $status.Text = "Status: ACTIVE"

    $remaining = $script:Interval -
        ((Get-Date) - $script:LastMovement).TotalSeconds

    if ($remaining -le 0) {

        Invoke-MouseMovement
        $remaining = $script:Interval
    }

    $countdown.Text = "Next movement: " +
        [Math]::Ceiling($remaining).ToString() + " seconds"
})

# ---------------- START / STOP ----------------

$startButton.Add_Click({

    $script:Interval = [int]$intervalBox.Value
    $script:Distance = [int]$distanceBox.Value
    $script:LastMovement = Get-Date
    $script:Running = $true

    $status.Text = "Status: WAITING FOR ROBLOX"

    $startButton.Enabled = $false
    $stopButton.Enabled = $true
    $intervalBox.Enabled = $false
    $distanceBox.Enabled = $false

    $timer.Start()
})

$stopButton.Add_Click({

    $script:Running = $false
    $timer.Stop()

    if ($script:ReturnTimer) {
        $script:ReturnTimer.Stop()
        $script:ReturnTimer.Dispose()
        $script:ReturnTimer = $null
    }

    $status.Text = "Status: STOPPED"
    $countdown.Text = "Next movement: --"

    $startButton.Enabled = $true
    $stopButton.Enabled = $false
    $intervalBox.Enabled = $true
    $distanceBox.Enabled = $true
})

$form.Add_FormClosing({
    $timer.Stop()

    if ($script:ReturnTimer) {
        $script:ReturnTimer.Stop()
        $script:ReturnTimer.Dispose()
    }

    $timer.Dispose()
})

# ---------------- RUN ----------------

[void]$form.ShowDialog()

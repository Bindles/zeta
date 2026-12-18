# Renderer: segment models -> ANSI text. Measurement happens on the model, never on coloured text.

$script:ZetaAnsiRegex = [regex]'\x1b\[[0-9;?]*[A-Za-z]'
$script:ZetaOscRegex = [regex]'\x1b\][^\x07\x1b]*(?:\x07|\x1b\\)'

function Get-ZetaVisibleLength {
    param([AllowNull()][string]$Text)
    if (-not $Text) { return 0 }
    $stripped = $script:ZetaOscRegex.Replace($Text, '')
    $stripped = $script:ZetaAnsiRegex.Replace($stripped, '')
    $length = 0
    foreach ($ch in $stripped.ToCharArray()) {
        # Wide glyphs (CJK / nerd font icons) occupy two cells. Good enough for prompt layout.
        if ([int]$ch -ge 0x1100 -and ([int]$ch -le 0x115F -or [int]$ch -ge 0x2E80)) { $length += 2 }
        else { $length += 1 }
    }
    return $length
}

function New-ZetaCell {
    param(
        [string]$Id,
        [string]$Text,
        [string]$Icon,
        [string]$Fg,
        [string]$Bg,
        [string]$Style = 'plain',
        [switch]$Bold,
        [switch]$Dim,
        [string[]]$Gradient = @(),
        [string]$Href = ''
    )

    if ($Icon -and $Text) { $Text = "$Icon $Text" }
    elseif ($Icon -and -not $Text) { $Text = $Icon }

    return [pscustomobject]@{
        Id       = $Id
        Text     = $Text
        Fg       = $Fg
        Bg       = $Bg
        Style    = $Style
        Bold     = [bool]$Bold
        Dim      = [bool]$Dim
        Gradient = @($Gradient)
        Href     = $Href
    }
}

function Get-ZetaCellLayout {
    <#
    .SYNOPSIS
        Visible cells with the gap and block decisions shared by rendering and width.
    #>
    param([object[]]$Cells)

    $visible = @($Cells | Where-Object { $_ -and $_.Text })
    $layout = New-Object System.Collections.ArrayList
    $previousEndedWithSpace = $false
    for ($i = 0; $i -lt $visible.Count; $i++) {
        $cell = $visible[$i]
        $isBlock = [bool](($cell.Style -eq 'pill' -or $cell.Style -eq 'block') -and $cell.Bg)
        # One gap between cells; a chip already ends with padding, so don't double it.
        $gap = [bool](($i -gt 0 -and -not $previousEndedWithSpace) -or ($i -eq 0 -and -not $isBlock))
        [void]$layout.Add(@{ Cell = $cell; Block = $isBlock; Gap = $gap })
        $previousEndedWithSpace = $isBlock
    }
    return $layout.ToArray()
}

function Format-ZetaCells {
    <#
    .SYNOPSIS
        Turn cells into a coloured line.

    .DESCRIPTION
        Block cells (pill/block) become self-contained chips: background + padding + trailing
        reset. Gaps between chips are ordinary terminal background, which is why the layout
        looks identical in every glyph tier and never depends on powerline glyphs.
    #>
    param(
        [object[]]$Cells,
        [hashtable]$Theme,
        [string]$Mode = 'truecolor',
        [string]$Separator = '>'
    )

    $layout = @(Get-ZetaCellLayout -Cells $Cells)
    if ($layout.Count -eq 0) { return '' }

    if ($Mode -eq 'none') {
        # Match the visible layout without ANSI: gaps stay spaces and block cells keep
        # their padding, so bash and PowerShell render the same plain prompt.
        $plain = New-Object System.Text.StringBuilder
        foreach ($item in $layout) {
            if ($item.Gap) { [void]$plain.Append(' ') }
            if ($item.Block) { [void]$plain.Append(' ' + $item.Cell.Text + ' ') }
            else { [void]$plain.Append($item.Cell.Text) }
        }
        return $plain.ToString()
    }

    $sb = New-Object System.Text.StringBuilder
    $esc = $script:ZetaEsc
    $reset = $esc + '[0m'
    $defaultFg = Get-ZetaToneColor -Theme $Theme -Tone 'text'

    $bell = [string][char]7
    foreach ($item in $layout) {
        $cell = $item.Cell
        if ($item.Gap) { [void]$sb.Append(' ') }

        $openLink = ''
        $closeLink = ''
        if ($cell.Href) {
            $openLink = $esc + ']8;;' + $cell.Href + $bell
            $closeLink = $esc + ']8;;' + $bell
        }

        if ($item.Block) {
            $fg = $cell.Fg
            if (-not $fg) { $fg = Get-ZetaToneColor -Theme $Theme -Tone 'bg' }
            [void]$sb.Append($openLink)
            if ($cell.Gradient -and $cell.Gradient.Count -ge 2) {
                [void]$sb.Append((ConvertTo-ZetaGradientBackground -Text (' ' + $cell.Text + ' ') -Colors $cell.Gradient -Mode $Mode -Foreground $fg -Bold:$cell.Bold))
                [void]$sb.Append($reset)
            }
            else {
                [void]$sb.Append((ConvertTo-ZetaAnsi -Hex $cell.Bg -Background -Mode $Mode))
                [void]$sb.Append((ConvertTo-ZetaAnsi -Hex $fg -Mode $Mode))
                if ($cell.Bold) { [void]$sb.Append($esc + '[1m') }
                [void]$sb.Append(' ')
                [void]$sb.Append($cell.Text)
                [void]$sb.Append(' ')
                [void]$sb.Append($reset)
            }
            [void]$sb.Append($closeLink)
            continue
        }

        $fg = $cell.Fg
        if (-not $fg) { $fg = $defaultFg }
        [void]$sb.Append($openLink)
        [void]$sb.Append((ConvertTo-ZetaAnsi -Hex $fg -Mode $Mode))
        if ($cell.Bold) { [void]$sb.Append($esc + '[1m') }
        if ($cell.Dim) { [void]$sb.Append($esc + '[2m') }
        [void]$sb.Append($cell.Text)
        [void]$sb.Append($reset)
        [void]$sb.Append($closeLink)
    }

    return $sb.ToString()
}

function Get-ZetaFormattedWidth {
    <#
    .SYNOPSIS
        Visible width of the cells after Format-ZetaCells adds gaps and pill padding.
    #>
    param([object[]]$Cells)

    $width = 0
    foreach ($item in @(Get-ZetaCellLayout -Cells $Cells)) {
        if ($item.Gap) { $width += 1 }
        $width += Get-ZetaVisibleLength $item.Cell.Text
        if ($item.Block) { $width += 2 }
    }
    return $width
}

function Fit-ZetaCells {
    <#
    .SYNOPSIS
        Drop the least important cells, then ellipsise the directory, until the line fits.
    #>
    param(
        [object[]]$Cells,
        [int]$Width,
        [int]$RightReserve = 0,
        [int]$FrameWidth = 2
    )

    $list = New-Object System.Collections.ArrayList
    foreach ($cell in $Cells) { [void]$list.Add($cell) }
    if ($Width -le 0) { return $list.ToArray() }

    # The rendered line also holds the frame (normally corner and dash, 2 cells) plus the right side.
    $maxLeft = $Width - $RightReserve - $FrameWidth
    if ($maxLeft -lt 0) { return @() }
    $leftWidth = Get-ZetaFormattedWidth -Cells $list.ToArray()
    if ($leftWidth -le $maxLeft) { return $list.ToArray() }

    # Priority: keep context + dir + git. Drop right-most extras first.
    $protected = @('context', 'dir', 'git')
    for ($i = $list.Count - 1; $i -ge 0 -and $leftWidth -gt $maxLeft; $i--) {
        if ($protected -contains $list[$i].Id) { continue }
        [void]$list.RemoveAt($i)
        $leftWidth = Get-ZetaFormattedWidth -Cells $list.ToArray()
    }

    if ($leftWidth -gt $maxLeft) {
        for ($i = 0; $i -lt $list.Count; $i++) {
            if ($list[$i].Id -ne 'dir') { continue }
            $cell = $list[$i]
            $textWidth = Get-ZetaVisibleLength $cell.Text
            $available = $maxLeft - ($leftWidth - $textWidth)
            if ($available -lt 1) { break }
            if ($textWidth -gt $available) {
                $text = $cell.Text
                $keep = [Math]::Max(0, $available - 1)
                if ($keep -gt $text.Length) { $keep = $text.Length }
                $cell.Text = $text.Substring(0, $keep) + [char]0x2026
            }
            $leftWidth = Get-ZetaFormattedWidth -Cells $list.ToArray()
            break
        }
    }

    return $list.ToArray()
}

function Get-ZetaPromptWidth {
    $config = Get-ZetaConfig
    if ($env:ZETA_WIDTH) {
        $forced = 0
        if ([int]::TryParse($env:ZETA_WIDTH, [ref]$forced) -and $forced -gt 0) { return $forced }
    }
    if ($config.prompt.width -and [int]$config.prompt.width -gt 0) { return [int]$config.prompt.width }
    try {
        $w = $Host.UI.RawUI.WindowSize.Width
        if ($w -and $w -gt 20) { return [int]$w }
    }
    catch { }
    return 120
}

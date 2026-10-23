param(
    [ValidateSet('Lote','Enter')][string]$Modo='Lote',
    [string]$Previa='',
    [switch]$Autoteste
)
$ErrorActionPreference='Stop'
Add-Type -AssemblyName System.Drawing
[Console]::OutputEncoding=New-Object System.Text.UTF8Encoding($false)

function Inteiro($Pergunta,$Min,$Max) {
    while ($true) {
        $valor=Read-Host $Pergunta
        $n=0
        if ([int]::TryParse($valor,[ref]$n) -and $n -ge $Min -and $n -le $Max) { return $n }
        Write-Host "Informe um numero de $Min a $Max." -ForegroundColor Yellow
    }
}
function Fonte([float]$Tamanho,[bool]$Negrito=$false) {
    $estilo=[System.Drawing.FontStyle]::Regular
    if ($Negrito) { $estilo=[System.Drawing.FontStyle]::Bold }
    return [System.Drawing.Font]::new('Arial',$Tamanho,$estilo,[System.Drawing.GraphicsUnit]::Point)
}
function Preparar-Layout($G,$Chapas) {
    # Todas as medidas de desenho em centesimos de polegada (80 mm = 315).
    $G.PageUnit=[System.Drawing.GraphicsUnit]::Display
    $font=Fonte 10 $true
    try {
        $rows=@();$y=75.0
        foreach ($chapa in $Chapas) {
            $label=if ($chapa.Numero -eq 'BRANCO') { 'VOTO EM BRANCO' } else { 'CHAPA '+$chapa.Numero+' - '+$chapa.Nome }
            $measure=$G.MeasureString($label,$font,209)
            $h=[Math]::Max(39,[Math]::Ceiling($measure.Height)+14)
            $rows+= [pscustomobject]@{Texto=$label;Y=$y;Altura=$h}
            $y+=$h+8
        }
        return [pscustomobject]@{Linhas=$rows;Altura=[int][Math]::Max(180,[Math]::Ceiling($y+31));Largura=315}
    } finally { $font.Dispose() }
}
function Desenhar-Ficha($G,$Layout) {
    $G.PageUnit=[System.Drawing.GraphicsUnit]::Display
    $G.SmoothingMode=[System.Drawing.Drawing2D.SmoothingMode]::AntiAlias
    $G.TextRenderingHint=[System.Drawing.Text.TextRenderingHint]::AntiAliasGridFit
    $preto=[System.Drawing.Brushes]::Black
    $pen=[System.Drawing.Pen]::new([System.Drawing.Color]::Black,1)
    $title=Fonte 13 $true;$body=Fonte 9;$label=Fonte 10 $true
    $center=[System.Drawing.StringFormat]::new();$center.Alignment=[System.Drawing.StringAlignment]::Center
    $format=[System.Drawing.StringFormat]::new();$format.LineAlignment=[System.Drawing.StringAlignment]::Center
    try {
        $G.DrawRectangle($pen,[float]16,[float]8,[float]283,[float]($Layout.Altura-25))
        $G.DrawString('VOTAÇÃO MANUAL',$title,$preto,[System.Drawing.RectangleF]::new(20,19,275,24),$center)
        $G.DrawString('Marque um X em apenas uma opção.',$body,$preto,[System.Drawing.RectangleF]::new(20,46,275,20),$center)
        foreach ($row in $Layout.Linhas) {
            $cy=$row.Y+($row.Altura-30)/2
            $G.DrawRectangle($pen,[float]25,[float]$cy,[float]30,[float]30)
            $G.DrawRectangle($pen,[float]63,[float]$row.Y,[float]227,[float]$row.Altura)
            $G.DrawString($row.Texto,$label,$preto,[System.Drawing.RectangleF]::new(71,$row.Y+4,211,$row.Altura-8),$format)
        }
    } finally { $pen.Dispose();$title.Dispose();$body.Dispose();$label.Dispose();$center.Dispose();$format.Dispose() }
}
function Salvar-Previa($Chapas,$Path) {
    $probe=[System.Drawing.Bitmap]::new(1,1);$g=[System.Drawing.Graphics]::FromImage($probe)
    # Display utiliza pixels em bitmaps: renderizar a 100 dpi equivale a 1/100 pol.
    $probe.SetResolution(100,100)
    try { $layout=Preparar-Layout $g $Chapas } finally {$g.Dispose();$probe.Dispose()}
    $bmp=[System.Drawing.Bitmap]::new(945,$layout.Altura*3);$bmp.SetResolution(100,100)
    $g=[System.Drawing.Graphics]::FromImage($bmp)
    try {
        $g.Clear([System.Drawing.Color]::White)
        $g.ScaleTransform(3,3)
        Desenhar-Ficha $g $layout
        $bmp.SetResolution(300,300);$bmp.Save($Path,[System.Drawing.Imaging.ImageFormat]::Png)
    } finally { $g.Dispose();$bmp.Dispose() }
    return $layout
}
function Imprimir-Fichas($Impressora,$Chapas,[int]$Quantidade) {
    $doc=[System.Drawing.Printing.PrintDocument]::new()
    $state=[pscustomobject]@{Pagina=0;Layout=$null;Erro=$null}
    try {
        $doc.PrinterSettings.PrinterName=$Impressora
        if (-not $doc.PrinterSettings.IsValid) { throw 'Impressora indisponível. Confira o Windows e tente novamente.' }
        $doc.DocumentName='Fichas manuais - votação escolar'
        $doc.PrintController=[System.Drawing.Printing.StandardPrintController]::new()
        $doc.PrinterSettings.Copies=1
        $doc.PrinterSettings.Duplex=[System.Drawing.Printing.Duplex]::Simplex
        $doc.DefaultPageSettings.Margins=[System.Drawing.Printing.Margins]::new(0,0,0,0)
        $doc.DefaultPageSettings.Landscape=$false
        $g=$doc.PrinterSettings.CreateMeasurementGraphics()
        try { $state.Layout=Preparar-Layout $g $Chapas } finally {$g.Dispose()}
        $doc.DefaultPageSettings.PaperSize=[System.Drawing.Printing.PaperSize]::new('Ficha manual 80 mm',315,$state.Layout.Altura)
        $doc.add_PrintPage({
            param($sender,$e)
            try {
                # Compensa a origem imprimível, mantendo o conteúdo a 4 mm da borda.
                $e.Graphics.TranslateTransform(-$e.PageSettings.HardMarginX,-$e.PageSettings.HardMarginY)
                Desenhar-Ficha $e.Graphics $state.Layout
                $state.Pagina++
                $e.HasMorePages=($state.Pagina -lt $Quantidade)
            } catch { $state.Erro=$_;$e.Cancel=$true;$e.HasMorePages=$false }
        }.GetNewClosure())
        $doc.Print()
        if ($state.Erro) { throw $state.Erro }
    } finally { $doc.Dispose() }
}

try {
    if ($Previa -or $Autoteste) {
        $demo=@([pscustomobject]@{Numero='10';Nome='CONEXÃO JOVEM'},[pscustomobject]@{Numero='20';Nome='PAPO DE ALUNO'})
        if ($Previa) { $l=Salvar-Previa $demo $Previa;Write-Host "Prévia criada: $Previa ($($l.Altura))" }
        if ($Autoteste) {
            $b=[System.Drawing.Bitmap]::new(315,1000);$b.SetResolution(100,100);$g=[System.Drawing.Graphics]::FromImage($b)
            try {
                $l=Preparar-Layout $g $demo
                if ($l.Linhas.Count -ne 2) {throw 'Quantidade de opções incorreta.'}
                $long=@([pscustomobject]@{Numero='99';Nome=('Nome muito longo com acentuação e educação '*4).Substring(0,150)})
                $ll=Preparar-Layout $g $long
                if ($ll.Linhas[0].Altura -le $l.Linhas[0].Altura) {throw 'O nome longo não expandiu a linha.'}
                Desenhar-Ficha $g $ll
                $many=1..30 | ForEach-Object {[pscustomobject]@{Numero="$_";Nome="Chapa $_"}}
                $lm=Preparar-Layout $g $many
                if ($lm.Altura -le $lm.Linhas[-1].Y+$lm.Linhas[-1].Altura) {throw 'Altura insuficiente.'}
                Write-Host 'OK: duas chapas, acentos, nome longo e altura dinâmica; nenhuma impressão enviada.'
            } finally {$g.Dispose();$b.Dispose()}
        }
        exit 0
    }
    Write-Host 'FICHAS MANUAIS - MÓDULO INDEPENDENTE' -ForegroundColor Cyan
    Write-Host 'Papel térmico de 80 mm. Nenhum dado é enviado ao sistema da urna.'
    $printers=@([System.Drawing.Printing.PrinterSettings]::InstalledPrinters | Sort-Object)
    if (-not $printers.Count) {throw 'Nenhuma impressora instalada no Windows.'}
    for ($i=0;$i -lt $printers.Count;$i++) {Write-Host "$($i+1). $($printers[$i])"}
    $printer=$printers[(Inteiro 'Selecione o número da impressora' 1 $printers.Count)-1]
    $count=Inteiro 'Quantas chapas aparecerão em cada ficha?' 1 99
    $chapas=@();$numeros=@{}
    for ($i=1;$i -le $count;$i++) {
        do {
            $number=Inteiro "Número da chapa $i" 1 99
            if ($numeros.ContainsKey($number)) {Write-Host 'Esse número já foi cadastrado.' -ForegroundColor Yellow}
        } while ($numeros.ContainsKey($number))
        do {$nome=(Read-Host "Nome da chapa $number").Trim()} while ($nome.Length -lt 1 -or $nome.Length -gt 150)
        $chapas+=[pscustomobject]@{Numero=('{0:00}' -f $number);Nome=$nome};$numeros[$number]=$true
    }
    Write-Host "`nImpressora: $printer" -ForegroundColor Cyan
    foreach ($c in $chapas) {Write-Host "CHAPA $($c.Numero) - $($c.Nome)"}
    Write-Host 'Todas as chapas acima serão impressas em CADA ficha, com quadrados vazios.'
    if ($Modo -eq 'Lote') {
        $quantidade=Inteiro 'Quantas fichas deseja imprimir? (1 a 1000)' 1 1000
        Imprimir-Fichas $printer $chapas $quantidade
        Write-Host "$quantidade ficha(s) enviada(s) à fila. Confira o papel e o corte na impressora." -ForegroundColor Green
    } else {
        Write-Host "`nENTER = enviar UMA ficha | S + ENTER = sair" -ForegroundColor Cyan
        $total=0
        while ($true) {
            $cmd=Read-Host 'Imprimir próxima ficha'
            if ($cmd.Trim() -match '^(s|sair)$') {break}
            if ($cmd -ne '') {Write-Host 'Use apenas ENTER para imprimir ou S para sair.';continue}
            try {
                Imprimir-Fichas $printer $chapas 1
                $total++;Write-Host "Ficha enviada. Total nesta sessão: $total. Confira a saída do papel." -ForegroundColor Green
            } catch {Write-Host "Falha: $($_.Exception.Message)" -ForegroundColor Red;Write-Host 'Confira a fila e a saída física antes de pedir outra ficha; não há reenvio automático.'}
        }
    }
} catch {Write-Host "ERRO: $($_.Exception.Message)" -ForegroundColor Red;exit 1}

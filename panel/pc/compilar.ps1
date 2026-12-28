# Compila PanelPixel.exe con el compilador que trae Windows. No descarga nada.
$ErrorActionPreference = 'Stop'
$csc = "$env:WINDIR\Microsoft.NET\Framework64\v4.0.30319\csc.exe"
$salida = Join-Path $PSScriptRoot 'PanelPixel.exe'
& $csc /nologo /target:winexe /platform:x64 /optimize+ /codepage:65001 "/out:$salida" `
    /r:System.dll /r:System.Core.dll /r:System.Drawing.dll /r:System.Windows.Forms.dll `
    /r:System.Web.Extensions.dll /r:Microsoft.CSharp.dll (Join-Path $PSScriptRoot 'PanelPixel.cs')
if ($LASTEXITCODE -ne 0) { Write-Host '[ALTO] No compilo.'; exit 1 }
Write-Host "[OK] $salida"

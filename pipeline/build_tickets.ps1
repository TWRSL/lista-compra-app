# ============================================================
#  build_tickets.ps1  v5  (14/12/2026: marca cada ticket con su archivo; nunca lo repite)
#  Combina todos los .md de la carpeta en tickets.txt
#  Compatible con formato antiguo (**negrita**) y nuevo (\*\*negrita\*\*)
#  Soporta: Mercadona, Ahorramás, ALDI, DIA, Alcampo
# ============================================================

# -- CARPETA DE DATOS -----------------------------------------
# Los datos privados (tickets, sinonimos, clave, copias, registros) viven en la
# carpeta "ListaCompraDoc". El script la busca subiendo desde donde esta guardado:
# funciona tanto si el script esta dentro de ListaCompraDoc como si esta en el
# repositorio (Proyectos\ListaCompraApp\lista-compra-app\pipeline).
function BuscarCarpetaDatos {
    $dir = $PSScriptRoot
    while ($dir) {
        if ((Split-Path -Leaf $dir) -eq "ListaCompraDoc") { return $dir }
        $cand = Join-Path $dir "ListaCompraDoc"
        if (Test-Path $cand -PathType Container) { return $cand }
        $padre = Split-Path -Parent $dir
        if (-not $padre -or $padre -eq $dir) { break }
        $dir = $padre
    }
    return $null
}

$carpeta = BuscarCarpetaDatos
if ($env:LISTACOMPRA_DATOS) { $carpeta = $env:LISTACOMPRA_DATOS }   # solo para pruebas
if (-not $carpeta) {
    Write-Host "PARADO: no encuentro la carpeta ListaCompraDoc (debe estar aqui o en una carpeta superior)." -ForegroundColor Red
    Write-Host "Pulsa Enter para cerrar..."; Read-Host; exit
}
$salida  = Join-Path $carpeta "tickets.txt"

# --- Leer contenido actual del txt (si existe) --------------
$contenidoActual = ""
if (Test-Path $salida) {
    $contenidoActual = Get-Content $salida -Raw -Encoding UTF8
}

# --- Funcion: extraer primer grupo capturado con regex ------
function Extraer($texto, $patron) {
    if ($texto -match $patron) { return $matches[1].Trim() }
    return $null
}

# --- Contadores --------------------------------------------
$contAdd  = 0
$contSkip = 0
$nuevos   = New-Object System.Collections.Generic.List[string]

# --- Procesar cada .md ordenado cronologicamente -----------
$archivos = Get-ChildItem -Path $carpeta -Filter "*.md" |
    Sort-Object {
        if ($_.Name -match '_(\d{8})_') { $matches[1] + $_.Name } else { $_.Name }
    }

foreach ($archivo in $archivos) {

    $md = Get-Content $archivo.FullName -Raw -Encoding UTF8

    # --------------------------------------------------------
    # 1. NUMERO DE FACTURA (intento principal)
    # Tolerante a ambos formatos de markdown
    # --------------------------------------------------------
    $factura = Extraer $md '(?i)(?:n[º.]?\s*)?factura\s+simplificada[^A-Za-z0-9]*([A-Za-z0-9][A-Za-z0-9\/\-]+)'

    # Validar: un numero de factura real tiene >= 10 caracteres
    # Esto filtra capturas falsas como "No", "CIF", "Fecha", etc.
    if ($factura -and $factura.Length -lt 10) { $factura = $null }

    # --------------------------------------------------------
    # 2. FALLBACK DIA: "N. Fact. S.: 1611303-00077851"
    # --------------------------------------------------------
    if (-not $factura) {
        $factura = Extraer $md '(?i)n\.?\s*fact[a-z.\s]*?s\.?[^A-Za-z0-9]+([A-Za-z0-9][A-Za-z0-9\/\-]{8,})'
    }

    # --------------------------------------------------------
    # 3. FECHA e IMPORTE (para fallback si no hay factura)
    # Tolerante a ambos formatos de markdown
    # --------------------------------------------------------
    $fecha   = Extraer $md 'Fecha[^0-9]*(\d{2}[-\/]\d{2}[-\/]\d{4}|\d{4}[-\/]\d{2}[-\/]\d{2})'
    $importe = Extraer $md '(?:TOTAL|A PAGAR)[^|]*\|[^|0-9]*([\d,.]+)'

    # --------------------------------------------------------
    # DECIDIR CLAVE Y DETECTAR DUPLICADO
    # --------------------------------------------------------
    if ($factura) {
        $clave    = $factura
        $yaExiste = $contenidoActual -match [regex]::Escape($factura)

    } elseif ($fecha -and $importe) {
        $clave    = "$fecha | $importe"
        $yaExiste = ($contenidoActual -match [regex]::Escape($fecha)) -and
                    ($contenidoActual -match [regex]::Escape($importe))

    } else {
        # Ultimo recurso: nombre del archivo (siempre unico)
        $clave    = $archivo.BaseName
        $yaExiste = $contenidoActual -match [regex]::Escape($archivo.BaseName)
        Write-Host "AVISO    $($archivo.Name) - usando nombre de archivo como clave" -ForegroundColor DarkYellow
    }

    # Marca de archivo: cada ticket se guarda con una linea "Archivo: <nombre>".
    # Si esa linea ya esta en tickets.txt, el ticket ya se anadio (aunque no tenga factura).
    $marca = "Archivo: " + $archivo.BaseName
    if ($contenidoActual -match ('(?m)^' + [regex]::Escape($marca) + '\s*$')) { $yaExiste = $true }

    if ($yaExiste) {
        Write-Host "SALTADO  $($archivo.Name)  [$clave]" -ForegroundColor Yellow
        $contSkip++
    } else {
        $bloqueTicket = $marca + "`n`n" + $md.TrimEnd()
        $nuevos.Add($bloqueTicket)
        # Para que dos archivos con la misma factura en la misma ejecucion no entren dos veces
        $contenidoActual += "`n" + $bloqueTicket
        Write-Host "ANADIDO  $($archivo.Name)  [$clave]" -ForegroundColor Green
        $contAdd++
    }
}

# --- Escribir resultado ------------------------------------
if ($nuevos.Count -gt 0) {
    $separador = "`n`n" + ("=" * 60) + "`n`n"

    if (Test-Path $salida) {
        $bloque = $separador + ($nuevos -join $separador)
        Add-Content -Path $salida -Value $bloque -Encoding UTF8
    } else {
        $bloque = $nuevos -join $separador
        Set-Content -Path $salida -Value $bloque -Encoding UTF8
    }
}

# --- Resumen -----------------------------------------------
Write-Host ""
Write-Host "---------------------------------" -ForegroundColor Cyan
Write-Host "  Anadidos : $contAdd"  -ForegroundColor Green
Write-Host "  Saltados : $contSkip" -ForegroundColor Yellow
Write-Host "  Archivo  : $salida"   -ForegroundColor Cyan
Write-Host "---------------------------------" -ForegroundColor Cyan
Write-Host ""
Write-Host "Pulsa Enter para cerrar..."
Read-Host

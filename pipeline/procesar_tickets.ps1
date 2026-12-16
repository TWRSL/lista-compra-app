# ============================================================
#  procesar_tickets.ps1  v7  (Bloque 3C, 15/12/2026: firma propia para las claves nuevas sb_secret)
#  Sustituye a update_catalog.ps1 + upload_catalog.ps1.
#
#  FLUJO SEMANAL:
#  1. build_tickets.ps1      -> junta los .md en tickets.txt
#  2. procesar_tickets.ps1   -> te pregunta solo por lo nuevo
#
#  Clic derecho -> "Ejecutar con PowerShell".
#  Arranca SIEMPRE en modo ENSAYO (no toca Supabase ni sinonimos) salvo que
#  elijas modo real y lo confirmes escribiendo SI.
#
#  Seguridad:
#  - La clave se lee de clave_supabase.txt (nunca se muestra).
#  - Antes de escribir, copia el catalogo y sinonimos.csv.
#  - Nunca crea un producto que ya existe (ni con otra tilde).
#  - No modifica productos existentes.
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

# -- CONFIGURACION -------------------------------------------
$supabaseUrl  = "https://psamvwjpnvfdajkkeqyo.supabase.co"
$carpetaDatos = BuscarCarpetaDatos
# (Solo para pruebas: se pueden sustituir con variables de entorno)
if ($env:LISTACOMPRA_DATOS) { $carpetaDatos = $env:LISTACOMPRA_DATOS }
if ($env:LISTACOMPRA_URL)   { $supabaseUrl  = $env:LISTACOMPRA_URL }
if (-not $carpetaDatos) {
    Write-Host ""
    Write-Host "PARADO: no encuentro la carpeta ListaCompraDoc." -ForegroundColor Red
    Write-Host "Debe estar en la misma carpeta que el script o en una carpeta superior (p. ej. Proyectos)." -ForegroundColor Red
    Write-Host ""; Write-Host "Pulsa Enter para cerrar..."; [void](Read-Host); exit
}

$ticketsTxt = Join-Path $carpetaDatos "tickets.txt"
$sinoFile   = Join-Path $carpetaDatos "sinonimos.csv"
$claveFile  = Join-Path $carpetaDatos "clave_supabase.txt"
$dirCopias  = Join-Path $carpetaDatos "copias"
$dirRegistro= Join-Path $carpetaDatos "registros"

# Tiendas validas: identicas a SUPERS de la app (D-14)
$aa = [char]225   # a con tilde (se escribe asi para evitar problemas de codificacion)
$TIENDAS = @(
    @{ nombre = "Mercadona";          patron = '(?i)MERCADONA' },
    @{ nombre = "Ahorram" + $aa + "s"; patron = '(?i)AHORRAM' },
    @{ nombre = "ALDI";               patron = '(?i)\bALDI\b' },
    @{ nombre = "Supercor";           patron = '(?i)SUPERCOR' },
    @{ nombre = "Hipercor";           patron = '(?i)HIPERCOR' },
    @{ nombre = "Alcampo";            patron = '(?i)ALCAMPO|AUCHAN' },
    @{ nombre = "Carrefour";          patron = '(?i)CARREFOUR' },
    @{ nombre = "DIA";                patron = '\bDIA\b|(?i)DIA RETAIL|GRUPO DIA' }
)
$IGNORAR = "(ignorar)"
# Supabase rechaza las claves secretas nuevas (sb_secret_) si la peticion parece de un navegador,
# y PowerShell se presenta por defecto como "Mozilla/5.0 ...". Con esta firma propia no hay confusion.
$FIRMA = "ListaCompra-pipeline/1.0 (PowerShell)"
$CONFLICTO = "<<varios destinos>>"   # marca interna: no se usa para vincular solo
$UTF8BOM = New-Object System.Text.UTF8Encoding($true)
$UTF8    = New-Object System.Text.UTF8Encoding($false)

# -- UTILIDADES ----------------------------------------------
function Pausa-y-Salir {
    Write-Host ""
    Write-Host "Pulsa Enter para cerrar..."
    [void](Read-Host)
    exit
}

function Parar($mensaje) {
    Write-Host ""
    Write-Host "PARADO: $mensaje" -ForegroundColor Red
    Write-Host "No se ha escrito nada." -ForegroundColor Red
    Pausa-y-Salir
}

$script:lineasRegistro = New-Object System.Collections.Generic.List[string]
function Registrar($texto) {
    $script:lineasRegistro.Add((Get-Date -Format "HH:mm:ss") + "  " + $texto)
}

# Clave igual que el indice de Supabase: lower(btrim(nombre))
function ClaveIndice($s) {
    if ($null -eq $s) { return "" }
    return $s.Trim(' ').ToLowerInvariant()
}

# Forma "plana": sin tildes, minusculas, solo letras y numeros
function Plano($s) {
    if ($null -eq $s) { return "" }
    $d = $s.ToLowerInvariant().Normalize([System.Text.NormalizationForm]::FormD)
    $sb = New-Object System.Text.StringBuilder
    foreach ($c in $d.ToCharArray()) {
        $cat = [System.Globalization.CharUnicodeInfo]::GetUnicodeCategory($c)
        if ($cat -ne [System.Globalization.UnicodeCategory]::NonSpacingMark) { [void]$sb.Append($c) }
    }
    $r = $sb.ToString() -replace '[^a-z0-9]+', ' '
    return ($r -replace '\s+', ' ').Trim()
}

$PALABRAS_VACIAS = @('de','del','la','el','los','las','en','y','con','para','al','sin','gluten','glu')
function Palabras($s) {
    $out = @()
    foreach ($w in (Plano $s).Split(' ')) {
        if ($w.Length -lt 3) { continue }
        if ($PALABRAS_VACIAS -contains $w) { continue }
        # Singular aproximado: tomates/tomate -> tomat, limones/limon -> limon
        if ($w.Length -gt 3 -and $w.EndsWith('s')) { $w = $w.Substring(0, $w.Length - 1) }
        if ($w.Length -gt 3 -and $w.EndsWith('e')) { $w = $w.Substring(0, $w.Length - 1) }
        if ($out -notcontains $w) { $out += $w }
    }
    return ,$out
}

function EsSinGluten($s) { return ((Plano $s) -match '\bsin glu') }

function Parecido($a, $b) {
    # Un producto sin gluten solo se parece a productos sin gluten (y uno normal, a normales).
    # "sin gluten" no cuenta como palabra en comun.
    if ((EsSinGluten $a) -ne (EsSinGluten $b)) { return 0.0 }
    # Jaccard: palabras comunes / palabras totales
    $pa = Palabras $a; $pb = Palabras $b
    if ($pa.Count -eq 0 -or $pb.Count -eq 0) { return 0.0 }
    $comunes = 0
    foreach ($w in $pa) { if ($pb -contains $w) { $comunes++ } }
    $total = $pa.Count + $pb.Count - $comunes
    return [double]$comunes / [double]$total
}

function QuitarCantidad($s) {
    $s = $s -replace '^\d+\s+', ''
    $s = $s -replace '^\d+\s+', ''
    return $s.Trim()
}

# Normalizar y EsFalsoPositivo: identicas a update_catalog.ps1 v5
function Normalizar($raw) {
    $name = $raw.ToUpper()
    $name = $name -replace '\\\*\\\*', ''
    $name = $name -replace '\\\*', ''
    $name = $name -replace '\\\#', ''
    $name = $name -replace '\*\*', ''
    $name = $name -replace '\*', ''
    $name = $name.Trim('#').Trim()
    $name = $name -replace '^\d+\s+', ''
    $name = $name -replace '^\d+\s+', ''
    $name = $name -replace '\s*\([^)]*(?:KG|ML|CL|EUR|GR)[^)]*\)\s*', ' '
    $name = $name -replace '\s+\d+[\.,]?\d*\s*(?:KGS|KG|GRS|GR|G|ML|CL|L)\b', ''
    $name = $name -replace '\d+[\.,]?\d*\s*(?:KGS|KG|GRS|GR|G|ML|CL|L)\b\s*$', ''
    $name = $name -replace '\s+P[-]?\d+\b', ''
    $name = $name -replace '\s+\d+\s*(?:LATAS|LATA|UDS|UD|UN)\b', ''
    $name = $name -replace '\s+\d+X\d+\s*(?:CM)?\b', ''
    $esSinGluten = $name -match '\b(?:S/?-?G(?:LU(?:TEN)?)?|SIN\s+GLUTEN|S/GLUTEN|SIN\s+GLU)\b'
    $name = $name -replace '\s*\b(?:S/?-?G(?:LU(?:TEN)?)?|SIN\s+GLUTEN|S/GLUTEN|SIN\s+GLU)\b', ''
    $name = $name -replace '\s+(?:EXTRA|CLASICO|CLASICA|ESPECIAL|PREMIUM|FAMILIAR|FAMIL|SUPER)\b', ''
    $name = $name -replace '\s+(?:CAMPERO|ARTESANO|CASERO|TRADICIONAL)\b', ''
    $name = $name -replace '\s+(?:SOBRE|BRICK|BOTE|BOLSA|MALLA|BANDEJA)\b', ''
    $name = $name -replace '\s+(?:CORTADO|PARTIDO|PELADO|TROCEADO|SUELTAS)\b', ''
    $name = $name -replace '\s+\d+\s*CAPAS\b', ''
    $name = $name -replace '\s+(?:ALT|ATE)\b$', ''
    $name = $name -replace '\s*\([^)]*\)\s*', ' '
    $name = $name -replace '[,/\\]+$', ''
    $name = $name -replace '\s+', ' '
    $name = $name.Trim().TrimEnd('.').TrimEnd('-')
    if ($name.Length -eq 0) { return $null }
    $words = $name.Split(' ')
    $titled = foreach ($w in $words) {
        if ($w.Length -le 1) { $w } else { $w.Substring(0,1).ToUpper() + $w.Substring(1).ToLower() }
    }
    $name = $titled -join ' '
    if ($esSinGluten) { $name = "$name (sin gluten)" }
    return $name
}

function EsFalsoPositivo($desc) {
    $dc = ($desc -replace '[\*\\]', '').Trim()
    $du = $dc.ToUpper()
    if ($desc -match '^\*\*' -or $desc -match '^\\\*\\\*') { return $true }
    if ($desc -match '\d+[,\.]\d+\s*%') { return $true }
    $palabras = @('TOTAL','CAMBIO','EFECTIVO','PAGO','ENTREGA','DEVOLUCI',
                  'ACUMULADO','DESCUENTO','PROMOCION','PARKING','VENTAJAS',
                  'AHORRADO','IMPUESTA','RECIBIDO','ENTREGADO','\bIVA\b')
    foreach ($p in $palabras) { if ($du -match "\b$p\b") { return $true } }
    if ($du -eq 'TIPO' -or $du -eq 'DESC.' -or $du -eq 'DESC') { return $true }
    return $false
}

function DetectarTienda($bloque) {
    # Solo mira la cabecera del ticket (primeras 12 lineas con texto)
    $cab = (($bloque -split "`n") | Where-Object { $_.Trim().Length -gt 0 } | Select-Object -First 12) -join "`n"
    foreach ($t in $TIENDAS) { if ($cab -match $t.patron) { return $t.nombre } }
    return $null
}

# -- SUPABASE (lectura y escritura) ----------------------------
function Cabeceras {
    $h = @{ "apikey" = $script:clave }
    # Las claves antiguas (JWT) van tambien como Bearer; las nuevas sb_secret_ solo en apikey
    if ($script:clave.StartsWith("eyJ")) { $h["Authorization"] = "Bearer " + $script:clave }
    return $h
}

function LeerUtf8Respuesta($resp) {
    # Decodifica siempre en UTF-8 (PowerShell 5.1 a veces se equivoca con las tildes)
    $bytes = $resp.RawContentStream.ToArray()
    return $UTF8.GetString($bytes)
}

function EstadoHttp($err) {
    try { return [int]$err.Exception.Response.StatusCode } catch { return 0 }
}

function LeerCatalogo($columnas) {
    $todos = @()
    $offset = 0; $pagina = 1000
    do {
        $uri = "$supabaseUrl/rest/v1/productos?select=$columnas&order=id.asc&limit=$pagina&offset=$offset"
        $resp = Invoke-WebRequest -Uri $uri -Headers (Cabeceras) -Method GET -UseBasicParsing -UserAgent $FIRMA
        $lote = @((LeerUtf8Respuesta $resp) | ConvertFrom-Json)
        # En PowerShell 5.1 un array JSON llega como un solo objeto: se aplana
        $lote = @($lote | ForEach-Object { $_ })
        $todos += $lote
        $offset += $pagina
    } while ($lote.Count -eq $pagina)
    return ,$todos
}

# Devuelve "creado", "existia" o lanza error
function CrearProducto($nombre, $categoria, $tienda) {
    $obj = [ordered]@{ nombre = $nombre; categoria = $categoria; supermercado = $tienda; estado = "Hay" }
    $json = $obj | ConvertTo-Json -Compress
    $h = Cabeceras
    $h["Prefer"] = "return=minimal"
    try {
        Invoke-WebRequest -Uri "$supabaseUrl/rest/v1/productos" -Headers $h -Method POST `
            -Body ($UTF8.GetBytes($json)) -ContentType "application/json; charset=utf-8" -UseBasicParsing -UserAgent $FIRMA | Out-Null
        return "creado"
    } catch {
        if ((EstadoHttp $_) -eq 409) { return "existia" }   # el indice unico lo ha rechazado
        throw ("Supabase respondio con error " + (EstadoHttp $_) + " al crear '" + $nombre + "'")
    }
}

# -- SINONIMOS (archivo) ---------------------------------------
function GuardarSinonimo($ticket, $canonico) {
    $t = '"' + ($ticket -replace '"', '""') + '"'
    $c = '"' + ($canonico -replace '"', '""') + '"'
    $linea = "$t,$c"
    if (-not (Test-Path $sinoFile)) {
        [System.IO.File]::WriteAllText($sinoFile, '"nombre_ticket","nombre_canonico"' + "`r`n", $UTF8BOM)
    }
    $actual = [System.IO.File]::ReadAllText($sinoFile, $UTF8)
    $prefijo = ""
    if ($actual.Length -gt 0 -and -not $actual.EndsWith("`n")) { $prefijo = "`r`n" }
    [System.IO.File]::AppendAllText($sinoFile, $prefijo + $linea + "`r`n", $UTF8)
}

# ==============================================================
#  INICIO
# ==============================================================
[Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
$ProgressPreference = 'SilentlyContinue'   # en PowerShell 5.1 la barra de progreso ralentiza mucho las descargas

Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host "  PROCESAR TICKETS  (lista de la compra)"   -ForegroundColor Cyan
Write-Host "==========================================" -ForegroundColor Cyan
Write-Host ""
Write-Host "  E = ENSAYO: hace todo pero NO toca Supabase ni sinonimos.csv (recomendado)"
Write-Host "  R = REAL:   crea productos y guarda sinonimos"
$modo = Read-Host "Elige modo [Enter = ENSAYO]"
$ensayo = $true
if ($modo -and $modo.Trim().ToUpper() -eq "R") {
    $conf = Read-Host "Modo REAL: escribe SI (en mayusculas) para confirmar"
    if ($conf -ceq "SI") { $ensayo = $false } else { Write-Host "No confirmado: sigo en ENSAYO." -ForegroundColor Yellow }
}
if ($ensayo) { Write-Host ">>> MODO ENSAYO: no se toca Supabase ni sinonimos.csv <<<" -ForegroundColor Yellow }
else         { Write-Host ">>> MODO REAL <<<" -ForegroundColor Magenta }
Registrar ("Modo: " + $(if ($ensayo) { "ENSAYO" } else { "REAL" }))

# -- 1. CLAVE --------------------------------------------------
Write-Host ""
Write-Host "Comprobando la clave..." -ForegroundColor Cyan
if (-not (Test-Path $claveFile)) {
    Parar "No encuentro $claveFile. Crea ese archivo con la clave secreta dentro (una sola linea)."
}
# No puede estar dentro de un repositorio git (se subiria a GitHub)
$dir = Split-Path -Parent (Resolve-Path $claveFile).Path
while ($dir) {
    if (Test-Path (Join-Path $dir ".git")) { Parar "clave_supabase.txt esta dentro de un repositorio git ($dir). Muevelo fuera." }
    $padre = Split-Path -Parent $dir
    if ($padre -eq $dir) { break }
    $dir = $padre
}
$script:clave = ([System.IO.File]::ReadAllText($claveFile, $UTF8)).Trim().Trim('"').Trim("'").Trim()
if ($script:clave.Length -lt 20) { Parar "clave_supabase.txt esta vacio o incompleto." }
$tipoClave = ""
if ($script:clave.StartsWith("sb_secret_")) { $tipoClave = "secreta nueva (sb_secret)" }
elseif ($script:clave.StartsWith("sb_publishable_")) { Parar "Es la clave PUBLICABLE. Hace falta la SECRETA." }
elseif ($script:clave.StartsWith("eyJ")) {
    $rol = ""
    try {
        $p = $script:clave.Split('.')[1].Replace('-', '+').Replace('_', '/')
        while ($p.Length % 4 -ne 0) { $p += "=" }
        $rol = ($UTF8.GetString([Convert]::FromBase64String($p)) | ConvertFrom-Json).role
    } catch { $rol = "" }
    if ($rol -ne "service_role") { Parar "La clave no es la secreta (service_role). Revisa clave_supabase.txt." }
    $tipoClave = "secreta antigua (service_role)"
}
else { Parar "No reconozco el formato de la clave. Revisa clave_supabase.txt." }
Write-Host "  Clave $tipoClave encontrada (no se muestra)" -ForegroundColor Green

# -- 2. CATALOGO -----------------------------------------------
Write-Host ""
Write-Host "Leyendo el catalogo de Supabase..." -ForegroundColor Cyan
try {
    $catalogo = LeerCatalogo "nombre,categoria"
} catch {
    Parar ("No puedo leer Supabase (error " + (EstadoHttp $_) + "). Revisa la clave y la conexion.")
}
$porIndice = @{}      # ClaveIndice -> nombre real
$porPlano  = @{}      # Plano -> nombre real
$categorias = @()
foreach ($p in $catalogo) {
    if (-not $p.nombre) { continue }
    $porIndice[(ClaveIndice $p.nombre)] = $p.nombre
    $porPlano[(Plano $p.nombre)] = $p.nombre
    if ($p.categoria -and ($categorias -notcontains $p.categoria)) { $categorias += $p.categoria }
}
$categorias = @($categorias | Sort-Object)
Write-Host "  $($porIndice.Count) productos, $($categorias.Count) categorias" -ForegroundColor Green
if ($porIndice.Count -eq 0) { Parar "El catalogo ha llegado vacio. Por seguridad no sigo." }

# -- 3. SINONIMOS ----------------------------------------------
Write-Host ""
Write-Host "Leyendo sinonimos.csv..." -ForegroundColor Cyan
$sinoMap = @{}            # linea de ticket (minusculas) -> canonico
$sinoPorNombre = @{}      # Plano(Normalizar(linea)) -> canonico (variantes de peso/tamano y sugerencias)
if (Test-Path $sinoFile) {
    $txt = [System.IO.File]::ReadAllText($sinoFile, $UTF8)
    if ($txt.Length -gt 0 -and [int]$txt[0] -eq 0xFEFF) { $txt = $txt.Substring(1) }
    # Linea a linea: asi ConvertFrom-Csv se comporta igual en PowerShell 5.1 y 7
    $lineasCsv = @($txt -split "\r?\n" | Where-Object { $_.Trim().Length -gt 0 })
    foreach ($row in ($lineasCsv | ConvertFrom-Csv)) {
        if ($row.nombre_ticket -and $row.nombre_ticket.Trim()) {
            $sinoMap[$row.nombre_ticket.ToLower().Trim()] = $row.nombre_canonico
            $n = Normalizar $row.nombre_ticket
            if ($n) {
                $kn = Plano $n; $val = $row.nombre_canonico
                # Una variante solo se vincula sola si todas las lineas conocidas con esa forma limpia
                # van al MISMO producto. Si alguna es "(ignorar)" o van a productos distintos: se pregunta.
                if ($val -eq $IGNORAR) { $sinoPorNombre[$kn] = $CONFLICTO }
                elseif (-not $sinoPorNombre.ContainsKey($kn)) { $sinoPorNombre[$kn] = $val }
                elseif ($sinoPorNombre[$kn] -ne $CONFLICTO -and (ClaveIndice $sinoPorNombre[$kn]) -ne (ClaveIndice $val)) { $sinoPorNombre[$kn] = $CONFLICTO }
            }
        }
    }
}
$huerfanos = @()
foreach ($c in ($sinoMap.Values | Sort-Object -Unique)) {
    if ($c -ne $IGNORAR -and -not $porIndice.ContainsKey((ClaveIndice $c))) { $huerfanos += $c }
}
Write-Host "  $($sinoMap.Count) sinonimos conocidos" -ForegroundColor Green
if ($huerfanos.Count -gt 0) {
    Write-Host "  Aviso: $($huerfanos.Count) sinonimos apuntan a nombres que ya no estan en el catalogo (se corrigen en el paso 4.7)." -ForegroundColor DarkYellow
    Registrar ("Sinonimos sin producto en el catalogo: " + ($huerfanos -join " | "))
}

# -- 4. TICKETS ------------------------------------------------
Write-Host ""
Write-Host "Leyendo tickets.txt..." -ForegroundColor Cyan
if (-not (Test-Path $ticketsTxt)) { Parar "No encuentro $ticketsTxt. Ejecuta antes build_tickets.ps1." }
$contenido = [System.IO.File]::ReadAllText($ticketsTxt, $UTF8)
$bloques = $contenido -split '={40,}'

$grupos = @{}             # nombre normalizado -> info
$orden = New-Object System.Collections.Generic.List[string]
$cFalsos = 0; $cSino = 0; $cCatalogo = 0; $cVariantes = 0

foreach ($bloque in $bloques) {
    if ($bloque.Trim().Length -eq 0) { continue }
    $tienda = DetectarTienda $bloque
    $enProductos = $false
    foreach ($linea in ($bloque -split "`n")) {
        $l = $linea.Trim()
        if ($l -match 'Detalle de Productos') { $enProductos = $true; continue }
        if ($enProductos -and $l -match '##\s*(Resumen|IVA|Pago|Datos|Informaci)') { $enProductos = $false; continue }
        if (-not $enProductos -or -not $l.StartsWith('|')) { continue }
        if ($l -match 'Descripci|Producto|P\.\s*Unit|Importe|Detalle') { continue }
        if ($l -match '^\|\s*[-:]+\s*\|') { continue }
        $celdas = $l -split '\|'
        if ($celdas.Count -lt 2) { continue }
        $desc = $celdas[1].Trim()
        if ($desc.Length -lt 3) { continue }
        if ($desc -match '^[\d\s,.%xX\*\+]+$') { continue }
        if ($desc -match '^[-:]+$') { continue }
        if (EsFalsoPositivo $desc) { $cFalsos++; continue }

        $claveTicket = (QuitarCantidad $desc).ToLower().Trim()
        if ($sinoMap.ContainsKey($claveTicket)) { $cSino++; continue }

        $norm = Normalizar $desc
        if (-not $norm -or $norm.Length -lt 3) { continue }

        # Ya existe en el catalogo (igual que el indice, o igual sin tildes)
        if ($porIndice.ContainsKey((ClaveIndice $norm)) -or $porPlano.ContainsKey((Plano $norm))) { $cCatalogo++; continue }

        # Variante de una linea ya conocida (otro peso, tamano o cantidad): se vincula sola, sin guardarla
        $plNorm = Plano $norm
        if ($sinoPorNombre.ContainsKey($plNorm)) {
            $dest = $sinoPorNombre[$plNorm]
            if ($dest -ne $CONFLICTO -and ($porIndice.ContainsKey((ClaveIndice $dest)) -or $porPlano.ContainsKey((Plano $dest)))) { $cVariantes++; continue }
        }

        if (-not $grupos.ContainsKey($norm)) {
            $grupos[$norm] = @{ raw = (QuitarCantidad $desc).Trim(); tienda = $tienda; claves = @() }
            $orden.Add($norm)
        }
        $g = $grupos[$norm]
        if (-not $g.tienda -and $tienda) { $g.tienda = $tienda }
        $original = (QuitarCantidad $desc).Trim()
        $ya = $false
        foreach ($k in $g.claves) { if ($k.ToLower() -eq $original.ToLower()) { $ya = $true } }
        if (-not $ya) { $g.claves += $original }
    }
}
Write-Host "  $cFalsos lineas de totales/pagos/IVA filtradas" -ForegroundColor DarkGray
Write-Host "  $cSino lineas ya conocidas por sinonimos" -ForegroundColor DarkGray
Write-Host "  $cCatalogo lineas que ya estan en el catalogo" -ForegroundColor DarkGray
Write-Host "  $cVariantes lineas reconocidas por parecido (peso o tamano distinto)" -ForegroundColor DarkGray
Write-Host "  $($orden.Count) candidatos para revisar" -ForegroundColor Green

if ($orden.Count -eq 0) {
    Write-Host ""
    Write-Host "No hay nada nuevo. El catalogo esta al dia." -ForegroundColor Green
    Pausa-y-Salir
}

# -- 5. COPIAS DE SEGURIDAD (solo modo real) -------------------
if (-not $ensayo) {
    Write-Host ""
    Write-Host "Haciendo copias de seguridad..." -ForegroundColor Cyan
    try {
        if (-not (Test-Path $dirCopias)) { New-Item -ItemType Directory -Path $dirCopias | Out-Null }
        $sello = Get-Date -Format "yyyyMMdd_HHmm"
        $todo = LeerCatalogo "*"
        $csvCat = ($todo | ConvertTo-Csv -NoTypeInformation) -join "`r`n"
        $fCat = Join-Path $dirCopias "productos_$sello.csv"
        [System.IO.File]::WriteAllText($fCat, $csvCat + "`r`n", $UTF8BOM)
        if (Test-Path $sinoFile) { Copy-Item $sinoFile (Join-Path $dirCopias "sinonimos_$sello.csv") }
        Write-Host "  Copias en $dirCopias ($($todo.Count) productos)" -ForegroundColor Green
        Registrar "Copia: productos_$sello.csv ($($todo.Count) filas) y sinonimos_$sello.csv"
    } catch {
        Parar "No he podido hacer la copia de seguridad. Por seguridad no sigo."
    }
}

# -- 6. REVISION UNO A UNO -------------------------------------
function ElegirCategoria {
    Write-Host "    Categoria:" -ForegroundColor Cyan
    $txt = ""
    for ($i = 0; $i -lt $categorias.Count; $i++) {
        $txt += ("{0,3}) {1,-22}" -f ($i + 1), $categorias[$i])
        if ((($i + 1) % 3) -eq 0) { Write-Host "   $txt"; $txt = "" }
    }
    if ($txt) { Write-Host "   $txt" }
    while ($true) {
        $r = Read-Host "    Numero (Enter = sin categoria)"
        if (-not $r -or -not $r.Trim()) { return $null }
        $n = 0
        if ([int]::TryParse($r.Trim(), [ref]$n) -and $n -ge 1 -and $n -le $categorias.Count) { return $categorias[$n - 1] }
        Write-Host "    Numero no valido." -ForegroundColor Yellow
    }
}

function BuscarExistente($nombre) {
    # Exacto como el indice, o igual sin tildes/espacios
    if ($porIndice.ContainsKey((ClaveIndice $nombre))) { return $porIndice[(ClaveIndice $nombre)] }
    if ($porPlano.ContainsKey((Plano $nombre))) { return $porPlano[(Plano $nombre)] }
    return $null
}

function MejorSugerencia($norm) {
    # 1) Un sinonimo parecido (mismo nombre limpio) que apunte a un producto existente
    $pl = Plano $norm
    if ($sinoPorNombre.ContainsKey($pl) -and $sinoPorNombre[$pl] -ne $CONFLICTO) {
        $e = BuscarExistente $sinoPorNombre[$pl]
        if ($e) { return @{ nombre = $e; existe = $true; motivo = "como otra linea parecida del ticket" } }
    }
    # 2) El producto del catalogo con mas palabras en comun (minimo la mitad)
    $mejor = $null; $mejorPunt = 0.0
    foreach ($n in $porIndice.Values) {
        $s = Parecido $norm $n
        if ($s -gt $mejorPunt) { $mejorPunt = $s; $mejor = $n }
    }
    if ($mejor -and $mejorPunt -ge 0.5) { return @{ nombre = $mejor; existe = $true; motivo = "parecido en el catalogo" } }
    return @{ nombre = $norm; existe = $false; motivo = "" }
}

$cCreados = 0; $cVinculados = 0; $cIgnorados = 0; $cSaltados = 0; $cReutilizadas = 0
$total = $orden.Count
$i = 0
$salir = $false

# -- Acciones (las usan tanto las respuestas nuevas como las reutilizadas) --
function AccionIgnorar($g) {
    if (-not $ensayo) { foreach ($k in $g.claves) { GuardarSinonimo $k $IGNORAR } }
    foreach ($k in $g.claves) { $sinoMap[$k.ToLower()] = $IGNORAR }
    $script:cIgnorados++; Registrar "Ignorado: $($g.raw)"
    Write-Host "        -> ignorado" -ForegroundColor DarkGray
}

function AccionVincular($g, $destino) {
    $script:cVinculados++
    Registrar ("Vinculado: '" + $g.raw + "' -> '" + $destino + "'")
    Write-Host ("        -> vinculado a: {0}" -f $destino) -ForegroundColor Green
    if (-not $ensayo) { foreach ($k in $g.claves) { GuardarSinonimo $k $destino } }
    foreach ($k in $g.claves) { $sinoMap[$k.ToLower()] = $destino }
}

# Devuelve $true si se ha completado; $false si hubo un error (no se guarda nada)
function AccionCrear($g, $destino, $cat) {
    $res = "creado"
    if (-not $ensayo) {
        try { $res = CrearProducto $destino $cat $g.tienda }
        catch {
            Write-Host ("        ERROR: " + $_.Exception.Message) -ForegroundColor Red
            Write-Host "        No se ha guardado nada de esta linea." -ForegroundColor Red
            return $false
        }
    }
    $porIndice[(ClaveIndice $destino)] = $destino
    $porPlano[(Plano $destino)] = $destino
    if ($res -eq "creado") {
        $script:cCreados++
        Registrar ("Creado: '" + $destino + "' | categoria: " + $cat + " | tienda: " + $g.tienda + " | ticket: " + $g.raw)
        Write-Host ("        -> creado: {0}" -f $destino) -ForegroundColor Green
        if (-not $ensayo) { foreach ($k in $g.claves) { GuardarSinonimo $k $destino } }
        foreach ($k in $g.claves) { $sinoMap[$k.ToLower()] = $destino }
    } else {
        Write-Host "        (ya existia: lo creo otra persona)" -ForegroundColor Green
        AccionVincular $g $destino
    }
    return $true
}

# -- Respuestas de un ensayo anterior (reanudar) ---------------
# Lee el ultimo registro *_ENSAYO.txt. Formatos que entiende (los que escribe este script):
#   Vinculado: 'LINEA' -> 'PRODUCTO'
#   Creado: 'PRODUCTO' | categoria: CAT | tienda: T | ticket: LINEA
#   Ya existia (lo creo otra persona): 'PRODUCTO' | ticket: LINEA
#   Ignorado: LINEA
$previas = @{}
$archivoPrevio = $null
if (Test-Path $dirRegistro) {
    $ultimo = Get-ChildItem -Path $dirRegistro -Filter "*_ENSAYO.txt" | Sort-Object Name | Select-Object -Last 1
    if ($ultimo) {
        $tmp = @{}
        $lineasReg = [System.IO.File]::ReadAllText($ultimo.FullName, $UTF8) -split "\r?\n"
        foreach ($lr in $lineasReg) {
            $t = ($lr -replace '^\s*\S+\s+', '').TrimStart([char]0xFEFF)   # quita la hora
            if ($t -match "^Vinculado: '(.*)' -> '(.*)'$") {
                $tmp[$matches[1].ToLower()] = @{ tipo = "vincular"; destino = $matches[2] }
            } elseif ($t -match "^Creado: '(.*)' \| categoria: (.*) \| tienda: (.*) \| ticket: (.*)$") {
                $tmp[$matches[4].ToLower()] = @{ tipo = "crear"; destino = $matches[1]; categoria = $matches[2].Trim() }
            } elseif ($t -match "^Ya existia \(lo creo otra persona\): '(.*)' \| ticket: (.*)$") {
                $tmp[$matches[2].ToLower()] = @{ tipo = "vincular"; destino = $matches[1] }
            } elseif ($t -match "^Ignorado: (.*)$") {
                $tmp[$matches[1].ToLower()] = @{ tipo = "ignorar" }
            }
        }
        $aplicables = 0
        foreach ($norm in $orden) { if ($tmp.ContainsKey($grupos[$norm].raw.ToLower())) { $aplicables++ } }
        if ($aplicables -gt 0) {
            Write-Host ""
            Write-Host ("Hay {0} respuestas guardadas de un ensayo anterior ({1})." -f $aplicables, $ultimo.Name) -ForegroundColor Cyan
            Write-Host ("Quedan {0} sin contestar." -f ($total - $aplicables)) -ForegroundColor Cyan
            $u = Read-Host "Usarlas? (Enter = si, n = no y empezar de cero)"
            if (-not ($u -and $u.Trim().ToLower() -eq "n")) {
                $previas = $tmp; $archivoPrevio = $ultimo.Name
                Registrar ("Reutilizando respuestas de: " + $ultimo.Name)
            }
        }
    }
}

Write-Host ""
Write-Host "------------------------------------------" -ForegroundColor Cyan
Write-Host " Enter = aceptar  |  escribe otro nombre  |  n = ignorar siempre"
Write-Host " s = saltar (vuelve la proxima vez)        |  q = salir (lo hecho queda guardado)"
Write-Host "------------------------------------------" -ForegroundColor Cyan

foreach ($norm in $orden) {
    if ($salir) { break }
    $i++
    $g = $grupos[$norm]
    $tiendaTxt = $(if ($g.tienda) { $g.tienda } else { "(sin asignar)" })

    # 1) Respuesta guardada: se aplica sin preguntar
    $p = $previas[$g.raw.ToLower()]
    if ($p) {
        Write-Host ("[{0}/{1}]  {2}   (respuesta guardada)" -f $i, $total, $g.raw) -ForegroundColor DarkGray
        $okPrev = $false
        if ($p.tipo -eq "ignorar") { AccionIgnorar $g; $okPrev = $true }
        else {
            $e = BuscarExistente $p.destino
            if ($e) { AccionVincular $g $e; $okPrev = $true }
            elseif ($p.tipo -eq "crear") {
                $cat = $null
                if ($p.categoria) {
                    foreach ($c in $categorias) { if ($c -eq $p.categoria) { $cat = $c } }
                }
                if ($p.categoria -and -not $cat) {
                    Write-Host ("        La categoria guardada '{0}' no existe: te la pregunto." -f $p.categoria) -ForegroundColor DarkYellow
                } else {
                    $okPrev = AccionCrear $g $p.destino $cat
                }
            } else {
                Write-Host ("        El producto guardado '{0}' ya no esta en el catalogo: te lo pregunto." -f $p.destino) -ForegroundColor DarkYellow
            }
        }
        if ($okPrev) { $cReutilizadas++; continue }
    }

    # 2) Pregunta
    $sug = MejorSugerencia $norm
    Write-Host ""
    Write-Host ("[{0}/{1}]  Ticket: {2}   Tienda: {3}" -f $i, $total, $g.raw, $tiendaTxt) -ForegroundColor White
    if ($sug.existe) {
        Write-Host ("        Sugerencia: {0}  (YA EXISTE - {1})" -f $sug.nombre, $sug.motivo) -ForegroundColor Green
    } else {
        Write-Host ("        Sugerencia: {0}  (NUEVO)" -f $sug.nombre) -ForegroundColor Yellow
    }

    $hecho = $false
    while (-not $hecho) {
        $r = Read-Host "        Respuesta"
        if ($null -eq $r) { $r = "" }
        $r = $r.Trim()
        $destino = $null; $esNuevo = $false

        if ($r -eq "q" -or $r -eq "Q") { $salir = $true; $hecho = $true; break }
        if ($r -eq "s" -or $r -eq "S") { $cSaltados++; Registrar "Saltado: $($g.raw)"; $hecho = $true; break }
        if ($r -eq "n" -or $r -eq "N") { AccionIgnorar $g; $hecho = $true; break }

        if ($r -eq "") {
            $destino = $sug.nombre; $esNuevo = -not $sug.existe
        } else {
            if ($r.Length -lt 2) { Write-Host "        Respuesta no valida." -ForegroundColor Yellow; continue }
            $e = BuscarExistente $r
            if ($e) {
                $destino = $e; $esNuevo = $false
                if ($e -cne $r) { Write-Host "        (ya existe como: $e)" -ForegroundColor Green }
            } else {
                $destino = $r; $esNuevo = $true
                # Aviso si hay algo muy parecido para no crear casi-duplicados
                $parec = @()
                foreach ($n in $porIndice.Values) { if ((Parecido $r $n) -ge 0.5) { $parec += $n } }
                if ($parec.Count -gt 0) {
                    Write-Host ("        Ojo, hay parecidos: " + (($parec | Select-Object -First 4) -join ", ")) -ForegroundColor DarkYellow
                }
                $ok = Read-Host "        Crear NUEVO '$r'? (Enter = si, cualquier otra cosa = volver)"
                if ($ok -and $ok.Trim()) { continue }
            }
        }

        if ($esNuevo) {
            $cat = ElegirCategoria
            if (-not (AccionCrear $g $destino $cat)) { Write-Host "        Puedes reintentar o pulsar s." -ForegroundColor Red; continue }
        } else {
            AccionVincular $g $destino
        }
        $hecho = $true
    }
}

$pendientes = $total - $cCreados - $cVinculados - $cIgnorados - $cSaltados

# -- 7. RESUMEN Y REGISTRO -------------------------------------
Write-Host ""
Write-Host "==========================================" -ForegroundColor Cyan
if ($ensayo) { Write-Host "  RESUMEN DEL ENSAYO (Supabase y sinonimos.csv sin tocar)" -ForegroundColor Yellow }
else         { Write-Host "  RESUMEN" -ForegroundColor Cyan }
$etq = $(if ($ensayo) { "Productos nuevos (se crearian)" } else { "Productos nuevos creados     " })
Write-Host ("  {0}: {1}" -f $etq, $cCreados) -ForegroundColor Green
Write-Host ("  Vinculados a existentes      : {0}" -f $cVinculados) -ForegroundColor Green
Write-Host ("  Ignorados para siempre       : {0}" -f $cIgnorados)
Write-Host ("  Saltados (vuelven)           : {0}" -f ($cSaltados + $pendientes))
if ($cReutilizadas -gt 0) { Write-Host ("  (de ellas, {0} con respuestas guardadas)" -f $cReutilizadas) -ForegroundColor DarkGray }
Write-Host "==========================================" -ForegroundColor Cyan

Registrar ("Resumen: creados=$cCreados vinculados=$cVinculados ignorados=$cIgnorados saltados=" + ($cSaltados + $pendientes))
try {
    if (-not (Test-Path $dirRegistro)) { New-Item -ItemType Directory -Path $dirRegistro | Out-Null }
    $sufijo = $(if ($ensayo) { "_ENSAYO" } else { "" })
    $fReg = Join-Path $dirRegistro ("procesar_" + (Get-Date -Format "yyyyMMdd_HHmm") + $sufijo + ".txt")
    [System.IO.File]::WriteAllText($fReg, (($script:lineasRegistro) -join "`r`n") + "`r`n", $UTF8BOM)
    Write-Host "  Registro: $fReg" -ForegroundColor DarkGray
} catch {
    Write-Host "  (No se pudo guardar el registro)" -ForegroundColor DarkYellow
}
Pausa-y-Salir

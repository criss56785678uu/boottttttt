local codigo = [===[
-- ============================================================================
-- SAE ULTRA-FAST BOT SCANNER & HOPPER (SIN 3D | PANTALLA BLANCA | SYNC LIVE)
-- ============================================================================

local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local CoreGui = game:GetService("CoreGui")

local LocalPlayer = Players.LocalPlayer
local PlaceId = game.PlaceId

local CONFIG = {
    Canal = "sae-huevos-privado-94821", -- Debe coincidir exactamente con index.html
    TiempoEscaneo = 1.2,                -- Escaneo ultrarrápido con detección instantánea
    IntervaloSyncSegundos = 0.8,        -- Velocidad de lectura de órdenes desde la web
    MaxHistorial = 150,                 -- Servidores recordados antes de limpiar
    MaxPaginasAPI = 4,                  -- Páginas máximas al renovar lista de servidores
    CacheServidoresSegundos = 90        -- Duración de la caché local de servidores
}

local URL_DATOS = "https://ntfy.sh/" .. CONFIG.Canal
local URL_CONTROL = "https://ntfy.sh/" .. CONFIG.Canal .. "-ctrl"

local ARCHIVO_SCRIPT = "sae_bot_ultra.lua"
local ARCHIVO_HISTORIAL = "sae_visitados.json"
local ARCHIVO_SERVIDORES = "sae_servers_cache.json"
local ARCHIVO_ESTADO = "sae_estado_local.json"
local ARCHIVO_STATS = "sae_stats.json"

local saltando = false
local conectadoConWeb = false
local ultimaSyncOk = 0

-- ============================================================================
-- 1. OPTIMIZACIÓN EXTREMA DE RENDIMIENTO Y PANTALLA BLANCA
-- ============================================================================
pcall(function()
    RunService:Set3dRenderingEnabled(false)
end)

pcall(function()
    settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
    Lighting.GlobalShadows = false
    Lighting.FogEnd = 0
end)

local uiLabels = {}
do
    local gui = Instance.new("ScreenGui")
    gui.Name = "SAE_UltraWhiteHUD"
    gui.IgnoreGuiInset = true
    gui.ResetOnSpawn = false
    gui.DisplayOrder = 2147483647

    local fondo = Instance.new("Frame")
    fondo.Size = UDim2.fromScale(1, 1)
    fondo.Position = UDim2.fromScale(0, 0)
    fondo.BackgroundColor3 = Color3.fromRGB(255, 255, 255)
    fondo.BorderSizePixel = 0
    fondo.Parent = gui

    local contenedor = Instance.new("Frame")
    contenedor.Size = UDim2.new(1, -60, 0, 170)
    contenedor.Position = UDim2.new(0, 30, 0.5, -85)
    contenedor.BackgroundTransparency = 1
    contenedor.Parent = fondo

    local layout = Instance.new("UIListLayout")
    layout.HorizontalAlignment = Enum.HorizontalAlignment.Center
    layout.VerticalAlignment = Enum.VerticalAlignment.Center
    layout.Padding = UDim.new(0, 8)
    layout.Parent = contenedor

    local function crearLinea(tamano, color, textoInicial)
        local lbl = Instance.new("TextLabel")
        lbl.Size = UDim2.new(1, 0, 0, tamano + 8)
        lbl.BackgroundTransparency = 1
        lbl.TextColor3 = color
        lbl.Font = Enum.Font.Code
        lbl.TextSize = tamano
        lbl.TextWrapped = true
        lbl.Text = textoInicial
        lbl.Parent = contenedor
        return lbl
    end

    uiLabels.titulo = crearLinea(18, Color3.fromRGB(20, 20, 20), "SAE ULTRA BOT | CONECTANDO CON INDEX.HTML...")
    uiLabels.estado = crearLinea(15, Color3.fromRGB(16, 140, 95), "Estado: Inicializando conexión rápida...")
    uiLabels.objetivo = crearLinea(14, Color3.fromRGB(70, 70, 85), "Objetivo: Cargando filtros...")
    uiLabels.metricas = crearLinea(13, Color3.fromRGB(120, 120, 130), "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: 0")

    local okCore = pcall(function()
        gui.Parent = CoreGui
    end)
    if not okCore and LocalPlayer then
        gui.Parent = LocalPlayer:WaitForChild("PlayerGui")
    end
end

local function actualizarHUD(estado, objetivo, metricas)
    if estado and uiLabels.estado then uiLabels.estado.Text = estado end
    if objetivo and uiLabels.objetivo then uiLabels.objetivo.Text = objetivo end
    if metricas and uiLabels.metricas then uiLabels.metricas.Text = metricas end
end

-- ============================================================================
-- 2. UTILIDADES DE ARCHIVOS LOCALES Y RED DE BAJA LATENCIA
-- ============================================================================
if writefile and _G.__SAE_CODIGO then
    pcall(writefile, ARCHIVO_SCRIPT, _G.__SAE_CODIGO)
end

local function leerJsonLocal(archivo, defecto)
    if readfile and isfile and isfile(archivo) then
        local ok, contenido = pcall(readfile, archivo)
        if ok and contenido and contenido ~= "" then
            local okJson, tabla = pcall(function()
                return HttpService:JSONDecode(contenido)
            end)
            if okJson and type(tabla) == "table" then
                return tabla
            end
        end
    end
    return defecto
end

local function guardarJsonLocal(archivo, tabla)
    if writefile then
        pcall(function()
            writefile(archivo, HttpService:JSONEncode(tabla))
        end)
    end
end

local stats = leerJsonLocal(ARCHIVO_STATS, {
    botId = "bot-" .. tostring(math.random(1000, 9999)),
    escaneados = 0,
    encontrados = 0,
    inicioTs = os.time()
})
if not stats.botId then
    stats.botId = "bot-" .. tostring(math.random(1000, 9999))
end

local estadoGuardado = leerJsonLocal(ARCHIVO_ESTADO, {
    action = "start",
    mundo = "Mundo 1",
    zona = "Angels & Demons",
    pet = "ALL",
    keywords = { "pegasus", "skeleton horse", "archangel", "world burner" },
    minPrice = 0,
    forceRefreshServers = false
})

local fnRequest = request or http_request or (syn and syn.request) or (fluxus and fluxus.request)

local function hacerPeticion(opciones)
    if fnRequest then
        return pcall(fnRequest, opciones)
    end
    return false, "Sin funcion HTTP"
end

local function urlSinCache(url)
    local sep = string.find(url, "?", 1, true) and "&" or "?"
    return url .. sep .. "_t=" .. tostring(os.time()) .. tostring(math.floor(os.clock() * 1000)) .. tostring(math.random(10, 99))
end

local function obtenerTextoHttp(url, evitarCache)
    local destino = evitarCache and urlSinCache(url) or url

    local okReq, resReq = hacerPeticion({
        Url = destino,
        Method = "GET",
        Headers = {
            ["Cache-Control"] = "no-cache, no-store",
            ["Pragma"] = "no-cache",
            ["Connection"] = "keep-alive"
        }
    })
    if okReq and type(resReq) == "table" and resReq.StatusCode == 200 and resReq.Body then
        return resReq.Body
    end

    local okGet, resGet = pcall(function()
        return game:HttpGet(destino)
    end)
    if okGet and resGet then
        return resGet
    end

    return nil
end

local function enviarJsonAsync(url, datosTabla, callback)
    task.spawn(function()
        local payload = HttpService:JSONEncode(datosTabla)
        local ok, res = hacerPeticion({
            Url = url,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "text/plain; charset=utf-8",
                ["Connection"] = "keep-alive"
            },
            Body = payload
        })

        local exito = ok and (type(res) ~= "table" or res.StatusCode == 200)
        if not exito then
            exito = pcall(function()
                HttpService:PostAsync(url, payload, Enum.HttpContentType.TextPlain)
            end)
        end

        if callback then
            callback(exito)
        end
    end)
end

-- ============================================================================
-- 3. SINCRONIZACIÓN RÁPIDA CON INDEX.HTML
-- ============================================================================
local function notificarPresenciaWeb(evento)
    enviarJsonAsync(URL_DATOS, {
        type = evento or "bot_connect",
        botId = stats.botId,
        jobId = game.JobId,
        placeId = PlaceId,
        escaneados = stats.escaneados,
        hora = os.date("%H:%M:%S")
    }, function(exito)
        if exito then
            conectadoConWeb = true
            ultimaSyncOk = os.clock()
            if uiLabels.titulo then
                uiLabels.titulo.Text = "SAE ULTRA BOT [" .. stats.botId .. "] | CONECTADO EN VIVO -> INICIAR"
            end
        end
    end)
end

local function sincronizarOrdenWeb()
    -- Solo lee los últimos 2 minutos del canal de control (~200 bytes = respuesta inmediata)
    local cuerpo = obtenerTextoHttp(URL_CONTROL .. "/json?poll=1&since=2m", true)
    if not cuerpo or cuerpo == "" then
        return estadoGuardado
    end

    conectadoConWeb = true
    ultimaSyncOk = os.clock()
    if uiLabels.titulo then
        uiLabels.titulo.Text = "SAE ULTRA BOT [" .. stats.botId .. "] | CONECTADO EN VIVO -> INICIAR"
    end

    local huboCambio = false
    for linea in string.gmatch(cuerpo, "[^\r\n]+") do
        local ok, dato = pcall(function()
            return HttpService:JSONDecode(linea)
        end)
        if ok and type(dato) == "table" and dato.event == "message" and dato.message then
            local okMsg, cmd = pcall(function()
                return HttpService:JSONDecode(dato.message)
            end)
            if okMsg and type(cmd) == "table" and cmd.action then
                estadoGuardado.action = string.lower(tostring(cmd.action))
                if cmd.mundo then estadoGuardado.mundo = tostring(cmd.mundo) end
                if cmd.zona then estadoGuardado.zona = tostring(cmd.zona) end
                if cmd.pet then estadoGuardado.pet = tostring(cmd.pet) end
                if tonumber(cmd.minPrice) then estadoGuardado.minPrice = tonumber(cmd.minPrice) end
                if type(cmd.keywords) == "table" and #cmd.keywords > 0 then
                    estadoGuardado.keywords = cmd.keywords
                end
                if cmd.refreshServers then
                    guardarJsonLocal(ARCHIVO_SERVIDORES, { timestamp = 0, lista = {} })
                end
                huboCambio = true
            else
                local simple = string.lower(tostring(dato.message)):gsub("%s+", "")
                if simple == "start" or simple == "stop" then
                    estadoGuardado.action = simple
                    huboCambio = true
                end
            end
        end
    end

    if huboCambio then
        guardarJsonLocal(ARCHIVO_ESTADO, estadoGuardado)
    end

    return estadoGuardado
end

-- ============================================================================
-- 4. EXTRACCIÓN DE PRECIOS Y ESCANEO DE HUEVOS/PETS
-- ============================================================================
local MULTIPLICADORES = {
    k = 1e3,
    m = 1e6,
    b = 1e9,
    t = 1e12,
    qa = 1e15,
    qi = 1e18,
    sx = 1e21,
    sp = 1e24
}

local function textoANumero(texto)
    local limpio = string.lower(tostring(texto)):gsub(",", ""):gsub("%$", ""):gsub("%s+", "")
    local numStr, sufijo = string.match(limpio, "(%d+%.?%d*)([a-z]*)")
    local base = tonumber(numStr)
    if not base then return 0 end
    return base * (MULTIPLICADORES[sufijo] or 1)
end

local function formatearNumeroPrecio(val)
    local num = tonumber(val)
    if not num then return tostring(val) end
    if num >= 1e15 then
        return (string.format("$%.2fQa", num / 1e15):gsub("%.00Qa", "Qa"))
    elseif num >= 1e12 then
        return (string.format("$%.2fT", num / 1e12):gsub("%.00T", "T"))
    elseif num >= 1e9 then
        return (string.format("$%.2fB", num / 1e9):gsub("%.00B", "B"))
    elseif num >= 1e6 then
        return (string.format("$%.2fM", num / 1e6):gsub("%.00M", "M"))
    elseif num >= 1e3 then
        return (string.format("$%.1fK", num / 1e3):gsub("%.0K", "K"))
    else
        return "$" .. tostring(math.floor(num))
    end
end

local function esNombreDePrecio(nombre)
    local n = string.lower(tostring(nombre))
    if string.find(n, "sec", 1, true) or string.find(n, "mps", 1, true) or string.find(n, "income", 1, true) then
        return false
    end
    return string.find(n, "price", 1, true)
        or string.find(n, "cost", 1, true)
        or string.find(n, "value", 1, true)
        or string.find(n, "worth", 1, true)
        or string.find(n, "precio", 1, true)
        or string.find(n, "cash", 1, true)
        or string.find(n, "money", 1, true)
end

local function extraerTextoPrecio(texto)
    local limpio = tostring(texto):gsub("\n", " "):gsub("%s+", " "):match("^%s*(.-)%s*$")
    local lower = string.lower(limpio)

    if string.find(lower, "/s", 1, true) or string.find(lower, "per sec", 1, true) then
        return nil
    end

    local conDolar = string.match(limpio, "(%$%s*[%d%.,]+%s*[a-zA-Z]*)")
    if conDolar then
        local limpioPrecio = conDolar:gsub("%s+", "")
        return limpioPrecio, textoANumero(limpioPrecio)
    end

    local soloNumero = string.match(limpio, "^([%d%.,]+%s*[kKmMbBtTqQaAiIxXpP]+)$")
    if soloNumero then
        local limpioPrecio = "$" .. soloNumero:gsub("%s+", "")
        return limpioPrecio, textoANumero(limpioPrecio)
    end

    return nil
end

local function obtenerPrecioDelHuevo(obj)
    local gui = obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui")
    local modelo = obj:FindFirstAncestorOfClass("Model")
    if modelo == workspace then modelo = nil end

    if gui then
        for _, desc in ipairs(gui:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Text ~= "" then
                local precioTxt, precioNum = extraerTextoPrecio(desc.Text)
                if precioTxt then return precioTxt, precioNum end
            end
        end
    end

    local objetivos = {}
    if modelo then
        table.insert(objetivos, modelo)
        for _, desc in ipairs(modelo:GetDescendants()) do
            if desc:IsA("BasePart") or desc:IsA("ValueBase") then
                table.insert(objetivos, desc)
            end
        end
    else
        table.insert(objetivos, obj)
    end

    for _, inst in ipairs(objetivos) do
        if inst:IsA("ValueBase") and esNombreDePrecio(inst.Name) then
            local num = tonumber(inst.Value) or textoANumero(inst.Value)
            return formatearNumeroPrecio(inst.Value), num
        end
        for attr, val in pairs(inst:GetAttributes()) do
            if esNombreDePrecio(attr) and val ~= nil then
                local num = tonumber(val) or textoANumero(val)
                return formatearNumeroPrecio(val), num
            end
        end
    end

    if modelo then
        for _, desc in ipairs(modelo:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Text ~= "" then
                local precioTxt, precioNum = extraerTextoPrecio(desc.Text)
                if precioTxt then return precioTxt, precioNum end
            end
        end
    end

    return "No visible", 0
end

local function coincidenciaKeyword(dato, keywords)
    local texto = string.lower(tostring(dato))
    for _, palabra in ipairs(keywords) do
        local p = string.lower(tostring(palabra))
        if p ~= "" and string.find(texto, p, 1, true) then
            return palabra
        end
    end
    return nil
end

local function esDeJugador(obj)
    local actual = obj
    while actual and actual ~= workspace do
        if actual:IsA("Model") and Players:GetPlayerFromCharacter(actual) then
            return true
        end
        actual = actual.Parent
    end
    return false
end

local function inspeccionarInstancia(obj, keywords, minPrice)
    if esDeJugador(obj) then return nil end

    local petDetectada = nil
    local nombreVisible = nil

    if obj:IsA("TextLabel") and obj.Text ~= "" then
        petDetectada = coincidenciaKeyword(obj.Text, keywords)
        if petDetectada then
            nombreVisible = obj.Text:gsub("\n", " "):match("^%s*(.-)%s*$")
        end
    elseif obj:IsA("ValueBase") then
        petDetectada = coincidenciaKeyword(obj.Value, keywords)
        if petDetectada then
            nombreVisible = tostring(obj.Value)
        end
    elseif obj:IsA("Model") or obj:IsA("BasePart") then
        petDetectada = coincidenciaKeyword(obj.Name, keywords)
        if petDetectada then
            nombreVisible = obj.Name
        else
            for _, val in pairs(obj:GetAttributes()) do
                petDetectada = coincidenciaKeyword(val, keywords)
                if petDetectada then
                    nombreVisible = tostring(val)
                    break
                end
            end
        end
    end

    if not petDetectada then return nil end

    local precioTxt, precioNum = obtenerPrecioDelHuevo(obj)
    if (minPrice or 0) > 0 and precioNum > 0 and precioNum < minPrice then
        return nil
    end

    local contenedor = obj:FindFirstAncestorOfClass("Model")
        or obj:FindFirstAncestorWhichIsA("BillboardGui")
        or obj

    return {
        claveUnica = tostring(contenedor:GetDebugId()) .. "_" .. string.lower(petDetectada),
        pet = nombreVisible or petDetectada,
        precio = precioTxt,
        precioNum = precioNum,
        detalle = "Ruta: " .. contenedor:GetFullName()
    }
end

local function escanearMapaUltraRapido(orden)
    local encontrados = {}
    local yaRegistrados = {}

    local function evaluar(obj)
        local hallazgo = inspeccionarInstancia(obj, orden.keywords, orden.minPrice)
        if hallazgo and not yaRegistrados[hallazgo.claveUnica] then
            yaRegistrados[hallazgo.claveUnica] = true
            table.insert(encontrados, {
                pet = hallazgo.pet,
                precio = hallazgo.precio,
                precioNum = hallazgo.precioNum,
                detalle = hallazgo.detalle
            })
        end
    end

    for _, obj in ipairs(workspace:GetDescendants()) do
        evaluar(obj)
    end

    if #encontrados == 0 then
        local conexion = workspace.DescendantAdded:Connect(evaluar)
        local inicio = os.clock()
        while (os.clock() - inicio) < CONFIG.TiempoEscaneo and #encontrados == 0 do
            task.wait(0.1)
        end
        conexion:Disconnect()
    end

    return encontrados
end

-- ============================================================================
-- 5. SERVER HOPPER CON CACHÉ LOCAL DE ALTA VELOCIDAD
-- ============================================================================
local visitados = leerJsonLocal(ARCHIVO_HISTORIAL, {})
visitados[game.JobId] = true
guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)

local function limpiarHistorial()
    local total = 0
    for _ in pairs(visitados) do
        total += 1
    end
    if total > CONFIG.MaxHistorial then
        visitados = { [game.JobId] = true }
        guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)
    end
end

local function obtenerSiguienteServidorRapido()
    local ahora = os.time()
    local cache = leerJsonLocal(ARCHIVO_SERVIDORES, { timestamp = 0, lista = {} })

    local disponibles = {}
    if (ahora - (cache.timestamp or 0)) < CONFIG.CacheServidoresSegundos and type(cache.lista) == "table" then
        for _, id in ipairs(cache.lista) do
            if id ~= game.JobId and not visitados[id] then
                table.insert(disponibles, id)
            end
        end
    end

    if #disponibles > 0 then
        local idx = math.random(1, #disponibles)
        local elegido = table.remove(disponibles, idx)
        guardarJsonLocal(ARCHIVO_SERVIDORES, { timestamp = cache.timestamp, lista = disponibles })
        return elegido, #disponibles
    end

    local nuevos = {}
    local cursor = nil

    for _ = 1, CONFIG.MaxPaginasAPI do
        local url = "https://games.roblox.com/v1/games/" .. PlaceId .. "/servers/Public?sortOrder=Desc&limit=100"
        if cursor then
            url = url .. "&cursor=" .. HttpService:UrlEncode(cursor)
        end

        local cuerpo = obtenerTextoHttp(url, false)
        if not cuerpo then
            task.wait(1.2)
        else
            local okDecode, datos = pcall(function()
                return HttpService:JSONDecode(cuerpo)
            end)

            if okDecode and type(datos) == "table" and type(datos.data) == "table" then
                for _, srv in ipairs(datos.data) do
                    local jugando = tonumber(srv.playing) or 0
                    local maximo = tonumber(srv.maxPlayers) or 0
                    if type(srv) == "table"
                        and srv.id
                        and srv.id ~= game.JobId
                        and not visitados[srv.id]
                        and jugando >= 1
                        and jugando <= (maximo - 2) then
                        table.insert(nuevos, srv.id)
                    end
                end

                if #nuevos >= 20 or not datos.nextPageCursor then
                    break
                end
                cursor = datos.nextPageCursor
            else
                break
            end
        end
    end

    if #nuevos > 0 then
        local idx = math.random(1, #nuevos)
        local elegido = table.remove(nuevos, idx)
        guardarJsonLocal(ARCHIVO_SERVIDORES, { timestamp = os.time(), lista = nuevos })
        return elegido, #nuevos
    end

    return nil, 0
end

local function prepararReejecucion()
    local queueTeleport = queue_on_teleport or (syn and syn.queue_on_teleport) or (fluxus and fluxus.queue_on_teleport)
    if not queueTeleport then return end

    if readfile and isfile and isfile(ARCHIVO_SCRIPT) then
        pcall(queueTeleport, 'loadstring(readfile("' .. ARCHIVO_SCRIPT .. '"))()')
    elseif _G.__SAE_CODIGO then
        pcall(queueTeleport, 'loadstring([===[' .. _G.__SAE_CODIGO .. ']===])()')
    end
end

local function serverHopUltraRapido(textoObjetivo)
    if saltando then return end
    saltando = true

    limpiarHistorial()
    local elegido, restantesCache = obtenerSiguienteServidorRapido()

    if not elegido then
        visitados = { [game.JobId] = true }
        guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)
        elegido, restantesCache = obtenerSiguienteServidorRapido()
    end

    prepararReejecucion()

    if elegido then
        visitados[elegido] = true
        guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)

        actualizarHUD(
            "Estado: INICIAR -> Saltando a " .. string.sub(elegido, 1, 8) .. "...",
            "Objetivo: " .. textoObjetivo,
            "Server actual: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. stats.escaneados .. " | Cola caché: " .. restantesCache
        )

        local okTp = pcall(function()
            TeleportService:TeleportToPlaceInstance(PlaceId, elegido, LocalPlayer)
        end)

        if not okTp then
            saltando = false
            task.wait(0.35)
            serverHopUltraRapido(textoObjetivo)
            return
        end
    else
        actualizarHUD(
            "Estado: INICIAR -> Saltando a servidor aleatorio...",
            "Objetivo: " .. textoObjetivo,
            nil
        )
        pcall(function()
            TeleportService:Teleport(PlaceId, LocalPlayer)
        end)
    end

    -- Watchdog de 5 segundos por si el servidor destino se llena durante la conexión
    task.delay(5, function()
        if saltando then
            saltando = false
            serverHopUltraRapido(textoObjetivo)
        end
    end)
end

TeleportService.TeleportInitFailed:Connect(function(jugador)
    if jugador == LocalPlayer then
        saltando = false
        task.wait(0.3)
        if estadoGuardado.action == "start" then
            serverHopUltraRapido(estadoGuardado.zona .. " > " .. estadoGuardado.pet)
        end
    end
end)

-- ============================================================================
-- 6. BUCLE PRINCIPAL DE ALTA VELOCIDAD
-- ============================================================================
if not game:IsLoaded() then
    game.Loaded:Wait()
end

-- Handshake inmediato al entrar al servidor
notificarPresenciaWeb("bot_connect")

while true do
    local orden = sincronizarOrdenWeb()
    local nombrePet = orden.pet == "ALL" and ("Todas (" .. #orden.keywords .. ")") or orden.pet
    local etiquetaObjetivo = orden.mundo .. " > " .. orden.zona .. " > " .. nombrePet

    if orden.action == "start" then
        stats.escaneados = (stats.escaneados or 0) + 1
        guardarJsonLocal(ARCHIVO_STATS, stats)

        actualizarHUD(
            "Estado: INICIAR -> Escaneando mapa...",
            "Objetivo: " .. etiquetaObjetivo,
            "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. stats.escaneados .. " | Hallazgos: " .. (stats.encontrados or 0)
        )

        local resultados = escanearMapaUltraRapido(orden)

        if #resultados > 0 then
            stats.encontrados = (stats.encontrados or 0) + #resultados
            guardarJsonLocal(ARCHIVO_STATS, stats)

            actualizarHUD(
                "Estado: ¡HUEVO ENCONTRADO (" .. resultados[1].precio .. ")! Enviando...",
                "Objetivo: " .. etiquetaObjetivo,
                "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. stats.escaneados .. " | Hallazgos: " .. stats.encontrados
            )

            enviarJsonAsync(URL_DATOS, {
                type = "hallazgo",
                botId = stats.botId,
                jobId = game.JobId,
                placeId = PlaceId,
                mundo = orden.mundo,
                zona = orden.zona,
                hora = os.date("%H:%M:%S"),
                escaneados = stats.escaneados,
                hallazgos = resultados
            })
        else
            -- Reporte ligero de avance para actualizar contador en vivo en index.html
            notificarPresenciaWeb("bot_heartbeat")
        end

        if estadoGuardado.action == "start" then
            serverHopUltraRapido(etiquetaObjetivo)
            break
        end
    else
        actualizarHUD(
            "Estado: DETENIDO (Pulsa INICIAR en index.html)",
            "Objetivo listo: " .. etiquetaObjetivo,
            "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. (stats.escaneados or 0)
        )
    end

    task.wait(CONFIG.IntervaloSyncSegundos)
end
]===]

_G.__SAE_CODIGO = codigo
loadstring(codigo)()
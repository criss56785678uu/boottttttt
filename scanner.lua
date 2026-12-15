-- ============================================================================
-- SAE ULTRA-FAST SCANNER v8 (PUENTE LOCAL EMULADOR 10.0.2.2 + CLOUD FALLBACK)
-- ============================================================================

local envGlobal = (type(getgenv) == "function" and getgenv()) or _G
if type(envGlobal.SAE_DETENER_INSTANCIA) == "function" then
    pcall(envGlobal.SAE_DETENER_INSTANCIA)
    task.wait(0.15)
end

local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local CONFIG = {
    Canal = "sae-huevos-privado-94821",
    UrlScript = "https://raw.githubusercontent.com/criss56785678uu/boottttttt/main/scanner.lua",
    -- Direcciones locales del Puente Administrador Windows (10.0.2.2 = PC host desde emulador Android)
    PuentesLocales = {
        "http://10.0.2.2:8765",
        "http://127.0.0.1:8765"
    },
    TiempoEsperaSpawn = 0.7,
    IntervaloSyncLocal = 0.8,
    IntervaloSyncCloud = 2.0,
    IntervaloHeartbeatSeg = 8,
    ExpiracionServidorSeg = 600,
    MaxPaginasAPI = 4,
    CacheServidoresSeg = 120
}

local URL_DATOS_CLOUD = "https://ntfy.sh/" .. CONFIG.Canal
local URL_CONTROL_CLOUD = "https://ntfy.sh/" .. CONFIG.Canal .. "-ctrl"

local ARCHIVO_HISTORIAL = "sae_visitados_v8.json"
local ARCHIVO_SERVIDORES = "sae_servers_cache_v8.json"
local ARCHIVO_ESTADO = "sae_estado_local_v8.json"
local ARCHIVO_STATS = "sae_stats_v8.json"

local PlaceId = game.PlaceId
local saltando = false
local ejecucionActiva = true
local render3DActivo = false
local idsOrdenesVistas = {}
local listaOrdenesVistas = {}
local metodoHttpDetectado = "Ninguno"
local bridgeLocalUrl = nil
local ultimoCmdSeqBridge = 0
local conexionesActivas = {}

math.randomseed(os.time() + math.floor(os.clock() * 10000))

local function registrarConexion(conn)
    if conn then
        table.insert(conexionesActivas, conn)
    end
    return conn
end

envGlobal.SAE_DETENER_INSTANCIA = function()
    ejecucionActiva = false
    for _, conn in ipairs(conexionesActivas) do
        pcall(function() conn:Disconnect() end)
    end
    conexionesActivas = {}
end

-- ============================================================================
-- 1. CONTROL 3D
-- ============================================================================
local function aplicarEstado3D(activo)
    render3DActivo = activo
    pcall(function() RunService:Set3dRenderingEnabled(activo) end)
    if type(set3drendering) == "function" then
        pcall(set3drendering, activo)
    end
    if not activo then
        pcall(function()
            settings().Rendering.QualityLevel = Enum.QualityLevel.Level01
            Lighting.GlobalShadows = false
        end)
    end
end

aplicarEstado3D(false)

-- ============================================================================
-- 2. MINI-HUD FLOTANTE EN PLAYERGUI
-- ============================================================================
local uiLabels = {}

local function crearMiniHUD()
    task.spawn(function()
        local plr = Players.LocalPlayer or Players.PlayerAdded:Wait()
        local pg = plr:WaitForChild("PlayerGui", 15)
        if not pg or not ejecucionActiva then return end

        local viejo = pg:FindFirstChild("SAE_MiniHUD")
        if viejo then pcall(function() viejo:Destroy() end) end

        local gui = Instance.new("ScreenGui")
        gui.Name = "SAE_MiniHUD"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = false
        gui.DisplayOrder = 1

        local panel = Instance.new("Frame")
        panel.Name = "Panel"
        panel.Size = UDim2.new(0, 365, 0, 84)
        panel.Position = UDim2.new(0.5, -182, 0, 4)
        panel.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
        panel.BackgroundTransparency = 0.06
        panel.BorderSizePixel = 0
        panel.Active = true
        panel.Parent = gui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = panel

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(59, 130, 246)
        stroke.Thickness = 1.3
        stroke.Parent = panel

        local topBar = Instance.new("Frame")
        topBar.Size = UDim2.new(1, 0, 0, 22)
        topBar.BackgroundColor3 = Color3.fromRGB(22, 32, 56)
        topBar.BorderSizePixel = 0
        topBar.Parent = panel

        local topCorner = Instance.new("UICorner")
        topCorner.CornerRadius = UDim.new(0, 10)
        topCorner.Parent = topBar

        local titulo = Instance.new("TextLabel")
        titulo.Size = UDim2.new(1, -105, 1, 0)
        titulo.Position = UDim2.new(0, 10, 0, 0)
        titulo.BackgroundTransparency = 1
        titulo.TextXAlignment = Enum.TextXAlignment.Left
        titulo.Font = Enum.Font.Code
        titulo.TextSize = 11
        titulo.TextColor3 = Color3.fromRGB(147, 197, 253)
        titulo.Text = "SAE BOT v8 | CONECTANDO..."
        titulo.Parent = topBar
        uiLabels.titulo = titulo

        local btn3D = Instance.new("TextButton")
        btn3D.Size = UDim2.new(0, 60, 0, 16)
        btn3D.Position = UDim2.new(1, -90, 0.5, -8)
        btn3D.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
        btn3D.TextColor3 = Color3.fromRGB(252, 211, 77)
        btn3D.Font = Enum.Font.Code
        btn3D.TextSize = 10
        btn3D.Text = "3D: OFF"
        btn3D.BorderSizePixel = 0
        btn3D.Parent = topBar

        local btn3DCorner = Instance.new("UICorner")
        btn3DCorner.CornerRadius = UDim.new(0, 5)
        btn3DCorner.Parent = btn3D

        btn3D.MouseButton1Click:Connect(function()
            aplicarEstado3D(not render3DActivo)
            btn3D.Text = render3DActivo and "3D: ON" or "3D: OFF"
            btn3D.TextColor3 = render3DActivo and Color3.fromRGB(110, 231, 183) or Color3.fromRGB(252, 211, 77)
        end)

        local minimizado = false
        local btnMin = Instance.new("TextButton")
        btnMin.Size = UDim2.new(0, 20, 0, 16)
        btnMin.Position = UDim2.new(1, -26, 0.5, -8)
        btnMin.BackgroundColor3 = Color3.fromRGB(30, 41, 59)
        btnMin.TextColor3 = Color3.fromRGB(248, 250, 252)
        btnMin.Font = Enum.Font.Code
        btnMin.TextSize = 12
        btnMin.Text = "-"
        btnMin.BorderSizePixel = 0
        btnMin.Parent = topBar

        local btnMinCorner = Instance.new("UICorner")
        btnMinCorner.CornerRadius = UDim.new(0, 5)
        btnMinCorner.Parent = btnMin

        local body = Instance.new("Frame")
        body.Size = UDim2.new(1, -16, 1, -26)
        body.Position = UDim2.new(0, 8, 0, 24)
        body.BackgroundTransparency = 1
        body.Parent = panel

        local function crearLinea(posY, color, texto)
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1, 0, 0, 16)
            lbl.Position = UDim2.new(0, 0, 0, posY)
            lbl.BackgroundTransparency = 1
            lbl.TextXAlignment = Enum.TextXAlignment.Left
            lbl.TextTruncate = Enum.TextTruncate.AtEnd
            lbl.Font = Enum.Font.Code
            lbl.TextSize = 11
            lbl.TextColor3 = color
            lbl.Text = texto
            lbl.Parent = body
            return lbl
        end

        uiLabels.estado = crearLinea(0, Color3.fromRGB(110, 231, 183), "Estado: Sincronizando...")
        uiLabels.objetivo = crearLinea(17, Color3.fromRGB(226, 232, 240), "Objetivo: Mundo 1 - Angels & Demons")
        uiLabels.metricas = crearLinea(34, Color3.fromRGB(148, 163, 184), "Server: " .. string.sub(game.JobId, 1, 8))

        btnMin.MouseButton1Click:Connect(function()
            minimizado = not minimizado
            body.Visible = not minimizado
            panel.Size = minimizado and UDim2.new(0, 365, 0, 22) or UDim2.new(0, 365, 0, 84)
            btnMin.Text = minimizado and "+" or "-"
        end)

        local arrastrando = false
        local inicioDrag, posInicial
        topBar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                arrastrando = true
                inicioDrag = input.Position
                posInicial = panel.Position
            end
        end)
        registrarConexion(UserInputService.InputChanged:Connect(function(input)
            if arrastrando and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - inicioDrag
                panel.Position = UDim2.new(posInicial.X.Scale, posInicial.X.Offset + delta.X, posInicial.Y.Scale, posInicial.Y.Offset + delta.Y)
            end
        end))
        registrarConexion(UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                arrastrando = false
            end
        end))

        gui.Parent = pg
    end)
end

crearMiniHUD()

local function actualizarHUD(estado, objetivo, metricas)
    if estado and uiLabels.estado then uiLabels.estado.Text = estado end
    if objetivo and uiLabels.objetivo then uiLabels.objetivo.Text = objetivo end
    if metricas and uiLabels.metricas then uiLabels.metricas.Text = metricas end
end

-- ============================================================================
-- 3. PERSISTENCIA EN TELEPORT
-- ============================================================================
local function leerJsonLocal(archivo, defecto)
    if type(readfile) == "function" and type(isfile) == "function" and isfile(archivo) then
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
    if type(writefile) == "function" then
        pcall(function()
            writefile(archivo, HttpService:JSONEncode(tabla))
        end)
    end
end

local bootPrevio = nil
if type(envGlobal.SAE_BOOT_JSON) == "string" and envGlobal.SAE_BOOT_JSON ~= "" then
    local okB, parsedB = pcall(function()
        return HttpService:JSONDecode(envGlobal.SAE_BOOT_JSON)
    end)
    if okB and type(parsedB) == "table" then
        bootPrevio = parsedB
    end
end

local localPlrInit = Players.LocalPlayer
local sufijoCuenta = localPlrInit and tostring(math.abs(localPlrInit.UserId) % 10000) or tostring(math.random(1000, 9999))

local stats = leerJsonLocal(ARCHIVO_STATS, {
    botId = (bootPrevio and bootPrevio.botId) or ("bot-" .. sufijoCuenta .. "-" .. tostring(math.random(10, 99))),
    escaneados = (bootPrevio and tonumber(bootPrevio.escaneados)) or 0,
    encontrados = (bootPrevio and tonumber(bootPrevio.encontrados)) or 0
})
if bootPrevio then
    if bootPrevio.botId then stats.botId = bootPrevio.botId end
    stats.escaneados = math.max(stats.escaneados or 0, tonumber(bootPrevio.escaneados) or 0)
    stats.encontrados = math.max(stats.encontrados or 0, tonumber(bootPrevio.encontrados) or 0)
    if bootPrevio.bridgeLocalUrl then bridgeLocalUrl = bootPrevio.bridgeLocalUrl end
end

local estadoActual = leerJsonLocal(ARCHIVO_ESTADO, {
    action = (bootPrevio and bootPrevio.action) or "start",
    mundo = (bootPrevio and bootPrevio.mundo) or "Mundo 1",
    zona = (bootPrevio and bootPrevio.zona) or "Angels & Demons",
    pet = (bootPrevio and bootPrevio.pet) or "ALL",
    keywords = (bootPrevio and bootPrevio.keywords) or { "pegasus", "skeleton horse", "archangel", "world burner" },
    minPrice = (bootPrevio and tonumber(bootPrevio.minPrice)) or 0,
    ultimoTsControl = 0,
    idsVistos = {}
})
estadoActual.action = estadoActual.action or "start"
estadoActual.ultimoTsControl = tonumber(estadoActual.ultimoTsControl) or 0

if type(estadoActual.idsVistos) == "table" then
    for _, id in ipairs(estadoActual.idsVistos) do
        idsOrdenesVistas[tostring(id)] = true
        table.insert(listaOrdenesVistas, tostring(id))
    end
end

local function registrarOrdenVista(msgId)
    idsOrdenesVistas[msgId] = true
    table.insert(listaOrdenesVistas, msgId)
    while #listaOrdenesVistas > 40 do
        local viejo = table.remove(listaOrdenesVistas, 1)
        if viejo then
            idsOrdenesVistas[viejo] = nil
        end
    end
    estadoActual.idsVistos = listaOrdenesVistas
end

local function asegurarAutoEjecucion()
    local bootJson = HttpService:JSONEncode({
        botId = stats.botId,
        escaneados = stats.escaneados or 0,
        encontrados = stats.encontrados or 0,
        bridgeLocalUrl = bridgeLocalUrl,
        action = estadoActual.action or "start",
        mundo = estadoActual.mundo,
        zona = estadoActual.zona,
        pet = estadoActual.pet,
        keywords = estadoActual.keywords,
        minPrice = estadoActual.minPrice
    })

    local loaderCode = string.format(
        '((type(getgenv)=="function" and getgenv()) or _G).SAE_BOOT_JSON=%q;pcall(function() loadstring(game:HttpGet(%q .. "?t=" .. tostring(os.time())))() end)',
        bootJson,
        CONFIG.UrlScript
    )

    if type(writefile) == "function" then
        pcall(function()
            if type(isfolder) == "function" and not isfolder("autoexec") and type(makefolder) == "function" then
                makefolder("autoexec")
            end
            writefile("autoexec/sae_autoboot.lua", loaderCode)
        end)
    end

    local queueTeleport = queue_on_teleport
        or (type(syn) == "table" and syn.queue_on_teleport)
        or (type(fluxus) == "table" and fluxus.queue_on_teleport)

    if type(queueTeleport) == "function" then
        pcall(queueTeleport, loaderCode)
    end
end

asegurarAutoEjecucion()

-- ============================================================================
-- 4. CAPA DE RED HÍBRIDA (PUENTE LOCAL EMULADOR 10.0.2.2 + CLOUD FALLBACK)
-- ============================================================================
local listaFuncionesRequest = {}
if type(request) == "function" then table.insert(listaFuncionesRequest, request) end
if type(http_request) == "function" then table.insert(listaFuncionesRequest, http_request) end
if type(http) == "table" and type(http.request) == "function" then table.insert(listaFuncionesRequest, http.request) end
if type(syn) == "table" and type(syn.request) == "function" then table.insert(listaFuncionesRequest, syn.request) end
if type(fluxus) == "table" and type(fluxus.request) == "function" then table.insert(listaFuncionesRequest, fluxus.request) end

if #listaFuncionesRequest > 0 then
    metodoHttpDetectado = "request()"
elseif type(game.HttpGet) == "function" then
    metodoHttpDetectado = "HttpGet()"
end

local function llamarRequest(opciones)
    for _, fn in ipairs(listaFuncionesRequest) do
        local ok, res = pcall(fn, opciones)
        if ok and type(res) == "table" then
            return true, res
        end
    end
    return false, "Sin request()"
end

local function urlSinCache(url)
    local sep = string.find(url, "?", 1, true) and "&" or "?"
    return url .. sep .. "_t=" .. tostring(os.time()) .. tostring(math.random(1000, 9999))
end

local function esRespuestaExitosa(res)
    if type(res) ~= "table" then return false, 0 end
    local code = tonumber(res.StatusCode or res.status_code or res.Status) or 0
    local flagOk = (res.Success == true or res.success == true)
    if (code >= 200 and code < 300) or (flagOk and code == 0) then
        return true, (code > 0 and code or 200)
    end
    return false, code
end

local function obtenerTextoHttp(url, evitarCache)
    local destino = evitarCache and urlSinCache(url) or url

    local okReq, resReq = llamarRequest({
        Url = destino,
        Method = "GET"
    })
    if okReq and type(resReq) == "table" then
        local exito, code = esRespuestaExitosa(resReq)
        local body = resReq.Body or resReq.body
        if exito and type(body) == "string" then
            metodoHttpDetectado = "request()"
            return body, code
        end
    end

    local okGet, resGet = pcall(function()
        return game:HttpGet(destino)
    end)
    if okGet and type(resGet) == "string" then
        metodoHttpDetectado = "HttpGet()"
        return resGet, 200
    end

    return nil, 0
end

local function enviarJsonSync(url, datosTabla, maxIntentos)
    local intentos = maxIntentos or 1
    local payload = HttpService:JSONEncode(datosTabla)

    for intento = 1, intentos do
        local inicio = os.clock()
        local okReq, resReq = llamarRequest({
            Url = url,
            Method = "POST",
            Headers = {
                ["Content-Type"] = "application/json"
            },
            Body = payload
        })
        if okReq and type(resReq) == "table" then
            local exito = esRespuestaExitosa(resReq)
            if exito then
                return true, math.floor((os.clock() - inicio) * 1000)
            end
        end
        if intento < intentos then
            task.wait(0.2 * intento)
        end
    end

    return false, 0
end

local function marcarEstadoRed(conectado, latenciaMs, detalle)
    if not uiLabels.titulo then return end
    if conectado then
        local sufijo = latenciaMs and (" (" .. tostring(latenciaMs) .. "ms)") or ""
        local via = bridgeLocalUrl and "BRIDGE LOCAL" or "CLOUD"
        uiLabels.titulo.Text = "SAE [" .. stats.botId .. "] | " .. via .. sufijo
        uiLabels.titulo.TextColor3 = Color3.fromRGB(110, 231, 183)
    else
        uiLabels.titulo.Text = "SAE [" .. stats.botId .. "] | " .. (detalle or "BUSCANDO PUENTE...")
        uiLabels.titulo.TextColor3 = Color3.fromRGB(252, 211, 77)
    end
end

local function descubrirPuenteLocal()
    if bridgeLocalUrl then
        local body = obtenerTextoHttp(bridgeLocalUrl .. "/health", true)
        if body and string.find(body, '"ok":true', 1, true) then
            return bridgeLocalUrl
        end
        bridgeLocalUrl = nil
    end

    for _, base in ipairs(CONFIG.PuentesLocales) do
        local body = obtenerTextoHttp(base .. "/health", true)
        if body and string.find(body, '"ok":true', 1, true) then
            bridgeLocalUrl = base
            asegurarAutoEjecucion()
            return base
        end
    end

    return nil
end

local ejecutarAutodiagnosticoInterno

local function enviarPaqueteHibrido(datosTabla, maxIntentos)
    local intentos = maxIntentos or 2
    if bridgeLocalUrl then
        local okLocal, msLocal = enviarJsonSync(bridgeLocalUrl .. "/api/bot", datosTabla, intentos)
        if okLocal then
            marcarEstadoRed(true, msLocal)
            return true, msLocal
        end
        bridgeLocalUrl = nil
    end

    local puente = descubrirPuenteLocal()
    if puente then
        local okLocal, msLocal = enviarJsonSync(puente .. "/api/bot", datosTabla, intentos)
        if okLocal then
            marcarEstadoRed(true, msLocal)
            return true, msLocal
        end
    end

    local okCloud, msCloud = enviarJsonSync(URL_DATOS_CLOUD, datosTabla, 1)
    if okCloud then
        marcarEstadoRed(true, msCloud)
        return true, msCloud
    end

    marcarEstadoRed(false, nil, "ABRE ABRIR_INDEX_ADMIN.bat")
    return false, 0
end

local function notificarPresenciaWeb(evento, extra)
    local datos = {
        type = evento or "bot_connect",
        botId = stats.botId,
        jobId = tostring(game.JobId),
        placeId = tostring(PlaceId),
        escaneados = stats.escaneados or 0,
        encontrados = stats.encontrados or 0,
        canalBot = bridgeLocalUrl or "ntfy-cloud",
        actionActual = estadoActual.action,
        zonaActual = estadoActual.zona,
        petActual = estadoActual.pet,
        hora = os.date("%H:%M:%S")
    }
    if type(extra) == "table" then
        for k, v in pairs(extra) do
            datos[k] = v
        end
    end
    task.spawn(function()
        enviarPaqueteHibrido(datos, 2)
    end)
end

local function aplicarComandoTabla(cmd, latencia)
    if type(cmd) ~= "table" or not cmd.action then return end
    local acc = string.lower(tostring(cmd.action))

    if acc == "ping" then
        local diagRes = type(ejecutarAutodiagnosticoInterno) == "function"
            and ejecutarAutodiagnosticoInterno()
            or "OK"
        notificarPresenciaWeb("pong", {
            pingId = tostring(cmd.pingId or ""),
            pingMs = latencia,
            selfTest = diagRes
        })
    elseif acc == "test_finding" then
        task.spawn(function()
            enviarPaqueteHibrido({
                type = "hallazgo",
                isTest = true,
                testId = tostring(cmd.testId or ""),
                botId = stats.botId,
                jobId = tostring(game.JobId),
                placeId = tostring(PlaceId),
                timestamp = os.time(),
                joinUrl = "roblox://placeId=" .. tostring(PlaceId) .. "&gameInstanceId=" .. tostring(game.JobId),
                luaTeleport = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%s, %q, game.Players.LocalPlayer)', tostring(PlaceId), tostring(game.JobId)),
                mundo = estadoActual.mundo,
                zona = estadoActual.zona,
                hora = os.date("%H:%M:%S"),
                escaneados = stats.escaneados,
                hallazgos = {
                    {
                        pet = "TEST_E2E_BOT",
                        precio = "$99.99B/s",
                        multiplicador = "X9.99",
                        detalle = estadoActual.zona
                    }
                }
            }, 2)
        end)
    elseif acc == "start" or acc == "stop" then
        estadoActual.action = acc
        if cmd.mundo then estadoActual.mundo = tostring(cmd.mundo) end
        if cmd.zona then estadoActual.zona = tostring(cmd.zona) end
        if cmd.pet then estadoActual.pet = tostring(cmd.pet) end
        if tonumber(cmd.minPrice) ~= nil then estadoActual.minPrice = tonumber(cmd.minPrice) end
        if type(cmd.keywords) == "table" and #cmd.keywords > 0 then
            estadoActual.keywords = cmd.keywords
        end
        if cmd.refreshServers then
            guardarJsonLocal(ARCHIVO_SERVIDORES, { timestamp = 0, lista = {} })
        end
        guardarJsonLocal(ARCHIVO_ESTADO, estadoActual)
        asegurarAutoEjecucion()
        notificarPresenciaWeb("cmd_ack", {
            ackAction = acc,
            ackTs = tonumber(cmd.ts) or 0,
            ackMs = latencia
        })
    end
end

local syncEnCurso = false

local function procesarComandosControl()
    if syncEnCurso or not ejecucionActiva then return end
    syncEnCurso = true

    pcall(function()
        local puente = descubrirPuenteLocal()
        if puente then
            local t0 = os.clock()
            local cuerpo = obtenerTextoHttp(puente .. "/api/bot?sinceSeq=" .. tostring(ultimoCmdSeqBridge), true)
            local latencia = math.floor((os.clock() - t0) * 1000)
            if cuerpo then
                marcarEstadoRed(true, latencia)
                local okJ, resp = pcall(function() return HttpService:JSONDecode(cuerpo) end)
                if okJ and type(resp) == "table" and resp.ok then
                    local seq = tonumber(resp.cmdSeq) or 0
                    if seq > ultimoCmdSeqBridge and type(resp.cmd) == "table" then
                        ultimoCmdSeqBridge = seq
                        aplicarComandoTabla(resp.cmd, latencia)
                    end
                    if type(resp.probes) == "table" then
                        for _, probe in ipairs(resp.probes) do
                            aplicarComandoTabla(probe, latencia)
                        end
                    end
                end
            end
            return
        end

        -- Respaldo cloud si no hay puente local
        local t0 = os.clock()
        local cuerpo = obtenerTextoHttp(URL_CONTROL_CLOUD .. "/json?poll=1&since=45s", true)
        if not cuerpo then
            marcarEstadoRed(false, nil, "ABRE ABRIR_INDEX_ADMIN.bat")
            return
        end
        local latencia = math.floor((os.clock() - t0) * 1000)
        marcarEstadoRed(true, latencia)

        for linea in string.gmatch(cuerpo, "[^\r\n]+") do
            local ok, dato = pcall(function() return HttpService:JSONDecode(linea) end)
            if ok and type(dato) == "table" and dato.event == "message" and dato.message then
                local msgId = tostring(dato.id or dato.message)
                if not idsOrdenesVistas[msgId] then
                    registrarOrdenVista(msgId)
                    guardarJsonLocal(ARCHIVO_ESTADO, estadoActual)
                    local okMsg, cmd = pcall(function() return HttpService:JSONDecode(dato.message) end)
                    if okMsg and type(cmd) == "table" then
                        aplicarComandoTabla(cmd, latencia)
                    end
                end
            end
        end
    end)

    syncEnCurso = false
end

task.spawn(function()
    descubrirPuenteLocal()
    notificarPresenciaWeb("bot_connect")
    local ultimoPing = os.clock()
    while ejecucionActiva do
        procesarComandosControl()
        if (os.clock() - ultimoPing) >= CONFIG.IntervaloHeartbeatSeg then
            ultimoPing = os.clock()
            notificarPresenciaWeb("bot_heartbeat")
        end
        task.wait(bridgeLocalUrl and CONFIG.IntervaloSyncLocal or CONFIG.IntervaloSyncCloud)
    end
end)

-- ============================================================================
-- 5. EXTRACCIÓN DE TASA ($/s), PRECIO Y MULTIPLICADOR (SIN FALSOS POSITIVOS UI)
-- ============================================================================
local MULTIPLICADORES = {
    k = 1e3, m = 1e6, b = 1e9, t = 1e12,
    qa = 1e15, qi = 1e18, sx = 1e21, sp = 1e24, oc = 1e27, no = 1e30, dc = 1e33
}

local CARPETAS_IGNORADAS = {
    "index", "shop", "store", "catalog", "gacha", "eggindex", "collection", "leaderboard", "startergui"
}

local function estaEnCarpetaIgnorada(inst)
    local actual = inst
    while actual and actual ~= game do
        if actual:IsA("ScreenGui") then
            return true
        end
        local nombre = string.lower(actual.Name)
        for _, ign in ipairs(CARPETAS_IGNORADAS) do
            if string.find(nombre, ign, 1, true) then
                return true
            end
        end
        actual = actual.Parent
    end
    return false
end

local function limpiarRichText(texto)
    local s = tostring(texto or "")
    s = s:gsub("<[^>]+>", " ")
    s = s:gsub("\n", " ")
    s = s:gsub("%s+", " ")
    return s:match("^%s*(.-)%s*$") or ""
end

local function obtenerIdUnico(inst)
    local ok, id = pcall(function()
        return inst:GetDebugId()
    end)
    if ok and id then
        return tostring(id)
    end
    return tostring(inst)
end

local function textoANumero(texto)
    local limpio = string.lower(limpiarRichText(texto)):gsub(",", ""):gsub("%$", ""):gsub("/sec", ""):gsub("/s", ""):gsub("%s+", "")
    local numStr, sufijo = string.match(limpio, "(%d+%.?%d*)([a-z]*)")
    local base = tonumber(numStr)
    if not base then return 0 end
    return base * (MULTIPLICADORES[sufijo] or 1)
end

local function formatearNumeroCorto(val, conPorSegundo)
    local num = tonumber(val)
    if not num then return tostring(val) end
    local res
    if num >= 1e15 then res = string.format("$%.2fQa", num / 1e15):gsub("%.00Qa", "Qa")
    elseif num >= 1e12 then res = string.format("$%.2fT", num / 1e12):gsub("%.00T", "T")
    elseif num >= 1e9 then res = string.format("$%.2fB", num / 1e9):gsub("%.00B", "B")
    elseif num >= 1e6 then res = string.format("$%.2fM", num / 1e6):gsub("%.00M", "M")
    elseif num >= 1e3 then res = string.format("$%.2fK", num / 1e3):gsub("%.00K", "K")
    else res = "$" .. tostring(math.floor(num)) end
    return conPorSegundo and (res .. "/s") or res
end

local function analizarTextoValor(texto, nombreLabel)
    local limpio = limpiarRichText(texto)
    if limpio == "" then return nil, 0, false, nil end

    local multEncontrado = nil
    local padded = " " .. limpio .. " "
    local m1 = string.match(padded, "[^%a][xX]%s*(%d+%.?%d*)")
    local m2 = string.match(padded, "(%d+%.?%d*)%s*[xX][^%a]")
    local mNum = tonumber(m1 or m2)
    if mNum and mNum > 0 and mNum < 10000 then
        multEncontrado = string.format("X%.2f", mNum):gsub("%.00$", "")
    end

    local conSlash = string.match(limpio, "(%$?%s*[%d%.,]+%s*[a-zA-Z]*%s*/%s*[sS][eE]?[cC]?)")
    if conSlash then
        local p = conSlash:gsub("%s+", ""):gsub("/[sS][eE][cC]$", "/s"):gsub("/[sS]$", "/s")
        if string.sub(p, 1, 1) ~= "$" then
            p = "$" .. p
        end
        local num = textoANumero(p)
        if num > 0 then
            return p, num, true, multEncontrado
        end
    end

    local conDolar = string.match(limpio, "(%$%s*[%d%.,]+%s*[a-zA-Z]*)")
    if conDolar then
        local p = conDolar:gsub("%s+", "")
        local num = textoANumero(p)
        if num > 0 then
            return p, num, false, multEncontrado
        end
    end

    if nombreLabel and nombreLabel ~= "" then
        local nl = string.lower(nombreLabel)
        local esRate = string.find(nl, "rate", 1, true) or string.find(nl, "sec", 1, true)
            or string.find(nl, "income", 1, true) or string.find(nl, "cash", 1, true)
            or string.find(nl, "money", 1, true) or string.find(nl, "earn", 1, true)
        local esPrice = string.find(nl, "price", 1, true) or string.find(nl, "cost", 1, true)
        if esRate or esPrice then
            local num = textoANumero(limpio)
            if num > 0 then
                return formatearNumeroCorto(num, esRate), num, esRate, multEncontrado
            end
        end
    end

    return nil, 0, false, multEncontrado
end

ejecutarAutodiagnosticoInterno = function()
    local v1, n1, s1, m1 = analizarTextoValor('<font color="#00ff00"><b>$22.83B/s</b></font> X3.03', "Rate")
    local v2, n2 = analizarTextoValor("150M", "CashPerSec")
    if v1 == "$22.83B/s" and n1 > 2.2e10 and s1 and m1 == "X3.03" and v2 == "$150M/s" and n2 == 1.5e8 then
        return "Parser:OK | Bridge:" .. (bridgeLocalUrl or "Cloud")
    end
    return "Parser:WARN"
end

local function extraerDatosHuevo(obj, guiPadre, modeloPadre)
    local mejorRateTxt, mejorRateNum = nil, 0
    local mejorPrecioTxt, mejorPrecioNum = nil, 0
    local mejorMult = nil

    local function procesarTexto(txt, nombreLabel)
        local valTxt, valNum, esPorSeg, mult = analizarTextoValor(txt, nombreLabel)
        if mult and not mejorMult then
            mejorMult = mult
        end
        if valTxt then
            if esPorSeg then
                if valNum >= mejorRateNum then
                    mejorRateTxt = valTxt
                    mejorRateNum = valNum
                end
            else
                if valNum >= mejorPrecioNum then
                    mejorPrecioTxt = valTxt
                    mejorPrecioNum = valNum
                end
            end
        end
    end

    if guiPadre then
        for _, desc in ipairs(guiPadre:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Text ~= "" then
                procesarTexto(desc.Text, desc.Name)
            end
        end
    end

    local function revisarAtributos(inst)
        local okAttr, attrs = pcall(function() return inst:GetAttributes() end)
        if not okAttr or type(attrs) ~= "table" then return end
        for attr, val in pairs(attrs) do
            local a = string.lower(tostring(attr))
            local num = tonumber(val) or textoANumero(val)
            if num and num > 0 then
                if string.find(a, "mult", 1, true) and not mejorMult then
                    mejorMult = string.format("X%.2f", num):gsub("%.00$", "")
                elseif string.find(a, "sec", 1, true) or string.find(a, "rate", 1, true) or string.find(a, "income", 1, true) or string.find(a, "mps", 1, true) then
                    if num >= mejorRateNum then
                        mejorRateNum = num
                        mejorRateTxt = formatearNumeroCorto(num, true)
                    end
                elseif string.find(a, "price", 1, true) or string.find(a, "cost", 1, true) or string.find(a, "value", 1, true) then
                    if num >= mejorPrecioNum then
                        mejorPrecioNum = num
                        mejorPrecioTxt = formatearNumeroCorto(num, false)
                    end
                end
            end
        end
    end

    revisarAtributos(obj)
    if modeloPadre then
        revisarAtributos(modeloPadre)
        for _, desc in ipairs(modeloPadre:GetDescendants()) do
            if desc:IsA("TextLabel") and desc.Text ~= "" then
                procesarTexto(desc.Text, desc.Name)
            elseif desc:IsA("ValueBase") then
                local n = string.lower(desc.Name)
                local num = tonumber(desc.Value) or textoANumero(desc.Value)
                if num and num > 0 then
                    if string.find(n, "mult", 1, true) and not mejorMult then
                        mejorMult = string.format("X%.2f", num):gsub("%.00$", "")
                    elseif string.find(n, "sec", 1, true) or string.find(n, "rate", 1, true) or string.find(n, "income", 1, true) then
                        if num >= mejorRateNum then
                            mejorRateNum = num
                            mejorRateTxt = formatearNumeroCorto(num, true)
                        end
                    elseif string.find(n, "price", 1, true) or string.find(n, "cost", 1, true) then
                        if num >= mejorPrecioNum then
                            mejorPrecioNum = num
                            mejorPrecioTxt = formatearNumeroCorto(num, false)
                        end
                    end
                end
            end
        end
    end

    local displayPrincipal = mejorRateTxt or (mejorPrecioTxt and (mejorPrecioTxt .. "/s")) or "$0/s"
    local numeroPrincipal = mejorRateNum > 0 and mejorRateNum or mejorPrecioNum

    return displayPrincipal, numeroPrincipal, (mejorMult or "X1.00")
end

local function prepararKeywordsLower(keywords)
    local lista = {}
    for _, k in ipairs(keywords) do
        local s = string.lower(tostring(k))
        if s ~= "" then
            table.insert(lista, s)
        end
    end
    return lista
end

local function buscarKeyword(texto, keywordsLower)
    local lower = string.lower(limpiarRichText(texto))
    for _, kw in ipairs(keywordsLower) do
        if string.find(lower, kw, 1, true) then
            return kw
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

local function escanearMapaInstantaneo(orden)
    local encontrados = {}
    local yaRegistrados = {}
    local keywordsLower = prepararKeywordsLower(orden.keywords)
    local minPrice = orden.minPrice or 0

    local function evaluar(obj, adorneeOverride)
        if not obj or obj:IsA("Terrain") or obj:IsA("Camera") then return end

        local petMatch = nil
        local nombreVisible = nil

        if obj:IsA("TextLabel") then
            if obj.Text ~= "" then
                petMatch = buscarKeyword(obj.Text, keywordsLower)
                if petMatch then
                    nombreVisible = limpiarRichText(obj.Text)
                end
            end
        elseif obj:IsA("Model") or obj:IsA("BasePart") then
            petMatch = buscarKeyword(obj.Name, keywordsLower)
            if petMatch then
                nombreVisible = obj.Name
            else
                local okAttr, attrs = pcall(function() return obj:GetAttributes() end)
                if okAttr and type(attrs) == "table" then
                    for _, val in pairs(attrs) do
                        if type(val) == "string" then
                            petMatch = buscarKeyword(val, keywordsLower)
                            if petMatch then
                                nombreVisible = limpiarRichText(val)
                                break
                            end
                        end
                    end
                end
            end
        elseif obj:IsA("StringValue") then
            petMatch = buscarKeyword(obj.Value, keywordsLower)
            if petMatch then
                nombreVisible = limpiarRichText(obj.Value)
            end
        end

        if not petMatch then return end

        local referenciaMundo = adorneeOverride or obj
        if esDeJugador(referenciaMundo) or estaEnCarpetaIgnorada(referenciaMundo) then return end

        local guiPadre = obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui")
        local modeloPadre = referenciaMundo:FindFirstAncestorOfClass("Model")
        if modeloPadre == workspace then modeloPadre = nil end

        local contenedor = modeloPadre or guiPadre or referenciaMundo
        local clave = obtenerIdUnico(contenedor) .. "_" .. petMatch
        if yaRegistrados[clave] then return end

        local precioTxt, precioNum, multTxt = extraerDatosHuevo(referenciaMundo, guiPadre, modeloPadre)
        if minPrice > 0 and precioNum > 0 and precioNum < minPrice then
            return
        end

        yaRegistrados[clave] = true
        table.insert(encontrados, {
            pet = nombreVisible or petMatch,
            precio = precioTxt,
            multiplicador = multTxt,
            precioNum = precioNum,
            detalle = orden.zona
        })
    end

    for _, obj in ipairs(workspace:GetDescendants()) do
        pcall(evaluar, obj, nil)
    end

    local plr = Players.LocalPlayer
    local pg = plr and plr:FindFirstChild("PlayerGui")
    local miniHud = pg and pg:FindFirstChild("SAE_MiniHUD")
    if pg then
        for _, gui in ipairs(pg:GetDescendants()) do
            if (not miniHud or not gui:IsDescendantOf(miniHud))
                and (gui:IsA("BillboardGui") or gui:IsA("SurfaceGui"))
                and gui.Adornee then
                for _, desc in ipairs(gui:GetDescendants()) do
                    pcall(evaluar, desc, gui.Adornee)
                end
            end
        end
    end

    if #encontrados == 0 then
        local connWs = workspace.DescendantAdded:Connect(function(obj)
            pcall(evaluar, obj, nil)
        end)
        local connPg = nil
        if pg then
            connPg = pg.DescendantAdded:Connect(function(obj)
                if miniHud and obj:IsDescendantOf(miniHud) then return end
                local gui = obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui")
                if gui and gui.Adornee then
                    pcall(evaluar, obj, gui.Adornee)
                end
            end)
        end
        local inicio = os.clock()
        while (os.clock() - inicio) < CONFIG.TiempoEsperaSpawn and #encontrados == 0 and ejecucionActiva do
            task.wait(0.05)
        end
        pcall(function() connWs:Disconnect() end)
        if connPg then pcall(function() connPg:Disconnect() end) end
    end

    return encontrados
end

-- ============================================================================
-- 6. SERVER HOPPER CON EXPIRACIÓN TEMPORAL (TTL)
-- ============================================================================
local visitados = leerJsonLocal(ARCHIVO_HISTORIAL, {})
local ahoraInit = os.time()
for id, ts in pairs(visitados) do
    if type(ts) ~= "number" or (ahoraInit - ts) > CONFIG.ExpiracionServidorSeg then
        visitados[id] = nil
    end
end
visitados[game.JobId] = ahoraInit
guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)

local function limpiarHistorialExpirado()
    local ahora = os.time()
    for id, ts in pairs(visitados) do
        if type(ts) ~= "number" or (ahora - ts) > CONFIG.ExpiracionServidorSeg then
            visitados[id] = nil
        end
    end
    visitados[game.JobId] = ahora
end

local function rellenarCacheServidores()
    local holgados = {}
    local casiLlenos = {}
    local cursor = nil

    for _ = 1, CONFIG.MaxPaginasAPI do
        local url = "https://games.roblox.com/v1/games/" .. PlaceId .. "/servers/Public?sortOrder=Desc&limit=100"
        if cursor then
            url = url .. "&cursor=" .. HttpService:UrlEncode(cursor)
        end

        local cuerpo = obtenerTextoHttp(url, false)
        if not cuerpo then break end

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
                    and jugando < maximo then
                    if (maximo - jugando) >= 2 then
                        table.insert(holgados, srv.id)
                    else
                        table.insert(casiLlenos, srv.id)
                    end
                end
            end

            if (#holgados + #casiLlenos) >= 25 or not datos.nextPageCursor then
                break
            end
            cursor = datos.nextPageCursor
        else
            break
        end
    end

    local nuevos = #holgados > 0 and holgados or casiLlenos
    if #nuevos > 0 then
        guardarJsonLocal(ARCHIVO_SERVIDORES, { timestamp = os.time(), lista = nuevos })
    end
    return nuevos
end

local function obtenerSiguienteServidorInstantaneo()
    local ahora = os.time()
    local cache = leerJsonLocal(ARCHIVO_SERVIDORES, { timestamp = 0, lista = {} })

    local disponibles = {}
    if (ahora - (cache.timestamp or 0)) < CONFIG.CacheServidoresSeg and type(cache.lista) == "table" then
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

        if #disponibles < 6 then
            task.spawn(rellenarCacheServidores)
        end

        return elegido
    end

    local nuevos = rellenarCacheServidores()
    if #nuevos > 0 then
        local idx = math.random(1, #nuevos)
        local elegido = table.remove(nuevos, idx)
        guardarJsonLocal(ARCHIVO_SERVIDORES, { timestamp = os.time(), lista = nuevos })
        return elegido
    end

    return nil
end

local function serverHopInstantaneo(textoObjetivo)
    if saltando or not ejecucionActiva or estadoActual.action ~= "start" then return end
    saltando = true

    local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
    limpiarHistorialExpirado()
    local elegido = obtenerSiguienteServidorInstantaneo()

    if not elegido then
        visitados = { [game.JobId] = os.time() }
        guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)
        elegido = obtenerSiguienteServidorInstantaneo()
    end

    if estadoActual.action ~= "start" or not ejecucionActiva then
        saltando = false
        return
    end

    asegurarAutoEjecucion()

    if elegido then
        visitados[elegido] = os.time()
        guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)

        actualizarHUD(
            "Estado: Saltando a " .. string.sub(elegido, 1, 8) .. "...",
            "Objetivo: " .. textoObjetivo,
            "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. stats.escaneados
        )

        local okTp = pcall(function()
            TeleportService:TeleportToPlaceInstance(PlaceId, elegido, LocalPlayer)
        end)

        if not okTp then
            saltando = false
            task.wait(0.4)
            serverHopInstantaneo(textoObjetivo)
            return
        end
    else
        pcall(function()
            TeleportService:Teleport(PlaceId, LocalPlayer)
        end)
    end

    task.delay(5.0, function()
        if saltando and ejecucionActiva then
            saltando = false
            if estadoActual.action == "start" then
                serverHopInstantaneo(textoObjetivo)
            end
        end
    end)
end

registrarConexion(TeleportService.TeleportInitFailed:Connect(function(jugador, teleportResult)
    if jugador == Players.LocalPlayer and ejecucionActiva then
        saltando = false
        local espera = (teleportResult == Enum.TeleportResult.Flooded) and 2.5 or 0.35
        task.wait(espera)
        if estadoActual.action == "start" and ejecucionActiva then
            serverHopInstantaneo(estadoActual.zona .. " - " .. estadoActual.pet)
        end
    end
end))

-- ============================================================================
-- 7. BUCLE PRINCIPAL
-- ============================================================================
if not game:IsLoaded() then
    game.Loaded:Wait()
end

procesarComandosControl()

while ejecucionActiva do
    local nombrePet = estadoActual.pet == "ALL" and ("Todas (" .. #estadoActual.keywords .. ")") or estadoActual.pet
    local etiquetaObjetivo = estadoActual.mundo .. " - " .. estadoActual.zona .. " - " .. nombrePet

    if estadoActual.action == "start" then
        if not saltando then
            stats.escaneados = (stats.escaneados or 0) + 1
            guardarJsonLocal(ARCHIVO_STATS, stats)

            actualizarHUD(
                "Estado: INICIAR - Escaneando...",
                "Objetivo: " .. etiquetaObjetivo,
                "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. stats.escaneados .. " | Hallazgos: " .. (stats.encontrados or 0)
            )

            local resultados = escanearMapaInstantaneo(estadoActual)

            if #resultados > 0 then
                stats.encontrados = (stats.encontrados or 0) + #resultados
                guardarJsonLocal(ARCHIVO_STATS, stats)

                actualizarHUD(
                    "Estado: ¡HALLAZGO (" .. resultados[1].precio .. " " .. resultados[1].multiplicador .. ")!",
                    "Objetivo: " .. etiquetaObjetivo,
                    "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. stats.escaneados .. " | Hallazgos: " .. stats.encontrados
                )

                enviarPaqueteHibrido({
                    type = "hallazgo",
                    botId = stats.botId,
                    jobId = tostring(game.JobId),
                    placeId = tostring(PlaceId),
                    timestamp = os.time(),
                    joinUrl = "roblox://placeId=" .. tostring(PlaceId) .. "&gameInstanceId=" .. tostring(game.JobId),
                    luaTeleport = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%s, %q, game.Players.LocalPlayer)', tostring(PlaceId), tostring(game.JobId)),
                    mundo = estadoActual.mundo,
                    zona = estadoActual.zona,
                    hora = os.date("%H:%M:%S"),
                    escaneados = stats.escaneados,
                    hallazgos = resultados
                }, 3)
            end

            if estadoActual.action == "start" and ejecucionActiva then
                serverHopInstantaneo(etiquetaObjetivo)
            end
        end
        task.wait(0.6)
    else
        actualizarHUD(
            "Estado: DETENIDO (Pulsa INICIAR en web)",
            "Objetivo: " .. etiquetaObjetivo,
            "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. (stats.escaneados or 0)
        )
        task.wait(0.5)
    end
end

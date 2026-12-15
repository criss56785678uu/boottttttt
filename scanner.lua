-- ============================================================================
-- SAE ULTRA-FAST SCANNER v11 (DETECCIÓN ESTRICTA + PRECIOS EXACTOS SIN RUIDO)
-- ============================================================================

local envGlobal = (type(getgenv) == "function" and getgenv()) or _G
if type(envGlobal.SAE_DETENER_INSTANCIA) == "function" then
    pcall(envGlobal.SAE_DETENER_INSTANCIA)
    task.wait(0.15)
end

local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local ReplicatedFirst = game:GetService("ReplicatedFirst")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")
local VirtualUser = game:GetService("VirtualUser")

local CONFIG = {
    Canal = "sae-huevos-privado-94821",
    UrlScript = "https://raw.githubusercontent.com/criss56785678uu/boottttttt/main/scanner.lua",
    PuentesLocales = {
        "http://10.0.2.2:8765",
        "http://127.0.0.1:8765"
    },
    TiempoEsperaSpawn = 0.75,
    IntervaloSyncLocal = 0.75,
    IntervaloSyncCloud = 2.0,
    IntervaloHeartbeatSeg = 8,
    ExpiracionServidorSeg = 600,
    MaxPaginasAPI = 4,
    CacheServidoresSeg = 120
}

local CATALOGO_DEFECTO = {
    ["Mundo 1"] = {
        ["Angels & Demons"] = { "pegasus", "skeleton horse", "archangel", "world burner" },
        ["Enchanted Forest"] = { "starry fox", "celestial sunlion", "royal skywhale" },
        ["Alien Planet"] = { "tideler", "abyssjaw", "viridian prowler", "prismare", "obsidian rex", "aurora stag" },
        ["Tundra"] = { "frosbite", "the abominable", "glacierhorn rhino" }
    },
    ["Mundo 2"] = {
        ["Nutcracker Kingdom"] = { "general nutcracker" },
        ["Candycane Forest"] = { "frosthorn beast" },
        ["Christmas Village"] = { "pinecrest turtle" }
    }
}

local URL_DATOS_CLOUD = "https://ntfy.sh/" .. CONFIG.Canal
local URL_CONTROL_CLOUD = "https://ntfy.sh/" .. CONFIG.Canal .. "-ctrl"

local ARCHIVO_HISTORIAL = "sae_visitados_v11.json"
local ARCHIVO_SERVIDORES = "sae_servers_cache_v11.json"
local ARCHIVO_ESTADO = "sae_estado_local_v11.json"
local ARCHIVO_STATS = "sae_stats_v11.json"

local PlaceId = game.PlaceId
local saltando = false
local ejecucionActiva = true
local render3DActivo = false
local idsOrdenesVistas = {}
local listaOrdenesVistas = {}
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
-- 1. CONTROL 3D Y ANTI-AFK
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

task.spawn(function()
    local plr = Players.LocalPlayer or Players.PlayerAdded:Wait()
    registrarConexion(plr.Idled:Connect(function()
        pcall(function()
            VirtualUser:CaptureController()
            VirtualUser:ClickButton2(Vector2.new())
        end)
    end))
end)

-- ============================================================================
-- 2. PERSISTENCIA EN TELEPORT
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
-- 3. MINI-HUD FLOTANTE EN PLAYERGUI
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
        panel.Size = UDim2.new(0, 385, 0, 86)
        panel.Position = UDim2.new(0.5, -192, 0, 4)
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
        titulo.Size = UDim2.new(1, -155, 1, 0)
        titulo.Position = UDim2.new(0, 10, 0, 0)
        titulo.BackgroundTransparency = 1
        titulo.TextXAlignment = Enum.TextXAlignment.Left
        titulo.Font = Enum.Font.Code
        titulo.TextSize = 11
        titulo.TextColor3 = Color3.fromRGB(147, 197, 253)
        titulo.Text = "SAE BOT v11 | CONECTANDO..."
        titulo.Parent = topBar
        uiLabels.titulo = titulo

        local btnRun = Instance.new("TextButton")
        btnRun.Size = UDim2.new(0, 48, 0, 16)
        btnRun.Position = UDim2.new(1, -142, 0.5, -8)
        btnRun.BackgroundColor3 = estadoActual.action == "start" and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(239, 68, 68)
        btnRun.TextColor3 = Color3.fromRGB(255, 255, 255)
        btnRun.Font = Enum.Font.Code
        btnRun.TextSize = 10
        btnRun.Text = estadoActual.action == "start" and "ACTIVO" or "PAUSA"
        btnRun.BorderSizePixel = 0
        btnRun.Parent = topBar
        uiLabels.btnRun = btnRun

        local btnRunCorner = Instance.new("UICorner")
        btnRunCorner.CornerRadius = UDim.new(0, 5)
        btnRunCorner.Parent = btnRun

        btnRun.MouseButton1Click:Connect(function()
            estadoActual.action = (estadoActual.action == "start") and "stop" or "start"
            guardarJsonLocal(ARCHIVO_ESTADO, estadoActual)
            asegurarAutoEjecucion()
            btnRun.Text = estadoActual.action == "start" and "ACTIVO" or "PAUSA"
            btnRun.BackgroundColor3 = estadoActual.action == "start" and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(239, 68, 68)
        end)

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
        uiLabels.objetivo = crearLinea(17, Color3.fromRGB(226, 232, 240), "Objetivo: " .. estadoActual.zona)
        uiLabels.metricas = crearLinea(34, Color3.fromRGB(148, 163, 184), "Server: " .. string.sub(game.JobId, 1, 8))

        btnMin.MouseButton1Click:Connect(function()
            minimizado = not minimizado
            body.Visible = not minimizado
            panel.Size = minimizado and UDim2.new(0, 385, 0, 22) or UDim2.new(0, 385, 0, 86)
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
    if uiLabels.btnRun then
        uiLabels.btnRun.Text = estadoActual.action == "start" and "ACTIVO" or "PAUSA"
        uiLabels.btnRun.BackgroundColor3 = estadoActual.action == "start" and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(239, 68, 68)
    end
end

-- ============================================================================
-- 4. CAPA DE RED HÍBRIDA
-- ============================================================================
local listaFuncionesRequest = {}
if type(request) == "function" then table.insert(listaFuncionesRequest, request) end
if type(http_request) == "function" then table.insert(listaFuncionesRequest, http_request) end
if type(http) == "table" and type(http.request) == "function" then table.insert(listaFuncionesRequest, http.request) end
if type(syn) == "table" and type(syn.request) == "function" then table.insert(listaFuncionesRequest, syn.request) end
if type(fluxus) == "table" and type(fluxus.request) == "function" then table.insert(listaFuncionesRequest, fluxus.request) end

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
            return body, code
        end
    end

    local okGet, resGet = pcall(function()
        return game:HttpGet(destino)
    end)
    if okGet and type(resGet) == "string" then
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
        local via = bridgeLocalUrl and "BRIDGE" or "CLOUD"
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
                        pet = "Aurora Stag (TEST)",
                        precio = "$99.99B/s",
                        precioNum = 99990000000,
                        multiplicador = "X9.99",
                        fuente = "ServerDB",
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
        elseif CATALOGO_DEFECTO[estadoActual.mundo] and CATALOGO_DEFECTO[estadoActual.mundo][estadoActual.zona] then
            if estadoActual.pet == "ALL" then
                estadoActual.keywords = CATALOGO_DEFECTO[estadoActual.mundo][estadoActual.zona]
            else
                estadoActual.keywords = { string.lower(estadoActual.pet) }
            end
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
-- 5. MOTOR DE PRECIOS EXACTOS Y FILTRADO DE FALSOS POSITIVOS (v11)
-- ============================================================================
local MULTIPLICADORES = {
    k = 1e3, m = 1e6, b = 1e9, t = 1e12,
    qa = 1e15, qi = 1e18, sx = 1e21, sp = 1e24, oc = 1e27, no = 1e30, dc = 1e33
}

local MUTACIONES_FALLBACK = {
    golden = 1.25,
    gold = 1.25,
    diamond = 1.5,
    rainbow = 2.0,
    shiny = 1.5,
    galaxy = 2.5,
    celestial = 3.0,
    bloodmoon = 2.5,
    radioactive = 2.0,
    corrupted = 2.5,
    neon = 1.75
}

-- Carpetas/objetos estáticos o bases de jugadores que NUNCA son spawns salvajes del mapa
local NOMBRES_EXCLUIDOS = {
    "index", "shop", "store", "catalog", "gacha", "eggindex", "collection",
    "leaderboard", "startergui", "plot", "base", "tycoon", "stand", "booth",
    "pedestal", "showcase", "display", "statue", "altar", "gate", "door",
    "portal", "board", "chance", "machine", "banner", "sign", "lobby",
    "backpack", "startergear", "claimed", "house", "home"
}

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

local function tienePropietarioJugador(inst)
    local okAttr, ownerAttr = pcall(function()
        return inst:GetAttribute("Owner") or inst:GetAttribute("OwnerId") or inst:GetAttribute("Player") or inst:GetAttribute("UserId")
    end)
    if okAttr and ownerAttr ~= nil and tostring(ownerAttr) ~= "" and tostring(ownerAttr) ~= "0" then
        return true
    end
    for _, child in ipairs(inst:GetChildren()) do
        local cLow = string.lower(child.Name)
        if cLow == "owner" or cLow == "ownerid" or cLow == "player" or cLow == "claimed" then
            if child:IsA("ObjectValue") and child.Value ~= nil then
                return true
            elseif child:IsA("StringValue") and child.Value ~= "" then
                return true
            elseif child:IsA("IntValue") or child:IsA("NumberValue") then
                if child.Value ~= 0 then return true end
            elseif child:IsA("BoolValue") and child.Value == true then
                return true
            end
        end
    end
    return false
end

local function esObjetivoNoValido(inst)
    if not inst then return true end
    local actual = inst
    while actual and actual ~= game do
        if actual:IsA("ScreenGui") or actual:IsA("SurfaceGui") or actual:IsA("Backpack") or actual:IsA("StarterGear") then
            return true
        end
        if actual:IsA("Model") and Players:GetPlayerFromCharacter(actual) then
            return true
        end
        if actual ~= workspace and tienePropietarioJugador(actual) then
            return true
        end
        local nombre = string.lower(actual.Name)
        for _, excl in ipairs(NOMBRES_EXCLUIDOS) do
            if string.find(nombre, excl, 1, true) then
                return true
            end
        end
        actual = actual.Parent
    end
    return false
end

local function textoANumero(texto)
    if type(texto) == "number" then return texto end
    local limpio = string.lower(limpiarRichText(texto)):gsub(",", ""):gsub("%$", ""):gsub("/sec", ""):gsub("/s", ""):gsub("%s+", "")
    local numStr, sufijo = string.match(limpio, "(%d+%.?%d*)([a-z]*)")
    local base = tonumber(numStr)
    if not base then return 0 end
    return base * (MULTIPLICADORES[sufijo] or 1)
end

local function formatearNumeroCorto(val, conPorSegundo)
    local num = tonumber(val)
    if not num or num <= 0 then return "$0/s" end
    local res
    if num >= 1e15 then res = string.format("$%.2fQa", num / 1e15):gsub("%.00Qa", "Qa")
    elseif num >= 1e12 then res = string.format("$%.2fT", num / 1e12):gsub("%.00T", "T")
    elseif num >= 1e9 then res = string.format("$%.2fB", num / 1e9):gsub("%.00B", "B")
    elseif num >= 1e6 then res = string.format("$%.2fM", num / 1e6):gsub("%.00M", "M")
    elseif num >= 1e3 then res = string.format("$%.2fK", num / 1e3):gsub("%.00K", "K")
    else res = "$" .. tostring(math.floor(num)) end
    return conPorSegundo and (res .. "/s") or res
end

local function clasificarCampoNumerico(nombreCampo)
    local n = string.lower(tostring(nombreCampo or ""))
    if n == "" then return nil end

    if string.find(n, "mult", 1, true) or string.find(n, "boost", 1, true) or string.find(n, "factor", 1, true) then
        return "mult"
    end

    if string.find(n, "sec", 1, true) or string.find(n, "rate", 1, true)
        or string.find(n, "income", 1, true) or string.find(n, "mps", 1, true)
        or string.find(n, "cps", 1, true) or string.find(n, "gps", 1, true)
        or string.find(n, "gen", 1, true) or string.find(n, "produce", 1, true)
        or string.find(n, "output", 1, true) or string.find(n, "earn", 1, true) then
        return "rate"
    end

    if string.find(n, "price", 1, true) or string.find(n, "cost", 1, true)
        or string.find(n, "buy", 1, true) or string.find(n, "value", 1, true) then
        return "price"
    end

    return nil
end

-- Retorna: textoFormateado, numero, esTasaPorSegundo (true = $/s, false = costo compra), multTexto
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

    -- 1. Tasa explícita por segundo ($.../s o $.../sec)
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

    -- 2. Valor monetario SIN /s (es costo de compra, NO $/s)
    local conDolar = string.match(limpio, "(%$%s*[%d%.,]+%s*[a-zA-Z]*)")
    if conDolar then
        local p = conDolar:gsub("%s+", "")
        local num = textoANumero(p)
        if num > 0 then
            local tipoLabel = clasificarCampoNumerico(nombreLabel)
            local esRate = (tipoLabel == "rate")
            return (esRate and (p .. "/s") or p), num, esRate, multEncontrado
        end
    end

    -- 3. Número puro en un campo/label cuyo nombre indica tasa o precio
    local tipoCampo = clasificarCampoNumerico(nombreLabel)
    if tipoCampo == "rate" or tipoCampo == "price" then
        local num = textoANumero(limpio)
        if num > 0 then
            local esRate = (tipoCampo == "rate")
            return formatearNumeroCorto(num, esRate), num, esRate, multEncontrado
        end
    end

    return nil, 0, false, multEncontrado
end

-- Base de datos en memoria extraída de ReplicatedStorage / ServerData
local dbServidorPets = {}
local dbServidorMutaciones = {}
local dbServidorListo = false
local totalEntradasServerDB = 0

local function registrarPrecioEnDB(nombreClave, rateNum, priceNum)
    if not nombreClave or nombreClave == "" then return end
    local clave = string.lower(limpiarRichText(nombreClave))
    if #clave < 3 or #clave > 48 then return end

    local prev = dbServidorPets[clave]
    if not prev then
        dbServidorPets[clave] = { rate = 0, price = 0 }
        prev = dbServidorPets[clave]
        totalEntradasServerDB = totalEntradasServerDB + 1
    end
    if rateNum and rateNum > prev.rate then
        prev.rate = rateNum
    end
    if priceNum and priceNum > prev.price then
        prev.price = priceNum
    end
end

local function extraerStatsDeTablaLua(tbl, clavePadre, visitados, profundidad)
    if type(tbl) ~= "table" or profundidad > 6 or visitados[tbl] then return end
    visitados[tbl] = true

    local nombreDetectado = nil
    for _, campoNom in ipairs({ "Name", "name", "PetName", "petName", "EggName", "eggName", "DisplayName", "displayName", "Title", "title", "Id", "id" }) do
        if type(tbl[campoNom]) == "string" and tbl[campoNom] ~= "" then
            nombreDetectado = tbl[campoNom]
            break
        end
    end
    if not nombreDetectado and type(clavePadre) == "string" and not tonumber(clavePadre) then
        nombreDetectado = clavePadre
    end

    local rateEncontrado = 0
    local priceEncontrado = 0
    local multEncontrado = 0

    for k, v in pairs(tbl) do
        local tipoVal = type(v)
        if tipoVal == "number" or tipoVal == "string" then
            local num = (tipoVal == "number") and v or textoANumero(v)
            if num and num > 0 then
                local tipo = clasificarCampoNumerico(k)
                if tipo == "rate" and num > rateEncontrado then
                    rateEncontrado = num
                elseif tipo == "price" and num > priceEncontrado then
                    priceEncontrado = num
                elseif tipo == "mult" and num > 1 and num < 10000 and num > multEncontrado then
                    multEncontrado = num
                end
            end
        elseif tipoVal == "table" then
            extraerStatsDeTablaLua(v, k, visitados, profundidad + 1)
        end
    end

    if nombreDetectado then
        if rateEncontrado > 0 or priceEncontrado > 0 then
            registrarPrecioEnDB(nombreDetectado, rateEncontrado, priceEncontrado)
        end
        if multEncontrado > 1 then
            local mutKey = string.lower(limpiarRichText(nombreDetectado))
            if #mutKey >= 3 and #mutKey <= 25 then
                dbServidorMutaciones[mutKey] = math.max(dbServidorMutaciones[mutKey] or 0, multEncontrado)
            end
        end
    end
end

local function esModuloDatosSeguro(mod)
    local n = string.lower(mod:GetFullName())
    for _, bad in ipairs({ "sound", "sfx", "music", "tween", "camera", "anim", "vfx", "particle", "fx", "cmdr", "anticheat", "chat" }) do
        if string.find(n, bad, 1, true) then
            return false
        end
    end
    for _, good in ipairs({ "pet", "egg", "item", "data", "config", "stat", "catalog", "index", "info", "entity", "creature", "unit", "rarity", "mutat", "database", "shared", "world", "zone" }) do
        if string.find(n, good, 1, true) then
            return true
        end
    end
    return false
end

local function inspeccionarContenedorInstancias(contenedor)
    if not contenedor then return end
    for _, inst in ipairs(contenedor:GetDescendants()) do
        if inst:IsA("Folder") or inst:IsA("Configuration") or inst:IsA("Model") or inst:IsA("ValueBase") then
            local rateObj, priceObj = 0, 0
            local okA, attrs = pcall(function() return inst:GetAttributes() end)
            if okA and type(attrs) == "table" then
                for k, v in pairs(attrs) do
                    local num = tonumber(v) or textoANumero(v)
                    if num and num > 0 then
                        local tipo = clasificarCampoNumerico(k)
                        if tipo == "rate" then rateObj = math.max(rateObj, num)
                        elseif tipo == "price" then priceObj = math.max(priceObj, num) end
                    end
                end
            end

            for _, hijo in ipairs(inst:GetChildren()) do
                if hijo:IsA("ValueBase") then
                    local num = tonumber(hijo.Value) or textoANumero(hijo.Value)
                    if num and num > 0 then
                        local tipo = clasificarCampoNumerico(hijo.Name)
                        if tipo == "rate" then rateObj = math.max(rateObj, num)
                        elseif tipo == "price" then priceObj = math.max(priceObj, num) end
                    end
                end
            end

            if rateObj > 0 or priceObj > 0 then
                registrarPrecioEnDB(inst.Name, rateObj, priceObj)
            end
        elseif inst:IsA("StringValue") and inst.Value ~= "" then
            local val = inst.Value
            if string.sub(val, 1, 1) == "{" or string.sub(val, 1, 1) == "[" then
                local okJ, dec = pcall(function() return HttpService:JSONDecode(val) end)
                if okJ and type(dec) == "table" then
                    extraerStatsDeTablaLua(dec, inst.Name, {}, 1)
                end
            end
        end
    end
end

local function construirBaseDatosServidor(forzar)
    if dbServidorListo and not forzar then return end
    dbServidorListo = true

    pcall(inspeccionarContenedorInstancias, ReplicatedStorage)
    pcall(inspeccionarContenedorInstancias, ReplicatedFirst)

    local visitados = {}
    for _, raiz in ipairs({ ReplicatedStorage, ReplicatedFirst }) do
        pcall(function()
            for _, inst in ipairs(raiz:GetDescendants()) do
                if inst:IsA("ModuleScript") and esModuloDatosSeguro(inst) then
                    local okReq, modulo = pcall(require, inst)
                    if okReq and type(modulo) == "table" then
                        extraerStatsDeTablaLua(modulo, inst.Name, visitados, 1)
                    end
                end
            end
        end)
    end
end

local function consultarRateEnServerDB(nombreVisible, kwMatch, multNum, textoContexto)
    if not dbServidorListo then
        construirBaseDatosServidor(false)
    end

    local candidatos = {}
    if kwMatch and kwMatch ~= "" then
        table.insert(candidatos, string.lower(limpiarRichText(kwMatch)))
    end
    if nombreVisible and nombreVisible ~= "" then
        local limVis = string.lower(limpiarRichText(nombreVisible))
        table.insert(candidatos, limVis)
        for mutName in pairs(MUTACIONES_FALLBACK) do
            limVis = limVis:gsub("^" .. mutName .. "%s+", "")
        end
        if limVis ~= "" then
            table.insert(candidatos, limVis)
        end
    end

    local entrada = nil
    for _, cand in ipairs(candidatos) do
        if dbServidorPets[cand] then
            entrada = dbServidorPets[cand]
            break
        end
        for dbKey, datos in pairs(dbServidorPets) do
            if dbKey == cand or string.find(cand, dbKey, 1, true) then
                entrada = datos
                break
            end
        end
        if entrada then break end
    end

    local multEfectivo = (multNum and multNum > 1) and multNum or 1
    if multEfectivo == 1 then
        local ctxLow = string.lower((nombreVisible or "") .. " " .. (textoContexto or ""))
        for mutName, mVal in pairs(dbServidorMutaciones) do
            if string.find(ctxLow, mutName, 1, true) and mVal > multEfectivo then
                multEfectivo = mVal
            end
        end
        if multEfectivo == 1 then
            for mutName, mVal in pairs(MUTACIONES_FALLBACK) do
                if string.find(ctxLow, mutName, 1, true) and mVal > multEfectivo then
                    multEfectivo = mVal
                end
            end
        end
    end

    if entrada and entrada.rate and entrada.rate > 0 then
        local finalRate = entrada.rate * multEfectivo
        return formatearNumeroCorto(finalRate, true), finalRate, multEfectivo, "ServerDB"
    end

    if type(getgc) == "function" then
        local okGc, gcList = pcall(getgc, true)
        if okGc and type(gcList) == "table" then
            local revisadas = 0
            for _, obj in ipairs(gcList) do
                if type(obj) == "table" then
                    revisadas = revisadas + 1
                    if revisadas > 5000 then break end
                    local nVal = rawget(obj, "Name") or rawget(obj, "PetName") or rawget(obj, "DisplayName") or rawget(obj, "Id")
                    if type(nVal) == "string" then
                        local nLow = string.lower(nVal)
                        for _, cand in ipairs(candidatos) do
                            if cand ~= "" and nLow == cand then
                                local r = rawget(obj, "Rate") or rawget(obj, "CashPerSecond") or rawget(obj, "CashPerSec")
                                    or rawget(obj, "Income") or rawget(obj, "Generation") or rawget(obj, "MPS")
                                local numR = textoANumero(r)
                                if numR > 0 then
                                    registrarPrecioEnDB(cand, numR, 0)
                                    local finalR = numR * multEfectivo
                                    return formatearNumeroCorto(finalR, true), finalR, multEfectivo, "ClientGC"
                                end
                            end
                        end
                    end
                end
            end
        end
    end

    return nil, 0, multEfectivo, nil
end

ejecutarAutodiagnosticoInterno = function()
    local v1, n1, s1, m1 = analizarTextoValor('<font color="#00ff00"><b>$22.83B/s</b></font> X3.03', "Rate")
    local v2, n2, s2 = analizarTextoValor('$100.10B', "Price")
    if v1 == "$22.83B/s" and n1 > 2.2e10 and s1 and m1 == "X3.03" and not s2 and n2 > 1e11 then
        return "Parser:OK (Rate vs Cost separado) | ServerDB:" .. tostring(totalEntradasServerDB)
    end
    return "Parser:WARN"
end

-- Extrae datos SOLO del BillboardGui y atributos propios de este huevo/pet (sin subir a padres lejanos)
local function extraerDatosHuevoPreciso(entidadMundo, guiHuevo, nombreVisible, kwMatch)
    local mejorRateTxt, mejorRateNum = nil, 0
    local mejorBuyTxt, mejorBuyNum = nil, 0
    local mejorMultNum = 1
    local mejorMultTxt = nil
    local textosLeidos = {}
    local fuente = "BillboardGui"

    local function registrarMult(mTxt)
        if not mTxt then return end
        local n = tonumber(string.match(mTxt, "([%d%.]+)"))
        if n and n >= mejorMultNum then
            mejorMultNum = n
            mejorMultTxt = mTxt
        end
    end

    local function procesarTexto(txt, nombreLabel)
        if not txt or txt == "" then return end
        local limpio = limpiarRichText(txt)
        if limpio == "" then return end
        table.insert(textosLeidos, limpio)

        local valTxt, valNum, esPorSeg, mult = analizarTextoValor(limpio, nombreLabel)
        registrarMult(mult)
        if valTxt and valNum > 0 then
            if esPorSeg then
                if valNum >= mejorRateNum then
                    mejorRateTxt = valTxt
                    mejorRateNum = valNum
                end
            else
                if valNum >= mejorBuyNum then
                    mejorBuyTxt = valTxt
                    mejorBuyNum = valNum
                end
            end
        end
    end

    local function revisarInstanciaDirecta(inst, incluirDescendientes)
        if not inst then return end
        local okAttr, attrs = pcall(function() return inst:GetAttributes() end)
        if okAttr and type(attrs) == "table" then
            for attr, val in pairs(attrs) do
                if type(val) == "string" then
                    table.insert(textosLeidos, limpiarRichText(val))
                end
                local num = tonumber(val) or textoANumero(val)
                if num and num > 0 then
                    local tipo = clasificarCampoNumerico(attr)
                    if tipo == "mult" and num > 1 and num < 10000 then
                        registrarMult(string.format("X%.2f", num):gsub("%.00$", ""))
                    elseif tipo == "rate" and num >= mejorRateNum then
                        mejorRateNum = num
                        mejorRateTxt = formatearNumeroCorto(num, true)
                        fuente = "AtributoServer"
                    elseif tipo == "price" and num >= mejorBuyNum then
                        mejorBuyNum = num
                        mejorBuyTxt = formatearNumeroCorto(num, false)
                    end
                end
            end
        end

        local lista = incluirDescendientes and inst:GetDescendants() or inst:GetChildren()
        for _, child in ipairs(lista) do
            if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
                if child.Visible and child.Text ~= "" then
                    procesarTexto(child.Text, child.Name)
                end
            elseif child:IsA("ValueBase") then
                local num = tonumber(child.Value) or textoANumero(child.Value)
                if num and num > 0 then
                    local tipo = clasificarCampoNumerico(child.Name)
                    if tipo == "mult" and num > 1 and num < 10000 then
                        registrarMult(string.format("X%.2f", num):gsub("%.00$", ""))
                    elseif tipo == "rate" and num >= mejorRateNum then
                        mejorRateNum = num
                        mejorRateTxt = formatearNumeroCorto(num, true)
                        fuente = "ValueServer"
                    elseif tipo == "price" and num >= mejorBuyNum then
                        mejorBuyNum = num
                        mejorBuyTxt = formatearNumeroCorto(num, false)
                    end
                end
            end
        end
    end

    -- 1. Revisar el BillboardGui propio del huevo
    if guiHuevo then
        revisarInstanciaDirecta(guiHuevo, true)
    end

    -- 2. Revisar solo atributos e hijos directos del modelo/parte del huevo (NUNCA subir a carpetas padre)
    if entidadMundo and entidadMundo ~= workspace then
        revisarInstanciaDirecta(entidadMundo, false)
        for _, child in ipairs(entidadMundo:GetChildren()) do
            if child:IsA("BillboardGui") and child.Enabled and child ~= guiHuevo then
                revisarInstanciaDirecta(child, true)
            end
        end
    end

    -- 3. Si el cartel del huevo no mostraba $/s (ej: solo mostraba costo de compra o nombre), buscar $/s real en ServerDB
    local displayFinal = mejorRateTxt
    local numFinal = mejorRateNum

    if numFinal == 0 then
        local ctxStr = table.concat(textosLeidos, " ")
        local dbTxt, dbNum, dbMult, dbFuente = consultarRateEnServerDB(nombreVisible, kwMatch, mejorMultNum, ctxStr)
        if dbNum > 0 then
            displayFinal = dbTxt
            numFinal = dbNum
            fuente = dbFuente or "ServerDB"
            if dbMult > mejorMultNum then
                mejorMultNum = dbMult
                mejorMultTxt = string.format("X%.2f", dbMult):gsub("%.00$", "")
            end
        elseif mejorBuyTxt and mejorBuyNum > 0 then
            -- Mostrar claramente como Costo en lugar de inventar $/s
            displayFinal = "Costo: " .. mejorBuyTxt
            numFinal = 0
            fuente = "CostoHuevo"
        end
    end

    local rawResumen = table.concat(textosLeidos, " | ")
    if #rawResumen > 120 then
        rawResumen = string.sub(rawResumen, 1, 117) .. "..."
    end

    return (displayFinal or "$0/s"), numFinal, (mejorMultTxt or "X1.00"), fuente, rawResumen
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

-- Coincidencia precisa de pet (evita falsos positivos con carteles descriptivos largos)
local function coincideNombrePet(texto, keywordsLower)
    local limpio = limpiarRichText(texto)
    if limpio == "" or #limpio > 46 then
        return nil
    end
    local lower = string.lower(limpio)
    -- Descartar títulos de zona o frases descriptivas de tablero
    if string.find(lower, "chance", 1, true) or string.find(lower, "unlock", 1, true)
        or string.find(lower, "collect", 1, true) or string.find(lower, "index", 1, true)
        or string.find(lower, "%", 1, true) then
        return nil
    end

    for _, kw in ipairs(keywordsLower) do
        if lower == kw then
            return kw
        end
        -- Permitir prefijos/sufijos cortos como "Golden Archangel" o "Archangel Egg"
        local padded = " " .. lower .. " "
        local kwPad = " " .. kw .. " "
        if string.find(padded, kwPad, 1, true) then
            return kw
        end
    end
    return nil
end

local function obtenerEntidadHuevoValida(obj, guiPadre, adorneeOverride)
    local gui = guiPadre
    if not gui and obj then
        gui = obj:FindFirstAncestorWhichIsA("BillboardGui")
    end

    -- Si viene de un BillboardGui, debe estar habilitado y anclado a una pieza/modelo visible en workspace
    if gui then
        if not gui.Enabled then return nil, nil end
        local target = adorneeOverride or gui.Adornee or gui.Parent
        if not target or not target:IsDescendantOf(workspace) then return nil, nil end
        if esObjetivoNoValido(target) then return nil, nil end

        local modelo = target:IsA("Model") and target or target:FindFirstAncestorOfClass("Model")
        if modelo == workspace then modelo = nil end
        local entidad = modelo or target
        if esObjetivoNoValido(entidad) then return nil, nil end
        return entidad, gui
    end

    -- Si viene de un Model en workspace, exigir que tenga un BillboardGui activo (así se descartan estatuas y decoraciones)
    if obj and obj:IsA("Model") and obj ~= workspace then
        if esObjetivoNoValido(obj) then return nil, nil end
        local bb = obj:FindFirstChildWhichIsA("BillboardGui", true)
        if bb and bb.Enabled then
            return obj, bb
        end
    end

    return nil, nil
end

local function escanearMapaInstantaneo(orden)
    if not dbServidorListo then
        construirBaseDatosServidor(false)
    end

    local encontrados = {}
    local yaRegistrados = {}
    local keywordsLower = prepararKeywordsLower(orden.keywords)
    local minPrice = orden.minPrice or 0

    local function evaluar(obj, adorneeOverride)
        if not obj or obj:IsA("Terrain") or obj:IsA("Camera") then return end

        local petMatch = nil
        local nombreVisible = nil

        if obj:IsA("TextLabel") then
            if obj.Visible and obj.Text ~= "" then
                petMatch = coincideNombrePet(obj.Text, keywordsLower)
                if petMatch then
                    nombreVisible = limpiarRichText(obj.Text)
                end
            end
        elseif obj:IsA("Model") then
            petMatch = coincideNombrePet(obj.Name, keywordsLower)
            if petMatch then
                nombreVisible = obj.Name
            end
        end

        if not petMatch then return end

        local guiPadre = obj:FindFirstAncestorWhichIsA("BillboardGui")
        local entidad, guiHuevo = obtenerEntidadHuevoValida(obj, guiPadre, adorneeOverride)
        if not entidad then return end

        local clave = obtenerIdUnico(entidad) .. "_" .. petMatch
        if yaRegistrados[clave] then return end

        local precioTxt, precioNum, multTxt, fuentePrecio, rawTexto = extraerDatosHuevoPreciso(
            entidad,
            guiHuevo,
            nombreVisible,
            petMatch
        )

        if minPrice > 0 and precioNum < minPrice then
            return
        end

        yaRegistrados[clave] = true
        table.insert(encontrados, {
            pet = nombreVisible or petMatch,
            precio = precioTxt,
            multiplicador = multTxt,
            precioNum = precioNum,
            fuente = fuentePrecio,
            ruta = entidad:GetFullName(),
            rawTexto = rawTexto,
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
                and gui:IsA("BillboardGui")
                and gui.Enabled
                and gui.Adornee
                and gui.Adornee:IsDescendantOf(workspace) then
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
                local gui = obj:FindFirstAncestorWhichIsA("BillboardGui")
                if gui and gui.Enabled and gui.Adornee and gui.Adornee:IsDescendantOf(workspace) then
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

construirBaseDatosServidor(true)
procesarComandosControl()

while ejecucionActiva do
    local nombrePet = estadoActual.pet == "ALL" and ("Todas (" .. #estadoActual.keywords .. ")") or estadoActual.pet
    local etiquetaObjetivo = estadoActual.mundo .. " - " .. estadoActual.zona .. " - " .. nombrePet

    if estadoActual.action == "start" then
        if not saltando then
            stats.escaneados = (stats.escaneados or 0) + 1
            guardarJsonLocal(ARCHIVO_STATS, stats)

            actualizarHUD(
                "Estado: INICIAR - Escaneando (" .. tostring(totalEntradasServerDB) .. " precios DB)...",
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
            "Estado: DETENIDO (" .. tostring(totalEntradasServerDB) .. " precios DB cargados)",
            "Objetivo: " .. etiquetaObjetivo,
            "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. (stats.escaneados or 0)
        )
        task.wait(0.5)
    end
end

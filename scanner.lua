-- ============================================================================
-- SAE SILENT SCANNER v18 (KG EXACTO DEL HUEVO + SIN $/S + SERVER HOP ANTI-772)
-- ============================================================================

local getEnvFn = type(getgenv) == "function" and getgenv or nil
local envLocal = getEnvFn and getEnvFn() or {}

if type(envLocal.SAE_STOP_COMPLETELY) == "function" then
    pcall(envLocal.SAE_STOP_COMPLETELY, true)
    task.wait(0.15)
end

local refClone = type(cloneref) == "function" and cloneref or function(obj) return obj end

local HttpService = refClone(game:GetService("HttpService"))
local TeleportService = refClone(game:GetService("TeleportService"))
local ReplicatedStorage = refClone(game:GetService("ReplicatedStorage"))
local Players = refClone(game:GetService("Players"))
local UserInputService = refClone(game:GetService("UserInputService"))
local CoreGui = refClone(game:GetService("CoreGui"))
local GuiService = refClone(game:GetService("GuiService"))

local CONFIG = {
    Canal = "sae-huevos-privado-94821",
    UrlScript = "https://raw.githubusercontent.com/criss56785678uu/boottttttt/main/scanner.lua",
    PuentesBase = {
        "http://10.0.2.2:8765",
        "http://192.168.1.7:8765",
        "http://127.0.0.1:8765"
    },
    Archivos = {
        Historial = "sae_visitados_v18.json",
        Servidores = "sae_servers_cache_v18.json",
        Estado = "sae_estado_local_v18.json",
        Stats = "sae_stats_v18.json"
    },
    TimeoutLocalSeg = 2,
    TimeoutApiSeg = 5,
    EsperaMinimaNatural = 1.1,
    EsperaMaximaNatural = 1.7,
    TiempoEsperaSpawn = 2.0,
    IntervaloSyncLocal = 0.5,
    IntervaloSyncCloud = 1.8,
    IntervaloHeartbeatSeg = 8,
    ExpiracionServidorSeg = 86400,
    MaxHistorialServidores = 5000,
    MaxPaginasAPI = 8,
    CacheServidoresSeg = 150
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

local RUNTIME = {
    PlaceId = game.PlaceId,
    saltando = false,
    ejecucionActiva = true,
    idsOrdenesVistas = {},
    listaOrdenesVistas = {},
    bridgeLocalUrl = nil,
    usandoCloudFallback = false,
    ultimoCmdSeqBridge = 0,
    conexionesActivas = {},
    hudGuiInstancia = nil,
    descubriendoEnCurso = false,
    syncEnCurso = false,
    redConectada = false,
    ultimaLatenciaMs = nil,
    detalleRed = "CONECTANDO...",
    forzarEscaneoAhora = false,
    forzarSaltoAhora = false,
    fallosConsecutivosApi = 0
}

math.randomseed(os.time() + math.floor(os.clock() * 10000))

local function registrarConexion(conn)
    if conn then
        table.insert(RUNTIME.conexionesActivas, conn)
    end
    return conn
end

local function esperaNatural()
    local ms = math.random(
        math.floor(CONFIG.EsperaMinimaNatural * 1000),
        math.floor(CONFIG.EsperaMaximaNatural * 1000)
    )
    local fin = os.clock() + (ms / 1000)
    while os.clock() < fin and RUNTIME.ejecucionActiva and not RUNTIME.forzarEscaneoAhora and not RUNTIME.forzarSaltoAhora do
        task.wait(0.08)
    end
end

-- ============================================================================
-- 1. PERSISTENCIA EN TELEPORT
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
if type(envLocal.__sae_boot_v18) == "string" and envLocal.__sae_boot_v18 ~= "" then
    local okB, parsedB = pcall(function()
        return HttpService:JSONDecode(envLocal.__sae_boot_v18)
    end)
    if okB and type(parsedB) == "table" then
        bootPrevio = parsedB
    end
end

local localPlrInit = Players.LocalPlayer
local sufijoCuenta = localPlrInit and tostring(math.abs(localPlrInit.UserId) % 10000) or tostring(math.random(1000, 9999))

local stats = leerJsonLocal(CONFIG.Archivos.Stats, {
    botId = (bootPrevio and bootPrevio.botId) or ("bot-" .. sufijoCuenta .. "-" .. tostring(math.random(10, 99))),
    escaneados = (bootPrevio and tonumber(bootPrevio.escaneados)) or 0,
    encontrados = (bootPrevio and tonumber(bootPrevio.encontrados)) or 0
})
if bootPrevio then
    if bootPrevio.botId then stats.botId = bootPrevio.botId end
    stats.escaneados = math.max(stats.escaneados or 0, tonumber(bootPrevio.escaneados) or 0)
    stats.encontrados = math.max(stats.encontrados or 0, tonumber(bootPrevio.encontrados) or 0)
    if bootPrevio.bridgeLocalUrl then RUNTIME.bridgeLocalUrl = bootPrevio.bridgeLocalUrl end
    if tonumber(bootPrevio.ultimoCmdSeqBridge) then
        RUNTIME.ultimoCmdSeqBridge = tonumber(bootPrevio.ultimoCmdSeqBridge)
    end
end

local estadoActual = leerJsonLocal(CONFIG.Archivos.Estado, {
    action = (bootPrevio and bootPrevio.action) or "start",
    mundo = (bootPrevio and bootPrevio.mundo) or "Mundo 1",
    zona = (bootPrevio and bootPrevio.zona) or "Alien Planet",
    pet = (bootPrevio and bootPrevio.pet) or "ANY",
    anyPet = (bootPrevio and bootPrevio.anyPet == true) or true,
    keywords = (bootPrevio and bootPrevio.keywords) or {},
    minKg = (bootPrevio and tonumber(bootPrevio.minKg)) or 0,
    minMult = (bootPrevio and tonumber(bootPrevio.minMult)) or 0,
    holdOnFind = (bootPrevio and bootPrevio.holdOnFind ~= false) or true,
    lanUrl = (bootPrevio and bootPrevio.lanUrl) or "http://192.168.1.7:8765",
    ultimoTsControl = 0,
    idsVistos = {}
})
if estadoActual.action == "kill" then
    estadoActual.action = "start"
end
estadoActual.action = estadoActual.action or "start"
estadoActual.minKg = tonumber(estadoActual.minKg) or 0
estadoActual.minMult = tonumber(estadoActual.minMult) or 0
estadoActual.holdOnFind = (estadoActual.holdOnFind ~= false)
estadoActual.ultimoTsControl = tonumber(estadoActual.ultimoTsControl) or 0

if type(estadoActual.idsVistos) == "table" then
    for _, id in ipairs(estadoActual.idsVistos) do
        RUNTIME.idsOrdenesVistas[tostring(id)] = true
        table.insert(RUNTIME.listaOrdenesVistas, tostring(id))
    end
end

local function registrarOrdenVista(msgId)
    RUNTIME.idsOrdenesVistas[msgId] = true
    table.insert(RUNTIME.listaOrdenesVistas, msgId)
    while #RUNTIME.listaOrdenesVistas > 40 do
        local viejo = table.remove(RUNTIME.listaOrdenesVistas, 1)
        if viejo then
            RUNTIME.idsOrdenesVistas[viejo] = nil
        end
    end
    estadoActual.idsVistos = RUNTIME.listaOrdenesVistas
end

local function limpiarAutoEjecucion()
    envLocal.__sae_boot_v18 = nil
    if type(writefile) == "function" then
        pcall(function()
            writefile("autoexec/sae_autoboot.lua", "-- SAE Bot detenido por completo\n")
        end)
    end
    if type(delfile) == "function" and type(isfile) == "function" and isfile("autoexec/sae_autoboot.lua") then
        pcall(delfile, "autoexec/sae_autoboot.lua")
    end
end

local function asegurarAutoEjecucion()
    if not RUNTIME.ejecucionActiva or estadoActual.action == "kill" then
        limpiarAutoEjecucion()
        return
    end

    local bootJson = HttpService:JSONEncode({
        botId = stats.botId,
        escaneados = stats.escaneados or 0,
        encontrados = stats.encontrados or 0,
        bridgeLocalUrl = RUNTIME.bridgeLocalUrl,
        ultimoCmdSeqBridge = RUNTIME.ultimoCmdSeqBridge,
        lanUrl = estadoActual.lanUrl,
        action = estadoActual.action or "start",
        mundo = estadoActual.mundo,
        zona = estadoActual.zona,
        pet = estadoActual.pet,
        anyPet = estadoActual.anyPet,
        keywords = estadoActual.keywords,
        minKg = estadoActual.minKg,
        minMult = estadoActual.minMult,
        holdOnFind = estadoActual.holdOnFind
    })

    local loaderCode = string.format(
        'if type(getgenv)=="function" then getgenv().__sae_boot_v18=%q end;pcall(function() loadstring(game:HttpGet(%q .. "?t=" .. tostring(os.time())))() end)',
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
-- 2. DETENCIÓN TOTAL DEL SCRIPT (KILL SWITCH)
-- ============================================================================
local NET = {}
local SCANNER = {}
local HOPPER = {}

local function detenerCompletamente(silencioso)
    if not RUNTIME.ejecucionActiva and silencioso then return end
    RUNTIME.ejecucionActiva = false
    RUNTIME.saltando = false
    estadoActual.action = "kill"

    pcall(function()
        TeleportService:TeleportCancel()
    end)

    limpiarAutoEjecucion()

    for _, conn in ipairs(RUNTIME.conexionesActivas) do
        pcall(function() conn:Disconnect() end)
    end
    RUNTIME.conexionesActivas = {}

    if RUNTIME.hudGuiInstancia then
        pcall(function() RUNTIME.hudGuiInstancia:Destroy() end)
        RUNTIME.hudGuiInstancia = nil
    end

    if not silencioso and type(NET.enviarPaqueteHibrido) == "function" then
        task.spawn(function()
            NET.enviarPaqueteHibrido({
                type = "bot_disconnected",
                botId = stats.botId,
                jobId = tostring(game.JobId),
                placeId = tostring(RUNTIME.PlaceId),
                hora = os.date("%H:%M:%S")
            }, 1)
        end)
    end
end

envLocal.SAE_STOP_COMPLETELY = detenerCompletamente
_G.SAE_STOP_COMPLETELY = detenerCompletamente

-- ============================================================================
-- 3. MINI-HUD INFERIOR IZQUIERDO (CON BOTONES SCAN Y HOP)
-- ============================================================================
local uiLabels = {}

local function aplicarEstadoRedEnHUD()
    if not uiLabels.titulo or not RUNTIME.ejecucionActiva then return end
    if RUNTIME.redConectada then
        local sufijo = RUNTIME.ultimaLatenciaMs and (" (" .. tostring(RUNTIME.ultimaLatenciaMs) .. "ms)") or ""
        local via = RUNTIME.bridgeLocalUrl and "BRIDGE" or "CLOUD"
        uiLabels.titulo.Text = "SAE [" .. stats.botId .. "] | " .. via .. sufijo
        uiLabels.titulo.TextColor3 = Color3.fromRGB(110, 231, 183)
    else
        uiLabels.titulo.Text = "SAE [" .. stats.botId .. "] | " .. (RUNTIME.detalleRed or "CONECTANDO...")
        uiLabels.titulo.TextColor3 = Color3.fromRGB(252, 211, 77)
    end
end

local function obtenerContenedorUISeguro()
    if type(gethui) == "function" then
        local ok, hui = pcall(gethui)
        if ok and hui then
            return hui
        end
    end
    return CoreGui
end

local function crearMiniHUD()
    task.spawn(function()
        local contenedor = obtenerContenedorUISeguro()
        if not contenedor or not RUNTIME.ejecucionActiva then return end

        local viejo = contenedor:FindFirstChild("SAE_SilentHUD_v18")
        if viejo then pcall(function() viejo:Destroy() end) end

        local gui = Instance.new("ScreenGui")
        gui.Name = "SAE_SilentHUD_v18"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = false
        gui.DisplayOrder = 1
        RUNTIME.hudGuiInstancia = gui

        local panel = Instance.new("Frame")
        panel.Name = "MainFrame"
        panel.Size = UDim2.new(0, 385, 0, 80)
        panel.Position = UDim2.new(0, 14, 1, -94)
        panel.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
        panel.BackgroundTransparency = 0.08
        panel.BorderSizePixel = 0
        panel.Active = true
        panel.Parent = gui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = panel

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(56, 189, 248)
        stroke.Thickness = 1.2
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
        titulo.Size = UDim2.new(1, -182, 1, 0)
        titulo.Position = UDim2.new(0, 10, 0, 0)
        titulo.BackgroundTransparency = 1
        titulo.TextXAlignment = Enum.TextXAlignment.Left
        titulo.Font = Enum.Font.Code
        titulo.TextSize = 11
        titulo.TextColor3 = Color3.fromRGB(252, 211, 77)
        titulo.Text = "SAE [" .. stats.botId .. "] | CONECTANDO..."
        titulo.Parent = topBar
        uiLabels.titulo = titulo
        aplicarEstadoRedEnHUD()

        local btnHop = Instance.new("TextButton")
        btnHop.Size = UDim2.new(0, 34, 0, 16)
        btnHop.Position = UDim2.new(1, -176, 0.5, -8)
        btnHop.BackgroundColor3 = Color3.fromRGB(139, 92, 246)
        btnHop.TextColor3 = Color3.fromRGB(255, 255, 255)
        btnHop.Font = Enum.Font.Code
        btnHop.TextSize = 10
        btnHop.Text = "HOP"
        btnHop.BorderSizePixel = 0
        btnHop.Parent = topBar

        local btnHopCorner = Instance.new("UICorner")
        btnHopCorner.CornerRadius = UDim.new(0, 5)
        btnHopCorner.Parent = btnHop

        btnHop.MouseButton1Click:Connect(function()
            RUNTIME.saltando = false
            RUNTIME.forzarSaltoAhora = true
        end)

        local btnScan = Instance.new("TextButton")
        btnScan.Size = UDim2.new(0, 38, 0, 16)
        btnScan.Position = UDim2.new(1, -138, 0.5, -8)
        btnScan.BackgroundColor3 = Color3.fromRGB(59, 130, 246)
        btnScan.TextColor3 = Color3.fromRGB(255, 255, 255)
        btnScan.Font = Enum.Font.Code
        btnScan.TextSize = 10
        btnScan.Text = "SCAN"
        btnScan.BorderSizePixel = 0
        btnScan.Parent = topBar

        local btnScanCorner = Instance.new("UICorner")
        btnScanCorner.CornerRadius = UDim.new(0, 5)
        btnScanCorner.Parent = btnScan

        btnScan.MouseButton1Click:Connect(function()
            RUNTIME.forzarEscaneoAhora = true
        end)

        local btnRun = Instance.new("TextButton")
        btnRun.Size = UDim2.new(0, 48, 0, 16)
        btnRun.Position = UDim2.new(1, -96, 0.5, -8)
        btnRun.BackgroundColor3 = estadoActual.action == "start" and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(245, 158, 11)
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
            guardarJsonLocal(CONFIG.Archivos.Estado, estadoActual)
            asegurarAutoEjecucion()
            btnRun.Text = estadoActual.action == "start" and "ACTIVO" or "PAUSA"
            btnRun.BackgroundColor3 = estadoActual.action == "start" and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(245, 158, 11)
        end)

        local minimizado = false
        local btnMin = Instance.new("TextButton")
        btnMin.Size = UDim2.new(0, 20, 0, 16)
        btnMin.Position = UDim2.new(1, -45, 0.5, -8)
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

        local btnKill = Instance.new("TextButton")
        btnKill.Size = UDim2.new(0, 20, 0, 16)
        btnKill.Position = UDim2.new(1, -22, 0.5, -8)
        btnKill.BackgroundColor3 = Color3.fromRGB(239, 68, 68)
        btnKill.TextColor3 = Color3.fromRGB(255, 255, 255)
        btnKill.Font = Enum.Font.Code
        btnKill.TextSize = 11
        btnKill.Text = "X"
        btnKill.BorderSizePixel = 0
        btnKill.Parent = topBar

        local btnKillCorner = Instance.new("UICorner")
        btnKillCorner.CornerRadius = UDim.new(0, 5)
        btnKillCorner.Parent = btnKill

        btnKill.MouseButton1Click:Connect(function()
            detenerCompletamente(false)
        end)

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

        uiLabels.estado = crearLinea(0, Color3.fromRGB(125, 211, 252), "Analizando KG de huevos...")
        uiLabels.objetivo = crearLinea(17, Color3.fromRGB(226, 232, 240), "Objetivo: " .. (estadoActual.anyPet and "CUALQUIER HUEVO (KG)" or estadoActual.pet))
        uiLabels.metricas = crearLinea(34, Color3.fromRGB(148, 163, 184), "Server: " .. string.sub(game.JobId, 1, 8))

        btnMin.MouseButton1Click:Connect(function()
            minimizado = not minimizado
            body.Visible = not minimizado
            panel.Size = minimizado and UDim2.new(0, 385, 0, 22) or UDim2.new(0, 385, 0, 80)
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

        pcall(function()
            gui.Parent = contenedor
        end)
    end)
end

crearMiniHUD()

local function actualizarHUD(estado, objetivo, metricas)
    if not RUNTIME.ejecucionActiva then return end
    aplicarEstadoRedEnHUD()
    if estado and uiLabels.estado then uiLabels.estado.Text = estado end
    if objetivo and uiLabels.objetivo then uiLabels.objetivo.Text = objetivo end
    if metricas and uiLabels.metricas then uiLabels.metricas.Text = metricas end
    if uiLabels.btnRun then
        uiLabels.btnRun.Text = estadoActual.action == "start" and "ACTIVO" or "PAUSA"
        uiLabels.btnRun.BackgroundColor3 = estadoActual.action == "start" and Color3.fromRGB(16, 185, 129) or Color3.fromRGB(245, 158, 11)
    end
end

-- ============================================================================
-- 4. CAPA DE RED HÍBRIDA PARALELA
-- ============================================================================
do
    local listaReq = {}
    if type(request) == "function" then table.insert(listaReq, request) end
    if type(http_request) == "function" then table.insert(listaReq, http_request) end
    if type(http) == "table" and type(http.request) == "function" then table.insert(listaReq, http.request) end
    if type(syn) == "table" and type(syn.request) == "function" then table.insert(listaReq, syn.request) end
    if type(fluxus) == "table" and type(fluxus.request) == "function" then table.insert(listaReq, fluxus.request) end

    function NET.llamarRequest(opciones, timeoutSeg)
        opciones.Timeout = timeoutSeg or CONFIG.TimeoutLocalSeg
        for _, fn in ipairs(listaReq) do
            local ok, res = pcall(fn, opciones)
            if ok and type(res) == "table" then
                return true, res
            end
        end
        return false, "Sin request()"
    end

    function NET.urlSinCache(url)
        local sep = string.find(url, "?", 1, true) and "&" or "?"
        return url .. sep .. "_t=" .. tostring(os.time()) .. tostring(math.random(1000, 9999))
    end

    function NET.esRespuestaExitosa(res)
        if type(res) ~= "table" then return false, 0 end
        local code = tonumber(res.StatusCode or res.status_code or res.Status) or 0
        local flagOk = (res.Success == true or res.success == true)
        if (code >= 200 and code < 300) or (flagOk and code == 0) then
            return true, (code > 0 and code or 200)
        end
        return false, code
    end

    function NET.obtenerTextoHttp(url, evitarCache, timeoutSeg)
        local destino = evitarCache and NET.urlSinCache(url) or url

        local okReq, resReq = NET.llamarRequest({
            Url = destino,
            Method = "GET"
        }, timeoutSeg)
        if okReq and type(resReq) == "table" then
            local exito, code = NET.esRespuestaExitosa(resReq)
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

    function NET.enviarJsonSync(url, datosTabla, maxIntentos, timeoutSeg)
        local intentos = maxIntentos or 1
        local payload = HttpService:JSONEncode(datosTabla)

        for intento = 1, intentos do
            local inicio = os.clock()
            local okReq, resReq = NET.llamarRequest({
                Url = url,
                Method = "POST",
                Headers = {
                    ["Content-Type"] = "application/json"
                },
                Body = payload
            }, timeoutSeg)
            if okReq and type(resReq) == "table" then
                local exito = NET.esRespuestaExitosa(resReq)
                if exito then
                    return true, math.floor((os.clock() - inicio) * 1000), (resReq.Body or resReq.body)
                end
            end
            if intento < intentos then
                task.wait(0.15 * intento)
            end
        end

        return false, 0, nil
    end

    function NET.marcarEstadoRed(conectado, latenciaMs, detalle)
        RUNTIME.redConectada = conectado
        RUNTIME.ultimaLatenciaMs = latenciaMs
        RUNTIME.detalleRed = detalle
        aplicarEstadoRedEnHUD()
    end

    function NET.descubrirPuenteLocal()
        if RUNTIME.bridgeLocalUrl then
            local body = NET.obtenerTextoHttp(RUNTIME.bridgeLocalUrl .. "/health", true, CONFIG.TimeoutLocalSeg)
            if body and string.find(body, '"ok":true', 1, true) then
                return RUNTIME.bridgeLocalUrl
            end
            RUNTIME.bridgeLocalUrl = nil
        end

        if RUNTIME.descubriendoEnCurso then
            return nil
        end
        RUNTIME.descubriendoEnCurso = true

        local candidatos = {}
        local vistos = {}
        local function add(u)
            if u and u ~= "" and not vistos[u] then
                vistos[u] = true
                table.insert(candidatos, u)
            end
        end
        add(RUNTIME.bridgeLocalUrl)
        add(estadoActual.lanUrl)
        for _, b in ipairs(CONFIG.PuentesBase) do
            add(b)
        end

        local encontrado = nil
        for _, base in ipairs(candidatos) do
            task.spawn(function()
                local t0 = os.clock()
                local body = NET.obtenerTextoHttp(base .. "/health", true, CONFIG.TimeoutLocalSeg)
                if body and string.find(body, '"ok":true', 1, true) and not encontrado then
                    encontrado = base
                    RUNTIME.bridgeLocalUrl = base
                    RUNTIME.usandoCloudFallback = false
                    local ms = math.floor((os.clock() - t0) * 1000)
                    NET.marcarEstadoRed(true, ms)
                    asegurarAutoEjecucion()
                end
            end)
        end

        local inicio = os.clock()
        while not encontrado and (os.clock() - inicio) < 1.8 and RUNTIME.ejecucionActiva do
            task.wait(0.05)
        end

        RUNTIME.descubriendoEnCurso = false
        return encontrado
    end

    function NET.enviarPaqueteHibrido(datosTabla, maxIntentos)
        local intentos = maxIntentos or 2
        if RUNTIME.bridgeLocalUrl then
            local okLocal, msLocal = NET.enviarJsonSync(RUNTIME.bridgeLocalUrl .. "/api/bot", datosTabla, intentos, CONFIG.TimeoutLocalSeg)
            if okLocal then
                NET.marcarEstadoRed(true, msLocal)
                return true, msLocal
            end
            RUNTIME.bridgeLocalUrl = nil
        end

        local puente = NET.descubrirPuenteLocal()
        if puente then
            local okLocal, msLocal = NET.enviarJsonSync(puente .. "/api/bot", datosTabla, intentos, CONFIG.TimeoutLocalSeg)
            if okLocal then
                NET.marcarEstadoRed(true, msLocal)
                return true, msLocal
            end
        end

        local okCloud, msCloud = NET.enviarJsonSync(URL_DATOS_CLOUD, datosTabla, 1, CONFIG.TimeoutApiSeg)
        if okCloud then
            RUNTIME.usandoCloudFallback = true
            NET.marcarEstadoRed(true, msCloud)
            return true, msCloud
        end

        NET.marcarEstadoRed(false, nil, "ABRE iniciar.bat")
        return false, 0
    end

    function NET.notificarPresenciaWeb(evento, extra)
        local datos = {
            type = evento or "bot_connect",
            botId = stats.botId,
            jobId = tostring(game.JobId),
            placeId = tostring(RUNTIME.PlaceId),
            escaneados = stats.escaneados or 0,
            encontrados = stats.encontrados or 0,
            serversUnicos = HOPPER.contarVisitadosUnicos(),
            canalBot = RUNTIME.bridgeLocalUrl or "ntfy-cloud",
            actionActual = estadoActual.action,
            zonaActual = estadoActual.zona,
            petActual = estadoActual.anyPet and "ANY (KG)" or estadoActual.pet,
            hora = os.date("%H:%M:%S")
        }
        if type(extra) == "table" then
            for k, v in pairs(extra) do
                datos[k] = v
            end
        end
        task.spawn(function()
            NET.enviarPaqueteHibrido(datos, 2)
        end)
    end

    function NET.aplicarComandoTabla(cmd, latencia)
        if type(cmd) ~= "table" or not cmd.action then return end

        if type(cmd.lanIps) == "table" and #cmd.lanIps > 0 then
            local nuevaLan = "http://" .. tostring(cmd.lanIps[1]) .. ":8765"
            if estadoActual.lanUrl ~= nuevaLan then
                estadoActual.lanUrl = nuevaLan
                guardarJsonLocal(CONFIG.Archivos.Estado, estadoActual)
            end
        end

        local acc = string.lower(tostring(cmd.action))

        if acc == "kill" then
            detenerCompletamente(false)
            return
        elseif acc == "force_scan" then
            RUNTIME.forzarEscaneoAhora = true
            return
        elseif acc == "force_hop" then
            RUNTIME.saltando = false
            RUNTIME.forzarSaltoAhora = true
            return
        elseif acc == "ping" then
            NET.notificarPresenciaWeb("pong", {
                pingId = tostring(cmd.pingId or ""),
                pingMs = latencia,
                selfTest = "KgMode:OK | Unicos:" .. tostring(HOPPER.contarVisitadosUnicos())
            })
        elseif acc == "test_finding" then
            task.spawn(function()
                NET.enviarPaqueteHibrido({
                    type = "hallazgo",
                    isTest = true,
                    testId = tostring(cmd.testId or ""),
                    botId = stats.botId,
                    jobId = tostring(game.JobId),
                    placeId = tostring(RUNTIME.PlaceId),
                    timestamp = os.time(),
                    joinUrl = "roblox://placeId=" .. tostring(RUNTIME.PlaceId) .. "&gameInstanceId=" .. tostring(game.JobId),
                    luaTeleport = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%s, %q, game.Players.LocalPlayer)', tostring(RUNTIME.PlaceId), tostring(game.JobId)),
                    mundo = estadoActual.mundo,
                    zona = estadoActual.zona,
                    hora = os.date("%H:%M:%S"),
                    escaneados = stats.escaneados,
                    hallazgos = {
                        {
                            pet = "Aurora Stag (TEST)",
                            kg = "18.74",
                            kgNum = 18.74,
                            multiplicador = "X3.25",
                            fuente = "KgRead",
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
            estadoActual.anyPet = (cmd.anyPet == true or string.upper(tostring(cmd.pet or "")) == "ANY")
            if tonumber(cmd.minKg) ~= nil then estadoActual.minKg = tonumber(cmd.minKg) end
            if tonumber(cmd.minMult) ~= nil then estadoActual.minMult = tonumber(cmd.minMult) end
            if cmd.holdOnFind ~= nil then estadoActual.holdOnFind = (cmd.holdOnFind == true) end

            if type(cmd.keywords) == "table" and #cmd.keywords > 0 then
                estadoActual.keywords = cmd.keywords
            elseif not estadoActual.anyPet and CATALOGO_DEFECTO[estadoActual.mundo] and CATALOGO_DEFECTO[estadoActual.mundo][estadoActual.zona] then
                if estadoActual.pet == "ALL" then
                    estadoActual.keywords = CATALOGO_DEFECTO[estadoActual.mundo][estadoActual.zona]
                else
                    estadoActual.keywords = { string.lower(estadoActual.pet) }
                end
            end

            if cmd.clearVisited then
                HOPPER.reiniciarHistorialLocal()
            end
            if cmd.refreshServers then
                guardarJsonLocal(CONFIG.Archivos.Servidores, { timestamp = 0, lista = {} })
            end
            guardarJsonLocal(CONFIG.Archivos.Estado, estadoActual)
            asegurarAutoEjecucion()
            NET.notificarPresenciaWeb("cmd_ack", {
                ackAction = acc,
                ackTs = tonumber(cmd.ts) or 0,
                ackMs = latencia
            })
        end
    end

    function NET.procesarComandosControl()
        if RUNTIME.syncEnCurso or not RUNTIME.ejecucionActiva then return end
        RUNTIME.syncEnCurso = true

        pcall(function()
            local puente = NET.descubrirPuenteLocal()
            if puente then
                local t0 = os.clock()
                local queryUrl = puente .. "/api/bot?botId=" .. HttpService:UrlEncode(stats.botId) .. "&sinceSeq=" .. tostring(RUNTIME.ultimoCmdSeqBridge)
                local cuerpo = NET.obtenerTextoHttp(queryUrl, true, CONFIG.TimeoutLocalSeg)
                local latencia = math.floor((os.clock() - t0) * 1000)
                if cuerpo then
                    NET.marcarEstadoRed(true, latencia)
                    local okJ, resp = pcall(function() return HttpService:JSONDecode(cuerpo) end)
                    if okJ and type(resp) == "table" and resp.ok then
                        local seq = tonumber(resp.cmdSeq) or 0
                        if seq > RUNTIME.ultimoCmdSeqBridge and type(resp.cmd) == "table" then
                            RUNTIME.ultimoCmdSeqBridge = seq
                            NET.aplicarComandoTabla(resp.cmd, latencia)
                        end
                        if type(resp.probes) == "table" then
                            for _, probe in ipairs(resp.probes) do
                                NET.aplicarComandoTabla(probe, latencia)
                            end
                        end
                    end
                end
                return
            end

            local t0 = os.clock()
            local cuerpo = NET.obtenerTextoHttp(URL_CONTROL_CLOUD .. "/json?poll=1&since=45s", true, CONFIG.TimeoutApiSeg)
            if not cuerpo then
                NET.marcarEstadoRed(false, nil, "ABRE iniciar.bat")
                return
            end
            local latencia = math.floor((os.clock() - t0) * 1000)
            RUNTIME.usandoCloudFallback = true
            NET.marcarEstadoRed(true, latencia)

            for linea in string.gmatch(cuerpo, "[^\r\n]+") do
                local ok, dato = pcall(function() return HttpService:JSONDecode(linea) end)
                if ok and type(dato) == "table" and dato.event == "message" and dato.message then
                    local msgId = tostring(dato.id or dato.message)
                    if not RUNTIME.idsOrdenesVistas[msgId] then
                        registrarOrdenVista(msgId)
                        guardarJsonLocal(CONFIG.Archivos.Estado, estadoActual)
                        local okMsg, cmd = pcall(function() return HttpService:JSONDecode(dato.message) end)
                        if okMsg and type(cmd) == "table" then
                            NET.aplicarComandoTabla(cmd, latencia)
                        end
                    end
                end
            end
        end)

        RUNTIME.syncEnCurso = false
    end
end

task.spawn(function()
    NET.descubrirPuenteLocal()
    NET.notificarPresenciaWeb("bot_connect")
    local ultimoPing = os.clock()
    while RUNTIME.ejecucionActiva do
        NET.procesarComandosControl()
        if not RUNTIME.ejecucionActiva then break end
        if (os.clock() - ultimoPing) >= CONFIG.IntervaloHeartbeatSeg then
            ultimoPing = os.clock()
            NET.notificarPresenciaWeb("bot_heartbeat")
        end
        task.wait((RUNTIME.bridgeLocalUrl and not RUNTIME.usandoCloudFallback) and CONFIG.IntervaloSyncLocal or CONFIG.IntervaloSyncCloud)
    end
end)

-- ============================================================================
-- 5. ESCÁNER DE KG EXACTO DEL HUEVO (ESTILO v7 + ZERO $/S)
-- ============================================================================
do
    local NOMBRES_UI_EXCLUIDOS = {
        "eggindex", "petindex", "shop", "store", "catalog", "gacha", "collection",
        "leaderboard", "backpack", "startergear"
    }

    local PALABRAS_NO_SON_NOMBRE = {
        "chance", "unlock", "collect", "index", "tienda", "indice", "coloca",
        "common", "uncommon", "rare", "epic", "legendary",
        "mythic", "secret", "godly", "divine", "exclusive", "robux",
        "ready", "hatch", "open", "abrir", "eclosionar", "listo"
    }

    local function limpiarRichText(texto)
        local s = tostring(texto or "")
        s = s:gsub("<[^>]+>", " ")
        s = s:gsub("\n", " ")
        s = s:gsub("%s+", " ")
        return s:match("^%s*(.-)%s*$") or ""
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
                elseif (child:IsA("IntValue") or child:IsA("NumberValue")) and child.Value ~= 0 then
                    return true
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
            if actual:IsA("ScreenGui") or actual:IsA("Backpack") or actual:IsA("StarterGear") then
                return true
            end
            if actual:IsA("Model") and Players:GetPlayerFromCharacter(actual) then
                return true
            end
            if actual ~= workspace and tienePropietarioJugador(actual) then
                return true
            end
            local nombre = string.lower(actual.Name)
            for _, excl in ipairs(NOMBRES_UI_EXCLUIDOS) do
                if string.find(nombre, excl, 1, true) then
                    return true
                end
            end
            actual = actual.Parent
        end
        return false
    end

    local function formatearKgExacto(val)
        local num = tonumber(val)
        if not num or num <= 0 or num > 1000000 then return "", 0 end
        local txt = string.format("%.4f", num):gsub("0+$", ""):gsub("%.$", "")
        return txt, num
    end

    local function parsearNumeroDecimal(texto)
        if type(texto) == "number" then return texto end
        local limpio = limpiarRichText(texto):gsub(",", ".")
        local numStr = string.match(limpio, "(%d+%.?%d*)")
        return tonumber(numStr) or 0
    end

    local function esCampoKg(nombreCampo)
        local n = string.lower(tostring(nombreCampo or ""))
        if n == "" or string.find(n, "max", 1, true) then return false end
        return n == "kg"
            or string.find(n, "kg", 1, true) ~= nil
            or string.find(n, "weight", 1, true) ~= nil
            or string.find(n, "mass", 1, true) ~= nil
            or string.find(n, "peso", 1, true) ~= nil
    end

    local function esCampoMult(nombreCampo)
        local n = string.lower(tostring(nombreCampo or ""))
        if n == "" then return false end
        return string.find(n, "mult", 1, true) ~= nil
            or string.find(n, "boost", 1, true) ~= nil
            or string.find(n, "factor", 1, true) ~= nil
    end

    local function esTextoDeKg(limpio)
        local low = string.lower(limpio)
        if string.find(low, "kg", 1, true) then return true end
        if string.find(low, "weight", 1, true) or string.find(low, "peso", 1, true) then return true end
        if string.match(limpio, "^[%d%.,]+$") then return true end
        return false
    end

    local function esNombreHuevoOPetValido(texto)
        local limpio = limpiarRichText(texto)
        if limpio == "" or #limpio < 2 or #limpio > 46 then
            return false
        end
        if not string.match(limpio, "%a%a") then
            return false
        end
        if string.find(limpio, "%$", 1, true)
            or string.find(limpio, "/s", 1, true)
            or string.find(limpio, "%", 1, true)
            or string.match(limpio, "^[xX]?%s*[%d%.,]+%s*[xXkKgG]*$")
            or string.match(limpio, "[%d%.,]+%s*[kK][gG]") then
            return false
        end
        local lower = string.lower(limpio)
        if lower == "kg" or lower == "egg" or lower == "huevo" then
            return false
        end
        for _, bad in ipairs(PALABRAS_NO_SON_NOMBRE) do
            if lower == bad or string.find(lower, "chance", 1, true) or string.find(lower, "unlock", 1, true) then
                return false
            end
        end
        return true
    end

    local function analizarHuevoCompleto(entidadMundo, guiHuevo, nombreSugerido)
        local mejorKgNum = 0
        local fuenteKg = "BillboardGui"
        local mejorMultNum = 1
        local mejorMultTxt = nil
        local textosLeidos = {}
        local candidatosNombre = {}

        local tieneEtiquetaUnidadKg = false
        local numerosSueltosEnGui = {}

        local function registrarKg(val, fuente)
            local num = tonumber(val)
            if num and num > 0 and num < 1000000 and num > mejorKgNum then
                mejorKgNum = num
                fuenteKg = fuente
            end
        end

        local function registrarMult(mTxt, mVal)
            local n = tonumber(mVal) or (mTxt and tonumber(string.match(mTxt, "([%d%.]+)")))
            if n and n > 1 and n < 10000 and n >= mejorMultNum then
                mejorMultNum = n
                mejorMultTxt = mTxt or (string.format("X%.2f", n):gsub("%.00$", ""))
            end
        end

        local function procesarTextoLabel(txt, nombreLabel)
            local limpio = limpiarRichText(txt)
            if limpio == "" then return end
            table.insert(textosLeidos, limpio)

            -- 1. Detectar multiplicador (X2.5, 3x, etc.)
            local padded = " " .. limpio .. " "
            local m1 = string.match(padded, "[^%a][xX]%s*(%d+%.?%d*)")
            local m2 = string.match(padded, "(%d+%.?%d*)%s*[xX][^%a]")
            local mNum = tonumber(m1 or m2)
            if mNum and mNum > 1 and mNum < 10000 then
                registrarMult(string.format("X%.2f", mNum):gsub("%.00$", ""), mNum)
            end

            -- 2. Detectar KG explícito en el texto (ej: "14.85 kg", "14,85kg", "Weight: 14.85")
            local kgStr = string.match(limpio, "([%d%.,]+)%s*[kK][gG]")
            if kgStr then
                local val = tonumber((kgStr:gsub(",", "."))) or 0
                registrarKg(val, "CartelKG")
            elseif string.find(string.lower(limpio), "weight", 1, true) or string.find(string.lower(limpio), "peso", 1, true) then
                local val = parsearNumeroDecimal(limpio)
                registrarKg(val, "CartelWeight")
            elseif esCampoKg(nombreLabel) then
                local val = parsearNumeroDecimal(limpio)
                registrarKg(val, "LabelKG")
            end

            -- 3. Detectar etiquetas partidas ("14.85" en un label y "kg" en otro label)
            local low = string.lower(limpio)
            if low == "kg" or low == "(kg)" then
                tieneEtiquetaUnidadKg = true
            elseif string.match(limpio, "^[%d%.,]+$") then
                local val = tonumber((limpio:gsub(",", "."))) or 0
                if val > 0 and val < 100000 then
                    table.insert(numerosSueltosEnGui, val)
                end
            end

            -- 4. Recolectar posible nombre de huevo / pet
            if not esTextoDeKg(limpio) and esNombreHuevoOPetValido(limpio) then
                table.insert(candidatosNombre, limpio)
            end
        end

        local function inspeccionarInstancia(inst, recorrerDescendientes)
            if not inst then return end

            -- Revisar Attributes
            local okAttr, attrs = pcall(function() return inst:GetAttributes() end)
            if okAttr and type(attrs) == "table" then
                for k, v in pairs(attrs) do
                    if esCampoKg(k) then
                        local num = tonumber(v) or parsearNumeroDecimal(v)
                        registrarKg(num, "Atributo:" .. tostring(k))
                    elseif esCampoMult(k) then
                        local num = tonumber(v) or parsearNumeroDecimal(v)
                        if num and num > 1 then
                            registrarMult(nil, num)
                        end
                    elseif (string.lower(tostring(k)) == "petname" or string.lower(tostring(k)) == "eggname" or string.lower(tostring(k)) == "displayname") and type(v) == "string" then
                        local cleanAttr = limpiarRichText(v)
                        if esNombreHuevoOPetValido(cleanAttr) then
                            table.insert(candidatosNombre, 1, cleanAttr)
                        end
                    end
                end
            end

            local lista = recorrerDescendientes and inst:GetDescendants() or inst:GetChildren()
            for _, child in ipairs(lista) do
                if child:IsA("TextLabel") or child:IsA("TextButton") or child:IsA("TextBox") then
                    if child.Text ~= "" then
                        procesarTextoLabel(child.Text, child.Name)
                    end
                elseif child:IsA("ValueBase") then
                    if esCampoKg(child.Name) then
                        local num = tonumber(child.Value) or parsearNumeroDecimal(child.Value)
                        registrarKg(num, "Value:" .. child.Name)
                    elseif esCampoMult(child.Name) then
                        local num = tonumber(child.Value) or parsearNumeroDecimal(child.Value)
                        if num and num > 1 then
                            registrarMult(nil, num)
                        end
                    elseif child:IsA("StringValue") and (string.lower(child.Name) == "petname" or string.lower(child.Name) == "eggname") then
                        local cleanVal = limpiarRichText(child.Value)
                        if esNombreHuevoOPetValido(cleanVal) then
                            table.insert(candidatosNombre, 1, cleanVal)
                        end
                    end
                end
            end
        end

        if guiHuevo then
            inspeccionarInstancia(guiHuevo, true)
        end

        if entidadMundo and entidadMundo ~= workspace then
            inspeccionarInstancia(entidadMundo, true)
        end

        -- Si había una etiqueta "kg" separada de un número suelto en el mismo BillboardGui
        if mejorKgNum == 0 and tieneEtiquetaUnidadKg and #numerosSueltosEnGui > 0 then
            for _, n in ipairs(numerosSueltosEnGui) do
                registrarKg(n, "CartelDivididoKG")
            end
        end

        local nombreFinal = nombreSugerido
        if (not nombreFinal or not esNombreHuevoOPetValido(nombreFinal)) and #candidatosNombre > 0 then
            nombreFinal = candidatosNombre[1]
        end
        if (not nombreFinal or nombreFinal == "") and entidadMundo then
            local cleanModelName = limpiarRichText(entidadMundo.Name)
            if esNombreHuevoOPetValido(cleanModelName) then
                nombreFinal = cleanModelName
            else
                nombreFinal = "Huevo (" .. cleanModelName .. ")"
            end
        end

        local kgTxt, kgVal = formatearKgExacto(mejorKgNum)
        local rawResumen = table.concat(textosLeidos, " | ")
        if #rawResumen > 130 then
            rawResumen = string.sub(rawResumen, 1, 127) .. "..."
        end

        return (nombreFinal or "Huevo"), kgTxt, kgVal, (mejorMultTxt or "X1.00"), mejorMultNum, fuenteKg, rawResumen
    end

    local function coincideFiltroNombre(texto, keywordsLower)
        local limpio = limpiarRichText(texto)
        if limpio == "" then return nil end
        local lower = string.lower(limpio)
        for _, kw in ipairs(keywordsLower) do
            if lower == kw then
                return kw
            end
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
            gui = obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui")
        end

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

        if obj and (obj:IsA("Model") or obj:IsA("BasePart")) and obj ~= workspace then
            local modelo = obj:IsA("Model") and obj or obj:FindFirstAncestorOfClass("Model")
            if modelo == workspace then modelo = nil end
            local entidad = modelo or obj
            if esObjetivoNoValido(entidad) then return nil, nil end
            local bb = entidad:FindFirstChildWhichIsA("BillboardGui", true) or entidad:FindFirstChildWhichIsA("SurfaceGui", true)
            return entidad, bb
        end

        return nil, nil
    end

    function SCANNER.escanearMapaSilencioso(orden)
        local encontrados = {}
        local yaRegistrados = setmetatable({}, { __mode = "k" })
        local anyPetMode = (orden.anyPet == true or string.upper(tostring(orden.pet or "")) == "ANY")
        local keywordsLower = {}
        if type(orden.keywords) == "table" then
            for _, k in ipairs(orden.keywords) do
                local s = string.lower(tostring(k))
                if s ~= "" then table.insert(keywordsLower, s) end
            end
        end
        local minKg = tonumber(orden.minKg) or 0
        local minMult = tonumber(orden.minMult) or 0

        local function evaluarEntidad(entidad, guiHuevo, nombreSugerido)
            if not entidad or yaRegistrados[entidad] then return end

            local nombreHuevo, kgTxt, kgVal, multTxt, multNum, fuenteKg, rawTexto = analizarHuevoCompleto(
                entidad,
                guiHuevo,
                nombreSugerido
            )

            -- Si estamos en modo Universal (ANY), exigimos que el huevo tenga KG > 0
            if anyPetMode and kgVal <= 0 then
                return
            end

            -- Si hay filtro de nombre específico, comprobamos que coincida con el nombre del huevo/pet o modelo
            if not anyPetMode and #keywordsLower > 0 then
                local matchNombre = coincideFiltroNombre(nombreHuevo, keywordsLower)
                    or coincideFiltroNombre(entidad.Name, keywordsLower)
                    or coincideFiltroNombre(rawTexto, keywordsLower)
                if not matchNombre then
                    return
                end
            end

            -- Filtro de Peso mínimo en Kg
            if minKg > 0 and kgVal < minKg then
                return
            end

            -- Filtro de Multiplicador mínimo
            if minMult > 0 and multNum < minMult then
                return
            end

            yaRegistrados[entidad] = true
            table.insert(encontrados, {
                pet = nombreHuevo,
                kg = kgTxt ~= "" and kgTxt or "0",
                kgNum = kgVal,
                multiplicador = multTxt,
                fuente = fuenteKg,
                ruta = entidad:GetFullName(),
                rawTexto = rawTexto,
                detalle = orden.zona
            })
        end

        local function evaluarObjeto(obj, adorneeOverride)
            if not obj or obj:IsA("Terrain") or obj:IsA("Camera") then return end

            local esCandidato = false
            local nombreSugerido = nil

            if obj:IsA("TextLabel") or obj:IsA("TextButton") then
                if obj.Text ~= "" then
                    local limpio = limpiarRichText(obj.Text)
                    if string.find(string.lower(limpio), "kg", 1, true)
                        or string.find(string.lower(limpio), "weight", 1, true)
                        or esCampoKg(obj.Name) then
                        esCandidato = true
                    elseif not anyPetMode and coincideFiltroNombre(limpio, keywordsLower) then
                        esCandidato = true
                        nombreSugerido = limpio
                    end
                end
            elseif obj:IsA("ValueBase") and esCampoKg(obj.Name) then
                esCandidato = true
            elseif obj:IsA("Model") or obj:IsA("BasePart") then
                local okA, attrs = pcall(function() return obj:GetAttributes() end)
                if okA and type(attrs) == "table" then
                    for k, _ in pairs(attrs) do
                        if esCampoKg(k) then
                            esCandidato = true
                            break
                        end
                    end
                end
                if not esCandidato and not anyPetMode and coincideFiltroNombre(obj.Name, keywordsLower) then
                    esCandidato = true
                    nombreSugerido = obj.Name
                end
            end

            if not esCandidato then return end

            local guiPadre = obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui")
            local entidad, guiHuevo = obtenerEntidadHuevoValida(obj, guiPadre, adorneeOverride)
            if not entidad then return end

            evaluarEntidad(entidad, guiHuevo, nombreSugerido)
        end

        local function barridoCompleto()
            for _, obj in ipairs(workspace:GetDescendants()) do
                pcall(evaluarObjeto, obj, nil)
            end

            local plr = Players.LocalPlayer
            local pg = plr and plr:FindFirstChild("PlayerGui")
            if pg then
                for _, gui in ipairs(pg:GetDescendants()) do
                    if (gui:IsA("BillboardGui") or gui:IsA("SurfaceGui"))
                        and gui.Enabled
                        and gui.Adornee
                        and gui.Adornee:IsDescendantOf(workspace) then
                        for _, desc in ipairs(gui:GetDescendants()) do
                            pcall(evaluarObjeto, desc, gui.Adornee)
                        end
                    end
                end
            end
        end

        barridoCompleto()

        if #encontrados == 0 then
            local connWs = workspace.DescendantAdded:Connect(function(obj)
                pcall(evaluarObjeto, obj, nil)
            end)
            local inicio = os.clock()
            local ultimoRebarrido = inicio
            while (os.clock() - inicio) < CONFIG.TiempoEsperaSpawn and #encontrados == 0 and RUNTIME.ejecucionActiva do
                task.wait(0.25)
                if (os.clock() - ultimoRebarrido) >= 0.7 then
                    ultimoRebarrido = os.clock()
                    barridoCompleto()
                end
            end
            pcall(function() connWs:Disconnect() end)
        end

        return encontrados
    end
end

-- ============================================================================
-- 6. SERVER HOPPER ZERO-REPEAT (DETECCIÓN INSTANTÁNEA DE ERROR 772 + FALLBACK)
-- ============================================================================
do
    local visitados = leerJsonLocal(CONFIG.Archivos.Historial, {})

    function HOPPER.contarVisitadosUnicos()
        local total = 0
        for _ in pairs(visitados) do
            total = total + 1
        end
        return total
    end

    function HOPPER.limpiarHistorialExpirado()
        local ahora = os.time()
        local listaOrden = {}
        for id, ts in pairs(visitados) do
            if type(ts) ~= "number" or (ahora - ts) > CONFIG.ExpiracionServidorSeg then
                visitados[id] = nil
            else
                table.insert(listaOrden, { id = id, ts = ts })
            end
        end
        if #listaOrden > CONFIG.MaxHistorialServidores then
            table.sort(listaOrden, function(a, b) return a.ts > b.ts end)
            local nuevo = {}
            for i = 1, CONFIG.MaxHistorialServidores do
                nuevo[listaOrden[i].id] = listaOrden[i].ts
            end
            visitados = nuevo
        end
        if tostring(game.JobId) ~= "" then
            visitados[tostring(game.JobId)] = ahora
        end
    end

    function HOPPER.reiniciarHistorialLocal()
        visitados = {}
        if tostring(game.JobId) ~= "" then
            visitados[tostring(game.JobId)] = os.time()
        end
        guardarJsonLocal(CONFIG.Archivos.Historial, visitados)
        guardarJsonLocal(CONFIG.Archivos.Servidores, { timestamp = 0, lista = {} })
    end

    HOPPER.limpiarHistorialExpirado()
    guardarJsonLocal(CONFIG.Archivos.Historial, visitados)

    local function hayErrorTeletransporteActivo()
        local ok, errCode = pcall(function()
            return GuiService:GetErrorCode()
        end)
        if ok and errCode and errCode ~= Enum.ConnectionError.OK then
            return true
        end
        return false
    end

    local function limpiarErrorTeletransporte()
        pcall(function()
            GuiService:ClearError()
        end)
    end

    local function reservarServidorEnPuente(candidatoJobId)
        if not RUNTIME.bridgeLocalUrl then
            return true
        end
        local ok, _, body = NET.enviarJsonSync(RUNTIME.bridgeLocalUrl .. "/api/servers/claim", {
            botId = stats.botId,
            currentJobId = tostring(game.JobId),
            jobId = tostring(candidatoJobId)
        }, 1, CONFIG.TimeoutLocalSeg)
        if ok and type(body) == "string" then
            local okJ, resp = pcall(function() return HttpService:JSONDecode(body) end)
            if okJ and type(resp) == "table" and resp.ok then
                return resp.allowed == true
            end
        end
        return true
    end

    local function rellenarCacheServidoresUnicos()
        HOPPER.limpiarHistorialExpirado()
        local muyLibres = {}
        local holgados = {}
        local vistosEnPagina = {}

        -- Siempre priorizamos "Asc" primero para obtener servidores con más espacio y evitar Error 772
        local ordenes = { "Asc", "Desc" }

        for _, sortOrd in ipairs(ordenes) do
            local cursor = nil
            for _ = 1, CONFIG.MaxPaginasAPI do
                local url = "https://games.roblox.com/v1/games/" .. RUNTIME.PlaceId .. "/servers/Public?sortOrder=" .. sortOrd .. "&excludeFullGames=true&limit=100"
                if cursor then
                    url = url .. "&cursor=" .. HttpService:UrlEncode(cursor)
                end

                local cuerpo = NET.obtenerTextoHttp(url, false, CONFIG.TimeoutApiSeg)
                if not cuerpo then break end

                local okDecode, datos = pcall(function()
                    return HttpService:JSONDecode(cuerpo)
                end)

                if okDecode and type(datos) == "table" and type(datos.data) == "table" then
                    for _, srv in ipairs(datos.data) do
                        local sid = type(srv) == "table" and tostring(srv.id or "") or ""
                        local jugando = tonumber(srv.playing) or 0
                        local maximo = tonumber(srv.maxPlayers) or 0
                        local libres = maximo - jugando
                        local minCuposRequeridos = (maximo <= 4) and 1 or 2

                        if sid ~= ""
                            and #sid >= 20
                            and sid ~= tostring(game.JobId)
                            and not visitados[sid]
                            and not vistosEnPagina[sid]
                            and jugando >= 1
                            and libres >= minCuposRequeridos then
                            vistosEnPagina[sid] = true
                            if libres >= 4 then
                                table.insert(muyLibres, sid)
                            else
                                table.insert(holgados, sid)
                            end
                        end
                    end

                    if (#muyLibres + #holgados) >= 40 or not datos.nextPageCursor then
                        break
                    end
                    cursor = datos.nextPageCursor
                else
                    break
                end
            end

            if (#muyLibres + #holgados) >= 25 then
                break
            end
        end

        local nuevos = {}
        for _, id in ipairs(muyLibres) do table.insert(nuevos, id) end
        for _, id in ipairs(holgados) do table.insert(nuevos, id) end

        if #nuevos > 0 then
            RUNTIME.fallosConsecutivosApi = 0
            guardarJsonLocal(CONFIG.Archivos.Servidores, { timestamp = os.time(), lista = nuevos })
        else
            RUNTIME.fallosConsecutivosApi = (RUNTIME.fallosConsecutivosApi or 0) + 1
        end
        return nuevos
    end

    local function obtenerSiguienteServidorUnico()
        HOPPER.limpiarHistorialExpirado()
        local ahora = os.time()
        local cache = leerJsonLocal(CONFIG.Archivos.Servidores, { timestamp = 0, lista = {} })

        local disponibles = {}
        if (ahora - (cache.timestamp or 0)) < CONFIG.CacheServidoresSeg and type(cache.lista) == "table" then
            for _, id in ipairs(cache.lista) do
                local sid = tostring(id)
                if sid ~= "" and sid ~= tostring(game.JobId) and not visitados[sid] then
                    table.insert(disponibles, sid)
                end
            end
        end

        while #disponibles > 0 do
            local idx = math.random(1, math.min(#disponibles, 12))
            local elegido = table.remove(disponibles, idx)
            visitados[elegido] = os.time()
            guardarJsonLocal(CONFIG.Archivos.Historial, visitados)
            guardarJsonLocal(CONFIG.Archivos.Servidores, { timestamp = cache.timestamp, lista = disponibles })

            if reservarServidorEnPuente(elegido) then
                if #disponibles < 8 then
                    task.spawn(rellenarCacheServidoresUnicos)
                end
                return elegido
            end
        end

        local nuevos = rellenarCacheServidoresUnicos()
        while #nuevos > 0 do
            local idx = math.random(1, math.min(#nuevos, 12))
            local elegido = table.remove(nuevos, idx)
            visitados[elegido] = os.time()
            guardarJsonLocal(CONFIG.Archivos.Historial, visitados)
            guardarJsonLocal(CONFIG.Archivos.Servidores, { timestamp = os.time(), lista = nuevos })

            if reservarServidorEnPuente(elegido) then
                return elegido
            end
        end

        return nil
    end

    function HOPPER.serverHopSilencioso(textoObjetivo, ignorarPausa)
        if RUNTIME.saltando or not RUNTIME.ejecucionActiva then return end
        if not ignorarPausa and estadoActual.action ~= "start" then return end

        RUNTIME.saltando = true
        limpiarErrorTeletransporte()

        local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
        local elegido = obtenerSiguienteServidorUnico()

        if not elegido then
            actualizarHUD(
                "Estado: Buscando servers abiertos...",
                "Objetivo: " .. textoObjetivo,
                "Server: " .. string.sub(game.JobId, 1, 8) .. " | Únicos: " .. tostring(HOPPER.contarVisitadosUnicos())
            )
            task.wait(0.8)
            elegido = obtenerSiguienteServidorUnico()
        end

        if not RUNTIME.ejecucionActiva or (not ignorarPausa and estadoActual.action ~= "start") then
            RUNTIME.saltando = false
            return
        end

        asegurarAutoEjecucion()

        if elegido and elegido ~= tostring(game.JobId) then
            visitados[elegido] = os.time()
            guardarJsonLocal(CONFIG.Archivos.Historial, visitados)

            actualizarHUD(
                "Estado: Saltando a " .. string.sub(elegido, 1, 8) .. "...",
                "Objetivo: " .. textoObjetivo,
                "Server: " .. string.sub(game.JobId, 1, 8) .. " | Únicos: " .. tostring(HOPPER.contarVisitadosUnicos())
            )

            local okTp = pcall(function()
                TeleportService:TeleportToPlaceInstance(RUNTIME.PlaceId, elegido, LocalPlayer)
            end)

            if not okTp then
                RUNTIME.saltando = false
                limpiarErrorTeletransporte()
                task.wait(0.4)
                HOPPER.serverHopSilencioso(textoObjetivo, ignorarPausa)
                return
            end
        elseif RUNTIME.fallosConsecutivosApi >= 2 then
            -- Respaldo automático si la API pública de Roblox limita peticiones (HTTP 429)
            RUNTIME.fallosConsecutivosApi = 0
            actualizarHUD(
                "Estado: Salto directo de respaldo...",
                "Objetivo: " .. textoObjetivo,
                "Server: " .. string.sub(game.JobId, 1, 8) .. " | Únicos: " .. tostring(HOPPER.contarVisitadosUnicos())
            )
            pcall(function()
                TeleportService:Teleport(RUNTIME.PlaceId, LocalPlayer)
            end)
        else
            RUNTIME.saltando = false
            task.wait(1.0)
            if RUNTIME.ejecucionActiva and (ignorarPausa or estadoActual.action == "start") then
                HOPPER.serverHopSilencioso(textoObjetivo, ignorarPausa)
            end
            return
        end

        -- Vigilante rápido (cada 0.35s) para detectar Error 772 al instante y saltar a otro server
        task.spawn(function()
            local tInicio = os.clock()
            while RUNTIME.saltando and RUNTIME.ejecucionActiva and (os.clock() - tInicio) < 4.5 do
                task.wait(0.35)
                if hayErrorTeletransporteActivo() then
                    limpiarErrorTeletransporte()
                    RUNTIME.saltando = false
                    task.wait(0.25)
                    if RUNTIME.ejecucionActiva and (ignorarPausa or estadoActual.action == "start") then
                        HOPPER.serverHopSilencioso(textoObjetivo, ignorarPausa)
                    end
                    return
                end
            end

            if RUNTIME.saltando and RUNTIME.ejecucionActiva then
                limpiarErrorTeletransporte()
                RUNTIME.saltando = false
                if ignorarPausa or estadoActual.action == "start" then
                    HOPPER.serverHopSilencioso(textoObjetivo, ignorarPausa)
                end
            end
        end)
    end
end

registrarConexion(TeleportService.TeleportInitFailed:Connect(function(jugador, teleportResult)
    if jugador == Players.LocalPlayer and RUNTIME.ejecucionActiva then
        pcall(function() GuiService:ClearError() end)
        RUNTIME.saltando = false
        local espera = (teleportResult == Enum.TeleportResult.Flooded) and 2.5 or 0.35
        task.wait(espera)
        if estadoActual.action == "start" and RUNTIME.ejecucionActiva then
            HOPPER.serverHopSilencioso(estadoActual.anyPet and "CUALQUIER HUEVO (KG)" or estadoActual.pet, false)
        end
    end
end))

-- ============================================================================
-- 7. BUCLE PRINCIPAL
-- ============================================================================
if not game:IsLoaded() then
    game.Loaded:Wait()
end

esperaNatural()
NET.procesarComandosControl()

while RUNTIME.ejecucionActiva do
    local nombrePet = estadoActual.anyPet and "CUALQUIER HUEVO"
        or (estadoActual.pet == "ALL" and ("Todas (" .. #estadoActual.keywords .. ")") or estadoActual.pet)
    local filtroKgTxt = (estadoActual.minKg and estadoActual.minKg > 0) and (" >= " .. tostring(estadoActual.minKg) .. "kg") or ""
    local etiquetaObjetivo = nombrePet .. filtroKgTxt

    if RUNTIME.forzarSaltoAhora then
        RUNTIME.forzarSaltoAhora = false
        HOPPER.serverHopSilencioso(etiquetaObjetivo, true)
        task.wait(0.5)
    elseif estadoActual.action == "start" or RUNTIME.forzarEscaneoAhora then
        local fueForzado = RUNTIME.forzarEscaneoAhora
        RUNTIME.forzarEscaneoAhora = false

        if not RUNTIME.saltando then
            stats.escaneados = (stats.escaneados or 0) + 1
            guardarJsonLocal(CONFIG.Archivos.Stats, stats)

            actualizarHUD(
                "Estado: Analizando KG de huevos...",
                "Objetivo: " .. etiquetaObjetivo,
                "Server: " .. string.sub(game.JobId, 1, 8) .. " | Únicos: " .. tostring(HOPPER.contarVisitadosUnicos()) .. " | Hallazgos: " .. (stats.encontrados or 0)
            )

            local resultados = SCANNER.escanearMapaSilencioso(estadoActual)
            if not RUNTIME.ejecucionActiva then break end

            if #resultados > 0 then
                stats.encontrados = (stats.encontrados or 0) + #resultados
                guardarJsonLocal(CONFIG.Archivos.Stats, stats)

                local kgInfo = (resultados[1].kg and resultados[1].kg ~= "") and (resultados[1].kg .. " kg") or "0 kg"
                local retenerServer = (estadoActual.holdOnFind == true) and (not fueForzado)

                actualizarHUD(
                    retenerServer
                        and ("¡ENCONTRADO! " .. resultados[1].pet .. " (" .. kgInfo .. ") - Esperando JOIN")
                        or ("¡ENVIADO (" .. #resultados .. ")! " .. resultados[1].pet .. " (" .. kgInfo .. ")"),
                    "Objetivo: " .. etiquetaObjetivo,
                    "Server: " .. string.sub(game.JobId, 1, 8) .. " | Únicos: " .. tostring(HOPPER.contarVisitadosUnicos()) .. " | Hallazgos: " .. stats.encontrados
                )

                NET.enviarPaqueteHibrido({
                    type = "hallazgo",
                    heldServer = retenerServer,
                    botId = stats.botId,
                    jobId = tostring(game.JobId),
                    placeId = tostring(RUNTIME.PlaceId),
                    timestamp = os.time(),
                    joinUrl = "roblox://placeId=" .. tostring(RUNTIME.PlaceId) .. "&gameInstanceId=" .. tostring(game.JobId),
                    luaTeleport = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%s, %q, game.Players.LocalPlayer)', tostring(RUNTIME.PlaceId), tostring(game.JobId)),
                    mundo = estadoActual.mundo,
                    zona = estadoActual.zona,
                    hora = os.date("%H:%M:%S"),
                    escaneados = stats.escaneados,
                    serversUnicos = HOPPER.contarVisitadosUnicos(),
                    hallazgos = resultados
                }, 3)

                if retenerServer then
                    estadoActual.action = "stop"
                    guardarJsonLocal(CONFIG.Archivos.Estado, estadoActual)
                    asegurarAutoEjecucion()
                end
            elseif fueForzado then
                actualizarHUD(
                    "Scan manual: 0 huevos con esos KG",
                    "Objetivo: " .. etiquetaObjetivo,
                    "Server: " .. string.sub(game.JobId, 1, 8) .. " | Únicos: " .. tostring(HOPPER.contarVisitadosUnicos())
                )
            end

            if not fueForzado and not RUNTIME.forzarSaltoAhora then
                esperaNatural()
                if estadoActual.action == "start" and RUNTIME.ejecucionActiva and not RUNTIME.forzarSaltoAhora then
                    HOPPER.serverHopSilencioso(etiquetaObjetivo, false)
                end
            end
        end
        task.wait(0.6)
    else
        actualizarHUD(
            "Estado: PAUSADO (" .. tostring(HOPPER.contarVisitadosUnicos()) .. " servers únicos)",
            "Objetivo: " .. etiquetaObjetivo,
            "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. (stats.escaneados or 0)
        )
        task.wait(0.6)
    end
end

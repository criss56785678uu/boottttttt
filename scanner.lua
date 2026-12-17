-- ============================================================================
-- SAE SILENT SCANNER v19.1 (MOTOR v7 MEMORIA + KG EXACTO + CALCULADORA 37/60)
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
local CollectionService = refClone(game:GetService("CollectionService"))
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
        Historial = "sae_visitados_v19.json",
        Servidores = "sae_servers_cache_v19.json",
        Estado = "sae_estado_local_v19.json",
        Stats = "sae_stats_v19.json"
    },
    TimeoutLocalSeg = 2,
    TimeoutApiSeg = 5,
    EsperaMinimaNatural = 1.0,
    EsperaMaximaNatural = 1.5,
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
        ["Tundra"] = { "frostbite", "the abominable", "glacierhorn rhino" }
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
if type(envLocal.__sae_boot_v19) == "string" and envLocal.__sae_boot_v19 ~= "" then
    local okB, parsedB = pcall(function()
        return HttpService:JSONDecode(envLocal.__sae_boot_v19)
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

local anyPetInicial = true
if bootPrevio and bootPrevio.anyPet ~= nil then
    anyPetInicial = (bootPrevio.anyPet == true)
end

local holdOnFindInicial = true
if bootPrevio and bootPrevio.holdOnFind ~= nil then
    holdOnFindInicial = (bootPrevio.holdOnFind == true)
end

local estadoActual = leerJsonLocal(CONFIG.Archivos.Estado, {
    action = (bootPrevio and bootPrevio.action) or "start",
    mundo = (bootPrevio and bootPrevio.mundo) or "Mundo 1",
    zona = (bootPrevio and bootPrevio.zona) or "Alien Planet",
    pet = (bootPrevio and bootPrevio.pet) or "ANY",
    anyPet = anyPetInicial,
    keywords = (bootPrevio and bootPrevio.keywords) or {},
    minKg = (bootPrevio and tonumber(bootPrevio.minKg)) or 0,
    minMult = (bootPrevio and tonumber(bootPrevio.minMult)) or 0,
    holdOnFind = holdOnFindInicial,
    lanUrl = (bootPrevio and bootPrevio.lanUrl) or "http://192.168.1.7:8765",
    ultimoTsControl = 0,
    idsVistos = {}
})

if estadoActual.action == "kill" then
    estadoActual.action = "start"
end
estadoActual.action = estadoActual.action or "start"
estadoActual.anyPet = (estadoActual.anyPet == true or string.upper(tostring(estadoActual.pet or "")) == "ANY")
estadoActual.minKg = tonumber(estadoActual.minKg) or 0
estadoActual.minMult = tonumber(estadoActual.minMult) or 0
estadoActual.holdOnFind = (estadoActual.holdOnFind ~= false)
estadoActual.ultimoTsControl = tonumber(estadoActual.ultimoTsControl) or 0
if type(estadoActual.keywords) ~= "table" then
    estadoActual.keywords = {}
end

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
    envLocal.__sae_boot_v19 = nil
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
        'if type(getgenv)=="function" then getgenv().__sae_boot_v19=%q end;pcall(function() loadstring(game:HttpGet(%q .. "?t=" .. tostring(os.time())))() end)',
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
-- 3. MINI-HUD INFERIOR IZQUIERDO
-- ============================================================================
local uiLabels = {}

local function describirObjetivoActual()
    if estadoActual.anyPet then
        return "CUALQUIER HUEVO (KG)"
    end
    if estadoActual.pet == "ALL" then
        return "Zona: " .. tostring(estadoActual.zona) .. " (" .. tostring(#estadoActual.keywords) .. ")"
    end
    if #estadoActual.keywords > 1 then
        return table.concat(estadoActual.keywords, ", ")
    end
    return tostring(estadoActual.pet)
end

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

        local viejo = contenedor:FindFirstChild("SAE_SilentHUD_v19")
        if viejo then pcall(function() viejo:Destroy() end) end

        local gui = Instance.new("ScreenGui")
        gui.Name = "SAE_SilentHUD_v19"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = false
        gui.DisplayOrder = 1
        RUNTIME.hudGuiInstancia = gui

        local panel = Instance.new("Frame")
        panel.Name = "MainFrame"
        panel.Size = UDim2.new(0, 395, 0, 80)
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
        Instance.new("UICorner", btnHop).CornerRadius = UDim.new(0, 5)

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
        Instance.new("UICorner", btnScan).CornerRadius = UDim.new(0, 5)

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
        Instance.new("UICorner", btnRun).CornerRadius = UDim.new(0, 5)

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
        Instance.new("UICorner", btnMin).CornerRadius = UDim.new(0, 5)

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
        Instance.new("UICorner", btnKill).CornerRadius = UDim.new(0, 5)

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

        uiLabels.estado = crearLinea(0, Color3.fromRGB(125, 211, 252), "Analizando memoria KG...")
        uiLabels.objetivo = crearLinea(17, Color3.fromRGB(226, 232, 240), "Objetivo: " .. describirObjetivoActual())
        uiLabels.metricas = crearLinea(34, Color3.fromRGB(148, 163, 184), "Server: " .. string.sub(game.JobId, 1, 8))

        btnMin.MouseButton1Click:Connect(function()
            minimizado = not minimizado
            body.Visible = not minimizado
            panel.Size = minimizado and UDim2.new(0, 395, 0, 22) or UDim2.new(0, 395, 0, 80)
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
            petActual = describirObjetivoActual(),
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
                selfTest = "MemScannerV7+37/60:OK | Obj:" .. describirObjetivoActual()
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
                            pet = "Aurora Stag [Rainbow X3.50 + Aurora X3.20] (TEST)",
                            petBase = "Aurora Stag",
                            kg = "85000",
                            kgNum = 85000,
                            baseRate = 1200000000,
                            baseKg = 8500,
                            ignoreSizeMult = false,
                            variante = "Rainbow",
                            mutaciones = { "Aurora" },
                            mutNombre = "Rainbow + Aurora",
                            mutMult = 5.7,
                            multiplicador = "X10.00",
                            precioCalc = 1200000000 * (10 ^ (37 / 60)) * 5.7,
                            fuente = "SERVER",
                            detalle = estadoActual.zona
                        }
                    }
                }, 2)
            end)
        elseif acc == "start" or acc == "stop" then
            estadoActual.action = acc
            if cmd.mundo then estadoActual.mundo = tostring(cmd.mundo) end
            if cmd.zona then estadoActual.zona = tostring(cmd.zona) end
            if cmd.pet ~= nil then estadoActual.pet = tostring(cmd.pet) end

            if cmd.anyPet ~= nil then
                estadoActual.anyPet = (cmd.anyPet == true)
            else
                estadoActual.anyPet = (string.upper(tostring(estadoActual.pet or "")) == "ANY")
            end

            if tonumber(cmd.minKg) ~= nil then estadoActual.minKg = tonumber(cmd.minKg) end
            if tonumber(cmd.minMult) ~= nil then estadoActual.minMult = tonumber(cmd.minMult) end
            if cmd.holdOnFind ~= nil then estadoActual.holdOnFind = (cmd.holdOnFind == true) end

            if type(cmd.keywords) == "table" and #cmd.keywords > 0 then
                estadoActual.keywords = cmd.keywords
            elseif estadoActual.anyPet then
                estadoActual.keywords = {}
            elseif CATALOGO_DEFECTO[estadoActual.mundo] and CATALOGO_DEFECTO[estadoActual.mundo][estadoActual.zona] and estadoActual.pet == "ALL" then
                estadoActual.keywords = CATALOGO_DEFECTO[estadoActual.mundo][estadoActual.zona]
            elseif estadoActual.pet ~= "" and estadoActual.pet ~= "ALL" and string.upper(tostring(estadoActual.pet)) ~= "ANY" then
                estadoActual.keywords = { string.lower(estadoActual.pet) }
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
-- 5. ESCÁNER EXACTO DE MEMORIA, KG Y CÁLCULO 37/60 (MOTOR v7 + FILTRO ESTRICTO)
-- ============================================================================
do
    local MULTIPLICADORES_NUM = {
        k = 1e3, m = 1e6, b = 1e9, t = 1e12,
        qa = 1e15, qd = 1e15,
        qi = 1e18, qn = 1e18,
        sx = 1e21, sp = 1e24, oc = 1e27, no = 1e30,
        dc = 1e33, de = 1e33, ud = 1e36, dd = 1e39, td = 1e42
    }

    local VARIANTES_SET = {
        silver = "Silver",
        golden = "Golden",
        gold = "Golden",
        rainbow = "Rainbow"
    }

    local function limpiarTexto(t)
        return tostring(t or "")
            :gsub("<[^>]+>", " ")
            :gsub("[\r\n]+", " ")
            :gsub("%s+", " ")
            :match("^%s*(.-)%s*$") or ""
    end

    local function normalizar(t)
        local s = string.lower(limpiarTexto(t))
        s = s:gsub("^eggmodels/", "")
        s = s:gsub("%b[]", " "):gsub("%b()", " ")
        s = s:gsub("[_%-%./\\|!%?:;,'\"#]", " ")
        s = s:gsub("%s+", " ")
        return s:match("^%s*(.-)%s*$") or ""
    end

    local function textoANumero(txt, esPesoKg)
        if type(txt) == "number" then return txt end
        local limpio = string.lower(limpiarTexto(txt))
            :gsub("%$", "")
            :gsub("%+", "")
            :gsub("/sec", "")
            :gsub("/s", "")
            :gsub("kg", "")
            :gsub("[%(%)]", "")
            :gsub("%s+", "")

        local numPart, sufijo = string.match(limpio, "^([%d%.,]+)([a-z]*)$")
        if not numPart then
            numPart, sufijo = string.match(limpio, "([%d%.,]+)([a-z]*)")
        end
        if not numPart then return 0 end

        local _, cantComas = numPart:gsub(",", "")
        local _, cantPuntos = numPart:gsub("%.", "")

        if cantComas == 1 and cantPuntos == 0 then
            local antes, despues = string.match(numPart, "^(%d+),(%d+)$")
            if antes and despues then
                if sufijo ~= "" or #despues ~= 3 or (esPesoKg and tonumber(antes) and tonumber(antes) < 1000) then
                    numPart = antes .. "." .. despues
                else
                    numPart = antes .. despues
                end
            end
        else
            numPart = numPart:gsub(",", "")
        end

        local base = tonumber(numPart)
        if not base then return 0 end
        return base * (MULTIPLICADORES_NUM[sufijo] or 1)
    end

    local function formatearKgExacto(kg)
        local n = tonumber(kg)
        if not n or n <= 0 then return "0", 0 end
        local txt = string.format("%.4f", n):gsub("0+$", ""):gsub("%.$", "")
        return txt, n
    end

    local function formatearMult(mult)
        local n = tonumber(mult)
        if not n or n <= 0 then return "X1.00" end
        return string.format("X%.2f", n)
    end

    local function formatearPrecio(val)
        local num = tonumber(val)
        if not num or num <= 0 then return "$0/s" end
        local res
        if num >= 1e33 then res = string.format("$%.2fDe", num / 1e33):gsub("%.00De", "De")
        elseif num >= 1e30 then res = string.format("$%.2fNo", num / 1e30):gsub("%.00No", "No")
        elseif num >= 1e27 then res = string.format("$%.2fOc", num / 1e27):gsub("%.00Oc", "Oc")
        elseif num >= 1e24 then res = string.format("$%.2fSp", num / 1e24):gsub("%.00Sp", "Sp")
        elseif num >= 1e21 then res = string.format("$%.2fSx", num / 1e21):gsub("%.00Sx", "Sx")
        elseif num >= 1e18 then res = string.format("$%.2fQn", num / 1e18):gsub("%.00Qn", "Qn")
        elseif num >= 1e15 then res = string.format("$%.2fQd", num / 1e15):gsub("%.00Qd", "Qd")
        elseif num >= 1e12 then res = string.format("$%.2fT", num / 1e12):gsub("%.00T", "T")
        elseif num >= 1e9 then res = string.format("$%.2fB", num / 1e9):gsub("%.00B", "B")
        elseif num >= 1e6 then res = string.format("$%.2fM", num / 1e6):gsub("%.00M", "M")
        elseif num >= 1e3 then res = string.format("$%.2fK", num / 1e3):gsub("%.00K", "K")
        else
            res = (num == math.floor(num)) and ("$" .. tostring(math.floor(num))) or string.format("$%.2f", num)
        end
        return res .. "/s"
    end

    local function calcularPrecio37_60(kg, baseRate, baseKg, mutMult, ignoreSizeMult)
        if not (kg and kg > 0 and baseRate and baseRate > 0 and baseKg and baseKg > 0) then
            return 0, 1, 0
        end
        local ratio = kg / baseKg
        local weightMult = 1
        if not ignoreSizeMult then
            if ratio <= 125 then
                weightMult = ratio ^ (37 / 60)
            else
                weightMult = (ratio ^ (2 / 5)) * (125 ^ (13 / 60))
            end
        end
        local rateFinal = baseRate * weightMult * (mutMult or 1)
        return rateFinal, weightMult, ratio
    end

    local function requireSeguro(mod)
        if not mod or not mod:IsA("ModuleScript") or type(require) ~= "function" then return nil end
        local ok, res = pcall(require, mod)
        return ok and res or nil
    end

    -- Base de datos cargada desde ReplicatedStorage (tras game.Loaded)
    local dbInicializada = false
    local dbAssets = {}
    local mutacionesMap = {
        silver = "Silver",
        golden = "Golden",
        gold = "Golden",
        rainbow = "Rainbow",
        aurora = "Aurora",
        frostbite = "Frostbite",
        parasite = "Parasite",
        candycane = "Candycane",
        maple = "Maple",
        wanted = "Wanted",
        arctic = "Arctic",
        scrambled = "Scrambled",
        fractured = "Fractured",
        nitro = "Nitro",
        spectral = "Spectral",
        thunderous = "Thunderous",
        enchanted = "Enchanted",
        abducted = "Abducted",
        blacklisted = "Blacklisted",
        darkmatter = "Dark Matter",
        ["dark matter"] = "Dark Matter",
        musical = "Musical",
        spiritbloom = "Spirit Bloom",
        ["spirit bloom"] = "Spirit Bloom",
        bloom = "Bloom"
    }
    local mutacionMultiplicadores = {
        silver = 1.2,
        golden = 2.5,
        gold = 2.5,
        rainbow = 3.5,
        aurora = 3.2,
        frostbite = 3.0,
        parasite = 3.0,
        candycane = 3.0,
        maple = 2.9,
        wanted = 2.9,
        arctic = 2.8,
        scrambled = 2.75,
        fractured = 2.75,
        nitro = 2.75,
        spectral = 2.75,
        thunderous = 2.75,
        enchanted = 2.75,
        abducted = 2.5,
        blacklisted = 2.5,
        darkmatter = 2.5,
        ["dark matter"] = 2.5,
        musical = 2.5,
        spiritbloom = 2.5,
        ["spirit bloom"] = 2.5,
        bloom = 1.25
    }
    local eggRecordsMod = nil
    local slotIdentityMod = nil
    local areaEggsCtrl = nil
    local areaDropGuiCtrl = nil
    local funcionCalculoRateNativa = nil

    local function inicializarBaseDatosJuego()
        if dbInicializada then return end
        dbInicializada = true

        local function registrarMutacion(nombre, mult)
            if type(nombre) ~= "string" or nombre == "" then return end
            local kl = string.lower(limpiarTexto(nombre))
            local klSinEsp = kl:gsub("[%s_%-]", "")
            if kl == "normal" or kl == "none" or kl == "default" then return end
            mutacionesMap[kl] = nombre
            if klSinEsp ~= "" then mutacionesMap[klSinEsp] = nombre end
            local m = tonumber(mult)
            if m and m > 0 then
                mutacionMultiplicadores[kl] = m
                if klSinEsp ~= "" then mutacionMultiplicadores[klSinEsp] = m end
            end
        end

        local mutFolder = ReplicatedStorage:FindFirstChild("Mutations")
        if mutFolder then
            for _, m in ipairs(mutFolder:GetChildren()) do
                local multAttr = m:GetAttribute("Multiplier") or m:GetAttribute("EarningMultiplier") or m:GetAttribute("RateMultiplier") or m:GetAttribute("CashMultiplier")
                if not multAttr then
                    for _, ch in ipairs(m:GetDescendants()) do
                        if (ch:IsA("NumberValue") or ch:IsA("IntValue")) and ch.Value > 0 and ch.Value <= 100 then
                            multAttr = ch.Value
                            break
                        end
                    end
                end
                registrarMutacion(m.Name, multAttr)
            end
        end

        local dataFolder = ReplicatedStorage:FindFirstChild("Data") or ReplicatedStorage:WaitForChild("Data", 4)
        local sharedFolder = ReplicatedStorage:FindFirstChild("Shared") or ReplicatedStorage:WaitForChild("Shared", 4)

        local function escanearModulosMutaciones(carpeta)
            if not carpeta then return end
            for _, desc in ipairs(carpeta:GetDescendants()) do
                if desc:IsA("ModuleScript") and (string.find(string.lower(desc.Name), "mutat", 1, true) or string.find(string.lower(desc.Name), "trait", 1, true)) then
                    local modMut = requireSeguro(desc)
                    if type(modMut) == "table" then
                        local dir = type(modMut.Directory) == "table" and modMut.Directory or modMut
                        for k, info in pairs(dir) do
                            if type(info) == "table" then
                                local mName = tostring(info._id or info.DisplayName or k)
                                local mVal = info.Multiplier or info.EarningMultiplier or info.RateMultiplier or info.CashMultiplier or info.IncomeMultiplier or info.Value
                                registrarMutacion(mName, mVal)
                            elseif type(info) == "number" then
                                registrarMutacion(tostring(k), info)
                            end
                        end
                    end
                end
            end
        end
        escanearModulosMutaciones(dataFolder)
        escanearModulosMutaciones(sharedFolder)

        local function registrarAsset(clave, reg)
            local n = normalizar(clave)
            if n == "" then return end
            dbAssets[n] = reg
            local sinEgg = n:gsub("%s+egg$", "")
            if sinEgg ~= "" and not dbAssets[sinEgg] then
                dbAssets[sinEgg] = reg
            end
        end

        local assetsMod = requireSeguro(dataFolder and dataFolder:FindFirstChild("Assets"))
        if type(assetsMod) == "table" and type(assetsMod.Directory) == "table" then
            for k, info in pairs(assetsMod.Directory) do
                if type(info) == "table" then
                    local idReal = tostring(info._id or k)
                    local display = tostring(info.DisplayName or idReal)
                    local rate = tonumber(info.EarningRate) or 0
                    local eggTabla = type(info.Egg) == "table" and info.Egg or {}
                    local eggWeightKg = tonumber(eggTabla.WeightKg) or 0
                    local ignoreSizeMult = eggTabla.IgnoreSizeGrowthMultiplier == true
                    local eggName = eggTabla.DisplayName and tostring(eggTabla.DisplayName) or ""
                    local eggModel = eggTabla.ModelName and tostring(eggTabla.ModelName) or ""

                    local reg = {
                        id = idReal,
                        displayName = display,
                        eggName = eggName,
                        earningRate = rate,
                        baseWeightKg = eggWeightKg,
                        ignoreSizeMult = ignoreSizeMult
                    }
                    registrarAsset(idReal, reg)
                    registrarAsset(display, reg)
                    if eggName ~= "" then registrarAsset(eggName, reg) end
                    if eggModel ~= "" then registrarAsset(eggModel, reg) end
                end
            end
        end

        eggRecordsMod = requireSeguro(sharedFolder and sharedFolder:FindFirstChild("EggRecords", true))
        slotIdentityMod = requireSeguro(sharedFolder and sharedFolder:FindFirstChild("AreaEggSlotIdentity", true))

        local ctrlFolder = ReplicatedStorage:FindFirstChild("Ctrl") or ReplicatedStorage:FindFirstChild("Controllers")
        areaEggsCtrl = requireSeguro(ctrlFolder and ctrlFolder:FindFirstChild("AreaEggsController", true))
        areaDropGuiCtrl = requireSeguro(ctrlFolder and ctrlFolder:FindFirstChild("AreaEggDropGuiController", true))

        if sharedFolder then
            for _, desc in ipairs(sharedFolder:GetDescendants()) do
                if desc:IsA("ModuleScript") then
                    local m = requireSeguro(desc)
                    if type(m) == "table" then
                        for fnName, fnVal in pairs(m) do
                            if type(fnVal) == "function" then
                                local fl = string.lower(tostring(fnName))
                                if fl == "earningrate" or fl == "getearningrate" or fl == "calculateearningrate" or fl == "ratepersecond" then
                                    funcionCalculoRateNativa = fnVal
                                    break
                                end
                            end
                        end
                    end
                end
                if funcionCalculoRateNativa then break end
            end
        end
    end

    local function estaHuevoVisibleEnMapa(slot, srvRec)
        if not slot or not slot.Parent then return false end

        if type(srvRec) == "table" then
            local st = srvRec.State or srvRec.state
            if type(st) == "string" then
                local stl = string.lower(st)
                if stl == "claimed" or stl == "empty" or stl == "none" or stl == "despawned" or stl == "carried" or stl == "guardcarried" then
                    return false
                end
            end
            if srvRec.Active == false or srvRec.Visible == false or srvRec.Spawned == false then
                return false
            end
        end

        for _, desc in ipairs(slot:GetDescendants()) do
            if desc:IsA("BasePart") and string.lower(desc.Name) ~= "hitbox" then
                if desc.Transparency < 0.92 then
                    local y = desc.Position.Y
                    if y > -250 and y < 3500 then
                        return true
                    end
                end
            end
        end

        return false
    end

    local cacheTablaRegistros = nil
    local ultimoIntentoBusqueda = 0

    local function resolverSlotDesdeClave(clave, slotsPorId)
        if type(clave) ~= "string" then return nil end
        if slotsPorId[clave] then return slotsPorId[clave] end
        local suf = string.match(clave, ":(.+)$")
        if suf and slotsPorId[suf] then return slotsPorId[suf] end
        return nil
    end

    local function limpiarNombreBaseDeTexto(txt, regAsset)
        local low = string.lower(limpiarTexto(txt))
        if regAsset then
            local candidatos = { regAsset.displayName, regAsset.id, regAsset.eggName }
            for _, c in ipairs(candidatos) do
                if type(c) == "string" and c ~= "" then
                    local cl = string.lower(limpiarTexto(c))
                    local sinEgg = cl:gsub("%s+egg$", "")
                    if cl ~= "" then
                        low = low:gsub(cl:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"), " ")
                    end
                    if sinEgg ~= "" then
                        low = low:gsub(sinEgg:gsub("([%(%)%.%%%+%-%*%?%[%]%^%$])", "%%%1"), " ")
                    end
                end
            end
        end
        return (low:gsub("%s+", " "):match("^%s*(.-)%s*$")) or ""
    end

    local function detectarMutacionesEnTexto(txt, regAsset, destino)
        if type(txt) ~= "string" or txt == "" then return end
        local limpio = limpiarNombreBaseDeTexto(txt, regAsset)
        if limpio == "" then return end
        local pad = " " .. limpio:gsub("[_%-%./\\|!%?:;,'\"#%[%]%(%)]", " "):gsub("%s+", " ") .. " "

        for kMut, nomMut in pairs(mutacionesMap) do
            if string.find(kMut, " ", 1, true) or #kMut >= 4 then
                if string.find(pad, " " .. kMut .. " ", 1, true) then
                    destino[string.lower(nomMut):gsub("[%s_%-]", "")] = nomMut
                end
            end
        end
    end

    local function agregarMutacionNombre(nombreRaw, destino)
        if type(nombreRaw) ~= "string" or nombreRaw == "" then return end
        local kl = string.lower(limpiarTexto(nombreRaw))
        local klSinEsp = kl:gsub("[%s_%-]", "")
        if kl == "" or kl == "normal" or kl == "none" or kl == "default" then return end
        local canon = mutacionesMap[kl] or mutacionesMap[klSinEsp] or limpiarTexto(nombreRaw)
        destino[string.lower(canon):gsub("[%s_%-]", "")] = canon
    end

    local function extraerDatosRecord(tbl, regAsset, visitados, prof)
        if type(tbl) ~= "table" or (prof or 0) > 3 then return nil end
        visitados = visitados or {}
        if visitados[tbl] then return nil end
        visitados[tbl] = true

        local res = {
            rate = nil,
            weight = nil,
            mult = nil,
            mutSet = {},
            mutMult = nil,
            sellPrice = nil
        }

        local baseW = regAsset and regAsset.baseWeightKg or 0
        local baseR = regAsset and regAsset.earningRate or 0

        if type(eggRecordsMod) == "table" then
            if type(eggRecordsMod.WeightLabel) == "function" then
                local okW, wLbl = pcall(eggRecordsMod.WeightLabel, tbl)
                if okW and wLbl then
                    local wNum = textoANumero(wLbl, true)
                    if wNum > 0 then res.weight = wNum end
                end
            end
            if type(eggRecordsMod.DisplayNameWithWeight) == "function" then
                local okDW, dwTxt = pcall(eggRecordsMod.DisplayNameWithWeight, tbl)
                if okDW and type(dwTxt) == "string" and dwTxt ~= "" then
                    if not res.weight then
                        local wStr = string.match(dwTxt, "%(([%d%.,]+)%s*[kK][gG]%)")
                        if wStr then
                            local wNum = textoANumero(wStr, true)
                            if wNum > 0 then res.weight = wNum end
                        end
                    end
                    detectarMutacionesEnTexto(dwTxt, regAsset, res.mutSet)
                end
            end
            if type(eggRecordsMod.DisplayName) == "function" then
                local okD, dTxt = pcall(eggRecordsMod.DisplayName, tbl)
                if okD and type(dTxt) == "string" and dTxt ~= "" then
                    detectarMutacionesEnTexto(dTxt, regAsset, res.mutSet)
                end
            end
            if type(eggRecordsMod.SellPrice) == "function" then
                local okS, sVal = pcall(eggRecordsMod.SellPrice, tbl)
                if okS and tonumber(sVal) and tonumber(sVal) > 0 then
                    res.sellPrice = tonumber(sVal)
                end
            end
        end

        if type(funcionCalculoRateNativa) == "function" then
            local okR, rVal = pcall(funcionCalculoRateNativa, tbl)
            if okR and tonumber(rVal) and tonumber(rVal) > 0 then
                res.rate = tonumber(rVal)
            end
        end

        for k, v in pairs(tbl) do
            local kl = string.lower(tostring(k))
            if type(v) == "number" and v > 0 then
                if kl == "earningrate" or kl == "rate" or kl == "cashpersecond" or kl == "income" or kl == "dps" then
                    res.rate = res.rate or v
                elseif kl == "weightkg" or kl == "weight" or kl == "mass" or kl == "kg" then
                    res.weight = res.weight or v
                elseif kl == "weightmultiplier" or kl == "sizemultiplier" or kl == "multiplier" or kl == "scale" then
                    res.mult = res.mult or v
                elseif kl == "mutationmultiplier" or kl == "mutmultiplier" then
                    res.mutMult = res.mutMult or v
                end
            elseif type(v) == "string" and v ~= "" then
                local vl = string.lower(v)
                local vlSinEsp = vl:gsub("[%s_%-]", "")
                if (kl == "mutation" or kl == "mut" or kl == "variant" or kl == "mutationid" or kl == "trait" or kl == "colorvariant")
                    and vl ~= "normal" and vl ~= "none" and vl ~= "default" then
                    agregarMutacionNombre(v, res.mutSet)
                elseif (mutacionesMap[vl] or mutacionesMap[vlSinEsp]) and kl ~= "id" and kl ~= "_id" and kl ~= "name" and kl ~= "assetid" and kl ~= "displayname" and kl ~= "eggname" and kl ~= "modelname" and kl ~= "ug_replay_baked_id" then
                    agregarMutacionNombre(v, res.mutSet)
                end
            elseif type(v) == "boolean" and v == true then
                local klSinEsp = kl:gsub("[%s_%-]", "")
                if mutacionesMap[kl] or mutacionesMap[klSinEsp] then
                    agregarMutacionNombre(tostring(k), res.mutSet)
                end
            elseif type(v) == "table" then
                if kl == "mutations" or kl == "traits" or kl == "variants" or kl == "appliedmutations" then
                    for mk, mv in pairs(v) do
                        if type(mv) == "string" then
                            agregarMutacionNombre(mv, res.mutSet)
                        elseif type(mk) == "string" and mv == true then
                            agregarMutacionNombre(mk, res.mutSet)
                        end
                    end
                end

                local sub = extraerDatosRecord(v, regAsset, visitados, (prof or 0) + 1)
                if sub then
                    res.rate = res.rate or sub.rate
                    res.weight = res.weight or sub.weight
                    res.mult = res.mult or sub.mult
                    res.mutMult = res.mutMult or sub.mutMult
                    res.sellPrice = res.sellPrice or sub.sellPrice
                    for mk, mv in pairs(sub.mutSet) do
                        res.mutSet[mk] = mv
                    end
                end
            end
        end

        if not res.weight then
            for idx = 1, 8 do
                local val = tbl[idx]
                if type(val) == "number" and val > 0 and baseW > 0 then
                    if val >= (baseW * 0.25) and val <= (baseW * 25) and val ~= baseR then
                        res.weight = val
                        break
                    end
                elseif type(val) == "string" then
                    local vl = string.lower(val)
                    local vlSinEsp = vl:gsub("[%s_%-]", "")
                    if mutacionesMap[vl] or mutacionesMap[vlSinEsp] then
                        agregarMutacionNombre(val, res.mutSet)
                    end
                end
            end
        end

        if res.weight and baseW > 0 and (res.weight < baseW * 0.1 or res.weight > baseW * 250) then
            res.weight = nil
        end

        res.tieneMutaciones = next(res.mutSet) ~= nil
        return res
    end

    local function puntuarTablaDeRegistros(tbl, slotsPorId)
        if type(tbl) ~= "table" then return 0 end
        local score = 0
        local revisados = 0

        for k, v in pairs(tbl) do
            local slotObj = resolverSlotDesdeClave(k, slotsPorId)
            if slotObj and type(v) == "table" then
                revisados = revisados + 1
                local baked = slotObj:GetAttribute("UG_REPLAY_BAKED_ID")
                local norm = type(baked) == "string" and normalizar(baked:gsub("^EggModels/", "")) or ""
                local reg = dbAssets[norm] or dbAssets[norm:gsub("%s+egg$", "")]
                local d = extraerDatosRecord(v, reg)
                if d and (d.weight or d.rate or d.tieneMutaciones or d.sellPrice) then
                    score = score + 10
                end
                if revisados >= 25 then break end
            end
        end

        return score
    end

    local function buscarMejorTablaRegistros(slotsPorId)
        local candidatos = {}
        local vistosTbl = {}

        local function agregarCandidato(tbl)
            if type(tbl) ~= "table" or vistosTbl[tbl] then return end
            vistosTbl[tbl] = true
            local sc = puntuarTablaDeRegistros(tbl, slotsPorId)
            if sc > 0 then
                table.insert(candidatos, { tbl = tbl, score = sc })
            end
        end

        local getUpFn = (type(debug) == "table" and debug.getupvalues) or getupvalues
        local visitadosFn = {}
        local function inspeccionarFn(fn, nivel)
            if type(fn) ~= "function" or visitadosFn[fn] or (nivel or 0) > 3 then return end
            visitadosFn[fn] = true
            local ok, ups = pcall(getUpFn, fn)
            if not ok or type(ups) ~= "table" then return end
            for _, val in pairs(ups) do
                if type(val) == "table" then
                    agregarCandidato(val)
                elseif type(val) == "function" then
                    inspeccionarFn(val, (nivel or 0) + 1)
                end
            end
        end

        if type(getUpFn) == "function" then
            for _, mod in ipairs({ areaEggsCtrl, areaDropGuiCtrl }) do
                if type(mod) == "table" then
                    for _, fn in pairs(mod) do
                        if type(fn) == "function" then
                            inspeccionarFn(fn, 0)
                        end
                    end
                end
            end
        end

        if #candidatos == 0 and type(getgc) == "function" then
            local okGc, gcList = pcall(getgc, true)
            if okGc and type(gcList) == "table" then
                for i = 1, #gcList do
                    agregarCandidato(gcList[i])
                end
            end
        end

        table.sort(candidatos, function(a, b)
            return a.score > b.score
        end)

        return candidatos[1] and candidatos[1].tbl or nil
    end

    local function obtenerRegistrosVivosInstantaneo(slotsPorId, forzarBusqueda)
        local registrosPorSlot = {}
        local totalEncontrados = 0

        local function mapear(tbl)
            if type(tbl) ~= "table" then return 0 end
            local c = 0
            for k, v in pairs(tbl) do
                local slotObj = resolverSlotDesdeClave(k, slotsPorId)
                if slotObj and type(v) == "table" then
                    registrosPorSlot[slotObj] = v
                    c = c + 1
                end
            end
            return c
        end

        if type(cacheTablaRegistros) == "table" then
            totalEncontrados = mapear(cacheTablaRegistros)
            if totalEncontrados > 0 then
                return registrosPorSlot, totalEncontrados
            end
        end

        local ahora = os.clock()
        if not forzarBusqueda and (ahora - ultimoIntentoBusqueda) < 1.2 then
            return registrosPorSlot, 0
        end
        ultimoIntentoBusqueda = ahora

        local mejor = buscarMejorTablaRegistros(slotsPorId)
        if mejor then
            cacheTablaRegistros = mejor
            totalEncontrados = mapear(mejor)
        end

        return registrosPorSlot, totalEncontrados
    end

    local function detectarMutacionesCompletas(modelo, extraSrv, regAsset)
        local mutSet = {}
        if extraSrv and type(extraSrv.mutSet) == "table" then
            for k, v in pairs(extraSrv.mutSet) do
                mutSet[k] = v
            end
        end

        local baseNorm = regAsset and normalizar(regAsset.displayName or ""):gsub("%s+", "") or ""
        local idNorm = regAsset and normalizar(regAsset.id or ""):gsub("%s+", "") or ""

        if modelo then
            local okA, attrs = pcall(function() return modelo:GetAttributes() end)
            if okA and type(attrs) == "table" then
                for k, v in pairs(attrs) do
                    local kl = string.lower(tostring(k))
                    local vl = string.lower(tostring(v))
                    if (kl == "mutation" or kl == "mut" or kl == "variant" or kl == "trait" or kl == "colorvariant")
                        and vl ~= "" and vl ~= "normal" and vl ~= "none" and vl ~= "default" then
                        agregarMutacionNombre(tostring(v), mutSet)
                    elseif (mutacionesMap[kl] or mutacionesMap[kl:gsub("[%s_%-]", "")]) and v == true then
                        agregarMutacionNombre(tostring(k), mutSet)
                    end
                end
            end

            local okT, tags = pcall(function() return CollectionService:GetTags(modelo) end)
            if okT and type(tags) == "table" then
                for _, tg in ipairs(tags) do
                    local tgl = string.lower(tostring(tg))
                    local tgSinEsp = tgl:gsub("[%s_%-]", "")
                    if (mutacionesMap[tgl] or mutacionesMap[tgSinEsp]) and tgSinEsp ~= baseNorm and tgSinEsp ~= idNorm then
                        agregarMutacionNombre(tostring(tg), mutSet)
                    end
                end
            end

            for _, desc in ipairs(modelo:GetDescendants()) do
                local dl = string.lower(desc.Name)
                local dSinEsp = dl:gsub("[%s_%-]", "")
                if (mutacionesMap[dl] or mutacionesMap[dSinEsp]) and dSinEsp ~= baseNorm and dSinEsp ~= idNorm then
                    agregarMutacionNombre(desc.Name, mutSet)
                end
            end
        end

        local varianteNombre = nil
        local varianteMult = 1
        local mutacionesLista = {}
        local nombresMostrar = {}
        local sumaStack = 0

        for k, nom in pairs(mutSet) do
            if VARIANTES_SET[k] then
                local mVal = mutacionMultiplicadores[k] or 1
                if not varianteNombre or mVal > varianteMult then
                    varianteNombre = VARIANTES_SET[k]
                    varianteMult = mVal
                end
            else
                local mVal = mutacionMultiplicadores[k] or mutacionMultiplicadores[string.lower(nom)] or 1
                table.insert(mutacionesLista, nom)
                sumaStack = sumaStack + (mVal - 1)
            end
        end

        table.sort(mutacionesLista)

        if varianteNombre then
            table.insert(nombresMostrar, varianteNombre)
        end
        for _, mNom in ipairs(mutacionesLista) do
            table.insert(nombresMostrar, mNom)
        end

        local multAditivo = 1 + (varianteMult - 1) + sumaStack
        if #nombresMostrar == 0 and extraSrv and extraSrv.mutMult and extraSrv.mutMult > 1 then
            multAditivo = extraSrv.mutMult
        end

        local resumenNombre = (#nombresMostrar > 0) and table.concat(nombresMostrar, " + ") or ""
        return varianteNombre or "", mutacionesLista, resumenNombre, multAditivo
    end

    local function extraerInfoDeGui(gui)
        local rateNum = 0
        local nombreTxt = nil
        local multNum = nil
        local pesoKgNum = nil

        for _, lbl in ipairs(gui:GetDescendants()) do
            if lbl:IsA("TextLabel") or lbl:IsA("TextButton") then
                local tx = limpiarTexto(lbl.ContentText ~= "" and lbl.ContentText or lbl.Text)
                if tx ~= "" then
                    local m = string.match(" " .. tx .. " ", "[^%a][xX]%s*(%d+[%.,]?%d*)")
                    if m then multNum = tonumber((m:gsub(",", "."))) end

                    local w = string.match(string.lower(tx), "([%d%.,]+)%s*kg")
                    if w then
                        local wn = textoANumero(w, true)
                        if wn > 0 then pesoKgNum = wn end
                    end

                    local rawR = string.match(tx, "(%$%s*[%d%.,]+%s*[a-zA-Z]*%s*/%s*[sS][eE]?[cC]?)")
                    if rawR then
                        local cleanR = rawR:gsub("%s+", ""):gsub("/[sS][eE][cC]$", "/s"):gsub("/[sS]$", "/s")
                        local n = textoANumero(cleanR, false)
                        if n > rateNum then
                            rateNum = n
                        end
                    elseif not string.find(tx, "%", 1, true)
                        and not string.match(tx, "^%$")
                        and not string.match(string.lower(tx), "^%(?[%d%.,]+%s*kg%)?$")
                        and #tx >= 3 and #tx <= 42 then
                        nombreTxt = tx
                    end
                end
            end
        end

        if rateNum > 0 or pesoKgNum or multNum then
            return {
                rateNum = rateNum,
                nombre = nombreTxt,
                multNum = multNum,
                pesoKgNum = pesoKgNum
            }
        end
        return nil
    end

    local function mapearBillboardsActivos()
        local mapaPorInstancia = {}
        local function revisar(cont)
            if not cont then return end
            for _, gui in ipairs(cont:GetDescendants()) do
                if (gui:IsA("BillboardGui") or gui:IsA("SurfaceGui")) and gui.Enabled then
                    local info = extraerInfoDeGui(gui)
                    if info then
                        local target = gui.Adornee or gui.Parent
                        if target then
                            mapaPorInstancia[target] = info
                            local modPadre = target:FindFirstAncestorOfClass("Model")
                            if modPadre and modPadre ~= workspace then
                                mapaPorInstancia[modPadre] = info
                            end
                        end
                    end
                end
            end
        end
        revisar(workspace)
        local plr = Players.LocalPlayer
        local pg = plr and plr:FindFirstChild("PlayerGui")
        revisar(pg)
        return mapaPorInstancia
    end

    local function construirKeywordsNorm(orden)
        local listaKw = {}
        local vistosKw = {}

        local function agregarKw(rawStr)
            local n = normalizar(rawStr)
            if n ~= "" and n ~= "any" and n ~= "all" and not vistosKw[n] then
                vistosKw[n] = true
                table.insert(listaKw, n)
            end
        end

        if type(orden.keywords) == "table" and #orden.keywords > 0 then
            for _, k in ipairs(orden.keywords) do
                agregarKw(k)
            end
        elseif orden.pet and orden.pet ~= "" and orden.pet ~= "ALL" and string.upper(tostring(orden.pet)) ~= "ANY" then
            agregarKw(orden.pet)
        end

        return listaKw
    end

    local function coincideConFiltroPagina(candidatosNombre, keywordsNorm)
        if #keywordsNorm == 0 then
            return false
        end

        for _, candRaw in ipairs(candidatosNombre) do
            local cand = normalizar(candRaw)
            if cand ~= "" then
                local candSinEgg = cand:gsub("%s+egg$", "")
                local candPad = " " .. cand .. " "
                for _, kw in ipairs(keywordsNorm) do
                    local kwSinEgg = kw:gsub("%s+egg$", "")
                    if cand == kw or (candSinEgg ~= "" and candSinEgg == kwSinEgg) then
                        return true
                    end
                    local kwPad = " " .. kw .. " "
                    if string.find(candPad, kwPad, 1, true) then
                        return true
                    end
                end
            end
        end

        return false
    end

    function SCANNER.escanearMapaSilencioso(orden)
        inicializarBaseDatosJuego()

        local anyPetMode = (orden.anyPet == true or string.upper(tostring(orden.pet or "")) == "ANY")
        local keywordsNorm = anyPetMode and {} or construirKeywordsNorm(orden)
        local minKg = tonumber(orden.minKg) or 0
        local minMult = tonumber(orden.minMult) or 0

        if not anyPetMode and #keywordsNorm == 0 then
            return {}
        end

        local function ejecutarBarrido(forzarBusquedaMem)
            local encontrados = {}
            local vistos = {}
            local bbMapa = mapearBillboardsActivos()

            local areaSlots = workspace:FindFirstChild("AreaEggSlotsClient")
            local slotsPorId = {}
            if areaSlots then
                for _, slot in ipairs(areaSlots:GetChildren()) do
                    slotsPorId[slot.Name] = slot
                    local sufijo = string.match(slot.Name, ":(.+)$")
                    if sufijo and not slotsPorId[sufijo] then
                        slotsPorId[sufijo] = slot
                    end
                    if type(slotIdentityMod) == "table" and type(slotIdentityMod.SlotKey) == "function" then
                        local okSk, sk = pcall(slotIdentityMod.SlotKey, slot.Name)
                        if okSk and type(sk) == "string" then
                            slotsPorId[sk] = slot
                        end
                    end
                end
            end

            local registrosVivos, totalSrvSync = obtenerRegistrosVivosInstantaneo(slotsPorId, forzarBusquedaMem)

            if areaSlots then
                for _, slot in ipairs(areaSlots:GetChildren()) do
                    pcall(function()
                        local baked = slot:GetAttribute("UG_REPLAY_BAKED_ID")
                        if type(baked) ~= "string" or baked == "" or vistos[slot] then return end

                        local srvRaw = registrosVivos[slot]
                        if not estaHuevoVisibleEnMapa(slot, srvRaw) then
                            return
                        end
                        vistos[slot] = true

                        local raw = baked:gsub("^EggModels/", "")
                        local norm = normalizar(raw)
                        local reg = dbAssets[norm] or dbAssets[norm:gsub("%s+egg$", "")]

                        local extraSrv = type(srvRaw) == "table" and extraerDatosRecord(srvRaw, reg) or nil
                        local extraAttr = extraerDatosRecord(slot:GetAttributes(), reg)

                        local tieneSrvReal = extraSrv and (extraSrv.weight or extraSrv.rate or extraSrv.mult or extraSrv.tieneMutaciones)
                        local tieneAttrReal = extraAttr and (extraAttr.weight or extraAttr.rate or extraAttr.mult or extraAttr.tieneMutaciones)
                        local datos = tieneSrvReal and extraSrv or (tieneAttrReal and extraAttr or nil)

                        local bbInfo = bbMapa[slot]
                        if not bbInfo then
                            for _, desc in ipairs(slot:GetDescendants()) do
                                if bbMapa[desc] then
                                    bbInfo = bbMapa[desc]
                                    break
                                end
                            end
                        end

                        local baseRate = reg and reg.earningRate or 0
                        local baseWeightKg = reg and reg.baseWeightKg or 0
                        local ignoreSizeMult = (reg and reg.ignoreSizeMult == true) or false
                        local varianteNom, mutLista, mutNombre, mutMult = detectarMutacionesCompletas(slot, datos, reg)

                        local multPesoNum = 1.0
                        local pesoKgNum = baseWeightKg
                        local precioServer = 0

                        if datos then
                            if datos.rate and datos.rate > 0 then
                                precioServer = datos.rate
                            end
                            if datos.weight and datos.weight > 0 then
                                pesoKgNum = datos.weight
                                if baseWeightKg > 0 then
                                    multPesoNum = pesoKgNum / baseWeightKg
                                elseif datos.mult and datos.mult > 0 then
                                    multPesoNum = datos.mult
                                end
                            elseif datos.mult and datos.mult > 0 then
                                multPesoNum = datos.mult
                                if baseWeightKg > 0 then
                                    pesoKgNum = baseWeightKg * multPesoNum
                                end
                            end
                        end

                        local fuente = datos and "SERVER" or "BASE"

                        if bbInfo then
                            if bbInfo.rateNum and bbInfo.rateNum > 0 then
                                precioServer = bbInfo.rateNum
                            end
                            if bbInfo.multNum and bbInfo.multNum > 0 then
                                multPesoNum = bbInfo.multNum
                                if baseWeightKg > 0 and (not datos or not datos.weight) then
                                    pesoKgNum = baseWeightKg * multPesoNum
                                end
                            end
                            if bbInfo.pesoKgNum and bbInfo.pesoKgNum > 0 then
                                pesoKgNum = bbInfo.pesoKgNum
                                fuente = "BILLBOARD"
                                if baseWeightKg > 0 then
                                    multPesoNum = pesoKgNum / baseWeightKg
                                end
                            end
                        end

                        local nombreBase = (reg and reg.displayName ~= "" and reg.displayName) or raw
                        local nombreCompleto = nombreBase
                        if mutNombre ~= "" then
                            nombreCompleto = nombreCompleto .. " [" .. mutNombre .. " " .. formatearMult(mutMult) .. "]"
                        end

                        -- 1) Filtro estricto por el huevo/pet colocado en la página web
                        if not anyPetMode then
                            local candidatosNombre = {
                                nombreBase,
                                raw,
                                reg and reg.id or "",
                                reg and reg.eggName or "",
                                bbInfo and bbInfo.nombre or ""
                            }
                            if not coincideConFiltroPagina(candidatosNombre, keywordsNorm) then
                                return
                            end
                        end

                        -- 2) Filtro por Peso mínimo (Kg) colocado en la página web
                        if minKg > 0 and pesoKgNum < minKg then
                            return
                        end

                        -- 3) Filtro por Multiplicador mínimo (X) colocado en la página web
                        if minMult > 0 and multPesoNum < minMult then
                            return
                        end

                        local kgTxt, kgVal = formatearKgExacto(pesoKgNum)
                        local multTxt = formatearMult(multPesoNum)
                        local precioCalc = calcularPrecio37_60(kgVal, baseRate, baseWeightKg, mutMult, ignoreSizeMult)

                        table.insert(encontrados, {
                            pet = nombreCompleto,
                            petBase = nombreBase,
                            kg = kgTxt,
                            kgNum = kgVal,
                            baseRate = baseRate,
                            baseKg = baseWeightKg,
                            ignoreSizeMult = ignoreSizeMult,
                            variante = varianteNom,
                            mutaciones = mutLista,
                            mutNombre = mutNombre,
                            mutMult = mutMult,
                            multiplicador = multTxt,
                            precioCalc = precioCalc,
                            precioCalcTxt = formatearPrecio(precioCalc),
                            precioServer = precioServer,
                            fuente = fuente,
                            ruta = slot:GetFullName(),
                            rawTexto = string.format("%s | %s kg | %s | %s [%s]", nombreCompleto, kgTxt, multTxt, formatearPrecio(precioCalc), fuente),
                            detalle = orden.zona
                        })
                    end)
                end
            end

            table.sort(encontrados, function(a, b)
                return (a.kgNum or 0) > (b.kgNum or 0)
            end)

            return encontrados, totalSrvSync
        end

        local resultados, totalSrvSync = ejecutarBarrido(cacheTablaRegistros == nil)

        if #resultados == 0 then
            local inicio = os.clock()
            while (os.clock() - inicio) < CONFIG.TiempoEsperaSpawn and #resultados == 0 and RUNTIME.ejecucionActiva do
                task.wait(0.45)
                if totalSrvSync == 0 then
                    cacheTablaRegistros = nil
                end
                resultados, totalSrvSync = ejecutarBarrido(totalSrvSync == 0)
            end
        end

        return resultados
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
            HOPPER.serverHopSilencioso(describirObjetivoActual(), false)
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
    local nombrePet = describirObjetivoActual()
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
                "Estado: Leyendo memoria KG...",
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
                    "Scan manual: 0 huevos coincidentes",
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

-- ============================================================================
-- SAE ULTRA-FAST SCANNER (MINI-HUD NO INVASIVO + ARCEUS X Y BOTONES VISIBLES)
-- ============================================================================

local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local CONFIG = {
    Canal = "sae-huevos-privado-94821", -- Debe coincidir con index.html
    UrlScript = "https://raw.githubusercontent.com/criss56785678uu/boottttttt/main/scanner.lua",
    TiempoEsperaSpawn = 0.65,
    IntervaloSyncBg = 0.6,
    MaxHistorial = 160,
    MaxPaginasAPI = 4,
    CacheServidoresSeg = 120
}

local URL_DATOS = "https://ntfy.sh/" .. CONFIG.Canal
local URL_CONTROL = "https://ntfy.sh/" .. CONFIG.Canal .. "-ctrl"

local ARCHIVO_HISTORIAL = "sae_visitados.json"
local ARCHIVO_SERVIDORES = "sae_servers_cache.json"
local ARCHIVO_ESTADO = "sae_estado_local.json"
local ARCHIVO_STATS = "sae_stats.json"

local PlaceId = game.PlaceId
local saltando = false
local ejecucionActiva = true
local render3DActivo = false

-- ============================================================================
-- 1. CONTROL DE RENDERIZADO 3D (MANTIENE UI DEL JUEGO Y ARCEUS X VISIBLES)
-- ============================================================================
local function aplicarEstado3D(activo)
    render3DActivo = activo
    pcall(function()
        RunService:Set3dRenderingEnabled(activo)
    end)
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
-- 2. MINI-HUD COMPACTO EN PLAYERGUI (NO TAPA ARCEUS X NI BOTONES DEL JUEGO)
-- ============================================================================
local uiLabels = {}

local function crearMiniHUD()
    task.spawn(function()
        local plr = Players.LocalPlayer or Players.PlayerAdded:Wait()
        local pg = plr:WaitForChild("PlayerGui", 15)
        if not pg then return end

        local viejo = pg:FindFirstChild("SAE_MiniHUD")
        if viejo then pcall(function() viejo:Destroy() end) end

        local gui = Instance.new("ScreenGui")
        gui.Name = "SAE_MiniHUD"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = false
        gui.DisplayOrder = 1 -- Bajo para que Arceus X y los menús del juego siempre estén encima

        local panel = Instance.new("Frame")
        panel.Name = "Panel"
        panel.Size = UDim2.new(0, 340, 0, 84)
        panel.Position = UDim2.new(0.5, -170, 0, 6)
        panel.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
        panel.BackgroundTransparency = 0.12
        panel.BorderSizePixel = 0
        panel.Active = true
        panel.Parent = gui

        local corner = Instance.new("UICorner")
        corner.CornerRadius = UDim.new(0, 10)
        corner.Parent = panel

        local stroke = Instance.new("UIStroke")
        stroke.Color = Color3.fromRGB(59, 130, 246)
        stroke.Thickness = 1.2
        stroke.Parent = panel

        -- Barra superior del mini-panel (arrastrable)
        local topBar = Instance.new("Frame")
        topBar.Size = UDim2.new(1, 0, 0, 24)
        topBar.BackgroundColor3 = Color3.fromRGB(22, 32, 56)
        topBar.BorderSizePixel = 0
        topBar.Parent = panel

        local topCorner = Instance.new("UICorner")
        topCorner.CornerRadius = UDim.new(0, 10)
        topCorner.Parent = topBar

        local titulo = Instance.new("TextLabel")
        titulo.Size = UDim2.new(1, -110, 1, 0)
        titulo.Position = UDim2.new(0, 10, 0, 0)
        titulo.BackgroundTransparency = 1
        titulo.TextXAlignment = Enum.TextXAlignment.Left
        titulo.Font = Enum.Font.Code
        titulo.TextSize = 11
        titulo.TextColor3 = Color3.fromRGB(147, 197, 253)
        titulo.Text = "SAE BOT | CONECTANDO..."
        titulo.Parent = topBar
        uiLabels.titulo = titulo

        -- Botón toggle 3D: OFF / ON
        local btn3D = Instance.new("TextButton")
        btn3D.Size = UDim2.new(0, 62, 0, 18)
        btn3D.Position = UDim2.new(1, -94, 0.5, -9)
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

        -- Botón minimizar/expandir mini-panel
        local minimizado = false
        local btnMin = Instance.new("TextButton")
        btnMin.Size = UDim2.new(0, 22, 0, 18)
        btnMin.Position = UDim2.new(1, -28, 0.5, -9)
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

        -- Cuerpo de textos del mini-panel
        local body = Instance.new("Frame")
        body.Size = UDim2.new(1, -16, 1, -28)
        body.Position = UDim2.new(0, 8, 0, 26)
        body.BackgroundTransparency = 1
        body.Parent = panel

        local function crearLinea(posY, color, texto)
            local lbl = Instance.new("TextLabel")
            lbl.Size = UDim2.new(1, 0, 0, 17)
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

        uiLabels.estado = crearLinea(0, Color3.fromRGB(110, 231, 183), "Estado: Listo")
        uiLabels.objetivo = crearLinea(18, Color3.fromRGB(226, 232, 240), "Objetivo: Cargando...")
        uiLabels.metricas = crearLinea(36, Color3.fromRGB(148, 163, 184), "Server: " .. string.sub(game.JobId, 1, 8))

        btnMin.MouseButton1Click:Connect(function()
            minimizado = not minimizado
            body.Visible = not minimizado
            panel.Size = minimizado and UDim2.new(0, 340, 0, 24) or UDim2.new(0, 340, 0, 84)
            btnMin.Text = minimizado and "+" or "-"
        end)

        -- Soporte táctil y de ratón para arrastrar el mini-panel
        local arrastrando = false
        local inicioDrag, posInicial
        topBar.InputBegan:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                arrastrando = true
                inicioDrag = input.Position
                posInicial = panel.Position
            end
        end)
        UserInputService.InputChanged:Connect(function(input)
            if arrastrando and (input.UserInputType == Enum.UserInputType.MouseMovement or input.UserInputType == Enum.UserInputType.Touch) then
                local delta = input.Position - inicioDrag
                panel.Position = UDim2.new(posInicial.X.Scale, posInicial.X.Offset + delta.X, posInicial.Y.Scale, posInicial.Y.Offset + delta.Y)
            end
        end)
        UserInputService.InputEnded:Connect(function(input)
            if input.UserInputType == Enum.UserInputType.MouseButton1 or input.UserInputType == Enum.UserInputType.Touch then
                arrastrando = false
            end
        end)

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
-- 3. PERSISTENCIA EN TELEPORT Y ARCHIVOS LOCALES
-- ============================================================================
local function asegurarAutoEjecucion()
    local loaderCode = string.format('loadstring(game:HttpGet(%q))()', CONFIG.UrlScript)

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

local stats = leerJsonLocal(ARCHIVO_STATS, {
    botId = "bot-" .. tostring(math.random(1000, 9999)),
    escaneados = 0,
    encontrados = 0
})
if not stats.botId then
    stats.botId = "bot-" .. tostring(math.random(1000, 9999))
end

local estadoActual = leerJsonLocal(ARCHIVO_ESTADO, {
    action = "start",
    mundo = "Mundo 1",
    zona = "Angels & Demons",
    pet = "ALL",
    keywords = { "pegasus", "skeleton horse", "archangel", "world burner" },
    minPrice = 0
})

-- ============================================================================
-- 4. RED DE BAJA LATENCIA (HILO DE SINCRONIZACIÓN PARALELO)
-- ============================================================================
local fnRequest = request
    or http_request
    or (type(http) == "table" and http.request)
    or (type(syn) == "table" and syn.request)
    or (type(fluxus) == "table" and fluxus.request)

local function hacerPeticion(opciones)
    if type(fnRequest) == "function" then
        return pcall(fnRequest, opciones)
    end
    return false, "Sin HTTP"
end

local function urlSinCache(url)
    local sep = string.find(url, "?", 1, true) and "&" or "?"
    return url .. sep .. "_t=" .. tostring(os.time()) .. tostring(math.floor(os.clock() * 1000))
end

local function obtenerTextoHttp(url, evitarCache)
    local destino = evitarCache and urlSinCache(url) or url

    local okReq, resReq = hacerPeticion({
        Url = destino,
        Method = "GET",
        Headers = {
            ["Cache-Control"] = "no-cache, no-store",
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
        if callback then callback(exito) end
    end)
end

local function procesarComandosControl()
    local cuerpo = obtenerTextoHttp(URL_CONTROL .. "/json?poll=1&since=90s", true)
    if not cuerpo or cuerpo == "" then return end

    if uiLabels.titulo then
        uiLabels.titulo.Text = "SAE [" .. stats.botId .. "] | EN VIVO"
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
                estadoActual.action = string.lower(tostring(cmd.action))
                if cmd.mundo then estadoActual.mundo = tostring(cmd.mundo) end
                if cmd.zona then estadoActual.zona = tostring(cmd.zona) end
                if cmd.pet then estadoActual.pet = tostring(cmd.pet) end
                if tonumber(cmd.minPrice) then estadoActual.minPrice = tonumber(cmd.minPrice) end
                if type(cmd.keywords) == "table" and #cmd.keywords > 0 then
                    estadoActual.keywords = cmd.keywords
                end
                if cmd.refreshServers then
                    guardarJsonLocal(ARCHIVO_SERVIDORES, { timestamp = 0, lista = {} })
                end
                huboCambio = true
            else
                local simple = string.lower(tostring(dato.message)):gsub("%s+", "")
                if simple == "start" or simple == "stop" then
                    estadoActual.action = simple
                    huboCambio = true
                end
            end
        end
    end

    if huboCambio then
        guardarJsonLocal(ARCHIVO_ESTADO, estadoActual)
    end
end

task.spawn(function()
    while ejecucionActiva do
        procesarComandosControl()
        task.wait(CONFIG.IntervaloSyncBg)
    end
end)

local function notificarPresenciaWeb(evento)
    enviarJsonAsync(URL_DATOS, {
        type = evento or "bot_connect",
        botId = stats.botId,
        jobId = game.JobId,
        placeId = tostring(PlaceId),
        escaneados = stats.escaneados,
        hora = os.date("%H:%M:%S")
    })
end

-- ============================================================================
-- 5. ESCANEO ULTRARRÁPIDO DE PETS Y PRECIOS
-- ============================================================================
local MULTIPLICADORES = {
    k = 1e3, m = 1e6, b = 1e9, t = 1e12,
    qa = 1e15, qi = 1e18, sx = 1e21, sp = 1e24, oc = 1e27, no = 1e30, dc = 1e33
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
    if num >= 1e15 then return (string.format("$%.2fQa", num / 1e15):gsub("%.00Qa", "Qa"))
    elseif num >= 1e12 then return (string.format("$%.2fT", num / 1e12):gsub("%.00T", "T"))
    elseif num >= 1e9 then return (string.format("$%.2fB", num / 1e9):gsub("%.00B", "B"))
    elseif num >= 1e6 then return (string.format("$%.2fM", num / 1e6):gsub("%.00M", "M"))
    elseif num >= 1e3 then return (string.format("$%.1fK", num / 1e3):gsub("%.0K", "K"))
    else return "$" .. tostring(math.floor(num)) end
end

local function esAtributoPrecio(nombre)
    local n = string.lower(tostring(nombre))
    if string.find(n, "sec", 1, true) or string.find(n, "mps", 1, true) or string.find(n, "income", 1, true) then
        return false
    end
    return string.find(n, "price", 1, true) or string.find(n, "cost", 1, true)
        or string.find(n, "value", 1, true) or string.find(n, "worth", 1, true)
        or string.find(n, "precio", 1, true) or string.find(n, "cash", 1, true)
end

local function extraerPrecioDeTexto(texto)
    if not texto or texto == "" then return nil end
    local limpio = string.gsub(texto, "\n", " ")
    local lower = string.lower(limpio)

    if string.find(lower, "/s", 1, true) or string.find(lower, "sec", 1, true) then
        return nil
    end

    local conDolar = string.match(limpio, "(%$%s*[%d%.,]+%s*[a-zA-Z]*)")
    if conDolar then
        local p = conDolar:gsub("%s+", "")
        return p, textoANumero(p)
    end

    local abreviado = string.match(limpio, "^%s*([%d%.,]+%s*[kKmMbBtTqQaAiIxXpPoOnNdDcC]+)%s*$")
    if abreviado then
        local p = "$" .. abreviado:gsub("%s+", "")
        return p, textoANumero(p)
    end

    return nil
end

local function extraerPrecioInstantaneo(obj, guiPadre, modeloPadre)
    if guiPadre then
        for _, desc in ipairs(guiPadre:GetDescendants()) do
            if desc:IsA("TextLabel") then
                local pTxt, pNum = extraerPrecioDeTexto(desc.Text)
                if pTxt then return pTxt, pNum end
            end
        end
    end

    if modeloPadre then
        for attr, val in pairs(modeloPadre:GetAttributes()) do
            if esAtributoPrecio(attr) and val ~= nil then
                local num = tonumber(val) or textoANumero(val)
                return formatearNumeroPrecio(val), num
            end
        end
    end

    for attr, val in pairs(obj:GetAttributes()) do
        if esAtributoPrecio(attr) and val ~= nil then
            local num = tonumber(val) or textoANumero(val)
            return formatearNumeroPrecio(val), num
        end
    end

    if modeloPadre then
        for _, desc in ipairs(modeloPadre:GetDescendants()) do
            if desc:IsA("ValueBase") and esAtributoPrecio(desc.Name) then
                local num = tonumber(desc.Value) or textoANumero(desc.Value)
                return formatearNumeroPrecio(desc.Value), num
            elseif desc:IsA("TextLabel") then
                local pTxt, pNum = extraerPrecioDeTexto(desc.Text)
                if pTxt then return pTxt, pNum end
            end
        end
    end

    return "No visible", 0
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
    local lower = string.lower(tostring(texto))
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

    local function evaluar(obj)
        if obj:IsA("Terrain") or obj:IsA("Camera") then return end

        local petMatch = nil
        local nombreVisible = nil

        if obj:IsA("TextLabel") then
            if obj.Text ~= "" then
                petMatch = buscarKeyword(obj.Text, keywordsLower)
                if petMatch then
                    nombreVisible = obj.Text:gsub("\n", " "):match("^%s*(.-)%s*$")
                end
            end
        elseif obj:IsA("Model") or obj:IsA("BasePart") then
            petMatch = buscarKeyword(obj.Name, keywordsLower)
            if petMatch then
                nombreVisible = obj.Name
            else
                for _, val in pairs(obj:GetAttributes()) do
                    if type(val) == "string" then
                        petMatch = buscarKeyword(val, keywordsLower)
                        if petMatch then
                            nombreVisible = val
                            break
                        end
                    end
                end
            end
        elseif obj:IsA("StringValue") then
            petMatch = buscarKeyword(obj.Value, keywordsLower)
            if petMatch then
                nombreVisible = obj.Value
            end
        end

        if not petMatch or esDeJugador(obj) then return end

        local guiPadre = obj:FindFirstAncestorWhichIsA("BillboardGui") or obj:FindFirstAncestorWhichIsA("SurfaceGui")
        local modeloPadre = obj:FindFirstAncestorOfClass("Model")
        if modeloPadre == workspace then modeloPadre = nil end

        local contenedor = modeloPadre or guiPadre or obj
        local clave = tostring(contenedor:GetDebugId()) .. "_" .. petMatch
        if yaRegistrados[clave] then return end

        local precioTxt, precioNum = extraerPrecioInstantaneo(obj, guiPadre, modeloPadre)
        if minPrice > 0 and precioNum > 0 and precioNum < minPrice then
            return
        end

        yaRegistrados[clave] = true
        table.insert(encontrados, {
            pet = nombreVisible or petMatch,
            precio = precioTxt,
            precioNum = precioNum,
            detalle = "Zona: " .. orden.zona
        })
    end

    for _, obj in ipairs(workspace:GetDescendants()) do
        evaluar(obj)
    end

    if #encontrados == 0 then
        local conexion = workspace.DescendantAdded:Connect(evaluar)
        local inicio = os.clock()
        while (os.clock() - inicio) < CONFIG.TiempoEsperaSpawn and #encontrados == 0 do
            task.wait(0.05)
        end
        conexion:Disconnect()
    end

    return encontrados
end

-- ============================================================================
-- 6. SERVER HOPPER CON PRE-CARGA DE CACHÉ
-- ============================================================================
local visitados = leerJsonLocal(ARCHIVO_HISTORIAL, {})
visitados[game.JobId] = true
guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)

local function limpiarHistorial()
    local total = 0
    for _ in pairs(visitados) do total += 1 end
    if total > CONFIG.MaxHistorial then
        visitados = { [game.JobId] = true }
        guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)
    end
end

local function rellenarCacheServidores()
    local nuevos = {}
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
                    and jugando <= (maximo - 2) then
                    table.insert(nuevos, srv.id)
                end
            end

            if #nuevos >= 25 or not datos.nextPageCursor then
                break
            end
            cursor = datos.nextPageCursor
        else
            break
        end
    end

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
    if saltando then return end
    saltando = true

    local LocalPlayer = Players.LocalPlayer or Players.PlayerAdded:Wait()
    limpiarHistorial()
    local elegido = obtenerSiguienteServidorInstantaneo()

    if not elegido then
        visitados = { [game.JobId] = true }
        guardarJsonLocal(ARCHIVO_HISTORIAL, visitados)
        elegido = obtenerSiguienteServidorInstantaneo()
    end

    asegurarAutoEjecucion()

    if elegido then
        visitados[elegido] = true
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
            task.wait(0.25)
            serverHopInstantaneo(textoObjetivo)
            return
        end
    else
        pcall(function()
            TeleportService:Teleport(PlaceId, LocalPlayer)
        end)
    end

    task.delay(4.5, function()
        if saltando then
            saltando = false
            serverHopInstantaneo(textoObjetivo)
        end
    end)
end

TeleportService.TeleportInitFailed:Connect(function(jugador)
    if jugador == Players.LocalPlayer then
        saltando = false
        task.wait(0.2)
        if estadoActual.action == "start" then
            serverHopInstantaneo(estadoActual.zona .. " - " .. estadoActual.pet)
        end
    end
end)

-- ============================================================================
-- 7. BUCLE PRINCIPAL
-- ============================================================================
if not game:IsLoaded() then
    game.Loaded:Wait()
end

notificarPresenciaWeb("bot_connect")

while ejecucionActiva do
    local nombrePet = estadoActual.pet == "ALL" and ("Todas (" .. #estadoActual.keywords .. ")") or estadoActual.pet
    local etiquetaObjetivo = estadoActual.mundo .. " - " .. estadoActual.zona .. " - " .. nombrePet

    if estadoActual.action == "start" then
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
                "Estado: ¡HALLAZGO (" .. resultados[1].precio .. ")!",
                "Objetivo: " .. etiquetaObjetivo,
                "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. stats.escaneados .. " | Hallazgos: " .. stats.encontrados
            )

            enviarJsonAsync(URL_DATOS, {
                type = "hallazgo",
                botId = stats.botId,
                jobId = tostring(game.JobId),
                placeId = tostring(PlaceId),
                joinUrl = "roblox://placeId=" .. tostring(PlaceId) .. "&gameInstanceId=" .. tostring(game.JobId),
                luaTeleport = string.format('game:GetService("TeleportService"):TeleportToPlaceInstance(%s, %q, game.Players.LocalPlayer)', tostring(PlaceId), tostring(game.JobId)),
                mundo = estadoActual.mundo,
                zona = estadoActual.zona,
                hora = os.date("%H:%M:%S"),
                escaneados = stats.escaneados,
                hallazgos = resultados
            })
        else
            notificarPresenciaWeb("bot_heartbeat")
        end

        if estadoActual.action == "start" then
            serverHopInstantaneo(etiquetaObjetivo)
            ejecucionActiva = false
            break
        end
    else
        actualizarHUD(
            "Estado: DETENIDO (Pulsa INICIAR en web)",
            "Objetivo: " .. etiquetaObjetivo,
            "Server: " .. string.sub(game.JobId, 1, 8) .. " | Escaneados: " .. (stats.escaneados or 0)
        )
        task.wait(0.5)
    end
end

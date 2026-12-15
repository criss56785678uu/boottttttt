-- ============================================================================
-- SAE ULTRA-FAST SCANNER (AUDITADO: SIN GETDEBUGID + CURSOR + PARSER $/s)
-- ============================================================================

local HttpService = game:GetService("HttpService")
local TeleportService = game:GetService("TeleportService")
local RunService = game:GetService("RunService")
local Lighting = game:GetService("Lighting")
local Players = game:GetService("Players")
local UserInputService = game:GetService("UserInputService")

local CONFIG = {
    Canal = "sae-huevos-privado-94821", -- Debe coincidir exactamente con index.html
    UrlScript = "https://raw.githubusercontent.com/criss56785678uu/boottttttt/main/scanner.lua",
    TiempoEsperaSpawn = 0.65,
    IntervaloSyncBg = 1.6,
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
local idsOrdenesVistas = {}

-- ============================================================================
-- 1. CONTROL 3D (MANTIENE ARCEUS X Y BOTONES DEL JUEGO VISIBLES)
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
        if not pg then return end

        local viejo = pg:FindFirstChild("SAE_MiniHUD")
        if viejo then pcall(function() viejo:Destroy() end) end

        local gui = Instance.new("ScreenGui")
        gui.Name = "SAE_MiniHUD"
        gui.ResetOnSpawn = false
        gui.IgnoreGuiInset = false
        gui.DisplayOrder = 1

        local panel = Instance.new("Frame")
        panel.Name = "Panel"
        panel.Size = UDim2.new(0, 340, 0, 82)
        panel.Position = UDim2.new(0.5, -170, 0, 4)
        panel.BackgroundColor3 = Color3.fromRGB(15, 23, 42)
        panel.BackgroundTransparency = 0.08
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
        titulo.Text = "SAE BOT | CONECTANDO..."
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

        uiLabels.estado = crearLinea(0, Color3.fromRGB(110, 231, 183), "Estado: Iniciando...")
        uiLabels.objetivo = crearLinea(17, Color3.fromRGB(226, 232, 240), "Objetivo: Mundo 1 - Angels & Demons")
        uiLabels.metricas = crearLinea(34, Color3.fromRGB(148, 163, 184), "Server: " .. string.sub(game.JobId, 1, 8))

        btnMin.MouseButton1Click:Connect(function()
            minimizado = not minimizado
            body.Visible = not minimizado
            panel.Size = minimizado and UDim2.new(0, 340, 0, 22) or UDim2.new(0, 340, 0, 82)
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
-- 3. PERSISTENCIA EN TELEPORT (SIN CACHÉ DE GITHUB) Y ARCHIVOS LOCALES
-- ============================================================================
local function asegurarAutoEjecucion()
    local loaderCode = string.format('loadstring(game:HttpGet(%q .. "?t=" .. tostring(os.time())))()', CONFIG.UrlScript)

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
    minPrice = 0,
    ultimoTsControl = 0
})
estadoActual.action = estadoActual.action or "start"
estadoActual.ultimoTsControl = tonumber(estadoActual.ultimoTsControl) or 0

-- ============================================================================
-- 4. CAPA DE RED BLINDADA + CURSOR DE CONTROL + PRUEBA PING/PONG
-- ============================================================================
local fnRequest = request
    or http_request
    or (type(http) == "table" and http.request)
    or (type(syn) == "table" and syn.request)
    or (type(fluxus) == "table" and fluxus.request)

local function llamarRequest(opciones)
    if fnRequest ~= nil then
        return pcall(fnRequest, opciones)
    end
    return false, "Sin request()"
end

local function urlSinCache(url)
    local sep = string.find(url, "?", 1, true) and "&" or "?"
    return url .. sep .. "_t=" .. tostring(os.time()) .. tostring(math.random(1000, 9999))
end

local function obtenerTextoHttp(url, evitarCache)
    local destino = evitarCache and urlSinCache(url) or url

    local okReq, resReq = llamarRequest({
        Url = destino,
        Method = "GET"
    })
    if okReq and type(resReq) == "table" then
        local code = tonumber(resReq.StatusCode or resReq.status_code or resReq.Status) or 0
        local body = resReq.Body or resReq.body
        if code >= 200 and code < 300 and type(body) == "string" then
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

local function enviarJsonSync(url, datosTabla)
    local payload = HttpService:JSONEncode(datosTabla)
    local inicio = os.clock()

    local okReq, resReq = llamarRequest({
        Url = url,
        Method = "POST",
        Headers = {
            ["Content-Type"] = "text/plain"
        },
        Body = payload
    })
    if okReq and type(resReq) == "table" then
        local code = tonumber(resReq.StatusCode or resReq.status_code or resReq.Status) or 0
        if code >= 200 and code < 300 then
            return true, math.floor((os.clock() - inicio) * 1000)
        end
    end

    return false, 0
end

local function enviarJsonAsync(url, datosTabla, callback)
    task.spawn(function()
        local exito, ms = enviarJsonSync(url, datosTabla)
        if callback then
            callback(exito, ms)
        end
    end)
end

local function marcarEstadoRed(conectado, latenciaMs)
    if not uiLabels.titulo then return end
    if conectado then
        local sufijo = latenciaMs and (" (" .. tostring(latenciaMs) .. "ms)") or ""
        uiLabels.titulo.Text = "SAE [" .. stats.botId .. "] | CONECTADO" .. sufijo
        uiLabels.titulo.TextColor3 = Color3.fromRGB(110, 231, 183)
    else
        uiLabels.titulo.Text = "SAE [" .. stats.botId .. "] | REINTENTANDO RED..."
        uiLabels.titulo.TextColor3 = Color3.fromRGB(252, 211, 77)
    end
end

local function notificarPresenciaWeb(evento, extra)
    local datos = {
        type = evento or "bot_connect",
        botId = stats.botId,
        jobId = tostring(game.JobId),
        placeId = tostring(PlaceId),
        escaneados = stats.escaneados,
        hora = os.date("%H:%M:%S")
    }
    if type(extra) == "table" then
        for k, v in pairs(extra) do
            datos[k] = v
        end
    end
    enviarJsonAsync(URL_DATOS, datos, function(exito, ms)
        if exito then
            marcarEstadoRed(true, ms)
        end
    end)
end

local function procesarComandosControl()
    local sinceParam = (estadoActual.ultimoTsControl and estadoActual.ultimoTsControl > 0)
        and tostring(estadoActual.ultimoTsControl)
        or "30s"

    local t0 = os.clock()
    local cuerpo, status = obtenerTextoHttp(URL_CONTROL .. "/json?poll=1&since=" .. sinceParam, true)
    if cuerpo == nil then
        marcarEstadoRed(false)
        if status == 429 then
            task.wait(4)
        end
        return
    end

    local latencia = math.floor((os.clock() - t0) * 1000)
    marcarEstadoRed(true, latencia)

    if cuerpo == "" then return end

    local huboCambio = false
    for linea in string.gmatch(cuerpo, "[^\r\n]+") do
        local ok, dato = pcall(function()
            return HttpService:JSONDecode(linea)
        end)
        if ok and type(dato) == "table" and dato.event == "message" and dato.message then
            local msgTime = tonumber(dato.time) or 0
            if msgTime > (estadoActual.ultimoTsControl or 0) then
                estadoActual.ultimoTsControl = msgTime
                huboCambio = true
            end

            local msgId = tostring(dato.id or dato.message)
            if not idsOrdenesVistas[msgId] then
                idsOrdenesVistas[msgId] = true

                local okMsg, cmd = pcall(function()
                    return HttpService:JSONDecode(dato.message)
                end)
                if okMsg and type(cmd) == "table" and cmd.action then
                    local acc = string.lower(tostring(cmd.action))

                    if acc == "ping" then
                        notificarPresenciaWeb("pong", { pingId = tostring(cmd.pingId or "") })
                    elseif acc == "start" or acc == "stop" then
                        estadoActual.action = acc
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
                    end
                else
                    local simple = string.lower(tostring(dato.message)):gsub("%s+", "")
                    if simple == "start" or simple == "stop" then
                        estadoActual.action = simple
                        huboCambio = true
                    end
                end
            end
        end
    end

    if huboCambio then
        guardarJsonLocal(ARCHIVO_ESTADO, estadoActual)
    end
end

task.spawn(function()
    notificarPresenciaWeb("bot_connect")
    local contadorPing = 0
    while ejecucionActiva do
        procesarComandosControl()
        contadorPing += 1
        if contadorPing >= 5 then
            contadorPing = 0
            notificarPresenciaWeb("bot_heartbeat")
        end
        task.wait(CONFIG.IntervaloSyncBg)
    end
end)

-- ============================================================================
-- 5. EXTRACCIÓN SEGURA DE TASA ($/s), PRECIO Y MULTIPLICADOR (X...)
-- ============================================================================
local MULTIPLICADORES = {
    k = 1e3, m = 1e6, b = 1e9, t = 1e12,
    qa = 1e15, qi = 1e18, sx = 1e21, sp = 1e24, oc = 1e27, no = 1e30, dc = 1e33
}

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
    local limpio = string.lower(tostring(texto)):gsub(",", ""):gsub("%$", ""):gsub("/s", ""):gsub("%s+", "")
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

local function analizarTextoValor(texto)
    if not texto or texto == "" then return nil, 0, false, nil end
    local limpio = string.gsub(texto, "\n", " ")

    -- Frontera no-letra para evitar falsos positivos como "Box2" -> "X2"
    local multEncontrado = nil
    local padded = " " .. limpio .. " "
    local m1 = string.match(padded, "[^%a][xX]%s*(%d+%.?%d*)")
    local m2 = string.match(padded, "(%d+%.?%d*)%s*[xX][^%a]")
    local mNum = tonumber(m1 or m2)
    if mNum and mNum > 0 and mNum < 10000 then
        multEncontrado = string.format("X%.2f", mNum):gsub("%.00$", "")
    end

    -- 1. Detectar tasa con /s (con o sin $, ej: "$22.83B/s" o "22.83B/s")
    local conSlash = string.match(limpio, "(%$?%s*[%d%.,]+%s*[a-zA-Z]*%s*/%s*[sS])")
    if conSlash then
        local p = conSlash:gsub("%s+", "")
        if string.sub(p, 1, 1) ~= "$" then
            p = "$" .. p
        end
        local num = textoANumero(p)
        if num > 0 then
            return p, num, true, multEncontrado
        end
    end

    -- 2. Detectar valor monetario directo (ej: "$22.83B")
    local conDolar = string.match(limpio, "(%$%s*[%d%.,]+%s*[a-zA-Z]*)")
    if conDolar then
        local p = conDolar:gsub("%s+", "")
        local num = textoANumero(p)
        if num > 0 then
            return p, num, false, multEncontrado
        end
    end

    return nil, 0, false, multEncontrado
end

local function extraerDatosHuevo(obj, guiPadre, modeloPadre)
    local mejorRateTxt, mejorRateNum = nil, 0
    local mejorPrecioTxt, mejorPrecioNum = nil, 0
    local mejorMult = nil

    local function procesarTexto(txt)
        local valTxt, valNum, esPorSeg, mult = analizarTextoValor(txt)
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
                procesarTexto(desc.Text)
            end
        end
    end

    local function revisarAtributos(inst)
        for attr, val in pairs(inst:GetAttributes()) do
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
                procesarTexto(desc.Text)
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
        if not obj or obj:IsA("Terrain") or obj:IsA("Camera") then return end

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
        local clave = obtenerIdUnico(contenedor) .. "_" .. petMatch
        if yaRegistrados[clave] then return end

        local precioTxt, precioNum, multTxt = extraerDatosHuevo(obj, guiPadre, modeloPadre)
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
        pcall(evaluar, obj)
    end

    if #encontrados == 0 then
        local conexion = workspace.DescendantAdded:Connect(function(obj)
            pcall(evaluar, obj)
        end)
        local inicio = os.clock()
        while (os.clock() - inicio) < CONFIG.TiempoEsperaSpawn and #encontrados == 0 do
            task.wait(0.05)
        end
        conexion:Disconnect()
    end

    return encontrados
end

-- ============================================================================
-- 6. SERVER HOPPER CON PRE-CARGA DE CACHÉ Y CONTROL DE FLOOD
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
        if saltando then
            saltando = false
            if estadoActual.action == "start" then
                serverHopInstantaneo(textoObjetivo)
            end
        end
    end)
end

TeleportService.TeleportInitFailed:Connect(function(jugador, teleportResult)
    if jugador == Players.LocalPlayer then
        saltando = false
        local espera = (teleportResult == Enum.TeleportResult.Flooded) and 2.5 or 0.35
        task.wait(espera)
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

                enviarJsonSync(URL_DATOS, {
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
                })
            end

            if estadoActual.action == "start" then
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

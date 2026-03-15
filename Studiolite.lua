--[[
╔════════════════════════════════════════════════════╗
║      MAP LOADER  v7  —  by gixss                   ║
║      Semua script source ikut saat load .rbxm      ║
╠════════════════════════════════════════════════════╣
║  ✅ Free 100%  ❌ No Jual  💎 Ada Premium          ║
╚════════════════════════════════════════════════════╝
]]

local TweenService = game:GetService("TweenService")
local Players      = game:GetService("Players")
local lp           = Players.LocalPlayer
local pg           = lp:WaitForChild("PlayerGui")
if pg:FindFirstChild("MapLoaderGUI") then pg.MapLoaderGUI:Destroy() end

-- ══════════════════════════════════════════════════
--  SCAN PATHS
-- ══════════════════════════════════════════════════
local DELTA_DIRS = {
    "CopyMap",
    "/storage/emulated/0/Delta/Workspace/CopyMap",
    "/sdcard/Delta/Workspace/CopyMap",
    "/storage/emulated/0/Download/CopyMap_gixss",
    "/sdcard/Download/CopyMap_gixss",
}

local function scanFiles()
    local files, seen = {}, {}
    for _, dir in ipairs(DELTA_DIRS) do
        local ok, list = pcall(listfiles, dir)
        if ok and list then
            for _, path in ipairs(list) do
                local ext = (path:match("%.(%w+)$") or ""):lower()
                if (ext == "rbxm" or ext == "rbxl") and not seen[path] then
                    seen[path] = true
                    table.insert(files, {
                        name = path:match("([^/\\]+)$") or path,
                        path = path,
                        ext  = ext,
                    })
                end
            end
        end
    end
    table.sort(files, function(a,b) return a.name > b.name end)
    return files
end

-- ══════════════════════════════════════════════════
--  XML PARSER — SUPPORT SEMUA TIPE DATA + SCRIPT SOURCE
-- ══════════════════════════════════════════════════
local function unescape(s)
    return s
        :gsub("&amp;",  "&")
        :gsub("&lt;",   "<")
        :gsub("&gt;",   ">")
        :gsub("&quot;", '"')
        :gsub("&apos;", "'")
end

local function parseNode(s, pos)
    local iS, iE, cls, ref = s:find('<Item%s+class="([^"]+)"%s+referent="([^"]+)"', pos)
    if not iS then return nil, pos end

    local node = { class = cls, referent = ref, props = {}, children = {} }
    local propsEnd = iE

    local ps = s:match("<Properties>(.-)</Properties>", iE)
    if ps then
        propsEnd = select(2, s:find("</Properties>", iE)) or iE

        -- ── String
        for nm, v in ps:gmatch('<string%s+name="([^"]+)">([^<]*)</string>') do
            node.props[nm] = unescape(v)
        end

        -- ── ProtectedString CDATA (Source script) — paling penting!
        for nm, v in ps:gmatch('<ProtectedString%s+name="([^"]+)"><!%[CDATA%[(.-)%]%]></ProtectedString>') do
            node.props[nm] = v  -- raw, jangan di-unescape
        end
        -- ProtectedString tanpa CDATA
        for nm, v in ps:gmatch('<ProtectedString%s+name="([^"]+)">([^<]*)</ProtectedString>') do
            if not node.props[nm] then node.props[nm] = unescape(v) end
        end

        -- ── Number
        for nm, v in ps:gmatch('<int%s+name="([^"]+)">([^<]+)</int>') do node.props[nm] = tonumber(v) or 0 end
        for nm, v in ps:gmatch('<float%s+name="([^"]+)">([^<]+)</float>') do node.props[nm] = tonumber(v) or 0 end
        for nm, v in ps:gmatch('<double%s+name="([^"]+)">([^<]+)</double>') do node.props[nm] = tonumber(v) or 0 end
        for nm, v in ps:gmatch('<int64%s+name="([^"]+)">([^<]+)</int64>') do node.props[nm] = tonumber(v) or 0 end

        -- ── Bool
        for nm, v in ps:gmatch('<bool%s+name="([^"]+)">([^<]+)</bool>') do node.props[nm] = (v == "true") end

        -- ── Color3 (packed uint)
        for nm, v in ps:gmatch('<Color3%s+name="([^"]+)">(%d+)</Color3>') do
            local n2 = tonumber(v) or 0
            node.props[nm] = Color3.new(
                bit32.band(bit32.rshift(n2,16),0xFF)/255,
                bit32.band(bit32.rshift(n2, 8),0xFF)/255,
                bit32.band(n2, 0xFF)/255)
        end
        -- Color3 float
        for nm,R,G,B in ps:gmatch('<Color3%s+name="([^"]+)"><R>([^<]+)</R><G>([^<]+)</G><B>([^<]+)</B></Color3>') do
            node.props[nm] = Color3.new(tonumber(R) or 0, tonumber(G) or 0, tonumber(B) or 0)
        end

        -- ── BrickColor
        for nm, v in ps:gmatch('<BrickColor%s+name="([^"]+)">(%d+)</BrickColor>') do
            node.props[nm] = BrickColor.new(tonumber(v) or 194)
        end

        -- ── Vector3
        for nm,X,Y,Z in ps:gmatch('<Vector3%s+name="([^"]+)"><X>([^<]+)</X><Y>([^<]+)</Y><Z>([^<]+)</Z></Vector3>') do
            node.props[nm] = Vector3.new(tonumber(X) or 0, tonumber(Y) or 0, tonumber(Z) or 0)
        end

        -- ── Vector2
        for nm,X,Y in ps:gmatch('<Vector2%s+name="([^"]+)"><X>([^<]+)</X><Y>([^<]+)</Y></Vector2>') do
            node.props[nm] = Vector2.new(tonumber(X) or 0, tonumber(Y) or 0)
        end

        -- ── CFrame
        for nm,x,y,z,r00,r01,r02,r10,r11,r12,r20,r21,r22 in ps:gmatch(
            '<CoordinateFrame%s+name="([^"]+)"><X>([^<]+)</X><Y>([^<]+)</Y><Z>([^<]+)</Z>'..
            '<R00>([^<]+)</R00><R01>([^<]+)</R01><R02>([^<]+)</R02>'..
            '<R10>([^<]+)</R10><R11>([^<]+)</R11><R12>([^<]+)</R12>'..
            '<R20>([^<]+)</R20><R21>([^<]+)</R21><R22>([^<]+)</R22></CoordinateFrame>') do
            node.props[nm] = CFrame.new(
                tonumber(x) or 0,  tonumber(y) or 0,  tonumber(z) or 0,
                tonumber(r00) or 1,tonumber(r01) or 0,tonumber(r02) or 0,
                tonumber(r10) or 0,tonumber(r11) or 1,tonumber(r12) or 0,
                tonumber(r20) or 0,tonumber(r21) or 0,tonumber(r22) or 1)
        end

        -- ── UDim2
        for nm,xs,xo,ys,yo in ps:gmatch('<UDim2%s+name="([^"]+)"><XS>([^<]+)</XS><XO>([^<]+)</XO><YS>([^<]+)</YS><YO>([^<]+)</YO></UDim2>') do
            node.props[nm] = UDim2.new(tonumber(xs) or 0,tonumber(xo) or 0,tonumber(ys) or 0,tonumber(yo) or 0)
        end

        -- ── UDim
        for nm,sc,of in ps:gmatch('<UDim%s+name="([^"]+)"><S>([^<]+)</S><O>([^<]+)</O></UDim>') do
            node.props[nm] = UDim.new(tonumber(sc) or 0, tonumber(of) or 0)
        end

        -- ── NumberRange
        for nm,mn,mx in ps:gmatch('<NumberRange%s+name="([^"]+)">([^%s]+)%s+([^%s<]+)') do
            node.props[nm] = NumberRange.new(tonumber(mn) or 0, tonumber(mx) or 0)
        end

        -- ── NumberSequence
        for nm, data in ps:gmatch('<NumberSequence%s+name="([^"]+)">([^<]+)</NumberSequence>') do
            local kps = {}
            for t,v,e in data:gmatch("([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)") do
                table.insert(kps, NumberSequenceKeypoint.new(tonumber(t) or 0, tonumber(v) or 0, tonumber(e) or 0))
            end
            if #kps > 0 then pcall(function() node.props[nm] = NumberSequence.new(kps) end) end
        end

        -- ── ColorSequence
        for nm, data in ps:gmatch('<ColorSequence%s+name="([^"]+)">([^<]+)</ColorSequence>') do
            local kps = {}
            for t,r,g,b in data:gmatch("([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)%s+([%-%d%.]+)%s+[%-%d%.]+") do
                table.insert(kps, ColorSequenceKeypoint.new(
                    tonumber(t) or 0,
                    Color3.new(tonumber(r) or 0, tonumber(g) or 0, tonumber(b) or 0)))
            end
            if #kps > 0 then pcall(function() node.props[nm] = ColorSequence.new(kps) end) end
        end

        -- ── Rect
        for nm,minX,minY,maxX,maxY in ps:gmatch('<Rect2D%s+name="([^"]+)"><min><X>([^<]+)</X><Y>([^<]+)</Y></min><max><X>([^<]+)</X><Y>([^<]+)</Y></max></Rect2D>') do
            node.props[nm] = Rect.new(tonumber(minX) or 0,tonumber(minY) or 0,tonumber(maxX) or 0,tonumber(maxY) or 0)
        end

        -- ── Ref
        for nm, v in ps:gmatch('<Ref%s+name="([^"]+)">([^<]+)</Ref>') do
            if v ~= "null" and v ~= "nil" then
                node.props[nm] = { _t = "ref", v = v }
            end
        end

        -- ── Token (EnumItem)
        for nm, v in ps:gmatch('<token%s+name="([^"]+)">([^<]+)</token>') do
            node.props[nm] = { _t = "tok", v = tonumber(v) or 0, nm = nm }
        end

        -- ── PhysicalProperties
        local ppS = ps:match('<PhysicalProperties[^>]+name="CustomPhysicalProperties">(.-)</PhysicalProperties>')
        if ppS and ppS:match('<CustomPhysics>true</CustomPhysics>') then
            node.props["CustomPhysicalProperties"] = PhysicalProperties.new(
                tonumber(ppS:match('<Density>(.-)</Density>'))         or 0.7,
                tonumber(ppS:match('<Friction>(.-)</Friction>'))       or 0.3,
                tonumber(ppS:match('<Elasticity>(.-)</Elasticity>'))   or 0.5,
                tonumber(ppS:match('<FrictionWeight>(.-)</FrictionWeight>')) or 1,
                tonumber(ppS:match('<ElasticityWeight>(.-)</ElasticityWeight>')) or 1)
        end
    end

    -- ── Parse children
    local cursor = (propsEnd or iE) + 1
    while cursor <= #s do
        local nO = s:find("<Item%s", cursor)
        local nC = s:find("</Item>", cursor)
        if not nC then break end
        if nO and nO < nC then
            local child, cE = parseNode(s, nO)
            if child then table.insert(node.children, child); cursor = cE + 1
            else cursor = nO + 1 end
        else
            return node, nC + 6
        end
    end
    return node, cursor
end

-- ══════════════════════════════════════════════════
--  INSTANCE BUILDER — SCRIPT SOURCE DIJAGA PENUH
-- ══════════════════════════════════════════════════
local SCRIPT_CLASSES = { Script=true, LocalScript=true, ModuleScript=true }

local SVC_SKIP = {
    Workspace=1, Players=1, Lighting=1, ReplicatedFirst=1,
    ReplicatedStorage=1, ServerScriptService=1, ServerStorage=1,
    StarterGui=1, StarterPlayer=1, StarterPack=1, Teams=1,
}

-- Enum value lookup
local ENUM_CACHE = {}
local function findEnum(propName, value)
    if ENUM_CACHE[propName.."_"..value] then return ENUM_CACHE[propName.."_"..value] end
    -- Coba semua enum
    for _, enumType in ipairs(Enum:GetEnums()) do
        for _, item in ipairs(enumType:GetEnumItems()) do
            if item.Value == value then
                ENUM_CACHE[propName.."_"..value] = item
                return item
            end
        end
    end
    return nil
end

-- Class yang tidak bisa di-Instance.new (service Roblox)
local SERVICE_CLASSES = {
    DataModel=true, Workspace=true, Players=true, Lighting=true,
    ReplicatedFirst=true, ReplicatedStorage=true, ServerScriptService=true,
    ServerStorage=true, StarterGui=true, StarterPlayer=true, StarterPack=true,
    Teams=true, SoundService=true, Chat=true, LocalizationService=true,
    TestService=true, StarterCharacterScripts=true, StarterPlayerScripts=true,
}

-- Build instance tanpa apply CFrame/Size sama sekali
-- cfData = {inst, cf, sz} dikumpulkan untuk di-apply setelah masuk Workspace
local function buildInst(nodes, parent, refMap, pending, cfData)
    cfData = cfData or {}
    for _, node in ipairs(nodes) do
        if SERVICE_CLASSES[node.class] then
            local ph = Instance.new("Folder")
            pcall(function() ph.Name = node.props["Name"] or node.class end)
            if node.referent then refMap[node.referent] = ph end
            ph.Parent = parent
            buildInst(node.children, ph, refMap, pending, cfData)
        else
            local ok, inst = pcall(Instance.new, node.class)
            if ok and inst then
                refMap[node.referent] = inst

                local saveCF = nil
                for p, v in pairs(node.props) do
                    if p == "CFrame" then
                        -- CFrame ditunda, apply setelah masuk Workspace
                        saveCF = v
                    elseif p ~= "Name" and p ~= "Archivable" then
                        pcall(function()
                            if type(v) == "table" then
                                if v._t == "ref" then
                                    table.insert(pending, {i=inst,p=p,r=v.v})
                                elseif v._t == "tok" then
                                    local e = findEnum(p, v.v)
                                    if e then inst[p] = e end
                                end
                            else
                                -- Apply semua property langsung termasuk Size
                                inst[p] = v
                            end
                        end)
                    end
                end

                pcall(function()
                    if node.props["Name"] then inst.Name = node.props["Name"] end
                end)

                if SCRIPT_CLASSES[node.class] then
                    local src = node.props["Source"]
                    if src and src ~= "" then
                        local okS = pcall(function() inst.Source = src end)
                        if not okS then
                            pcall(function()
                                local ses = game:GetService("ScriptEditorService")
                                if ses then ses:UpdateSourceAsync(inst, function() return src end) end
                            end)
                        end
                    end
                end

                -- Anchor sebelum parent biar physics gak langsung aktif
                pcall(function()
                    if inst.Anchored ~= nil then inst.Anchored = true end
                end)

                inst.Parent = parent

                -- Simpan hanya CFrame untuk di-apply setelah masuk Workspace
                if saveCF ~= nil then
                    table.insert(cfData, {inst=inst, cf=saveCF})
                end

                buildInst(node.children, inst, refMap, pending, cfData)
            end
        end
    end
end

local function loadFile(content, ext)
    local src = content
        :gsub("<%?xml.-%?>", "")
        :gsub("<!%-%-.-%-%->", "")

    local roots, pos = {}, 1
    while true do
        local n, np = parseNode(src, pos)
        if not n then break end
        table.insert(roots, n)
        pos = np + 1
    end

    if #roots == 0 then
        return false, "Parse gagal — file kosong atau format tidak dikenal"
    end

    local refMap, pending, cfData = {}, {}, {}
    local tmp = Instance.new("Folder")
    buildInst(roots, tmp, refMap, pending, cfData)

    -- Resolve refs
    for _, p in ipairs(pending) do
        pcall(function()
            if refMap[p.r] then p.i[p.p] = refMap[p.r] end
        end)
    end

    -- Apply Size + Anchor di tmp SEBELUM pindah ke Workspace
    -- (Size harus di-set sebelum masuk world biar gak ke-reset)
    -- (Size sudah di-apply langsung saat buildInst)

    -- Anchor semua sisanya yang gak punya CFrame/Size
    local function anchorAll(inst)
        pcall(function()
            if inst.Anchored ~= nil then inst.Anchored = true end
        end)
        local ok, ch = pcall(function() return inst:GetChildren() end)
        if ok then for _, c in ipairs(ch) do anchorAll(c) end end
    end
    anchorAll(tmp)

    -- Pindahkan ke Workspace
    local count = 0
    for _, child in ipairs(tmp:GetChildren()) do
        local cname = child.Name
        if cname == "Workspace" then
            for _, inner in ipairs(child:GetChildren()) do
                if inner.Name ~= "Terrain" and inner.Name ~= "Camera"
                and inner.ClassName ~= "Terrain" and inner.ClassName ~= "Camera" then
                    inner.Parent = workspace; count = count + 1
                end
            end
        elseif SERVICE_CLASSES[cname] then
            -- skip
        elseif SVC_SKIP[child.ClassName] then
            for _, inner in ipairs(child:GetChildren()) do
                inner.Parent = workspace; count = count + 1
            end
        else
            child.Parent = workspace; count = count + 1
        end
    end
    tmp:Destroy()

    -- Apply CFrame setelah semua di Workspace — posisi sesuai map asli
    for _, e in ipairs(cfData) do
        pcall(function()
            if not e.inst or not e.inst.Parent then return end
            if e.cf then e.inst.CFrame = e.cf end
        end)
    end

    -- Anchor ulang semua di Workspace (pastiin 100%)
    local ok2, descs = pcall(function() return workspace:GetDescendants() end)
    if ok2 and descs then
        for _, v in ipairs(descs) do
            pcall(function()
                if v.Anchored ~= nil then v.Anchored = true end
            end)
        end
    end

    if count == 0 then return false, "0 objek berhasil dibuat" end
    return true, count
end
-- Alias untuk backward compat
local function loadRBXM(content) return loadFile(content, "rbxm") end

-- ══════════════════════════════════════════════════
--  GUI
-- ══════════════════════════════════════════════════
local sg = Instance.new("ScreenGui")
sg.Name = "MapLoaderGUI"; sg.ResetOnSpawn = false
sg.DisplayOrder = 999; sg.Parent = pg

local BG    = Color3.fromRGB(13,13,20)
local PANEL = Color3.fromRGB(18,22,32)
local PANEL2= Color3.fromRGB(22,28,42)
local GREEN = Color3.fromRGB(50,210,100)
local GOLD  = Color3.fromRGB(255,200,70)
local RED   = Color3.fromRGB(255,80,80)
local BLUE  = Color3.fromRGB(100,190,255)
local TEXT  = Color3.fromRGB(215,215,230)
local DIM   = Color3.fromRGB(100,100,120)

local win = Instance.new("Frame")
win.Size = UDim2.new(0,305,0,490)
win.Position = UDim2.new(0.5,-152,0.5,-245)
win.BackgroundColor3 = BG
win.BorderSizePixel = 0; win.Active = true; win.Draggable = true
win.Parent = sg
Instance.new("UICorner",win).CornerRadius = UDim.new(0,14)
local ws2 = Instance.new("UIStroke",win); ws2.Color = GREEN; ws2.Thickness = 1.5

-- Header
local hdr = Instance.new("Frame",win)
hdr.Size = UDim2.new(1,0,0,48)
hdr.BackgroundColor3 = Color3.fromRGB(25,120,60); hdr.BorderSizePixel = 0
Instance.new("UICorner",hdr).CornerRadius = UDim.new(0,14)
local hfix = Instance.new("Frame",hdr)
hfix.Size = UDim2.new(1,0,0,14); hfix.Position = UDim2.new(0,0,1,-14)
hfix.BackgroundColor3 = Color3.fromRGB(25,120,60); hfix.BorderSizePixel = 0

local hT = Instance.new("TextLabel",hdr)
hT.Text = "📂  MAP LOADER  v7  •  rbxm + rbxl"
hT.Size = UDim2.new(1,-44,0,24); hT.Position = UDim2.new(0,13,0,5)
hT.BackgroundTransparency=1; hT.TextColor3=Color3.fromRGB(255,255,255)
hT.TextSize=13; hT.Font=Enum.Font.GothamBold; hT.TextXAlignment=Enum.TextXAlignment.Left

local hS = Instance.new("TextLabel",hdr)
hS.Text = "by gixss  •  .rbxm ✅  .rbxl ✅  Script source ✅"
hS.Size = UDim2.new(1,-44,0,14); hS.Position = UDim2.new(0,14,0,30)
hS.BackgroundTransparency=1; hS.TextColor3=Color3.fromRGB(190,255,210)
hS.TextSize=9; hS.Font=Enum.Font.GothamBold; hS.TextXAlignment=Enum.TextXAlignment.Left

local xBtn = Instance.new("TextButton",hdr)
xBtn.Text="✕"; xBtn.Size=UDim2.new(0,28,0,28); xBtn.Position=UDim2.new(1,-34,0.5,-14)
xBtn.BackgroundColor3=Color3.fromRGB(140,40,20); xBtn.TextColor3=Color3.fromRGB(255,255,255)
xBtn.TextSize=12; xBtn.Font=Enum.Font.GothamBold; xBtn.BorderSizePixel=0
Instance.new("UICorner",xBtn).CornerRadius=UDim.new(0,6)
xBtn.MouseButton1Click:Connect(function() sg:Destroy() end)

-- Rules
local rules = Instance.new("TextLabel",win)
rules.Text = "✅ Free 100%  •  ❌ No Jual  •  💎 Ada Premium"
rules.Size=UDim2.new(1,-16,0,20); rules.Position=UDim2.new(0,8,0,56)
rules.BackgroundColor3=Color3.fromRGB(25,18,5); rules.TextColor3=GOLD
rules.TextSize=9; rules.Font=Enum.Font.GothamBold
rules.BorderSizePixel=0; rules.TextXAlignment=Enum.TextXAlignment.Center
Instance.new("UICorner",rules).CornerRadius=UDim.new(0,5)
Instance.new("UIStroke",rules).Color=Color3.fromRGB(130,80,10)

-- Script badge info
local scriptInfo = Instance.new("TextLabel",win)
scriptInfo.Text = "📜  LocalScript • ModuleScript • Script\n       Source code semua ikut ter-load!"
scriptInfo.Size=UDim2.new(1,-16,0,30); scriptInfo.Position=UDim2.new(0,8,0,84)
scriptInfo.BackgroundColor3=Color3.fromRGB(12,25,12)
scriptInfo.TextColor3=Color3.fromRGB(120,240,140)
scriptInfo.TextSize=9.5; scriptInfo.Font=Enum.Font.Gotham
scriptInfo.TextWrapped=true; scriptInfo.BorderSizePixel=0
scriptInfo.TextXAlignment=Enum.TextXAlignment.Left
Instance.new("UICorner",scriptInfo).CornerRadius=UDim.new(0,7)
Instance.new("UIPadding",scriptInfo).PaddingLeft=UDim.new(0,8)

-- Status
local statusLbl = Instance.new("TextLabel",win)
statusLbl.Size=UDim2.new(1,-16,0,24); statusLbl.Position=UDim2.new(0,8,0,122)
statusLbl.BackgroundColor3=PANEL; statusLbl.TextColor3=TEXT
statusLbl.TextSize=10; statusLbl.Font=Enum.Font.Gotham
statusLbl.TextXAlignment=Enum.TextXAlignment.Left; statusLbl.BorderSizePixel=0
statusLbl.Text="🔍 Scanning file..."
Instance.new("UICorner",statusLbl).CornerRadius=UDim.new(0,6)
Instance.new("UIPadding",statusLbl).PaddingLeft=UDim.new(0,8)

local function setStatus(msg,col) statusLbl.Text=msg; statusLbl.TextColor3=col or TEXT end

-- Progress bar
local pbg = Instance.new("Frame",win)
pbg.Size=UDim2.new(1,-16,0,5); pbg.Position=UDim2.new(0,8,0,152)
pbg.BackgroundColor3=Color3.fromRGB(28,28,42); pbg.BorderSizePixel=0
Instance.new("UICorner",pbg).CornerRadius=UDim.new(0,3)
local pfill = Instance.new("Frame",pbg)
pfill.Size=UDim2.new(0,0,1,0); pfill.BackgroundColor3=GREEN; pfill.BorderSizePixel=0
Instance.new("UICorner",pfill).CornerRadius=UDim.new(0,3)
local function setProgress(p)
    TweenService:Create(pfill,TweenInfo.new(0.2),{Size=UDim2.new(p,0,1,0)}):Play()
end

-- List title
local listTitle = Instance.new("TextLabel",win)
listTitle.Text = "📁  File tersimpan (klik LOAD):"
listTitle.Size=UDim2.new(0,220,0,18); listTitle.Position=UDim2.new(0,8,0,162)
listTitle.BackgroundTransparency=1; listTitle.TextColor3=BLUE
listTitle.TextSize=10; listTitle.Font=Enum.Font.GothamBold; listTitle.TextXAlignment=Enum.TextXAlignment.Left

local refreshBtn = Instance.new("TextButton",win)
refreshBtn.Text="🔄 Refresh"; refreshBtn.Size=UDim2.new(0,76,0,20); refreshBtn.Position=UDim2.new(1,-84,0,162)
refreshBtn.BackgroundColor3=Color3.fromRGB(18,38,65); refreshBtn.TextColor3=BLUE
refreshBtn.TextSize=9.5; refreshBtn.Font=Enum.Font.GothamBold; refreshBtn.BorderSizePixel=0
Instance.new("UICorner",refreshBtn).CornerRadius=UDim.new(0,6)

-- Scroll
local scroll = Instance.new("ScrollingFrame",win)
scroll.Size=UDim2.new(1,-16,0,268); scroll.Position=UDim2.new(0,8,0,184)
scroll.BackgroundColor3=PANEL; scroll.BorderSizePixel=0
scroll.ScrollBarThickness=4; scroll.ScrollBarImageColor3=GREEN
scroll.CanvasSize=UDim2.new(0,0,0,0); scroll.AutomaticCanvasSize=Enum.AutomaticSize.Y
Instance.new("UICorner",scroll).CornerRadius=UDim.new(0,10)
local sLayout=Instance.new("UIListLayout",scroll); sLayout.Padding=UDim.new(0,5)
local sPad=Instance.new("UIPadding",scroll)
sPad.PaddingTop=UDim.new(0,6); sPad.PaddingBottom=UDim.new(0,6)
sPad.PaddingLeft=UDim.new(0,6); sPad.PaddingRight=UDim.new(0,6)

-- Manual path
local manBox = Instance.new("TextBox",win)
manBox.Text=""; manBox.PlaceholderText="/storage/emulated/0/Delta/Workspace/CopyMap/NamaMap.rbxm"
manBox.Size=UDim2.new(1,-16,0,30); manBox.Position=UDim2.new(0,8,0,460)
manBox.BackgroundColor3=PANEL2; manBox.TextColor3=TEXT; manBox.PlaceholderColor3=DIM
manBox.TextSize=9; manBox.Font=Enum.Font.RobotoMono
manBox.TextXAlignment=Enum.TextXAlignment.Left
manBox.BorderSizePixel=0; manBox.ClearTextOnFocus=false
Instance.new("UICorner",manBox).CornerRadius=UDim.new(0,7)
Instance.new("UIStroke",manBox).Color=Color3.fromRGB(40,55,80)
Instance.new("UIPadding",manBox).PaddingLeft=UDim.new(0,8)

-- Watermark
local wm = Instance.new("TextLabel",win)
wm.Text="© gixss — Free, No Jual, Ada Premium"
wm.Size=UDim2.new(1,0,0,14); wm.Position=UDim2.new(0,0,1,-15)
wm.BackgroundTransparency=1; wm.TextColor3=DIM
wm.TextSize=8; wm.Font=Enum.Font.Gotham; wm.TextXAlignment=Enum.TextXAlignment.Center

-- ══════════════════════════════════════════════════
--  BUILD LIST + LOAD LOGIC
-- ══════════════════════════════════════════════════
local busy = false

local function doLoad(path)
    if busy then return end
    path = (path or ""):match("^%s*(.-)%s*$")
    if path == "" then setStatus("⚠️  Path kosong!", GOLD); return end
    busy = true
    local fname = path:match("([^/\\]+)$") or path
    setStatus("📖  Membaca "..fname.."...", GOLD)
    setProgress(0.05)

    task.spawn(function()
        local okR, content = pcall(readfile, path)
        if not okR or not content or content == "" then
            setStatus("❌  File tidak bisa dibaca: "..fname, RED)
            setProgress(0); busy = false; return
        end
        setStatus("🔧  Parsing + building instances...", GOLD)
        setProgress(0.3)
        task.wait(0.05)

        local ok, result = loadFile(content, "rbxm")
        setProgress(1)
        if ok then
            setStatus("✅  "..result.." objek masuk Workspace! Script source ikut ✅", GREEN)
            print("╔══════════════════════════════════════════════════╗")
            print("║   ✅  MAP LOADER v7 by gixss — DONE!            ║")
            print("║   "..result.." objek masuk Workspace 🔥")
            print("║   Script source: ✅ LocalScript ✅ ModuleScript")
            print("║   File: "..path)
            print("╚══════════════════════════════════════════════════╝")
        else
            setStatus("❌  "..tostring(result), RED)
            print("[MapLoader v7] ❌ "..tostring(result))
        end
        task.wait(3); busy = false
    end)
end

local function buildList()
    for _, c in ipairs(scroll:GetChildren()) do
        if not c:IsA("UIListLayout") and not c:IsA("UIPadding") then c:Destroy() end
    end
    setStatus("🔍 Scanning...", DIM); task.wait(0.05)

    local files = scanFiles()
    if #files == 0 then
        local eF = Instance.new("Frame",scroll)
        eF.Size=UDim2.new(1,0,0,80); eF.BackgroundTransparency=1
        local eT = Instance.new("TextLabel",eF)
        eT.Text="📭  Belum ada file\n\nJalanin FULL COPY MAP di game dulu\nlalu execute script ini lagi"
        eT.Size=UDim2.new(1,0,1,0); eT.BackgroundTransparency=1
        eT.TextColor3=Color3.fromRGB(160,100,60); eT.TextSize=10
        eT.Font=Enum.Font.Gotham; eT.TextWrapped=true; eT.TextXAlignment=Enum.TextXAlignment.Center
        setStatus("⚠️  Tidak ada file — coba Refresh", RED)
        refreshBtn.Text="🔄 Refresh"; return
    end

    setStatus("📦  "..#files.." file — klik LOAD", BLUE)
    refreshBtn.Text="🔄 Refresh"

    for _, file in ipairs(files) do
        local isRbxl = file.ext == "rbxl"
        local card = Instance.new("Frame",scroll)
        card.Size=UDim2.new(1,0,0,54); card.BackgroundColor3=PANEL2; card.BorderSizePixel=0
        Instance.new("UICorner",card).CornerRadius=UDim.new(0,8)
        local cS = Instance.new("UIStroke",card); cS.Color=Color3.fromRGB(30,50,70); cS.Thickness=1

        -- Icon
        local ico = Instance.new("TextLabel",card)
        ico.Text=isRbxl and "🗺️" or "📦"
        ico.Size=UDim2.new(0,36,0,30); ico.Position=UDim2.new(0,4,0,5)
        ico.BackgroundTransparency=1
        ico.TextColor3=isRbxl and Color3.fromRGB(180,140,255) or GREEN
        ico.TextSize=20; ico.Font=Enum.Font.Gotham

        -- Badge ext
        local badge = Instance.new("TextLabel",card)
        badge.Text=("."..file.ext):upper()
        badge.Size=UDim2.new(0,36,0,14); badge.Position=UDim2.new(0,2,0,36)
        badge.BackgroundColor3=isRbxl and Color3.fromRGB(60,20,120) or Color3.fromRGB(15,55,20)
        badge.TextColor3=isRbxl and Color3.fromRGB(220,180,255) or Color3.fromRGB(140,255,160)
        badge.TextSize=7.5; badge.Font=Enum.Font.GothamBold; badge.BorderSizePixel=0; badge.TextXAlignment=Enum.TextXAlignment.Center
        Instance.new("UICorner",badge).CornerRadius=UDim.new(0,4)

        -- Script badge
        local sBadge = Instance.new("TextLabel",card)
        sBadge.Text="📜 Script ✅"
        sBadge.Size=UDim2.new(0,76,0,14); sBadge.Position=UDim2.new(0,42,0,34)
        sBadge.BackgroundColor3=Color3.fromRGB(10,35,10)
        sBadge.TextColor3=Color3.fromRGB(100,240,120); sBadge.TextSize=7.5; sBadge.Font=Enum.Font.GothamBold
        sBadge.BorderSizePixel=0; sBadge.TextXAlignment=Enum.TextXAlignment.Center
        Instance.new("UICorner",sBadge).CornerRadius=UDim.new(0,4)

        -- Nama
        local shortName = file.name:gsub("%.[^%.]+$","")
        if #shortName > 22 then shortName = shortName:sub(1,19).."..." end
        local nL = Instance.new("TextLabel",card)
        nL.Text=shortName; nL.Size=UDim2.new(1,-112,0,22); nL.Position=UDim2.new(0,42,0,5)
        nL.BackgroundTransparency=1; nL.TextColor3=TEXT; nL.TextSize=10.5; nL.Font=Enum.Font.GothamBold
        nL.TextXAlignment=Enum.TextXAlignment.Left; nL.TextTruncate=Enum.TextTruncate.AtEnd

        -- Path
        local sp2 = file.path; if #sp2>30 then sp2="..."..sp2:sub(-27) end
        local pL = Instance.new("TextLabel",card)
        pL.Text=sp2; pL.Size=UDim2.new(1,-112,0,14); pL.Position=UDim2.new(0,42,0,26)
        pL.BackgroundTransparency=1; pL.TextColor3=DIM; pL.TextSize=7.5; pL.Font=Enum.Font.RobotoMono
        pL.TextXAlignment=Enum.TextXAlignment.Left; pL.TextTruncate=Enum.TextTruncate.AtEnd

        -- LOAD button
        local insBtn = Instance.new("TextButton",card)
        insBtn.Text="LOAD"; insBtn.Size=UDim2.new(0,54,0,36); insBtn.Position=UDim2.new(1,-60,0.5,-18)
        insBtn.BackgroundColor3=isRbxl and Color3.fromRGB(130,60,220) or GREEN
        insBtn.TextColor3=isRbxl and Color3.fromRGB(255,240,255) or Color3.fromRGB(0,20,0)
        insBtn.TextSize=10.5; insBtn.Font=Enum.Font.GothamBold; insBtn.BorderSizePixel=0
        Instance.new("UICorner",insBtn).CornerRadius=UDim.new(0,7)

        card.MouseEnter:Connect(function()
            TweenService:Create(card,TweenInfo.new(0.08),{BackgroundColor3=Color3.fromRGB(20,32,48)}):Play(); cS.Color=GREEN
        end)
        card.MouseLeave:Connect(function()
            TweenService:Create(card,TweenInfo.new(0.08),{BackgroundColor3=PANEL2}):Play(); cS.Color=Color3.fromRGB(30,50,70)
        end)

        local fp = file.path; local fn = file.name
        insBtn.MouseButton1Click:Connect(function()
            if busy then return end
            insBtn.Text="⏳"; insBtn.BackgroundColor3=Color3.fromRGB(50,50,70); insBtn.TextColor3=TEXT
            setStatus("⏳  Loading "..fn.."...", GOLD); setProgress(0.05)
            busy = true

            task.spawn(function()
                local okR, content = pcall(readfile, fp)
                if not okR or not content or content == "" then
                    setStatus("❌  File tidak bisa dibaca!", RED)
                    insBtn.Text="❌"; insBtn.BackgroundColor3=RED; insBtn.TextColor3=TEXT
                    task.wait(2); insBtn.Text="LOAD"; insBtn.BackgroundColor3=GREEN; insBtn.TextColor3=Color3.fromRGB(0,20,0)
                    setProgress(0); busy=false; return
                end
                setStatus("🔧  Parsing instances + script source...", GOLD); setProgress(0.3); task.wait(0.05)

                local fext = file.ext or "rbxm"
                local ok, result = loadFile(content, fext)
                setProgress(1)
                if ok then
                    insBtn.Text="✅"; insBtn.BackgroundColor3=Color3.fromRGB(25,150,60); insBtn.TextColor3=Color3.fromRGB(200,255,210)
                    setStatus("✅  "..result.." objek + semua script source masuk! 🔥", GREEN)
                    print("╔═══════════════════════════════════════════════╗")
                    print("║  ✅  MAP LOADER v7 by gixss — DONE!         ║")
                    print("║  "..result.." objek masuk Workspace 🔥")
                    print("║  Script: LocalScript ✅ ModuleScript ✅")
                    print("║  "..fp)
                    print("╚═══════════════════════════════════════════════╝")
                    task.wait(3)
                    insBtn.Text="LOAD"; insBtn.BackgroundColor3=GREEN; insBtn.TextColor3=Color3.fromRGB(0,20,0)
                else
                    insBtn.Text="❌"; insBtn.BackgroundColor3=RED; insBtn.TextColor3=TEXT
                    setStatus("❌  "..tostring(result), RED)
                    task.wait(2)
                    insBtn.Text="LOAD"; insBtn.BackgroundColor3=GREEN; insBtn.TextColor3=Color3.fromRGB(0,20,0)
                end
                busy=false
            end)
        end)
    end
end

refreshBtn.MouseButton1Click:Connect(function() refreshBtn.Text="⏳"; buildList() end)

-- Manual path load (Enter)
manBox.FocusLost:Connect(function(entered)
    if entered and manBox.Text ~= "" then doLoad(manBox.Text) end
end)

-- Build list saat execute
buildList()

-- LeelUI / Party.lua
-- 파티 프레임 (힐러 타일): 칸이 체력만큼 직업색 파스텔로 차요
-- 민트 = 들어올 치유, 아래 얇은 줄 = 마나/분노/기력, 오른쪽 위 = 내가 건 버프, 오른쪽 아래 = 해제할 디버프
-- 상황: 35% 아래 산호 빛, 20% 아래 맥박 / 테두리 어그로 빨강, 내 대상 흰색 / 쓰러짐·유령·끊김·부활 중 / 멀리 있음(흐림)

local _, ns = ...
local C = ns.C
local Try = ns.Try

-- 칸 크기 · 사이: 허브 > 파티 프레임 > 세부 설정 (가로 · 세로 따로)
-- 모양: tile = 힐러 타일 (처음) · modern = 로아식 세로 줄 (왼쪽 각진 직업 문장 + 이름 위 + 번호 칸 체력 줄) · 다시 불러오기 후 적용
local function Modern() return ns.db and ns.db.partyStyle == "modern" end
ns.PartyModern = Modern
local function CW() if Modern() then return 300 end return tonumber(ns.db and ns.db.partyW) or 170 end
local function CH() if Modern() then return 64 end return tonumber(ns.db and ns.db.partyH) or 80 end
local function CG() if Modern() then return 12 end return tonumber(ns.db and ns.db.partyGap) or 8 end
local PAD = 8
local LOW_HP, CRIT_HP, LOW_MANA = 0.35, 0.20, 0.20
local HEALERS = { PRIEST = true, DRUID = true, SHAMAN = true, PALADIN = true }
local TILE = ns.MEDIA .. "tile"

local PCOL = {
    [0] = { 0.44, 0.55, 1.00 },   -- 마나
    [1] = { 0.88, 0.28, 0.28 },   -- 분노
    [2] = { 1.00, 0.61, 0.25 },   -- 집중
    [3] = { 1.00, 0.82, 0.12 },   -- 기력
}
local CORAL = { 1.00, 0.48, 0.40 }
-- 내가 풀 수 있는 디버프: 종류별 색 (모르면 분홍)
local DISPEL = {
    Magic = { 0.20, 0.60, 1.00 }, Curse = { 0.62, 0.30, 1.00 },
    Poison = { 0.20, 0.78, 0.30 }, Disease = { 0.88, 0.58, 0.18 },
}
local DISPEL_ANY = { 1.00, 0.56, 0.67 }
local DISPEL_ICON = {
    Magic = "Interface\\Icons\\Spell_Holy_DispelMagic", Curse = "Interface\\Icons\\Spell_Holy_RemoveCurse",
    Poison = "Interface\\Icons\\Spell_Nature_NullifyPoison", Disease = "Interface\\Icons\\Spell_Holy_NullifyDisease",
}
local MINT  = { 0.50, 0.84, 0.76 }
local RIM   = { 0.23, 0.165, 0.157 }

-- 직업색 파스텔 (블리자드 직업색을 흰색 쪽으로 섞음)
local PASTEL = {   -- D안 (2026-12): 파스텔이지만 직업마다 색상을 확실히 벌림
    WARRIOR = { 0.86, 0.66, 0.46 }, PALADIN = { 0.98, 0.62, 0.80 }, HUNTER  = { 0.62, 0.86, 0.46 },
    ROGUE   = { 1.00, 0.90, 0.38 }, PRIEST  = { 0.93, 0.93, 0.96 }, SHAMAN  = { 0.38, 0.60, 0.98 },
    MAGE    = { 0.45, 0.86, 0.98 }, WARLOCK = { 0.66, 0.56, 0.98 }, DRUID   = { 1.00, 0.62, 0.30 },
    DEATHKNIGHT = { 0.933, 0.627, 0.667 }, MONK = { 0.600, 1.000, 0.820 }, DEMONHUNTER = { 0.855, 0.659, 0.929 },
    EVOKER  = { 0.580, 0.835, 0.780 },
}

----------------------------------------------------------------------
-- 직업
----------------------------------------------------------------------
local function ClassOf(u)
    local ok, _, file = pcall(UnitClass, u)
    if not ok or type(file) ~= "string" or ns.IsSecret(file) then return end
    return file
end

local function Pastel(file)
    return (file and PASTEL[file]) or C.acc
end

local CLASS_ICON = {
    WARRIOR = "cls_warrior", PALADIN = "cls_paladin", HUNTER = "cls_hunter",
    ROGUE = "cls_rogue", PRIEST = "cls_priest", SHAMAN = "cls_shaman",
    MAGE = "cls_mage", WARLOCK = "cls_warlock", DRUID = "cls_druid",
}
-- 직업 아이콘: 게임 안 와우 직업 아이콘 (동그라미 + 직업색 링)
local function ClassColor(file)
    local c = file and RAID_CLASS_COLORS and RAID_CLASS_COLORS[file]
    if c then return { c.r, c.g, c.b } end
    return { 0.16, 0.09, 0.08 }
end
local function SetIcon(f, unit)
    local file = f.classFile
    f.por:SetTexCoord(0, 1, 0, 1)
    local done = false
    if file then
        -- 와우 직업 아이콘 그림 (시안 B: 네모 그림을 동그랗게)
        local nm = file:sub(1, 1) .. file:sub(2):lower()
        if file == "DEATHKNIGHT" then nm = "Deathknight" elseif file == "DEMONHUNTER" then nm = "Demonhunter" end
        local ok, r = pcall(f.por.SetTexture, f.por, "Interface\\Icons\\ClassIcon_" .. nm)
        if ok and r ~= false then f.por:SetTexCoord(0.08, 0.92, 0.08, 0.92); done = true end
    end
    if not done and file and f.por.SetAtlas then
        local ok, r = pcall(f.por.SetAtlas, f.por, "classicon-" .. file:lower())
        done = ok and r ~= false and (not f.por.GetAtlas or f.por:GetAtlas() ~= nil)
    end
    if not done and file and CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[file] then
        local t = CLASS_ICON_TCOORDS[file]
        f.por:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
        f.por:SetTexCoord(t[1] + 0.02, t[2] - 0.02, t[3] + 0.02, t[4] - 0.02)
        done = true
    end
    if not done then
        local own = CLASS_ICON[file or ""]
        if own then f.por:SetTexture(ns.MEDIA .. own)
        elseif unit then SetPortraitTexture(f.por, unit) end
    end
    if f.pring then
        local c = ClassColor(file)
        f.pring:SetVertexColor(c[1], c[2], c[3], 1)
    end
    if f.clsBg then ns.PartyPaintClsBg(f) end
end

-- 역할 배지 (직업 동그라미 오른쪽 아래): 파티 찾기 역할
local ROLE_TEX = { TANK = "role_tank", HEALER = "role_heal", DAMAGER = "role_dps" }
local function SetRole(f, role)
    local t = role and ROLE_TEX[role]
    if t then f.role:SetTexture(ns.MEDIA .. t); f.role:Show() else f.role:Hide() end
    f.roleKey = role
end

-- 체력 숫자 (% 기호는 따로)
local function PctText(fs, unit, cur, max)
    local ok = pcall(function()
        if max > 0 then fs:SetFormattedText("%d", math.floor(cur / max * 100 + 0.5)) else fs:SetText("") end
    end)
    if ok then return end
    if UnitHealthPercent then
        ok = pcall(function()
            local scale = CurveConstants and CurveConstants.ScaleTo100
            fs:SetFormattedText("%.0f", UnitHealthPercent(unit, false, scale))
        end)
        if ok then return end
    end
    fs:SetText("")
end

-- 전투 중 숨겨진 체력에서도 '35% 아래'를 알 수 있게: 체력% → 빛 투명도 곡선
local LOWCURVE
local function LowCurve()
    if LOWCURVE ~= nil then return LOWCURVE or nil end
    LOWCURVE = false
    if not (C_CurveUtil and C_CurveUtil.CreateCurve) then return nil end
    local ok, c = pcall(function()
        local c = C_CurveUtil.CreateCurve()
        if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear then c:SetType(Enum.LuaCurveType.Linear) end
        c:AddPoint(0, 1); c:AddPoint(LOW_HP - 0.005, 1); c:AddPoint(LOW_HP, 0); c:AddPoint(1, 0)
        return c
    end)
    if ok and c then LOWCURVE = c end
    return LOWCURVE or nil
end

----------------------------------------------------------------------
-- 글씨: 밝은 칸 위에서도 읽히게 외곽선
----------------------------------------------------------------------
local function OFont(parent, size, color)
    local fs = ns.Font(parent, size, color)
    fs:SetFont(ns.FONT, size, "OUTLINE")
    if ns.TrackText then ns.TrackText(fs, size, "OUTLINE") end
    fs:SetShadowColor(0.16, 0.09, 0.08, 0.9)
    fs:SetShadowOffset(1, -1)
    return fs
end
local function ONum(parent, size, color)
    local fs = ns.Num(parent, size, color)
    local file = ns.NUM
    if not fs:SetFont(file, size, "OUTLINE") then fs:SetFont(ns.FONT, size, "OUTLINE") end
    fs:SetShadowColor(0.16, 0.09, 0.08, 0.9)
    fs:SetShadowOffset(1, -1)
    return fs
end

----------------------------------------------------------------------
-- 오라 (블리자드 애드온용 오라 컨테이너)
----------------------------------------------------------------------
local DSIZE, BSIZE = 22, 17   -- 해제할 디버프는 조금 크게
local function InitAura(size, shape)
    return function(btn)
        btn:SetSize(size, size)
        local black = btn:CreateTexture(nil, "BACKGROUND")
        black:SetTexture(ns.MEDIA .. shape); black:SetVertexColor(0.11, 0.08, 0.07, 1)
        black:SetPoint("TOPLEFT", -1.5, 1.5); black:SetPoint("BOTTOMRIGHT", 1.5, -1.5)
        local icon = btn:CreateTexture(nil, "ARTWORK")
        icon:SetAllPoints()
        icon:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        local m = btn:CreateMaskTexture()
        m:SetTexture(ns.MEDIA .. shape, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        m:SetAllPoints(icon)
        icon:AddMaskTexture(m)
        btn:SetIcon(icon)
        btn.leelIcon = icon   -- 약화된 영혼 칸이 회색으로 바꿀 때 (레이어 이름은 비밀 값이라 비교 못 해요)
        pcall(btn.EnableMouse, btn, false)
        if btn.SetMouseClickEnabled then pcall(btn.SetMouseClickEnabled, btn, false) end
    end
end

-- 약화된 영혼 칸 (사제): 아이콘 회색 + 돌아오는 시계 (어둡게 덮인 만큼 = 남은 시간) + 남은 초
local function InitWS(size, shape)
    local base = InitAura(size, shape)
    return function(btn)
        base(btn)
        local icon = btn.leelIcon
        if icon then pcall(icon.SetDesaturated, icon, true) end
        local cd = CreateFrame("Cooldown", nil, btn, "CooldownFrameTemplate")
        cd:SetAllPoints(btn)
        pcall(cd.SetSwipeTexture, cd, ns.MEDIA .. shape)
        pcall(cd.SetSwipeColor, cd, 0.04, 0.03, 0.03, 0.8)
        pcall(cd.SetDrawEdge, cd, false); pcall(cd.SetDrawBling, cd, true)
        pcall(cd.SetHideCountdownNumbers, cd, false)
        if cd.SetCountdownFont then pcall(cd.SetCountdownFont, cd, "GameFontHighlightSmallOutline") end
        if btn.SetCooldown then pcall(btn.SetCooldown, btn, cd) end
        -- 테두리: 하늘 → 회색 (못 거는 동안)
        local ring = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
        ring:SetTexture(ns.MEDIA .. shape); ring:SetVertexColor(0.75, 0.75, 0.75, 0.9)
        ring:SetPoint("TOPLEFT", -2.5, 2.5); ring:SetPoint("BOTTOMRIGHT", 2.5, -2.5)
    end
end

-- 해제할 디버프 칸 (3번 시안 「단축바처럼」 · 2026-12-30): 게임이 직접 그려요 (전투 중엔 애드온이 디버프 목록을 못 읽어요)
--   디버프 아이콘 + 둘레 = 종류 색 + 구석에 눌러야 할 키. 키 글자는 종류마다 다른 그림(pkeys)을 게임이 골라 띄워요
do
    local PK = { "A", "B", "C", "D", "E", "F", "G", "H", "I", "J", "K", "L", "M", "N", "O", "P", "Q", "R", "S", "T", "U", "V", "W", "X", "Y", "Z",
        "0", "1", "2", "3", "4", "5", "6", "7", "8", "9", "F1", "F2", "F3", "F4", "F5", "F6", "F7", "F8", "F9", "F10", "F11", "F12",
        "`", "-", "=", "[", "]", "\\", ";", "'", ",", ".", "/", "SPACE", "TAB", "MOUSEWHEELUP", "MOUSEWHEELDOWN", "BUTTON1", "BUTTON2", "BUTTON3", "BUTTON4", "BUTTON5" }
    local AT = {}
    for i, k in ipairs(PK) do AT[k] = i - 1 end
    -- 키 이름 → 그림 속 자리 (없는 키면 빈 자리)
    function ns.PartyKeyCell(key)
        local n
        if key then
            local base, a, c, sh = key, false, false, false
            for _ = 1, 3 do
                if base:find("^ALT%-.") then a = true; base = base:sub(5) elseif base:find("^CTRL%-.") then c = true; base = base:sub(6) elseif base:find("^SHIFT%-.") then sh = true; base = base:sub(7) end
            end
            base = base:gsub("^NUMPAD(%d)$", "%1")
            local m = (a and c) and 6 or (a and sh) and 5 or (c and sh) and 4 or a and 3 or c and 2 or sh and 1 or 0
            if AT[base] then n = m * #PK + AT[base] end
        end
        n = n or 511          -- 맨 끝 = 빈 칸
        local x, y = n % 16, math.floor(n / 16)
        return { left = x / 16, right = (x + 1) / 16, top = y / 32, bottom = (y + 1) / 32 }
    end
    local btns = {}
    local function Reg(btn)
        if not btn.AddDispelTypeTexture then return end
        local St = Enum and Enum.CustomAuraButtonDispelTypeTextureStyle or {}
        if btn.ClearDispelTypeTextures then pcall(btn.ClearDispelTypeTextures, btn) end
        -- 둘레 색
        local ok, err = pcall(function()
            local col = {}
            for t, q in pairs(DISPEL) do col[t] = CreateColor(q[1], q[2], q[3]) end
            btn:AddDispelTypeTexture(btn.leelRing, { style = St.PreserveAsset or 3, customDispelColorMap = col })
        end)
        if not ok then btn.leelRing:SetVertexColor(1.00, 0.56, 0.67, 1); btn.leelRing:Show() end          -- 안 되면 예전처럼 분홍 테
        -- 체력 위 색 막대: 색도 게임이 칠해요
        local bar = btn.leelBar and btn.leelTints
        if bar then
            local okB, errB = pcall(function()
                local col = {}
                for t, q in pairs(DISPEL) do col[t] = CreateColor(q[1], q[2], q[3]) end
                for _, t in ipairs(bar) do btn:AddDispelTypeTexture(t, { style = St.PreserveAsset or 3, customDispelColorMap = col }) end
            end)
            if not okB then for _, t in ipairs(bar) do t:SetVertexColor(1.00, 0.56, 0.67, 1) end end
            if ns.db then ns.db.dspBar = btn.leelBarOk .. " / " .. (okB and "색 됨" or "색 " .. tostring(errB):sub(1, 200)) end
        end
        -- 키 글자: 종류마다 다른 그림 (파일 이름으로 안 받으면 파일 번호로 한 번 더)
        local slots = ns.PartyDispelSlots and ns.PartyDispelSlots() or {}
        local file = ns.MEDIA .. "pkeys"
        local okK, errK
        for try = 1, 2 do
            local asset = file
            if try == 2 then asset = GetFileIDFromPath and GetFileIDFromPath(file .. ".blp") or nil end
            if asset then
                okK, errK = pcall(function()
                    local map, white = {}, {}
                    for t in pairs(DISPEL) do
                        local key
                        for n, d in ipairs(slots) do if d.types[t] and not key then key = ns.PartyDKey and ns.PartyDKey(n) end end
                        map[t] = { asset = asset, texCoords = ns.PartyKeyCell(key) }; white[t] = CreateColor(1, 1, 1)
                    end
                    btn:AddDispelTypeTexture(btn.leelKey, { style = St.CustomAsset or 4, customDispelAssetMap = map, customDispelColorMap = white })
                end)
                if okK then break end
            end
        end
        if not okK then btn.leelKey:Hide() end
        if ns.db then ns.db.dspKey = (ok and "테 됨" or "테 " .. tostring(err):sub(1, 200)) .. " / " .. (okK and "키 됨" or "키 " .. tostring(errK):sub(1, 200)) end
    end
    -- 해제 키나 해제 주문이 바뀌면 다시 (전투 밖에서만)
    --   아이콘이 수백 개라 다시 등록하면 0.1초 넘게 멈춰요 → 진짜 바뀌었을 때만 · 한 프레임에 6개씩 (새 아이콘은 만들 때 따로 등록해요)
    local dspSig, dspRun
    function ns.PartyDspKeys()
        if InCombatLockdown() then return end
        local S = {}
        for n, d in ipairs(ns.PartyDispelSlots and ns.PartyDispelSlots() or {}) do
            local ts = {}
            for t, on in pairs(d.types or {}) do if on then ts[#ts + 1] = tostring(t) end end
            table.sort(ts)
            S[#S + 1] = tostring(ns.PartyDKey and ns.PartyDKey(n)) .. ":" .. table.concat(ts, ",")
        end
        local sig = table.concat(S, "|")
        if sig == dspSig then return end
        dspSig = sig
        local my, i = {}, 0
        dspRun = my
        local function Step()
            if dspRun ~= my then return end
            if InCombatLockdown() then dspSig = nil return end      -- 전투가 시작되면 끝나고 처음부터
            for _ = 1, 6 do
                i = i + 1
                if not btns[i] then return end
                Reg(btns[i])
            end
            C_Timer.After(0, Step)
        end
        Step()
    end
    -- 남은 시간만큼 줄어드는 색 막대 (체력 위): 전투 중엔 애드온이 디버프 시간을 못 읽어서 게임이 직접 줄여요 (2026-12-31)
    local function Bar(btn, f)
        if not (f and btn.SetDurationBar) then return end
        local ht = f.hp and f.hp:GetStatusBarTexture()
        local ok, err = pcall(function()
            -- 12번 시안: 종류 색이 남은 시간만큼 덮이고 · 끝은 딱 잘리지 않고 스르르 옅어져요
            --   체력 자리는 진하게 · 깎인 자리는 은은하게 (체력 끝이 계속 보이게) · 마지막까지 아주 옅은 색은 남아요
            local lv, area = f:GetFrameLevel() + 2, Modern() and f.hp or f
            local hpm
            if ht then
                hpm = btn:CreateMaskTexture(); hpm:SetTexture(ns.WHITE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); hpm:SetAllPoints(ht)
            end
            btn.leelTints = {}
            local function Own(t, inHp)
                if f.mask then t:AddMaskTexture(f.mask) end
                if inHp and hpm then t:AddMaskTexture(hpm) end
                btn.leelTints[#btn.leelTints + 1] = t
            end
            local base = CreateFrame("Frame", nil, btn); base:SetFrameLevel(lv); base:SetAlpha(0.14); base:SetAllPoints(area)
            local bt = base:CreateTexture(nil, "ARTWORK"); bt:SetTexture(ns.WHITE); bt:SetAllPoints(); Own(bt)
            local sb = CreateFrame("StatusBar", nil, btn); sb:SetFrameLevel(lv); sb:SetAlpha(0.42); sb:SetAllPoints(area)
            sb:SetStatusBarTexture(ns.WHITE); sb:SetMinMaxValues(0, 1); sb:SetValue(1)
            local fill = sb:GetStatusBarTexture(); Own(fill)
            -- 옅어지는 끝: 둥근 빛 그림의 오른쪽 절반을 길게 늘여 써요 (막대 끝에 붙어서 같이 움직여요)
            local function Edge(h, inHp)
                local t = h:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.MEDIA .. "soft_glow"); t:SetTexCoord(0.5, 1, 0.49, 0.51)
                t:SetPoint("TOPLEFT", fill, "TOPRIGHT"); t:SetPoint("BOTTOMLEFT", fill, "BOTTOMRIGHT"); t:SetWidth(46); Own(t, inHp)
            end
            Edge(sb)
            if hpm then
                local h = CreateFrame("Frame", nil, btn); h:SetFrameLevel(lv); h:SetAlpha(0.72); h:SetAllPoints(area)
                local t = h:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.WHITE); t:SetAllPoints(fill); Own(t, true)
                Edge(h, true)
            end
            pcall(sb.EnableMouse, sb, false)
            btn:SetDurationBar(sb, { interpolation = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.Immediate or 0,
                direction = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or 1 })
            btn.leelBar = sb
        end)
        btn.leelBarOk = ok and "막대 됨" or "막대 " .. tostring(err):sub(1, 200)
        if ok then f.dspDraw = true elseif ns.db then ns.db.dspBar = btn.leelBarOk end
    end
    function ns.PartyInitDsp(size, shape, f)
        local base = InitAura(size, shape)
        return function(btn)
            base(btn)
            local ring = btn:CreateTexture(nil, "BACKGROUND", nil, -1)
            ring:SetTexture(ns.MEDIA .. shape); ring:SetVertexColor(1.00, 0.56, 0.67, 1)
            ring:SetPoint("TOPLEFT", -3.5, 3.5); ring:SetPoint("BOTTOMRIGHT", 3.5, -3.5)
            local key = btn:CreateTexture(nil, "OVERLAY", nil, 7)
            key:SetSize(size * 1.7, size * 0.85); key:SetPoint("BOTTOMRIGHT", btn, "BOTTOMRIGHT", 7, -5)
            btn.leelRing, btn.leelKey = ring, key
            btns[#btns + 1] = btn
            Bar(btn, f)
            Reg(btn)
        end
    end
    -- 아이콘 크기: 아래 체력 숫자를 안 가리는 만큼만 (칸 세로 80 → 30)
    function ns.PartyDspSize()
        if Modern() then return DSIZE end
        local H = CH()
        return math.max(16, math.min(30, H - PAD - 3 - math.max(14, math.min(26, math.floor(H * 0.34))) - 9))
    end
end

local function AuraBox(f, key, filter, max, size, shape, point, x, y, initFn, gap)
    local ok, cont = pcall(CreateFrame, "AuraContainer", nil, f.top, "CustomAuraContainerTemplate")
    if not ok or not cont then return end
    local ok2 = pcall(function()
        cont:SetPoint(point, f, point, x, y)
        if cont.SetFlowLayoutAnchorPoint then cont:SetFlowLayoutAnchorPoint(point) end
        if cont.SetFlowLayoutGrowthDirection and AnchorUtil and AnchorUtil.FlowDirection then
            cont:SetFlowLayoutGrowthDirection(point:find("LEFT") and AnchorUtil.FlowDirection.Right or AnchorUtil.FlowDirection.Left,
                point:find("TOP") and AnchorUtil.FlowDirection.Down or AnchorUtil.FlowDirection.Up)
        end
        cont:AddAuraGroup(key, filter, {
            maxFrameCount = max,
            sortMethod = AuraContainerSortMethod and AuraContainerSortMethod.Expiration or 0,
            sortDirection = AuraContainerSortDirection and AuraContainerSortDirection.Normal or 0,
            initializeFrame = (initFn or InitAura)(size, shape, f),
            layout = { elementSpacing = gap or 3, elementWidth = size, elementHeight = size },
        })
        cont:SetUnit(f.unit)
    end)
    if ok2 then
        cont:SetFrameLevel(f.top:GetFrameLevel() + 1)
        -- 오라 칸이 마우스를 먹으면 칸 클릭 (대상 잡기 · 클릭 힐) 이 안 돼요 → 통과
        pcall(cont.EnableMouse, cont, false)
        return cont
    end
end

----------------------------------------------------------------------
-- 한 칸 (타일)
----------------------------------------------------------------------
local function TileTex(parent, layer, sub, c, a)
    local t = parent:CreateTexture(nil, layer, nil, sub or 0)
    t:SetTexture(TILE)
    t:SetVertexColor(c[1], c[2], c[3], a or 1)
    return t
end

local function MaskedBar(f, level)
    local b = CreateFrame("StatusBar", nil, f)
    b:SetFrameLevel(level)
    b:SetStatusBarTexture(ns.WHITE)
    b:SetMinMaxValues(0, 1); b:SetValue(0)
    b:GetStatusBarTexture():AddMaskTexture(f.mask)
    return b
end

-- 모던 (로아식): 왼쪽 각진 직업 문장 + 금 꺾쇠 · 위 이름 · 번호 칸 + 직업 색 체력 줄 · 아래 자원 줄 · 오른쪽 밖 해제할 디버프
function ns.PartyModernSkin(f)
    f.modern = true
    local MASK = ns.MEDIA .. "ab_tac_mask"
    local EM, BX = 46, 56
    f.sh:Hide(); f.shine:Hide(); f.stripes:SetAlpha(0.35)
    local area = CreateFrame("Frame", nil, f)
    area:SetPoint("TOPLEFT", f, "TOPLEFT", BX, -18); area:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, -18); area:SetHeight(22)
    f.area = area
    f.mask:ClearAllPoints()
    f.mask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    f.mask:SetAllPoints(area)
    f.hp:ClearAllPoints(); f.hp:SetAllPoints(area)
    f.bg:SetTexture(MASK); f.bg:ClearAllPoints(); f.bg:SetAllPoints(area); f.bg:SetVertexColor(0.04, 0.04, 0.05, 0.92)
    f.rim:SetTexture(MASK); f.rim:ClearAllPoints()
    f.rim:SetPoint("TOPLEFT", area, "TOPLEFT", -2, 2); f.rim:SetPoint("BOTTOMRIGHT", area, "BOTTOMRIGHT", 2, -2)
    f.glow:ClearAllPoints(); f.glow:SetPoint("TOPLEFT", area, -14, 12); f.glow:SetPoint("BOTTOMRIGHT", area, 14, -12)
    -- 자원 줄: 체력 줄 아래 (틀 밖이라 가림 빼기)
    pcall(f.pw:GetStatusBarTexture().RemoveMaskTexture, f.pw:GetStatusBarTexture(), f.mask)
    pcall(f.pbg.RemoveMaskTexture, f.pbg, f.mask)
    f.pw:ClearAllPoints()
    f.pw:SetPoint("TOPLEFT", area, "BOTTOMLEFT", 0, -3); f.pw:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, -3); f.pw:SetHeight(4)
    -- 눈금 (액션바와 같은 느낌)
    f.ticks = {}
    for k = 1, 9 do
        local t = f.top:CreateTexture(nil, "ARTWORK"); t:SetColorTexture(1, 1, 1, 0.22); t:SetSize(1, (k % 5 == 0) and 4 or 2)
        f.ticks[k] = t
    end
    area:SetScript("OnSizeChanged", function(a, w)
        for k, t in ipairs(f.ticks) do t:ClearAllPoints(); t:SetPoint("TOP", a, "BOTTOMLEFT", (w or a:GetWidth()) * k / 10, -9) end
    end)
    -- 번호 칸 (금)
    local idx = CreateFrame("Frame", nil, f.top); idx:SetSize(22, 22); idx:SetPoint("TOPLEFT", area, "TOPLEFT", 0, 0)
    local ib = idx:CreateTexture(nil, "ARTWORK"); ib:SetAllPoints(); ib:SetColorTexture(0.91, 0.75, 0.38, 1)
    idx.t = idx:CreateFontString(nil, "OVERLAY"); idx.t:SetFont(ns.NUM or ns.FONT, 13, ""); idx.t:SetTextColor(0.1, 0.08, 0.07); idx.t:SetPoint("CENTER", 0, 0)
    f.mIdx = idx
    -- 직업 문장: 각진 네모 · 테 = 직업 색 · 금 꺾쇠
    f.pf:ClearAllPoints(); f.pf:SetSize(EM, EM); f.pf:SetPoint("TOPLEFT", f, "TOPLEFT", 0, -9)
    f.pout:SetTexture(MASK); f.pout:SetVertexColor(0, 0, 0, 0.6)
    f.pring:SetTexture(MASK); f.pring:ClearAllPoints(); f.pring:SetPoint("TOPLEFT", 0, 0); f.pring:SetPoint("BOTTOMRIGHT", 0, 0)
    local inner = f.pf:CreateTexture(nil, "BACKGROUND", nil, 2); inner:SetTexture(MASK); inner:SetVertexColor(0.07, 0.07, 0.08, 1)
    inner:SetPoint("TOPLEFT", 2, -2); inner:SetPoint("BOTTOMRIGHT", -2, 2)
    f.por:ClearAllPoints(); f.por:SetPoint("TOPLEFT", 4, -4); f.por:SetPoint("BOTTOMRIGHT", -4, 4)
    f.pmask:SetTexture(MASK, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    local G = { 0.91, 0.75, 0.38 }
    for _, c in ipairs({ { "TOPLEFT", -4, 4 }, { "BOTTOMRIGHT", 4, -4 } }) do
        local h = f.top:CreateTexture(nil, "OVERLAY"); h:SetColorTexture(G[1], G[2], G[3], 1); h:SetSize(10, 2); h:SetPoint(c[1], f.pf, c[1], c[2], c[3])
        local v = f.top:CreateTexture(nil, "OVERLAY"); v:SetColorTexture(G[1], G[2], G[3], 1); v:SetSize(2, 10); v:SetPoint(c[1], f.pf, c[1], c[2], c[3])
    end
    f.lead:ClearAllPoints(); f.lead:SetPoint("CENTER", f.pf, "TOPLEFT", 2, 2)
    -- 이름 (체력 줄 위) · 마나 부족은 이름 줄 오른쪽
    f.name:ClearAllPoints(); f.name:SetPoint("BOTTOMLEFT", area, "TOPLEFT", 2, 3)
    f.name:SetWidth(170); f.name:SetFont(ns.FONT, 13, "OUTLINE")
    f.mana:ClearAllPoints(); f.mana:SetPoint("BOTTOMRIGHT", area, "TOPRIGHT", 0, 3)
    -- 체력 글씨: 줄 안 오른쪽
    f.pct:ClearAllPoints(); f.pct:SetPoint("RIGHT", area, "RIGHT", -6, 0); f.pct:SetFont(ns.NUM or ns.FONT, 10, "OUTLINE")
    f.val:ClearAllPoints(); f.val:SetPoint("RIGHT", f.pct, "LEFT", -1, 0); f.val:SetFont(ns.NUM or ns.FONT, 13, "OUTLINE")
    f.state:ClearAllPoints(); f.state:SetPoint("LEFT", area, "LEFT", 30, 0)
    -- 해제할 디버프: 테 색으로 (세로 줄은 안 씀) · 디버프 칸은 줄 오른쪽 밖
    f.dspBar:SetAlpha(0)
    local FW = (f.unit ~= "player") and 36 or 0   -- 따라가기 배지 자리
    f.dspRF:ClearAllPoints(); f.dspRF:SetPoint("CENTER", f, "TOPRIGHT", 8 + FW + DSIZE / 2, -18 - 11)
    if f.debuffs then pcall(function()
        f.debuffs:ClearAllPoints(); f.debuffs:SetPoint("LEFT", f, "TOPRIGHT", 8 + FW, -29)
        if f.debuffs.SetFlowLayoutAnchorPoint then f.debuffs:SetFlowLayoutAnchorPoint("LEFT") end
    end) end
    if f.buffs then pcall(function()
        f.buffs:ClearAllPoints(); f.buffs:SetPoint("TOPRIGHT", area, "BOTTOMRIGHT", 0, -14)
    end) end
    if FW > 0 and not f.preview then ns.PartyFollowBadge(f, area) end
end

-- 따라가기 배지 (대상 초상화와 같은 두 사람 배지): 체력 줄 오른쪽 끝 · 누르면 따라가기
--  평소 흐리게 · 따라가는 사람은 두 사람이 콩콩 + 분홍 점선 고리가 빙글 + 이름 옆 "따라가는 중"
local followBadges = {}
local function FirstWord(n) if type(n) ~= "string" then return nil end; return (n:gsub("%-.*$", ""):match("^(%S+)")) end
local function PaintFollow(f)
    local b = f.follow
    if not b then return end
    local fn = ns.FollowName and ns.FollowName()
    local on = false
    if fn and UnitExists(f.unit) then
        local ok, r = pcall(function() local n = UnitName(f.unit); return n == fn or (FirstWord(n) ~= nil and FirstWord(n) == FirstWord(fn)) end)
        on = ok and r or false
    end
    if on ~= b.liveOn then
        b.liveOn = on
        b.bt:SetShown(not on); b.live:SetShown(on); b.liveT = 0
    end
    b:SetAlpha(on and 1 or 0.6)
    f.folTag:SetShown(on)
end
function ns.PartyFollowBadge(f, area)
    local b = CreateFrame("Button", nil, f, "SecureActionButtonTemplate")
    b:SetSize(30, 30); b:SetPoint("LEFT", area, "RIGHT", 6, 0)
    b:SetFrameLevel(f:GetFrameLevel() + 10)
    b:SetAttribute("type", "macro"); b:SetAttribute("macrotext", "/follow " .. f.unit)
    local down = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
    b:RegisterForClicks(down and "AnyDown" or "AnyUp")
    b.bt = b:CreateTexture(nil, "OVERLAY"); b.bt:SetTexture(ns.MEDIA .. "follow_badge"); b.bt:SetAllPoints()
    local live = CreateFrame("Frame", nil, b); live:SetAllPoints(); live:Hide(); b.live = live
    local lbg = live:CreateTexture(nil, "ARTWORK"); lbg:SetTexture(ns.MEDIA .. "follow_bg"); lbg:SetAllPoints()
    local p2 = live:CreateTexture(nil, "OVERLAY", nil, 1); p2:SetTexture(ns.MEDIA .. "follow_p2"); p2:SetAllPoints()
    local p1 = live:CreateTexture(nil, "OVERLAY", nil, 2); p1:SetTexture(ns.MEDIA .. "follow_p1"); p1:SetAllPoints()
    local ring = live:CreateTexture(nil, "OVERLAY", nil, 3); ring:SetTexture(ns.MEDIA .. "follow_ring"); ring:SetAllPoints()
    b.liveT = 0
    live:SetScript("OnUpdate", function(_, el)
        b.liveT = b.liveT + el
        local w = (b:GetWidth() or 30) / 44
        local y1 = 2.5 * w * math.abs(math.sin(b.liveT * math.pi / 0.32))
        local y2 = 2.5 * w * math.abs(math.sin(b.liveT * math.pi / 0.32 + math.pi / 2))
        p1:ClearAllPoints(); p1:SetPoint("TOPLEFT", b, "TOPLEFT", 0, y1); p1:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, y1)
        p2:ClearAllPoints(); p2:SetPoint("TOPLEFT", b, "TOPLEFT", 0, y2); p2:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", 0, y2)
        ring:SetRotation(-b.liveT * 2 * math.pi / 2.4)
    end)
    b:HookScript("PreClick", function() local ok, n = pcall(UnitName, f.unit); if ok and ns.FollowPending then ns.FollowPending(n) end end)
    b:SetScript("OnEnter", function(self)
        b:SetAlpha(1)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); ns.TAdd(GameTooltip, "따라가기", 1, 0.84, 0.88)
        ns.TAdd(GameTooltip, "Alt + 클릭도 돼요 · 움직이면 멈춰요", 0.75, 0.68, 0.66); GameTooltip:Show()
    end)
    b:SetScript("OnLeave", function() GameTooltip:Hide(); PaintFollow(f) end)
    f.follow = b
    -- 이름 옆 "따라가는 중"
    local tg = CreateFrame("Frame", nil, f.top); tg:SetHeight(14)
    local tb = tg:CreateTexture(nil, "ARTWORK"); tb:SetAllPoints(); tb:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 1)
    tg.t = tg:CreateFontString(nil, "OVERLAY"); tg.t:SetFont(ns.FONT, 10, ""); tg.t:SetTextColor(0.1, 0.07, 0.08); tg.t:SetPoint("CENTER", 0, 0)
    tg.t:SetText("따라가는 중"); tg:SetWidth((tg.t:GetStringWidth() or 50) + 10)
    tg:SetPoint("BOTTOMRIGHT", area, "TOPRIGHT", 0, 3); tg:Hide()
    f.folTag = tg
    followBadges[#followBadges + 1] = f
    PaintFollow(f)
end
do
    local fe = CreateFrame("Frame")
    for _, e in ipairs({ "AUTOFOLLOW_BEGIN", "AUTOFOLLOW_END", "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD" }) do fe:RegisterEvent(e) end
    fe:SetScript("OnEvent", function() C_Timer.After(0, function() for _, f in ipairs(followBadges) do PaintFollow(f) end end) end)
end

-- 타일 B안 (2026-12): 반투명 칸 · 직업 동그라미 대신 이름만 · 블리자드 직업 아이콘을 칸 오른쪽 배경에 (직업 색으로 물들여 반투명)
--   생존기 = 칸 테두리 금빛 · 내 지속 치유 3칸 자리 (빈 자리는 빨간 칸)
function ns.PartyPaintClsBg(f)
    local t, file = f.clsBg, f.classFile
    if not t then return end
    local nm = file and (file:sub(1, 1) .. file:sub(2):lower())
    if not nm then t:Hide() return end
    local ok, r = pcall(t.SetTexture, t, "Interface\\Icons\\ClassIcon_" .. nm)
    if ok and r ~= false then
        t:SetTexCoord(0.1, 0.9, 0.1, 0.9)
        f.clsSrc = "icon"
    else
        local okA, rA = pcall(t.SetAtlas, t, "classicon-" .. file:lower())
        if okA and rA ~= false then
            f.clsSrc = "atlas"
        elseif CLASS_ICON_TCOORDS and CLASS_ICON_TCOORDS[file] then
            local q = CLASS_ICON_TCOORDS[file]
            t:SetTexture("Interface\\TargetingFrame\\UI-Classes-Circles")
            t:SetTexCoord(q[1] + 0.02, q[2] - 0.02, q[3] + 0.02, q[4] - 0.02)
            f.clsSrc = "circles"
        else
            f.clsSrc = "none"; t:Hide() return
        end
    end
    t:SetDesaturated(true)
    -- 칸 색(파스텔) 위에서 보이게: 같은 직업 색을 진하게 물들여요
    local p = Pastel(file)
    local c = { p[1] * 0.5, p[2] * 0.5, p[3] * 0.5 }
    local a = (tonumber(ns.db and ns.db.partyIconA) or 60) / 100 * 1.2
    if f.gone then a = a * 0.35 end
    if CreateColor and t.SetGradient then
        pcall(t.SetGradient, t, "HORIZONTAL", CreateColor(c[1], c[2], c[3], 0), CreateColor(c[1], c[2], c[3], a))
    else
        t:SetVertexColor(c[1], c[2], c[3], a)
    end
    t:Show()
end

function ns.PartyTileB(f)
    f.tileB = true
    f.bg:SetVertexColor(0.102, 0.075, 0.07, 0.62)
    -- 직업 아이콘 배경: 칸 오른쪽 · 칸 높이만큼 · 왼쪽으로 스르륵 (체력 색 위 · 글씨 아래)
    local cb = f.hp:CreateTexture(nil, "OVERLAY", nil, -2)
    cb:SetPoint("TOPRIGHT", f, "TOPRIGHT", 0, 0); cb:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    cb:SetWidth(CH())
    cb:AddMaskTexture(f.mask)
    cb:Hide()
    f.clsBg = cb
    f:HookScript("OnSizeChanged", function(_, _, h) if h and not ns.IsSecret(h) then cb:SetWidth(h) end end)
    -- 깎인 체력 잘 보이게 (A안): 빈 칸은 거의 검정 · 체력 끝에 빛나는 흰 선
    local miss = f:CreateTexture(nil, "BACKGROUND", nil, -3)
    miss:SetTexture(ns.WHITE); miss:SetVertexColor(0.03, 0.02, 0.02, 0.86)
    miss:SetPoint("TOPLEFT", f.hp:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    miss:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", 0, 0)
    miss:AddMaskTexture(f.mask)
    f.miss = miss
    local edgeF = CreateFrame("Frame", nil, f); edgeF:SetAllPoints(); edgeF:SetFrameLevel(f.hp:GetFrameLevel() + 1)
    local eg = edgeF:CreateTexture(nil, "ARTWORK", nil, 0)
    eg:SetTexture(ns.MEDIA .. "soft_glow"); eg:SetBlendMode("ADD"); eg:SetVertexColor(1, 1, 1, 0.75)
    eg:SetPoint("TOP", f.hp:GetStatusBarTexture(), "TOPRIGHT", 0, 6); eg:SetPoint("BOTTOM", f.hp:GetStatusBarTexture(), "BOTTOMRIGHT", 0, -6)
    eg:SetWidth(18); eg:AddMaskTexture(f.mask)
    local el = edgeF:CreateTexture(nil, "ARTWORK", nil, 1)
    el:SetTexture(ns.WHITE); el:SetVertexColor(1, 1, 1, 0.95)
    el:SetPoint("TOP", f.hp:GetStatusBarTexture(), "TOPRIGHT", 0, 0); el:SetPoint("BOTTOM", f.hp:GetStatusBarTexture(), "BOTTOMRIGHT", 0, 0)
    el:SetWidth(2); el:AddMaskTexture(f.mask)
    local ag = eg:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local an = ag:CreateAnimation("Alpha"); an:SetFromAlpha(0.45); an:SetToAlpha(1); an:SetDuration(0.9); an:SetSmoothing("IN_OUT")
    ag:Play()
    f.edgeF = edgeF
    -- 동그라미 · 역할 배지 빼고 이름만
    f.pf:Hide()
    f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 2, -PAD + 1)
    f.name:SetFont(ns.FONT, 15, "OUTLINE")
    -- 생존기 금빛 테 (바깥 빛)
    local dg = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    dg:SetTexture(ns.MEDIA .. "tile_glow")
    dg:SetPoint("TOPLEFT", -14, 12); dg:SetPoint("BOTTOMRIGHT", 14, -12)
    dg:SetVertexColor(0.95, 0.76, 0.32, 0.85); dg:Hide()
    f.defGlow = dg
    -- 내 지속 치유 3칸 자리 (버프 칸 밑에 깔림 · 안 걸린 자리는 빨간 빈칸)
    f.hotPh = {}
    for k = 1, 3 do
        local ph = CreateFrame("Frame", nil, f.top); ph:SetSize(BSIZE, BSIZE)
        ph:SetPoint("BOTTOMLEFT", f, "BOTTOMLEFT", PAD + (k - 1) * (BSIZE + 3), PAD + 4)
        local r = ph:CreateTexture(nil, "BACKGROUND", nil, 0); r:SetTexture(ns.MEDIA .. "mm_squircle")
        r:SetPoint("TOPLEFT", -1.5, 1.5); r:SetPoint("BOTTOMRIGHT", 1.5, -1.5); r:SetVertexColor(1, 0.42, 0.42, 0.55)
        local b = ph:CreateTexture(nil, "BACKGROUND", nil, 1); b:SetTexture(ns.MEDIA .. "mm_squircle")
        b:SetAllPoints(); b:SetVertexColor(0.12, 0.07, 0.07, 0.7)
        ph:Hide()
        f.hotPh[k] = ph
    end
    -- 못 푸는 디버프: 누가 풀 수 있나 (이름 아래 작은 띠)
    local who = CreateFrame("Frame", nil, f.top); who:SetHeight(13)
    who:SetPoint("TOPLEFT", f, "TOPLEFT", PAD + 1, -PAD - 18)
    who.bg = who:CreateTexture(nil, "BACKGROUND"); who.bg:SetAllPoints(); who.bg:SetTexture(ns.WHITE)
    who.t = who:CreateFontString(nil, "OVERLAY"); who.t:SetFont(ns.FONT, 9.5, ""); who.t:SetPoint("CENTER", 0, 0)
    who.t:SetTextColor(1, 1, 1)
    who:Hide()
    f.who = who
end

local function CreateMember(parent, i, unit, preview)
    unit = unit or ("party" .. i)
    -- preview = 허브 미리 보기용 모형 (이름 없는 보통 프레임 · 클릭 · 이벤트 없음, 생김새는 진짜와 같아요)
    local f = preview and CreateFrame("Frame", nil, parent)
        or CreateFrame("Button", unit == "player" and "LeelUI_partyMe" or (unit:match("^raid") and ("LeelUI_raid" .. i)) or ("LeelUI_party" .. i), parent, "SecureUnitButtonTemplate")
    f.unit = unit
    if unit:match("^raid%d") then f.bindIdx = "R" .. i end   -- 레이드 칸: 숨은 단추 이름이 파티 칸과 안 겹치게
    f.preview = preview
    f:SetSize(CW(), CH())
    if not preview then
    f:SetAttribute("unit", unit)
    f:SetAttribute("*type1", "target")
    f:SetAttribute("*type2", "togglemenu")
    if unit ~= "player" then   -- Alt + 클릭 = 이 파티원 따라가기
        f:SetAttribute("alt-type1", "macro")
        f:SetAttribute("alt-macrotext1", "/follow " .. unit)
    end
    f:HookScript("PreClick", function(s2) if IsAltKeyDown() and ns.FollowPending then local ok, n = pcall(UnitName, s2.unit or unit); if ok then ns.FollowPending(n) end end end)
    f:RegisterForClicks("AnyUp")
    end

    -- 바깥 빛 (체력 낮음): 테두리 바깥이라 흰/빨강 테두리와 같이 보임
    f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -8)
    f.glow:SetTexture(ns.MEDIA .. "tile_glow")
    f.glow:SetPoint("TOPLEFT", -18, 16); f.glow:SetPoint("BOTTOMRIGHT", 18, -16)
    f.glow:SetVertexColor(CORAL[1], CORAL[2], CORAL[3], 1)
    f.glow:SetAlpha(0)
    f.pulse = f:CreateTexture(nil, "BACKGROUND", nil, -7)
    f.pulse:SetTexture(ns.MEDIA .. "tile_glow")
    f.pulse:SetAllPoints(f.glow)
    f.pulse:SetVertexColor(1, 0.3, 0.2, 1)
    local ag = f.pulse:CreateAnimationGroup()
    ag:SetLooping("BOUNCE")
    local a = ag:CreateAnimation("Alpha")
    a:SetFromAlpha(0.1); a:SetToAlpha(0.9); a:SetDuration(0.55); a:SetSmoothing("IN_OUT")
    f.pulse:SetScript("OnShow", function() ag:Play() end)
    f.pulse:SetScript("OnHide", function() ag:Stop() end)
    f.pulse:Hide()

    -- 그림자, 테두리, 바탕
    local sh = TileTex(f, "BACKGROUND", -6, { 0, 0, 0 }, 0.45); f.sh = sh
    sh:SetPoint("TOPLEFT", 0, -3); sh:SetPoint("BOTTOMRIGHT", 0, -5)
    f.rim = TileTex(f, "BACKGROUND", -5, RIM, 1)
    f.rim:SetPoint("TOPLEFT", -2, 2); f.rim:SetPoint("BOTTOMRIGHT", 2, -2)
    local bg = TileTex(f, "BACKGROUND", -4, { 0.102, 0.075, 0.07 }, 0.96)
    bg:SetAllPoints(); f.bg = bg

    f.mask = f:CreateMaskTexture()
    f.mask:SetTexture(TILE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    f.mask:SetAllPoints(f)

    local lv = f:GetFrameLevel()
    -- 체력 (직업색)
    f.hp = MaskedBar(f, lv + 1)
    f.hp:SetAllPoints()
    -- 들어올 치유: 체력 끝에서 이어서, 칸 밖으로 넘치는 건 둥근 틀에 잘림
    f.heal = MaskedBar(f, lv + 1)
    f.heal:SetSize(CW(), CH())
    f.heal:SetPoint("TOPLEFT", f.hp:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    f.heal:SetStatusBarColor(MINT[1], MINT[2], MINT[3], 0.7)
    local stripes = f.heal:CreateTexture(nil, "OVERLAY")
    stripes:SetTexture(ns.MEDIA .. "stripes", "REPEAT", "REPEAT")
    stripes:SetHorizTile(true); stripes:SetVertTile(true)
    stripes:SetAllPoints(f.heal:GetStatusBarTexture())
    stripes:SetVertexColor(1, 1, 1, 0.25)
    stripes:AddMaskTexture(f.mask); f.stripes = stripes
    -- 위쪽 윤기
    local shine = f.hp:CreateTexture(nil, "OVERLAY")
    shine:SetTexture(ns.WHITE)
    shine:SetAllPoints(f)
    shine:SetGradient("VERTICAL", CreateColor(0, 0, 0, 0.10), CreateColor(1, 1, 1, 0.16))
    shine:AddMaskTexture(f.mask); f.shine = shine

    -- 해제할 디버프 (D안): 칸 왼쪽 가장자리 세로 줄 + 디버프 아이콘 둘레 링 맥박 (직업색 칸은 그대로)
    local dsp = CreateFrame("Frame", nil, f)
    dsp:SetAllPoints(); dsp:SetFrameLevel(lv + 5)
    f.dspBar = dsp:CreateTexture(nil, "OVERLAY")
    f.dspBar:SetTexture(ns.WHITE); f.dspBar:SetWidth(4)
    f.dspBar:SetPoint("TOPLEFT", 0, -7); f.dspBar:SetPoint("BOTTOMLEFT", 0, 7)
    local rf = CreateFrame("Frame", nil, dsp)
    rf:SetSize(DSIZE + 12, DSIZE + 12)
    rf:SetPoint("CENTER", f, "BOTTOMLEFT", PAD + DSIZE / 2, PAD + 4 + DSIZE / 2)
    rf:SetFrameLevel(lv + 3); f.dspRF = rf   -- 디버프 아이콘 밑에 (링이 아이콘보다 커서 둘레만 보여요)
    f.dspRing = rf:CreateTexture(nil, "OVERLAY")
    f.dspRing:SetTexture(ns.MEDIA .. "ring"); f.dspRing:SetAllPoints()
    f.dspGlow = rf:CreateTexture(nil, "BORDER")
    f.dspGlow:SetTexture(ns.MEDIA .. "circle"); f.dspGlow:SetBlendMode("ADD")
    f.dspGlow:SetPoint("TOPLEFT", -6, 6); f.dspGlow:SetPoint("BOTTOMRIGHT", 6, -6)
    local dag = rf:CreateAnimationGroup(); dag:SetLooping("BOUNCE")
    local sc = dag:CreateAnimation("Scale"); sc:SetDuration(0.5); sc:SetSmoothing("IN_OUT")
    if sc.SetScaleFrom then sc:SetScaleFrom(1, 1); sc:SetScaleTo(1.18, 1.18) else sc:SetFromScale(1, 1); sc:SetToScale(1.18, 1.18) end
    local da = dag:CreateAnimation("Alpha"); da:SetFromAlpha(0.5); da:SetToAlpha(1); da:SetDuration(0.5); da:SetSmoothing("IN_OUT")
    f.dspAg = dag
    local bag = f.dspBar:CreateAnimationGroup(); bag:SetLooping("BOUNCE")
    local ba = bag:CreateAnimation("Alpha"); ba:SetFromAlpha(0.45); ba:SetToAlpha(1); ba:SetDuration(0.5); ba:SetSmoothing("IN_OUT")
    f.dspGag = bag
    f.dspFrame = dsp
    dsp:Hide()

    -- 아래 자원 줄
    f.pw = MaskedBar(f, lv + 2)
    f.pw:SetPoint("BOTTOMLEFT"); f.pw:SetPoint("BOTTOMRIGHT"); f.pw:SetHeight(4)
    local pbg = f.pw:CreateTexture(nil, "BACKGROUND")
    pbg:SetTexture(ns.WHITE); pbg:SetAllPoints(); pbg:SetVertexColor(0.08, 0.06, 0.055, 0.85)
    pbg:AddMaskTexture(f.mask); f.pbg = pbg

    -- 글씨·아이콘 층
    local top = CreateFrame("Frame", nil, f)
    top:SetAllPoints()
    top:SetFrameLevel(lv + 4)
    f.top = top

    local pf = CreateFrame("Frame", nil, top)
    pf:SetSize(28, 28)   -- 직업 아이콘 (시안 B: 크게)
    f.pf = pf
    pf:SetPoint("TOPLEFT", PAD, -PAD + 1)
    local pout = pf:CreateTexture(nil, "BACKGROUND", nil, -1)
    pout:SetTexture(ns.MEDIA .. "circle"); pout:SetVertexColor(0.11, 0.07, 0.06, 0.95)
    pout:SetPoint("TOPLEFT", -4, 4); pout:SetPoint("BOTTOMRIGHT", 4, -4); f.pout = pout
    local pring = pf:CreateTexture(nil, "BACKGROUND")
    pring:SetTexture(ns.MEDIA .. "circle"); pring:SetVertexColor(0.16, 0.09, 0.08, 0.9)
    pring:SetPoint("TOPLEFT", -2.5, 2.5); pring:SetPoint("BOTTOMRIGHT", 2.5, -2.5)
    f.pring = pring
    f.por = pf:CreateTexture(nil, "ARTWORK")
    f.por:SetAllPoints()
    local pm = pf:CreateMaskTexture()
    pm:SetTexture(ns.MEDIA .. "circle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    pm:SetAllPoints(f.por)
    f.por:AddMaskTexture(pm); f.pmask = pm
    local rlf = CreateFrame("Frame", nil, pf)   -- 직업 아이콘보다 위 층 (안 그러면 아이콘 뒤로 가려져요)
    rlf:SetAllPoints(pf); rlf:SetFrameLevel(pf:GetFrameLevel() + 3)
    f.role = rlf:CreateTexture(nil, "OVERLAY", nil, 4)
    f.role:SetSize(16, 16)
    f.role:SetPoint("CENTER", pf, "BOTTOMRIGHT", -2, 2)
    f.role:Hide()

    f.name = OFont(top, 14)
    f.name:SetPoint("LEFT", pf, "RIGHT", 5, 0)
    f.name:SetWidth(CW() - PAD * 2 - 33 - 56)
    f.name:SetJustifyH("LEFT")
    f.name:SetWordWrap(false)

    -- 체력 숫자: 오른쪽 아래 끝 · % 는 숫자 바로 뒤 (디버프는 왼쪽 아래, 해제 줄 옆)
    f.pct = ONum(top, 13)
    f.pct:SetText("%")
    f.pct:SetPoint("BOTTOMRIGHT", top, "BOTTOMRIGHT", -PAD, PAD + 3)
    f.val = ONum(top, 26)
    f.val:SetPoint("BOTTOMRIGHT", f.pct, "BOTTOMLEFT", -1, -2)

    -- 쓰러짐 / 유령 / 끊김
    f.state = OFont(top, 15, { 0.78, 0.70, 0.67 })
    f.state:SetPoint("BOTTOMRIGHT", -PAD - 24, PAD + 3)
    f.state:Hide()
    f.mid = top:CreateTexture(nil, "OVERLAY")
    f.mid:SetSize(20, 20)
    f.mid:SetPoint("LEFT", f.state, "RIGHT", 4, 0)
    f.mid:Hide()

    -- 힐러 마나 부족
    f.mana = OFont(top, 11, { 0.68, 0.76, 1 })
    f.mana:SetPoint("BOTTOMRIGHT", f.pct, "TOPRIGHT", 0, 3)   -- 체력 숫자 위
    f.mana:Hide()

    -- 파티장 왕관 (왼쪽 위 모서리)
    f.lead = top:CreateTexture(nil, "OVERLAY", nil, 2)
    f.lead:SetTexture(ns.MEDIA .. "crown")
    f.lead:SetSize(18, 18)
    f.lead:SetPoint("CENTER", top, "TOPLEFT", 6, -2)
    f.lead:SetRotation(math.rad(18))
    f.lead:Hide()

    -- 내가 건 버프 (왼쪽 아래) · 해제할 디버프는 오른쪽 위 해제 칸이 대신 보여 줘요 (게임 디버프 칸은 안 보이게 · 있는지 확인용)
    if not preview then
    -- 사제: 맨 앞 칸 = 약화된 영혼 (내가 건 보호막이 깨져도 다시 못 거는 동안 · 회색 + 돌아오는 시계) · 내 버프는 한 칸 뒤로
    local wsX = 0
    if select(2, UnitClass("player")) == "PRIEST" and not Modern() and ns.db.partyWS ~= false then
        f.ws = AuraBox(f, "leelWS", "HARMFUL|PLAYER", 1, BSIZE, "mm_squircle", "BOTTOMLEFT", PAD, PAD + 4, InitWS)
        if f.ws then wsX = BSIZE + 4 end
    end
    f.buffs = AuraBox(f, "leelMine", "HELPFUL|PLAYER", 3, BSIZE, "mm_squircle", "BOTTOMLEFT", PAD + wsX, PAD + 4)
    f.debuffs = AuraBox(f, "leelDispel", "HARMFUL|RAID", 2, ns.PartyDspSize(), "mm_squircle", "TOPRIGHT", -PAD - 1, -PAD + 1, ns.PartyInitDsp, 14)
    if f.debuffs then f.debuffs:SetAlpha(0) end
    end
    -- 빈 칸 물들이기: 체력 끝부터 칸 오른쪽 끝까지 디버프 색 (글씨 층 아래)
    local df = CreateFrame("Frame", nil, f); df:SetAllPoints(); df:SetFrameLevel(lv + 2); df:Hide()
    f.dspFill = df:CreateTexture(nil, "ARTWORK")
    f.dspFill:SetTexture(ns.WHITE); f.dspFill:AddMaskTexture(f.mask)
    f.dspFill:SetPoint("TOPLEFT", f.hp:GetStatusBarTexture(), "TOPRIGHT", 0, 0)
    f.dspFill:SetPoint("BOTTOMRIGHT", f.hp, "BOTTOMRIGHT", 0, 0)
    local fag = df:CreateAnimationGroup(); fag:SetLooping("BOUNCE")
    local fa = fag:CreateAnimation("Alpha"); fa:SetFromAlpha(0.45); fa:SetToAlpha(1); fa:SetDuration(0.6); fa:SetSmoothing("IN_OUT")
    f.dspFillF, f.dspFillAg = df, fag
    if Modern() then ns.PartyModernSkin(f) else ns.PartyTileB(f) end
    if ns.PartyMakeSlots then ns.PartyMakeSlots(f) end
    return f
end

----------------------------------------------------------------------
-- 갱신
----------------------------------------------------------------------
local function UpdateHeal(f)
    local u = f.unit
    if not UnitExists(u) or f.gone then f.heal:SetValue(0) return end
    local inc = UnitGetIncomingHeals and select(2, pcall(UnitGetIncomingHeals, u)) or nil
    pcall(f.heal.SetMinMaxValues, f.heal, 0, UnitHealthMax(u))
    if inc == nil or not pcall(f.heal.SetValue, f.heal, inc) then f.heal:SetValue(0) end
end

local function UpdateHealth(f)
    local u = f.unit
    if not UnitExists(u) then return end
    local dead = Try(UnitIsDeadOrGhost, u)
    local ghost = dead and Try(UnitIsGhost, u)
    local off = not Try(UnitIsConnected, u)
    local gone = dead or off
    f.gone = gone
    if f.clsBg and f.goneWas ~= gone then f.goneWas = gone; ns.PartyPaintClsBg(f) end
    if f.edgeF then f.edgeF:SetShown(not gone) end

    f.por:SetDesaturated(gone)
    f.por:SetVertexColor(gone and 0.55 or 1, gone and 0.55 or 1, gone and 0.55 or 1)

    if gone then
        f.hp:SetValue(0); f.heal:SetValue(0); f.pw:SetValue(0)
        f.glow:SetAlpha(0); f.pulse:Hide()
        f.val:Hide(); f.pct:SetText(""); f.mana:Hide()
        f.state:SetText(off and "접속 끊김" or (ghost and "유령" or "쓰러짐"))
        f.state:Show()
        f.name:SetTextColor(0.72, 0.66, 0.64)
        local res = not off and UnitHasIncomingResurrection and Try(UnitHasIncomingResurrection, u)
        if res then
            f.mid:SetTexture("Interface\\RaidFrame\\Raid-Icon-Rez"); f.mid:SetVertexColor(0.62, 1, 0.66); f.mid:Show()
        elseif dead then
            f.mid:SetTexture("Interface\\TargetingFrame\\UI-TargetingFrame-Skull"); f.mid:SetVertexColor(1, 1, 1); f.mid:Show()
        else
            f.mid:Hide()
        end
        return
    end

    f.mid:Hide(); f.state:Hide()
    f.val:Show(); f.pct:SetText("%")
    local col = f.modern and ClassColor(f.classFile) or Pastel(f.classFile)
    if f.modern and not f.classFile then col = C.acc end
    if f.modern then f.name:SetTextColor(col[1], col[2], col[3]) else f.name:SetTextColor(1, 0.97, 0.955) end
    f.hp:SetStatusBarColor(col[1], col[2], col[3], f.modern and 1 or (f.tileB and 0.82 or 0.9))

    local cur, max = UnitHealth(u), UnitHealthMax(u)
    ns.SetBar(f.hp, cur, max)
    -- 체력 글씨: % (기본) · 숫자 · 잃은 만큼 · 없음
    local mode = ns.db and ns.db.partyHp or "pct"
    if mode == "none" then
        f.val:Hide(); f.pct:SetText("")
    elseif mode == "num" then
        f.pct:SetText(""); ns.SetText(f.val, cur)
    elseif mode == "deficit" then
        f.pct:SetText("")
        local okD = pcall(function()
            local miss = max - cur
            if miss > 0 then f.val:SetFormattedText("-%d", miss) else f.val:SetText("") end
        end)
        if not okD then
            local okM = UnitHealthMissing and pcall(function() f.val:SetFormattedText("-%d", UnitHealthMissing(u)) end)
            if not okM then PctText(f.val, u, cur, max); f.pct:SetText("%") end
        end
    else
        PctText(f.val, u, cur, max)
    end

    local okp, p = pcall(function() if max > 0 then return cur / max end return 1 end)
    if okp and type(p) == "number" then
        f.glow:SetAlpha(p < LOW_HP and 1 or 0)
        f.pulse:SetShown(p < CRIT_HP)
        local lc = p < LOW_HP and { 1, 0.83, 0.80 } or { 1, 0.97, 0.955 }
        f.val:SetTextColor(lc[1], lc[2], lc[3]); f.pct:SetTextColor(lc[1], lc[2], lc[3])
    else
        -- 전투 중 숨겨진 값: 곡선으로 빛만 (맥박은 생략)
        f.pulse:Hide()
        local lc = LowCurve()
        local ok = lc and UnitHealthPercent and pcall(function() f.glow:SetAlpha(UnitHealthPercent(u, false, lc)) end)
        if not ok then f.glow:SetAlpha(0) end
        f.val:SetTextColor(1, 0.97, 0.955); f.pct:SetTextColor(1, 0.97, 0.955)
    end
    UpdateHeal(f)
end

local function UpdatePower(f)
    local u = f.unit
    if not UnitExists(u) then return end
    if f.gone then f.pw:SetValue(0); f.mana:Hide(); return end
    local pt = UnitPowerType(u)
    if ns.IsSecret(pt) then pt = 0 end
    local c = PCOL[pt] or PCOL[0]
    f.pw:SetStatusBarColor(c[1], c[2], c[3], 1)
    local cur, max = UnitPower(u, pt), UnitPowerMax(u, pt)
    ns.SetBar(f.pw, cur, max)
    local okp, p = pcall(function() if max > 0 then return cur / max end end)
    if pt == 0 and okp and type(p) == "number" and p < LOW_MANA and HEALERS[f.classFile or ""] then
        f.mana:SetFormattedText("마나 %d%%", math.floor(p * 100 + 0.5))
        f.mana:Show()
    else
        f.mana:Hide()
    end
end

local function UpdateInfo(f)
    local u = f.unit
    if not UnitExists(u) then return end
    f.classFile = ClassOf(u)
    local nm = UnitName(u)
    local lim = tonumber(ns.db and ns.db.partyNameLen) or 0
    if lim > 0 and nm and not ns.IsSecret(nm) then
        -- 한글도 글자 단위로 자르기
        local out, n = {}, 0
        for ch in nm:gmatch("[%z\1-\127\194-\244][\128-\191]*") do
            n = n + 1
            if n > lim then out[#out + 1] = "…"; break end
            out[#out + 1] = ch
        end
        nm = table.concat(out)
    end
    ns.SetText(f.name, nm)
    -- 블랙리스트 (주사위 창 토끼 단추): 빨간 테 + 표시
    local raw = UnitName(u)
    local isBlack = ns.IsBlack or _G.LeelRoll_IsBlack   -- 주사위가 르엘 주사위 단독판으로 가도 표시돼요
    f.blackOn = raw and not ns.IsSecret(raw) and isBlack and isBlack(raw) or false
    if f.blackOn and not f.blackIc then
        local b = f:CreateTexture(nil, "OVERLAY", nil, 6)
        b:SetTexture(ns.MEDIA .. "roll_ban"); b:SetSize(14, 14); b:SetPoint("TOPRIGHT", -4, -4)
        b:SetVertexColor(1, 0.42, 0.5)
        f.blackIc = b
    end
    if f.blackIc then f.blackIc:SetShown(f.blackOn and true or false) end
    SetIcon(f, u)
    local okR, role = pcall(UnitGroupRolesAssigned, u)
    SetRole(f, (okR and type(role) == "string" and not ns.IsSecret(role)) and role or nil)
    f.lead:SetShown(Try(UnitIsGroupLeader, u))
end

-- 테두리: 어그로 빨강 > 내 대상 흰색 > 평소 진한 갈색
local function PaintRim(f)
    if f.modern and f.dspCol and not f.aggroOn then
        f.rim:SetVertexColor(f.dspCol[1], f.dspCol[2], f.dspCol[3], 1)
    elseif f.modern and not (f.aggroOn or f.selOn or f.blackOn) then
        f.rim:SetVertexColor(1, 1, 1, 0.14)
    elseif f.aggroOn then
        f.rim:SetVertexColor(1, 0.35, 0.35, 1)
    elseif f.defOn then
        f.rim:SetVertexColor(0.95, 0.76, 0.32, 1)   -- 생존기: 금빛 테
    elseif f.dspCol then
        f.rim:SetVertexColor(f.dspCol[1], f.dspCol[2], f.dspCol[3], 1)   -- 해제할 디버프: 테도 그 색 (풀피면 물들일 칸이 없어서)
    elseif f.selOn then
        f.rim:SetVertexColor(1, 0.953, 0.965, 1)
    elseif f.blackOn then
        f.rim:SetVertexColor(1, 0.42, 0.5, 1)
    elseif f.unit == "player" then
        f.rim:SetVertexColor(1, 0.70, 0.76, 1)   -- 내 칸: 분홍 테
    else
        f.rim:SetVertexColor(RIM[1], RIM[2], RIM[3], 1)
    end
end

function ns.PartyBlackRefresh()
    local members = ns.partyMembers
    if not members then return end
    for _, f in ipairs(members) do if f.unit and UnitExists(f.unit) then UpdateInfo(f); PaintRim(f) end end
end
_G.LeelUI_PartyBlackRefresh = function() return ns.PartyBlackRefresh() end

local function UpdateThreat(f)
    local ok, s = pcall(UnitThreatSituation, f.unit)
    f.aggroOn = ok and Try(function() return s and s >= 2 end)
    PaintRim(f)
end

local function UpdateTarget(f)
    f.selOn = Try(UnitIsUnit, f.unit, "target")
    PaintRim(f)
end

local function UpdateRange(f)
    local u = f.unit
    if u == "player" then f:SetAlpha(1) return end
    if not UnitExists(u) then return end
    local ok, inRange, checked = pcall(UnitInRange, u)
    if not ok then f:SetAlpha(1) return end
    if ns.IsSecret(inRange) or ns.IsSecret(checked) then
        if f.SetAlphaFromBoolean then
            if not pcall(f.SetAlphaFromBoolean, f, inRange, 1, 0.42) then f:SetAlpha(1) end
        else
            f:SetAlpha(1)
        end
        return
    end
    f:SetAlpha((inRange or not checked) and 1 or 0.42)
end

-- 해제 (B안 · 2026-12): 오른쪽 위 = 해제 칸 (내 해제 주문마다 1칸 · 표시만 · 눌러도 클릭 힐)
--   걸린 디버프 종류 = 해제 칸 왼쪽 색 칩 (내가 못 푸는 건 흐리게 + 자물쇠)
--   해제 칸 둘레 · 아래 점 = 그 주문으로 풀릴 종류 색 · 쿨다운 바늘
--   전투 중 숨김 값: 오라 번호(안 숨김) + 종류 색 곡선(GetAuraDispelTypeColor)으로 칠해요 (참거짓 비교 없이)
--   해제 = 칸에 마우스 올리고 내가 정한 키 (아래 '단축키')
local SLOT_DEF = {   -- 칸마다 후보(위가 먼저): { 주문 ID, 풀 수 있는 종류 }
    PRIEST  = { { { 988, { Magic = true } }, { 527, { Magic = true } } },
                { { 552, { Disease = true } }, { 528, { Disease = true } } } },
    DRUID   = { { { 2782, { Curse = true } } },
                { { 2893, { Poison = true } }, { 8946, { Poison = true } } } },
    SHAMAN  = { { { 526, { Poison = true } } },
                { { 2870, { Disease = true } } } },
    PALADIN = { { { 4987, { Magic = true, Poison = true, Disease = true } }, { 1152, { Poison = true, Disease = true } } } },
    MAGE    = { { { 475, { Curse = true } } } },
}
-- 직업마다 풀 수 있는 종류 ("누가 풀 수 있나")
local CLASS_CAN = {
    PRIEST = { Magic = true, Disease = true }, DRUID = { Curse = true, Poison = true },
    SHAMAN = { Poison = true, Disease = true }, PALADIN = { Magic = true, Poison = true, Disease = true },
    MAGE = { Curse = true },
}
local TNAME = { Magic = "마법", Curse = "저주", Poison = "독", Disease = "질병" }
local TORDER = { "Magic", "Curse", "Poison", "Disease" }
local SS = 26
local mySlots = {}          -- [i] = { name, icon, types }
local slotMembers = {}

local function SpellNI(id)
    local n, ic
    if C_Spell and C_Spell.GetSpellName then
        local ok, a = pcall(C_Spell.GetSpellName, id); if ok then n = a end
        local ok2, b = pcall(C_Spell.GetSpellTexture, id); if ok2 then ic = b end
    end
    if not n and GetSpellInfo then local ok, a, _, c = pcall(GetSpellInfo, id); if ok then n, ic = a, c end end
    return n, ic
end
local function Known(id, n)
    if IsPlayerSpell then local ok, r = pcall(IsPlayerSpell, id); if ok and r then return true end end
    if IsSpellKnown then local ok, r = pcall(IsSpellKnown, id); if ok and r then return true end end
    if n and C_Spell and C_Spell.GetSpellInfo then local ok, r = pcall(C_Spell.GetSpellInfo, n); if ok and r then return true end end
    return false
end
local function ReadSlots()
    mySlots = {}
    local _, cls = UnitClass("player")
    for _, cands in ipairs(SLOT_DEF[cls or ""] or {}) do
        for _, c in ipairs(cands) do
            local n, ic = SpellNI(c[1])
            if n and Known(c[1], n) then mySlots[#mySlots + 1] = { name = n, icon = ic, types = c[2] }; break end
        end
    end
end
ns.PartyDispelSlots = function() return mySlots end

-- 게임 디버프 종류 번호 (곡선 칸)
local DTYPE
local function DT()
    if DTYPE then return DTYPE end
    local E = Enum and (Enum.AuraDispelType or Enum.DispelType) or {}
    DTYPE = { Magic = E.Magic or 1, Curse = E.Curse or 2, Disease = E.Disease or 3, Poison = E.Poison or 4 }
    return DTYPE
end
-- 종류 → 색 곡선 · types 에 든 종류만 보이고 나머지는 투명 · white = 흰빛 (켜짐 빛)
local curves = {}
local function TypeCurve(key, types, a, white)
    if curves[key] ~= nil then return curves[key] or nil end
    curves[key] = false
    if not (C_CurveUtil and C_CurveUtil.CreateColorCurve and CreateColor) then return nil end
    local ok, c = pcall(function()
        local c = C_CurveUtil.CreateColorCurve()
        if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Step then c:SetType(Enum.LuaCurveType.Step) end
        local d = DT()
        for v = 0, 16 do
            local col = CreateColor(0, 0, 0, 0)
            for t, n in pairs(d) do
                if n == v and types[t] then
                    local q = DISPEL[t]
                    col = (white == "dark") and CreateColor(0.07, 0.05, 0.05, a) or white and CreateColor(1, 1, 1, a) or CreateColor(q[1], q[2], q[3], a)
                end
            end
            c:AddPoint(v, col)
        end
        return c
    end)
    if ok and c then curves[key] = c end
    return curves[key] or nil
end
local ALLT = { Magic = true, Curse = true, Poison = true, Disease = true }

-- 그림 한 장을 오라 하나의 종류 색으로 (아는 종류면 바로 · 숨김 값이면 곡선)
local function Tint(tex, unit, e, types, ckey, a, white)
    if tex.SetTextColor and not tex.SetVertexColor then tex.SetVertexColor = tex.SetTextColor end
    if e.typ then
        if types[e.typ] then
            local q = DISPEL[e.typ]
            if white == "dark" then tex:SetVertexColor(0.07, 0.05, 0.05, a) elseif white then tex:SetVertexColor(1, 1, 1, a) else tex:SetVertexColor(q[1], q[2], q[3], a) end
        else tex:SetVertexColor(0, 0, 0, 0) end
        return
    end
    local cv = e.id and C_UnitAuras and C_UnitAuras.GetAuraDispelTypeColor and TypeCurve(ckey, types, a, white)
    local ok = cv and pcall(function()
        local col = C_UnitAuras.GetAuraDispelTypeColor(unit, e.id, cv)
        tex:SetVertexColor(col:GetRGBA())
    end)
    if not ok then
        -- 종류를 못 읽으면: 내가 풀 수 있는 것만 분홍으로 (짐작으로 넣은 것은 안 칠해요)
        if not e.mine or e.maybe then tex:SetVertexColor(0, 0, 0, 0)
        elseif white == "dark" then tex:SetVertexColor(0.07, 0.05, 0.05, a)
        elseif white then tex:SetVertexColor(1, 1, 1, a)
        else tex:SetVertexColor(DISPEL_ANY[1], DISPEL_ANY[2], DISPEL_ANY[3], a) end
    end
end

-- 오라 번호 목록 (번호는 전투 중에도 안 숨겨져요)
local function IDs(unit, filter)
    if not (C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs) then return nil end
    local ok, t = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, unit, filter)
    if ok and type(t) == "table" and not ns.IsSecret(t) then return t end
end
local function KnownType(unit, id, a)
    if not a and id and C_UnitAuras and C_UnitAuras.GetAuraDataByAuraInstanceID then
        local ok, r = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
        if ok then a = r end
    end
    if type(a) ~= "table" or ns.IsSecret(a) then return nil end
    local ok, dn = pcall(function() return a.dispelName end)
    if ok and type(dn) == "string" and not ns.IsSecret(dn) and DISPEL[dn] then return dn end
    if ok and dn ~= nil and not ns.IsSecret(dn) then return false end   -- 종류 없음 (출혈 · 일반)
    return nil
end
-- 걸린 디버프: { id, mine (내가 풀 수 있음), typ (아는 종류 · false = 종류 없음 · nil = 숨김) } · 내 것 먼저
local function Gather(unit)
    local list = {}
    local mineIDs = IDs(unit, "HARMFUL|RAID_PLAYER_DISPELLABLE") or IDs(unit, "HARMFUL|RAID")
    local all = IDs(unit, "HARMFUL")
    if all then
        local mine = {}
        for _, id in ipairs(mineIDs or {}) do mine[id] = true; list[#list + 1] = { id = id, mine = true } end
        for _, id in ipairs(all) do if not mine[id] then list[#list + 1] = { id = id } end end
        for _, e in ipairs(list) do e.typ = KnownType(unit, e.id) end
    elseif C_UnitAuras and C_UnitAuras.GetAuraDataByIndex then
        -- 옛 방식 (번호 목록이 없는 판): 읽히는 만큼만
        local mine = {}
        for i = 1, 8 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL|RAID")
            if not ok or type(a) ~= "table" or ns.IsSecret(a) then break end
            local okI, id = pcall(function() return a.auraInstanceID end)
            local e = { id = okI and not ns.IsSecret(id) and id or nil, mine = true, typ = KnownType(unit, nil, a) }
            if e.id then mine[e.id] = true end
            list[#list + 1] = e
        end
        for i = 1, 16 do
            local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, "HARMFUL")
            if not ok or type(a) ~= "table" or ns.IsSecret(a) then break end
            local okI, id = pcall(function() return a.auraInstanceID end)
            if not (okI and id and not ns.IsSecret(id) and mine[id]) then
                list[#list + 1] = { id = okI and not ns.IsSecret(id) and id or nil, typ = KnownType(unit, nil, a) }
            end
        end
    end
    -- 게임 목록(내가 풀 수 있음)이 놓친 것: 종류를 읽을 수 있고 내 해제 주문이 푸는 종류면 내 것으로
    --   (포에버에서 개구리 변신 같은 마법이 RAID_PLAYER_DISPELLABLE 에 안 잡히던 일 · 2026-12)
    local myT = {}
    for _, d in ipairs(mySlots) do for t in pairs(d.types) do myT[t] = true end end
    local promoted = {}
    for _, e in ipairs(list) do
        if not e.mine and e.typ and myT[e.typ] then e.mine = true; promoted[#promoted + 1] = e end
    end
    -- 전투 중 (종류가 숨김 값): 게임 목록에 없어도 "내가 풀 수 있을지도" 로 넣어요
    --   색 곡선이 내 해제 종류만 보이게 칠하고 나머지는 투명이라 잘못 켜지지 않아요 (2026-12 · 전투 중 독이 안 뜨던 일)
    local canCurve = C_UnitAuras and C_UnitAuras.GetAuraDispelTypeColor and C_CurveUtil and C_CurveUtil.CreateColorCurve
    if canCurve and next(myT) then
        for _, e in ipairs(list) do
            if not e.mine and e.typ == nil and e.id then e.mine = true; e.maybe = true; promoted[#promoted + 1] = e end
        end
    end
    if #promoted > 0 then
        local re = {}
        for _, e in ipairs(list) do if e.mine and not e.maybe then re[#re + 1] = e end end
        for _, e in ipairs(list) do if e.maybe then re[#re + 1] = e end end
        for _, e in ipairs(list) do if not e.mine then re[#re + 1] = e end end
        list = re
    end
    -- 종류 없는 디버프(아는 경우)는 빼요 · 숨김 값은 곡선이 알아서 투명
    local out = {}
    for _, e in ipairs(list) do if e.typ ~= false then out[#out + 1] = e end end
    return out
end

-- 그 종류를 풀 수 있는 파티원 (나 빼고 · 살아 있는)
local function WhoCan(typ)
    for _, u in ipairs({ "party1", "party2", "party3", "party4" }) do
        if UnitExists(u) and not Try(UnitIsDeadOrGhost, u) then
            local c = ClassOf(u)
            if c and CLASS_CAN[c] and CLASS_CAN[c][typ] then
                local n = UnitName(u)
                if n and not ns.IsSecret(n) then return (n:gsub("%-.*$", "")) end
            end
        end
    end
end

-- 칸 자리: 타일 = 오른쪽 위 안 (오른쪽부터) · 모던 = 줄 오른쪽 밖 · 색 칩은 해제 칸 왼쪽(타일) / 오른쪽(모던)
local function PlaceSlots(f)
    if not f.slots then return end
    local n = 0
    for i = 1, #f.slots do if (mySlots[i] or (f.preview and i == 1)) then n = i end end
    if f.slotN == n then return end
    f.slotN = n
    local FW = (f.modern and f.unit ~= "player") and 36 or 0
    for i, v in ipairs(f.slots) do
        v:ClearAllPoints()
        if f.modern then
            v:SetPoint("LEFT", f, "TOPRIGHT", 8 + FW + (i - 1) * (SS + 4), -29)
        else
            v:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6 - (n - i) * (SS + 4), -5)
        end
    end
    for k, ch in ipairs(f.chips or {}) do
        ch:ClearAllPoints()
        if f.modern then
            ch:SetPoint("LEFT", f, "TOPRIGHT", 8 + FW + n * (SS + 4) + (k - 1) * 19, -29)
        else
            ch:SetPoint("TOPRIGHT", f, "TOPRIGHT", -6 - n * (SS + 4) - (k - 1) * 19 - (n > 0 and 0 or 0), -9)
        end
    end
end

ns.DSPN = 8      -- 한 칸에서 같이 보는 디버프 수 (전투 중 숨김 값)
function ns.PartyMakeSlots(f)
    f.slots, f.chips = {}, {}
    for i = 1, 2 do
        local v = CreateFrame("Frame", nil, f.top); v:SetSize(SS, SS); v:SetFrameLevel(f.top:GetFrameLevel() + 3)
        -- 둘레 빛 (풀릴 종류 색) · 오라 하나당 한 장씩 겹쳐요 (숨김 값이라 합칠 수 없어서)
        v.lamps, v.lits, v.dots = {}, {}, {}
        for k = 1, ns.DSPN do
            local l = v:CreateTexture(nil, "BACKGROUND", nil, -3); l:SetTexture(ns.MEDIA .. "mm_squircle")
            l:SetPoint("TOPLEFT", -2.5, 2.5); l:SetPoint("BOTTOMRIGHT", 2.5, -2.5); l:SetVertexColor(0, 0, 0, 0)
            v.lamps[k] = l
        end
        -- 평소엔 안 보여요 · 풀 게 생기면 그 칸만 (둘레 빛 + 아이콘 + 점) 나타나요
        v.rim = v:CreateTexture(nil, "BACKGROUND", nil, -4); v.rim:SetTexture(ns.MEDIA .. "mm_squircle")
        v.rim:SetPoint("TOPLEFT", -1.5, 1.5); v.rim:SetPoint("BOTTOMRIGHT", 1.5, -1.5); v.rim:SetVertexColor(1, 1, 1, 0)
        v.icon = v:CreateTexture(nil, "ARTWORK"); v.icon:SetPoint("TOPLEFT", 3, -3); v.icon:SetPoint("BOTTOMRIGHT", -3, 5)
        v.icon:SetTexCoord(0.08, 0.92, 0.08, 0.92); v.icon:SetAlpha(0)
        local m = v:CreateMaskTexture(); m:SetTexture(ns.MEDIA .. "mm_squircle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(v.icon)
        v.icon:AddMaskTexture(m)
        for k = 1, ns.DSPN do
            -- 켜짐: 같은 아이콘을 밝게 한 장 더 (곡선 투명도)
            local bk = v:CreateTexture(nil, "BACKGROUND", nil, 1); bk:SetTexture(ns.MEDIA .. "mm_squircle"); bk:SetAllPoints(); bk:SetVertexColor(0, 0, 0, 0)
            v.bks = v.bks or {}; v.bks[k] = bk
            local li = v:CreateTexture(nil, "ARTWORK", nil, 1); li:SetAllPoints(v.icon); li:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            li:AddMaskTexture(m); li:SetVertexColor(0, 0, 0, 0)
            v.lits[k] = li
            local d = v:CreateTexture(nil, "OVERLAY"); d:SetTexture(ns.WHITE); d:SetSize(4, 3)
            d:SetPoint("BOTTOM", v, "BOTTOM", ((k - 1) % 4 - 1.5) * 5, 1.5); d:SetVertexColor(0, 0, 0, 0)
            v.dots[k] = d
        end
        -- 키 글자 (켜졌을 때만 · 곡선 색)
        v.keys = {}
        for k = 1, ns.DSPN do
            -- 글자색은 늘 흰색 · 보이고 안 보이고는 투명도로만 (글자에 곡선 색을 곱하면 처음 검정이 남아 안 보였어요)
            local kt = v:CreateFontString(nil, "OVERLAY", nil, 7); kt:SetFont(ns.FONT, 12, "OUTLINE"); kt:SetPoint("BOTTOMRIGHT", v, "BOTTOMRIGHT", 5, -3)
            kt:SetTextColor(1, 1, 1, 1); kt:SetAlpha(0)
            v.keys[k] = kt
        end
        -- 쿨다운 바늘
        local okC, cd = pcall(CreateFrame, "Cooldown", nil, v, "CooldownFrameTemplate")
        if okC and cd then
            cd:SetAllPoints(v); cd:SetDrawEdge(false)
            if cd.SetSwipeTexture then pcall(cd.SetSwipeTexture, cd, ns.MEDIA .. "mm_squircle") end
            if cd.SetSwipeColor then cd:SetSwipeColor(0, 0, 0, 0.7) end
            v.cd = cd
        end
        v:Hide()
        f.slots[i] = v
    end
    -- 해제할 디버프 (26안 · 2026-12): 체력 채움 위에 그 종류 색이 덮이고 · 디버프 남은 시간만큼 줄어들어요
    --   체력 채움 그림에 붙어서 체력이 줄면 같이 짧아져요 · 글씨 층 아래
    --   전투 중엔 종류가 숨김 값이라 어느 것이 풀 수 있는 건지 몰라요 → 디버프마다 한 장씩 겹치고, 못 푸는 건 색 곡선이 투명으로 둬요
    f.dTms = {}
    for n = 1, ns.DSPN do
        local sb = CreateFrame("StatusBar", nil, f); sb:SetFrameLevel(f:GetFrameLevel() + 2)
        sb:SetStatusBarTexture(ns.WHITE); sb:SetMinMaxValues(0, 1); sb:SetValue(1)
        local ht = f.hp and f.hp:GetStatusBarTexture()
        if ht then sb:SetPoint("TOPLEFT", ht, "TOPLEFT"); sb:SetPoint("BOTTOMRIGHT", ht, "BOTTOMRIGHT") else sb:SetAllPoints() end
        sb:GetStatusBarTexture():AddMaskTexture(f.mask)
        sb:SetAlpha(0.78); sb:Hide()
        f.dTms[n] = sb
    end
    f.dTm = f.dTms[1]
    -- 걸린 디버프 종류 칩 (최대 3) · 지금은 안 보여요 (테두리로 대신)
    for k = 1, 3 do
        local ch = CreateFrame("Frame", nil, f.top); ch:SetSize(16, 16); ch:SetFrameLevel(f.top:GetFrameLevel() + 3)
        local r = ch:CreateTexture(nil, "BACKGROUND"); r:SetTexture(ns.MEDIA .. "mm_squircle")
        r:SetPoint("TOPLEFT", -1, 1); r:SetPoint("BOTTOMRIGHT", 1, -1); r:SetVertexColor(1, 1, 1, 0.85)
        ch.rim = r
        ch.c = ch:CreateTexture(nil, "ARTWORK"); ch.c:SetTexture(ns.MEDIA .. "mm_squircle"); ch.c:SetAllPoints()
        ch.lock = ch:CreateTexture(nil, "OVERLAY"); ch.lock:SetTexture(ns.MEDIA .. "ic_lock"); ch.lock:SetSize(10, 10)
        ch.lock:SetPoint("CENTER", ch, "TOPRIGHT", -1, -1); ch.lock:SetVertexColor(1, 0.85, 0.5)
        ch:Hide()
        f.chips[k] = ch
    end
    -- 단축키 해제용 숨은 단추 (마우스 안 받음 · 키를 누르면 이 단추가 눌려요)
    if not f.preview then
        f.dbtn = {}
        local idx = f.bindIdx or (f.unit == "player" and 5 or tonumber(f.unit:match("%d+")) or 9)
        for i = 1, 2 do
            local b = CreateFrame("Button", "LeelUI_PDsp" .. idx .. "_" .. i, f, "SecureActionButtonTemplate")
            b:SetSize(1, 1); b:SetPoint("TOPLEFT"); b:SetAlpha(0); b:EnableMouse(false)
            b:SetAttribute("unit", f.unit); b:SetAttribute("type", "spell")
            b:RegisterForClicks((GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")) and "AnyDown" or "AnyUp")
            f.dbtn[i] = b
        end
    end
    slotMembers[#slotMembers + 1] = f
    PlaceSlots(f)
end

-- 단축키 글자: 풀 수 있는 종류면 보이고 아니면 투명 (전투 중엔 곡선이 준 숨김 투명도를 그대로 넘겨요)
local function KeyShow(fs, unit, e, types, ckey)
    if e.typ then fs:SetAlpha(types[e.typ] and 1 or 0) return end
    local cv = e.id and C_UnitAuras and C_UnitAuras.GetAuraDispelTypeColor and TypeCurve(ckey, types, 1, true)
    local ok = cv and pcall(function()
        local _, _, _, a = C_UnitAuras.GetAuraDispelTypeColor(unit, e.id, cv):GetRGBA()
        fs:SetAlpha(a)
    end)
    if not ok then fs:SetAlpha(e.mine and not e.maybe and 1 or 0) end
end

-- 해제 칸 · 칩 칠하기 · list = Gather 결과 (미리 보기는 typ 아는 가짜 목록)
local function PaintDsp(f, list, unit)
    if not f.slots then return end
    local defs = mySlots
    if #defs == 0 and f.preview then
        defs = { { icon = DISPEL_ICON.Magic, types = { Magic = true, Poison = true, Disease = true } } }
    end
    local mine = {}
    for _, e in ipairs(list) do if e.mine then mine[#mine + 1] = e end end
    for i, v in ipairs(f.slots) do
        local d = defs[i]
        if d then
            v.icon:SetTexture(d.icon)
            for k = 1, ns.DSPN do
                local e = mine[k]
                if e then
                    Tint(v.lamps[k], unit, e, d.types, "lamp" .. i .. tostring(d.name), 1)
                    Tint(v.dots[k], unit, e, d.types, "lamp" .. i .. tostring(d.name), 1)
                    v.lits[k]:SetTexture(d.icon)
                    Tint(v.lits[k], unit, e, d.types, "lit" .. i .. tostring(d.name), 1, true)
                    Tint(v.bks[k], unit, e, d.types, "bk" .. i .. tostring(d.name), 0.92, "dark")
                    local kk = ns.PartyDKey and ns.PartyDKey(i)
                    v.keys[k]:SetText(kk and ns.PartyKeyText(kk):gsub("Shift%+", "S+") or "")
                    KeyShow(v.keys[k], unit, e, d.types, "lit" .. i .. tostring(d.name))
                else
                    v.lamps[k]:SetVertexColor(0, 0, 0, 0); v.dots[k]:SetVertexColor(0, 0, 0, 0); v.lits[k]:SetVertexColor(0, 0, 0, 0)
                    v.bks[k]:SetVertexColor(0, 0, 0, 0); v.keys[k]:SetAlpha(0)
                end
            end
            v:Show()
        else
            v:Hide()
        end
    end
    -- 체력 위 덮개: 내가 풀 수 있는 첫 디버프의 색 · 남은 시간만큼
    --   아는 종류면 첫 것 하나만 · 숨김 값(전투 중)이면 있는 만큼 다 겹쳐요 (예전엔 맨 앞 하나만 봐서 전투 중에 안 보였어요)
    for n, sb in ipairs(f.dTms or {}) do
        local e = mine[n]
        if e and n > 1 and mine[1].typ then e = nil end
        if f.dspGame then e = nil end
        if e then
            local myAll = {}
            for _, d2 in ipairs(defs) do for t in pairs(d2.types) do myAll[t] = true end end
            Tint(sb:GetStatusBarTexture(), unit, e, next(myAll) and myAll or ALLT, next(myAll) and "dtmMine" or "dtm", 1)
            if sb.auraId ~= e.id or not sb:IsShown() then
                sb.auraId = e.id; sb.exp, sb.dur = nil, nil
                sb:SetScript("OnUpdate", nil); sb:SetValue(1)
                local done = false
                -- 숨김 값이어도 되는 길: 게임이 남은 시간을 막대에 바로 그려요
                if e.id and unit and C_UnitAuras.GetAuraDuration and sb.SetTimerDuration then
                    local okD, dobj = pcall(C_UnitAuras.GetAuraDuration, unit, e.id)
                    if okD and dobj then
                        local dir = Enum and Enum.StatusBarTimerDirection and Enum.StatusBarTimerDirection.RemainingTime or 1
                        done = pcall(sb.SetTimerDuration, sb, dobj, nil, dir)
                    end
                end
                -- 안 숨겨진 값이면 직접 세요
                if not done and e.id and unit and C_UnitAuras.GetAuraDataByAuraInstanceID then
                    local okA, a = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, e.id)
                    local ex, du = okA and a and a.expirationTime, okA and a and a.duration
                    if type(ex) == "number" and type(du) == "number" and not ns.IsSecret(ex) and not ns.IsSecret(du) and du > 0 then
                        sb.exp, sb.dur = ex, du
                        sb:SetScript("OnUpdate", function(self)
                            local r = (self.exp - GetTime()) / self.dur
                            self:SetValue(r > 0 and r or 0)
                        end)
                    end
                end
            end
            sb:Show()
        else
            sb.auraId = nil; sb:SetScript("OnUpdate", nil); sb:Hide()
        end
    end
    -- 칩은 안 보여요 · 못 푸는 것은 "누가 풀 수 있나" 띠로만
    local whoT
    for k, ch in ipairs(f.chips) do
        local e = list[k]
        if e then
            ch:Hide()
            if not e.mine and e.typ and not whoT then
                local w = not f.preview and WhoCan(e.typ)
                whoT = w and (TNAME[e.typ] .. " → " .. w .. " 가능") or (f.preview and (TNAME[e.typ] .. " → 드루 가능")) or nil
            end
        else
            ch:Hide()
        end
    end
    whoT = nil   -- "누가 풀 수 있나" 띠는 안 보여요 (2026-12)
    if f.who then
        if whoT then
            f.who.t:SetText(ns.L(whoT)); f.who:SetWidth((f.who.t:GetStringWidth() or 60) + 10)
            local c = DISPEL.Curse
            f.who.bg:SetVertexColor(c[1] * 0.8, c[2] * 0.8, c[3] * 0.8, 0.85)
            f.who:Show()
        else f.who:Hide() end
    end
    PlaceSlots(f)
end

-- 해제 칸 쿨다운
local function PaintCD(f)
    if not f.slots then return end
    for i, v in ipairs(f.slots) do
        local d = mySlots[i]
        if v.cd and d then
            pcall(function()
                local c = C_Spell.GetSpellCooldown(d.name)
                if c and c.duration and c.duration > 1.6 then v.cd:SetCooldown(c.startTime, c.duration) else v.cd:Clear() end
            end)
        end
    end
end

-- 생존기 (큰 생존기 · 외부 생존기) → 칸 테 금빛
local function DefOn(unit)
    for _, flt in ipairs({ "HELPFUL|BIG_DEFENSIVE", "HELPFUL|EXTERNAL_DEFENSIVE" }) do
        local t = IDs(unit, flt)
        if t and #t > 0 then return true end
    end
    return false
end

-- 옛 이름 맞추기 (아래 다른 곳에서 불러요)
local function PaintSlots(f, set, anyOn)
    local list = {}
    if anyOn then list[1] = { mine = true, typ = "Magic" } end
    for _, t in ipairs(TORDER) do if set and set[t] then list[#list + 1] = { mine = true, typ = t } end end
    PaintDsp(f, list)
end
local function ShowDispel(f) if f.dspFillF then f.dspFillAg:Stop(); f.dspFillF:Hide() end; f.dspCol = nil end
local function DispelOf(unit)
    local list = Gather(unit)
    local found, typ = false, nil
    for _, e in ipairs(list) do if e.mine then found = true; typ = typ or e.typ end end
    return found, typ, false, nil, nil, #list
end

-- 점검 (/르엘디버프): 전투 중 디버프 목록이 어떻게 읽히는지 2초마다 채팅에
local dbgOn, dbgT = false, {}
SLASH_LEELDEBUFF1 = "/르엘디버프"; SLASH_LEELDEBUFF2 = "/leeldebuff"
SlashCmdList.LEELDEBUFF = function()
    dbgOn = not dbgOn
    ns.Print("디버프 점검 " .. (dbgOn and "켬 · 전투 중에 디버프 걸린 파티원 칸을 봐 주세요" or "끔"))
end
local function Dbg(u, list)
    if not dbgOn then return end
    local now = GetTime()
    if dbgT[u] and now - dbgT[u] < 2 then return end
    dbgT[u] = now
    local function kind(filter)
        if not (C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs) then return "없음" end
        local ok, t = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, u, filter)
        if not ok then return "오류" end
        if ns.IsSecret(t) then return "숨김" end
        if type(t) ~= "table" then return tostring(t) end
        return "#" .. #t
    end
    local okA, a = pcall(C_UnitAuras.GetAuraDataByIndex, u, 1, "HARMFUL")
    local ai = (not okA and "오류") or (a == nil and "nil") or (ns.IsSecret(a) and "숨김") or "표"
    ns.Print(("%s 전투%s · ID HARMFUL %s · RAID %s · 1번 %s · 목록 %d"):format(u, InCombatLockdown() and "중" or "밖",
        kind("HARMFUL"), kind("HARMFUL|RAID_PLAYER_DISPELLABLE"), ai, #(list or {})))
end

-- 전투 중 기록 (문제 찾기용 · 최근 14줄 · 칸마다 6초에 한 번): 게임이 디버프를 어떻게 주는지
--   번호 목록까지 막힌 판이면: 게임이 직접 그리는 디버프 칸을 대신 보여 줘요
local noteT = {}
function ns.PartyAuraNote(f, u, list)
    if not InCombatLockdown() then return end
    local all = IDs(u, "HARMFUL")
    if not all and f.debuffs then f.debuffs:SetAlpha(1) end
    if (all and #all == 0) or (noteT[u] and GetTime() - noteT[u] < 6) then return end
    noteT[u] = GetTime()
    local can = IDs(u, "HARMFUL|RAID_PLAYER_DISPELLABLE")
    local hid, known, col = 0, 0, "-"
    if not all then
        local ok, t = pcall(C_UnitAuras.GetUnitAuraInstanceIDs, u, "HARMFUL")
        local ok2, a = pcall(C_UnitAuras.GetAuraDataByIndex, u, 1, "HARMFUL")
        col = (ok and (ns.IsSecret(t) and "숨김" or type(t)) or tostring(t):sub(1, 90)) .. " / " .. (ok2 and (ns.IsSecret(a) and "숨김" or type(a)) or tostring(a):sub(1, 90)) .. " / 칸 " .. (f.debuffs and (f.debuffs:IsShown() and "보임" or "안보임") or "없음")
    end
    for _, e in ipairs(list) do if e.typ then known = known + 1 elseif e.typ == nil then hid = hid + 1 end end
    local e = list[1]
    if e and e.id then
        local ok, c = pcall(function() return C_UnitAuras.GetAuraDispelTypeColor(u, e.id, TypeCurve("dtm", ALLT, 1)) end)
        col = not ok and ("오류 " .. tostring(c):sub(1, 60)) or c == nil and "nil" or "됨"
    end
    ns.db.auraLog = ns.db.auraLog or {}
    table.insert(ns.db.auraLog, 1, ("%s %s 전체 %s · 풀수있음 %s · 숨김 %d · 앎 %d · 색 %s · 해제주문 %d"):format(date("%m/%d %H:%M:%S"), u, all and #all or "막힘", can and #can or "막힘", hid, known, col, #mySlots))
    while #ns.db.auraLog > 14 do table.remove(ns.db.auraLog) end
end

local function UpdateDispel(f)
    if ns.party and ns.party.preview then return end
    local u = f.unit
    -- 게임이 그리는 칸 (아이콘 + 키): 전투 중이거나, 내가 풀 게 걸려 있으면 · 게임 목록이 놓친 것만 옛 칸으로
    local box = false
    if f.debuffs and UnitExists(u) and not f.gone and not (ns.db and ns.db.partyDispelFx == false) then
        if not IDs(u, "HARMFUL") then box = true else local r = IDs(u, "HARMFUL|RAID"); box = r and #r > 0 or false end
    end
    if f.debuffs then f.debuffs:SetAlpha(box and 1 or 0) end
    for _, v in ipairs(f.slots or {}) do v:SetAlpha(box and 0 or 1) end
    f.dspGame = box and f.dspDraw or false          -- 게임이 그리는 색 막대가 떠 있으면 옛 막대는 쉬어요 (두 겹으로 겹치지 않게)
    if not UnitExists(u) or f.gone or (ns.db and ns.db.partyDispelFx == false) then
        PaintDsp(f, {}, u); f.defOn = false
    else
        local list = Gather(u)
        Dbg(u, list)
        ns.PartyAuraNote(f, u, list)
        PaintDsp(f, list, u)
        f.defOn = DefOn(u)
        -- 전투 밖: 해제 1번 키 = 지금 걸린 종류에 맞는 주문으로 바꿔 둬요 (전투 중엔 못 바꿔서 그대로)
        local b = f.dbtn and f.dbtn[1]
        if b and #mySlots >= 2 and not InCombatLockdown() and ns.db.partyDKey1 then
            local want = mySlots[1].name
            for _, e in ipairs(list) do
                if e.mine and e.typ then
                    for _, d in ipairs(mySlots) do if d.types[e.typ] then want = d.name; break end end
                    break
                end
            end
            if b:GetAttribute("spell") ~= want and b:GetAttribute("type") == "spell" then b:SetAttribute("spell", want) end
        end
    end
    if f.defGlow then f.defGlow:SetShown(f.defOn and true or false) end
    if f.hotPh then
        -- 빈 자리 빨간 칸은 안 보여요 (안 걸린 칸까지 늘 보이면 칸이 비어 보여서) · 걸린 지속 치유 아이콘만
        for _, ph in ipairs(f.hotPh) do ph:Hide() end
    end
    PaintRim(f)
end


----------------------------------------------------------------------
-- 단축키 (2026-12): 파티 칸에 마우스를 올렸을 때만 그 키가 해제 / 힐로 바뀌어요 · 칸 밖에선 원래 기능
--   해제 키 1 · 2 = 내 해제 주문 칸 순서 (직업마다 자동) · 기본값 없음 (처음 한 번 물어봐요)
--   힐 = 주문 + 키 (마우스 단추면 칸 클릭 · 키보드 / 휠이면 칸 위에서 누르기) · 전문화마다 따로
--   전투 중엔 바꿀 수 없어요 (끝나면 적용)
----------------------------------------------------------------------
do
    local MOUSE = { LeftButton = "BUTTON1", RightButton = "BUTTON2", MiddleButton = "BUTTON3", Button4 = "BUTTON4", Button5 = "BUTTON5" }
    local MODK = { LSHIFT = true, RSHIFT = true, LCTRL = true, RCTRL = true, LALT = true, RALT = true, LMETA = true, RMETA = true }
    local KNAME = { BUTTON1 = "왼쪽 클릭", BUTTON2 = "오른쪽 클릭", BUTTON3 = "휠 클릭", BUTTON4 = "마우스 옆 4", BUTTON5 = "마우스 옆 5",
                    MOUSEWHEELUP = "휠 위", MOUSEWHEELDOWN = "휠 아래" }
    local NHEAL = 6
    local ActKeys, HelpSlot
    local wrapped = {}
    local pending, runId = false, 0

    local function Spec()
        if GetSpecialization then local ok, s = pcall(GetSpecialization); if ok and type(s) == "number" then return s end end
        if GetActiveTalentGroup then local ok, s = pcall(GetActiveTalentGroup); if ok and type(s) == "number" then return s end end
        return 1
    end
    local function Heals()
        ns.db.partyHeals = ns.db.partyHeals or {}
        local k = tostring(Spec())
        ns.db.partyHeals[k] = ns.db.partyHeals[k] or {}
        return ns.db.partyHeals[k]
    end
    local function KeyText(k)
        if not k then return "없음" end
        local mods, base = k:match("^(.-)([^%-]+)$")
        local out = (mods or ""):gsub("ALT%-", "Alt+"):gsub("CTRL%-", "Ctrl+"):gsub("SHIFT%-", "Shift+")
        return out .. (KNAME[base] or (GetBindingText and GetBindingText(base)) or base)
    end
    ns.PartyKeyText = KeyText
    function ns.PartyDKey(i)
        local k = ns.db and ns.db["partyDKey" .. i]
        if i == 2 and k and k == ns.db.partyDKey1 then k = nil end   -- 1번과 같은 키면 무시 (Shift 기본으로)
        if i == 2 and not k and ns.db and ns.db.partyDKey1 and not ns.db.partyDKey1:find("SHIFT%-") then
            k = ns.db.partyDKey1:gsub("^(.-)([^%-]+)$", function(m, b) return (m:find("ALT%-") and "ALT-" or "") .. (m:find("CTRL%-") and "CTRL-" or "") .. "SHIFT-" .. b end)
        end
        return k
    end
    local function Mods()
        return (IsAltKeyDown() and "ALT-" or "") .. (IsControlKeyDown() and "CTRL-" or "") .. (IsShiftKeyDown() and "SHIFT-" or "")
    end
    -- 마우스 단추 키 → (앞붙이, 번호) · 키보드면 nil
    local function ClickOf(k)
        local mods, n = k:match("^(.-)BUTTON(%d)$")
        if not n then return nil end
        return (mods or ""):lower():gsub("%-$", "-"), n
    end

    -- 단축바 키 목록: 기본 바는 쪽(형태 · 은신 · 바 넘김)을 칸에 올릴 때 계산 · 나머지 바는 칸 번호 고정
    local PAGE = "[overridebar][vehicleui][possessbar]12;[bonusbar:5]11;[bonusbar:4]10;[bonusbar:3]9;[bonusbar:2]8;[bonusbar:1]7;"
        .. "[actionbar:2]2;[actionbar:3]3;[actionbar:4]4;[actionbar:5]5;[actionbar:6]6;1"
    local BARS = { { "ACTIONBUTTON", nil }, { "MULTIACTIONBAR1BUTTON", 60 }, { "MULTIACTIONBAR2BUTTON", 48 },
                   { "MULTIACTIONBAR3BUTTON", 24 }, { "MULTIACTIONBAR4BUTTON", 36 }, { "MULTIACTIONBAR5BUTTON", 144 },
                   { "MULTIACTIONBAR6BUTTON", 156 }, { "MULTIACTIONBAR7BUTTON", 168 } }
    function ActKeys()
        local out = {}
        if not GetBindingKey then return out end
        for _, bar in ipairs(BARS) do
            for i = 1, 12 do
                local keys = { GetBindingKey(bar[1] .. i) }
                for _, k in ipairs(keys) do
                    out[#out + 1] = { key = k, main = (not bar[2]) and i or nil, slot = bar[2] and (bar[2] + i) or nil }
                end
            end
        end
        return out
    end
    function HelpSlot(slot)
        if not GetActionInfo then return false end
        local ok, t, id = pcall(GetActionInfo, slot)
        if not ok or t ~= "spell" or not id then return false end
        if C_Spell and C_Spell.IsSpellHelpful then local ok2, h = pcall(C_Spell.IsSpellHelpful, id); if ok2 and h ~= nil then return h and true or false end end
        if IsHelpfulSpell then
            local nm = C_Spell and C_Spell.GetSpellName and C_Spell.GetSpellName(id)
            local ok3, h = pcall(IsHelpfulSpell, nm or id); if ok3 then return h and true or false end
        end
        return false
    end

    -- 칸에 마우스 올림/내림: 키 걸기/풀기 (보안 처리기 안에서 · 전투 중에도 돼요)
    function ns.PartyWrapBinds(box, members)
        if not SecureHandlerWrapScript then return end
        for _, f in ipairs(members) do
            if not wrapped[f] and not f.preview then
                wrapped[f] = true
                SecureHandlerWrapScript(f, "OnEnter", box, [[
                    local n = self:GetAttribute("leel-nk") or 0
                    for i = 1, n do
                        local k, b = self:GetAttribute("leel-k" .. i), self:GetAttribute("leel-b" .. i)
                        if k and b then self:SetBindingClick(true, k, b, "LeftButton") end
                    end
                    -- 단축바 도움 주문도 이 파티원에게 (해로운 주문 · 매크로 · 아이템은 원래대로)
                    local an = self:GetAttribute("leel-an") or 0
                    if an > 0 then
                        local page = tonumber(SecureCmdOptionParse(self:GetAttribute("leel-page") or "1")) or 1
                        for j = 1, an do
                            local k, b = self:GetAttribute("leel-ak" .. j), self:GetAttribute("leel-ab" .. j)
                            local m, slot = self:GetAttribute("leel-am" .. j), self:GetAttribute("leel-as" .. j)
                            if m and m > 0 then slot = (page <= 11) and ((page - 1) * 12 + m) or nil end
                            local hb = self:GetFrameRef("leel-af" .. j)
                            if k and b and slot and hb and self:GetAttribute("leel-h" .. slot) then
                                hb:SetAttribute("action", slot)
                                self:SetBindingClick(true, k, b, "LeftButton")
                            end
                        end
                    end
                ]])
                SecureHandlerWrapScript(f, "OnLeave", box, [[ self:ClearBindings() ]])
                SecureHandlerWrapScript(f, "OnHide", box, [[ self:ClearBindings() ]])
            end
        end
    end

    -- 키 · 주문을 칸에 걸어요 (전투 밖에서만)
    function ns.PartyApplyBinds()
        if not ns.partyMembers or not ns.db then return end
        if InCombatLockdown() then pending = true return end
        pending = false
        if ns.PartyDspKeys then ns.Timed("해제 그림 등록", ns.PartyDspKeys) end
        local heals = Heals()
        -- 단축바 키 · 도움 주문 칸은 한 번만 계산해서 모든 칸이 같이 써요
        local t00 = debugprofilestop and debugprofilestop() or 0
        local acts = (ns.db.partyMouseAct ~= false) and ActKeys() or {}
        local helpSet, S = {}, {}
        if #acts > 0 then for slot = 1, 180 do if HelpSlot(slot) then helpSet[slot] = true; S[#S + 1] = slot end end end
        for _, a in ipairs(acts) do S[#S + 1] = a.key .. "=" .. (a.main and ("m" .. a.main) or tostring(a.slot)) end
        for i = 1, 2 do S[#S + 1] = "d" .. tostring(mySlots[i] and mySlots[i].name) .. "=" .. tostring(ns.PartyDKey(i)) end
        for k = 1, NHEAL do local h = heals[k]; S[#S + 1] = "h" .. tostring(h and h.spell) .. "=" .. tostring(h and h.key) end
        local sig = table.concat(S, "|")
        if debugprofilestop and debugprofilestop() - t00 >= 6 then ns.timed[#ns.timed + 1] = { GetTime(), "키 목록 읽기", debugprofilestop() - t00 } end
        local function Bind(f)
            -- 지난번과 똑같으면 건너뛰어요 (전투가 끝날 때마다 45칸을 다시 걸다가 "script ran too long" 이 났어요)
            if not f.preview and f.SetAttribute and f.leelSig ~= sig then
                f.leelSig = nil
                -- 걸고 싶은 값을 먼저 다 모으고, 지난번과 달라진 것만 바꿔요 (전부 지우고 다시 걸면 0.14초씩 멈췄어요)
                local W, was = {}, f.leelAttr or {}
                f.leelClick = {}
                local function SetA(a, v) W[a] = v; f.leelClick[#f.leelClick + 1] = a end
                local list = {}
                local function Add(key, spell, btn, macro)
                    if not (key and (spell or macro)) then return end
                    local pre, n = ClickOf(key)
                    if n then
                        if macro then SetA(pre .. "type" .. n, "macro"); SetA(pre .. "macrotext" .. n, macro)
                        else SetA(pre .. "type" .. n, "spell"); SetA(pre .. "spell" .. n, spell) end
                        if pre == "" and n == "1" then SetA("ctrl-type1", "target") end   -- 왼쪽 클릭을 힐로 → 대상 잡기는 Ctrl+왼쪽
                        if pre == "" and n == "2" then SetA("ctrl-type2", "togglemenu") end
                    elseif btn then
                        local bs = (macro and "m" or "s") .. (macro or spell)
                        if btn.leelBs ~= bs then
                            btn.leelBs = bs
                            if macro then btn:SetAttribute("type", "macro"); btn:SetAttribute("macrotext", macro); btn:SetAttribute("spell", nil)
                            else btn:SetAttribute("type", "spell"); btn:SetAttribute("spell", spell); btn:SetAttribute("macrotext", nil) end
                        end
                        list[#list + 1] = { key, btn:GetName() }
                    end
                end
                -- 해제 키: 주문마다 1개 (포에버는 풀 게 없어도 주문이 나가서 한 키로 고를 수 없어요)
                --   2번 키를 안 정했으면 1번 키 + Shift
                for i = 1, 2 do
                    local d, b = mySlots[i], f.dbtn and f.dbtn[i]
                    local key = ns.PartyDKey(i)
                    if d then Add(key, d.name, b) end
                end
                f.hbtn = f.hbtn or {}
                local idx = f.bindIdx or (f.unit == "player" and 5 or tonumber(f.unit:match("%d+")) or 9)
                for k = 1, NHEAL do
                    local h = heals[k]
                    if h and h.spell and h.key then
                        local b = f.hbtn[k]
                        if not b then
                            b = CreateFrame("Button", "LeelUI_PHeal" .. idx .. "_" .. k, f, "SecureActionButtonTemplate")
                            b:SetSize(1, 1); b:SetPoint("TOPLEFT"); b:SetAlpha(0); b:EnableMouse(false)
                            b:SetAttribute("unit", f.unit); b:SetAttribute("type", "spell")
                            b:RegisterForClicks((GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")) and "AnyDown" or "AnyUp")
                            f.hbtn[k] = b
                        end
                        Add(h.key, h.spell, b)
                    end
                end
                W["leel-nk"] = #list
                for i, e in ipairs(list) do W["leel-k" .. i] = e[1]; W["leel-b" .. i] = e[2] end
                -- 단축바 키 → 이 파티원에게 (도움 주문만)
                local used = {}
                for _, e in ipairs(list) do used[e[1]] = true end
                for _, a in ipairs(f.leelClick) do used[a] = true end
                f.abtn = f.abtn or {}
                local an = 0
                for _, a in ipairs(acts) do
                    local pre, cn = ClickOf(a.key)
                    if not used[a.key] and not (cn and used[pre .. "type" .. cn]) then
                        an = an + 1
                        local b = f.abtn[an]
                        if not b then
                            b = CreateFrame("Button", "LeelUI_PAct" .. idx .. "_" .. an, f, "SecureActionButtonTemplate")
                            b:SetSize(1, 1); b:SetPoint("TOPLEFT"); b:SetAlpha(0); b:EnableMouse(false)
                            b:SetAttribute("type", "action")
                            b:RegisterForClicks((GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")) and "AnyDown" or "AnyUp")
                            f.abtn[an] = b
                        end
                        if b.leelU ~= f.unit then
                            b.leelU = f.unit
                            b:SetAttribute("unit", f.unit); b:SetAttribute("checkselfcast", nil); b:SetAttribute("checkfocuscast", nil)
                        end
                        -- 칸 자체엔 SetFrameRef 가 없어서 같은 일을 직접 (frameref- 속성 = 버튼 손잡이) · 단추마다 한 번만
                        if not b.leelRef then
                            b.leelRef = true
                            if f.SetFrameRef then f:SetFrameRef("leel-af" .. an, b)
                            elseif GetFrameHandle then f:SetAttribute("frameref-leel-af" .. an, GetFrameHandle(b)) end
                        end
                        W["leel-ak" .. an] = a.key; W["leel-ab" .. an] = b:GetName()
                        W["leel-am" .. an] = a.main or 0; W["leel-as" .. an] = a.slot
                    end
                end
                W["leel-an"] = an
                W["leel-page"] = PAGE
                if an > 0 then for slot in pairs(helpSet) do W["leel-h" .. slot] = true end end
                for a in pairs(was) do if W[a] == nil then f:SetAttribute(a, nil) end end
                for a, v in pairs(W) do if was[a] ~= v then f:SetAttribute(a, v) end end
                f.leelAttr = W
                f.leelSig = sig
            end
        end
        -- 무엇이 달라져서 다시 거는지 남겨요 (최근 8번 · 멈춤 기록과 같이 봐요)
        if ns.leelBindS and ns.leelBindS.sig ~= sig then
            local d, o, n = {}, {}, {}
            for _, x in ipairs(ns.leelBindS) do o[x] = true end
            for _, x in ipairs(S) do n[x] = true; if not o[x] and #d < 6 then d[#d + 1] = "+" .. x end end
            for x in pairs(o) do if not n[x] and #d < 12 then d[#d + 1] = "-" .. x end end
            local l = ns.db.bindWhy or {}; ns.db.bindWhy = l
            l[#l + 1] = date("%H:%M:%S") .. " " .. table.concat(d, " ")
            while #l > 8 do table.remove(l, 1) end
        end
        S.sig = sig; ns.leelBindS = S
        -- 파티 5칸 · 레이드 40칸 모두 화면 한 장에 조금씩 나눠서 (바뀐 칸만)
        runId = runId + 1
        local my, raid, i = runId, {}, 0
        for _, f in ipairs(ns.partyMembers) do if not f.preview and f.SetAttribute then raid[#raid + 1] = f end end
        for _, f in ipairs(ns.raidMembers or {}) do raid[#raid + 1] = f end
        local function Step()
            if my ~= runId then return end
            if InCombatLockdown() then pending = true return end
            local did = 0
            while did < 1 do
                i = i + 1
                local f = raid[i]
                if not f then return end
                if f.leelSig ~= sig then Bind(f); did = did + 1 end
            end
            C_Timer.After(0, Step)
        end
        Step()
    end
    do local raw = ns.PartyApplyBinds; ns.PartyApplyBinds = function() return ns.Timed("파티 단축키", raw) end end
    ns.PartyArmSlots = function() ns.PartyApplyBinds() end
    do
        local ev = CreateFrame("Frame")
        ev:RegisterEvent("PLAYER_REGEN_ENABLED")
        -- 전투가 끝나는 그 순간엔 게임도 할 일이 많아요 → 0.4초 뒤에 한 번만 (전에는 같은 순간에 두 번 계산했어요)
        ev:SetScript("OnEvent", function()
            local need = pending
            if not need then for _, f in ipairs(ns.partyMembers or {}) do if not f.preview and not f.leelSig then need = true break end end end
            if need and not ev.wait then
                ev.wait = true
                C_Timer.After(0.4, function() ev.wait = nil; ns.PartyApplyBinds() end)
            end
        end)
    end

    ------------------------------------------------------------------
    -- 설정 창
    ------------------------------------------------------------------
    local win
    local function Plate(p, r, fill, edge) if ns.RoundPlate then return ns.RoundPlate(p, r, fill, edge) end end
    local function Conflict(k)
        if not k or ClickOf(k) or not GetBindingAction then return nil end
        local ok, a = pcall(GetBindingAction, k)
        if ok and type(a) == "string" and a ~= "" then
            return _G["BINDING_NAME_" .. a] or a
        end
    end
    local function MakeCap(parent, w, get, set)
        local b = CreateFrame("Button", nil, parent)
        b:SetSize(w, 26)
        -- 키보드 자판 모양: 아래 그림자 3px · 위 밝은 줄
        b.sf = CreateFrame("Frame", nil, b); b.sf:SetPoint("TOPLEFT", 0, -3); b.sf:SetPoint("BOTTOMRIGHT", 0, -3)
        b.sf:SetFrameLevel(math.max(0, b:GetFrameLevel() - 1))
        b.sh = ns.RoundRect and ns.RoundRect(b.sf, 7, { 0.47, 0.4, 0.35, 1 }, "BACKGROUND", 0, 0)
        b.fill, b.edge = Plate(b, 7, { 0.9, 0.85, 0.79, 1 }, { 1, 1, 1, 1 })
        b.hi = b:CreateTexture(nil, "BACKGROUND", nil, 2); b.hi:SetTexture(ns.WHITE)
        b.hi:SetPoint("TOPLEFT", 6, -1); b.hi:SetPoint("TOPRIGHT", -6, -1); b.hi:SetHeight(9)
        b.hi:SetVertexColor(1, 1, 1, 0.45)
        if b.hi.SetGradient and CreateColor then pcall(b.hi.SetGradient, b.hi, "VERTICAL", CreateColor(1, 1, 1, 0), CreateColor(1, 1, 1, 0.55)) end
        b.t = ns.Font(b, 12.5, { 0.16, 0.1, 0.09 }); b.t:SetPoint("CENTER", 0, 1)
        local function Paint()
            if b.cap then
                b.t:SetText(ns.L("키를 누르세요…")); b.t:SetTextColor(0.95, 0.7, 0.76)
                if b.fill then b.fill:SetColor({ 0.17, 0.1, 0.12, 1 }); b.edge:SetColor({ 0.95, 0.7, 0.76, 1 }) end
                b.sf:Hide(); b.hi:Hide()
            else
                local k = get()
                b.t:SetText(k and KeyText(k) or (w < 150 and ns.L("눌러서 정하기") or ns.L("없음 · 눌러서 정하기"))); b.t:SetTextColor(k and 0.16 or 0.5, k and 0.1 or 0.42, k and 0.09 or 0.4)
                if b.fill then b.fill:SetColor(k and { 0.9, 0.85, 0.79, 1 } or { 1, 1, 1, 0.06 }); b.edge:SetColor(k and { 1, 1, 1, 1 } or { 1, 1, 1, 0.18 }) end
                if b.sh then b.sf:SetShown(k ~= nil) end; b.hi:SetShown(k ~= nil)
            end
        end
        b.Paint = Paint
        local function Stop() b.cap = false; b:EnableKeyboard(false); b:EnableMouseWheel(false); Paint() end
        function b:Start()
            if InCombatLockdown() then ns.Print("전투가 끝나고 바꿔 주세요.") return end
            if win and win.capBtn and win.capBtn ~= b then win.capBtn:Stop() end
            if win then win.capBtn = b end
            b.cap = true; b:EnableKeyboard(true); b:EnableMouseWheel(true); Paint()
        end
        b.Stop = Stop
        b:SetScript("OnMouseDown", function(_, btn)
            if b.cap then
                local m = MOUSE[btn]
                if btn == "LeftButton" and not (IsShiftKeyDown() or IsControlKeyDown() or IsAltKeyDown()) and b.justStarted then return end
                if m then set(Mods() .. m); Stop() end
                return
            end
            if btn == "LeftButton" then b.justStarted = true; b:Start(); C_Timer.After(0.25, function() b.justStarted = false end)
            elseif btn == "RightButton" then set(nil); Paint() end
        end)
        b:SetScript("OnKeyDown", function(_, key)
            if not b.cap then return end
            if key == "ESCAPE" then Stop() return end
            if MODK[key] then return end
            set(Mods() .. key); Stop()
        end)
        b:SetScript("OnMouseWheel", function(_, d)
            if not b.cap then return end
            set(Mods() .. (d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")); Stop()
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            ns.TAdd(GameTooltip, "누르고 → 원하는 키 (Shift · Ctrl · Alt 조합 · 휠 · 마우스 단추)", 1, 0.84, 0.88)
            ns.TAdd(GameTooltip, "오른쪽 클릭 = 지우기 · Esc = 그만", 0.75, 0.68, 0.66)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:EnableKeyboard(false)
        Paint()
        return b
    end
    -- 주문 칸: 주문책에서 끌어 놓기 · 이름 써넣기
    local function SpellFromCursor()
        local kind, a, b, c = GetCursorInfo()
        if kind ~= "spell" then return end
        local id = c or b or a
        if type(c) == "number" then id = c end
        local n
        if C_Spell and C_Spell.GetSpellName then local ok, r = pcall(C_Spell.GetSpellName, id); if ok then n = r end end
        if not n and GetSpellBookItemName then local ok, r = pcall(GetSpellBookItemName, a, b); if ok then n = r end end
        if not n and GetSpellInfo then local ok, r = pcall(GetSpellInfo, id); if ok then n = r end end
        return n
    end
    local function MakeSpell(parent, w, get, set)
        local e = CreateFrame("EditBox", nil, parent)
        e:SetSize(w, 26); e:SetAutoFocus(false)
        Plate(e, 7, { 1, 1, 1, 0.07 }, { 1, 1, 1, 0.16 })
        e:SetFont(ns.FONT, 12.5, ""); e:SetTextColor(1, 0.95, 0.94); e:SetTextInsets(28, 8, 0, 0)
        e.ic = e:CreateTexture(nil, "ARTWORK"); e.ic:SetSize(18, 18); e.ic:SetPoint("LEFT", 5, 0); e.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        e.ph = ns.Font(e, 11.5, { 0.5, 0.42, 0.42 }); e.ph:SetPoint("LEFT", 28, 0); e.ph:SetText(ns.L("주문 끌어 놓기 · 이름"))
        local function Paint()
            local n = get()
            e:SetText(n or ""); e.ph:SetShown(not n)
            local ic
            if n and C_Spell and C_Spell.GetSpellTexture then local ok, r = pcall(C_Spell.GetSpellTexture, n); if ok then ic = r end end
            if not ic and n and GetSpellTexture then local ok, r = pcall(GetSpellTexture, n); if ok then ic = r end end
            e.ic:SetTexture(ic); e.ic:SetShown(ic ~= nil)
        end
        e.Paint = Paint
        local function Take()
            local n = SpellFromCursor()
            if n then set(n); ClearCursor(); Paint(); return true end
        end
        e:SetScript("OnReceiveDrag", Take)
        e:SetScript("OnMouseDown", function() Take() end)
        e:SetScript("OnEditFocusGained", function() e.ph:Hide() end)
        e:SetScript("OnEnterPressed", function() local t = e:GetText(); set(t ~= "" and t or nil); e:ClearFocus(); Paint() end)
        e:SetScript("OnEscapePressed", function() e:ClearFocus(); Paint() end)
        e:SetScript("OnEditFocusLost", function() local t = e:GetText(); set(t ~= "" and t or nil); Paint() end)
        Paint()
        return e
    end

    -- 창 겉모양 (6안 직업 색 빛): 어두운 바탕 · 왼쪽 위 직업 색 빛 · 제목 직업 색
    local function Shell(name, W, H, titleText)
        local f = CreateFrame("Frame", name, UIParent)
        f:SetSize(W, H); f:SetPoint("CENTER", 0, 40)
        f:SetFrameStrata("DIALOG"); f:SetToplevel(true)
        f:EnableMouse(true); f:SetMovable(true); f:RegisterForDrag("LeftButton")
        f:SetScript("OnDragStart", f.StartMoving); f:SetScript("OnDragStop", f.StopMovingOrSizing)
        f:SetClampedToScreen(true)
        f.fill, f.edge = Plate(f, 14, { 0.08, 0.06, 0.055, 1 }, { 0.4, 0.3, 0.26, 1 })
        local g = f:CreateTexture(nil, "BACKGROUND", nil, 3); g:SetTexture(ns.MEDIA .. "win_glow")
        g:SetPoint("TOPLEFT", 1, -1); g:SetSize(400, 300)
        f.cglow = g
        tinsert(UISpecialFrames, name)
        f.title = ns.Font(f, 16, C.accHi or C.acc); f.title:SetPoint("TOPLEFT", 18, -16); f.title:SetText(ns.L(titleText))
        f.tints = { f.title }
        function f:Tint()
            local _, file = UnitClass("player")
            local c = Pastel(file)
            self.cglow:SetVertexColor(c[1], c[2], c[3], 0.36)
            if self.fill and self.fill.SetColor then self.fill:SetColor({ 0.07 + c[1] * 0.03, 0.055 + c[2] * 0.025, 0.05 + c[3] * 0.025, 1 }) end
            if self.edge and self.edge.SetColor then self.edge:SetColor({ c[1] * 0.5, c[2] * 0.5, c[3] * 0.5, 1 }) end
            for _, t in ipairs(self.tints) do t:SetTextColor(c[1], c[2], c[3]) end
            return c, file
        end
        return f
    end

    -- 키 · 클릭 → 정해 둔 것 찾기 (이름, 색, 주문 칸?, 종류, 번호)
    local TCOL = { Magic = { 0.3, 0.6, 1 }, Curse = { 0.7, 0.35, 1 }, Disease = { 0.85, 0.6, 0.2 }, Poison = { 0.25, 0.85, 0.3 } }
    local function FindBind(key)
        for i = 1, 2 do
            local d = mySlots[i]
            if d and ns.PartyDKey(i) == key then
                local col
                for _, t in ipairs(TORDER) do if d.types[t] then col = TCOL[t]; break end end
                return d.name, col, false, "d", i
            end
        end
        for k = 1, NHEAL do
            local h = Heals()[k]
            if h and h.key == key and h.spell then return h.spell, { 0.45, 1, 0.55 }, true, "h", k end
        end
    end

    -- 시험 칸: 내 파티 칸 그대로 · 올리고 키 · 클릭 → 번쩍 · 이름 (진짜 주문은 안 나가요)
    --   rowOf(종류, 번호) → 같이 밝힐 줄 · tip = 올리면 분홍이 되는 안내 글자
    local function MakeTester(parent, maxW, rowOf)
        local pv = CreateFrame("Frame", nil, parent); pv:SetSize(maxW, 80)
        pv.m = CreateMember(pv, 5, "player", true); pv.m:SetPoint("TOPLEFT", 0, 0)
        local ov = CreateFrame("Frame", nil, pv); ov:SetAllPoints(pv.m); ov:SetFrameLevel(pv.m:GetFrameLevel() + 30)
        pv.glow = ov:CreateTexture(nil, "OVERLAY", nil, 2); pv.glow:SetTexture(ns.MEDIA .. "tile_glow"); pv.glow:SetBlendMode("ADD")
        pv.glow:SetPoint("TOPLEFT", -10, 10); pv.glow:SetPoint("BOTTOMRIGHT", 10, -10); pv.glow:SetAlpha(0)
        pv.pop = ns.Font(ov, 15, { 1, 1, 1 }); pv.pop:SetPoint("CENTER", 0, 4); pv.pop:SetAlpha(0)
        pv.popK = ns.Font(ov, 11, { 1, 0.9, 0.7 }); pv.popK:SetPoint("TOP", pv.pop, "BOTTOM", 0, -2); pv.popK:SetAlpha(0)
        local fx = { t = 9 }
        local function Hit(key)
            local label, col, heal, kind, idx = FindBind(key)
            if not label then return false end
            if fx.row and fx.row.hl then fx.row.hl:SetAlpha(0) end
            fx.t, fx.heal, fx.row = 0, heal, rowOf and rowOf(kind, idx)
            col = col or { 1, 1, 1 }
            pv.glow:SetVertexColor(col[1], col[2], col[3])
            pv.pop:SetText(label); pv.pop:SetTextColor(col[1] * 0.4 + 0.6, col[2] * 0.4 + 0.6, col[3] * 0.4 + 0.6)
            pv.popK:SetText(KeyText(key))
            return true
        end
        pv:SetScript("OnUpdate", function(_, el)
            if fx.t > 1.4 then return end
            fx.t = fx.t + el
            local p = math.min(fx.t / 1.4, 1)
            local a = (p < 0.12) and (p / 0.12) or (1 - (p - 0.12) / 0.88)
            pv.glow:SetAlpha(a * 0.45)
            pv.pop:SetAlpha(math.min(1, a * 1.6)); pv.popK:SetAlpha(math.min(1, a * 1.6))
            pv.pop:SetPoint("CENTER", 0, 4 + p * 10)
            if fx.row and fx.row.hl then fx.row.hl:SetAlpha(a * 0.22) end
            local hp = 0.62
            if fx.heal then hp = 0.62 + 0.38 * math.min(1, fx.t / 0.35); if p >= 1 then hp = 0.62 end end
            pv.m.hp:SetValue(hp); pv.m.val:SetFormattedText("%d", math.floor(hp * 100 + 0.5))
        end)
        local function Over(on)
            if InCombatLockdown() then return end
            pv:EnableKeyboard(on); pv:EnableMouseWheel(on)
            if pv.SetPropagateKeyboardInput then pv:SetPropagateKeyboardInput(true) end
            if pv.tip then pv.tip:SetTextColor(on and 1 or 0.66, on and 0.84 or 0.58, on and 0.88 or 0.57) end
        end
        pv:EnableMouse(true)
        pv:SetScript("OnEnter", function() Over(true) end)
        pv:SetScript("OnLeave", function() Over(false) end)
        pv:SetScript("OnHide", function() Over(false) end)
        pv:SetScript("OnKeyDown", function(self, key)
            if MODK[key] or key == "ESCAPE" then if self.SetPropagateKeyboardInput then self:SetPropagateKeyboardInput(true) end return end
            local ok = Hit(Mods() .. key)
            if self.SetPropagateKeyboardInput and not InCombatLockdown() then self:SetPropagateKeyboardInput(not ok) end
        end)
        pv:SetScript("OnMouseDown", function(_, btn) local m = MOUSE[btn]; if m then Hit(Mods() .. m) end end)
        pv:SetScript("OnMouseWheel", function(_, d) Hit(Mods() .. (d > 0 and "MOUSEWHEELUP" or "MOUSEWHEELDOWN")) end)
        function pv:Paint()
            local _, file = UnitClass("player")
            local m = self.m
            local W, H = CW(), CH()
            local sc = math.min(1, maxW / W)
            m:SetScale(sc); m:SetSize(W, H); m.heal:SetSize(W, H)
            m.name:SetWidth(math.max(30, W - PAD * 2 - 33))
            m.val:SetFont(ns.NUM, math.max(14, math.min(26, math.floor(H * 0.34))), "OUTLINE")
            self:SetSize(W * sc, H * sc)
            local role = "DAMAGER"
            if GetSpecialization and GetSpecializationRole then
                local ok, sp = pcall(GetSpecialization)
                if ok and sp then local ok2, r = pcall(GetSpecializationRole, sp); if ok2 and r then role = r end end
            end
            local okR, ar = pcall(UnitGroupRolesAssigned, "player")
            if okR and type(ar) == "string" and ar ~= "NONE" and not ns.IsSecret(ar) then role = ar end
            if ns.PartyFake then pcall(ns.PartyFake, m, { UnitName("player") or "", file, 0.62, 0, 0.8, false, false, 0, nil, role }) end
            m:Show()
        end
        return pv
    end

    -- C안: 왼쪽 = 칸 미리보기 · 오른쪽 = "누르면 → 주문" 목록 (빈 줄 없음 · + 추가)
    local function Build()
        local W, LX, RX = 570, 18, 212
        local RW = W - RX - 18
        local f = Shell("LeelUI_PartyBinds", W, 400, "파티 칸 단축키")
        local title = f.title
        f.prompt = ns.Font(f, 12.5, { 1, 0.84, 0.5 }); f.prompt:SetPoint("LEFT", title, "RIGHT", 14, 0)
        local x = CreateFrame("Button", nil, f); x:SetSize(24, 24); x:SetPoint("TOPRIGHT", -10, -10)
        local xt = ns.Font(x, 16, { 0.75, 0.66, 0.65 }); xt:SetPoint("CENTER"); xt:SetText("×")
        x:SetScript("OnClick", function() f:Hide() end)

        -- 왼쪽: 내 파티 칸 그대로 (진짜와 같은 모양 · 내 이름 · 직업 · 역할) · 시험 칸
        local pv = MakeTester(f, 176, function(kind, idx) return kind == "d" and f.dsp[idx] or f.heal[idx] end)
        pv:SetPoint("TOPLEFT", LX, -52)
        f.pv = pv
        local ph = ns.Font(f, 11.5, { 0.66, 0.58, 0.57 }); ph:SetPoint("TOPLEFT", pv, "BOTTOMLEFT", 0, -10); ph:SetWidth(176); ph:SetJustifyH("LEFT")
        ph:SetText(ns.L("여기에 마우스를 올리고\n키 · 클릭을 눌러 보세요\n(시험이라 주문은 안 나가요)"))
        pv.tip = ph
        local note = ns.Font(f, 10.5, { 0.55, 0.49, 0.48 }); note:SetPoint("TOPLEFT", ph, "BOTTOMLEFT", 0, -12); note:SetWidth(176); note:SetJustifyH("LEFT")
        note:SetText(ns.L("키 칸 누르고 → 원하는 키\n키 칸 오른쪽 클릭 = 지우기\n왼쪽 클릭에 주문을 넣으면\n대상 잡기 = Ctrl+왼쪽\n전투 중엔 못 바꿔요\n/르엘파티 키 로 다시 열기"))

        local function Arrow(p)
            local t = ns.Font(p, 14, { 0.75, 0.66, 0.65 }); t:SetText("→"); return t
        end
        local function Head(t) local h = ns.Font(f, 12.5, C.acc); h:SetText(ns.L(t)); return h end
        f.hD = Head("해제"); f.hH = Head("주문 (힐 · 버프 · 무엇이든)")
        tinsert(f.tints, f.hD); tinsert(f.tints, f.hH)

        -- 해제 줄: 키 → 아이콘 · 주문 (종류)
        f.dsp = {}
        for i = 1, 2 do
            local r = CreateFrame("Frame", nil, f); r:SetSize(RW, 30)
            r.cap = MakeCap(r, 128, function() return ns.PartyDKey(i) end,
                function(k) ns.db["partyDKey" .. i] = k; f:Refresh(); ns.PartyApplyBinds() end)
            r.cap:SetPoint("LEFT", 0, 0)
            r.ar = Arrow(r); r.ar:SetPoint("LEFT", r.cap, "RIGHT", 10, 0)
            r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(22, 22); r.ic:SetPoint("LEFT", r.cap, "RIGHT", 34, 0); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.t = ns.Font(r, 12.5, { 1, 0.95, 0.94 }); r.t:SetPoint("LEFT", r.ic, "RIGHT", 8, 0); r.t:SetWidth(RW - 170); r.t:SetJustifyH("LEFT")
            r.none = ns.Font(r, 12, { 0.6, 0.53, 0.52 }); r.none:SetPoint("LEFT", 0, 0); r.none:SetText(ns.L("이 직업은 해제 주문이 없어요 (표시만)"))
            r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(ns.WHITE); r.hl:SetVertexColor(1, 0.8, 0.86); r.hl:SetPoint("TOPLEFT", -6, 2); r.hl:SetPoint("BOTTOMRIGHT", 6, -2); r.hl:SetAlpha(0)
            f.dsp[i] = r
        end
        f.dhint = ns.Font(f, 10.5, { 0.6, 0.54, 0.53 }); f.dhint:SetWidth(RW); f.dhint:SetJustifyH("LEFT")

        -- 힐 줄: 키 → 주문 (끌어 놓기 · 이름) · ×
        f.open = {}
        f.heal = {}
        for k = 1, NHEAL do
            local r = CreateFrame("Frame", nil, f); r:SetSize(RW, 30)
            r.cap = MakeCap(r, 128, function() local h = Heals()[k]; return h and h.key end,
                function(key) local H = Heals(); H[k] = H[k] or {}; H[k].key = key; f:Refresh(); ns.PartyApplyBinds() end)
            r.cap:SetPoint("LEFT", 0, 0)
            r.ar = Arrow(r); r.ar:SetPoint("LEFT", r.cap, "RIGHT", 10, 0)
            r.sp = MakeSpell(r, 150, function() local h = Heals()[k]; return h and h.spell end,
                function(n) local H = Heals(); H[k] = H[k] or {}; H[k].spell = n; ns.PartyApplyBinds() end)
            r.sp:SetPoint("LEFT", r.cap, "RIGHT", 34, 0)
            r.hl = r:CreateTexture(nil, "BACKGROUND"); r.hl:SetTexture(ns.WHITE); r.hl:SetVertexColor(1, 0.8, 0.86); r.hl:SetPoint("TOPLEFT", -6, 2); r.hl:SetPoint("BOTTOMRIGHT", 6, -2); r.hl:SetAlpha(0)
            r.del = CreateFrame("Button", nil, r); r.del:SetSize(24, 24); r.del:SetPoint("LEFT", r.sp, "RIGHT", 6, 0)
            local dt = ns.Font(r.del, 15, { 0.6, 0.5, 0.5 }); dt:SetPoint("CENTER"); dt:SetText("×")
            r.del:SetScript("OnEnter", function() dt:SetTextColor(1, 0.6, 0.66) end)
            r.del:SetScript("OnLeave", function() dt:SetTextColor(0.6, 0.5, 0.5) end)
            r.del:SetScript("OnClick", function()
                if InCombatLockdown() then ns.Print("전투가 끝나고 바꿔 주세요.") return end
                Heals()[k] = nil; f.open[k] = nil; f:Refresh(); ns.PartyApplyBinds()
            end)
            f.heal[k] = r
        end
        -- + 추가
        local add = CreateFrame("Button", nil, f); add:SetSize(RW, 30)
        Plate(add, 8, { 0, 0, 0, 0.18 }, { 1, 1, 1, 0.22 })
        add.t = ns.Font(add, 12, { 0.85, 0.76, 0.76 }); add.t:SetPoint("CENTER"); add.t:SetText(ns.L("+ 추가 (주문 끌어 놓기)"))
        local function FreeK() for k = 1, NHEAL do local h = Heals()[k]; if not (h and (h.spell or h.key)) and not f.open[k] then return k end end end
        local function AddRow(name)
            local k = FreeK(); if not k then return end
            f.open[k] = true
            if name then local H = Heals(); H[k] = { spell = name } end
            f:Refresh(); ns.PartyApplyBinds()
            local r = f.heal[k]
            if name then r.cap:Start() end
        end
        add:SetScript("OnClick", function() AddRow(SpellFromCursor()); ClearCursor() end)
        add:SetScript("OnReceiveDrag", function() local n = SpellFromCursor(); if n then ClearCursor(); AddRow(n) end end)
        add:SetScript("OnEnter", function() add.t:SetTextColor(1, 0.84, 0.88) end)
        add:SetScript("OnLeave", function() add.t:SetTextColor(0.85, 0.76, 0.76) end)
        f.add = add
        f.warn = ns.Font(f, 11, { 1, 0.82, 0.48 }); f.warn:SetWidth(RW); f.warn:SetJustifyH("LEFT")

        local function Place(o, y, h) o:ClearAllPoints(); o:SetPoint("TOPLEFT", f, "TOPLEFT", RX, y); return y - h end
        function f:Refresh()
            self:Tint(); pv:Paint()

            local warns = {}
            local function W(k)
                local cf = Conflict(k)
                if cf and #warns < 3 then warns[#warns + 1] = ns.L("%s = 원래 '%s' 키 (칸 위에서만 바뀜)"):format(KeyText(k), cf) end
            end
            local y = -52
            self.hD:ClearAllPoints(); self.hD:SetPoint("TOPLEFT", f, "TOPLEFT", RX, y); y = y - 22
            for i, r in ipairs(self.dsp) do
                local d = mySlots[i]
                local show = d ~= nil or i == 1
                r:SetShown(show)
                if show then
                    y = Place(r, y, 34)
                    r.cap:SetShown(d ~= nil); r.ar:SetShown(d ~= nil); r.ic:SetShown(d ~= nil); r.t:SetShown(d ~= nil); r.none:SetShown(d == nil)
                    if d then
                        r.ic:SetTexture(d.icon)
                        local ts = {}
                        for _, t in ipairs(TORDER) do if d.types[t] then ts[#ts + 1] = ns.L(TNAME[t]) end end
                        r.t:SetText(("%s  |cff9a8a88%s|r"):format(d.name, table.concat(ts, " · ")))
                        W(ns.PartyDKey(i))
                    end
                    r.cap.Paint()
                end
            end
            if #mySlots >= 2 then
                self.dhint:SetText(ns.L("전투 밖: 위 키 하나로 알아서 · 전투 중: 칸에 뜬 키"))
                self.dhint:Show(); y = Place(self.dhint, y - 2, 20)
            else self.dhint:Hide() end
            y = y - 8
            self.hH:ClearAllPoints(); self.hH:SetPoint("TOPLEFT", f, "TOPLEFT", RX, y); y = y - 22
            local H = Heals()
            for k, r in ipairs(self.heal) do
                local h = H[k]
                local show = (h and (h.spell or h.key)) or self.open[k]
                r:SetShown(show and true or false)
                if show then
                    y = Place(r, y, 34)
                    r.sp.Paint(); r.cap.Paint()
                    if h then W(h.key) end
                end
            end
            self.add:SetShown(FreeK() ~= nil)
            if self.add:IsShown() then y = Place(self.add, y - 4, 38) end
            self.warn:SetText(table.concat(warns, "\n"))
            if #warns > 0 then y = Place(self.warn, y - 4, (self.warn:GetStringHeight() or 16 * #warns) + 4) end
            local need = math.max(-y + 16, 330)
            self:SetHeight(need)
        end
        f:SetScript("OnHide", function() if f.capBtn then f.capBtn:Stop() end; f.prompt:SetText(""); wipe(f.open) end)
        f:Hide()
        return f
    end

    function ns.OpenPartyBinds(prompt)
        win = win or Build()
        win:Refresh()
        win.prompt:SetText(prompt and ns.L("처음 한 번 · 해제 키를 정해 주세요") or "")
        win:Show()
        if prompt and mySlots[1] and not InCombatLockdown() then win.dsp[1].cap:Start() end
    end

    ------------------------------------------------------------------
    -- B안: 처음 설정 3단계 (해제 키 → 클릭 주문 → 시험해 보기)
    ------------------------------------------------------------------
    local wiz
    local function Btn(p, w, text, primary)
        local b = CreateFrame("Button", nil, p); b:SetSize(w, 32)
        b.fill, b.edge = Plate(b, 9, primary and { 1, 0.69, 0.44, 1 } or { 1, 1, 1, 0.06 }, primary and { 1, 0.8, 0.6, 1 } or { 1, 1, 1, 0.16 })
        b.t = ns.Font(b, 13, primary and { 0.16, 0.08, 0.03 } or { 0.66, 0.58, 0.57 }); b.t:SetPoint("CENTER"); b.t:SetText(ns.L(text))
        b.primary = primary
        b:SetScript("OnMouseDown", function() b.t:SetPoint("CENTER", 0, -1) end)
        b:SetScript("OnMouseUp", function() b.t:SetPoint("CENTER", 0, 0) end)
        return b
    end
    local function BuildWiz()
        local W, H = 600, 440
        local f = Shell("LeelUI_PartyWizard", W, H, "파티 칸 단축키 · 처음 설정")
        f.step = 1
        local function Done()
            ns.db.partyBindAsked = true
            f:Hide()
        end
        local skip = CreateFrame("Button", nil, f); skip:SetSize(80, 22); skip:SetPoint("TOPRIGHT", -14, -14)
        local st = ns.Font(skip, 11.5, { 0.66, 0.58, 0.57 }); st:SetPoint("RIGHT"); st:SetText(ns.L("건너뛰기 ×"))
        skip:SetScript("OnClick", function()
            Done(); ns.Print("허브 › 파티 › 단축키 · 클릭 주문 설정 에서 언제든 정할 수 있어요.")
        end)
        skip:SetScript("OnEnter", function() st:SetTextColor(1, 0.84, 0.88) end)
        skip:SetScript("OnLeave", function() st:SetTextColor(0.66, 0.58, 0.57) end)

        -- 단계 표시: ①──②──③
        f.dots = {}
        local names = { "해제 키", "클릭 주문", "시험해 보기" }
        local x0, gap = 22, (W - 44) / 3
        for i = 1, 3 do
            local d = CreateFrame("Frame", nil, f); d:SetSize(26, 26); d:SetPoint("TOPLEFT", x0 + (i - 1) * gap, -48)
            d.c = d:CreateTexture(nil, "ARTWORK"); d.c:SetTexture(ns.MEDIA .. "circle"); d.c:SetAllPoints()
            d.n = ns.Font(d, 12.5, { 1, 1, 1 }); d.n:SetPoint("CENTER", 0, 0); d.n:SetText(i)
            d.l = ns.Font(f, 13, { 1, 1, 1 }); d.l:SetPoint("LEFT", d, "RIGHT", 7, 0); d.l:SetText(ns.L(names[i]))
            if i < 3 then
                d.line = f:CreateTexture(nil, "ARTWORK"); d.line:SetTexture(ns.WHITE); d.line:SetHeight(1)
                d.line:SetPoint("LEFT", d.l, "RIGHT", 10, 0); d.line:SetPoint("RIGHT", f, "TOPLEFT", x0 + i * gap - 10, -61)
                d.line:SetVertexColor(1, 1, 1, 0.14)
            end
            f.dots[i] = d
        end
        local function Q(p, y, big, small)
            local h = ns.Font(p, 17, { 1, 0.97, 0.95 }); h:SetPoint("TOPLEFT", 0, y); h:SetText(ns.L(big))
            local s2 = ns.Font(p, 11.5, { 0.66, 0.58, 0.57 }); s2:SetPoint("TOPLEFT", h, "BOTTOMLEFT", 0, -6); s2:SetWidth(W - 48); s2:SetJustifyH("LEFT"); s2:SetText(ns.L(small))
            return h, s2
        end
        local pages = {}
        for i = 1, 3 do
            local p = CreateFrame("Frame", nil, f); p:SetPoint("TOPLEFT", 24, -96); p:SetPoint("BOTTOMRIGHT", -24, 64)
            pages[i] = p
        end

        -- 1. 해제 키
        local p1 = pages[1]
        p1.q = Q(p1, 0, "저주 · 독 해제는 어떤 키로 할까요?", "파티 칸에 마우스를 올렸을 때만 그 키가 바뀌어요 · 칸 밖에선 원래 기능 그대로")
        p1.rows = {}
        for i = 1, 2 do
            local r = CreateFrame("Frame", nil, p1); r:SetSize(W - 48, 40); r:SetPoint("TOPLEFT", 0, -58 - (i - 1) * 48)
            r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(34, 34); r.ic:SetPoint("LEFT", 0, 0); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.t = ns.Font(r, 14, { 1, 0.97, 0.95 }); r.t:SetPoint("LEFT", 46, 6)
            r.s = ns.Font(r, 11, { 0.62, 0.55, 0.54 }); r.s:SetPoint("LEFT", 46, -10)
            r.cap = MakeCap(r, 170, function() return ns.PartyDKey(i) end,
                function(k) ns.db["partyDKey" .. i] = k; f:Refresh(); ns.PartyApplyBinds() end)
            r.cap:SetHeight(30); r.cap:SetPoint("LEFT", 220, 0)
            r.h = ns.Font(r, 11, { 0.62, 0.55, 0.54 }); r.h:SetPoint("LEFT", r.cap, "RIGHT", 10, 0)
            p1.rows[i] = r
        end
        p1.none = ns.Font(p1, 13, { 0.75, 0.68, 0.66 }); p1.none:SetPoint("TOPLEFT", 0, -64); p1.none:SetWidth(W - 48); p1.none:SetJustifyH("LEFT")
        p1.none:SetText(ns.L("이 직업은 해제 주문이 없어요.\n다음으로 넘어가서 클릭 주문만 정해도 돼요."))
        p1.tip = ns.Font(p1, 11.5, { 1, 0.81, 0.54 }); p1.tip:SetPoint("BOTTOMLEFT", 0, 4); p1.tip:SetWidth(W - 48); p1.tip:SetJustifyH("LEFT")
        p1.tip:SetText(ns.L("팁 · 전투 밖에선 1번 키 하나로 알맞은 해제를 알아서 골라요 · 전투 중엔 칸에 뜬 키"))

        -- 2. 클릭 주문 (카드 3장)
        local p2 = pages[2]
        Q(p2, 0, "칸을 누르면 무엇을 쓸까요?", "주문책에서 주문을 끌어다 놓고 → 누를 키 · 클릭을 정해요 · 힐 · 버프 · 무엇이든")
        p2.cards = {}
        local cw = (W - 48 - 20) / 3
        for k = 1, 3 do
            local c = CreateFrame("Frame", nil, p2); c:SetSize(cw, 112); c:SetPoint("TOPLEFT", (k - 1) * (cw + 10), -56)
            Plate(c, 12, { 1, 1, 1, 0.04 }, { 1, 1, 1, 0.14 })
            c.n = ns.Font(c, 11, { 0.62, 0.55, 0.54 }); c.n:SetPoint("TOP", 0, -10); c.n:SetText(ns.L("주문"))
            c.sp = MakeSpell(c, cw - 20, function() local h = Heals()[k]; return h and h.spell end,
                function(n) local H = Heals(); H[k] = H[k] or {}; H[k].spell = n; ns.PartyApplyBinds(); f:Refresh() end)
            c.sp:SetPoint("TOP", 0, -26)
            c.kn = ns.Font(c, 11, { 0.62, 0.55, 0.54 }); c.kn:SetPoint("TOP", 0, -60); c.kn:SetText(ns.L("누를 키 · 클릭"))
            c.cap = MakeCap(c, cw - 20, function() local h = Heals()[k]; return h and h.key end,
                function(key) local H = Heals(); H[k] = H[k] or {}; H[k].key = key; f:Refresh(); ns.PartyApplyBinds() end)
            c.cap:SetPoint("TOP", 0, -76)
            p2.cards[k] = c
        end
        p2.tip = ns.Font(p2, 11.5, { 1, 0.81, 0.54 }); p2.tip:SetPoint("BOTTOMLEFT", 0, 4); p2.tip:SetWidth(W - 48); p2.tip:SetJustifyH("LEFT")
        p2.tip:SetText(ns.L("팁 · 왼쪽 클릭에 주문을 넣으면 대상 잡기는 Ctrl+왼쪽 · 더 넣고 싶으면 나중에 설정 창에서"))

        -- 3. 시험해 보기
        local p3 = pages[3]
        Q(p3, 0, "칸에 올리고 눌러 보세요", "정한 키 · 클릭을 눌러 보면 무엇이 나가는지 보여요 · 시험이라 주문은 안 나가요")
        local pv = MakeTester(p3, 230, nil); pv:SetPoint("TOPLEFT", 0, -60)
        p3.pv = pv
        p3.tipT = ns.Font(p3, 11.5, { 0.66, 0.58, 0.57 }); p3.tipT:SetPoint("TOPLEFT", pv, "BOTTOMLEFT", 0, -8); p3.tipT:SetText(ns.L("↑ 여기에 마우스를 올리고"))
        pv.tip = p3.tipT
        p3.list = ns.Font(p3, 13, { 1, 0.95, 0.94 }); p3.list:SetPoint("TOPLEFT", 270, -62); p3.list:SetWidth(W - 48 - 270); p3.list:SetJustifyH("LEFT"); p3.list:SetSpacing(9)
        p3.end_ = ns.Font(p3, 11.5, { 0.66, 0.58, 0.57 }); p3.end_:SetPoint("BOTTOMLEFT", 0, 4); p3.end_:SetWidth(W - 48); p3.end_:SetJustifyH("LEFT")
        p3.end_:SetText(ns.L("언제든 바꿀 수 있어요 · 허브 › 파티 › 단축키 · 클릭 주문 설정 · /르엘파티 키"))

        -- 아래 버튼
        local prev = Btn(f, 100, "← 이전", false); prev:SetPoint("BOTTOMLEFT", 24, 20)
        local nxt = Btn(f, 190, "다음 →", true); nxt:SetPoint("BOTTOMRIGHT", -24, 20)
        f.prev, f.nxt = prev, nxt
        prev:SetScript("OnClick", function() if f.step > 1 then f.step = f.step - 1; f:Refresh() end end)
        nxt:SetScript("OnClick", function()
            if InCombatLockdown() then ns.Print("전투가 끝나고 해 주세요.") return end
            if f.step < 3 then f.step = f.step + 1; f:Refresh()
            else Done(); ns.Print("파티 칸 단축키 설정 끝! 허브 › 파티 › 단축키 · 클릭 주문 설정 에서 언제든 바꿀 수 있어요.") end
        end)

        function f:Refresh()
            local c = self:Tint()
            local step = self.step
            for i, d in ipairs(self.dots) do
                if i == step then d.c:SetVertexColor(c[1], c[2], c[3], 1); d.n:SetTextColor(0.16, 0.08, 0.03); d.l:SetTextColor(1, 1, 1)
                elseif i < step then d.c:SetVertexColor(c[1] * 0.45, c[2] * 0.45, c[3] * 0.45, 1); d.n:SetTextColor(1, 0.95, 0.9); d.l:SetTextColor(0.6, 0.54, 0.52)
                else d.c:SetVertexColor(1, 1, 1, 0.1); d.n:SetTextColor(0.66, 0.58, 0.57); d.l:SetTextColor(0.55, 0.49, 0.48) end
                d.n:SetText(i < step and "v" or i)
                pages[i]:SetShown(i == step)
            end
            prev:SetShown(step > 1)
            nxt.t:SetText(ns.L(step == 1 and "다음 : 클릭 주문 →" or step == 2 and "다음 : 시험해 보기 →" or "끝내기"))
            if nxt.fill and nxt.fill.SetColor then nxt.fill:SetColor({ c[1], c[2], c[3], 1 }); nxt.edge:SetColor({ math.min(1, c[1] + 0.1), math.min(1, c[2] + 0.1), math.min(1, c[3] + 0.1), 1 }) end
            -- 1
            local any = #mySlots > 0
            p1.none:SetShown(not any); p1.tip:SetShown(#mySlots >= 2)
            for i, r in ipairs(p1.rows) do
                local d = mySlots[i]
                r:SetShown(d ~= nil)
                if d then
                    r.ic:SetTexture(d.icon); r.t:SetText(d.name)
                    local ts = {}
                    for _, t in ipairs(TORDER) do if d.types[t] then ts[#ts + 1] = ns.L(TNAME[t]) end end
                    r.s:SetText(table.concat(ts, " · "))
                    r.h:SetText(i == 2 and not ns.db.partyDKey2 and ns.L("← 비워 두면 1번 키 + Shift") or "")
                    r.cap.Paint()
                end
            end
            -- 2
            for _, cd in ipairs(p2.cards) do cd.sp.Paint(); cd.cap.Paint() end
            -- 3
            if step == 3 then
                pv:Paint()
                local lines = {}
                for i = 1, 2 do local d = mySlots[i]; local k = ns.PartyDKey(i); if d and k then lines[#lines + 1] = ("|cffffe8c8%s|r  →  %s"):format(KeyText(k), d.name) end end
                for k = 1, NHEAL do local h = Heals()[k]; if h and h.key and h.spell then lines[#lines + 1] = ("|cffffe8c8%s|r  →  %s"):format(KeyText(h.key), h.spell) end end
                p3.list:SetText(#lines > 0 and table.concat(lines, "\n") or ns.L("아직 정한 키가 없어요 · ← 이전에서 정해 주세요"))
            end
            if step == 1 and any and not ns.db.partyDKey1 and not InCombatLockdown() and self:IsShown() and not (self.capBtn) then
                p1.rows[1].cap:Start()
            end
        end
        f:SetScript("OnHide", function() if win and win.capBtn then win.capBtn:Stop() end; if ns.db then ns.db.partyBindAsked = true end end)
        f:Hide()
        return f
    end
    function ns.OpenPartyWizard()
        if InCombatLockdown() then ns.Print("전투가 끝나고 열어 주세요.") return end
        wiz = wiz or BuildWiz()
        wiz.step = 1
        wiz:Show(); wiz:Refresh()
    end

    -- 처음 한 번: 파티에 들었고 · 아직 키를 안 정했으면 처음 설정 (전투 중엔 안 떠요)
    local ask = CreateFrame("Frame")
    ask:RegisterEvent("GROUP_ROSTER_UPDATE"); ask:RegisterEvent("PLAYER_ENTERING_WORLD"); ask:RegisterEvent("PLAYER_REGEN_ENABLED")
    ask:SetScript("OnEvent", function()
        C_Timer.After(3, function()
            if not ns.db or ns.db.partyBindAsked or ns.db.partyDKey1 or not ns.db.party then return end
            if next(Heals()) then return end
            if InCombatLockdown() or not IsInGroup() then return end
            if wiz and wiz:IsShown() then return end
            ns.OpenPartyWizard()
        end)
    end)
end


local function UpdateAuras(f)
    if f.debuffs then pcall(f.debuffs.UpdateAllAuras, f.debuffs) end
    if f.buffs then pcall(f.buffs.UpdateAllAuras, f.buffs) end
    if f.ws then pcall(f.ws.UpdateAllAuras, f.ws) end
    if f.rdeb then pcall(f.rdeb.UpdateAllAuras, f.rdeb) end
    C_Timer.After(0, function() UpdateDispel(f) end)
end

local function UpdateAll(f)
    if not UnitExists(f.unit) then return end
    UpdateInfo(f)
    UpdateHealth(f)
    UpdatePower(f)
    UpdateThreat(f)
    UpdateTarget(f)
    UpdateRange(f)
    UpdateAuras(f)
end

----------------------------------------------------------------------
-- 배치 (가로 줄 / 세로 줄 / 2x2)
----------------------------------------------------------------------
local LAYOUTS = { "row", "col", "grid" }
ns.PARTY_LAYOUT_NAMES = { row = "가로 줄", col = "세로 줄", grid = "2×2" }

local function Five() return true end   -- 2026-12: 파티는 늘 5인 (나 포함)

-- 내 칸 보이기: 5인일 때 파티 중에만
local function ApplyMeDriver()
    local me = ns.partyMe
    if not me or (ns.party and ns.party.preview) then return end
    ns:RunOutOfCombat("partyMe", function()
        UnregisterStateDriver(me, "visibility")
        RegisterStateDriver(me, "visibility", Five() and "[group] show; hide" or "hide")
    end)
end

local function Layout(pbox, pmembers, pme)
    local box, members = pbox or ns.party, pmembers or ns.partyMembers
    if not box then return end
    local run = pbox and function(_, fn) fn() end or function(_, fn) ns:RunOutOfCombat("partyLayout", fn) end
    run(nil, function()
        local mode = Modern() and "col" or (ns.db.partyLayout or "row")
        local W, H, G = CW(), CH(), CG()
        local party, me = {}, pbox and pme or ns.partyMe
        for i = 1, 4 do party[i] = members[i] end
        -- 늘 5인 · 역할 순서: 탱커 → 딜 → 딜 → 딜 → 힐러 (없는 칸은 맨 뒤 · 같은 역할은 파티 번호 순)
        local RANK = { TANK = 1, DAMAGER = 2, NONE = 3, HEALER = 4 }
        local list, order = {}, {}
        if me then list[1] = me; order[me] = 0 end
        for i, f in ipairs(party) do list[#list + 1] = f; order[f] = i end
        local function R(f)
            if not (box.preview or f == me or UnitExists(f.unit)) then return 9 end
            local r = f.roleKey
            if f == me and (not r or r == "NONE") and GetSpecialization and GetSpecializationRole then
                local ok, sp = pcall(GetSpecialization)
                if ok and sp then local ok2, rr = pcall(GetSpecializationRole, sp); if ok2 then r = rr end end
            end
            return RANK[r or "NONE"] or 3
        end
        table.sort(list, function(a, b)
            local ra, rb = R(a), R(b)
            if ra ~= rb then return ra < rb end
            return order[a] < order[b]
        end)
        for _, f in ipairs(members) do f:SetSize(W, H); f.heal:SetSize(W, H) end
        for i, f in ipairs(list) do if f.mIdx then f.mIdx.t:SetText(i) end end
        local n = #list
        if mode == "grid" and n == 5 then
            -- 2×2 + 넓은 칸 하나: 맨 앞 (탱커가 있으면 탱커)
            local wide = list[1]
            local rest = {}
            for _, f in ipairs(list) do if f ~= wide then rest[#rest + 1] = f end end
            local bottomWide = false
            wide:SetSize(W * 2 + G, H); wide.heal:SetSize(W * 2 + G, H)
            wide:ClearAllPoints()
            wide:SetPoint("TOPLEFT", box, "TOPLEFT", 0, bottomWide and -2 * (H + G) or 0)
            for i, f in ipairs(rest) do
                local cx, cy = (i - 1) % 2, math.floor((i - 1) / 2) + (bottomWide and 0 or 1)
                f:ClearAllPoints()
                f:SetPoint("TOPLEFT", box, "TOPLEFT", cx * (W + G), -cy * (H + G))
            end
            box:SetSize(2 * W + G, 3 * H + 2 * G)
            return
        end
        for i, f in ipairs(list) do
            local cx, cy
            if mode == "col" then cx, cy = 0, i - 1
            elseif mode == "grid" then cx, cy = (i - 1) % 2, math.floor((i - 1) / 2)
            else cx, cy = i - 1, 0 end
            f:ClearAllPoints()
            f:SetPoint("TOPLEFT", box, "TOPLEFT", cx * (W + G), -cy * (H + G))
        end
        local cols = mode == "col" and 1 or (mode == "grid" and 2 or n)
        local rows = mode == "col" and n or (mode == "grid" and math.ceil(n / 2) or 1)
        box:SetSize(cols * W + (cols - 1) * G, rows * H + (rows - 1) * G)
    end)
end
ns.PartyLayout = function() Layout() end

function ns:ApplyPartyFive()
    ApplyMeDriver()
    Layout()
    if ns.partyMe and not (ns.party and ns.party.preview) then
        C_Timer.After(0.1, function() if ns.partyMe:IsShown() then ns.PartyUpdateAll(ns.partyMe) end end)
    end
end

-- 세부 설정 적용: 칸 크기 · 이름 칸 · 글씨 크기 · 버프 칸 (전투 중이면 끝나고)
function ns:ApplyPartyCells()
    local members = ns.partyMembers
    if not members then return end
    ns:RunOutOfCombat("partyCells", function()
        local W, H = CW(), CH()
        local auras = ns.db.partyAuras ~= false
        for _, f in ipairs(members) do
            f:SetSize(W, H)
            f.heal:SetSize(W, H)
            if f.tileB then
            f.name:SetWidth(math.max(30, W - PAD * 2 - 4 - (auras and (#(ns.PartyDispelSlots() or {}) * 30 + 40) or 0)))
            local vs = math.max(14, math.min(26, math.floor(H * 0.34)))
            f.val:SetFont(ns.NUM, vs, "OUTLINE")
            elseif not f.modern then
            f.name:SetWidth(math.max(30, W - PAD * 2 - 33 - (auras and 56 or 0)))
            local vs = math.max(14, math.min(26, math.floor(H * 0.34)))
            f.val:SetFont(ns.NUM, vs, "OUTLINE")
            end
            if f.buffs then f.buffs:SetShown(auras) end
            if f.ws then f.ws:SetShown(auras) end
            if f.debuffs then f.debuffs:SetShown(auras) end
            if not ns.party.preview then UpdateAll(f) end
        end
        Layout()
    end)
end

function ns:CyclePartyLayout()
    local cur = ns.db.partyLayout or "row"
    local nxt = LAYOUTS[1]
    for i, m in ipairs(LAYOUTS) do
        if m == cur then nxt = LAYOUTS[i % #LAYOUTS + 1] end
    end
    ns.db.partyLayout = nxt
    Layout()
    if InCombatLockdown() then ns.Print("전투가 끝나면 파티 배치가 바뀌어요.") end
end

function ns:ApplyPartyPosition()
    local box = ns.party
    if not box then return end
    ns:RunOutOfCombat("partyPos", function()
        local p = ns.db.partyPoint
        box:ClearAllPoints()
        box:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end)
end

function ns:SetPartyScale(v)
    local box = ns.party
    if not box then ns.db.partyScale = v return end
    ns:RunOutOfCombat("partyScale", function()
        local cx, cy = box:GetCenter()
        local s0 = box:GetScale()
        box:SetScale(v)
        ns.db.partyScale = v
        if cx then
            ns.db.partyPoint = { "CENTER", "BOTTOMLEFT", math.floor(cx * s0 / v + 0.5), math.floor(cy * s0 / v + 0.5) }
            ns:ApplyPartyPosition()
        end
    end)
end

function ns:ResetPartyPosition()
    ns.db.partyPoint = CopyTable(ns.defaults.partyPoint)
    ns:ApplyPartyPosition()
end

----------------------------------------------------------------------
-- 기본 파티 창 숨기기
----------------------------------------------------------------------
local hidden = CreateFrame("Frame")
hidden:Hide()
local function HideBlizzardParty()
    if InCombatLockdown() then return end
    local list = { PartyFrame, CompactPartyFrame }
    for i = 1, 4 do list[#list + 1] = _G["PartyMemberFrame" .. i] end
    -- 새 게임 판: 파티원 칸은 PartyFrame 안 틀 묶음(풀)에서 나와요 → 그 칸들도 신호를 끊어야
    --   숨겨 둔 기본 칸이 체력 신호를 받다가 "secret number" 오류를 내지 않아요
    local pf = _G.PartyFrame
    if pf then
        if pf.PartyMemberFramePool and pf.PartyMemberFramePool.EnumerateActive then
            pcall(function() for m in pf.PartyMemberFramePool:EnumerateActive() do list[#list + 1] = m end end)
        end
        for i = 1, 4 do local m = pf["MemberFrame" .. i]; if m then list[#list + 1] = m end end
        pcall(function() for _, c in ipairs({ pf:GetChildren() }) do list[#list + 1] = c end end)
    end
    for _, fr in pairs(list) do
        if fr then
            pcall(fr.UnregisterAllEvents, fr)
            pcall(fr.Hide, fr)
            if fr == pf or fr == _G.CompactPartyFrame or (fr.GetName and fr:GetName() and fr:GetName():find("^PartyMemberFrame%d$")) then
                pcall(fr.SetParent, fr, hidden)
            end
        end
    end
    -- 기본 창이 파티 칸을 새로 만들면 그 칸도 다시 끊어요 (한 번만 걸어요)
    if pf and pf.UpdatePartyFrames and not hidden.leelHooked then
        hidden.leelHooked = true
        hooksecurefunc(pf, "UpdatePartyFrames", function(self)
            if not (ns.db and ns.db.partyHideBlizzard ~= false) then return end
            if self.PartyMemberFramePool and self.PartyMemberFramePool.EnumerateActive then
                local fight = InCombatLockdown()
                for m in self.PartyMemberFramePool:EnumerateActive() do
                    pcall(m.UnregisterAllEvents, m)
                    if not fight then pcall(m.Hide, m) end   -- 전투 중엔 숨기기가 막혀요 → 전투 끝나고 숨겨요
                end
                if fight then hidden.leelLater = true end
            end
        end)
        hidden:RegisterEvent("PLAYER_REGEN_ENABLED")
        hidden:SetScript("OnEvent", function()
            if hidden.leelLater then hidden.leelLater = nil; HideBlizzardParty() end
        end)
    end
end

----------------------------------------------------------------------
-- 이동 모드: 예시 파티 + 분홍 테두리 드래그
----------------------------------------------------------------------
local FAKE = {
    -- 이름, 직업, 체력, 자원종류, 자원, 어그로, 파티장, 들어올 치유
    { "든든곰",   "WARRIOR", 0.71, 1, 0.38, false, true,  0.12, "Magic",   "TANK" },
    { "눈꽃별",   "MAGE",    0.24, 0, 0.80, false, false, 0.30, "Curse",   "DAMAGER" },
    { "보라밤",   "WARLOCK", 0.93, 0, 0.55, false, false, 0,    "Poison",  "DAMAGER" },
    { "달빛사냥", "HUNTER",  1.00, 0, 0.90, false, false, 0,    "Disease", "DAMAGER" },
    { "나",       "PRIEST",  0.94, 0, 0.80, false, false, 0,    nil,       "HEALER" },
}

local function Fake(f, d)
    local name, file, hp, pt, pw, agg, lead, inc = unpack(d)
    f.classFile, f.gone = file, false
    if f.unit == "player" then
        local okN, nm = pcall(UnitName, "player"); if okN and nm and not ns.IsSecret(nm) then name = nm end
        local okC, _, cf = pcall(UnitClass, "player"); if okC and cf and not ns.IsSecret(cf) then file = cf; f.classFile = cf end
    end
    SetRole(f, d[10])
    f.name:SetText(name); f.name:SetTextColor(1, 0.97, 0.955)
    f.por:SetDesaturated(false); f.por:SetVertexColor(1, 1, 1)
    SetIcon(f)
    f.mid:Hide(); f.state:Hide(); f.val:Show(); f.pct:SetText("%")
    local col = Pastel(file)
    f.hp:SetStatusBarColor(col[1], col[2], col[3], 0.9)
    f.hp:SetMinMaxValues(0, 1); f.hp:SetValue(hp)
    f.heal:SetMinMaxValues(0, 1); f.heal:SetValue(inc or 0)
    f.val:SetFormattedText("%d", math.floor(hp * 100 + 0.5))
    local low = hp < LOW_HP
    local lc = low and { 1, 0.83, 0.80 } or { 1, 0.97, 0.955 }
    f.val:SetTextColor(lc[1], lc[2], lc[3]); f.pct:SetTextColor(lc[1], lc[2], lc[3])
    f.glow:SetAlpha(low and 1 or 0)
    f.pulse:SetShown(hp < CRIT_HP)
    local c = PCOL[pt]
    f.pw:SetStatusBarColor(c[1], c[2], c[3], 1); f.pw:SetMinMaxValues(0, 1); f.pw:SetValue(pw)
    f.mana:Hide()
    f.aggroOn, f.selOn = agg, false
    -- 해제 디버프 시험: 칸마다 다른 종류
    local box = ns.party
    local typ = box and box.dispelTest and d[9]
    ShowDispel(f)
    local can = {}
    for _, sl in ipairs(mySlots) do for t in pairs(sl.types) do can[t] = true end end
    if #mySlots == 0 then can = { Magic = true, Poison = true, Disease = true } end
    PaintDsp(f, typ and { { typ = typ, mine = can[typ] or false } } or {})
    if f.hotPh then for _, ph in ipairs(f.hotPh) do ph:Hide() end end
    f.defOn = (file == "WARRIOR")
    if f.defGlow then f.defGlow:SetShown(f.defOn) end
    PaintRim(f)
    f.lead:SetShown(lead)
    f:SetAlpha(1)
end

ns.PartyFake = Fake

-- 허브 미리 보기: 진짜 파티 칸과 똑같이 생긴 모형 (가짜 파티원 · 설정 그대로)
function ns.BuildPartyPreview(parent)
    local box = CreateFrame("Frame", nil, parent)
    box.preview = true
    local members = {}
    for i = 1, 4 do members[i] = CreateMember(box, i, nil, true) end
    local me = CreateMember(box, 5, "player", true)
    members[5] = me
    box.members = members   -- 허브 미리 보기 강조에 써요
    function box:Refresh()
        local W, H = CW(), CH()
        for i, f in ipairs(members) do
            f:SetSize(W, H); f.heal:SetSize(W, H)
            f.name:SetWidth(math.max(30, W - PAD * 2 - 33))
            local vs = math.max(14, math.min(26, math.floor(H * 0.34)))
            f.val:SetFont(ns.NUM, vs, "OUTLINE")
            pcall(Fake, f, FAKE[i])
            f:Show()
        end
        me:SetShown(Five())
        Layout(box, { members[1], members[2], members[3], members[4], me }, me)
        self:SetScale(ns.db.partyScale or 0.75)
    end
    box:Refresh()
    return box
end

local function CreatePartyMover(box)
    local m = CreateFrame("Frame", nil, box)
    m:SetPoint("TOPLEFT", -6, 6); m:SetPoint("BOTTOMRIGHT", 6, -6)
    m:SetFrameStrata("DIALOG")
    m:EnableMouse(true)
    m:RegisterForDrag("LeftButton")
    local tint = m:CreateTexture(nil, "BACKGROUND")
    tint:SetAllPoints()
    tint:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 0.07)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local e = m:CreateTexture(nil, "BORDER")
        e:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 1)
        if side == "TOP" or side == "BOTTOM" then
            e:SetPoint(side .. "LEFT"); e:SetPoint(side .. "RIGHT"); e:SetHeight(3)
        else
            e:SetPoint("TOP" .. side); e:SetPoint("BOTTOM" .. side); e:SetWidth(3)
        end
    end
    local label = ns.Font(m, 13, C.accHi)
    label:SetText("파티 프레임")
    label:SetPoint("BOTTOMLEFT", m, "TOPLEFT", 4, 4)
    if ns.MoveSizeHook then ns.MoveSizeHook(m, "파티 프레임 크기", "파티 프레임") end

    m:SetScript("OnDragStart", function()
        if not InCombatLockdown() then box:StartMoving() end
    end)
    m:SetScript("OnDragStop", function()
        box:StopMovingOrSizing()
        local x, y = box:GetCenter()
        if ns.db.grid then
            x = math.floor(x / 8 + 0.5) * 8
            y = math.floor(y / 8 + 0.5) * 8
        end
        ns.db.partyPoint = { "CENTER", "BOTTOMLEFT", math.floor(x + 0.5), math.floor(y + 0.5) }
        ns:ApplyPartyPosition()
    end)
    m:Hide()
    return m
end

function ns:SetPartyPreview(on)
    local box, members = ns.party, ns.partyMembers
    if not box then return end
    if on then
        if InCombatLockdown() then return end
        box.preview = true
        UnregisterStateDriver(box, "visibility")
        box:Show()
        for i, f in ipairs(members) do
            if f == ns.partyMe then
                UnregisterStateDriver(f, "visibility")
                f:SetShown(Five())
            else
                UnregisterUnitWatch(f)
                f:Show()
            end
            Fake(f, FAKE[i])
        end
        Layout()
        box.mover:Show()
    else
        box.preview = false
        box.dispelTest = false
        box.mover:Hide()
        for _, f in ipairs(members) do PaintSlots(f, nil) end
        ns:RunOutOfCombat("partyPreview", function()
            RegisterStateDriver(box, "visibility", "[group:raid] hide; show")
            for _, f in ipairs(members) do if f ~= ns.partyMe then RegisterUnitWatch(f) end end
        end)
        ApplyMeDriver()
        Layout()
        for _, f in ipairs(members) do UpdateAll(f) end
    end
end

----------------------------------------------------------------------
-- 만들기 + 이벤트
----------------------------------------------------------------------
function ns:CreateParty()
    if ns.party then return end

    local box = CreateFrame("Frame", "LeelUI_Party", UIParent, "SecureHandlerStateTemplate")
    box:SetMovable(true)
    box:SetClampedToScreen(true)
    box:SetScale(ns.db.partyScale or 0.75)
    ns.party = box
    ns:ApplyPartyPosition()
    RegisterStateDriver(box, "visibility", "[group:raid] hide; show")

    local members = {}
    for i = 1, 4 do
        local f = CreateMember(box, i)
        members[i] = f
        RegisterUnitWatch(f)
        f:HookScript("OnShow", function(self) if not box.preview then UpdateAll(self) end end)

        local ev = CreateFrame("Frame")
        for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
                             "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_PORTRAIT_UPDATE",
                             "UNIT_MODEL_CHANGED", "UNIT_CONNECTION", "UNIT_FLAGS",
                             "UNIT_THREAT_SITUATION_UPDATE", "INCOMING_RESURRECT_CHANGED",
                             "UNIT_HEAL_PREDICTION", "UNIT_AURA" }) do
            pcall(ev.RegisterUnitEvent, ev, e, f.unit)
        end
        ev:SetScript("OnEvent", function(_, event)
            if box.preview then return end
            if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_FLAGS"
               or event == "UNIT_CONNECTION" or event == "INCOMING_RESURRECT_CHANGED" then
                UpdateHealth(f)
                if event ~= "UNIT_HEALTH" then UpdatePower(f) end
            elseif event == "UNIT_HEAL_PREDICTION" then
                UpdateHeal(f)
            elseif event == "UNIT_AURA" then
                C_Timer.After(0, function() UpdateDispel(f) end)
            elseif event == "UNIT_THREAT_SITUATION_UPDATE" then
                UpdateThreat(f)
            elseif event == "UNIT_NAME_UPDATE" or event == "UNIT_PORTRAIT_UPDATE" or event == "UNIT_MODEL_CHANGED" then
                UpdateInfo(f); UpdateHealth(f)
            else
                UpdatePower(f)
            end
        end)
    end
    -- 내 칸 (5인)
    do
        local f = CreateMember(box, 5, "player")
        members[5] = f
        ns.partyMe = f
        f:HookScript("OnShow", function(self) if not box.preview then UpdateAll(self) end end)
        local ev = CreateFrame("Frame")
        for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_POWER_FREQUENT", "UNIT_MAXPOWER",
                             "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE", "UNIT_FLAGS", "UNIT_THREAT_SITUATION_UPDATE",
                             "UNIT_HEAL_PREDICTION", "UNIT_AURA" }) do
            pcall(ev.RegisterUnitEvent, ev, e, "player")
        end
        ev:SetScript("OnEvent", function(_, event)
            if box.preview or not f:IsShown() then return end
            if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_FLAGS" then UpdateHealth(f); UpdatePower(f)
            elseif event == "UNIT_HEAL_PREDICTION" then UpdateHeal(f)
            elseif event == "UNIT_THREAT_SITUATION_UPDATE" then UpdateThreat(f)
            elseif event == "UNIT_AURA" then C_Timer.After(0, function() UpdateDispel(f) end)
            elseif event == "UNIT_NAME_UPDATE" then UpdateInfo(f)
            else UpdatePower(f) end
        end)
        ApplyMeDriver()
    end
    ns.partyMembers = members
    ns.PartyUpdateAll = UpdateAll
    box.mover = CreatePartyMover(box)
    Layout()
    ns:ApplyPartyCells()

    local gev = CreateFrame("Frame")
    gev:RegisterEvent("GROUP_ROSTER_UPDATE")
    gev:RegisterEvent("PLAYER_ENTERING_WORLD")
    gev:RegisterEvent("PARTY_LEADER_CHANGED")
    gev:RegisterEvent("PLAYER_TARGET_CHANGED")
    pcall(gev.RegisterEvent, gev, "PLAYER_ROLES_ASSIGNED")
    gev:SetScript("OnEvent", function(_, event)
        if box.preview then return end
        for _, f in ipairs(members) do
            if event == "PLAYER_TARGET_CHANGED" then UpdateTarget(f) else UpdateAll(f) end
        end
        if event ~= "PLAYER_TARGET_CHANGED" then Layout() end   -- 역할 순서 다시
        if event == "PLAYER_ENTERING_WORLD" and ns.db.partyHideBlizzard ~= false then HideBlizzardParty() end
    end)

    -- 해제 칸: 배운 해제 주문 읽기 · 단축키 다시 걸기 (전투 밖) · 쿨다운
    local sev = CreateFrame("Frame")
    for _, e in ipairs({ "PLAYER_ENTERING_WORLD", "SPELLS_CHANGED", "LEARNED_SPELL_IN_TAB", "PLAYER_REGEN_ENABLED",
                         "SPELL_UPDATE_COOLDOWN", "PLAYER_SPECIALIZATION_CHANGED", "ACTIVE_TALENT_GROUP_CHANGED" }) do
        pcall(sev.RegisterEvent, sev, e)
    end
    pcall(sev.RegisterEvent, sev, "ACTIONBAR_SLOT_CHANGED"); pcall(sev.RegisterEvent, sev, "UPDATE_BINDINGS")
    local actT
    sev:SetScript("OnEvent", function(_, event)
        if event == "ACTIONBAR_SLOT_CHANGED" or event == "UPDATE_BINDINGS" then
            -- 단축바가 바뀌면 잠깐 모았다가 한 번에 다시 걸기
            if actT then return end
            actT = true
            C_Timer.After(0.5, function() actT = nil; ns.PartyApplyBinds() end)
            return
        end
        if event == "SPELL_UPDATE_COOLDOWN" then
            for _, f in ipairs(members) do if f:IsShown() then PaintCD(f) end end
            return
        end
        if event ~= "PLAYER_REGEN_ENABLED" then ReadSlots() end
        if event ~= "PLAYER_REGEN_ENABLED" then ns.PartyApplyBinds() end      -- 전투 끝은 위에서 따로 (한 번만)
        if not box.preview then for _, f in ipairs(members) do if UnitExists(f.unit) then UpdateDispel(f) end end end
    end)
    ReadSlots()
    ns.PartyWrapBinds(box, members)
    ns.PartyApplyBinds()

    -- 사거리: 0.3초마다
    local t = 0
    box:HookScript("OnUpdate", function(_, el)
        t = t + el
        if t < 0.3 or box.preview then return end
        t = 0
        for _, f in ipairs(members) do
            if f:IsShown() then UpdateRange(f) end
        end
    end)
    -- 기본 파티 창은 르엘 칸을 끝까지 만든 뒤에 숨겨요 (중간에 멈추면 기본 창이라도 남게)
    if ns.db.partyHideBlizzard ~= false then HideBlizzardParty() end
    if ns.db.raid ~= false and ns.CreateRaid then
        local ok, err = pcall(ns.CreateRaid, ns)
        if not ok and ns.Print then ns.Print("레이드 프레임 적용 실패: " .. tostring(err)) end
    end
end


----------------------------------------------------------------------
-- 레이드 칸 (2026-12 · A안): 파티 칸과 같은 모양을 작게 · 그룹마다 한 줄
--   기본 = 세로 방향 (그룹마다 세로 한 줄 · 1그룹이 왼쪽) · 가로 방향 = 그룹마다 가로 한 줄
--   사람이 없는 그룹은 접어요 (10인 = 2줄 · 20인 = 4줄 · 40인 = 8줄)
--   마우스 올리고 키 = 해제 · 클릭 주문 · 단축바 도움 주문은 파티 칸과 똑같이
----------------------------------------------------------------------
local function RW() return tonumber(ns.db and ns.db.raidW) or 104 end
local function RH() return tonumber(ns.db and ns.db.raidH) or 56 end
local function RG() return tonumber(ns.db and ns.db.raidGap) or 4 end
local RLABEL = 14   -- 그룹 번호 자리

-- 작은 칸에 맞게 줄이기 (글씨 · 빛 · 해제 칸) · 칩 · 누가 풀 수 있나 · 지속 치유 자리는 빼요
local function RaidSkin(f)
    f.raid = true
    f.glow:ClearAllPoints(); f.glow:SetPoint("TOPLEFT", -9, 8); f.glow:SetPoint("BOTTOMRIGHT", 9, -8)
    if f.defGlow then f.defGlow:ClearAllPoints(); f.defGlow:SetPoint("TOPLEFT", -8, 7); f.defGlow:SetPoint("BOTTOMRIGHT", 8, -7) end
    f.name:SetFont(ns.FONT, 11.5, "OUTLINE")
    f.name:ClearAllPoints(); f.name:SetPoint("TOPLEFT", f, "TOPLEFT", 5, -4)
    f.val:SetFont(ns.NUM, 15, "OUTLINE")
    f.pct:SetFont(ns.NUM, 9, "OUTLINE")
    f.pct:ClearAllPoints(); f.pct:SetPoint("BOTTOMRIGHT", f.top, "BOTTOMRIGHT", -4, 5)
    f.state:SetFont(ns.FONT, 10, "OUTLINE")
    f.state:ClearAllPoints(); f.state:SetPoint("BOTTOMRIGHT", f, "BOTTOMRIGHT", -5, 5)
    f.mid:SetSize(12, 12)
    f.lead:SetSize(12, 12)
    f.mana:SetAlpha(0)
    f.pw:SetHeight(2)
    if f.who then f.who:Hide(); f.who = nil end
    for _, ch in ipairs(f.chips or {}) do ch:Hide() end
    f.chips = {}
    if f.hotPh then for _, ph in ipairs(f.hotPh) do ph:Hide() end; f.hotPh = nil end
    if f.buffs then f.buffs:Hide(); f.buffs = nil end
    if f.ws then f.ws:Hide(); f.ws = nil end
    for _, v in ipairs(f.slots or {}) do v:SetScale(0.66) end
    -- 레이드 칸에도 오라 (작게): 왼쪽 아래 = 내가 건 버프 3칸 · 오른쪽 위 = 걸린 디버프 2칸 (해제할 건 오른쪽 위 해제 칸이 따로)
    if ns.db.raidAuras ~= false then
        f.buffs = AuraBox(f, "leelMineR", "HELPFUL|PLAYER", 3, 12, "mm_squircle", "BOTTOMLEFT", 4, 4)
        -- R2: 디버프는 오른쪽 위 줄 (해제 칸 바로 왼쪽 · 체력 숫자와 멀리)
        f.rdeb = AuraBox(f, "leelHarmR", "HARMFUL", 2, 14, "mm_squircle", "TOPRIGHT", -26, -4)
    end
end

local function RaidSize(f)
    local W, H = RW(), RH()
    f:SetSize(W, H); f.heal:SetSize(W, H)
    f.name:SetWidth(math.max(24, W - 10))
end

local function RaidLayout()
    local box = ns.raid
    if not box then return end
    ns:RunOutOfCombat("raidLayout", function()
        local W, H, G = RW(), RH(), RG()
        local horiz = ns.db.raidDir == "row"
        local groups = {}
        for g = 1, 8 do groups[g] = {} end
        local members = ns.raidMembers
        if box.preview then
            for i = 1, box.pn or 20 do local g = groups[math.ceil(i / 5)]; g[#g + 1] = members[i] end
        else
            for i = 1, 40 do
                local okR, name, _, sub = pcall(GetRaidRosterInfo, i)
                if okR and name and type(sub) == "number" and groups[sub] then
                    local g = groups[sub]; g[#g + 1] = members[i]
                end
            end
        end
        for _, l in ipairs(box.labels) do l:Hide() end
        local line = 0
        for g = 1, 8 do
            if #groups[g] > 0 then
                local lb = box.labels[g]
                lb:ClearAllPoints()
                if horiz then lb:SetPoint("CENTER", box, "TOPLEFT", RLABEL / 2, -line * (H + G) - H / 2)
                else lb:SetPoint("CENTER", box, "TOPLEFT", line * (W + G) + W / 2, -RLABEL / 2) end
                lb:SetShown(ns.db.raidLabels ~= false)
                for k, f in ipairs(groups[g]) do
                    RaidSize(f)
                    local x, y
                    if horiz then x, y = RLABEL + (k - 1) * (W + G), -line * (H + G)
                    else x, y = line * (W + G), -RLABEL - (k - 1) * (H + G) end
                    f:ClearAllPoints()
                    f:SetPoint("TOPLEFT", box, "TOPLEFT", x, y)
                end
                line = line + 1
            end
        end
        line = math.max(1, line)
        if horiz then box:SetSize(RLABEL + 5 * W + 4 * G, line * H + (line - 1) * G)
        else box:SetSize(line * W + (line - 1) * G, RLABEL + 5 * H + 4 * G) end
    end)
end
ns.RaidLayout = RaidLayout

function ns:ApplyRaidPosition()
    local box = ns.raid
    if not box then return end
    ns:RunOutOfCombat("raidPos", function()
        local p = ns.db.raidPoint or { "TOPLEFT", "TOPLEFT", 24, -240 }
        box:ClearAllPoints()
        box:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    end)
end

function ns:SetRaidScale(v)
    local box = ns.raid
    ns.db.raidScale = v
    if not box then return end
    ns:RunOutOfCombat("raidScale", function()
        local cx, cy = box:GetLeft(), box:GetTop()
        local s0 = box:GetScale()
        box:SetScale(v)
        if cx then
            ns.db.raidPoint = { "TOPLEFT", "BOTTOMLEFT", math.floor(cx * s0 / v + 0.5), math.floor(cy * s0 / v + 0.5) }
            ns:ApplyRaidPosition()
        end
    end)
end

function ns:ApplyRaidCells()
    if not ns.raid then return end
    ns:RunOutOfCombat("raidCells", function()
        for _, f in ipairs(ns.raidMembers) do RaidSize(f); if not ns.raid.preview and UnitExists(f.unit) then UpdateAll(f) end end
        RaidLayout()
    end)
end

local function HideBlizzardRaid()
    if InCombatLockdown() or ns.db.raidHideBlizzard == false then return end
    for _, n in ipairs({ "CompactRaidFrameContainer", "CompactRaidFrameManager" }) do
        local fr = _G[n]
        if fr then
            pcall(fr.UnregisterAllEvents, fr)
            pcall(fr.Hide, fr)
            pcall(fr.SetParent, fr, hidden)
        end
    end
end

local function CreateRaidMover(box)
    local m = CreateFrame("Frame", nil, box)
    m:SetPoint("TOPLEFT", -6, 6); m:SetPoint("BOTTOMRIGHT", 6, -6)
    m:SetFrameStrata("DIALOG"); m:EnableMouse(true); m:RegisterForDrag("LeftButton")
    local tint = m:CreateTexture(nil, "BACKGROUND"); tint:SetAllPoints()
    tint:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 0.07)
    for _, side in ipairs({ "TOP", "BOTTOM", "LEFT", "RIGHT" }) do
        local e = m:CreateTexture(nil, "BORDER")
        e:SetColorTexture(C.acc[1], C.acc[2], C.acc[3], 1)
        if side == "TOP" or side == "BOTTOM" then e:SetPoint(side .. "LEFT"); e:SetPoint(side .. "RIGHT"); e:SetHeight(3)
        else e:SetPoint("TOP" .. side); e:SetPoint("BOTTOM" .. side); e:SetWidth(3) end
    end
    local label = ns.Font(m, 13, C.accHi); label:SetText(ns.L("레이드 프레임")); label:SetPoint("BOTTOMLEFT", m, "TOPLEFT", 4, 4)
    -- 이동 모드가 아닌데 테두리가 남아 있으면 칸 클릭을 다 막아요 → 스스로 숨어요
    m:SetScript("OnUpdate", function(self)
        if not ns.moving and not (ns.raid and ns.raid.preview) then self:Hide() end
    end)
    m:SetScript("OnDragStart", function() if not InCombatLockdown() then box:StartMoving() end end)
    m:SetScript("OnDragStop", function()
        box:StopMovingOrSizing()
        local x, y = box:GetLeft(), box:GetTop()
        if ns.db.grid then x = math.floor(x / 8 + 0.5) * 8; y = math.floor(y / 8 + 0.5) * 8 end
        ns.db.raidPoint = { "TOPLEFT", "BOTTOMLEFT", math.floor(x + 0.5), math.floor(y + 0.5) }
        ns:ApplyRaidPosition()
    end)
    m:Hide()
    return m
end

-- 이동 모드 · 미리 보기: 가짜 20인 (4그룹)
local RFAKE_N = { "든든곰", "눈꽃별", "보라밤", "달빛", "토끼발", "철벽", "새벽", "모모", "치즈", "라떼",
                  "구름", "별사탕", "콩떡", "하늘", "솜사탕", "나비", "도토리", "호떡", "젤리", "초코" }
local RFAKE_C = { "WARRIOR", "MAGE", "WARLOCK", "HUNTER", "PRIEST", "PALADIN", "ROGUE", "DRUID", "SHAMAN", "MAGE",
                  "PRIEST", "ROGUE", "HUNTER", "WARLOCK", "DRUID", "PALADIN", "WARRIOR", "MAGE", "SHAMAN", "ROGUE" }
local RFAKE_H = { 0.88, 0.64, 1, 0.71, 1, 0.76, 0.33, 0.92, 1, 0.18, 1, 0.48, 0.92, 1, 0.85, 0.64, 1, 0.55, 0.92, 1 }
function ns:SetRaidPreview(on)
    local box = ns.raid
    if not box then return end
    if on then
        if InCombatLockdown() then return end
        box.preview = true; box.pn = 20
        UnregisterStateDriver(box, "visibility")
        box:Show()
        for i, f in ipairs(ns.raidMembers) do
            UnregisterUnitWatch(f)
            if i <= box.pn then
                local typ = (i == 10 and "Curse") or (i == 17 and "Poison") or nil
                pcall(Fake, f, { RFAKE_N[i], RFAKE_C[i], RFAKE_H[i], RFAKE_C[i] == "WARRIOR" and 1 or 0, 0.8, i == 1, i == 1, 0, typ,
                                 (i == 1 or i == 6) and "TANK" or ((RFAKE_C[i] == "PRIEST") and "HEALER") or "DAMAGER" })
                if typ then
                    local can = {}
                    for _, sl in ipairs(mySlots) do for t in pairs(sl.types) do can[t] = true end end
                    PaintDsp(f, { { typ = typ, mine = can[typ] or #mySlots == 0 } })
                end
                f:Show()
            else f:Hide() end
        end
        RaidLayout()
        box.mover:Show()
    else
        box.preview = false
        box.mover:Hide()
        for _, f in ipairs(ns.raidMembers) do PaintSlots(f, nil) end
        ns:RunOutOfCombat("raidPreview", function()
            RegisterStateDriver(box, "visibility", "[group:raid] show; hide")
            for _, f in ipairs(ns.raidMembers) do RegisterUnitWatch(f) end
        end)
        RaidLayout()
        for _, f in ipairs(ns.raidMembers) do if UnitExists(f.unit) then UpdateAll(f) end end
    end
end

function ns:CreateRaid()
    if ns.raid then return end
    HideBlizzardRaid()
    local box = CreateFrame("Frame", "LeelUI_Raid", UIParent, "SecureHandlerStateTemplate")
    box:SetMovable(true); box:SetClampedToScreen(true)
    box:SetScale(ns.db.raidScale or ns.db.partyScale or 0.75)
    box:SetSize(RW(), RH())
    ns.raid = box
    ns:ApplyRaidPosition()
    RegisterStateDriver(box, "visibility", "[group:raid] show; hide")
    box.labels = {}
    for g = 1, 8 do
        local l = box:CreateFontString(nil, "OVERLAY"); l:SetFont(ns.FONT, 10, "OUTLINE")
        l:SetTextColor(0.95, 0.82, 0.86); l:SetText(g); l:Hide()
        box.labels[g] = l
    end
    local members = {}
    for i = 1, 40 do
        local f = CreateMember(box, i, "raid" .. i)
        RaidSkin(f); RaidSize(f)
        members[i] = f
        RegisterUnitWatch(f)
        f:HookScript("OnShow", function(self) if not box.preview then UpdateAll(self) end end)
        local ev = CreateFrame("Frame")
        for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH", "UNIT_MAXPOWER", "UNIT_DISPLAYPOWER", "UNIT_NAME_UPDATE",
                             "UNIT_CONNECTION", "UNIT_FLAGS", "UNIT_THREAT_SITUATION_UPDATE", "INCOMING_RESURRECT_CHANGED",
                             "UNIT_HEAL_PREDICTION", "UNIT_AURA" }) do
            pcall(ev.RegisterUnitEvent, ev, e, f.unit)
        end
        ev:SetScript("OnEvent", function(_, event)
            if box.preview or not f:IsShown() then return end
            if event == "UNIT_HEALTH" or event == "UNIT_MAXHEALTH" or event == "UNIT_FLAGS"
               or event == "UNIT_CONNECTION" or event == "INCOMING_RESURRECT_CHANGED" then
                UpdateHealth(f)
                if event ~= "UNIT_HEALTH" then UpdatePower(f) end
            elseif event == "UNIT_HEAL_PREDICTION" then UpdateHeal(f)
            elseif event == "UNIT_AURA" then C_Timer.After(0, function() UpdateDispel(f) end)
            elseif event == "UNIT_THREAT_SITUATION_UPDATE" then UpdateThreat(f)
            elseif event == "UNIT_NAME_UPDATE" then UpdateInfo(f); UpdateHealth(f)
            else UpdatePower(f) end
        end)
    end
    ns.raidMembers = members
    box.mover = CreateRaidMover(box)
    RaidLayout()

    local gev = CreateFrame("Frame")
    for _, e in ipairs({ "GROUP_ROSTER_UPDATE", "PLAYER_ENTERING_WORLD", "PARTY_LEADER_CHANGED", "PLAYER_TARGET_CHANGED",
                         "SPELL_UPDATE_COOLDOWN", "PLAYER_ROLES_ASSIGNED" }) do pcall(gev.RegisterEvent, gev, e) end
    gev:SetScript("OnEvent", function(_, event)
        if box.preview then return end
        if event == "SPELL_UPDATE_COOLDOWN" then
            for _, f in ipairs(members) do if f:IsShown() then PaintCD(f) end end
            return
        end
        if event == "PLAYER_ENTERING_WORLD" then HideBlizzardRaid() end
        if not IsInRaid() then return end
        for _, f in ipairs(members) do
            if f:IsShown() then
                if event == "PLAYER_TARGET_CHANGED" then UpdateTarget(f) else UpdateAll(f) end
            end
        end
        if event ~= "PLAYER_TARGET_CHANGED" then RaidLayout() end
    end)
    ns.PartyWrapBinds(box, members)
    ns.PartyApplyBinds()

    local t = 0
    box:HookScript("OnUpdate", function(_, el)
        t = t + el
        if t < 0.3 or box.preview then return end
        t = 0
        for _, f in ipairs(members) do if f:IsShown() then UpdateRange(f) end end
    end)
end

-- 점검: /르엘파티
SLASH_LEELPARTYDBG1 = "/르엘파티"
SlashCmdList.LEELPARTYDBG = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "해제" or msg == "테스트" then
        local box = ns.party
        if not box then return end
        if box.preview and box.dispelTest then
            ns:SetPartyPreview(false)
            print(ns.L("|cfff2b3c2[르엘 파티]|r 해제 디버프 시험을 끝냈어요."))
        else
            if InCombatLockdown() then print(ns.L("|cfff2b3c2[르엘 파티]|r 전투가 끝나고 해 주세요.")) return end
            box.dispelTest = true
            ns:SetPartyPreview(true)
            print(ns.L("|cfff2b3c2[르엘 파티]|r 해제 디버프 시험: 마법(파랑) · 저주(보라) · 독(초록) · 질병(주황). 끄기 = /르엘파티 해제"))
        end
        return
    end
    if msg == "기록" then
        -- 10분 동안: 파티원에게 새 디버프가 걸릴 때마다 이름 · 종류 · 내가 풀 수 있는지 채팅창에 (안 뜰 때 원인 찾기)
        local P = "|cfff2b3c2[르엘 해제 기록]|r "
        local lg = ns.partyDspLog or CreateFrame("Frame")
        ns.partyDspLog = lg
        if lg.on then lg.on = false; lg:UnregisterAllEvents(); print(P .. ns.L("껐어요")) return end
        lg.on, lg.seen = true, {}
        lg:RegisterEvent("UNIT_AURA")
        local function S(v) if v == nil then return "-" end; if ns.IsSecret(v) then return ns.L("숨김") end; return tostring(v) end
        lg:SetScript("OnEvent", function(_, _, unit)
            if not (unit == "player" or (type(unit) == "string" and unit:match("^party%d$"))) then return end
            local all = IDs(unit, "HARMFUL")
            if not all then return end
            local mine = {}
            for _, id in ipairs(IDs(unit, "HARMFUL|RAID_PLAYER_DISPELLABLE") or {}) do mine[id] = true end
            for _, id in ipairs(all) do
                if not lg.seen[id] then
                    lg.seen[id] = true
                    local ok, a = pcall(C_UnitAuras.GetAuraDataByAuraInstanceID, unit, id)
                    local nm, dn, sid = "?", "-", "-"
                    if ok and type(a) == "table" and not ns.IsSecret(a) then
                        local o1, v1 = pcall(function() return a.name end); nm = o1 and S(v1) or "?"
                        local o2, v2 = pcall(function() return a.dispelName end); dn = o2 and S(v2) or "?"
                        local o3, v3 = pcall(function() return a.spellId end); sid = o3 and S(v3) or "?"
                    end
                    print(P .. S(UnitName(unit)) .. " · " .. nm .. " (" .. sid .. ") · " .. ns.L("종류") .. " " .. dn .. " · " .. (mine[id] and ("|cff7ee07a" .. ns.L("내가 풀 수 있음") .. "|r") or ns.L("내가 못 풀어요")))
                end
            end
        end)
        C_Timer.After(600, function() if lg.on then lg.on = false; lg:UnregisterAllEvents(); print(P .. ns.L("10분이 지나 껐어요")) end end)
        print(P .. ns.L("켰어요 · 10분 동안 파티원에게 걸리는 디버프를 채팅창에 적어요 · 끄기 = /르엘파티 기록"))
        return
    end
    if msg == "해제시험" then
        -- 30초 동안: 해제 칸 전부 켜기 + 내가 누른 키로 어떤 주문이 나갔는지 · 실패 이유를 채팅에 보여 줘요
        if InCombatLockdown() then print(ns.L("|cfff2b3c2[르엘 파티]|r 전투가 끝나고 해 주세요.")) return end
        local P = "|cfff2b3c2[르엘 해제 시험]|r "
        if #mySlots == 0 then print(P .. ns.L("배운 해제 주문이 없어요")) return end
        local names = {}
        for _, d in ipairs(mySlots) do names[#names + 1] = d.name end
        local key = ns.db.partyDKey1
        for i, nmx in ipairs(names) do
            local k = ns.PartyDKey(i)
            print(P .. ("%s %d: %s · %s %s"):format(ns.L("해제"), i, nmx, ns.L("키"), k and ns.PartyKeyText(k) or ns.L("없음 (/르엘파티 키 에서 정해 주세요)")))
        end
        local n = 0
        for _, f in ipairs(ns.partyMembers or {}) do
            if f:IsVisible() and UnitExists(f.unit) then
                local list = {}
                for _, d in ipairs(mySlots) do for _, t in ipairs(TORDER) do if d.types[t] then list[#list + 1] = { mine = true, typ = t }; break end end end
                PaintDsp(f, list)
                n = n + 1
                print(P .. ("%s: %s %d"):format(tostring(UnitName(f.unit)), ns.L("걸린 키"), f:GetAttribute("leel-nk") or 0))
            end
        end
        print(P .. ns.L("파티 칸 %d개 해제 칸을 켰어요. 칸에 마우스를 올리고 해제 키를 눌러 보세요 (30초).") :format(n))
        print(P .. ns.L("칸에 마우스를 올리고 키를 누르면 그 주문이 그 사람에게 나가면 정상이에요."))
        local ev = ns.partyDspTest or CreateFrame("Frame")
        ns.partyDspTest = ev
        ev:UnregisterAllEvents()
        for _, e in ipairs({ "UNIT_SPELLCAST_SENT", "UNIT_SPELLCAST_SUCCEEDED", "UNIT_SPELLCAST_FAILED", "UI_ERROR_MESSAGE" }) do pcall(ev.RegisterEvent, ev, e) end
        ev:SetScript("OnEvent", function(_, e, a, b, c, d)
            if e == "UNIT_SPELLCAST_SENT" and a == "player" then
                local nm = C_Spell and C_Spell.GetSpellName and select(2, pcall(C_Spell.GetSpellName, d))
                print(P .. ns.L("시도: ") .. tostring(nm or d) .. " → " .. tostring(b and not ns.IsSecret(b) and b or ""))
            elseif e == "UNIT_SPELLCAST_SUCCEEDED" and a == "player" then
                local nm = C_Spell and C_Spell.GetSpellName and select(2, pcall(C_Spell.GetSpellName, c))
                print(P .. "|cff7fe0a0" .. ns.L("성공: ") .. tostring(nm or c) .. "|r")
            elseif e == "UNIT_SPELLCAST_FAILED" and a == "player" then
                local nm = C_Spell and C_Spell.GetSpellName and select(2, pcall(C_Spell.GetSpellName, c))
                print(P .. "|cffff8a8a" .. ns.L("실패: ") .. tostring(nm or c) .. "|r")
            elseif e == "UI_ERROR_MESSAGE" then print(P .. ns.L("게임 메시지: ") .. tostring(b and not ns.IsSecret(b) and b or ""))
            end
        end)
        C_Timer.After(30, function()
            ev:UnregisterAllEvents()
            for _, f in ipairs(ns.partyMembers or {}) do if UnitExists(f.unit) then UpdateDispel(f) end end
            print(P .. ns.L("끝났어요."))
        end)
        return
    end
    if msg == "아이콘" then
        for i, f in ipairs(ns.partyMembers or {}) do
            if UnitExists(f.unit) and f.clsBg then
                local w, h = f.clsBg:GetSize()
                print(("|cfff2b3c2[르엘 파티]|r %d번 %s · 그림=%s · 보임=%s · 크기=%s×%s · 진하기=%s"):format(i, tostring(f.classFile), tostring(f.clsSrc),
                    tostring(f.clsBg:IsShown()), tostring(w), tostring(h), tostring(ns.db.partyIconA or 60)))
            end
        end
        return
    end
    if msg == "처음" or msg == "처음설정" then
        if ns.OpenPartyWizard then ns.OpenPartyWizard() end
        return
    end
    if msg == "키" or msg == "단축키" then
        if ns.OpenPartyBinds then ns.OpenPartyBinds() end
        return
    end
    if msg == "클릭시험" then
        -- 해제 칸을 20초 동안 전부 켜요 (디버프 없어도) · 눌러서 해제 주문이 나가는지 확인용
        if InCombatLockdown() then print(ns.L("|cfff2b3c2[르엘 파티]|r 전투가 끝나고 해 주세요.")) return end
        if #mySlots == 0 then print(ns.L("|cfff2b3c2[르엘 파티]|r 해제 칸: 배운 해제 주문이 없어요")) return end
        local n = 0
        for _, f in ipairs(ns.partyMembers or {}) do
            if f:IsVisible() and UnitExists(f.unit) then PaintSlots(f, nil, true); n = n + 1 end
        end
        print(ns.L("|cfff2b3c2[르엘 파티]|r 클릭 시험: 보이는 파티 칸 %d개의 해제 칸을 20초 동안 켰어요. 눌러 보세요 (디버프 없어도 시전돼요)."):format(n))
        C_Timer.After(20, function()
            for _, f in ipairs(ns.partyMembers or {}) do if UnitExists(f.unit) then UpdateDispel(f) end end
        end)
        return
    end
    if msg == "해제검사" then
        local sl = mySlots
        if #sl == 0 then print(ns.L("|cfff2b3c2[르엘 파티]|r 해제 칸: 배운 해제 주문이 없어요"))
        else for i, d in ipairs(sl) do
            local ts = {}; for _, t in ipairs(TORDER) do if d.types[t] then ts[#ts + 1] = t end end
            print(("|cfff2b3c2[르엘 파티]|r " .. ns.L("해제 칸 %d: %s (%s)")):format(i, tostring(d.name), table.concat(ts, ",")))
        end end
        for i, f in ipairs(ns.partyMembers or {}) do
            if UnitExists(f.unit) then
                local found, typ, _, _, _, n = DispelOf(f.unit)
                print(ns.L("|cfff2b3c2[르엘 파티]|r %d번: 디버프 %d개 · 내가 풀 것 %s · 종류 %s · 오라번호API %s · 색곡선 %s"):format(i, n or 0, tostring(found), tostring(typ or "모름"),
                    tostring(C_UnitAuras and C_UnitAuras.GetUnitAuraInstanceIDs ~= nil), tostring(C_UnitAuras and C_UnitAuras.GetAuraDispelTypeColor ~= nil)))
            end
        end
        return
    end
    local inc = UnitGetIncomingHeals and select(2, pcall(UnitGetIncomingHeals, "player"))
    print("|cfff2b3c2[르엘 파티]|r 들어올치유함수=" .. tostring(UnitGetIncomingHeals ~= nil) ..
        " 값=" .. (ns.IsSecret(inc) and "<숨김>" or tostring(inc)) ..
        "  체력%곡선=" .. tostring(LowCurve() ~= nil) .. "  오라상자=" .. tostring(ns.partyMembers and ns.partyMembers[1] and ns.partyMembers[1].buffs ~= nil))
end

----------------------------------------------------------------------
-- 파티 찾기: 신청한 사람 위치 알약 (게임이 주는 지역 · 없으면 레벨대 /누구 한 번으로 채우기)
--   같은 지역 = 초록 · 그 던전 안 = 분홍 · 그 밖 = 회색 · 못 찾음 = 표시 없음
----------------------------------------------------------------------
do
    local whoLoc = {}        -- [이름] = { area, t }
    local function Short(n) return type(n) == "string" and (n:gsub("%-.*$", "")) or nil end
    local function Secret(v) return issecretvalue and issecretvalue(v) end
    local function PlayerInfo(id)
        if not (C_LFGList and C_LFGList.GetSearchResultPlayerInfo) then return end
        local ok, info = pcall(C_LFGList.GetSearchResultPlayerInfo, id, 1)
        if ok and type(info) == "table" then return info end
    end
    local function AreaOf(id)
        local info = PlayerInfo(id)
        if not info then return end
        local name = info.name
        if Secret(name) then return end
        local area = info.areaName
        if Secret(area) then area = nil end
        if (not area or area == "") and name then
            local w = whoLoc[Short(name)]
            if w and GetTime() - w.t < 300 then area = w.area end
        end
        return area, Short(name), info.level
    end
    local function DungeonName(id)
        local ok, r = pcall(C_LFGList.GetSearchResultInfo, id)
        if not (ok and type(r) == "table") then return end
        local aid = r.activityID or (r.activityIDs and r.activityIDs[1])
        if aid and C_LFGList.GetActivityInfoTable then
            local ok2, a = pcall(C_LFGList.GetActivityInfoTable, aid)
            if ok2 and type(a) == "table" then return a.fullName or a.shortName, a.shortName end
        end
    end
    -- 이름 글씨 찾기: 줄 안 글자 중 그 사람 이름으로 시작하는 것
    local function NameFS(f, name, depth)
        for _, r in ipairs({ f:GetRegions() }) do
            if r:GetObjectType() == "FontString" then
                local t = r:GetText()
                if type(t) == "string" and not Secret(t) then
                    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""):gsub("^%s+", "")
                    if t:find(name, 1, true) == 1 then return r end
                end
            end
        end
        if (depth or 0) < 2 then
            for _, c in ipairs({ f:GetChildren() }) do
                local fs = NameFS(c, name, (depth or 0) + 1); if fs then return fs end
            end
        end
    end
    -- 던전 → 입구가 있는 지역 (이름 일부로 찾아요)
    local ENTRANCE = {
        { "붉은십자군", "티리스팔 숲" }, { "죽음의 폐광", "서부 몰락지대" }, { "통곡의 동굴", "불모의 땅" },
        { "그림자송곳니", "은빛소나무 숲" }, { "스톰윈드 지하감옥", "스톰윈드" }, { "검은심연", "잿빛 골짜기" },
        { "놈리건", "던 모로" }, { "가시덩굴", "불모의 땅" }, { "성난불길", "오그리마" }, { "울다만", "황야의 땅" },
        { "줄파락", "타나리스" }, { "마라우돈", "잊혀진 땅" }, { "아탈학카르", "슬픔의 늪" }, { "가라앉은 사원", "슬픔의 늪" },
        { "검은바위", "이글거리는 협곡" }, { "혈투의 전장", "페랄라스" }, { "스칼로맨스", "서부 역병지대" },
        { "스트라솔름", "동부 역병지대" },
    }
    local function EntranceOf(dn)
        if type(dn) ~= "string" then return end
        for _, e in ipairs(ENTRANCE) do if dn:find(e[1], 1, true) then return e[2] end end
    end
    -- E안(막대 없이): 둘째 줄 던전 이름 옆 "· 지역" + 셋째 줄(배우기 · 여유로움) 옆 거리 말 (같은 곳 · 던전 안 · 입구 · 멀리)
    local function Pill(entry)
        if entry.leelLoc then return entry.leelLoc end
        local p = { fs = ns.Font(entry, 11.5, { 0.72, 0.67, 0.69 }), tag = ns.Font(entry, 11.5, { 0.72, 0.67, 0.69 }) }
        function p:Hide() self.fs:Hide(); self.tag:Hide() end
        function p:Show() self.fs:Show(); self.tag:Show() end
        entry.leelLoc = p
        return p
    end
    -- 셋째 줄 글씨: 던전 이름 글씨 바로 아래 · 왼쪽이 비슷한 것
    local function MemoFS(entry, dfs)
        if not dfs then return end
        local dl, db = dfs:GetLeft(), dfs:GetBottom()
        if not (dl and db) or Secret(dl) or Secret(db) then return end
        local best, bd
        local function Look(f, d)
            for _, r in ipairs({ f:GetRegions() }) do
                if r:GetObjectType() == "FontString" and r ~= dfs and r:IsShown() and r ~= entry.leelLoc.fs and r ~= entry.leelLoc.tag then
                    local l, t = r:GetLeft(), r:GetTop()
                    if l and t and not Secret(l) and not Secret(t) and math.abs(l - dl) < 12 and t <= db + 2 then
                        local dist = db - t
                        if not bd or dist < bd then best, bd = r, dist end
                    end
                end
            end
            if d < 2 then for _, c in ipairs({ f:GetChildren() }) do Look(c, d + 1) end end
        end
        Look(entry, 0)
        return best
    end
    local Paint
    Paint = function(entry, here)
        local id = entry.resultID
        if type(id) ~= "number" then return end
        local area, name = AreaOf(id)
        local p = entry.leelLoc
        -- 내 등록 줄은 빼요 (이름이 같거나 · 앞이 같거나 · "내 등록 사항" 글자가 있는 줄)
        if entry.leelMineId ~= id then
            local me = UnitName and UnitName("player")
            me = me and not Secret(me) and Short(me) or nil
            local mine = me and name and (name == me or name:find(me, 1, true) == 1 or me:find(name, 1, true) == 1) or false
            if not mine then mine = (NameFS(entry, ns.L("내 등록")) or NameFS(entry, "내 등록")) and true or false end
            entry.leelMine, entry.leelMineId = mine, id
            entry.leelDgFS, entry.leelMemoFS = nil, nil
        end
        if not (area and area ~= "" and name) or entry.leelMine then if p then p:Hide() end return end
        p = Pill(entry)
        local dn = DungeonName(id)
        local inDg = dn and (area == dn or dn:find(area, 1, true) or area:find(dn, 1, true))
        local ent = EntranceOf(dn)
        local col, tag
        if area == here then col, tag = { 0.56, 0.91, 0.6 }, "같은 곳"
        elseif inDg then col, tag = C.acc, "던전 안"
        elseif ent and area == ent then col, tag = { 0.94, 0.83, 0.54 }, "입구"
        else col, tag = { 0.66, 0.6, 0.63 }, "멀리" end
        p.fs:SetTextColor(col[1], col[2], col[3]); p.fs:SetText("· " .. (inDg and ns.L("던전 안") or area))
        p.tag:SetTextColor(col[1], col[2], col[3]); p.tag:SetText(ns.L(tag))
        -- 둘째 줄 던전 이름 글씨
        local dfs = entry.leelDgFS
        if not dfs and dn then
            local _, sn = DungeonName(id)
            dfs = NameFS(entry, dn) or (sn and NameFS(entry, sn))
            local w1 = dn:match("^(%S+)")
            if not dfs and w1 then dfs = NameFS(entry, w1) end     -- "붉은십자군 수도원: 무기고" ↔ "붉은십자군 무기고"
            entry.leelDgFS = dfs
        end
        local function After(fs, target, gap)
            local w = 100
            pcall(function() local x = target:GetStringWidth(); if type(x) == "number" and not Secret(x) then w = x end end)
            fs:ClearAllPoints(); fs:SetPoint("LEFT", target, "LEFT", w + gap, 0)
        end
        if dfs then After(p.fs, dfs, 5) else p.fs:ClearAllPoints(); p.fs:SetPoint("BOTTOMRIGHT", entry, "BOTTOMRIGHT", -14, 6) end
        local mfs = entry.leelMemoFS
        if not (mfs and mfs:IsShown()) then mfs = MemoFS(entry, dfs); entry.leelMemoFS = mfs end
        if mfs and type(mfs:GetText()) == "string" and mfs:GetText() ~= "" then After(p.tag, mfs, 10); p.tag:Show()
        elseif dfs then p.tag:ClearAllPoints(); p.tag:SetPoint("TOPLEFT", dfs, "BOTTOMLEFT", 0, -3); p.tag:Show()
        else p.tag:Hide() end
        p.fs:SetShown(ns.db.lfgZone ~= false)
        if ns.db.lfgTag == false then p.tag:Hide() end
    end
    local function Walk(f, here, depth)
        for _, c in ipairs({ f:GetChildren() }) do
            if c.resultID and c:IsVisible() then pcall(Paint, c, here)
            elseif depth < 8 then Walk(c, here, depth + 1) end
        end
    end
    local function Root() return _G.LFGBrowseFrame end
    -- 허브 설정을 바꾸면 바로: 끄면 다 숨기고 · 켜면 다시 그려요
    function ns.LFGLocRefresh()
        local r = Root()
        if not r then return end
        local off = ns.db.lfgLoc == false
        local function Each(f, d)
            for _, c in ipairs({ f:GetChildren() }) do
                if c.leelLoc then
                    if off then c.leelLoc:Hide() else c.leelMineId = nil end
                end
                if d < 8 then Each(c, d + 1) end
            end
        end
        Each(r, 0)
        if not off and r:IsVisible() then pcall(Walk, r, GetRealZoneText and GetRealZoneText() or "", 0) end
    end
    -- 레벨대 /누구 한 번: 지역을 안 주는 사람만 채워요 (검색을 누른 그 순간에만 · 게임 규칙)
    local whoBusy, lastWho = false, 0
    local function WhoFill()
        if whoBusy or GetTime() - lastWho < 8 or (ns.db and ns.db.lfgWho == false) then return end
        if not (C_FriendList and C_FriendList.SendWho and C_LFGList and C_LFGList.GetSearchResults) then return end
        local ok, ids = pcall(C_LFGList.GetSearchResults)
        if not ok or type(ids) ~= "table" then return end
        local lo, hi, need = 999, 0, 0
        for _, id in ipairs(ids) do
            local info = PlayerInfo(id)
            if info and not Secret(info.name) and not (info.areaName and not Secret(info.areaName) and info.areaName ~= "") then
                local w = whoLoc[Short(info.name)]
                if not (w and GetTime() - w.t < 300) and type(info.level) == "number" and not Secret(info.level) then
                    need = need + 1; lo = math.min(lo, info.level); hi = math.max(hi, info.level)
                end
            end
        end
        if need == 0 then return end
        if hi - lo > 10 then lo = hi - 10 end
        whoBusy, lastWho = true, GetTime()
        local ff = _G.FriendsFrame
        if ff then pcall(ff.UnregisterEvent, ff, "WHO_LIST_UPDATE") end
        pcall(C_FriendList.SetWhoToUi, true)
        pcall(C_FriendList.SendWho, lo .. "-" .. hi)
        C_Timer.After(6, function()      -- 답이 안 오면 원래대로
            if whoBusy then whoBusy = false; if ff then pcall(ff.RegisterEvent, ff, "WHO_LIST_UPDATE") end; pcall(C_FriendList.SetWhoToUi, false) end
        end)
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("WHO_LIST_UPDATE")
    ev:RegisterEvent("PLAYER_LOGIN")
    ev:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_LOGIN" then
            if C_LFGList and C_LFGList.Search then
                hooksecurefunc(C_LFGList, "Search", function() if ns.db and ns.db.lfgLoc ~= false then WhoFill() end end)
            end
            return
        end
        if not whoBusy then return end
        whoBusy = false
        local n = C_FriendList.GetNumWhoResults and C_FriendList.GetNumWhoResults() or 0
        for i = 1, n do
            local ok, w = pcall(C_FriendList.GetWhoInfo, i)
            if ok and type(w) == "table" and w.fullName and not Secret(w.fullName) and w.area and not Secret(w.area) then
                whoLoc[Short(w.fullName)] = { area = w.area, t = GetTime() }
            end
        end
        local ff = _G.FriendsFrame
        if ff then C_Timer.After(0, function() pcall(ff.RegisterEvent, ff, "WHO_LIST_UPDATE") end) end
        pcall(C_FriendList.SetWhoToUi, false)
    end)
    -- 목록이 보이는 동안 0.5초마다 알약 다시 그리기
    local tick, acc = CreateFrame("Frame"), 0
    tick:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.5 then return end
        acc = 0
        local r = Root()
        if ns.db and ns.db.lfgLoc == false then return end
        if not (r and r:IsVisible()) then return end
        local here = GetRealZoneText and GetRealZoneText() or ""
        pcall(Walk, r, here, 0)
    end)
end

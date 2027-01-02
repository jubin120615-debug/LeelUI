-- LeelUI / Gem.lua
-- 모던 모드 "보석" 모양: 액션바 · 가운데 · 대상 줄 · 미니맵에 수정 그림을 입혀요
--  * 자리 · 누르는 칸은 모던(각진 선)과 똑같고 그림만 달라요 · 바꾸면 다시 불러오기
--  * 체력은 전투 중 숨겨진 숫자라 계산하지 않고, 원래 줄(StatusBar)의 끝에 창을 걸어 보석을 그만큼만 보여 줘요

local _, ns = ...
local M = ns.MEDIA

-- 켜짐: 접속할 때 한 번만 읽어요 (도중에 섞이지 않게)
local on
function ns.GemOn()
    if on == nil then
        if not ns.db then return false end
        on = ns.db.modernLook ~= "line"
    end
    return on
end
ns.GEMACC = { 0.70, 0.84, 1.0 }

local function Num(fs, sz) pcall(fs.SetFont, fs, ns.NUM or ns.FONT, sz, "OUTLINE") end

----------------------------------------------------------------------
-- 보석 줄: 빈 수정 틀 + 속 보석
--  그림 비율 420:56 · 속 보석 = 가로 7.56% ~ 92.44% · 몸통 높이 = 그림 높이의 63.8%
----------------------------------------------------------------------
local function Kind(r, g, b)
    if b > r and b >= g then return "blue" end
    if g > r then return "green" end
    if g > 0.55 then return "gold" end
    return "red"
end
local function Bar(bar, rev, fix, body)
    local G = bar.gem3
    if not G then
        G = {}
        bar.gem3 = G
        local lv = bar:GetFrameLevel()
        G.back = CreateFrame("Frame", nil, bar); G.back:SetFrameLevel(lv + 1); G.back:SetAllPoints()
        G.frame = G.back:CreateTexture(nil, "ARTWORK")
        G.clip = CreateFrame("Frame", nil, bar); G.clip:SetFrameLevel(lv + 3); G.clip:SetClipsChildren(true)
        G.fill = G.clip:CreateTexture(nil, "ARTWORK")
        G.over = CreateFrame("Frame", nil, bar); G.over:SetFrameLevel(lv + 5); G.over:SetAllPoints()
        -- 줄 끝 빛
        G.tip = G.clip:CreateTexture(nil, "OVERLAY"); G.tip:SetTexture(M .. "gm_glow"); G.tip:SetBlendMode("ADD"); G.tip:SetVertexColor(1, 0.95, 0.9, 0.55)
        G.tm = G.clip:CreateMaskTexture(); G.tm:SetTexture(M .. "gm_fill_red", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); G.tip:AddMaskTexture(G.tm)
        function G:Art(k)
            if self.k == k then return end
            self.k = k
            self.frame:SetTexture(M .. "gm_bar_" .. k); self.fill:SetTexture(M .. "gm_fill_" .. k)
            for _, c in ipairs(self.sh or {}) do c.Color(k) end
        end
        local st = bar:GetStatusBarTexture()
        st:SetAlpha(0)
        hooksecurefunc(bar, "SetStatusBarColor", function(_, r, g, b)
            st:SetAlpha(0)
            if fix then return end
            local ok, k = pcall(Kind, r, g, b)
            if ok and k then G:Art(k) end
        end)
        -- 0이면 속 보석을 숨겨요 (숨겨진 숫자면 그대로 둬요)
        local function Zero(_, v)
            local ok, z = pcall(function() return v <= 0 end)
            if ok and issecretvalue and issecretvalue(z) then return end
            if ok then G.clip:SetShown(not z) else G.clip:Show() end
        end
        bar:HookScript("OnValueChanged", Zero)
        pcall(function() Zero(nil, bar:GetValue()) end)
        G:Art(fix or "red")
    end
    local w = bar:GetWidth() or 200
    local st = bar:GetStatusBarTexture()
    local aw, ah = w / 0.8488, body / 0.638
    G.frame:ClearAllPoints(); G.frame:SetSize(aw, ah); G.frame:SetPoint("CENTER", bar, "CENTER", 0, 0)
    G.fill:ClearAllPoints(); G.fill:SetSize(aw, ah); G.fill:SetPoint("CENTER", bar, "CENTER", 0, 0)
    for _, c in ipairs(G.sh or {}) do c:ClearAllPoints(); c:SetPoint("CENTER", G.frame, c.side < 0 and "LEFT" or "RIGHT", -c.side * aw * 0.0327, 0) end
    G.tm:ClearAllPoints(); G.tm:SetAllPoints(G.fill)
    G.clip:ClearAllPoints()
    if rev then
        pcall(bar.SetReverseFill, bar, true)
        G.clip:SetPoint("TOPLEFT", st, "TOPLEFT", 0, body / 2); G.clip:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, -body / 2)
    else
        G.clip:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, body / 2); G.clip:SetPoint("BOTTOMRIGHT", st, "BOTTOMRIGHT", 0, -body / 2)
    end
    G.tip:ClearAllPoints(); G.tip:SetSize(body * 0.7, body * 1.5); G.tip:SetPoint("CENTER", st, rev and "LEFT" or "RIGHT", 0, 0)
    return G
end
ns.GemBar = Bar

----------------------------------------------------------------------
-- 줄 끝의 보석 조각: 뾰족한 끝에서 바깥으로 흩어지는 모양 · 왼쪽과 오른쪽은 거울처럼 · 다 같이 천천히 숨 쉬듯
----------------------------------------------------------------------
-- { 그림 칸, 바깥으로, 위로, 크기, 기울기 }
local SHARD = { { 1, 27, 0, 38, -52 }, { 3, 13, 21, 19, -20 }, { 0, 13, -21, 19, -84 }, { 2, 50, 8, 13, -45 }, { 0, 47, -10, 11, -60 } }
local SROW = { red = { 0, 1, 1, 1 }, blue = { 1, 1, 1, 1 }, gold = { 2, 1, 1, 1 }, green = { 1, 0.55, 1, 0.45 } }
local clusters, clock = {}, nil
local function Cluster(bar, side, k)
    local G = bar.gem3
    local f = CreateFrame("Frame", nil, bar); f:SetSize(4, 4); f:SetFrameLevel(bar:GetFrameLevel() + 1)
    f.side = side; f:SetPoint("CENTER", G.frame, side < 0 and "LEFT" or "RIGHT", -side * (G.frame:GetWidth() or 300) * 0.0327, 0)   -- 그림의 뾰족한 끝
    f.t = {}
    for n, q in ipairs(SHARD) do
        local t = f:CreateTexture(nil, "ARTWORK")
        t:SetTexture(M .. "gm_shards")
        if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
        t:SetSize(q[4] * k, q[4] * k)
        t:SetRotation(math.rad(side < 0 and -q[5] or q[5]))
        f.t[n] = t
    end
    function f.Color(kind)
        local c = SROW[kind] or SROW.red
        for n, q in ipairs(SHARD) do
            local u0, u1 = q[1] / 4, (q[1] + 1) / 4
            if side < 0 then u0, u1 = u1, u0 end
            f.t[n]:SetTexCoord(u0, u1, c[1] / 4, (c[1] + 1) / 4); f.t[n]:SetVertexColor(c[2], c[3], c[4], 1)
            f.t[n]:SetRotation(math.rad(side < 0 and -q[5] or q[5]))
        end
    end
    function f.Move(t)
        for n, q in ipairs(SHARD) do
            local w = 1 + 0.07 * math.sin(t - q[2] * 0.02)          -- 가까운 것부터 차례로 살짝 밀려났다 돌아와요
            f.t[n]:SetPoint("CENTER", f, "CENTER", side * q[2] * k * w, q[3] * k * w)
        end
    end
    f.Color(G.k); f.Move(0)
    G.sh = G.sh or {}; G.sh[#G.sh + 1] = f
    clusters[#clusters + 1] = f
    if not clock then
        clock = CreateFrame("Frame"); local t = 0
        clock:SetScript("OnUpdate", function(_, el)
            t = (t + el * 1.3) % (2 * math.pi)
            for _, c in ipairs(clusters) do if c:IsVisible() then c.Move(t) end end
        end)
    end
    return f
end

----------------------------------------------------------------------
-- 칸 테두리
----------------------------------------------------------------------
function ns.GemSlot(b, parent)
    local t = b.gemSlot
    if not t then
        t = (parent or b):CreateTexture(nil, "OVERLAY", nil, parent and -6 or -1)
        b.gemSlot = t
    end
    local w = b:GetWidth() or 40
    local o = math.max(2, w * 0.075)
    t:SetTexture(M .. (w >= 46 and "gm_slot" or "gm_slot_s"))
    t:ClearAllPoints(); t:SetPoint("TOPLEFT", b, "TOPLEFT", -o, o); t:SetPoint("BOTTOMRIGHT", b, "BOTTOMRIGHT", o, -o)
    t:Show()
end

----------------------------------------------------------------------
-- 액션바: 체력 · 마나 줄 + 가운데 보석
----------------------------------------------------------------------
local LOW = 0.35
local lowCurve
local function LowAlpha()
    if lowCurve == nil then
        lowCurve = false
        pcall(function()
            local c = C_CurveUtil.CreateCurve()
            if c.SetType and Enum and Enum.LuaCurveType and Enum.LuaCurveType.Linear then c:SetType(Enum.LuaCurveType.Linear) end
            c:AddPoint(0, 1); c:AddPoint(LOW - 0.005, 1); c:AddPoint(LOW, 0); c:AddPoint(1, 0)
            lowCurve = c
        end)
    end
    if lowCurve and UnitHealthPercent then
        local ok, a = pcall(UnitHealthPercent, "player", true, lowCurve)
        if ok and a ~= nil then return a end
    end
    local ok, a = pcall(function() return (UnitHealth("player") / math.max(1, UnitHealthMax("player")) < LOW) and 1 or 0 end)
    return ok and a or 0
end

local E   -- 가운데
function ns.GemWing(wing, D)
    if not (wing and wing.hp and wing.tc) then return end
    local hp, mp, big = wing.hp, wing.mp, wing.big
    local body = math.max(20, (hp:GetHeight() or 18) * 2)
    for i, bar in ipairs({ hp, mp }) do
        local G = Bar(bar, i == 2, i == 1 and "red" or nil, body)
        local t = bar.tac
        t.bg:Hide(); t.lab:Hide(); bar.pc:Hide()
        for _, k in ipairs(t.ticks) do k:Hide() end
        t.val:SetParent(G.over); t.val:ClearAllPoints(); t.val:SetPoint("CENTER", G.over, "CENTER", 0, 0)
        Num(t.val, math.max(12, math.floor(body * 0.44)))
    end
    -- 마우스를 올리면 네모 테 대신 보석 전체가 환해져요
    if wing.selfHP and not wing.selfHP.gem then
        wing.selfHP.gem = true; wing.selfHP.noEdge = true
        local h = hp.gem3.over:CreateTexture(nil, "BACKGROUND"); h:SetTexture(M .. "gm_bar_red"); h:SetBlendMode("ADD"); h:SetAllPoints(hp.gem3.frame); h:SetAlpha(0.7); h:Hide()
        local h2 = hp.gem3.clip:CreateTexture(nil, "ARTWORK", nil, 2); h2:SetTexture(M .. "gm_fill_red"); h2:SetBlendMode("ADD"); h2:SetAllPoints(hp.gem3.fill); h2:SetAlpha(0.35); h2:Hide()
        wing.selfHP:HookScript("OnEnter", function() h:Show(); h2:Show() end)
        wing.selfHP:HookScript("OnLeave", function() h:Hide(); h2:Hide() end)
    end
    if wing.heal then
        wing.heal:SetFrameLevel(hp:GetFrameLevel() + 4)
        wing.healT:SetParent(hp.gem3.over)
    end
    -- 체력이 낮으면 붉은 빛이 깜빡여요
    if not hp.gemLow then
        local f = CreateFrame("Frame", nil, hp); f:SetFrameLevel(hp:GetFrameLevel() + 2); f:SetAllPoints()
        local t = f:CreateTexture(nil, "ARTWORK"); t:SetTexture(M .. "gm_glow"); t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.12, 0.1, 1)
        t:SetPoint("TOPLEFT", -40, body * 0.9); t:SetPoint("BOTTOMRIGHT", 40, -body * 0.9)
        local ag = t:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
        local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(0.15); a:SetToAlpha(0.95); a:SetDuration(0.55); a:SetSmoothing("IN_OUT"); ag:Play()
        f:SetAlpha(0); hp.gemLow = f
        local ev = CreateFrame("Frame")
        for _, e in ipairs({ "UNIT_HEALTH", "UNIT_MAXHEALTH" }) do pcall(ev.RegisterUnitEvent, ev, e, "player") end
        ev:RegisterEvent("PLAYER_ENTERING_WORLD")
        ev:SetScript("OnEvent", function() pcall(f.SetAlpha, f, LowAlpha()) end)
    end
    local A = D * 1.86        -- 가운데 그림 한 변
    if not E then
        E = CreateFrame("Frame", nil, big)
        E:SetFrameLevel(big:GetFrameLevel() + 3)
        E.art = E:CreateTexture(nil, "ARTWORK"); E.art:SetTexture(M .. "gm_emblem"); E.art:SetAllPoints()
        E.lit = E:CreateTexture(nil, "ARTWORK", nil, 2); E.lit:SetTexture(M .. "gm_emblem"); E.lit:SetBlendMode("ADD"); E.lit:SetAllPoints(); E.lit:SetAlpha(0)
        E.lv = E:CreateFontString(nil, "OVERLAY"); Num(E.lv, 13); E.lv:SetTextColor(1, 0.9, 0.7)
        E.xp = E:CreateFontString(nil, "OVERLAY"); E.xp:SetFont(ns.FONT, 10, "OUTLINE"); E.xp:SetTextColor(0.9, 0.86, 0.78)
        local function XP()
            local ok, cur, mx = pcall(function() return UnitXP("player"), UnitXPMax("player") end)
            local top = (GetMaxLevelForPlayerExpansion and GetMaxLevelForPlayerExpansion()) or MAX_PLAYER_LEVEL or 60
            if not ok or not mx or mx <= 0 or (UnitLevel("player") or 1) >= top then E.xp:SetText(""); return end
            local t = (ns.L and ns.L("경험치") or "경험치") .. " " .. math.floor(cur / mx * 100) .. "%"
            local rest = (GetXPExhaustion and GetXPExhaustion()) or 0
            if rest > 0 then t = t .. "  |cff8fb4ff+" .. math.floor(math.min(mx - cur, rest) / mx * 100 + 0.5) .. "%|r" end
            E.xp:SetText(t)
        end
        local xe = CreateFrame("Frame")
        for _, e in ipairs({ "PLAYER_XP_UPDATE", "UPDATE_EXHAUSTION", "PLAYER_LEVEL_UP", "PLAYER_ENTERING_WORLD" }) do pcall(xe.RegisterEvent, xe, e) end
        xe:SetScript("OnEvent", function() C_Timer.After(0, XP) end)
        XP()
        -- 가운데 효과
        --  평소: 숨 쉬는 빛 · 결을 훑는 빛 · 떠오르는 금가루
        --  전투: 검은 수정 여섯 조각이 팍 열리고 안의 보석이 커지면서 환해져요 (뒤쪽 후광 · 빛살은 없어요) · 끝나면 다시 닫혀요 (빠른 설정 "전투 효과"로 끔)
        local function New(par, layer, sub, file, add)
            local t = par:CreateTexture(nil, layer, nil, sub); t:SetTexture(M .. file)
            if add then t:SetBlendMode("ADD") end
            if t.SetSnapToPixelGrid then t:SetSnapToPixelGrid(false); t:SetTexelSnappingBias(0) end
            return t
        end
        local motes, pcs = {}, {}
        for i = 1, 18 do
            local m = New(E, "OVERLAY", 1, "gm_glow", true); m:SetVertexColor(1, 0.85, 0.5); m:SetAlpha(0)
            motes[i] = { t = m, age = -i * 0.35, life = 1, x = 0, y = 0, s = 4, w = i }
        end
        -- 조각: { 그림 칸(왼 · 오 · 위 · 아래), 가운데 x, y, 크기(그림 한 변 = 1), 열리는 방향 x, y }
        local PC = {
            { 0.5, 0.75, 0.5, 0.75, 0, 0.3203, 0.2441, 0, 0.085 },
            { 0, 0.5, 0, 0.5, 0.2070, 0.1035, 0.4297, 0.076, 0.0425 },
            { 0.5, 0, 0, 0.5, -0.2070, 0.1035, 0.4297, -0.076, 0.0425 },
            { 0, 0.5, 0.5, 1, 0.1758, -0.1904, 0.3516, 0.070, -0.053 },
            { 0.5, 0, 0.5, 1, -0.1758, -0.1904, 0.3516, -0.070, -0.053 },
            { 0.75, 1, 0.5, 0.75, 0, -0.3525, 0.2344, 0, -0.05 },
        }
        for i, c in ipairs(PC) do
            local a, b = New(E, "ARTWORK", 3, "gm_pieces"), New(E, "ARTWORK", 4, "gm_pieces", true)
            for _, x in ipairs({ a, b }) do x:SetTexCoord(c[1], c[2], c[3], c[4]); x:SetAlpha(0) end
            local g = New(E, "ARTWORK", 1, "gm_pieces", true); g:SetTexCoord(c[1], c[2], c[3], c[4]); g:SetVertexColor(1, 0.66, 0.25); g:SetAlpha(0)   -- 조각 둘레 금빛
            pcs[i] = { a = a, b = b, g = g }
        end
        local gem, gemA = New(E, "ARTWORK", 6, "gm_pieces"), New(E, "ARTWORK", 7, "gm_pieces", true)
        for _, x in ipairs({ gem, gemA }) do x:SetTexCoord(0.5, 1, 0, 0.5); x:SetAlpha(0) end
        local core = New(E, "OVERLAY", 0, "gm_glow", true)
        core:SetVertexColor(1, 0.95, 0.82); core:SetPoint("CENTER"); core:SetAlpha(0)
        local sheen = New(E, "ARTWORK", 2, "gm_glow", true); sheen:SetVertexColor(1, 0.97, 0.88); sheen:SetAlpha(0)
        local mask = E:CreateMaskTexture(); mask:SetTexture(M .. "gm_emblem", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); mask:SetAllPoints(E.art)
        sheen:AddMaskTexture(mask)
        local burst = New(E, "OVERLAY", 2, "gm_glow", true); burst:SetVertexColor(1, 0.9, 0.65); burst:SetPoint("CENTER"); burst:SetAlpha(0)
        -- 황금 번개: 보석과 수정 조각 사이를 이어요 (1초에 14번 새로 그려서 지직거리게)
        --  * 가지 하나 = 넓고 옅은 금빛 줄 + 가늘고 흰 줄 · 줄은 처음에 만들어 두고 돌려 써요
        local pool, used, dimN = {}, 0, 0
        local function Seg(layer, x1, y1, x2, y2, w, a)
            used = used + 1
            local l = pool[used]
            if not l then
                l = { E:CreateLine(nil, "ARTWORK"), E:CreateLine(nil, "ARTWORK") }
                for k, n in ipairs(l) do
                    n:SetTexture(M .. "line_core"); n:SetBlendMode("ADD")
                    if k == 1 then n:SetVertexColor(1, 0.62, 0.18) else n:SetVertexColor(1, 0.96, 0.82) end
                end
                pool[used] = l
            end
            for k, n in ipairs(l) do
                n:SetDrawLayer(layer, layer == "ARTWORK" and 5 or 1)
                n:SetThickness(k == 1 and w * 7 or w * 2.2)
                n:SetStartPoint("CENTER", E, x1, y1); n:SetEndPoint("CENTER", E, x2, y2)
                n:SetAlpha(k == 1 and a * 0.6 or a); n:Show()
            end
        end
        local R = math.random
        local function Bolt(layer, x1, y1, x2, y2, n, amp, w, a)
            local dx, dy = x2 - x1, y2 - y1
            local len = math.max(1, math.sqrt(dx * dx + dy * dy))
            local nx, ny = -dy / len, dx / len
            local px, py = x1, y1
            for i = 1, n do
                local x, y = x2, y2
                if i < n then
                    local q, o = (i + (R() - 0.5) * 0.6) / n, (R() * 2 - 1) * amp
                    x, y = x1 + dx * q + nx * o, y1 + dy * q + ny * o
                end
                Seg(layer, px, py, x, y, w, a)
                px, py = x, y
            end
        end
        -- 벼락: 하늘에서 보석으로 내리꽂혀요 (전투 시작 = 굵게 + 아래로 번지는 불꽃 · 싸우는 동안 = 가끔 가늘게)
        local hitT, hitW, nextHit = 9, 0, 6
        local function Strike(U)
            local d = hitT
            if d >= 0.30 or (d > 0.11 and d < 0.15) then return end      -- 한 번 깜빡였다 다시
            local w = hitW * (1 - d * 1.8)
            local x1, y1, x2, y2 = U * (R() - 0.5) * 0.5, U * 1.45, 0, U * 0.26
            local px, py, n = x1, y1, 11
            for i = 1, n do
                local q = (i + (i < n and (R() - 0.5) * 0.6 or 0)) / n
                local x, y = x1 + (x2 - x1) * q + (i < n and (R() * 2 - 1) * U * 0.05 or 0), y1 + (y2 - y1) * q
                Seg("OVERLAY", px, py, x, y, w, 1)
                if i > 1 and i < n - 1 and R() < 0.38 then      -- 곁가지
                    local a, l = -math.pi / 2 + (R() * 2 - 1), U * (0.16 + R() * 0.22)
                    Bolt("OVERLAY", x, y, x + math.cos(a) * l, y + math.sin(a) * l, 4, U * 0.02, w * 0.42, 0.8)
                end
                px, py = x, y
            end
            if hitW > 3 then
                local far = U * (0.25 + 0.45 * d / 0.30)
                for sg = -1, 1, 2 do Bolt("OVERLAY", 0, -U * 0.38, sg * far, -U * (0.43 + 0.03 * R()), 6, U * 0.02, 1.2, 0.9) end
            end
        end
        local ORD = { 1, 2, 4, 6, 5, 3 }      -- 조각을 시계 방향으로 (위 · 오른쪽 위 · 오른쪽 아래 · 아래 · 왼쪽 아래 · 왼쪽 위)
        local function Storm(U, p)
            used = 0
            Strike(U)
            if p > 0.3 then
                local hot = 0.75
                for i, q in ipairs(pcs) do
                    if R() < hot then Bolt("ARTWORK", 0, 0, q.x or 0, q.y or 0, 6, U * 0.028, 1.5, p) end
                end
                for k = 1, 6 do
                    if R() < 0.34 then
                        local a, b = pcs[ORD[k]], pcs[ORD[k % 6 + 1]]
                        Bolt("ARTWORK", a.x or 0, a.y or 0, b.x or 0, b.y or 0, 6, U * 0.03, 1.05, 0.85 * p)
                    end
                end
                -- 보석 안에서 튀는 잔불꽃
                local an = R() * 6.28
                Bolt("OVERLAY", math.cos(an) * U * 0.10, math.sin(an) * U * 0.18, -math.cos(an) * U * 0.09, -math.sin(an) * U * 0.2, 5, U * 0.018, 0.8, 0.8 * p)
            end
            for i = used + 1, dimN do pool[i][1]:Hide(); pool[i][2]:Hide() end
            dimN = used
        end
        local boltT, flick = 0, 0
        -- 튕기듯 열림 (조금 지나쳤다가 제자리)
        local function Back(x) x = math.min(1, math.max(0, x)) - 1; return x * x * (3.2 * x + 2.2) + 1 end
        local t, ph, sw, acc, open, tc, from = 0, 0, 2, 0, false, 9, 0
        local op, shown = 0, false
        E:SetScript("OnUpdate", function(_, el)
            acc = acc + el
            if acc < 0.016 then return end
            el = math.min(acc, 0.1); acc = 0
            local U = E:GetWidth() or 236
            local want = E.fight and ns.ABarDB().cfx ~= false and true or false
            if want ~= open then open = want; tc = 0; from = op; if open then hitT, hitW, nextHit = 0, 3.6, 5 + math.random() * 4; boltT = 1 end end
            t, tc = t + el, tc + el
            if open then op = from + (1 - from) * Back((tc - 0.09) / 0.28) else op = from * (1 - math.min(1, tc / 0.35) ^ 2) end
            local p = math.max(0, math.min(1, op))
            ph = ph + el * (p > 0.5 and 6 or 1.7)
            local s = 0.5 + 0.5 * math.sin(ph)
            -- 처음 2초는 세게 · 그 뒤엔 은은하게
            local str = open and (0.6 + 0.4 * math.max(0, math.min(1, 1 - (tc - 1.6) / 1.2))) or 0.6
            E.art:SetAlpha(math.max(0, 1 - 2.5 * p))
            E.lit:SetAlpha((0.06 + 0.2 * s) * math.max(0, 1 - 2.5 * p))
            E.xp:SetAlpha(1 - p); E.lv:SetPoint("CENTER", E, "CENTER", 0, -U * (0.335 + 0.05 * op))
            -- 결을 훑는 빛 (닫혀 있을 때 5초마다)
            sw = sw + el
            if sw > 5 then sw = 0 end
            if sw < 0.9 and p < 0.05 then
                local q = sw / 0.9
                sheen:SetSize(U * 0.2, U * 1.5); sheen:SetRotation(math.rad(-28))
                sheen:SetPoint("CENTER", E, "CENTER", U * (-0.55 + 1.1 * q), U * (0.1 - 0.2 * q))
                sheen:SetAlpha(0.85 * math.sin(q * math.pi))
            else sheen:SetAlpha(0) end
            -- 금가루: 평소엔 위로 · 전투엔 사방으로
            for i, m in ipairs(motes) do
                m.age = m.age + el
                if m.age > m.life then
                    if i <= 6 or p > 0.3 then
                        m.age, m.out = 0, p > 0.3
                        m.life = m.out and (0.7 + math.random() * 0.9) or (1.8 + math.random() * 1.8)
                        m.x, m.y = (math.random() - 0.5) * 0.5, -0.3 + math.random() * 0.35
                        m.w, m.s = math.random() * 6.28, 3 + math.random() * 5
                    else m.t:SetAlpha(0) end
                end
                if m.age >= 0 and m.age <= m.life then
                    local q = m.age / m.life
                    m.t:SetSize(m.s, m.s)
                    if m.out then local L = U * (0.12 + 0.5 * q); m.t:SetPoint("CENTER", E, "CENTER", math.cos(m.w) * L, math.sin(m.w) * L)
                    else m.t:SetPoint("CENTER", E, "CENTER", U * (m.x + 0.02 * math.sin(m.age * 2.2 + m.w)), U * (m.y + 0.42 * q)) end
                    m.t:SetAlpha(math.sin(q * math.pi) * (m.out and 1 or 0.75))
                end
            end
            -- 번개 · 벼락
            hitT = hitT + el
            if open then
                nextHit = nextHit - el
                if nextHit <= 0 then hitT, hitW, nextHit = 0, 1.9, 5 + math.random() * 4; boltT = 1 end
            end
            boltT = boltT + el
            if boltT > 0.07 and (p > 0.001 or hitT < 0.4) then boltT = 0; flick = math.random(); Storm(U, p) end
            -- 여기부터 열렸을 때만
            if p <= 0.001 then
                if shown then
                    shown = false
                    for _, c in ipairs(pcs) do c.a:SetAlpha(0); c.b:SetAlpha(0); c.g:SetAlpha(0) end
                    hitT = 9; Storm(U, 0)
                    for _, x in ipairs({ gem, gemA, core, burst }) do x:SetAlpha(0) end
                end
                return
            end
            shown = true
            local vis = math.min(1, p * 3)
            local br = 1 + 0.10 * math.sin(t * 5) * p
            local jit = (open and tc < 0.5) and math.sin(t * 90) * U * 0.0065 * (1 - tc * 2) or 0
            for i, c in ipairs(PC) do
                local q = pcs[i]
                local x, y = U * (c[5] + c[8] * op * br) + (c[8] >= 0 and jit or -jit), U * (c[6] + c[9] * op * (i == 6 and 1 or br))
                q.x, q.y = x, y
                for _, w in ipairs({ q.a, q.b, q.g }) do w:SetSize(U * c[7], U * c[7]); w:SetPoint("CENTER", E, "CENTER", x, y) end
                q.g:SetSize(U * c[7] * 1.07, U * c[7] * 1.07)
                q.a:SetAlpha(vis); q.b:SetAlpha((0.15 + 0.4 * flick) * p); q.g:SetAlpha((0.5 + 0.5 * flick) * p)
            end
            local g = U * 0.5469 * (1 + (0.18 + 0.055 * s) * op)
            for _, w in ipairs({ gem, gemA }) do w:SetSize(g, g); w:SetPoint("CENTER", E, "CENTER", 0, -U * 0.002) end
            gem:SetAlpha(vis); gemA:SetAlpha((0.22 + 0.28 * s + 0.25 * flick) * p)
            core:SetSize(U * 0.22, U * 0.30); core:SetAlpha(p * (0.35 + 0.35 * s) * str)
            -- 열리는 순간 번쩍
            if hitT < 0.4 then
                local q = hitT / 0.4
                burst:SetSize(U * (0.5 + 0.7 * q), U * (0.6 + 0.8 * q)); burst:SetAlpha((1 - q) ^ 1.6 * (hitW > 3 and 1 or 0.55))
            else burst:SetAlpha(0) end
        end)
        local ev = CreateFrame("Frame")
        for _, e in ipairs({ "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD", "PLAYER_LEVEL_UP", "UNIT_PET" }) do pcall(ev.RegisterEvent, ev, e) end
        local function Pet() if E.shL then E.shL:SetShown(not UnitExists("pet")) end end   -- 펫 원이 그 자리에 떠요
        ev:SetScript("OnEvent", function(_, e, lv)
            if e == "UNIT_PET" then C_Timer.After(0.1, Pet); return end
            if e == "PLAYER_REGEN_DISABLED" then E.fight = true elseif e == "PLAYER_REGEN_ENABLED" then E.fight = false
            else E.lv:SetText(e == "PLAYER_LEVEL_UP" and lv or UnitLevel("player") or ""); E.fight = UnitAffectingCombat("player") and true or false; Pet() end
        end)
        E.shL = Cluster(hp, -1, D / 127); E.shR = Cluster(mp, 1, D / 127)
        Pet()
        E.lv:SetText(UnitLevel("player") or "")
        E.fight = UnitAffectingCombat("player") and true or false
    end
    E:ClearAllPoints(); E:SetSize(A, A); E:SetPoint("CENTER", big, "CENTER", 0, D * 0.125)
    E.lv:ClearAllPoints(); E.lv:SetPoint("CENTER", E, "CENTER", 0, -A * 0.335)
    wing.xpt:SetAlpha(0)
    E.xp:ClearAllPoints(); E.xp:SetPoint("TOP", E, "CENTER", 0, -A * 0.452)
    -- 둥근 원 부품은 안 보이게 (계산 · 누르기는 그대로)
    --  * 화면을 다시 맞출 때 색을 입히면 투명도가 되살아나서, 그때마다 다시 숨겨요
    local T2, P = wing.tc, wing.res
    for _, k in ipairs({ "fill", "edge", "emb", "track", "ticks", "tip", "tipG", "cap", "lv", "pc" }) do if T2[k] then T2[k]:SetAlpha(0) end end
    for _, g in ipairs({ T2.cd, T2.restCD, P and P.inner }) do if g then g.R:SetAlpha(0); g.L:SetAlpha(0); if g.track then g.track:SetAlpha(0) end end end
    if P then
        for _, k in ipairs({ "facFill", "facLogo", "badge", "cap", "sub" }) do P[k]:SetAlpha(0) end
        for _, t in ipairs(P.seg) do t:SetTexture(nil) end   -- 연계 점수 칸은 점수가 바뀔 때마다 색을 입혀서 그림을 비워요
        P.num:SetParent(E); P.num:ClearAllPoints(); P.num:SetPoint("CENTER", E, "CENTER", 0, -A * 0.01)   -- 자원 보기: 보석 안 숫자
    end
    if wing.ringBtn and wing.ringBtn.hl then wing.ringBtn.hl:SetAlpha(0) end
    if wing.res then Num(wing.res.num, math.max(18, math.floor(D * 0.24))) end
end

----------------------------------------------------------------------
-- 위쪽 대상 줄
----------------------------------------------------------------------
function ns.GemTop(top)
    if top.gem then return end
    top.gem = true
    local lf = top.lvF
    for _, r in ipairs({ lf:GetRegions() }) do if r.IsObjectType and r:IsObjectType("Texture") then r:Hide() end end
    lf:ClearAllPoints(); lf:SetPoint("TOPLEFT", top, "TOPLEFT", 26, 2); lf:SetSize(40, 20)
    top.lvCap:ClearAllPoints(); top.lvCap:SetPoint("LEFT", lf, "LEFT", 0, 0); top.lvCap:SetFont(ns.FONT, 11, "OUTLINE"); top.lvCap:SetText("Lv."); top.lvCap:SetTextColor(0.74, 0.8, 0.86, 1)
    top.lv:ClearAllPoints(); top.lv:SetPoint("LEFT", top.lvCap, "RIGHT", 2, 0); Num(top.lv, 14)
    top.kind:ClearAllPoints(); top.kind:SetPoint("TOPRIGHT", top, "TOPRIGHT", -26, -2)
    top.hp:ClearAllPoints(); top.hp:SetPoint("TOPLEFT", top, "TOPLEFT", 28, -29); top.hp:SetPoint("RIGHT", top, "RIGHT", -28, 0); top.hp:SetHeight(14)
    top.mp:ClearAllPoints(); top.mp:SetPoint("TOPLEFT", top.hp, "BOTTOMLEFT", 20, -12); top.mp:SetPoint("RIGHT", top.hp, "RIGHT", -20, 0); top.mp:SetHeight(3)
    for _, r in ipairs({ top.hp:GetRegions() }) do
        if r.IsObjectType and r:IsObjectType("Texture") and r ~= top.hp:GetStatusBarTexture() then r:SetAlpha(0) end
    end
    local function Fit() return Bar(top.hp, false, nil, 30) end
    local G = Fit()
    top.hp:HookScript("OnSizeChanged", Fit)
    top.hp.t:SetParent(G.over); top.hp.t:ClearAllPoints(); top.hp.t:SetPoint("CENTER", G.over, "CENTER", -22, 0)
    top.pct:SetParent(G.over); top.pct:ClearAllPoints(); top.pct:SetPoint("LEFT", top.hp.t, "RIGHT", 9, 0)
    Num(top.hp.t, 14); Num(top.pct, 14)
    Cluster(top.hp, -1, 0.8); Cluster(top.hp, 1, 0.8)
end
-- 나중에 만들어지는 부품 (징 · 직업 · 어그로 · 기준선 · 잔상)
function ns.GemTopEx(top)
    local ex = top.ex
    if not ex or ex.gem then return end
    ex.gem = true
    local G = top.hp.gem3
    ex.mark:ClearAllPoints(); ex.mark:SetPoint("RIGHT", top.name, "LEFT", -5, 0)
    ex.ord:ClearAllPoints(); ex.ord:SetPoint("RIGHT", ex.mark, "LEFT", -2, 0)
    ex.cls:ClearAllPoints(); ex.cls:SetPoint("LEFT", top.lvF, "LEFT", 42, 0)
    ex.thr:ClearAllPoints(); ex.thr:SetPoint("LEFT", top.lvF, "LEFT", 64, 0)
    for _, l in ipairs(ex.lines) do l:SetParent(G.over); l:SetHeight(14); l:SetAlpha(0.6) end
    -- 대상의 대상: 보석 조각과 안 겹치게 더 오른쪽 · 판 없이 이름 + 작은 보석 줄 (누르는 칸도 같은 자리 · TopClickPlace)
    local tt = ex.tot
    tt:ClearAllPoints(); tt:SetPoint("TOPLEFT", top, "TOPRIGHT", 46, -12)
    for _, r in ipairs({ tt:GetRegions() }) do if r.IsObjectType and r:IsObjectType("Texture") then r:SetAlpha(0) end end
    tt.cap:ClearAllPoints(); tt.cap:SetPoint("TOPLEFT", 6, 9); tt.cap:SetTextColor(0.66, 0.72, 0.8)
    tt.nm:ClearAllPoints(); tt.nm:SetPoint("TOPLEFT", 6, -4); tt.nm:SetWidth(116)
    tt.hp:ClearAllPoints(); tt.hp:SetPoint("TOPLEFT", 11, -27); tt.hp:SetSize(96, 6)
    for _, r in ipairs({ tt.hp:GetRegions() }) do if r.IsObjectType and r:IsObjectType("Texture") and r ~= tt.hp:GetStatusBarTexture() then r:SetAlpha(0) end end
    Bar(tt.hp, false, "green", 13)
    -- 깎임 잔상: 속 보석 모양으로 잘라요
    ex.trail:SetFrameLevel(top.hp:GetFrameLevel() + 2)
    for _, r in ipairs({ ex.trail:GetRegions() }) do if r.IsObjectType and r:IsObjectType("Texture") and r ~= ex.trail:GetStatusBarTexture() then r:SetAlpha(0) end end
    local m = ex.trail:CreateMaskTexture(); m:SetTexture(M .. "gm_fill_red", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(G.fill)
    ex.trail:GetStatusBarTexture():AddMaskTexture(m)
end

----------------------------------------------------------------------
-- 검은 수정 단추 (미니맵 둘레 · 위쪽 메뉴): 마우스를 올리면 금 보석으로
----------------------------------------------------------------------
local ICE, GOLD = { 0.80, 0.90, 1 }, { 1, 0.95, 0.80 }
-- size = 마름모 대각선 길이 (그림은 둘레 빛까지라 128/112 배)
function ns.GemDia(parent, size, layer, sub)
    local t = parent:CreateTexture(nil, layer or "BACKGROUND", nil, sub or 0)
    t:SetTexture(M .. "gm_dia"); t:SetSize(size * 128 / 112, size * 128 / 112)
    function t:Hot(v) self:SetTexture(M .. (v and "gm_dia_h" or "gm_dia")) end
    return t
end
function ns.GemIce(t, hot) local c = hot and GOLD or ICE; t:SetVertexColor(c[1], c[2], c[3], 1) end

----------------------------------------------------------------------
-- 내 발밑 거리 숫자: 아래 밑줄을 작은 보석 줄로 (가까움 초록 · 중간 금 · 멂 빨강 · 안 닿음 빈 수정)
----------------------------------------------------------------------
-- 액션바까지 보석 모던일 때만
function ns.GemLook()
    local d = ns.db and ns.db.abar
    return ns.GemOn() and d and d.on and d.style == "wing" and true or false
end
-- 거리를 위쪽 대상 줄에 보여 줄지 (전투 시간 모드는 발밑 그대로)
function ns.GemDistUp()
    local d = ns.db
    return d and ns.GemLook() and d.abar.laTop and not d.centerTime and d.gemDist ~= "foot" and true or false
end
-- 지금 잰 거리 글자 ("28m" · "35m+") · 없으면 nil
function ns.GemDistText()
    local c = ns.hudCenter
    if not (ns.GemDistUp() and c and c:IsShown()) then return nil end
    local ok, t = pcall(function()
        local a, b = c.text:GetText() or "", c.unitm:GetText() or ""
        return (a:match("^%d+$") and b ~= "") and (a .. b) or false
    end)
    return ok and t or nil
end
function ns.GemDist(parent, anchor, y)
    local L = CreateFrame("Frame", nil, parent)
    L:SetSize(132, 21); L:SetPoint("CENTER", anchor, "TOP", 0, y - 3)
    local fr = L:CreateTexture(nil, "BORDER"); fr:SetAllPoints()
    local clip = CreateFrame("Frame", nil, L); clip:SetClipsChildren(true); clip:SetPoint("CENTER"); clip:SetSize(2, 21)
    local fill = clip:CreateTexture(nil, "ARTWORK"); fill:SetSize(132, 21); fill:SetPoint("CENTER", L, "CENTER")
    local FULL = 132 * 0.8488
    L.w, L.to = 2, 2
    local function Step(s, el)
        s.w = s.to + (s.w - s.to) * math.exp(-el * 9)
        if math.abs(s.w - s.to) < 0.4 then s.w = s.to; s:SetScript("OnUpdate", nil) end
        clip:SetWidth(math.max(0.5, s.w))
    end
    function L:Set(n, _, far)
        local k = n <= 1 and "green" or (n == 2 and "gold" or "red")
        if far or n == 0 then k = "blue" end
        if k ~= self.k then
            self.k = k
            fr:SetTexture(M .. "gm_bar_" .. k); fill:SetTexture(M .. "gm_fill_" .. k)
            fr:SetDesaturated(far or n == 0)
        end
        clip:SetShown(n > 0 and not far)
        local w = FULL * math.min(1, n / 3)
        if w ~= self.to then self.to = w; self:SetScript("OnUpdate", Step) end
    end
    return L
end

----------------------------------------------------------------------
-- 미니맵 테
----------------------------------------------------------------------
function ns.GemMap(skin)
    local w = Minimap:GetWidth() or 170
    local f = CreateFrame("Frame", nil, skin); f:SetAllPoints(Minimap); f:SetFrameLevel(skin:GetFrameLevel() + 1)
    local t = f:CreateTexture(nil, "OVERLAY"); t:SetTexture(M .. "gm_ring"); t:SetPoint("CENTER")
    local s = w * 512 / 380; t:SetSize(s, s)
    Minimap:HookScript("OnSizeChanged", function(_, nw) if nw and nw > 0 then t:SetSize(nw * 512 / 380, nw * 512 / 380) end end)
    return w * (0.93 * 512 / 380 - 1) / 2   -- 테가 지도 밖으로 나온 길이
end

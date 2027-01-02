-- LeelUI / HudLine.lua
-- HUD 모양 "빛 한 줄": 틀 · 얼굴 없이 큰 숫자와 빛나는 가는 선만 (가장 단순한 모양)
--   체력을 따라 움직이는 법은 초승달(HudMoon.lua)과 같아요 · ns.db.hudShape = "line"

local _, ns = ...
local C = ns.C
local S = ns.HudSkin

local LEN, TH, Y = 300, 7, -57      -- 선 길이 · 굵기 · 가운데 높이 (막대가 아니라 빛이라 굵기는 고정)
local PY = -71                      -- 마나 선 높이
local GLOW = 120                    -- 빛 그림 크기
local M = ns.MEDIA
local FONT = M .. "Rajdhani-Bold.ttf"

-- 바깥쪽 색 → 끝 색
local ROSE = { { 1, 0.14, 0.42 }, { 1, 0.50, 0.66 } }
local RED  = { { 1, 0.08, 0.13 }, { 1, 0.46, 0.38 } }
local MINT = { { 0.08, 0.80, 0.50 }, { 0.50, 1, 0.78 } }
local GRAY = { { 0.45, 0.45, 0.48 }, { 0.78, 0.78, 0.80 } }

local function Color(f)
    if f.unit ~= "target" then return ROSE end
    if f.isPv then return RED end
    if f.tapped then return GRAY end
    local ok, fr = pcall(UnitIsFriend, "player", "target")
    if ok and not ns.IsSecret(fr) and fr then return MINT end
    return RED
end

local function Grad(tex, l, r, mir, a1, a2)
    if mir then l, r, a1, a2 = r, l, a2, a1 end
    if not (CreateColor and pcall(tex.SetGradient, tex, "HORIZONTAL", CreateColor(l[1], l[2], l[3], a1), CreateColor(r[1], r[2], r[3], a2))) then
        tex:SetVertexColor(r[1], r[2], r[3], a2)
    end
end
local W = { 1, 1, 1 }

-- 빛나는 선 하나 (체력 · 마나가 같이 써요) · k = 빛 크기 배율
local function Light(m, th, k, mir)
    local A, B = mir and "RIGHT" or "LEFT", mir and "LEFT" or "RIGHT"   -- A = 바깥쪽 · B = 가운데 쪽
    local o = {}
    local lv = m:GetFrameLevel()
    -- 빈 부분은 머리카락 같은 선만
    o.track = m:CreateTexture(nil, "BACKGROUND")
    o.track:SetTexture(ns.WHITE); o.track:SetVertexColor(0.78, 0.78, 0.80, 0.45); o.track:SetHeight(1.6)
    o.track:SetPoint("LEFT"); o.track:SetPoint("RIGHT")
    o.bar = CreateFrame("StatusBar", nil, m)
    o.bar:SetHeight(th); o.bar:SetPoint("LEFT"); o.bar:SetPoint("RIGHT"); o.bar:SetFrameLevel(lv + 2)
    o.bar:SetStatusBarTexture(M .. "line_fill"); o.bar:SetReverseFill(mir and true or false)
    o.bar:SetMinMaxValues(0, 1); o.bar:SetValue(1)
    local fill = o.bar:GetStatusBarTexture()
    -- 밝은 바닥에서도 색이 살게 선 바로 뒤에 부드러운 어두운 띠 (남은 부분만 · 빈 부분은 회색 줄 하나만)
    o.back = m:CreateTexture(nil, "BACKGROUND", nil, -3)
    o.back:SetTexture(M .. "line_core"); o.back:SetVertexColor(0, 0, 0, 0.55)
    o.back:SetPoint("LEFT", fill, "LEFT"); o.back:SetPoint("RIGHT", fill, "RIGHT"); o.back:SetHeight(th * 2.4 + 8)
    -- 둘레 빛: 둥근 빛 그림을 반씩 잘라 양 끝에, 가운데는 늘려서
    local gf = CreateFrame("Frame", nil, m); gf:SetAllPoints(); gf:SetFrameLevel(lv)
    local g = GLOW * k
    local function Glow(l, r, w)
        local t = gf:CreateTexture(nil, "ARTWORK")
        t:SetTexture(M .. "line_glow"); t:SetTexCoord(l, r, 0, 1); t:SetBlendMode("ADD")
        t:SetHeight(g); if w then t:SetWidth(w) end
        return t
    end
    local gl, gm, gr = Glow(0, 0.5, g / 2), Glow(0.499, 0.501), Glow(0.5, 1, g / 2)
    gl:SetPoint("RIGHT", fill, "LEFT"); gr:SetPoint("LEFT", fill, "RIGHT")
    gm:SetPoint("LEFT", fill, "LEFT"); gm:SetPoint("RIGHT", fill, "RIGHT")
    -- 하얗게 달아오른 심지 (끝으로 갈수록 밝게) · 끝의 십자 반짝임
    local fx = CreateFrame("Frame", nil, m); fx:SetAllPoints(); fx:SetFrameLevel(lv + 4)
    o.core = fx:CreateTexture(nil, "ARTWORK"); o.core:SetTexture(M .. "line_core"); o.core:SetAllPoints(fill)
    Grad(o.core, W, W, mir, 0.30, 0.95)
    o.tip = fx:CreateTexture(nil, "OVERLAY"); o.tip:SetTexture(M .. "line_tip"); o.tip:SetBlendMode("ADD")
    o.tip:SetSize(g, g); o.tip:SetPoint("CENTER", fill, B)
    o.fill, o.gf, o.fx = fill, gf, fx
    function o:Paint(a, b)
        Grad(fill, a, b, mir, 1, 1)
        Grad(gm, a, b, mir, 1, 1)
        local e, t = mir and gr or gl, mir and gl or gr
        e:SetVertexColor(a[1], a[2], a[3], 1); t:SetVertexColor(b[1], b[2], b[3], 1)
        self.tip:SetVertexColor(b[1] * 0.55 + 0.45, b[2] * 0.55 + 0.45, b[3] * 0.55 + 0.45, 1)
    end
    return o, A, B
end

local function Build(f)
    local mir = f.mirrored
    local sx = mir and -1 or 1
    local m = CreateFrame("Frame", nil, f)
    m:SetSize(LEN, TH)
    m:SetFrameLevel(f:GetFrameLevel() + 1)
    local o, A, B = Light(m, TH, 1, mir)
    m:SetPoint(A, f, "TOP" .. A, 0, Y)
    m.o, m.bar = o, o.bar
    local fill, fx = o.fill, o.fx

    -- 밝은 땅 위에서도 빛이 살게 넓고 옅은 그늘
    local sh = m:CreateTexture(nil, "BACKGROUND", nil, -4)
    sh:SetTexture(M .. "soft_glow"); sh:SetVertexColor(0, 0, 0, 0.62)
    sh:SetPoint("CENTER", m, "CENTER", -20 * sx, 8); sh:SetSize(LEN + 190, 150)

    m.ghost = CreateFrame("StatusBar", nil, m)
    m.ghost:SetHeight(TH * 0.72); m.ghost:SetPoint("LEFT"); m.ghost:SetPoint("RIGHT"); m.ghost:SetFrameLevel(m:GetFrameLevel() + 1)
    m.ghost:SetStatusBarTexture(M .. "line_fill"); m.ghost:SetReverseFill(mir and true or false)
    m.ghost:SetMinMaxValues(0, 1); m.ghost:SetValue(1); m.ghost:SetAlpha(0.9)

    -- 받을 치유
    m.heal = CreateFrame("StatusBar", nil, m)
    m.heal:SetSize(LEN, TH * 0.72); m.heal:SetPoint(A, fill, B); m.heal:SetFrameLevel(m:GetFrameLevel() + 2)
    m.heal:SetReverseFill(mir and true or false)
    m.heal:SetStatusBarTexture(M .. "line_fill"); m.heal:SetStatusBarColor(0.50, 1, 0.82, 0.8)
    m.heal:SetMinMaxValues(0, 1); m.heal:SetValue(0)
    local hm = m.heal:CreateMaskTexture()
    hm:SetTexture(ns.WHITE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); hm:SetAllPoints(m)
    m.heal:GetStatusBarTexture():AddMaskTexture(hm)

    -- 끝에서 흩날리는 빛 가루 (선에 바짝 붙여서만 · 숫자 옆으로 떠오르면 마침표처럼 보여요)
    m.dust = {}
    local dm = fx:CreateMaskTexture()   -- 체력이 적을 때 선 바깥으로 안 나가게
    dm:SetTexture(ns.WHITE, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    dm:SetPoint("TOPLEFT", m, "TOPLEFT", 0, 10); dm:SetPoint("BOTTOMRIGHT", m, "BOTTOMRIGHT", 0, -10)
    for i = 1, 6 do
        local d = fx:CreateTexture(nil, "OVERLAY", nil, 1)
        d:SetTexture(M .. "circle"); d:SetBlendMode("ADD"); d:SetSize(1.7 + (i % 3) * 0.4, 1.7 + (i % 3) * 0.4)
        d:SetPoint("CENTER", fill, B, -(4 + i * 7) * sx, (i % 2 == 0) and 4 or -4); d:SetAlpha(0); d:AddMaskTexture(dm)
        local ag = d:CreateAnimationGroup(); ag:SetLooping("REPEAT")
        local T = 2.0 + (i * 0.37) % 1.1
        local tr = ag:CreateAnimation("Translation"); tr:SetOffset(-(22 + i * 6) * sx, (i % 2 == 0) and 2.5 or -2.5); tr:SetDuration(T); tr:SetStartDelay(i * 0.31)
        local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(0.95); a1:SetDuration(T * 0.3); a1:SetStartDelay(i * 0.31)
        local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(0.95); a2:SetToAlpha(0); a2:SetDuration(T * 0.7); a2:SetStartDelay(i * 0.31 + T * 0.3)
        d.ag = ag; m.dust[i] = d
    end
    -- 끝 빛은 천천히 숨 쉬어요
    m.tipAg = o.tip:CreateAnimationGroup(); m.tipAg:SetLooping("BOUNCE")
    local ta = m.tipAg:CreateAnimation("Alpha"); ta:SetFromAlpha(1); ta:SetToAlpha(0.72); ta:SetDuration(1.1); ta:SetSmoothing("IN_OUT")

    -- 맞았을 때 살짝 · 위험할 때 붉은 숨
    m.hit = fx:CreateTexture(nil, "ARTWORK", nil, 1)
    m.hit:SetTexture(M .. "line_fill"); m.hit:SetBlendMode("ADD"); m.hit:SetAllPoints(fill); m.hit:SetAlpha(0)
    m.hitAg = m.hit:CreateAnimationGroup()
    local h = m.hitAg:CreateAnimation("Alpha"); h:SetFromAlpha(0.45); h:SetToAlpha(0); h:SetDuration(0.25); h:SetSmoothing("OUT")
    m.low = o.gf:CreateTexture(nil, "BACKGROUND")
    m.low:SetTexture(M .. "soft_glow"); m.low:SetBlendMode("ADD"); m.low:SetVertexColor(1, 0.10, 0.16, 1)
    m.low:SetPoint("TOPLEFT", -40, 34); m.low:SetPoint("BOTTOMRIGHT", 40, -34); m.low:Hide()
    m.lowAg = m.low:CreateAnimationGroup(); m.lowAg:SetLooping("BOUNCE")
    local l = m.lowAg:CreateAnimation("Alpha"); l:SetFromAlpha(0.9); l:SetToAlpha(0.15); l:SetDuration(0.45); l:SetSmoothing("IN_OUT")

    m.tx = CreateFrame("Frame", nil, m)
    m.tx:SetAllPoints(); m.tx:SetFrameLevel(m:GetFrameLevel() + 8)
    m:SetScript("OnShow", function() m.tipAg:Play(); for _, d in ipairs(m.dust) do d.ag:Play() end end)
    m:SetScript("OnHide", function() m.tipAg:Stop(); for _, d in ipairs(m.dust) do d.ag:Stop() end end)
    m:Hide()
    return m
end

-- 마나 · 기력 · 분노: 원래 줄 위에 가는 빛 선을 얹고 원래 줄은 투명하게
--   host = 원래 줄 (보이고 숨는 건 그대로 따라가요) · src = 값이 들어가는 상태 바
--   host 는 투명하게 해 두니 그 부모에 붙여요: 창 전체가 투명해지면 (로아식 · 모던 화면 · 비전투 흐리게) 같이 사라져요
local function PowerLight(f, host, src, colorObj, colorFn, th, k)
    local p = CreateFrame("Frame", nil, host:GetParent() or f)
    p:SetAllPoints(host); p:SetFrameLevel(host:GetFrameLevel() + 3)
    host:HookScript("OnShow", function() if f.powerShow then f.powerShow(f) end end)
    host:HookScript("OnHide", function() p:Hide() end)
    local o = Light(p, th or 3, k or 0.55, f.mirrored)
    p.o = o
    o.track:SetVertexColor(1, 1, 1, 0.24)
    Grad(o.core, W, W, f.mirrored, 0.12, 0.70)   -- 마나는 심지를 덜 하얗게 (파란색이 살게)
    local function Paint(_, r, g, b)
        if type(r) ~= "number" or ns.IsSecret(r) then return end
        o:Paint({ r * 0.5, g * 0.7, b }, { r * 0.75 + 0.10, g * 0.75 + 0.28, b * 0.75 + 0.25 })
    end
    hooksecurefunc(colorObj, colorFn, Paint)
    hooksecurefunc(src, "SetMinMaxValues", function(_, a, b) S.Put(o.bar, "SetMinMaxValues", a, b) end)
    hooksecurefunc(src, "SetValue", function(_, v)
        S.Put(o.bar, "SetValue", v)
        p.val = v
        if f.powerShow then f.powerShow(f) end
    end)
    p.val = src:GetValue()
    local a, b = src:GetMinMaxValues()
    pcall(o.bar.SetMinMaxValues, o.bar, a, b); pcall(o.bar.SetValue, o.bar, src:GetValue())
    Paint(nil, C.mana and C.mana[1] or 0.24, C.mana and C.mana[2] or 0.48, C.mana and C.mana[3] or 1)
    p:Hide()
    return p
end

-- 자원 선 보이기: 0 이면 숨겨요 (빈 줄에 반짝임만 남지 않게)
--   대상의 분노는 게임이 숫자를 숨기면 0 인지 알 수 없어서, 그때는 줄과 숫자를 같이 숨겨요
local function PowerShow(f)
    if not f.lineOn then return end
    for _, k in ipairs({ "power", "tpower" }) do
        local host = f[k]
        local p = host and host.leelLight
        if p then
            local v = p.val
            local hide = false
            if ns.IsSecret(v) then
                if k == "tpower" and not f.isPv then
                    local ok, t = pcall(UnitPowerType, "target")
                    hide = ok and not ns.IsSecret(t) and t == 1
                end
            else hide = (tonumber(v) or 0) <= 0 end
            p:SetShown(not hide and host:IsShown() and ns.HudPow(f.unit, "showPow") and true or false)
            if k == "tpower" and f.tpowerText then f.tpowerText:SetAlpha((not hide and ns.HudPow(f.unit, "showPowTx")) and 1 or 0) end
        end
    end
end

-- 타들어가는 심지: 빠질 때는 끝에서부터 불꽃이 타들어오고, 찰 때는 불꽃이 선을 밝히며 나가요
--   게임이 체력 숫자를 숨겨도 돼요. '바뀐 구간'의 양 끝은 안 보이는 바 두 개(지금 · 직전)의 끝에 걸어 두고,
--   그 구간 안에서 몇 % 지점인지만 우리가 움직여요 (숫자 계산 없음)
--   빠졌는지 찼는지는 맞음 · 치유 신호로 알아요 (숫자를 알 수 있으면 비교해서)
local EMBER = { 1, 0.59, 0.24 }
local T_BURN, T_LIT = 0.70, 0.60
local function Fuse(f, m)
    local mir = f.mirrored
    local sx = mir and -1 or 1
    local B, A = mir and "LEFT" or "RIGHT", mir and "RIGHT" or "LEFT"
    local lv = m:GetFrameLevel()
    local TH, k = m.th or TH, m.k or 1
    m.bar:SetFrameLevel(lv + 3); m.heal:SetFrameLevel(lv + 3)
    local fill = m.bar:GetStatusBarTexture()
    -- 안 보이는 자: now = 지금 체력 · m.ghost = 바뀌기 직전 체력
    m.ghost:SetAlpha(0)
    m.now = CreateFrame("StatusBar", nil, m)
    m.now:SetAllPoints(); m.now:SetStatusBarTexture(ns.WHITE); m.now:SetReverseFill(mir and true or false)
    m.now:SetMinMaxValues(0, 1); m.now:SetValue(1); m.now:SetAlpha(0)
    local eNow, eOld = m.now:GetStatusBarTexture(), m.ghost:GetStatusBarTexture()

    -- from 의 끝 → to 의 끝까지 걸친 구간 바 (값 0~1 은 우리가 정해요)
    local function Span(from, to, h, level)
        local b = CreateFrame("StatusBar", nil, m)
        b:SetHeight(h); b:SetPoint(A, from, B); b:SetPoint(B, to, B)
        b:SetFrameLevel(lv + level)
        b:SetStatusBarTexture(M .. "line_fill"); b:SetReverseFill(mir and true or false)
        b:SetMinMaxValues(0, 1); b:SetValue(0); b:Hide()
        return b
    end
    m.trail = Span(eNow, eOld, 3 * math.max(0.7, k), 1); m.trail:SetStatusBarColor(1, 0.42, 0.14, 0.95)    -- 불꽃이 지나간 자리
    m.lost = Span(eNow, eOld, TH * 0.72, 2)                                              -- 아직 안 탄 잃은 부분
    m.litb = Span(fill, eNow, TH, 4)                                                     -- 새로 밝혀지는 부분
    Grad(m.litb:GetStatusBarTexture(), { 1, 0.62, 0.42 }, { 1, 0.95, 0.80 }, mir, 1, 1)
    local lg = m.litb:CreateTexture(nil, "BACKGROUND")
    lg:SetTexture(M .. "line_glow"); lg:SetTexCoord(0.499, 0.501, 0, 1); lg:SetBlendMode("ADD"); lg:SetVertexColor(1, 0.55, 0.35, 0.9)
    lg:SetHeight(GLOW * k); lg:SetPoint("LEFT", m.litb:GetStatusBarTexture(), "LEFT"); lg:SetPoint("RIGHT", m.litb:GetStatusBarTexture(), "RIGHT")
    -- 다 찬 뒤: 금빛에서 제 색으로
    m.hot = CreateFrame("Frame", nil, m); m.hot:SetAllPoints(); m.hot:SetFrameLevel(lv + 5); m.hot:SetAlpha(0)
    local hot = m.hot:CreateTexture(nil, "ARTWORK")
    hot:SetTexture(M .. "line_fill"); hot:SetHeight(TH); hot:SetPoint(A, eOld, B); hot:SetPoint(B, eNow, B)
    Grad(hot, { 1, 0.62, 0.42 }, { 1, 0.95, 0.80 }, mir, 1, 1)

    local function Spark(at, back)
        local s = CreateFrame("Frame", nil, m)
        s:SetAllPoints(); s:SetFrameLevel(lv + 6); s:SetAlpha(0)
        local function Star(sz, r, g, b)
            local t = s:CreateTexture(nil, "ARTWORK")
            t:SetTexture(M .. "line_tip"); t:SetBlendMode("ADD"); t:SetVertexColor(r, g, b, 1)
            t:SetSize(sz, sz); t:SetPoint("CENTER", at, B)
        end
        Star(120 * k, EMBER[1], EMBER[2], EMBER[3]); Star(50 * k, 1, 1, 1)
        s.ags = {}
        for i = 1, 8 do
            local d = s:CreateTexture(nil, "OVERLAY")
            d:SetTexture(M .. "circle"); d:SetBlendMode("ADD"); d:SetVertexColor(1, 0.68, 0.32, 1); d:SetSize(2.2, 2.2)
            d:SetPoint("CENTER", at, B)
            local ag = d:CreateAnimationGroup(); ag:SetLooping("REPEAT")
            local T = 0.30 + (i % 4) * 0.05
            local tr = ag:CreateAnimation("Translation")
            tr:SetOffset(k * back * sx * (10 + (i * 11) % 20), ((i % 2 == 0) and 1 or -1) * k * (3 + (i * 7) % 11)); tr:SetDuration(T); tr:SetStartDelay(i * 0.04)
            local al = ag:CreateAnimation("Alpha"); al:SetFromAlpha(1); al:SetToAlpha(0); al:SetDuration(T); al:SetStartDelay(i * 0.04)
            s.ags[i] = ag
        end
        function s:On(on)
            if (self.on or false) == on then return end
            self.on = on
            for _, g in ipairs(self.ags) do if on then g:Play() else g:Stop() end end
            self:SetAlpha(on and 1 or 0)
        end
        return s
    end
    m.burn = Spark(m.lost:GetStatusBarTexture(), 1)
    m.lit = Spark(m.litb:GetStatusBarTexture(), -1)

    local function Raw(b, v) pcall(b.SetValue, b, v) end
    local function Stop()
        m:SetScript("OnUpdate", nil); m.job = nil
        m.burn:On(false); m.lit:On(false); m.hot:SetAlpha(0)
        m.trail:Hide(); m.lost:Hide(); m.litb:Hide(); m.o.tip:Show()
    end
    -- 지금 체력(tv)에 모두 맞추고 끝냄 · ease = 큰 바만 부드럽게
    local function Settle(ease)
        Stop()
        Raw(m.now, m.tv); Raw(m.ghost, m.tv); m.sv = m.tv
        if ease then S.Put(m.bar, "SetValue", m.tv) else Raw(m.bar, m.tv) end
    end
    function m.snap()
        m.wait, m.sig = nil, nil
        m.lastMax = m.maxv
        Settle(false)
        pcall(m.bar.SetToTargetValue, m.bar)
    end
    local function Tick(_, dt)
        local j = m.job
        if not j then return Stop() end
        j.t = j.t + dt
        if j.loss then
            local k = math.min(1, j.t / T_BURN)
            m.lost:SetValue(1 - k)
            j.r = (1 - k) + (j.r - (1 - k)) * math.exp(-dt * 4.5)     -- 지나간 자리는 늦게 식어요
            m.trail:SetValue(j.r)
            if k >= 1 then m.burn:On(false); if j.r < 0.03 then Settle(false) end
            else m.burn:SetAlpha(math.min(1, (1 - k) * 6)) end
        else
            local k = math.min(1, j.t / T_LIT)
            if k < 1 then m.litb:SetValue(k)
            elseif not j.full then
                j.full = true
                Raw(m.bar, m.tv); m.litb:Hide(); m.lit:On(false); m.o.tip:Show(); m.hot:SetAlpha(1)
            else
                local a = 1 - (j.t - T_LIT) / 0.45
                if a <= 0 then Settle(false) else m.hot:SetAlpha(a) end
            end
        end
    end
    local function Start(loss, prev)
        -- 타는 중에 또 맞으면: 앞쪽이면 그대로 이어 타고, 거의 다 탔으면 새 구간으로
        local j = m.job
        if loss and j and j.loss and j.t < T_BURN * 0.5 then
            Raw(m.now, m.tv); S.Put(m.bar, "SetValue", m.tv)
            return
        end
        if j then Raw(m.ghost, prev); m.sv = prev; if not j.loss then Raw(m.bar, prev) end end
        Stop()
        Raw(m.now, m.tv)
        m.job = { loss = loss, t = 0, r = 1 }
        if loss then
            S.Put(m.bar, "SetValue", m.tv)
            m.lost:SetValue(1); m.trail:SetValue(1); m.lost:Show(); m.trail:Show(); m.burn:On(true)
        else
            m.litb:SetValue(0); m.litb:Show(); m.lit:On(true); m.o.tip:Hide()
        end
        m:SetScript("OnUpdate", Tick)
    end
    function m.onValue(v)
        local mx = m.maxv
        for _, b in ipairs({ m.now, m.ghost }) do pcall(b.SetMinMaxValues, b, 0, mx) end
        local prev = m.tv
        m.tv = v
        if not m:IsVisible() then return m.snap() end
        if not ns.IsSecret(v) and not ns.IsSecret(mx) and not ns.IsSecret(prev) then
            if m.lastMax ~= mx or not prev then return m.snap() end
            if v == prev then return end
            if math.abs(v - prev) / math.max(1, mx) <= 0.015 then
                if not m.job then Settle(true) else Raw(m.now, v); if m.job.loss then Raw(m.bar, v) end end
                return
            end
            return Start(v < prev, prev)
        end
        -- 숨긴 값: 신호가 같이 오는지 아주 잠깐 기다렸다가 정해요
        if m.wait then return end
        m.wait = true
        C_Timer.After(0.04, function()
            if not m.wait then return end
            m.wait = nil
            local sig = m.sig
            m.sig = nil
            if sig and GetTime() - sig.t < 0.3 then
                Start(sig.loss, prev)
            elseif m.job then
                Raw(m.now, m.tv); if m.job.loss then S.Put(m.bar, "SetValue", m.tv) end
            else Settle(true) end
        end)
    end
    function m.signal(loss)
        m.sig = { loss = loss, t = GetTime() }
    end
end

local function Paint(f)
    local m, c = f.lineSk, Color(f)
    local a, b = c[1], c[2]
    m.o:Paint(a, b)
    m.lost:SetStatusBarColor(b[1] * 0.6 + 0.36, b[2] * 0.6 + 0.30, b[3] * 0.6 + 0.30, 1)
    m.hit:SetVertexColor(b[1], b[2], b[3], 1); m.hit:SetAlpha(0)   -- 색을 칠하면 투명도가 1로 돌아가서 다시 꺼 둬요
    f.hpPct:SetTextColor(b[1] * 0.7 + 0.3, b[2] * 0.7 + 0.3, b[3] * 0.7 + 0.3)
end

-- 숫자 크게 바깥쪽 · 그 옆 위에 이름, 아래에 %
function ns.HudLineText(f)
    if not (f and f.lineOn) then return end
    local A, B, s = "LEFT", "RIGHT", 1
    if f.mirrored then A, B, s = "RIGHT", "LEFT", -1 end
    -- 글씨 크기를 바꿔도 숫자와 % 의 밑줄을 선 바로 위에 맞춰요 (글꼴 밑 여백 = 크기의 0.34)
    local _, hs = f.hpValue:GetFont(); hs = tonumber(hs) or 52
    local _, ps = f.hpPct:GetFont(); ps = tonumber(ps) or 22
    f.hpValue:ClearAllPoints(); f.hpValue:SetPoint("BOTTOM" .. A, f, "TOP" .. A, 0, -41.5 - 0.34 * hs)
    f.hpPct:ClearAllPoints(); f.hpPct:SetPoint("BOTTOM" .. A, f.hpValue, "BOTTOM" .. B, 17 * s, 0.34 * (hs - ps))
    f.name:ClearAllPoints(); f.name:SetPoint("BOTTOM" .. A, f.hpPct, "TOP" .. A, 0, 3 - 0.22 * ps)
    if f.state then f.state:ClearAllPoints(); f.state:SetPoint("BOTTOM" .. A, f.hpPct, "BOTTOM" .. A, 0, 2) end
    -- "LV" 글씨 없이 숫자만
    f.lv:ClearAllPoints(); f.lv:SetPoint("BOTTOM" .. A, f.name, "BOTTOM" .. B, 9 * s, -2)
end

-- 나머지 줄 자리 (마나 · 드루이드 마나 · 대상 자원 · 휴식 Zz)
--   토템 단추처럼 잠긴 단추가 붙어 있는 줄은 전투 중에 못 움직여요 (시도만 해도 '차단' 알림)
--   → 전투 중이면 건너뛰고, 전투가 끝나면 한 번 다시 맞춰요
local Lines
local function Locked(fr, f)
    if not InCombatLockdown() then return false end
    local ok, p = pcall(fr.IsProtected, fr)
    if ok and not p then return false end
    ns:RunOutOfCombat("hudLines" .. tostring(f.unit), function() Lines(f, f.lineOn and true or false) end)
    return true
end
Lines = function(f, on)
    pcall(function()
        if f.manaLine then
            local a, rel, ra, x, y = f.manaLine:GetPoint()
            local want = on and 0 or 108
            if a and x ~= want and not Locked(f.manaLine, f) then f.manaLine:SetPoint(a, rel, ra, want, y) end
        end
        if on and f.power and not Locked(f.power, f) then
            f.power:ClearAllPoints(); f.power:SetPoint("LEFT", f, "TOPLEFT", 0, PY)
        end
        if f.tpower then
            if on then
                local a = ns.HudTextAdd and ns.HudTextAdd(f.unit, "bar") or 0
                f.tpowX, f.tpowY = 96, -7 - math.floor(a / 2 + 0.5) + a   -- 체력 바 두께 설정과 상관없이 같은 높이
            else f.tpowX, f.tpowY = nil, nil end
            if not f.isPv and not Locked(f.tpower, f) then
                f.tpower:ClearAllPoints()
                f.tpower:SetPoint("TOPRIGHT", f.hp, "BOTTOMRIGHT", f.tpowX or -16, (f.tpowY or -8) - (ns.ComboShift or 0))
            end
        end
        -- 자원 숫자: 끝 반짝임과 안 겹치게 조금 더 띄워요 · 대상 "마나" 글씨는 숨김 (색으로 알 수 있어요)
        if f.powerText then f.powerText:ClearAllPoints(); f.powerText:SetPoint("LEFT", f.power, "RIGHT", on and 17 or 10, on and -2.5 or 0) end
        if f.tpowerText then f.tpowerText:ClearAllPoints(); f.tpowerText:SetPoint("RIGHT", f.tpower, "LEFT", on and -17 or -8, on and 0 or -1) end
        if on and f.tpowerLabel then f.tpowerLabel:SetAlpha(0) end
        if f.restBadge then
            f.restBadge:ClearAllPoints()
            if on then f.restBadge:SetPoint("CENTER", f, "TOPLEFT", -26, -32)
            else f.restBadge:SetPoint("CENTER", f.portrait, "TOPLEFT", 6, -6) end
        end
    end)
end

local function Font(fs)
    if not fs then return end
    local _, size = fs:GetFont()
    fs:SetFont(FONT, size or 16, "")
    fs:SetShadowColor(0, 0, 0, 0.55); fs:SetShadowOffset(0, -1)   -- 옆으로 밀리면 두 겹처럼 보여서 바로 아래로만
end

local function Sync(f)
    local m = f and f.lineSk
    if not (m and f.lineOn) then return end
    Lines(f, true)
    f.portrait:SetAlpha(0)
    if f.cls then f.cls:SetAlpha(0) end
    if f.lvLabel then f.lvLabel:SetAlpha(0) end
    for _, k in ipairs({ "hpValue", "hpPct", "lv", "powerText", "manaText", "tpowerText" }) do Font(f[k]) end
    -- 원래 자원 줄은 투명하게, 빛 선으로
    for _, k in ipairs({ "power", "tpower" }) do
        local p = f[k] and f[k].leelLight
        if p then f[k]:SetAlpha(0) end
    end
    f.powerShow = PowerShow
    PowerShow(f)
    Paint(f)
    ns.HudLineText(f)
    -- 이름: 직업 색을 반만 섞어 밝게 (어두운 직업 색도 읽히게) · 레벨은 금빛
    local side = (f.unit == "target") and "target" or "player"
    local cc = not f.isPv and ns.HudClassColorOf and ns.HudClassColorOf(side)
    if cc then f.name:SetTextColor(cc[1] * 0.45 + 0.55, cc[2] * 0.45 + 0.55, cc[3] * 0.45 + 0.55) end
    if side == "player" then f.lv:SetTextColor(1, 0.886, 0.627) end
end

-- 끌 때: 옮긴 글씨 · 줄을 처음 자리로
local function Undo(f)
    Lines(f, false)
    if f.lvLabel then f.lvLabel:SetAlpha(1) end
    for _, k in ipairs({ "power", "tpower" }) do if f[k] and f[k].leelLight then f[k].leelLight:Hide() end end
    if f.state then f.state:ClearAllPoints(); f.state:SetPoint("CENTER", f.hp, "CENTER", 0, 0) end
    f.lv:ClearAllPoints()
    if f.mirrored then f.lv:SetPoint("BOTTOMRIGHT", f.name, "BOTTOMLEFT", -10, 0)
    else f.lv:SetPoint("BOTTOMLEFT", f.lvLabel, "BOTTOMRIGHT", 3, -1) end
    for _, k in ipairs({ "hpValue", "hpPct" }) do f[k]:SetShadowOffset(1, -1) end
    for _, k in ipairs({ "lv", "powerText", "manaText", "tpowerText" }) do
        if f[k] then f[k]:SetShadowColor(0, 0, 0, 0.6); f[k]:SetShadowOffset(0, -2) end
    end
end

function ns.HudLineApply(f)
    if not (f and f.hp and f.portrait) then return end
    local on = ns.db and ns.db.hudShape == "line" or false
    if on == (f.lineOn or false) then
        if on then Sync(f) end
        return
    end
    if on and not f.lineSk then
        f.lineSk = Build(f); Fuse(f, f.lineSk); S.Hook(f, f.lineSk, "lineOn"); S.Inherit(f, f.lineSk)
        f.lineSk.tv = f.hp.bar:GetValue()
        if f.power then f.power.leelLight = PowerLight(f, f.power, f.power.bar, f.power.fill, "SetVertexColor") end
        if f.tpower then f.tpower.leelLight = PowerLight(f, f.tpower, f.tpower, f.tpower, "SetStatusBarColor") end
    end
    local m = f.lineSk
    f.lineOn = on
    if on then
        f.lineBase = f.hpBase; f.hpBase = { 52, 22 }
        f.hpValue:SetParent(m.tx); f.hpPct:SetParent(m.tx)
        f.hpValue:SetTextColor(1, 1, 1)
        f.hp:SetAlpha(1)      -- 고리가 0으로 바꿔요
        m:Show(); m.snap()
    else
        m:Hide(); m:SetAlpha(1); S.Low(m, false)
        f.hpBase = f.lineBase or { 23, 15 }
        Undo(f)
        S.Restore(f)
    end
    ns.ApplyHpTextSize(f)
end

----------------------------------------------------------------------
-- 소환수 창 · 대상의 대상: 같은 모양의 작은 빛 한 줄
----------------------------------------------------------------------
-- 대상의 대상 높이: 디버프 한 줄 바로 아래 (있다 없다 하는 창이라 맨 아래에 둬요 · 없어도 빈틈이 안 생기게)
local function DebScale() return math.max(0.5, math.min(1.6, (tonumber(ns.TgtOpt("debScale")) or 100) / 100)) end
function ns.HudToTUp()
    if not (ns.db and ns.db.hudShape == "line") then return -8 end
    if ns.TgtOpt("debOff") then return 26 end                       -- 디버프를 껐으면 선 바로 아래
    local y = -10 - 36 * (DebScale() - 1)
    if ns.db.castStyle == "hud" then y = y - 34 end                 -- 시전 바 자리
    if ns.UsesCombo and ns.UsesCombo() and not ns.TgtOpt("comboOff") then y = y - 13 end
    return y
end

-- 처음 모습으로: 자리 · 글꼴 · 색을 직접 적어 둬요 (숨긴 글씨는 자리를 물어봐도 숨긴 값이 와서 되돌릴 수 없어요)
local function Back(fs, par, file, size, flag, c, ...)
    fs:SetParent(par)
    fs:ClearAllPoints(); fs:SetPoint(...)
    if not fs:SetFont(file, size, flag) then fs:SetFont(ns.FONT, size, flag) end
    fs:SetTextColor(c[1], c[2], c[3])
end
local function Small(fs, size)
    fs:SetFont(FONT, size, "")
    fs:SetShadowColor(0, 0, 0, 0.6); fs:SetShadowOffset(0, -1)
end
local function Shade(m, w, h, y)
    local sh = m:CreateTexture(nil, "BACKGROUND", nil, -4)
    sh:SetTexture(M .. "soft_glow"); sh:SetVertexColor(0, 0, 0, 0.5)
    sh:SetPoint("CENTER", 0, y); sh:SetSize(w, h)
end

local PLEN, PTH = 200, 5
local function PetBuild(f)
    local m = CreateFrame("Frame", nil, f)
    m:SetSize(PLEN, PTH); m:SetPoint("LEFT", f, "TOPLEFT", 0, -34); m:SetFrameLevel(f:GetFrameLevel() + 1)
    m.th, m.k, m.lowOn = PTH, 0.62, false
    m.o = Light(m, PTH, m.k, false); m.bar = m.o.bar
    Shade(m, PLEN + 120, 90, 6)
    m.ghost = CreateFrame("StatusBar", nil, m); m.ghost:SetAllPoints(); m.ghost:SetStatusBarTexture(ns.WHITE); m.ghost:SetMinMaxValues(0, 1)
    m.heal = CreateFrame("Frame", nil, m)
    Fuse(f, m)
    m.tx = CreateFrame("Frame", nil, m); m.tx:SetAllPoints(); m.tx:SetFrameLevel(m:GetFrameLevel() + 8)
    -- 만족도 점 (사냥꾼): 고리 색을 그대로 따라가요 · 불만이면 깜빡
    m.mood = m.tx:CreateTexture(nil, "OVERLAY"); m.mood:SetTexture(M .. "circle"); m.mood:SetSize(7, 7); m.mood:Hide()
    m.moodAg = m.mood:CreateAnimationGroup(); m.moodAg:SetLooping("BOUNCE")
    local a = m.moodAg:CreateAnimation("Alpha"); a:SetFromAlpha(1); a:SetToAlpha(0.2); a:SetDuration(0.5)
    m:Hide()
    return m
end
local function PetOn(f)
    if not f.lineSk then
        f.lineSk = PetBuild(f)
        S.Hook(f, f.lineSk, "lineOn"); S.Inherit(f, f.lineSk); f.lineSk.tv = f.hp.bar:GetValue()
        f.focus.leelLight = PowerLight(f, f.focus, f.focus, f.focus, "SetStatusBarColor", 2.4, 0.38)
        f.powerShow = function()
            local p = f.focus.leelLight
            local v = p and p.val
            if p then p:SetShown(f.lineOn and f.focus:IsShown() and (ns.IsSecret(v) or (tonumber(v) or 0) > 0) and true or false) end
        end
        local r, g, b = f.focus:GetStatusBarColor(); f.focus:SetStatusBarColor(r, g, b)
    end
    local m = f.lineSk
    if not f.lineOn then
        f.lineOn = true
        f.hpValue:SetParent(m.tx); f.hpPct:SetParent(m.tx)
        f.hpValue:SetTextColor(1, 1, 1)
        f.hp:SetAlpha(1)      -- 고리가 0으로 바꿔요
        m:Show(); m.snap()
    end
    -- 색은 늘 민트(우리 편) · 맞는 중인지는 방패 그림으로만 알려줘요
    local ok, st = pcall(UnitThreatSituation, "pet")
    local hot = ok and not ns.IsSecret(st) and type(st) == "number" and st >= 2 and not f.linePv
    local c = MINT
    m.o:Paint(c[1], c[2])
    m.lost:SetStatusBarColor(c[2][1] * 0.6 + 0.36, c[2][2] * 0.6 + 0.30, c[2][3] * 0.6 + 0.30, 1)
    local b = c[2]
    f.hpPct:SetTextColor(b[1] * 0.7 + 0.3, b[2] * 0.7 + 0.3, b[3] * 0.7 + 0.3)
    local okd, dead = pcall(UnitIsDead, "pet")
    m:SetAlpha((okd and not ns.IsSecret(dead) and dead and not f.linePv) and 0.5 or 1)
    -- 길이 · 글씨 (펫 설정의 "체력 바 길이" 도 따라가요)
    m:SetWidth(PLEN * math.max(50, math.min(160, tonumber(ns.PetOpt("barW")) or 100)) / 100)
    local _, ls = f.lv:GetFont()
    Small(f.hpValue, 30); Small(f.hpPct, 15); Small(f.lv, ls or 15)
    f.hpValue:ClearAllPoints(); f.hpValue:SetPoint("BOTTOMLEFT", f, "TOPLEFT", 0, -24.5 - 0.34 * 30)
    f.hpPct:ClearAllPoints(); f.hpPct:SetPoint("BOTTOMLEFT", f.hpValue, "BOTTOMRIGHT", 10, 0.34 * 15)
    f.name:ClearAllPoints(); f.name:SetPoint("BOTTOMLEFT", f.hpPct, "TOPLEFT", 0, 1)
    f.name:SetTextColor(0.90, 0.96, 0.93)
    f.lvLabel:SetAlpha(0)
    f.lv:ClearAllPoints(); f.lv:SetPoint("BOTTOMLEFT", f.name, "BOTTOMRIGHT", 7, -2); f.lv:SetTextColor(1, 0.886, 0.627)
    -- 상태 표시: 알약 · 글자 없이 선 끝 옆에 그림만 (칼 = 공격 중 · 방패 = 맞는 중) · 쓰러졌을 때만 글자
    local ch = f.chip
    if ch then
        if not ch.leelIcon then
            hooksecurefunc(ch, "Set", function(_, _, bg, fg) ch.lastBg, ch.lastFg = bg, fg end)
            local g = ch:CreateTexture(nil, "OVERLAY")
            g:SetSize(26, 26); g:SetPoint("LEFT", m, "RIGHT", 5, 0)
            local ag = g:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
            local a = ag:CreateAnimation("Alpha"); a:SetFromAlpha(1); a:SetToAlpha(0.6); a:SetDuration(0.8); a:SetSmoothing("IN_OUT")
            ch.leelIcon, ch.leelAg = g, ag
        end
        local gone = okd and not ns.IsSecret(dead) and dead and not f.linePv
        ch.bg:SetColor({ 0, 0, 0 }, 0)
        ch.fs:SetFont(ns.FONT, 14, ""); ch.fs:SetShadowColor(0, 0, 0, 0.8); ch.fs:SetShadowOffset(0, -1)
        ch.fs:SetTextColor(0.80, 0.79, 0.79)
        ch.fs:SetAlpha(gone and 1 or 0)
        ch.leelIcon:SetShown(not gone)
        local pic = hot and "pet_def" or "pet_atk"
        if ch.pic ~= pic then ch.pic = pic; ch.leelIcon:SetTexture(M .. pic) end
        ch.leelIcon:SetVertexColor(b[1] * 0.75 + 0.25, b[2] * 0.75 + 0.25, b[3] * 0.75 + 0.25)
        if not ch.leelAg:IsPlaying() then ch.leelAg:Play() end
        ch:ClearAllPoints(); ch:SetPoint("LEFT", m, "RIGHT", 6, 0)
    end
    f.focus:SetAlpha(0); f.focus:ClearAllPoints(); f.focus:SetPoint("LEFT", f, "TOPLEFT", 0, -44)
    f.powerShow()
    f.portrait:SetAlpha(0); f.ringFrame:SetAlpha(0)
    -- 만족도 점: 상태 칩 자리를 피해 % 오른쪽에
    local r1 = f.ring and f.ring[1]
    if r1 and r1:IsShown() then
        local r, g, bb = r1:GetVertexColor()
        m.mood:SetVertexColor(r, g, bb, 1); m.mood:ClearAllPoints(); m.mood:SetPoint("LEFT", f.hpPct, "RIGHT", 7, 0); m.mood:Show()
        if f.moodGlow:IsShown() then if not m.moodAg:IsPlaying() then m.moodAg:Play() end else m.moodAg:Stop() end
    else m.moodAg:Stop(); m.mood:Hide() end
end
local function PetOff(f)
    if not f.lineOn then return end
    f.lineOn = false
    f.lineSk:Hide()
    Back(f.hpValue, f.hp.over, ns.NUM, 15, "", { 1, 0.953, 0.953 }, "LEFT", f.hp, "LEFT", 16, 0)
    Back(f.hpPct, f.hp.over, ns.NUM, 12, "OUTLINE", { 1, 1, 1 }, "RIGHT", f.hp, "RIGHT", -10, 0)
    Back(f.name, f, ns.FONT, 15, "", C.tx, "TOPLEFT", f, "TOPLEFT", 72, -2)
    Back(f.lv, f, ns.NUM_B or ns.NUM, 15, "", C.tx, "BOTTOMLEFT", f.lvLabel, "BOTTOMRIGHT", 2, -1)
    f.hpPct:SetShadowColor(0, 0, 0, 0); f.lv:SetShadowColor(0, 0, 0, 0.6); f.lv:SetShadowOffset(0, -2)
    f.hpValue:SetShadowColor(0.35, 0.06, 0.1, 0.8); f.hpValue:SetShadowOffset(1, -1)
    f.hp:SetAlpha(1); f.lvLabel:SetAlpha(1); f.ringFrame:SetAlpha(1)
    f.focus:SetAlpha(1); f.focus.leelLight:Hide()
    local ch = f.chip
    if ch then
        ch:ClearAllPoints(); ch:SetPoint("LEFT", f.lv, "RIGHT", 8, 1)
        if ch.leelIcon then ch.leelAg:Stop(); ch.leelIcon:Hide() end
        ch.fs:SetAlpha(1)
        ch.bg:SetColor(ch.lastBg or C.acc, 1)
        local fg = ch.lastFg or C.ink or { 0.23, 0.11, 0.14 }
        ch.fs:SetFont(ns.FONT, 11, ""); ch.fs:SetTextColor(fg[1], fg[2], fg[3]); ch.fs:SetShadowColor(0, 0, 0, 0)
    end
    f.focus:ClearAllPoints(); f.focus:SetPoint("TOPLEFT", f.hp, "BOTTOMLEFT", 12, -5)
end
local function PetSync(f, isPv)
    if not (f and f.hp and f.focus) then return end
    f.linePv = isPv
    if ns.db and ns.db.hudShape == "line" then PetOn(f)
    elseif f.lineOn then PetOff(f); ns.StylePet(f, isPv) end
end
hooksecurefunc(ns, "StylePet", PetSync)

-- 대상의 대상: 칸 없이 이름 · % 와 가는 빛 선
local function ToTSync(tt, me, col, isPv)
    if not (tt and tt.name and tt.hp) then return end
    if not (ns.db and ns.db.hudShape == "line") then
        if tt.lineOn then
            tt.lineOn = false
            tt.lineSk:Hide(); tt.hp:SetAlpha(1)
            Back(tt.name, tt, ns.FONT, 17, "", { 1, 0.97, 0.96 }, "LEFT", tt, "LEFT", 16, 2)
            Back(tt.pct, tt, ns.NUM, 14, "", { 0.85, 0.78, 0.76 }, "RIGHT", tt, "RIGHT", -10, 2)
            tt.pct:SetShadowColor(0, 0, 0, 0)
            tt.name:SetJustifyH("LEFT")
            ns.StyleToT(tt, me, col, isPv)
        end
        return
    end
    if not tt.lineSk then
        local m = CreateFrame("Frame", nil, tt)
        m:SetHeight(6); m:SetPoint("BOTTOMLEFT", 0, 2); m:SetPoint("BOTTOMRIGHT", 0, 2); m:SetFrameLevel(tt:GetFrameLevel() + 1)
        m.o = Light(m, 6, 0.75, true)
        Shade(m, 330, 100, 12)
        hooksecurefunc(tt.hp, "SetMinMaxValues", function(_, a, b) S.Put(m.o.bar, "SetMinMaxValues", a, b) end)
        hooksecurefunc(tt.hp, "SetValue", function(_, v) S.Put(m.o.bar, "SetValue", v) end)
        local a, b = tt.hp:GetMinMaxValues()
        pcall(m.o.bar.SetMinMaxValues, m.o.bar, a, b); pcall(m.o.bar.SetValue, m.o.bar, tt.hp:GetValue())
        tt.lineSk = m
    end
    local m = tt.lineSk
    tt.lineOn = true
    tt.hp:SetAlpha(0); m:SetShown(tt.hp:IsShown() and true or false)
    if tt.bg then tt.bg:SetColor({ 0, 0, 0 }, 0) end
    if tt.rim then tt.rim:SetColor({ 0, 0, 0 }, 0) end
    if tt.stripe then tt.stripe:SetColor({ 0, 0, 0 }, 0) end
    local c = RED
    if me or isPv then c = ROSE
    else
        local ok, fr = pcall(UnitIsFriend, "player", "targettarget")
        if ok and not ns.IsSecret(fr) and fr then c = MINT end
    end
    m.o:Paint(c[1], c[2])
    -- 칸이 없으니 더 크게 · 길게 ("길이" 설정도 따라가요 · 전투 중엔 못 바꿔서 그대로)
    if isPv or not InCombatLockdown() then
        local w = 210 * math.max(60, math.min(200, tonumber(ns.TgtOpt("totW")) or 100)) / 100
        tt:SetWidth(w); tt.name:SetWidth(math.max(40, w - 66))
    end
    local _, ns_ = tt.name:GetFont()
    tt.name:ClearAllPoints(); tt.name:SetPoint("BOTTOMRIGHT", tt, "BOTTOMRIGHT", 0, 11); tt.name:SetJustifyH("RIGHT")
    if ns_ then tt.name:SetFont(ns.FONT, math.max(9, ns_ + 4), "") end
    if col then tt.name:SetTextColor(col[1] * 0.45 + 0.55, col[2] * 0.45 + 0.55, col[3] * 0.45 + 0.55) else tt.name:SetTextColor(0.96, 0.93, 0.92) end
    Small(tt.pct, 25)
    tt.pct:ClearAllPoints(); tt.pct:SetPoint("BOTTOMLEFT", tt, "BOTTOMLEFT", 0, 6.5)
    local b = c[2]; tt.pct:SetTextColor(b[1] * 0.7 + 0.3, b[2] * 0.7 + 0.3, b[3] * 0.7 + 0.3)
    if tt.meTag and tt.meTag:IsShown() then tt.meTag:ClearAllPoints(); tt.meTag:SetPoint("LEFT", tt.pct, "RIGHT", 5, 0) end
end
hooksecurefunc(ns, "StyleToT", ToTSync)

-- 디버프는 선 바로 아래 · 버프는 대상의 대상 아래, 오른쪽 끝을 맞춰서 · 다른 모양이면 false = 원래 자리
function ns.HudLineAuras(f)
    if not (f and f.hp and ns.db and ns.db.hudShape == "line") then return false end
    local a = ns.HudTextAdd and ns.HudTextAdd("target", "bar") or 0
    local bottom = -34 + math.floor(a / 2 + 0.5) - math.max(6, 28 + a)      -- 원래 체력 바 밑 높이
    local tc = not f.isPv and ns.casts and ns.casts.target
    local casting = (tc and tc:IsShown()) or (f.isPv and f.pvCast and f.pvCast:IsShown())
    local sc = DebScale()
    local y = -81 - (ns.ComboShift or 0) - (casting and 34 or 0)
    local yb = y - 36 * sc - 6
    if ns.TgtOpt("debOff") then yb = y end
    if ns.db.tot ~= false then
        local T = (ns.db.hudText and ns.db.hudText.target) or {}
        local por = 114 * math.max(0.4, (tonumber(T.porScale) or 100) / 100)
        yb = math.min(yb, -por + ns.HudToTUp() - 32 * (tonumber(ns.db.totScale) or 100) / 100 - 9)
    end
    local function Put(c, py)
        if c then pcall(function() c:ClearAllPoints(); c:SetPoint("TOPRIGHT", f.hp, "BOTTOMRIGHT", 96 / sc, (py - bottom) / sc) end) end
    end
    Put(f.debuffs or f.pvDeb, y); Put(f.buffs or f.pvBuf, yb)
    return true
end

----------------------------------------------------------------------
-- 가운데 거리: 숫자 밑 짧은 빛 선이 멀수록 길어지고 붙으면 짧아져요
----------------------------------------------------------------------
local HALF = { [0] = 0, 13, 27, 40, 52 }      -- 거리 단계(1 근접 ~ 4 멂) → 선 길이의 반
local function CtrLine(parent, anchor, y)
    local L = CreateFrame("Frame", nil, parent)
    L:SetSize(104, 4); L:SetPoint("CENTER", anchor, "TOP", 0, y)
    L:SetFrameLevel(parent:GetFrameLevel())
    local sh = L:CreateTexture(nil, "BACKGROUND", nil, -4)
    sh:SetTexture(M .. "soft_glow"); sh:SetVertexColor(0, 0, 0, 0.5); sh:SetSize(210, 120); sh:SetPoint("CENTER", 0, 14)
    L.track = L:CreateTexture(nil, "BACKGROUND")
    L.track:SetTexture(ns.WHITE); L.track:SetSize(104, 1.5); L.track:SetPoint("CENTER"); L.track:SetVertexColor(0.78, 0.78, 0.80, 0.45)
    local on = CreateFrame("Frame", nil, L); on:SetPoint("CENTER"); on:SetSize(2, 4); on:SetFrameLevel(L:GetFrameLevel() + 1)
    L.on = on
    local G = 66
    local function Tex(file, layer, sub)
        local t = on:CreateTexture(nil, layer, nil, sub); t:SetTexture(M .. file); t:SetBlendMode("ADD"); return t
    end
    local gm, gl, gr = Tex("line_glow", "BACKGROUND", 0), Tex("line_glow", "BACKGROUND", 0), Tex("line_glow", "BACKGROUND", 0)
    gm:SetTexCoord(0.499, 0.501, 0, 1); gm:SetHeight(G); gm:SetPoint("LEFT"); gm:SetPoint("RIGHT")
    gl:SetTexCoord(0, 0.5, 0, 1); gl:SetSize(G / 2, G); gl:SetPoint("RIGHT", on, "LEFT")
    gr:SetTexCoord(0.5, 1, 0, 1); gr:SetSize(G / 2, G); gr:SetPoint("LEFT", on, "RIGHT")
    local body = on:CreateTexture(nil, "ARTWORK"); body:SetTexture(M .. "line_fill"); body:SetPoint("LEFT"); body:SetPoint("RIGHT"); body:SetHeight(4)
    local core = on:CreateTexture(nil, "ARTWORK", nil, 1); core:SetTexture(M .. "line_core"); core:SetPoint("LEFT"); core:SetPoint("RIGHT"); core:SetHeight(4); core:SetVertexColor(1, 1, 1, 0.8)
    local t1, t2 = Tex("line_tip", "OVERLAY", 0), Tex("line_tip", "OVERLAY", 0)
    t1:SetSize(56, 56); t1:SetPoint("CENTER", on, "LEFT"); t2:SetSize(56, 56); t2:SetPoint("CENTER", on, "RIGHT")
    L.w, L.to = 2, 2
    local function Step(s, el)
        s.w = s.to + (s.w - s.to) * math.exp(-el * 9)
        if math.abs(s.w - s.to) < 0.4 then s.w = s.to; s:SetScript("OnUpdate", nil) end
        on:SetWidth(math.max(0.5, s.w))
    end
    function L:Set(n, c, far)
        local lit = n > 0 and not far
        on:SetShown(lit)
        local k = far and c or { 0.78, 0.78, 0.80 }
        self.track:SetVertexColor(k[1], k[2], k[3], far and 0.7 or 0.45); self.track:SetHeight(far and 2.2 or 1.5)
        if not lit then return end
        for _, t in ipairs({ gm, gl, gr }) do t:SetVertexColor(c[1], c[2], c[3], 0.95) end
        body:SetVertexColor(c[1] * 0.8 + 0.2, c[2] * 0.8 + 0.2, c[3] * 0.8 + 0.2, 1)
        for _, t in ipairs({ t1, t2 }) do t:SetVertexColor(c[1] * 0.6 + 0.4, c[2] * 0.6 + 0.4, c[3] * 0.6 + 0.4, 1) end
        local w = (HALF[n] or 0) * 2
        if w ~= self.to then self.to = w; self:SetScript("OnUpdate", Step) end
    end
    return L
end

-- o = { text, unitm, rule, sub, dots } · n = 거리 단계(없으면 숨김) · show = "거리 점" 설정
local CFAR = { 0.62, 0.55, 0.53 }
local function CtrPaint(o, L, n, col, show, size, y)
    local O = (ns.db and ns.db.ctr) or {}
    local far = n == 4 and col and col[1] < 0.6
    local c = far and CFAR or col or CFAR
    if O.white and not far then c = { 0.96, 0.93, 0.92 } end
    local add = tonumber(O.numAdd) or 0
    local s1, s2 = math.max(16, size + add), math.max(10, math.floor((size + add) * 0.45 + 0.5))
    for i, fs in ipairs({ o.text, o.unitm }) do
        fs:SetFont(FONT, i == 1 and s1 or s2, "")
        fs:SetShadowColor(0, 0, 0, 0.6); fs:SetShadowOffset(0, -1)
        if n then fs:SetTextColor(c[1] * 0.65 + 0.35, c[2] * 0.65 + 0.35, c[3] * 0.65 + 0.35) end
    end
    o.text:ClearAllPoints(); o.text:SetPoint("BOTTOM", o.top, "TOP", n and -s2 * 0.45 or 0, y + 9 - 0.34 * s1)
    o.unitm:ClearAllPoints(); o.unitm:SetPoint("BOTTOMLEFT", o.text, "BOTTOMRIGHT", 3, 0.34 * (s1 - s2))
    o.rule:SetAlpha(0)
    o.sub:SetAlpha((ns.db and ns.db.centerTime) and not n and 1 or 0)     -- 작은 안내 글씨는 빼요 (전투 시간 모드만 남김)
    for _, d in ipairs(o.dots) do d:SetAlpha(0) end
    L:SetShown(n ~= nil and show and true or false)
    if n then L:Set(n, c, far) end
end

-- 가운데는 HUD 모양과 따로 고를 수 있어요 (ns.db.ctrShape = "base" 기존 · "line" 빛 선 · 안 골랐으면 HUD 모양을 따라가요)
function ns.CtrShape()
    local d = ns.db
    return d and (d.ctrShape or (d.hudShape == "line" and "line")) or "base"
end
local function CenterSync()
    local c = ns.hudCenter
    if not c then return end
    -- 보석 모던: 거리는 위쪽 대상 줄에 같이 나와서 발밑 숫자는 안 보이게 (재는 일은 계속해요)
    local up = ns.GemDistUp and ns.GemDistUp() or false
    if up or c.gemUp then c:SetAlpha(up and 0 or 1); c.gemUp = up end
    if ns.CtrShape() ~= "line" then
        if c.lineOn then
            c.lineOn = false
            c.lineL:Hide()
            c.text:ClearAllPoints(); c.text:SetPoint("TOP", c, "TOP", 0, 0)
            c.unitm:ClearAllPoints(); c.unitm:SetPoint("BOTTOMLEFT", c.text, "BOTTOMRIGHT", 1, 4)
            c.text:SetShadowColor(0, 0, 0, 0.7); c.text:SetShadowOffset(0, -3)
            c.unitm:SetShadowColor(0, 0, 0, 0.7); c.unitm:SetShadowOffset(0, -2)
            c.rule:SetAlpha(1); c.sub:SetAlpha(1)
            c:ApplyOpts()      -- 글꼴 · 점 · 효과를 설정대로
        end
        return
    end
    if not c.lineL then c.lineL = (ns.GemLook and ns.GemLook() and ns.GemDist or CtrLine)(c.text:GetParent(), c, Y + 12); c.top = c end
    c.lineOn = true
    c.flash:GetParent():SetAlpha(0)      -- 금빛 줄기 · 번개는 이 모양에서 안 써요
    CtrPaint(c, c.lineL, c.rN, c.rCol, not (ns.db.ctr and ns.db.ctr.dotsOff), 46, Y + 12)
end
local function CenterHook()
    local c = ns.hudCenter
    if not c or c.lineHooked then return end
    c.lineHooked = true
    for _, k in ipairs({ "ShowDist", "ApplyOpts", "Idle", "Fight" }) do hooksecurefunc(c, k, CenterSync) end
end

-- 허브 미리 보기의 가운데
function ns.HudLineCenterPv(o, n, col, show)
    local m = o.mid
    o.top = m
    if ns.CtrShape() ~= "line" then
        if m.lineOn then
            m.lineOn = false
            m.lineL:Hide()
            local add = tonumber(ns.db and ns.db.ctr and ns.db.ctr.numAdd) or 0
            o.text:SetFont(ns.NUM, math.max(14, 40 + add), ""); o.unitm:SetFont(ns.NUM, math.max(9, 18 + math.floor(add * 0.4 + 0.5)), "")
            o.text:ClearAllPoints(); o.text:SetPoint("TOP", m, "TOP", 0, -64)
            o.unitm:ClearAllPoints(); o.unitm:SetPoint("BOTTOMLEFT", o.text, "BOTTOMRIGHT", 1, 4)
            o.rule:SetAlpha(1); o.sub:SetAlpha(1)
            for _, d in ipairs(o.dots) do d:SetAlpha(1) end
        end
        return
    end
    if not m.lineL then m.lineL = CtrLine(m, m, Y + 6) end
    m.lineOn = true
    o.glow:Hide()
    for _, t in ipairs({ o.streaks, o.bolts }) do for _, x in ipairs(t) do x.ag:Stop(); x:Hide() end end
    CtrPaint(o, m.lineL, n, col, show, 46, Y + 6)
end

function ns.SetCtrShape(v)
    ns.db.ctrShape = (v == "line") and "line" or "base"
    CenterHook(); CenterSync()
    local c = ns.hudCenter
    if c and c.Apply and not ns.moving then c:Apply() end
end

-- 모양을 바꿨을 때 한 번 (전투 밖): 대상의 대상 다시 칠하기 · 따라가기 단추 자리
function ns.HudLineSmall(fr)
    local on = ns.db and ns.db.hudShape == "line"
    CenterHook(); CenterSync()
    local tt = ns.hudToT
    if tt then ns.StyleToT(tt, false, nil, false) end
    local tc = ns.casts and ns.casts.target
    if tc and tc.OnLayout then tc:OnLayout() elseif fr and fr.target then ns.HudLineAuras(fr.target) end   -- 디버프 줄 자리
    local fb = _G.LeelUI_FollowBtn
    if fb and fr and fr.target then
        fb:ClearAllPoints()
        if on then fb:SetPoint("CENTER", fr.target, "TOPRIGHT", 30, -32)
        else fb:SetPoint("CENTER", fr.target.portrait, "BOTTOMRIGHT", -2, 2) end
    end
end

hooksecurefunc(ns, "ApplyHpTextSize", Sync)   -- 글씨 크기가 다시 정해진 뒤마다
hooksecurefunc(ns, "HudPorEdge", Sync)        -- 이름 · 색이 다시 정해진 뒤마다
hooksecurefunc(ns, "SetTapped", function(holder)
    local t = ns.hudFrames and ns.hudFrames.target
    if t and t.hp == holder and t.lineOn then C_Timer.After(0, function() if t.lineOn then Paint(t) end end) end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
pcall(ev.RegisterUnitEvent, ev, "UNIT_COMBAT", "player", "target")
pcall(ev.RegisterUnitEvent, ev, "UNIT_SPELLCAST_SUCCEEDED", "player")
local evp = CreateFrame("Frame")   -- 소환수 맞음 · 치유
pcall(evp.RegisterUnitEvent, evp, "UNIT_COMBAT", "pet")
evp:SetScript("OnEvent", function(_, _, _, action)
    local f = ns.hudFrames and ns.hudFrames.pet
    if not (f and f.lineOn) or ns.IsSecret(action) then return end
    if action == "WOUND" then f.lineSk.signal(true) elseif action == "HEAL" then f.lineSk.signal(false) end
end)
-- 생명력 전환: 스스로 깎는 피라 '맞음' 신호가 없어요
local TAP = { [1454] = true, [1455] = true, [1456] = true, [11687] = true, [11688] = true, [11689] = true, [27222] = true }
local tapName
local function IsTap(id)
    if id == nil or ns.IsSecret(id) then return false end
    if TAP[id] then return true end
    local get = C_Spell and C_Spell.GetSpellName or GetSpellInfo
    if not get then return false end
    if not tapName then local ok, n = pcall(get, 1454); if ok and not ns.IsSecret(n) then tapName = n end end
    local ok, n = pcall(get, id)
    return ok and tapName ~= nil and not ns.IsSecret(n) and n == tapName
end
ev:SetScript("OnEvent", function(_, e, unit, action, spell)
    local fr = ns.hudFrames
    if not fr then return end
    if e == "UNIT_SPELLCAST_SUCCEEDED" then
        local p = fr.player
        if p and p.lineOn and IsTap(spell) then p.lineSk.signal(true) end
        return
    end
    if e == "PLAYER_TARGET_CHANGED" then
        local t = fr.target
        if t and t.lineOn then
            C_Timer.After(0, function()
                t.lineSk.snap()
                local p = t.tpower and t.tpower.leelLight
                if p then pcall(p.o.bar.SetToTargetValue, p.o.bar) end
                if t.lineOn then Paint(t) end
            end)
        end
        return
    end
    local f = not ns.IsSecret(unit) and fr[unit]
    if not (f and f.lineOn) or ns.IsSecret(action) then return end
    if action == "HEAL" then f.lineSk.signal(false) end
    if action ~= "WOUND" then return end
    f.lineSk.signal(true)
    f.lineSk.hitAg:Stop(); f.lineSk.hitAg:Play()
end)

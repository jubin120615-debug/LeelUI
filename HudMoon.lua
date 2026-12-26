-- LeelUI / HudMoon.lua
-- HUD 모양 "초승달": 초상화 자리에 달, 체력 바 자리에 큰 숫자
--   달은 세로로 차는 상태 바라서, 게임이 체력 숫자를 숨겨도 그대로 차고 줄어요 (계산 안 함)
--   ns.db.hudShape = "moon" | "line"(HudLine.lua) | nil(지금 모양) · 마나 · 디버프 · 시전바 자리는 그대로예요

local _, ns = ...
local C = ns.C

local D = 118                 -- 달 지름 (초상화 114 자리)
local K = D / 62              -- 그림 1칸 = 몇 픽셀
local BIG = 88 * K            -- 빛까지 담긴 넓은 그림
local POR = 35.4 * K          -- 가운데 얼굴 지름
local M = ns.MEDIA
local EASE = Enum and Enum.StatusBarInterpolation and Enum.StatusBarInterpolation.ExponentialEaseOut

local SILVER, RED, MINT, GRAY = { 0.80, 0.87, 1 }, { 0.96, 0.15, 0.18 }, { 0.52, 0.95, 0.74 }, { 0.62, 0.62, 0.64 }

function ns.HudMoonOn() return ns.db and ns.db.hudShape == "moon" end

local function MaskOf(fr, file, a1, rel, a2, x, y, w, h)
    local m = fr:CreateMaskTexture()
    m:SetTexture(M .. file, "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
    m:SetPoint(a1, rel, a2, x or 0, y or 0)
    m:SetSize(w, h)
    return m
end

local function VBar(m, lvl, file, a)
    local b = CreateFrame("StatusBar", nil, m)
    b:SetSize(D, D); b:SetPoint("CENTER")
    b:SetFrameLevel(m:GetFrameLevel() + lvl)
    b:SetOrientation("VERTICAL")
    b:SetStatusBarTexture(file)
    b:SetMinMaxValues(0, 1); b:SetValue(1)
    b:SetAlpha(a or 1)
    return b
end

local function Build(f)
    local s = f.mirrored and "_r" or "_l"
    local sx = f.mirrored and -1 or 1
    local A = f.mirrored and "TOPRIGHT" or "TOPLEFT"
    local m = CreateFrame("Frame", nil, f)
    m:SetSize(D, D); m:SetPoint(A, f, A, -4 * sx, 2)
    m:SetFrameLevel(f:GetFrameLevel() + 1)
    m.f = f

    local body = m:CreateTexture(nil, "BACKGROUND")
    body:SetTexture(M .. "moon_body" .. s); body:SetSize(BIG, BIG); body:SetPoint("CENTER")

    -- 얼굴
    m.por = m:CreateTexture(nil, "ARTWORK")
    m.por:SetSize(POR, POR); m.por:SetPoint("CENTER", 9.5 * K * sx, 4.5 * K)
    m.por:AddMaskTexture(MaskOf(m, "circle", "CENTER", m.por, "CENTER", 0, 0, POR, POR))

    -- 잃은 체력: 밝은 달이 천천히 따라 내려와요 (게임이 알아서 부드럽게)
    m.ghost = VBar(m, 1, M .. "moon_fill" .. s, 0.5)
    -- 체력
    m.bar = VBar(m, 2, M .. "moon_fill" .. s)
    local top = m.bar:GetStatusBarTexture()

    -- 받을 치유: 달 끝에서 이어서 민트
    m.heal = CreateFrame("StatusBar", nil, m)
    m.heal:SetSize(D, D); m.heal:SetPoint("BOTTOM", top, "TOP")
    m.heal:SetFrameLevel(m:GetFrameLevel() + 2)
    m.heal:SetOrientation("VERTICAL"); m.heal:SetStatusBarTexture(ns.WHITE)
    m.heal:SetStatusBarColor(0.50, 0.84, 0.76, 0.8)
    m.heal:SetMinMaxValues(0, 1); m.heal:SetValue(0)
    m.heal:GetStatusBarTexture():AddMaskTexture(MaskOf(m.heal, "moon_mask" .. s, "CENTER", m, "CENTER", 0, 0, D, D))

    -- 빛: 체력 높이를 따라다니는 부드러운 가림막 아래만 보여요
    local fx = CreateFrame("Frame", nil, m)
    fx:SetAllPoints(); fx:SetFrameLevel(m:GetFrameLevel() + 3)
    local function Rise() return MaskOf(fx, "moon_rise", "TOP", top, "TOP", 0, 14, BIG, BIG * 1.6) end
    m.glow = fx:CreateTexture(nil, "BACKGROUND")
    m.glow:SetTexture(M .. "moon_glow" .. s); m.glow:SetBlendMode("ADD")
    m.glow:SetSize(BIG, BIG); m.glow:SetPoint("CENTER")
    m.glow:AddMaskTexture(Rise())
    -- 달 속을 도는 옅은 빛
    m.flow = fx:CreateTexture(nil, "ARTWORK")
    m.flow:SetTexture(M .. "moon_flow"); m.flow:SetBlendMode("ADD")
    m.flow:SetSize(D * 1.35, D * 1.35); m.flow:SetPoint("CENTER")
    m.flow:SetVertexColor(1, 1, 1, 0.42)
    m.flow:AddMaskTexture(MaskOf(fx, "moon_mask" .. s, "CENTER", m, "CENTER", 0, 0, D, D))
    m.flow:AddMaskTexture(Rise())
    local ag = m.flow:CreateAnimationGroup(); ag:SetLooping("REPEAT")
    local r = ag:CreateAnimation("Rotation"); r:SetDegrees(-360 * sx); r:SetDuration(26)
    m.flowAg = ag
    -- 체력 윗면: 출렁이는 물결 두 겹 + 밝은 물마루 (체력 높이를 따라다녀요)
    local function Wave(file, layer, sub, hgt, dy, dir, sec, off)
        local t = fx:CreateTexture(nil, layer, nil, sub)
        t:SetTexture(M .. file); t:SetSize(D * 2, hgt)
        t:SetPoint("BOTTOM", top, "TOP", off, dy)
        t:AddMaskTexture(MaskOf(fx, "moon_mask" .. s, "CENTER", m, "CENTER", 0, 0, D, D))
        local g = t:CreateAnimationGroup(); g:SetLooping("REPEAT")
        local tr = g:CreateAnimation("Translation"); tr:SetOffset(D / 2 * dir, 0); tr:SetDuration(sec)
        return t, g
    end
    local g1, g2, g3
    m.wave2, g2 = Wave("moon_wave", "ARTWORK", 1, 10, -1, 1, 3.4, -D / 4 - 9)
    m.wave,  g1 = Wave("moon_wave", "ARTWORK", 2, 8, -1, -1, 2.3, D / 4)
    m.edge,  g3 = Wave("moon_foam", "ARTWORK", 3, 8, -1, -1, 2.3, D / 4)
    m.edge:SetBlendMode("ADD")
    m.waves = { g1, g2, g3 }

    -- 테두리
    m.line = fx:CreateTexture(nil, "OVERLAY", nil, 1)
    m.line:SetTexture(M .. "moon_line" .. s); m.line:SetSize(BIG, BIG); m.line:SetPoint("CENTER")
    -- 맞았을 때 번쩍 · 위험할 때 붉게
    m.hit = fx:CreateTexture(nil, "OVERLAY", nil, 2)
    m.hit:SetTexture(M .. "moon_mask" .. s); m.hit:SetBlendMode("ADD"); m.hit:SetSize(D, D); m.hit:SetPoint("CENTER"); m.hit:SetAlpha(0)
    m.hit:AddMaskTexture(Rise())   -- 남은 체력 부분만 반짝 (빈 곳은 어두운 그대로)
    m.hitAg = m.hit:CreateAnimationGroup()
    local h = m.hitAg:CreateAnimation("Alpha"); h:SetFromAlpha(0.20); h:SetToAlpha(0); h:SetDuration(0.25); h:SetSmoothing("OUT")
    m.low = fx:CreateTexture(nil, "BACKGROUND", nil, 1)
    m.low:SetTexture(M .. "moon_glow" .. s); m.low:SetBlendMode("ADD"); m.low:SetSize(BIG, BIG); m.low:SetPoint("CENTER")
    m.low:SetVertexColor(1, 0.16, 0.22, 1); m.low:Hide()
    m.lowAg = m.low:CreateAnimationGroup(); m.lowAg:SetLooping("BOUNCE")
    local l = m.lowAg:CreateAnimation("Alpha"); l:SetFromAlpha(1); l:SetToAlpha(0.2); l:SetDuration(0.45); l:SetSmoothing("IN_OUT")

    -- 큰 숫자가 올라갈 층
    m.tx = CreateFrame("Frame", nil, m)
    m.tx:SetAllPoints(); m.tx:SetFrameLevel(m:GetFrameLevel() + 8)

    m:SetScript("OnShow", function() ag:Play(); for _, g in ipairs(m.waves) do g:Play() end end)
    m:SetScript("OnHide", function() ag:Stop(); for _, g in ipairs(m.waves) do g:Stop() end end)
    m:Hide()
    return m
end

local function Paint(m, c)
    m.col = c
    m.bar:SetStatusBarColor(c[1], c[2], c[3], 1)
    local function w(v, u) return v + (1 - v) * u end
    m.tcol = (c == RED) and { 1, 0.50, 0.50 } or c
    m.ghost:SetStatusBarColor(w(c[1], 0.15), w(c[2], 0.15), w(c[3], 0.15), 1)
    m.glow:SetVertexColor(c[1], c[2], c[3], 0.85)
    m.hit:SetVertexColor(w(c[1], 0.35), w(c[2], 0.35), w(c[3], 0.35)); m.hit:SetAlpha(0)   -- 하얗지 않게 달 색으로 (색을 칠하면 투명도가 돌아와서 다시 꺼요)
    m.line:SetVertexColor(w(c[1], 0.45), w(c[2], 0.45), w(c[3], 0.45), 0.8)
    m.edge:SetVertexColor(w(c[1], 0.6), w(c[2], 0.6), w(c[3], 0.6), 0.55)
    m.wave:SetVertexColor(c[1] * 0.88, c[2] * 0.88, c[3] * 0.88, 1)
    m.wave2:SetVertexColor(w(c[1], 0.25), w(c[2], 0.25), w(c[3], 0.25), 0.45)
end

-- 나 = 은빛 · 적 = 붉은 달 · 우리 편 = 민트 · 남이 먼저 친 몹 = 회색
local function Color(f)
    if f.unit ~= "target" then return SILVER end
    if f.isPv then return RED end
    if f.tapped then return GRAY end
    local ok, fr = pcall(UnitIsFriend, "player", "target")
    if ok and not ns.IsSecret(fr) and fr then return MINT end
    return RED
end

-- 큰 숫자 · % 자리 (체력 바가 있던 줄)
function ns.HudMoonText(f)
    if not (f and f.moonOn) then return end
    local J, O, s = "LEFT", "RIGHT", 1
    if f.mirrored then J, O, s = "RIGHT", "LEFT", -1 end
    f.hpValue:ClearAllPoints(); f.hpValue:SetPoint(J, f.hp, J, 21 * s, -1)
    f.hpPct:ClearAllPoints(); f.hpPct:SetPoint("BOTTOM" .. J, f.hpValue, "BOTTOM" .. O, 7 * s, 3)
end

-- 마나 줄: 달 빛에 안 묻히게 바깥쪽으로 조금 (높이는 그대로)
local function Lines(f, on)
    pcall(function()
        if f.power then
            local a, rel, ra, _, y = f.power:GetPoint()
            f.power:SetPoint(a, rel, ra, on and 122 or 110, y)
        end
        f.tpowX = on and -28 or nil
        if f.tpower then
            local a, rel, ra, _, y = f.tpower:GetPoint()
            f.tpower:SetPoint(a, rel, ra, on and -28 or -16, y)
        end
    end)
end

-- 글씨 크기가 다시 정해진 뒤마다 (ns.HudPorEdge 다음에 불려요)
local function Sync(f)
    local m = f and f.moon
    if not (m and f.moonOn) then return end
    local side = f.unit == "target" and "target" or "player"
    local T = (ns.db.hudText and ns.db.hudText[side]) or {}
    Lines(f, true)
    f.portrait:SetAlpha(0)
    m.por:SetShown(not T.porOff)
    if f.cls then f.cls:SetAlpha(0) end
    m:SetScale(math.max(0.4, (tonumber(T.porScale) or 100) / 100))
    Paint(m, Color(f))
    for _, fs in ipairs({ f.hpValue, f.hpPct }) do
        local file, size = fs:GetFont()
        if file then fs:SetFont(file, size, "OUTLINE") end
    end
    local c = m.tcol
    f.hpPct:SetTextColor(c[1], c[2], c[3])
    ns.HudMoonText(f)
    if f.isPv then return end   -- 미리 보기 얼굴은 SetTexture 를 따라가요
    local PT = ns.db.hudText and ns.db.hudText.player
    if side == "player" and PT and (PT.porFace == "bunny" or PT.porFace == "bunnyClass") then
        m.por:SetTexture(ns.LeelBunnyTex())
    elseif UnitExists(f.unit) then
        pcall(SetPortraitTexture, m.por, f.unit)
    end
end

local function Low(m, on)
    if on == m.lowOn then return end
    m.lowOn = on
    m.low:SetShown(on)
    if on then m.lowAg:Play() else m.lowAg:Stop() end
end

-- 부드럽게 넣기: 게임이 스르륵 움직여 줘요 (숨긴 값도 됨) · 안 되면 바로
local function Put(b, fn, ...)
    local n = select("#", ...)
    local x, y = ...
    if EASE then
        if n == 2 then if pcall(b[fn], b, x, y, EASE) then return end
        elseif pcall(b[fn], b, x, EASE) then return end
    end
    pcall(b[fn], b, ...)
end
-- 잃은 체력 달을 지금 체력으로 (ease = 부드럽게 · 아니면 둘 다 바로 맞춤)
local function Ghost(m, ease)
    local a, b = m.bar:GetMinMaxValues()
    local v = m.bar:GetValue()
    if ease then
        Put(m.ghost, "SetMinMaxValues", a, b); Put(m.ghost, "SetValue", v)
        return
    end
    pcall(m.ghost.SetMinMaxValues, m.ghost, a, b); pcall(m.ghost.SetValue, m.ghost, v)
    pcall(function() m.bar:SetToTargetValue(); m.ghost:SetToTargetValue() end)
end

-- 원래 체력 바에 들어가는 값을 달에도 그대로 넘겨요 (숨긴 값이어도 게임이 받아 줘요)
--   m = 새 모양 (bar · ghost · heal · low) · key = 켜졌는지 적어 둔 칸 (빛 한 줄도 같이 써요)
local function Hook(f, m, key)
    hooksecurefunc(f.hp.bar, "SetMinMaxValues", function(_, a, b)
        -- 최대치가 그대로면 건드리지 않아요 (움직이던 게 뚝 끊기지 않게)
        if not ns.IsSecret(b) and not ns.IsSecret(m.maxv) and b == m.maxv then return end
        m.maxv = b
        Put(m.bar, "SetMinMaxValues", a, b)
    end)
    hooksecurefunc(f.hp.bar, "SetValue", function(_, v)
        if m.onValue then m.onValue(v)      -- 움직임을 스스로 맡는 모양 (빛 한 줄)
        else
            Put(m.bar, "SetValue", v)
            -- 잃은 만큼은 잠깐 밝게 남았다가 따라 내려와요
            if not m.pend then
                m.pend = true
                C_Timer.After(0.3, function() m.pend = nil; Ghost(m, true) end)
            end
        end
        local low, maxv = false, m.maxv
        if f[key] and f.unit == "player" and not f.isPv and not ns.IsSecret(v) and not ns.IsSecret(maxv) then
            low = (maxv or 0) > 0 and (v or 0) > 0 and v / maxv <= 0.25
        end
        Low(m, low)
    end)
    if f.heal then
        hooksecurefunc(f.heal, "SetMinMaxValues", function(_, a, b) pcall(m.heal.SetMinMaxValues, m.heal, a, b) end)
        hooksecurefunc(f.heal, "SetValue", function(_, v) pcall(m.heal.SetValue, m.heal, v) end)
    end
    -- 체력 바는 감춘 채로 두고, 흐려지는 정도(쓰러짐)만 달이 이어받아요
    local busy
    hooksecurefunc(f.hp, "SetAlpha", function(self, a)
        if busy or not f[key] then return end
        busy = true; self:SetAlpha(0); busy = false
        m:SetAlpha(a)
    end)
    if not m.por then return end
    hooksecurefunc(f.portrait.tex, "SetDesaturated", function(_, on) pcall(m.por.SetDesaturated, m.por, on) end)
    hooksecurefunc(f.portrait.tex, "SetTexture", function(_, t) if f.isPv or ns.moving then m.por:SetTexture(t) end end)
end

-- 원래 숫자 · 체력 바 · 직업 아이콘을 처음 모습으로
local function Restore(f)
    f.hpValue:SetParent(f.hp.over); f.hpPct:SetParent(f.hp.over)
    f.hpValue:SetTextColor(1, 0.953, 0.953); f.hpPct:SetTextColor(1, 0.86, 0.86)
    f.hpValue:SetShadowColor(0.35, 0.06, 0.1, 0.8); f.hpPct:SetShadowColor(0.35, 0.06, 0.1, 0.8)
    f.hp:SetAlpha(1)
    if f.cls then f.cls:SetAlpha(1) end
    f.hpPct:ClearAllPoints()
    if f.mirrored then f.hpPct:SetPoint("LEFT", f.hp, "LEFT", 14, 0)
    else f.hpPct:SetPoint("RIGHT", f.hp, "RIGHT", -14, 0) end
    if ns.HudPlaceHp then ns.HudPlaceHp(f) end
end
-- 처음 만들 때: 지금 체력 이어받기
local function Inherit(f, m)
    local a, b = f.hp.bar:GetMinMaxValues()
    m.maxv = b
    pcall(m.bar.SetMinMaxValues, m.bar, a, b); pcall(m.ghost.SetMinMaxValues, m.ghost, a, b)
    local v = f.hp.bar:GetValue()
    pcall(m.bar.SetValue, m.bar, v); pcall(m.ghost.SetValue, m.ghost, v)
end
ns.HudSkin = { Put = Put, Hook = Hook, Ghost = Ghost, Low = Low, Restore = Restore, Inherit = Inherit }

local function Apply(f)
    if not (f and f.hp and f.portrait) then return end
    local on = ns.HudMoonOn() and true or false
    if on == (f.moonOn or false) then
        if on then Sync(f) end
        return
    end
    if on and not f.moon then
        f.moon = Build(f); Hook(f, f.moon, "moonOn"); Inherit(f, f.moon)
        if f.isPv then f.moon.por:SetTexture(ns.LeelBunnyTex()) end
    end
    local m = f.moon
    f.moonOn = on
    if on then
        f.moonBase = f.hpBase; f.hpBase = { 40, 19 }
        f.hpValue:SetParent(m.tx); f.hpPct:SetParent(m.tx)
        f.hpValue:SetTextColor(1, 1, 1)
        f.hpValue:SetShadowColor(0, 0, 0, 0); f.hpPct:SetShadowColor(0, 0, 0, 0)   -- 외곽선이 있어서 그림자는 끔
        f.hp:SetAlpha(1)      -- 위 고리가 0으로 바꿔요
        m:Show()
    else
        Lines(f, false)
        m:Hide(); m:SetAlpha(1); Low(m, false)
        f.hpBase = f.moonBase or { 23, 15 }
        Restore(f)
    end
    ns.ApplyHpTextSize(f)
end

-- 모양 바꾸기: 끄는 쪽을 먼저, 켜는 쪽을 나중에
local function Shape(f)
    if ns.HudMoonOn() then
        if ns.HudLineApply then ns.HudLineApply(f) end
        Apply(f)
    else
        Apply(f)
        if ns.HudLineApply then ns.HudLineApply(f) end
    end
end
ns.HudShapeApply = Shape

function ns.SetHudShape(v)
    ns.db.hudShape = (v == "moon" or v == "line") and v or nil
    local fr = ns.hudFrames
    if not fr then return end
    ns:RunOutOfCombat("hudShape", function()
        Shape(fr.player); Shape(fr.target)
        if ns.HudPlacePet then ns.HudPlacePet() end
        if ns.HudPlaceToT then ns.HudPlaceToT() end
        if ns.HudLineSmall then ns.HudLineSmall(fr) end   -- 소환수 · 대상의 대상도 같은 모양으로
        if fr.refresh and not ns.moving then fr.refresh() end
    end)
end

hooksecurefunc(ns, "HudPorEdge", Sync)
hooksecurefunc(ns, "SetTapped", function(holder)
    local t = ns.hudFrames and ns.hudFrames.target
    if t and t.hp == holder and t.moonOn then C_Timer.After(0, function() if t.moonOn then Paint(t.moon, Color(t)) end end) end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_TARGET_CHANGED")
pcall(ev.RegisterUnitEvent, ev, "UNIT_COMBAT", "player", "target")
ev:SetScript("OnEvent", function(_, e, unit, action)
    local fr = ns.hudFrames
    if e == "PLAYER_ENTERING_WORLD" then
        C_Timer.After(0, function()
            fr = ns.hudFrames
            if fr and ns.db and ns.db.hudShape then ns.SetHudShape(ns.db.hudShape)
            elseif fr and ns.db and ns.db.ctrShape == "line" and ns.SetCtrShape then ns.SetCtrShape("line") end
        end)
        return
    end
    if e == "PLAYER_TARGET_CHANGED" then
        -- 새 대상: 앞 대상 체력에서 미끄러지지 않고 바로 맞춰요
        local t = fr and fr.target
        if t and t.moonOn then
            C_Timer.After(0, function()
                local m = t.moon
                Ghost(m)
                Paint(m, Color(t)); t.hpPct:SetTextColor(m.tcol[1], m.tcol[2], m.tcol[3])
            end)
        end
        return
    end
    local f = fr and not ns.IsSecret(unit) and fr[unit]
    if not (f and f.moonOn) or ns.IsSecret(action) or action ~= "WOUND" then return end
    f.moon.hitAg:Stop(); f.moon.hitAg:Play()
end)

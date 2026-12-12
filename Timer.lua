-- LeelUI / Timer.lua
-- 르엘 타이머 (⑧ 알림 카드): 소환물 · 내 버프 · 대상에 건 내 디버프가 끝나 가면 카드가 톡 올라와요
--   * 소환물 = 게임 토템 칸 (사냥꾼 매 · 주술사 토템 …) 자동
--   * 버프 · 디버프 = 직업마다 고른 주문 (주문책에서 끌어다 놓기)
--   * 남은 시간 ≤ 카드 뜨는 때(기본 5초) → 카드 · ≤ 경고(기본 3초) → 빨강 + 두근
--   * 전투 중 게임이 숨기는 값(비밀 값)은 "건 순간부터 세기" + 배운 길이로
--   * 자리 · 크기 = 이동 모드 (끌기 · 휠)

local ADDON, ns = ...
local L = function(s) return ns.L and ns.L(s) or s end
local MEDIA = ns.MEDIA or "Interface\\AddOns\\LeelUI\\media\\"
local function Secret(v) return issecretvalue and v ~= nil and issecretvalue(v) end

local DEFAULT_LIST = {   -- 직업 추천 (주문 번호는 1랭크 · 이름으로 맞춰요)
    HUNTER = { { 1978, "debuff" } },              -- 독사 쐐기
    ROGUE = { { 5171, "buff" } },                 -- 난도질
    WARRIOR = { { 6673, "buff" } },               -- 전투의 외침
    WARLOCK = { { 172, "debuff" } },              -- 부패
    DRUID = { { 8921, "debuff" } },               -- 달빛 섬광
    PRIEST = { { 589, "debuff" } },               -- 어둠의 권능: 고통
}
local KNOWN_DUR = { ["매 소환"] = 18, ["매 부르기"] = 18, ["Summon Hawk"] = 18 }
-- 포에버 매 소환: 토템 칸에 안 잡혀요 → 건 순간부터 18초 · 한 번에 2마리까지 (3번째를 부르면 가장 먼저 부른 매가 사라져요)
local HAWK = { ["매 소환"] = true, ["매 부르기"] = true, ["Summon Hawk"] = true }
local HAWK_ID = 1293241

local function DB()
    ns.db.timer = ns.db.timer or {}
    local d = ns.db.timer
    if d.on == nil then d.on = true end
    d.warn = d.warn or 5
    d.red = d.red or 3
    d.sound = d.sound or "ding"
    d.grow = d.grow or "auto"
    d.dur = d.dur or {}
    d.lists = d.lists or {}
    -- 처음엔 아무것도 안 봐요 · 골라서 쓰기 (예전에 저절로 넣은 직업 추천 · 소환물 자동은 한 번 비워요)
    if not d.v2 then
        d.v2 = true
        d.summon = false
        for cls, l in pairs(d.lists) do
            local def = DEFAULT_LIST[cls]
            if #l == 0 or (def and #l == 1 and l[1].id == def[1][1]) then d.lists[cls] = nil end
        end
    end
    if d.summon == nil then d.summon = false end
    return d
end
local function MyClass() local _, c = UnitClass("player"); return c or "?" end
local function MyList()
    local d = DB()
    local c = MyClass()
    if not d.lists[c] then d.lists[c] = {} end
    return d.lists[c]
end
local function SpellNI(id)
    if not id then return end
    if C_Spell and C_Spell.GetSpellInfo then
        local ok, info = pcall(C_Spell.GetSpellInfo, id)
        if ok and type(info) == "table" then return info.name, info.iconID end
    end
    local ok, n, _, ic = pcall(GetSpellInfo, id)
    if ok then return n, ic end
end

----------------------------------------------------------------------
-- 상태
----------------------------------------------------------------------
local slots = {}        -- [토템 칸] = { name, icon, start, dur }
local casts = {}        -- [주문 이름] = { start, dur } (버프 · 디버프를 건 순간)
local lastCast          -- { name, icon, t }
local hawks = {}        -- { start, dur, icon, name } · 최대 2

local function LearnDur(name, dur)
    if type(name) == "string" and type(dur) == "number" and dur > 0 and not Secret(name) and not Secret(dur) then
        DB().dur[name] = dur
    end
end
local function DurOf(name) return name and (DB().dur[name] or KNOWN_DUR[name]) end

local function ReadSlot(i)
    local ok, have, name, start, dur, icon = pcall(GetTotemInfo, i)
    if not ok then return end
    if not (Secret(have) or Secret(name) or Secret(start) or Secret(dur) or Secret(icon)) then
        if have and dur and dur > 0 then
            slots[i] = { name = name, icon = icon, start = start, dur = dur }
            LearnDur(name, dur)
        else
            slots[i] = nil
        end
        return
    end
    -- 숨김 값: 방금 쓴 주문으로 짐작 (1초 안)
    if lastCast and GetTime() - lastCast.t < 1 then
        local dd = DurOf(lastCast.name)
        if dd then slots[i] = { name = lastCast.name, icon = lastCast.icon, start = lastCast.t, dur = dd } end
    end
end

-- 오라 읽기 (안 숨겨진 값일 때만) → 남은 초 · 길이 · 있음/없음
local function ReadAura(unit, name, filter)
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataBySpellName) then return end
    local ok, a = pcall(C_UnitAuras.GetAuraDataBySpellName, unit, name, filter)
    if not ok then return end
    if a == nil then return "none" end
    if Secret(a) then return end
    local ex, du = a.expirationTime, a.duration
    if Secret(ex) or Secret(du) or type(ex) ~= "number" then return end
    if ex == 0 then return "none" end
    return "ok", ex, du
end

-- 이름으로 못 찾으면 (버프 이름이 주문 이름과 다를 때) 주문 번호 · 아이콘으로 한 번 더
local function FindAura(unit, id, name, icon, filter)
    local st, ex, du = ReadAura(unit, name, filter)
    if st == "ok" then return st, ex, du end
    if not (C_UnitAuras and C_UnitAuras.GetAuraDataByIndex) then return st end
    for i = 1, 40 do
        local ok, a = pcall(C_UnitAuras.GetAuraDataByIndex, unit, i, filter)
        if not ok or a == nil then break end
        if Secret(a) then return end
        local sid, n, ic = a.spellId, a.name, a.icon
        if not (Secret(sid) or Secret(n) or Secret(ic)) and (sid == id or n == name or (icon and ic == icon)) then
            local ex2, du2 = a.expirationTime, a.duration
            if Secret(ex2) or Secret(du2) then return end
            if type(ex2) ~= "number" or ex2 == 0 then return "perm" end
            return "ok", ex2, du2
        end
    end
    return st or "none"
end

----------------------------------------------------------------------
-- 카드
----------------------------------------------------------------------
local holder, mover
local cards, pool = {}, {}
local ORANGE, RED = { 1, 0.81, 0.44 }, { 1, 0.42, 0.35 }

-- 둥근 사각형을 owner 위에 그리되 자리는 to 에 맞춰요 (owner 의 그림 층을 쓰면서 안쪽으로 비켜 그리기)
local function RR(owner, to, r, layer, sub)
    local o = { tex = {} }
    local function add(t) t:SetDrawLayer(layer, sub); o.tex[#o.tex + 1] = t; return t end
    for pt, tc in pairs({ TOPLEFT = { 0, 0.5, 0, 0.5 }, TOPRIGHT = { 0.5, 1, 0, 0.5 }, BOTTOMLEFT = { 0, 0.5, 0.5, 1 }, BOTTOMRIGHT = { 0.5, 1, 0.5, 1 } }) do
        local t = add(owner:CreateTexture()); t:SetTexture(MEDIA .. "circle"); t:SetTexCoord(tc[1], tc[2], tc[3], tc[4]); t:SetSize(r, r); t:SetPoint(pt, to, pt, 0, 0)
    end
    local m = add(owner:CreateTexture()); m:SetTexture(ns.WHITE); m:SetPoint("TOPLEFT", to, "TOPLEFT", r, 0); m:SetPoint("BOTTOMRIGHT", to, "BOTTOMRIGHT", -r, 0)
    local l = add(owner:CreateTexture()); l:SetTexture(ns.WHITE); l:SetPoint("TOPLEFT", to, "TOPLEFT", 0, -r); l:SetPoint("BOTTOMRIGHT", to, "BOTTOMLEFT", r, r)
    local rt = add(owner:CreateTexture()); rt:SetTexture(ns.WHITE); rt:SetPoint("TOPRIGHT", to, "TOPRIGHT", 0, -r); rt:SetPoint("BOTTOMLEFT", to, "BOTTOMRIGHT", -r, r)
    function o:SetColor(c, a) for _, t in ipairs(self.tex) do t:SetVertexColor(c[1], c[2], c[3], a or 1) end end
    return o
end

local function MakeCard(parent)
    local c = CreateFrame("Frame", nil, parent or holder)
    c:SetSize(250, 52)
    -- 시안처럼: 카드 모양 그대로 색 판 위에 · 진한 판을 왼쪽만 5 비켜서 덮어요 → 왼쪽 가장자리가 모서리까지 둥글게 감싸는 색 테
    -- 색 판은 왼쪽 30 만 (오른쪽 모서리에 색 테두리가 비쳐 잘린 듯 보이던 것 막기)
    c.accF = CreateFrame("Frame", nil, c); c.accF:SetPoint("TOPLEFT", 0, 0); c.accF:SetPoint("BOTTOMLEFT", 0, 0); c.accF:SetWidth(30)
    c.acc = RR(c, c.accF, 12, "BACKGROUND", 0); c.acc:SetColor(ORANGE, 1)
    c.inner = CreateFrame("Frame", nil, c); c.inner:SetPoint("TOPLEFT", 5, 0); c.inner:SetPoint("BOTTOMRIGHT", 0, 0)
    c.bg = RR(c, c.inner, 12, "BACKGROUND", 1); c.bg:SetColor({ 0.1, 0.067, 0.05 }, 1)
    c.icb = c:CreateTexture(nil, "ARTWORK"); c.icb:SetTexture(MEDIA .. "mm_squircle"); c.icb:SetSize(36, 36); c.icb:SetPoint("LEFT", 13, 0); c.icb:SetVertexColor(0.23, 0.16, 0.13, 1)
    c.ic = c:CreateTexture(nil, "OVERLAY"); c.ic:SetSize(30, 30); c.ic:SetPoint("CENTER", c.icb, "CENTER"); c.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    local m = c:CreateMaskTexture(); m:SetTexture(MEDIA .. "mm_squircle", "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE"); m:SetAllPoints(c.ic); c.ic:AddMaskTexture(m)
    c.name = ns.Font(c, 13.5, { 1, 1, 1 }); c.name:SetPoint("TOPLEFT", c.icb, "TOPRIGHT", 9, -1); c.name:SetJustifyH("LEFT"); c.name:SetWordWrap(false); c.name:SetWidth(130)
    c.sec = ns.Font(c, 13.5, ORANGE); c.sec:SetPoint("TOPRIGHT", c, "TOPRIGHT", -12, -9)
    c.msg = ns.Font(c, 10.5, { 0.8, 0.72, 0.69 }); c.msg:SetPoint("TOPLEFT", c.name, "BOTTOMLEFT", 0, -2); c.msg:SetJustifyH("LEFT")
    c.barBg = c:CreateTexture(nil, "ARTWORK"); c.barBg:SetTexture(ns.WHITE); c.barBg:SetHeight(3)
    c.barBg:SetPoint("BOTTOMLEFT", c.icb, "BOTTOMRIGHT", 9, 1); c.barBg:SetPoint("RIGHT", c, "RIGHT", -12, 0); c.barBg:SetVertexColor(1, 1, 1, 0.1)
    c.bar = c:CreateTexture(nil, "OVERLAY"); c.bar:SetTexture(ns.WHITE); c.bar:SetHeight(3); c.bar:SetPoint("LEFT", c.barBg, "LEFT")
    -- 들어오기: 오른쪽에서 톡
    local ai = c:CreateAnimationGroup()
    local t1 = ai:CreateAnimation("Translation"); t1:SetOffset(-60, 0); t1:SetDuration(0.28); t1:SetSmoothing("OUT")
    local a1 = ai:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.2)
    ai:SetScript("OnPlay", function() c:ClearAllPoints(); c:SetPoint(c.pt[1], c.pt[2], c.pt[3], c.pt[4] + 60, c.pt[5]) end)
    ai:SetScript("OnFinished", function() c:ClearAllPoints(); c:SetPoint(unpack(c.pt)) end)
    c.ain = ai
    -- 나가기: 오른쪽으로 스르륵
    local ao = c:CreateAnimationGroup()
    local t2 = ao:CreateAnimation("Translation"); t2:SetOffset(70, 0); t2:SetDuration(0.3); t2:SetSmoothing("IN")
    local a2 = ao:CreateAnimation("Alpha"); a2:SetFromAlpha(1); a2:SetToAlpha(0); a2:SetDuration(0.3)
    ao:SetScript("OnFinished", function() c:Hide(); c:SetAlpha(1); pool[#pool + 1] = c end)
    c.aout = ao
    -- 곧 끝남: 두근
    local ap = c:CreateAnimationGroup(); ap:SetLooping("BOUNCE")
    local s = ap:CreateAnimation("Scale"); s:SetScaleFrom(1, 1); s:SetScaleTo(1.04, 1.04); s:SetDuration(0.3); s:SetSmoothing("IN_OUT")
    c.apulse = ap
    c:Hide()
    return c
end
local function Ding()
    local snd = DB().sound
    if snd == "off" then return end
    local f = (snd == "bunny") and "leel_at_pager.ogg" or "leel_black_chime.ogg"
    pcall(PlaySoundFile, MEDIA .. f, "Master")
end
local function Grow()
    local g = DB().grow
    if g == "up" or g == "down" then return g end
    local _, y = holder:GetCenter()
    local h = UIParent:GetHeight()
    return (y and h and y > h * 0.55) and "down" or "up"
end
local function Layout(list)
    local up = Grow() == "up"
    for i, c in ipairs(list) do
        local y = (i - 1) * 58
        c.pt = up and { "BOTTOMRIGHT", holder, "BOTTOMRIGHT", 0, y } or { "TOPRIGHT", holder, "TOPRIGHT", 0, -y }
        if not (c.ain:IsPlaying()) then c:ClearAllPoints(); c:SetPoint(unpack(c.pt)) end
    end
end
local function Paint(c, e)
    local d = DB()
    c.name:SetText(e.label)
    c.ic:SetTexture(e.icon or 134400)
    local full = d.warn == 0
    if full and e.rem > 5 then c.msg:SetText(L("남은 시간"))
    else c.msg:SetText(L(e.kind == "summon" and "곧 사라져요" or "다시 거세요")) end
    local red = e.rem <= d.red
    local col = red and RED or ORANGE
    c.acc:SetColor(col, 1)
    c.sec:SetTextColor(col[1], col[2], col[3])
    c.sec:SetText(("%.1f%s"):format(math.max(0, e.rem), L("초")))
    c.bar:SetVertexColor(col[1], col[2], col[3], 1)
    local w = c.barBg:GetWidth() or 150
    c.bar:SetWidth(math.max(0.1, w * math.min(1, e.rem / math.max(0.1, full and (e.total or e.rem) or d.warn))))
    if red and not c.apulse:IsPlaying() then c.apulse:Play() elseif not red and c.apulse:IsPlaying() then c.apulse:Stop() end
end

----------------------------------------------------------------------
-- 무엇이 끝나 가나
----------------------------------------------------------------------
local preview   -- 미리 보기 (이동 모드 · 시험) 끝나는 시각
local function Items()
    local d = DB()
    local now = GetTime()
    local out = {}
    if preview and now < preview then
        local r = (preview - now) % 6
        out[#out + 1] = { key = "p1", kind = "summon", label = L("첫 번째 매"), icon = 132172, rem = math.max(0.2, r * 0.6), total = 3.6 }
        out[#out + 1] = { key = "p2", kind = "debuff", label = L("독사 쐐기"), icon = 132204, rem = 4.2, total = 15 }
        return out
    end
    -- 매 소환: 소환물을 켰거나 목록에 매 소환을 넣었으면
    local wantHawk = d.summon
    if not wantHawk then
        for _, e in ipairs(MyList()) do
            local n = SpellNI(e.id)
            if e.id == HAWK_ID or (n and HAWK[n]) then wantHawk = true; break end
        end
    end
    for i = #hawks, 1, -1 do if hawks[i].start + hawks[i].dur <= now then table.remove(hawks, i) end end
    if wantHawk then
        for i, h in ipairs(hawks) do
            local rem = h.start + h.dur - now
            if d.warn == 0 or rem <= d.warn then
                out[#out + 1] = { key = "hawk" .. h.start, kind = "summon", label = (#hawks > 1 and (h.name .. " " .. i)) or h.name, icon = h.icon, rem = rem, total = h.dur }
            end
        end
    end
    if d.summon then
        local nth = 0
        for i = 1, (MAX_TOTEMS or 4) do
            local s = slots[i]
            if s and HAWK[s.name or ""] then s = nil end   -- 매는 위에서 따로
            if s then
                local rem = s.start + s.dur - now
                if rem <= 0 then slots[i] = nil
                elseif d.warn == 0 or rem <= d.warn then
                    nth = nth + 1
                    out[#out + 1] = { key = "s" .. i, kind = "summon", label = s.name or "?", icon = s.icon, rem = rem, total = s.dur }
                end
            end
        end
    end
    local inCombat = InCombatLockdown()
    for _, e in ipairs(MyList()) do
        local name, icon = SpellNI(e.id)
        if name and not HAWK[name] and e.id ~= HAWK_ID then
            local unit, filter = "player", "HELPFUL"
            if e.kind == "debuff" then unit, filter = "target", "HARMFUL|PLAYER" end
            local st, ex, du = FindAura(unit, e.id, name, icon, filter)
            local rem, total
            if st == "ok" then
                total = du
                rem = ex - now
                LearnDur(name, du)
                casts[name] = { start = ex - (du or 0), dur = du }
            elseif st == "none" and not inCombat then
                casts[name] = nil
            else
                local c = casts[name]
                if c and c.dur then rem = c.start + c.dur - now; total = c.dur; if rem <= 0 then casts[name] = nil; rem = nil end end
            end
            if rem and rem > 0 and (d.warn == 0 or rem <= d.warn) then
                out[#out + 1] = { key = "b" .. name, kind = e.kind, label = name, icon = icon, rem = rem, total = (type(total) == "number" and total > 0) and total or DurOf(name) }
            end
        end
    end
    table.sort(out, function(a, b) return a.rem < b.rem end)
    return out
end

local acc = 0
local function Tick(_, el)
    acc = acc + el
    if acc < 0.08 then return end
    acc = 0
    local d = DB()
    local list = (d.on ~= false) and Items() or {}
    local seen, order = {}, {}
    for _, e in ipairs(list) do
        seen[e.key] = true
        local c = cards[e.key]
        if not c then
            c = table.remove(pool) or MakeCard()
            cards[e.key] = c
            c:SetAlpha(1); c:Show()
            Layout({ c }); c.ain:Play()
            c.rd = nil
            -- 「전체」면 걸 때마다 울리지 않고 빨개질 때 한 번만 울려요
            if d.warn ~= 0 and not (preview and GetTime() < preview) then Ding() end
        end
        Paint(c, e)
        if e.rem <= d.red and not c.rd then
            c.rd = true
            if d.warn == 0 and not (preview and GetTime() < preview) then Ding() end
        end
        order[#order + 1] = c
    end
    for k, c in pairs(cards) do
        if not seen[k] then
            cards[k] = nil
            c.apulse:Stop()
            if c:IsShown() then c.aout:Play() else pool[#pool + 1] = c end
        end
    end
    Layout(order)
end

----------------------------------------------------------------------
-- 자리 (이동 모드)
----------------------------------------------------------------------
local function ApplyPos()
    local d = DB()
    local p = d.point or { "BOTTOMRIGHT", "BOTTOMRIGHT", -260, 230 }
    holder:ClearAllPoints(); holder:SetPoint(p[1], UIParent, p[2], p[3], p[4])
    holder:SetScale(d.scale or 1)
end
local function Build()
    if holder then return end
    holder = CreateFrame("Frame", "LeelUI_TimerHolder", UIParent)
    holder:SetSize(250, 110); holder:SetMovable(true); holder:SetClampedToScreen(true)
    holder:SetFrameStrata("MEDIUM")
    ApplyPos()
    holder:SetScript("OnUpdate", Tick)
    mover = CreateFrame("Frame", nil, holder)
    mover:SetAllPoints(); mover:SetFrameStrata("DIALOG"); mover:EnableMouse(true); mover:EnableMouseWheel(true)
    mover:RegisterForDrag("LeftButton")
    local tint = mover:CreateTexture(nil, "BACKGROUND"); tint:SetAllPoints(); tint:SetColorTexture(0.95, 0.7, 0.76, 0.1)
    mover:SetScript("OnDragStart", function() if not InCombatLockdown() then holder:StartMoving() end end)
    mover:SetScript("OnDragStop", function()
        holder:StopMovingOrSizing()
        local s = holder:GetScale()
        local r, b = holder:GetRight(), holder:GetBottom()
        if r and b then
            -- 오른쪽 아래 기준으로 저장 (화면 크기가 바뀌어도 그 쪽에 붙어 있게) · 이 창 크기 단위
            DB().point = { "BOTTOMRIGHT", "BOTTOMRIGHT", math.floor(r - UIParent:GetWidth() / s + 0.5), math.floor(b + 0.5) }
        end
        ApplyPos()
    end)
    mover:SetScript("OnMouseWheel", function(_, delta)
        local d = DB()
        d.scale = math.max(0.6, math.min(1.6, (d.scale or 1) + delta * 0.05))
        ApplyPos()
        if ns.MoveSizeTag then pcall(ns.MoveSizeTag, math.floor(d.scale * 100 + 0.5)) end
    end)
    mover:Hide()
    C_Timer.After(0, function() if ns.MoveSkin then ns.MoveSkin(mover, L("르엘 타이머")) end end)
    if ns.SetMoveMode then
        hooksecurefunc(ns, "SetMoveMode", function()
            mover:SetShown(ns.moving and true or false)
            preview = ns.moving and (GetTime() + 99999) or nil
        end)
    end
end
function ns.TimerResetPos() local d = DB(); d.point, d.scale = nil, nil; if holder then ApplyPos() end end
function ns.TimerPreview() preview = GetTime() + 8 end

-- 허브 미리 보기용: 같은 카드 · 같은 칠하기 · 보여 줄 예시 목록
function ns.TimerNewCard(parent) return MakeCard(parent) end
function ns.TimerPaint(c, e) Paint(c, e) end
function ns.TimerDB() return DB() end
function ns.TimerSamples()
    local out = {}
    local d = DB()
    if d.summon == true and MyClass() == "HUNTER" then
        out[#out + 1] = { key = "s", kind = "summon", label = L("첫 번째 매"), icon = 132172, total = 18 }
    end
    for _, e in ipairs(MyList()) do
        if #out >= 3 then break end
        local n, ic = SpellNI(e.id)
        if n then out[#out + 1] = { key = "b" .. n, kind = e.kind, label = n, icon = ic, total = DurOf(n) or 15 } end
    end
    if #out == 0 then
        out.ex = true
        out[1] = { key = "s", kind = "summon", label = L("첫 번째 매"), icon = 132172, total = 18 }
        out[2] = { key = "b", kind = "debuff", label = L("독사 쐐기"), icon = 132204, total = 15 }
    end
    return out
end

----------------------------------------------------------------------
-- 볼 주문 고르기 창 (주문책에서 끌어다 놓기)
----------------------------------------------------------------------
local pick
local function PickRefresh()
    if not pick then return end
    local list = MyList()
    for i, r in ipairs(pick.rows) do
        local e = list[i]
        if e then
            local n, ic = SpellNI(e.id)
            r.ic:SetTexture(ic or 134400); r.n:SetText(n or ("#" .. e.id))
            r.k.t:SetText(L(e.kind == "debuff" and "대상 디버프" or "내 버프"))
            r:Show()
        else r:Hide() end
    end
    pick.drop:ClearAllPoints(); pick.drop:SetPoint("TOPLEFT", 14, -54 - #list * 34)
    pick:SetHeight(54 + #list * 34 + 60)
end
local function AddFromCursor()
    local t, a, b, c = GetCursorInfo()
    if t ~= "spell" then return end
    local id = (type(c) == "number" and c) or (type(a) == "number" and b == nil and a) or nil
    if not id and a and b and GetSpellBookItemInfo then
        local ok, _, sid = pcall(GetSpellBookItemInfo, a, b); if ok then id = sid end
    end
    ClearCursor()
    if not id then return end
    local list = MyList()
    for _, e in ipairs(list) do if e.id == id then return end end
    if #list >= 8 then return end
    local harm = C_Spell and C_Spell.IsSpellHarmful and select(2, pcall(C_Spell.IsSpellHarmful, id))
    list[#list + 1] = { id = id, kind = harm and "debuff" or "buff" }
    PickRefresh()
end
function ns.TimerPick()
    if not pick then
        pick = CreateFrame("Frame", "LeelUI_TimerPick", UIParent)
        pick:SetSize(300, 200); pick:SetPoint("CENTER", 120, 0); pick:SetFrameStrata("FULLSCREEN_DIALOG"); pick:SetFrameLevel(400); pick:SetToplevel(true); pick:SetClampedToScreen(true)
        pick:EnableMouse(true); pick:SetMovable(true); pick:RegisterForDrag("LeftButton")
        pick:SetScript("OnDragStart", pick.StartMoving); pick:SetScript("OnDragStop", pick.StopMovingOrSizing)
        local sh = pick:CreateTexture(nil, "BACKGROUND", nil, -8); sh:SetTexture(MEDIA .. "tile_glow"); sh:SetPoint("TOPLEFT", -18, 18); sh:SetPoint("BOTTOMRIGHT", 18, -18); sh:SetVertexColor(0, 0, 0, 0.8)
        if ns.RoundPlate then ns.RoundPlate(pick, 14, { 0.1, 0.067, 0.055, 1 }, { 0.95, 0.7, 0.76, 1 })
        else local t = pick:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(0.1, 0.067, 0.055, 0.97) end
        local h = ns.Font(pick, 14, { 0.95, 0.7, 0.76 }); h:SetPoint("TOPLEFT", 14, -12); h:SetText(L("르엘 타이머 · 볼 주문"))
        local s = ns.Font(pick, 10.5, { 0.75, 0.68, 0.66 }); s:SetPoint("TOPLEFT", 14, -32); s:SetText(L("직업마다 따로 · 소환물(토템 칸)은 따로 안 넣어도 자동"))
        local x = CreateFrame("Button", nil, pick); x:SetSize(20, 20); x:SetPoint("TOPRIGHT", -8, -8)
        x.t = ns.Font(x, 14, { 0.85, 0.78, 0.76 }); x.t:SetPoint("CENTER"); x.t:SetText("×"); x:SetScript("OnClick", function() pick:Hide() end)
        pick.rows = {}
        for i = 1, 8 do
            local r = CreateFrame("Frame", nil, pick); r:SetSize(272, 30); r:SetPoint("TOPLEFT", 14, -54 - (i - 1) * 34)
            r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(24, 24); r.ic:SetPoint("LEFT"); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
            r.n = ns.Font(r, 12.5, { 1, 1, 1 }); r.n:SetPoint("LEFT", r.ic, "RIGHT", 8, 0); r.n:SetWidth(120); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
            r.k = CreateFrame("Button", nil, r); r.k:SetSize(78, 20); r.k:SetPoint("RIGHT", -26, 0)
            if ns.RoundRect then local o = ns.RoundRect(r.k, 10, { 0.23, 0.14, 0.16 }, "BACKGROUND", 0, 0) end
            r.k.t = ns.Font(r.k, 10.5, { 0.95, 0.7, 0.76 }); r.k.t:SetPoint("CENTER")
            r.k:SetScript("OnClick", function() local e = MyList()[i]; if e then e.kind = (e.kind == "debuff") and "buff" or "debuff"; PickRefresh() end end)
            r.x = CreateFrame("Button", nil, r); r.x:SetSize(20, 20); r.x:SetPoint("RIGHT")
            r.x.t = ns.Font(r.x, 13, { 0.75, 0.68, 0.66 }); r.x.t:SetPoint("CENTER"); r.x.t:SetText("×")
            r.x:SetScript("OnClick", function() table.remove(MyList(), i); PickRefresh() end)
            pick.rows[i] = r
        end
        local dr = CreateFrame("Button", nil, pick); dr:SetSize(272, 40)
        if ns.RoundRect then local o = ns.RoundRect(dr, 10, { 0.95, 0.7, 0.76 }, "BACKGROUND", 0, 0); if o and o.SetColor then o:SetColor({ 0.95, 0.7, 0.76 }, 0.12) end end
        dr.t = ns.Font(dr, 12, { 0.95, 0.7, 0.76 }); dr.t:SetPoint("CENTER"); dr.t:SetText(L("+ 주문책에서 주문을 끌어다 놓기"))
        dr:SetScript("OnReceiveDrag", AddFromCursor)
        dr:SetScript("OnClick", AddFromCursor)
        pick.drop = dr
        tinsert(UISpecialFrames, "LeelUI_TimerPick")
    end
    PickRefresh()
    pick:Show()
end

----------------------------------------------------------------------
-- 이벤트
----------------------------------------------------------------------
local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("PLAYER_TOTEM_UPDATE")
ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
ev:SetScript("OnEvent", function(_, e, a1, _, a3)
    if e == "PLAYER_LOGIN" then
        if not ns.db then return end
        DB(); Build()
    elseif e == "PLAYER_ENTERING_WORLD" then
        for i = 1, (MAX_TOTEMS or 4) do ReadSlot(i) end
    elseif e == "PLAYER_TOTEM_UPDATE" then
        if type(a1) == "number" and not Secret(a1) then ReadSlot(a1) end
    elseif e == "UNIT_SPELLCAST_SUCCEEDED" then
        if a1 ~= "player" or Secret(a3) or type(a3) ~= "number" then return end
        local name, icon = SpellNI(a3)
        if not name or Secret(name) then return end
        lastCast = { name = name, icon = icon, t = GetTime() }
        if HAWK[name] or a3 == HAWK_ID then
            hawks[#hawks + 1] = { start = GetTime(), dur = DurOf(name) or 18, icon = icon, name = name }
            while #hawks > 2 do table.remove(hawks, 1) end
        end
        -- 고른 버프 · 디버프를 걸었으면: 건 순간부터 세기 (배운 길이로)
        for _, en in ipairs(ns.db and MyList() or {}) do
            local n = SpellNI(en.id)
            if n == name then
                local dd = DurOf(name)
                casts[name] = { start = GetTime(), dur = dd }
            end
        end
    end
end)

SLASH_LEELTIMER1 = "/르엘타이머"; SLASH_LEELTIMER2 = "/leeltimer"
SlashCmdList.LEELTIMER = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "확인" or msg == "check" then
        local d = DB()
        local pr = function(t) print(L("|cfff2b3c2[르엘 타이머]|r ") .. t) end
        pr(L("켜짐 %s · 카드 뜨는 때 %s · 빨강 %s초 · 소환물 %s"):format(tostring(d.on ~= false), d.warn == 0 and L("전체") or (d.warn .. L("초 남았을 때")), tostring(d.red), tostring(d.summon)))
        local list = MyList()
        if #list == 0 then pr(L("고른 주문이 없어요 · /르엘타이머 로 주문책에서 끌어다 놓아 주세요")) end
        for _, e in ipairs(list) do
            local name, icon = SpellNI(e.id)
            local unit, filter = "player", "HELPFUL"
            if e.kind == "debuff" then unit, filter = "target", "HARMFUL|PLAYER" end
            local st, ex, du = FindAura(unit, e.id, name or "", icon, filter)
            local c = name and casts[name]
            local state = st == "ok" and (L("걸려 있음 · %.0f초 남음 / %.0f초"):format(ex - GetTime(), du or 0))
                or st == "perm" and L("걸려 있지만 끝나는 시간이 없는 버프예요 (카드가 안 떠요)")
                or st == "none" and L("지금 안 걸려 있어요")
                or L("게임이 값을 숨겨요 (전투 중) · 건 순간부터 세요")
            pr(L("%s [%s] 번호 %s · %s · 배운 길이 %s%s"):format(tostring(name), e.kind == "debuff" and L("대상 디버프") or L("내 버프"), tostring(e.id), state,
                tostring(DurOf(name) or L("모름")), c and L(" · 건 지 %.0f초"):format(GetTime() - c.start) or ""))
        end
        return
    end
    if msg == "시험" or msg == "test" then ns.TimerPreview()
    else ns.TimerPick() end
end

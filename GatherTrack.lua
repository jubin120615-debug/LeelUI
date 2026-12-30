-- LeelUI / GatherTrack.lua (2026-12)
-- 채집 길 보조 두 가지
--   ① 추적 맞추기: 약초 찾기 · 광물 찾기는 한 번에 하나만 켜져요 → 다음 갈 자리의 종류에 맞춰 르엘이 바꿔요
--      (게임이 애드온의 추적 바꾸기를 막으면: 알약을 누르거나 단축키로 바꿔요)
--   ② 허탕 기록: 자리마다 「캠 · 허탕」을 세서, 허탕이 잦은 자리는 길에서 뒤로 · 계속 비면 빼요
local addonName, ns = ...
local function L(s) return ns.L and ns.L(s) or s end
local function DB()
    ns.db.gather = ns.db.gather or {}
    local d = ns.db.gather
    d.stat = d.stat or {}
    return d
end
local HERB, ORE, PINK, DIM = { 0.5, 0.88, 0.48 }, { 0.91, 0.75, 0.44 }, { 0.949, 0.702, 0.761 }, { 0.66, 0.58, 0.57 }

----------------------------------------------------------------------
-- ② 허탕 기록
--   자리 = 종류 + 25m 칸 · { h = 캔 횟수, x = 허탕 횟수, t = 마지막 허탕 시각 }
--   허탕은 5일 지나면 잊어요 (사람이 몰린 날의 기록이 오래 남지 않게)
----------------------------------------------------------------------
local MISS_KEEP = 5 * 86400
local function Key(n) return (n.kind or "?") .. ":" .. math.floor(n.wx / 25) .. ":" .. math.floor(n.wy / 25) end
local function Cell(n, m, make)
    if not (n and n.wx and m) then return end
    local d = DB()
    local t = d.stat[m]
    if not t then if not make then return end; t = {}; d.stat[m] = t end
    local k = Key(n)
    local c = t[k]
    if not c and make then c = { h = 0, x = 0 }; t[k] = c end
    if c and c.x > 0 and c.t and time() - c.t > MISS_KEEP then c.x = 0 end
    return c, k
end
local pend = {}        -- 닿았는데 아직 안 캔 자리: 40초 안에 캐면 「캠」, 아니면 「허탕」
local lastHit = {}
function ns.GStatHit(n, m)
    local c, k = Cell(n, m, true)
    if not c then return end
    local now = GetTime()
    if lastHit.k == k and now - (lastHit.t or 0) < 5 then return end
    lastHit.k, lastHit.t = k, now
    c.h = c.h + 1
    if c.x > 0 then c.x = c.x - 1 end      -- 캐면 허탕 하나를 지워요
    -- 방금 (3분 안) 「허탕」으로 넘긴 바로 옆 자리 (45m 안) 도 지워요: 스스로 넘긴 뒤에 가서 캔 경우
    local tnow = time()
    for kk, cc in pairs(DB().stat[m] or {}) do
        if cc ~= c and cc.x > 0 and cc.t and tnow - cc.t < 180 and cc.wx and kk:sub(1, #n.kind + 1) == n.kind .. ":"
            and (cc.wx - n.wx) ^ 2 + (cc.wy - n.wy) ^ 2 < 45 * 45 then cc.x = cc.x - 1 end
    end
    -- 방금 닿아서 「허탕 후보」로 올려 둔 근처 자리는 취소
    for i = #pend, 1, -1 do
        local p = pend[i]
        if p.m == m and p.kind == n.kind and (p.wx - n.wx) ^ 2 + (p.wy - n.wy) ^ 2 < 60 * 60 then table.remove(pend, i) end
    end
end
function ns.GStatMiss(n, m)
    local c = Cell(n, m, true)
    if not c then return end
    c.x = c.x + 1; c.t = time()
    c.wx, c.wy = math.floor(n.wx), math.floor(n.wy)
end
function ns.GStatArrive(n, m)
    if not (n and n.wx and m) then return end
    for _, p in ipairs(pend) do if p.m == m and p.kind == n.kind and p.wx == n.wx and p.wy == n.wy then return end end
    pend[#pend + 1] = { m = m, kind = n.kind, wx = n.wx, wy = n.wy, t = GetTime() }
end
-- 훑으면서 「미니맵에 들어왔고 그 종류 추적이 켜져 있었다」 = 본 횟수 (허탕과는 따로 세요)
function ns.GStatSeen(n, m)
    local c = Cell(n, m, true)
    if c then c.s = (c.s or 0) + 1 end
end
function ns.GStatGet(n, m)
    local c = Cell(n, m)
    if c then return c.h or 0, c.x or 0 end
    return 0, 0
end
-- 길 짤 때: 거리 곱 (허탕이 잦을수록 뒤로) · 빼기 (네 번 넘게 비고 한 번도 못 캔 자리)
function ns.GStatPen(n, m)
    local h, x = ns.GStatGet(n, m)
    local bad = x - 2 * h
    if bad <= 0 then return 1 end
    return 1 + 0.35 * math.min(4, bad)
end
function ns.GStatDrop(n, m)
    local h, x = ns.GStatGet(n, m)
    return h == 0 and x >= 4
end
C_Timer.NewTicker(5, function()
    if not ns.db then return end
    local now = GetTime()
    for i = #pend, 1, -1 do
        local p = pend[i]
        if now - p.t > 40 then
            table.remove(pend, i)
            pcall(ns.GStatMiss, p, p.m)
        end
    end
end)

----------------------------------------------------------------------
-- 훑는 길: 후보 자리들을 미니맵 원 몇 개로 덮기
--   칸 (원 반지름의 0.7배) 마다 후보의 한가운데를 「꺾는 곳」으로 → 다른 꺾는 곳의 원에 다 들어가는 곳은 빼요
--   꺾는 곳 = { x, y, wx, wy, kind (많은 쪽), name, sweep = true, cover = { 후보 … } }
----------------------------------------------------------------------
function ns.GatherSweepPts(cand, m)
    local R = math.max(70, ns.GatherTrackRange() * 0.8)
    local S = R * 0.7
    local cells, order = {}, {}
    for _, n in ipairs(cand) do
        if n.wx and n.x then
            n.seenT = nil
            local k = math.floor(n.wx / S) .. ":" .. math.floor(n.wy / S)
            local c = cells[k]
            if not c then c = { list = {}, sx = 0, sy = 0, swx = 0, swy = 0, h = 0, o = 0 }; cells[k] = c; order[#order + 1] = c end
            c.list[#c.list + 1] = n
            c.sx, c.sy, c.swx, c.swy = c.sx + n.x, c.sy + n.y, c.swx + n.wx, c.swy + n.wy
            if n.kind == "ore" then c.o = c.o + 1 else c.h = c.h + 1 end
        end
    end
    local pts = {}
    for _, c in ipairs(order) do
        local k = #c.list
        pts[#pts + 1] = { x = c.sx / k, y = c.sy / k, wx = c.swx / k, wy = c.swy / k, kind = c.o > c.h and "ore" or "herb",
            name = L("훑는 곳"), sweep = true, db = true, cover = c.list, n = k }
    end
    -- 후보가 많은 곳부터 남기고, 이미 남긴 원들에 후보가 다 들어가는 곳은 빼요
    table.sort(pts, function(a, b) return a.n > b.n end)
    local keep, R2 = {}, R * R
    for _, p in ipairs(pts) do
        local need = false
        for _, n in ipairs(p.cover) do
            local got = false
            for _, q in ipairs(keep) do if (q.wx - n.wx) ^ 2 + (q.wy - n.wy) ^ 2 <= R2 then got = true; break end end
            if not got then need = true; break end
        end
        if need then keep[#keep + 1] = p end
    end
    -- 뺀 곳의 후보는 그 후보를 덮는 남은 곳에 넘겨요 (다 봤는지 셀 때 쓰여요)
    local kept = {}
    for _, q in ipairs(keep) do kept[q] = true; q.cover = {} end
    for _, n in ipairs(cand) do
        if n.wx then
            local bq, bd
            for _, q in ipairs(keep) do
                local dd = (q.wx - n.wx) ^ 2 + (q.wy - n.wy) ^ 2
                if not bd or dd < bd then bq, bd = q, dd end
            end
            if bq then bq.cover[#bq.cover + 1] = n end
        end
    end
    return keep
end

----------------------------------------------------------------------
-- ① 추적 맞추기
----------------------------------------------------------------------
local FIND = { herb = 2383, ore = 2580 }
local function SpellName(id)
    if C_Spell and C_Spell.GetSpellName then local ok, n = pcall(C_Spell.GetSpellName, id); if ok and n then return n end end
    if GetSpellInfo then local ok, n = pcall(GetSpellInfo, id); if ok then return n end end
end
local function SpellTex(id)
    if C_Spell and C_Spell.GetSpellTexture then local ok, t = pcall(C_Spell.GetSpellTexture, id); if ok and t then return t end end
    if GetSpellTexture then local ok, t = pcall(GetSpellTexture, id); if ok then return t end end
end
-- 지금 추적 목록: { herb = { i, active, tex, name }, ore = …, other = 다른 추적 주문이 켜져 있음 }
local function Scan()
    local M = C_Minimap
    if not (M and M.GetNumTrackingTypes and M.GetTrackingInfo) then return end
    local okN, num = pcall(M.GetNumTrackingTypes)
    if not okN or type(num) ~= "number" then return end
    local out = {}
    for i = 1, num do
        local ok, a, b, c, d, _, f = pcall(M.GetTrackingInfo, i)
        if ok and a ~= nil then
            local name, tex, active, typ, sid
            if type(a) == "table" then name, tex, active, typ, sid = a.name, a.texture, a.active, a.type, a.spellID
            else name, tex, active, typ, sid = a, b, c, d, f end
            local kind
            for k, id in pairs(FIND) do
                if sid == id or (name and name == SpellName(id)) or (tex and tex == SpellTex(id)) then kind = k end
            end
            if kind then out[kind] = { i = i, active = active and true or false, tex = tex, name = name }
            elseif active and typ == "spell" then out.other = true end
        end
    end
    return out
end
ns.GatherTrackScan = Scan

local st = { last = 0, fail = 0 }
-- 지금 켜야 할 쪽: 가까이 (130m 안) 있는 안 간 정류장 가운데 가장 가까운 것의 종류 · 없으면 지금 갈 곳의 종류
local function Want()
    local route = ns.GatherRoute and ns.GatherRoute()
    if not (route and route.map and route.list and #route.list > 0) then return end
    local tgt = route.list[route.cur]
    if not tgt then return end
    local m, _, _, wx, wy = ns.GatherMe()
    -- 훑는 길: 미니맵 안에 아직 안 본 약초 · 광맥 후보가 둘 다 있으면 3초마다 번갈아, 한쪽만 있으면 그쪽
    if route.sweep and tgt.sweep and route.cand then
        local has = {}
        if m == route.map and wx then
            local R2 = ns.GatherTrackRange() ^ 2
            for _, n in ipairs(route.cand) do
                if not n.seenT and n.wx and (n.wx - wx) ^ 2 + (n.wy - wy) ^ 2 < R2 then has[n.kind] = true end
            end
        end
        if has.herb and has.ore then
            st.alt = st.alt or "herb"
            if GetTime() - (st.altT or 0) > 3 then st.alt = st.alt == "herb" and "ore" or "herb"; st.altT = GetTime() end
            return st.alt, tgt, tgt
        end
        return (has.herb and "herb") or (has.ore and "ore") or tgt.kind, tgt, tgt
    end
    local best, bd = tgt, nil
    if m == route.map and wx then
        local N = #route.list
        for k = 0, math.min(7, N - 1) do
            local n = route.list[(route.cur - 1 + k) % N + 1]
            if n and n.wx then
                local d = math.sqrt((n.wx - wx) ^ 2 + (n.wy - wy) ^ 2)
                if d < ns.GatherTrackRange() and (not bd or d < bd) then best, bd = n, d end
            end
        end
    end
    return best.kind, best, tgt
end

-- 노란 점이 보이는 거리: 미니맵에 보이는 반지름 (확대하면 줄어요) · 게임 안에서 미니맵 안이면 어디든 뜨는 걸 확인 (가장자리만 조금 빼요)
function ns.GatherTrackRange()
    local r
    if C_Minimap and C_Minimap.GetViewRadius then local ok, v = pcall(C_Minimap.GetViewRadius); if ok and type(v) == "number" and v > 20 then r = v end end
    -- 가운데 미니맵 (화면 가득 · 네모) 은 위아래가 화면 밖으로 잘려요: 화면에 보이는 만큼만
    return (r or 150) * 0.92
end
local function Busy()
    if InCombatLockdown() or UnitIsDeadOrGhost("player") then return true end
    if UnitOnTaxi and UnitOnTaxi("player") then return true end
    if (UnitCastingInfo and UnitCastingInfo("player")) or (UnitChannelInfo and UnitChannelInfo("player")) then return true end
    if IsInInstance and select(1, IsInInstance()) then return true end
    return false
end
-- 추적 바꾸기 · src = "auto" (르엘이 스스로) / "click" (누른 것)
local function Switch(kind, src)
    local sc = Scan()
    local e = sc and sc[kind]
    if not (e and C_Minimap.SetTracking) or e.active then return end
    st.last, st.kind, st.src = GetTime(), kind, src
    pcall(C_Minimap.SetTracking, e.i, true)
    C_Timer.After(1.8, function()
        if st.kind ~= kind then return end
        local s2 = Scan()
        local okNow = s2 and s2[kind] and s2[kind].active
        if okNow then st.fail = 0
        elseif src == "auto" and not Busy() then
            st.fail = st.fail + 1
            if st.fail >= 3 and not DB().trackBlocked then
                DB().trackBlocked = true
                ns.Print(L("추적을 스스로 바꾸지 못했어요. 추적 알약을 누르거나 단축키로 바꿔 주세요."))
            end
        end
        if ns.GatherTrackPaint then ns.GatherTrackPaint() end
    end)
end
-- 게임이 「애드온은 못 해요」라고 막으면: 다시 시도하지 않고 누르기 방식으로
do
    local f = CreateFrame("Frame")
    f:RegisterEvent("ADDON_ACTION_BLOCKED"); f:RegisterEvent("ADDON_ACTION_FORBIDDEN")
    f:SetScript("OnEvent", function(_, e, who)
        if who ~= addonName or not ns.db then return end
        if st.src ~= "auto" or GetTime() - (st.last or 0) > 1.5 then return end
        if not DB().trackBlocked then
            DB().trackBlocked = true
            ns.Print(L("이 게임은 애드온이 추적을 스스로 바꾸는 걸 막아요. 추적 알약을 누르거나 단축키로 바꿔 주세요."))
        end
        C_Timer.After(0, function()
            if StaticPopup_Hide then pcall(StaticPopup_Hide, "ADDON_ACTION_FORBIDDEN") end
            if ns.GatherTrackPaint then ns.GatherTrackPaint() end
        end)
    end)
end
-- 누르기 · 단축키: 켜야 할 쪽으로 (이미 맞으면 반대쪽으로)
function ns.GatherTrackToggle()
    local sc = Scan()
    if not (sc and sc.herb and sc.ore) then return end
    local want = Want()
    local to = (want and not sc[want].active) and want or (sc.herb.active and "ore" or "herb")
    Switch(to, "click")
    C_Timer.After(0.3, function() if ns.GatherTrackPaint then ns.GatherTrackPaint() end end)
end
_G.LeelUI_GatherTrack = ns.GatherTrackToggle
_G.BINDING_NAME_LEELUI_DMAPBIG = "던전 전체 지도: 크게 / 작게"
_G.BINDING_NAME_LEELUI_DMAPNEXT = "던전 전체 지도: 다음 층"
_G.BINDING_NAME_LEELUI_DMAPPREV = "던전 전체 지도: 이전 층"
_G.BINDING_NAME_LEELUI_GATHERTRACK = "채집 길: 약초 ↔ 광물 추적 바꾸기"

local function Sec(v) return ns.IsSecret and ns.IsSecret(v) end
-- (미니맵에 뜬 채집물을 애드온이 읽는 길은 없어요: 2026-12-22 게임 안에서 확인 · 비네트 0개 · C_Minimap 에 읽는 함수 없음)

----------------------------------------------------------------------
-- 추적 알약 (채집 창 위): [아이콘] 광물 추적 · 다음: 주석 광맥 · 캠 2 허탕 3
----------------------------------------------------------------------
-- D안 (2026-12-22): 판 · 알약 없이 글자와 아이콘만 채집 창 위에 한 줄
--   왼쪽 [아이콘] 광물 추적 (누르면 바꾸기) · 오른쪽 [F] 넘기기 (갈 자리가 미니맵에 들어오면 밝아져요)
local pill
local function KeyText(key)
    if not key or key == "" then return nil end
    key = key:gsub("SHIFT%-", "S-"):gsub("CTRL%-", "C-"):gsub("ALT%-", "A-"):gsub("BUTTON", "M"):gsub("NUMPAD", "N")
    return key
end
local function MakePill()
    pill = CreateFrame("Frame", "LeelUI_GatherTrackPill", UIParent)
    pill:SetSize(200, 22); pill:SetFrameStrata("MEDIUM")
    -- 왼쪽: 추적
    local tr = CreateFrame("Button", nil, pill)
    tr:SetHeight(22); tr:SetPoint("LEFT", 2, 0)
    tr:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    tr.ic = tr:CreateTexture(nil, "ARTWORK"); tr.ic:SetSize(16, 16); tr.ic:SetPoint("LEFT", 0, 0); tr.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
    tr.t = tr:CreateFontString(nil, "OVERLAY"); tr.t:SetFont(ns.FONT, 12, "OUTLINE"); tr.t:SetPoint("LEFT", tr.ic, "RIGHT", 5, 0)
    tr.t:SetShadowColor(0, 0, 0, 0.9); tr.t:SetShadowOffset(1, -1)
    local ag = tr.t:CreateAnimationGroup(); ag:SetLooping("BOUNCE")
    local al = ag:CreateAnimation("Alpha"); al:SetFromAlpha(1); al:SetToAlpha(0.35); al:SetDuration(0.6)
    tr.blink = ag
    tr:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            local d = DB()
            if d.trackBlocked then d.trackBlocked = nil; d.trackAuto = true; st.fail = 0
                ns.Print(L("추적 스스로 바꾸기를 다시 시험해요."))
            else
                d.trackAuto = d.trackAuto == false
                ns.Print(d.trackAuto == false and L("추적 맞추기를 껐어요.") or L("추적 맞추기를 켰어요."))
            end
            ns.GatherTrackPaint()
        else ns.GatherTrackToggle() end
    end)
    tr:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("추적 맞추기"), 1, 1, 1)
        GameTooltip:AddLine(L("약초 찾기 · 광물 찾기는 한 번에 하나만 켜져요. 다음 갈 자리에 맞춰 바꿔요."), 0.8, 0.8, 0.8, true)
        local d = DB()
        if d.trackAuto == false then GameTooltip:AddLine(L("지금: 꺼짐"), 0.7, 0.7, 0.7)
        elseif d.trackBlocked then GameTooltip:AddLine(L("지금: 누르면 바뀜 (게임이 스스로 바꾸기를 막아요)"), 1, 0.82, 0.4, true)
        else GameTooltip:AddLine(L("지금: 스스로 바꿈"), 0.56, 0.86, 0.61) end
        if pill.stat then GameTooltip:AddLine(pill.stat, 0.8, 0.8, 0.8) end
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(L("왼쪽 누르기: 약초 ↔ 광물 바꾸기"), 0.75, 0.75, 0.75)
        GameTooltip:AddLine(d.trackBlocked and L("오른쪽 누르기: 스스로 바꾸기 다시 시험") or L("오른쪽 누르기: 켜기 / 끄기"), 0.75, 0.75, 0.75)
        GameTooltip:AddLine(L("단축키: 르엘 UI 설정 › 채집 길에서 정해요"), 0.6, 0.6, 0.6)
        GameTooltip:AddLine(L("미니맵에서 흐린 표시 = 지금 추적이 꺼진 종류예요"), 0.6, 0.6, 0.6, true)
        GameTooltip:Show()
    end)
    tr:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pill.tr = tr
    -- 오른쪽: [키] 넘기기
    local sk = CreateFrame("Button", nil, pill)
    sk:SetHeight(22); sk:SetPoint("RIGHT", -2, 0)
    sk.t = sk:CreateFontString(nil, "OVERLAY"); sk.t:SetFont(ns.FONT, 12, "OUTLINE"); sk.t:SetPoint("RIGHT", 0, 0)
    sk.t:SetShadowColor(0, 0, 0, 0.9); sk.t:SetShadowOffset(1, -1); sk.t:SetTextColor(1, 1, 1); sk.t:SetText(L("넘기기"))
    sk.cap = CreateFrame("Frame", nil, sk); sk.cap:SetHeight(17); sk.cap:SetPoint("RIGHT", sk.t, "LEFT", -5, 0)
    if ns.RoundPlate then ns.RoundPlate(sk.cap, 5, { 0.165, 0.11, 0.125, 0.95 }, { PINK[1], PINK[2], PINK[3], 1 }) end
    sk.k = ns.Font(sk.cap, 10.5, PINK); sk.k:SetPoint("CENTER", 0, 0)
    sk:SetScript("OnClick", function() if ns.GatherSkip then ns.GatherSkip() end end)
    sk:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_TOP")
        GameTooltip:SetText(L("빈 자리 넘기기"), 1, 1, 1)
        GameTooltip:AddLine(L("갈 자리가 미니맵에 들어오면 밝아져요. 그 고리 안에 노란 점이 안 보이면 눌러요. 허탕으로 적고 다음 자리로 가요."), 0.8, 0.8, 0.8, true)
        GameTooltip:AddLine(L("단축키: 르엘 UI 설정 › 채집 길에서 정해요"), 0.6, 0.6, 0.6)
        GameTooltip:Show()
    end)
    sk:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pill.sk = sk
end
function ns.GatherTrackPaint()
    if not ns.db then return end
    local route = ns.GatherRoute and ns.GatherRoute()
    local sc = route and route.map and Scan()
    -- 약초 · 광물 추적을 둘 다 배웠을 때만 (하나뿐이면 바꿀 게 없어요)
    if not (sc and sc.herb and sc.ore) then if pill then pill:Hide() end; ns.gatherTrackKind = nil; return end
    if not pill then MakePill() end
    local hud = _G.LeelUI_GatherHud
    pill:ClearAllPoints()
    if hud and hud:IsShown() then
        pill:SetPoint("BOTTOMLEFT", hud, "TOPLEFT", 6, 3); pill:SetPoint("BOTTOMRIGHT", hud, "TOPRIGHT", -6, 3)
    else
        -- 채집 창을 숨겼을 때: 미니맵 묶음의 맨 아래 (단추 줄) 밑에 · 겹치지 않게
        local foot = ns.MinimapFoot or Minimap
        pill:SetPoint("TOPRIGHT", foot, "BOTTOMRIGHT", 0, -6); pill:SetWidth(210)
    end
    local now = sc.herb.active and "herb" or sc.ore.active and "ore" or nil
    ns.gatherTrackKind = now
    local want, near, tgt = Want()
    local d = DB()
    local tr, sk = pill.tr, pill.sk
    -- 왼쪽: 추적
    local e = now and sc[now]
    tr.ic:SetTexture(e and e.tex or (sc[want or "herb"].tex))
    tr.ic:SetDesaturated(not e)
    local need = want and want ~= now and d.trackAuto ~= false
    local blink = need and (d.trackBlocked or sc.other) and true or false
    if blink then
        tr.t:SetText(want == "ore" and L("눌러서 광물로") or L("눌러서 약초로"))
        tr.t:SetTextColor(PINK[1], PINK[2], PINK[3])
        if not tr.blink:IsPlaying() then tr.blink:Play() end
    else
        local col = now == "ore" and ORE or now == "herb" and HERB or DIM
        tr.t:SetText(now == "ore" and L("광물 추적") or now == "herb" and L("약초 추적") or L("추적 꺼짐"))
        tr.t:SetTextColor(col[1], col[2], col[3])
        tr.blink:Stop(); tr.t:SetAlpha(d.trackAuto == false and 0.6 or 1)
    end
    tr:SetWidth(16 + 5 + (tr.t:GetStringWidth() or 60))
    pill.stat = nil
    if tgt and not tgt.sweep and ns.GStatGet then
        local h, x = ns.GStatGet(tgt, route.map)
        if h + x > 0 then pill.stat = (L("이 자리 캠 %d · 허탕 %d")):format(h, x) end
    end
    -- 오른쪽: 넘기기 · 갈 자리가 미니맵 안이고 그 종류 추적이 2초 넘게 켜져 있었으면 밝게
    local ready = false
    if pill.kindNow ~= now then pill.kindNow, pill.kindT = now, GetTime() end
    if tgt and tgt.wx and now == tgt.kind and not tgt.sweep then
        local m, _, _, wx, wy = ns.GatherMe()
        if m == route.map and wx and GetTime() - (pill.kindT or 0) > 2 then
            local dd = math.sqrt((tgt.wx - wx) ^ 2 + (tgt.wy - wy) ^ 2)
            ready = dd < ns.GatherTrackRange() and dd > 8
        end
    end
    local key = KeyText(GetBindingKey and GetBindingKey("LEELUI_GATHERSKIP"))
    sk.cap:SetShown(key ~= nil)
    if key then sk.k:SetText(key); sk.cap:SetWidth(math.max(17, (sk.k:GetStringWidth() or 8) + 9)) end
    sk:SetWidth((sk.t:GetStringWidth() or 40) + (key and (sk.cap:GetWidth() + 5) or 0))
    sk:SetAlpha(ready and 1 or 0.4)
    sk:SetShown(not (tgt and tgt.sweep))
    pill:Show()
end
C_Timer.NewTicker(0.5, function()
    if not (ns.db and ns.GatherRoute) then return end
    local route = ns.GatherRoute()
    if not (route and route.map) then if pill and pill:IsShown() then pill:Hide() end; ns.gatherTrackKind = nil; return end
    local ok = pcall(ns.GatherTrackPaint)
    if not ok then return end
    local d = DB()
    -- 훑는 길: 미니맵 안에 들어왔고 그 종류 추적이 1.2초 넘게 켜져 있던 후보 = 「봤음」 · 꺾는 곳의 후보를 다 봤으면 다음으로
    do
        local now = ns.gatherTrackKind
        if st.nowKind ~= now then st.nowKind, st.nowT = now, GetTime() end
        if route.sweep and route.cand and now and GetTime() - (st.nowT or 0) > 1.2 then
            local m, _, _, wx, wy = ns.GatherMe()
            if m == route.map and wx then
                local R2 = (ns.GatherTrackRange() * 0.97) ^ 2
                for _, n in ipairs(route.cand) do
                    if not n.seenT and n.kind == now and n.wx and (n.wx - wx) ^ 2 + (n.wy - wy) ^ 2 < R2 then
                        n.seenT = GetTime()
                        if ns.GatherMarkDone then pcall(ns.GatherMarkDone, n, m, true) end
                        pcall(ns.GStatSeen, n, m)
                    end
                end
                local tgt = route.list[route.cur]
                if tgt and tgt.sweep and GetTime() - (st.advT or 0) > 1 then
                    local all = true
                    for _, c in ipairs(tgt.cover or {}) do if not c.seenT then all = false; break end end
                    if all and ns.GatherSweepAdvance then st.advT = GetTime(); pcall(ns.GatherSweepAdvance) end
                end
            end
        end
    end
    if d.trackAuto == false or d.trackBlocked then return end
    local sc = Scan()
    if not (sc and sc.herb and sc.ore) or sc.other then return end   -- 다른 추적 (야수 추적 등) 을 켜 두셨으면 건드리지 않아요
    local want = Want()
    if not want or sc[want].active then return end
    if Busy() or GetTime() - (st.last or 0) < 3 then return end
    Switch(want, "auto")
end)


----------------------------------------------------------------------
-- 단축키를 르엘 UI 설정에서 정하기 (게임 단축키 창에 안 가도 돼요)
----------------------------------------------------------------------
function ns.GatherBindKey(cmd, key)
    if InCombatLockdown() then ns.Print(L("전투 중에는 단축키를 바꿀 수 없어요.")) return end
    for _, k in ipairs({ GetBindingKey(cmd) }) do pcall(SetBinding, k) end
    if type(key) == "string" and key ~= "" then
        local was = GetBindingAction and GetBindingAction(key)
        pcall(SetBinding, key, cmd)
        if was and was ~= "" and was ~= cmd then
            local nm = (GetBindingName and GetBindingName(was)) or was
            ns.Print((L("%s 키는 「%s」에 쓰이고 있었어요. 이제 르엘 UI 에 써요.")):format(key, nm))
        end
    end
    local set = (GetCurrentBindingSet and GetCurrentBindingSet()) or 1
    pcall(SaveBindings, set)
    if ns.GatherTrackPaint then pcall(ns.GatherTrackPaint) end
end


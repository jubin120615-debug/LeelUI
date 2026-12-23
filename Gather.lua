-- 르엘 채집 길 (2026-12): 약초 채집 · 채광
--   캔 자리를 기억 → 지역마다 한 바퀴 길 (가까운 순서 + 꼬인 길 풀기) → 세계 지도에 길 · 화면 당근 화살표 · 미니맵 점
--   새 자리를 찾으면 길에 끼워 넣어요 · 테두리 색 = 다시 났을까 (대략: 회색 방금 캠 · 노랑 곧 · 초록 있을 듯)
--   /채집길 = 이 지역 길로 출발 / 그만 · /채집길 지우기 = 이 지역 캔 자리 지우기
local ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\LeelUI\\media\\"
local PINK = { 0.949, 0.702, 0.761 }
local HERB = { 0.5, 0.88, 0.48 }
local ORE = { 0.91, 0.75, 0.44 }
local MERGE_YD = 22      -- 이만큼 가까우면 같은 자리
local REACH_YD = 6       -- 정류장에 닿았다고 볼 거리 (예전 18m → 캐기도 전에 다음으로 넘어가서 곡괭이 · 삽이 일찍 사라졌어요)
local GATHER_YD = 30     -- 이만큼 안에서 캐면 그 정류장은 캔 걸로 (자료 자리가 실제 채집물과 조금 어긋나도)
local SPEED = 11         -- 한 바퀴 시간 짐작 (탈것 · 초당 미터)

local function L(s) return ns.L and ns.L(s) or s end
local function Secret(v) return ns.IsSecret and ns.IsSecret(v) end

local function DB()
    ns.db.gather = ns.db.gather or {}
    local d = ns.db.gather
    d.nodes = d.nodes or {}
    d.sel = d.sel or {}
    return d
end
local function On() return ns.db and (ns.db.gather == nil or ns.db.gather.on ~= false) end

----------------------------------------------------------------------
-- 위치 · 거리
----------------------------------------------------------------------
local function PlayerMap()
    if not (C_Map and C_Map.GetBestMapForUnit) then return end
    local ok, m = pcall(C_Map.GetBestMapForUnit, "player")
    if ok and type(m) == "number" and not Secret(m) then return m end
end
local function World(m, x, y)
    if not (C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, _, v = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(x, y))
    if ok and v and not Secret(v.x) then return v.x, v.y end
end
-- 내 위치: 지도 x, y (0~1) + 세계 좌표
local function Me()
    local m = PlayerMap()
    if not (m and C_Map.GetPlayerMapPosition) then return end
    local ok, p = pcall(C_Map.GetPlayerMapPosition, m, "player")
    if not (ok and p) then return end
    local x, y = p:GetXY()
    if not x or Secret(x) or (x == 0 and y == 0) then return end
    local wx, wy = World(m, x, y)
    return m, x, y, wx, wy
end
local function Dist(a, b)
    if not (a.wx and b.wx) then return 99999 end
    local dx, dy = a.wx - b.wx, a.wy - b.wy
    return math.sqrt(dx * dx + dy * dy)
end

----------------------------------------------------------------------
-- 채집 알아채기: 약초 채집 · 채광 주문이 끝나면 그 자리를 기억
----------------------------------------------------------------------
local GATHER = { ["약초 채집"] = "herb", ["약초채집"] = "herb", ["Herb Gathering"] = "herb", ["Herbalism"] = "herb",
                 ["채광"] = "ore", ["Mining"] = "ore" }
local GATHER_ID = { [2366] = "herb", [2368] = "herb", [3570] = "herb", [11993] = "herb",
                    [2575] = "ore", [2576] = "ore", [3564] = "ore", [10248] = "ore" }
local function KindOf(spellID)
    if type(spellID) ~= "number" or Secret(spellID) then return end
    if GATHER_ID[spellID] then return GATHER_ID[spellID] end
    local nm = C_Spell and C_Spell.GetSpellName and select(2, pcall(C_Spell.GetSpellName, spellID))
    if type(nm) == "string" and not Secret(nm) then return GATHER[nm] end
end

local route = { map = nil, list = {}, cur = 1 }   -- 지금 따라가는 길
local sess = { n = 0, items = {}, order = {} }     -- 이번 접속 채집 기록 (캔 수 · 얻은 템)
local lastGather = 0
local Refresh                                       -- 지도 · 화살표 다시 그리기 (아래)
local NearRebuild                                   -- 가까운 곳 모드: 내 자리에서 가까운 순으로 다시 (아래)
local function NearMode() return true end          -- 길은 늘 「가까운 곳부터」 (한 가지 방식)

local function Nodes(m)
    local d = DB()
    d.nodes[m] = d.nodes[m] or {}
    return d.nodes[m]
end

-- 가장 싸게 끼워 넣기 (돌던 길에 새 자리)
local function InsertCheap(list, n)
    if #list < 2 then list[#list + 1] = n; return end
    local best, bi = math.huge, #list + 1
    for i = 1, #list do
        local a, b = list[i], list[i % #list + 1]
        local c = Dist(a, n) + Dist(n, b) - Dist(a, b)
        if c < best then best, bi = c, i + 1 end
    end
    table.insert(list, bi, n)
    if bi <= route.cur then route.cur = route.cur + 1 end
end

-- 지나온 곳 · 캔 곳 기억 (위치로 · 10분): 다시 짜도 회색 ✓ 그대로 · 새 길은 그 자리를 빼고 짜요
local SPOT_SEC = 600
local spotsT
local function Spots()
    local d = DB(); d.spots = d.spots or {}
    -- 추리기는 1초에 한 번만 (미니맵이 0.1초마다 불러요 · 훑는 길에서는 본 자리가 수백 곳)
    if spotsT == time() then return d.spots end
    spotsT = time()
    local now, keep = time(), {}
    for _, sp in ipairs(d.spots) do if now - (sp.t or 0) < SPOT_SEC then keep[#keep + 1] = sp end end
    d.spots = keep
    return keep
end
-- seen = true: 캔 게 아니라 「미니맵으로 훑어봤다」 (훑는 길) → 지도에 ✓ · 다시 나는 시계를 안 그려요
local function MarkDone(n, m, seen)
    if not (n and n.wx) then return end
    m = m or route.map
    local now = time()
    for _, sp in ipairs(Spots()) do
        if sp.m == m and sp.kind == n.kind and Dist(sp, n) < 25 then
            if seen and not sp.seen then return end      -- 캔 자리를 「봤음」으로 낮추지 않아요
            sp.t = now
            if not seen then sp.seen = nil end
            return
        end
    end
    table.insert(DB().spots, { m = m, x = n.x, y = n.y, wx = n.wx, wy = n.wy, kind = n.kind, name = n.name, t = now, seen = seen and true or nil })
end
-- 이 자리를 최근 (10분 안) 지나왔거나 캤나? → 그때 시각
-- only = true: 실제로 캔 자리만 (건너뛰거나 지나치기만 한 자리는 빼고) · 지도의 ✓ 표시용
local function DoneAt(n, spots, only)
    if not (n and n.wx) then return end
    local r = n.db and 50 or 30
    local best
    for _, sp in ipairs(spots or Spots()) do
        if sp.kind == n.kind and not (only and sp.seen) and Dist(sp, n) < r and (not best or sp.t > best) then best = sp.t end
    end
    return best
end
ns.GatherDoneAt = DoneAt
ns.GatherRoute = function() return route end
ns.GatherMe = Me
ns.GatherWorld = World

local function Record(kind, name)
    local m, x, y, wx, wy = Me()
    if not m then return end
    -- 대상 이름을 못 받았으면 바로 옆 Questie 자리 이름으로 (그래도 모르면 "약초" / "광석")
    if (not name or name == "" or Secret(name)) and ns.GatherGuessName then name = ns.GatherGuessName(m, kind, wx, wy) end
    if not name or name == "" or Secret(name) then name = kind == "herb" and L("약초") or L("광석") end
    local here = { wx = wx, wy = wy }
    local list = Nodes(m)
    local hit
    for _, n in ipairs(list) do
        if n.name == name and Dist(n, here) < MERGE_YD then hit = n; break end
    end
    local now = time()
    if hit then
        -- 같은 자리: 조금씩 가운데로 · 캔 시간 · 횟수
        local k = math.min(hit.c or 1, 6)
        hit.x = (hit.x * k + x) / (k + 1); hit.y = (hit.y * k + y) / (k + 1)
        hit.wx, hit.wy = World(m, hit.x, hit.y)
        hit.c = (hit.c or 1) + 1; hit.t = now
    else
        hit = { x = x, y = y, wx = wx, wy = wy, name = name, kind = kind, c = 1, t = now }
        list[#list + 1] = hit
        if route.map == m and not route.sweep and (DB().sel[m] or {})[name] ~= false then
            local rep
            for i, r in ipairs(route.list) do if r.db and r.kind == kind and Dist(r, hit) < 40 then rep = i; break end end
            if rep then route.list[rep] = hit else InsertCheap(route.list, hit) end
        end
    end
    if ns.GStatHit then pcall(ns.GStatHit, hit, m) end
    if route.pick and route.map == m and Dist(route.pick, hit) < 50 then route.pick = nil end
    -- 길 위 정류장을 캤으면 체크 + 그다음으로 (지금 갈 곳 ~ 앞 5곳 · Questie 정류장은 근처 묶음 가운데라 넉넉히)
    if route.map == m and #route.list > 0 then
        local N = #route.list
        for k = 0, math.min(5, N - 1) do
            local i = (route.cur - 1 + k) % N + 1
            local st = route.list[i]
            if not st.sweep and (st == hit or Dist(st, hit) < (st.db and 50 or MERGE_YD + 8)) then
                st.done = now; MarkDone(st, m)
                if ns.GStatHit and st ~= hit then pcall(ns.GStatHit, st, m) end
                if route.oneway and i >= N then
                    ns.Print(L("도착! 출발 → 도착 길을 다 돌았어요."))
                    if ns.GatherStop then ns.GatherStop() end
                    return
                end
                route.cur = i % N + 1
                route.lap = (route.lap or 0) + 1
                break
            end
        end
        MarkDone(hit, m)
        if NearMode() and NearRebuild then
            hit.done = now
            for _, st in ipairs(route.list) do if Dist(st, hit) < (st.db and 50 or MERGE_YD + 8) then st.done = now end end
            -- 캔 그 순간에 길 다시 짜기 + 창 · 지도 그리기가 한꺼번에 몰리면 툭 끊겨요 → 다음 프레임들에 나눠서
            C_Timer.After(0, function()
                if route.map ~= m then return end
                NearRebuild()
                if ns.GatherSplitRefresh then ns.GatherSplitRefresh() elseif Refresh then Refresh() end
            end)
            return
        end
    end
    if Refresh then Refresh() end
end

local pendingName = {}
local ev = CreateFrame("Frame")
ev:RegisterEvent("UNIT_SPELLCAST_SENT")
ev:RegisterEvent("UNIT_SPELLCAST_SUCCEEDED")
ev:SetScript("OnEvent", function(_, e, unit, a2, a3, a4)
    if unit ~= "player" or not On() then return end
    if e == "UNIT_SPELLCAST_SENT" then
        -- unit, 대상 이름, castGUID, 주문 번호
        local kind = KindOf(a4)
        if kind and type(a3) == "string" and not Secret(a3) then
            pendingName[a3] = (type(a2) == "string" and not Secret(a2)) and a2 or nil
        end
    else
        -- unit, castGUID, 주문 번호
        local kind = KindOf(a3)
        if not kind then return end
        local nm = type(a2) == "string" and not Secret(a2) and pendingName[a2]
        if type(a2) == "string" and not Secret(a2) then pendingName[a2] = nil end
        Record(kind, nm)
        if ns.GatherDidGather then ns.GatherDidGather() end
        sess.start = sess.start or time(); sess.n = sess.n + 1; sess.hidden = nil
        lastGather = GetTime()
    end
end)


-- 채집하고 바로 얻은 템 (채팅 "전리품을 얻었습니다" 줄) → 이번 기록에
local function LootPat(fmt)
    if type(fmt) ~= "string" then return end
    local p = fmt:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1")
    p = p:gsub("%%s", "(.+)"):gsub("%%d", "(%%d+)")
    return "^" .. p .. "$"
end
local PAT_M, PAT_1 = LootPat(LOOT_ITEM_SELF_MULTIPLE), LootPat(LOOT_ITEM_SELF)
-- 귀한 거 (반짝 알림): 검은 연꽃 · 아케이나이트 수정 · 아제로스 다이아몬드 · 큰 에메랄드 · 푸른 사파이어 · 큰 오팔 · 별 루비
local RARE_IDS = { [13468] = true, [12363] = true, [12800] = true, [12364] = true, [12361] = true, [12799] = true, [7910] = true }
local lev = CreateFrame("Frame")
lev:RegisterEvent("CHAT_MSG_LOOT")
lev:SetScript("OnEvent", function(_, _, msg)
    if GetTime() - lastGather > 6 or type(msg) ~= "string" or Secret(msg) then return end
    local link, q
    if PAT_M then link, q = msg:match(PAT_M) end
    if not link and PAT_1 then link = msg:match(PAT_1); q = 1 end
    local id = link and tonumber(link:match("item:(%d+)"))
    if not id then return end
    q = tonumber(q) or 1
    if not sess.items[id] then sess.items[id] = 0; sess.order[#sess.order + 1] = id end
    sess.items[id] = sess.items[id] + q
    if RARE_IDS[id] and ns.GatherToast then pcall(ns.GatherToast, id) end
    if ns.GatherRefresh then ns.GatherRefresh() end
end)
local function Price(id)
    local A = ns.AH
    local ok, b = pcall(function() return A and A.Book and A.Book() end)
    local r = ok and b and b[id]
    if r and r.m then return r.m end
    local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local okI, _, _, _, _, _, _, _, _, _, _, sell = pcall(gi, id)
    return okI and sell or 0
end
local function Money(c)
    c = math.floor(c or 0)
    local g, sv = math.floor(c / 10000), math.floor(c / 100) % 100
    if g > 0 then return sv > 0 and ("%dg %ds"):format(g, sv) or ("%dg"):format(g) end
    if sv > 0 then return ("%ds"):format(sv) end
    return "0g"
end

----------------------------------------------------------------------
-- 길 짜기: 가까운 순서 → 꼬인 곳 풀기 (2-opt)
----------------------------------------------------------------------
-- Questie 자료 (깔려 있으면): 약초 · 광맥 자리 전부 · 숙련도 · 내 전문 기술에 맞는 것만
--   르엘에 자료를 복사하지 않고, 깔려 있는 QuestieDB 에서 읽기만 해요
--   번호 = 게임 물체 번호 · { 종류 (h 약초 / o 광석), 필요 숙련도 }
local QIDS = {[324]={"o",245},[1610]={"o",65},[1617]={"h",1},[1618]={"h",1},[1619]={"h",15},[1620]={"h",50},[1621]={"h",70},[1622]={"h",100},[1623]={"h",115},[1624]={"h",125},[1628]={"h",120},[1667]={"o",65},[1731]={"o",1},[1732]={"o",65},[1733]={"o",75},[1734]={"o",155},[1735]={"o",125},[2040]={"o",175},[2041]={"h",150},[2042]={"h",160},[2043]={"h",185},[2044]={"h",195},[2045]={"h",85},[2046]={"h",170},[2047]={"o",230},[2054]={"o",65},[2055]={"o",1},[2653]={"o",75},[2866]={"h",205},[3724]={"h",1},[3725]={"h",1},[3726]={"h",15},[3727]={"h",50},[3729]={"h",70},[3730]={"h",100},[3763]={"o",1},[3764]={"o",65},[19903]={"o",150},[73940]={"o",75},[73941]={"o",155},[103711]={"o",65},[103713]={"o",1},[105569]={"o",75},[123309]={"o",230},[123310]={"o",175},[123848]={"o",245},[142140]={"h",210},[142141]={"h",220},[142142]={"h",230},[142143]={"h",235},[142144]={"h",245},[142145]={"h",250},[150079]={"o",175},[150080]={"o",155},[150081]={"o",230},[150082]={"o",245},[165658]={"o",230},[175404]={"o",275},[176583]={"h",260},[176584]={"h",270},[176586]={"h",280},[176587]={"h",285},[176588]={"h",290},[176589]={"h",300},[176636]={"h",230},[176637]={"h",250},[176638]={"h",260},[176639]={"h",270},[176640]={"h",280},[176641]={"h",285},[176642]={"h",220},[176643]={"o",245},[176645]={"o",175},[177388]={"o",275},[180164]={"h",230},[180165]={"h",210},[180166]={"h",280},[180167]={"h",260},[180168]={"h",270},[180215]={"o",275}}
local qCache            -- [지도] = { 자리, ... }
local function QDB() local L = _G.LibQuestieDB; return L and L.Object end
local function QAreaMap()
    local L = _G.LibQuestieDB
    local ok, z = pcall(function() return L.Support.Get("ZoneDB") end)
    if not (ok and z and z.private) then return end
    local src = z.private.areaIdToUiMapId
    local t = src
    if type(src) == "string" and loadstring then
        local f = loadstring(src); if f then local ok2, r = pcall(f); if ok2 then t = r end end
    end
    if type(t) ~= "table" then return end
    local ov = z.private.areaIdToUiMapIdOverride
    if type(ov) == "string" and loadstring then
        local f = loadstring(ov); if f then local ok3, r = pcall(f); if ok3 and type(r) == "table" then for k, v in pairs(r) do t[k] = v end end end
    end
    return t
end
-- 내 전문 기술 숙련도: 약초 채집 · 채광 (모르면 nil)
local SKILLN = { ["약초 채집"] = "h", ["약초채집"] = "h", ["Herbalism"] = "h", ["채광"] = "o", ["Mining"] = "o" }
local function MySkills()
    local out = {}
    if GetProfessions and GetProfessionInfo then
        local ok, a, b = pcall(GetProfessions)
        for _, ix in ipairs(ok and { a, b } or {}) do
            local ok2, nm, _, lv, mx = pcall(GetProfessionInfo, ix)
            if ok2 and type(nm) == "string" and SKILLN[nm] then out[SKILLN[nm]] = lv; out[SKILLN[nm] .. "m"] = mx end
        end
    end
    if not next(out) and GetNumSkillLines and GetSkillLineInfo then
        local ok, n = pcall(GetNumSkillLines)
        for i = 1, (ok and n or 0) do
            local ok2, nm, _, _, lv, _, _, mx = pcall(GetSkillLineInfo, i)
            if ok2 and type(nm) == "string" and SKILLN[nm] then out[SKILLN[nm]] = lv; out[SKILLN[nm] .. "m"] = mx end
        end
    end
    return out
end
ns.GatherSkills = MySkills
-- 이 지역에 숙련 오를 자리가 하나도 없으면 거르기 없이 다 돌아요 (그때만 켜짐)
local relax = false
-- 뒤처진 숙련 (B1): 약초 · 채광 둘 다 있을 때 낮은 쪽 · 차이
local function LagRaw(sk)
    sk = sk or MySkills()
    if not (sk.h and sk.o) or sk.h == sk.o then return nil, 0 end
    if sk.o < sk.h then return "o", sk.h - sk.o end
    return "h", sk.o - sk.h
end
-- [먼저] 단추를 켰을 때만
local function Lag(sk)
    if relax or not (ns.db and ns.db.gather and ns.db.gather.lagFirst) then return nil, 0 end
    return LagRaw(sk)
end

-- 숙련도 오름 알림 (알약 없이 글씨 + 빛 · 조각 효과): 「+1 약초 채집 71」 글씨가 통 튀어나와 떠올라요 (채광은 금빛)
local upPool = {}
local function SkillPop(kind, lv, gain)
    local f
    for _, o in ipairs(upPool) do if not o:IsShown() then f = o; break end end
    if not f then
        f = CreateFrame("Frame", nil, UIParent); f.leelKeep = true; f:SetSize(160, 30); f:SetFrameStrata("HIGH"); f:EnableMouse(false)
        f.glow = f:CreateTexture(nil, "BACKGROUND", nil, -1); f.glow:SetTexture(MEDIA .. "g_glow"); f.glow:SetBlendMode("ADD")
        f.glow:SetPoint("TOPLEFT", -16, 12); f.glow:SetPoint("BOTTOMRIGHT", 16, -12)
        f.icb = f:CreateTexture(nil, "ARTWORK"); f.icb:SetTexture(MEDIA .. "circle"); f.icb:SetSize(1, 22); f.icb:SetPoint("LEFT", 0, 0); f.icb:Hide()
        f.ic = f:CreateTexture(nil, "OVERLAY"); f.ic:SetSize(13, 13); f.ic:SetPoint("CENTER", f.icb, "CENTER"); f.ic:Hide()
        f.p = f:CreateFontString(nil, "OVERLAY"); f.p:SetFont(ns.FONT, 18, "OUTLINE"); f.p:SetPoint("LEFT", 0, 0); f.p:SetShadowOffset(1, -1); f.p:SetShadowColor(0, 0, 0, 0.9)
        f.t = f:CreateFontString(nil, "OVERLAY"); f.t:SetFont(ns.FONT, 15, "OUTLINE"); f.t:SetPoint("LEFT", f.p, "RIGHT", 6, 0); f.t:SetShadowOffset(1, -1); f.t:SetShadowColor(0, 0, 0, 0.9)
        f.bits = {}
        for i = 1, 7 do
            local b = UIParent:CreateTexture(nil, "OVERLAY"); b:SetSize(9, 11); b:Hide()
            local a = -math.pi / 2 + (i - 4) * 0.42
            b.dx, b.dy = math.cos(a) * 70, -math.sin(a) * 55
            f.bits[i] = b
        end
        local function E(u) u = math.max(0, math.min(1, u)); return u * u * (3 - 2 * u) end
        f:SetScript("OnUpdate", function(self)
            local t = GetTime() - self.t0
            if t > 2.6 then self:Hide(); for _, b in ipairs(self.bits) do b:Hide() end return end
            -- 통 튀어나왔다가 (0 → 1.18 → 1) 천천히 떠오르며 사라져요
            local sc = t < 0.18 and (0.5 + 0.68 * E(t / 0.18)) or (t < 0.34 and (1.18 - 0.18 * E((t - 0.18) / 0.16)) or 1)
            local rise = t < 0.34 and 0 or 60 * E((t - 0.34) / 2.0)
            local a = t < 0.15 and E(t / 0.15) or (t > 1.9 and 1 - E((t - 1.9) / 0.7) or 1)
            self:SetScale(sc); self:SetAlpha(a)
            self:ClearAllPoints(); self:SetPoint("CENTER", UIParent, "CENTER", self.ox / sc, (self.oy + rise) / sc)
            self.glow:SetAlpha(t < 0.6 and (1 - t / 0.6) * 0.9 or 0)
            -- 잎 · 광석 조각: 부채꼴로 퍼졌다 떨어져요
            for _, b in ipairs(self.bits) do
                local u = math.min(1, t / 1.6)
                local e = 1 - (1 - u) * (1 - u)
                b:ClearAllPoints(); b:SetPoint("CENTER", UIParent, "CENTER", self.ox + b.dx * e, self.oy + 8 + b.dy * e - 50 * u * u)
                b:SetAlpha(u < 0.1 and u / 0.1 or (1 - u)); b:SetRotation(u * 4)
                b:Show()
            end
        end)
        upPool[#upPool + 1] = f
    end
    local ore = kind == "o"
    local c = ore and ORE or HERB
    if f.fill and f.fill.SetColor then
        f.fill:SetColor(ore and { 0.14, 0.1, 0.04, 0.88 } or { 0.07, 0.12, 0.07, 0.88 })
        f.edge:SetColor({ c[1], c[2], c[3], 1 })
    end
    f.glow:SetVertexColor(c[1], c[2], c[3], 1)
    f.icb:SetVertexColor(ore and 0.23 or 0.13, ore and 0.16 or 0.23, ore and 0.06 or 0.13, 1)
    f.ic:SetTexture(MEDIA .. (ore and "g_gem" or "g_leaf")); f.ic:SetVertexColor(c[1], c[2], c[3], 1)
    f.p:SetText("+" .. (gain or 1)); f.p:SetTextColor(ore and 1 or 0.66, ore and 0.88 or 1, ore and 0.54 or 0.61)
    f.t:SetText((ore and L("채광 ") or L("약초 채집 ")) .. lv); f.t:SetTextColor(c[1], c[2], c[3])
    f:SetWidth(f.p:GetStringWidth() + 6 + f.t:GetStringWidth())
    for _, b in ipairs(f.bits) do
        b:SetTexture(MEDIA .. (ore and "g_gem" or "g_leaf")); b:SetVertexColor(c[1], c[2], c[3], 1)
        if ore then b:SetSize(8, 8) else b:SetSize(9, 11) end
    end
    -- 여러 개가 겹치면 위로 쌓여요
    local busy = 0
    for _, o in ipairs(upPool) do if o ~= f and o:IsShown() then busy = busy + 1 end end
    f.ox, f.oy = 0, 120 + busy * 34
    f.t0 = GetTime()
    f:Show()
end
ns.GatherSkillPop = SkillPop
do
    local last
    local sw = CreateFrame("Frame")
    sw:RegisterEvent("PLAYER_ENTERING_WORLD"); sw:RegisterEvent("SKILL_LINES_CHANGED"); sw:RegisterEvent("CHAT_MSG_SKILL")
    sw:SetScript("OnEvent", function(_, ev)
        C_Timer.After(0.1, function()
            local sk = MySkills()
            if last and ev ~= "PLAYER_ENTERING_WORLD" and ns.db and ns.db.gather and ns.db.gather.on ~= false and ns.db.gather.skillPop ~= false then
                for _, k in ipairs({ "h", "o" }) do
                    if sk[k] and last[k] and sk[k] > last[k] then pcall(SkillPop, k, sk[k], sk[k] - last[k]) end
                end
                local l0 = LagRaw(last)
                local l1 = LagRaw(sk)
                if DB().lagFirst and l0 and l0 ~= l1 then
                    local nm = l0 == "o" and L("채광") or L("약초 채집")
                    ns.Print(nm .. L("이 따라잡았어요. 이제 둘 다 캘게요."))
                    if UIErrorsFrame then UIErrorsFrame:AddMessage(nm .. L("이 따라잡았어요"), 0.5, 0.88, 0.48) end
                end
            end
            if last and ev ~= "PLAYER_ENTERING_WORLD" and ((sk.h or 0) ~= (last.h or 0) or (sk.o or 0) ~= (last.o or 0)) and ns.GatherLvRebuild then pcall(ns.GatherLvRebuild, DB().lagFirst) end
            last = sk
        end)
    end)
end
-- Questie 함수가 비워서 돌려주는 흔한 약초 · 광맥 (평온초 · 구리 광맥 …) 은 Questie 원자료를 직접 읽어요
--   (Questie DB 안의 같은 자료를 게임 안에서 읽기만 해요 · 복사해 두지 않아요)
local function RawSpawns(id)
    local LQ = _G.LibQuestieDB
    local gs = LQ and LQ.read and LQ.read.baked and LQ.read.baked.getStored
    if not (gs and C_EncodingUtil and C_EncodingUtil.DeserializeCBOR) then return end
    local ok, raw = pcall(gs, "X-Object-" .. id .. "-4")
    if not (ok and type(raw) == "string") then return end
    local ok2, t = pcall(function() return C_EncodingUtil.DeserializeCBOR(C_EncodingUtil.DecodeBase64(raw)) end)
    if ok2 and type(t) == "table" then return t end
end
-- 자리 자료: ① 르엘에 넣어 둔 GatherLite 자료 (포에버 · 2만 2천 곳) ② 그 자료에 없는 오브젝트만 Questie 에서
local function GName(id, g)
    local O = QDB()
    if O then local okN, nm = pcall(O.name, id); if okN and type(nm) == "string" and nm ~= "" then return nm end end
    if g then
        local ko = (GetLocale and GetLocale() == "koKR")
        local nm = ko and g[3] or g[4]
        if nm and nm ~= "" then return nm end
        return g[4] ~= "" and g[4] or g[3]
    end
    return "?"
end
local function QNodes(m)
    if DB().questie == false then return {} end
    if not qCache then
        qCache = {}
        local function add(um, x, y, nm, kind, req)
            qCache[um] = qCache[um] or {}
            local t = qCache[um]
            t[#t + 1] = { x = x, y = y, name = nm, kind = kind, req = req, db = true }
        end
        local have = {}   -- [지도][오브젝트] = GatherLite 자료가 있음
        for id, g in pairs(ns.GDATA or {}) do
            local nm, kind = GName(id, g), g[1] == "h" and "herb" or "ore"
            for um, c in pairs(g[5]) do
                have[um] = have[um] or {}; have[um][id] = true
                for i = 1, #c - 1, 2 do add(um, c[i] / 1000, c[i + 1] / 1000, nm, kind, g[2]) end
            end
        end
        local O = QDB()
        if O then
            local a2u = QAreaMap() or {}
            for id, v in pairs(QIDS) do
                local okS, sp = pcall(O.spawns, id)
                if not (okS and type(sp) == "table" and next(sp)) then okS, sp = true, RawSpawns(id) end
                if okS and type(sp) == "table" then
                    local nm = GName(id)
                    for area, list in pairs(sp) do
                        local um = a2u[area] or area
                        if not (have[um] and have[um][id]) then
                            for _, c in ipairs(list) do
                                if c[1] and c[1] >= 0 then add(um, c[1] / 100, c[2] / 100, nm, v[1] == "h" and "herb" or "ore", v[2]) end
                            end
                        end
                    end
                end
            end
        end
    end
    local t = qCache[m] or {}
    for _, n in ipairs(t) do if not n.wx and not n.noW then n.wx, n.wy = World(m, n.x, n.y); n.noW = not n.wx end end
    return t
end

function ns.GatherGuessName(m, kind, wx, wy)
    if not wx then return end
    local best, bd = nil, 35
    for _, n in ipairs(QNodes(m)) do
        if n.kind == kind and n.wx then
            local d = math.sqrt((n.wx - wx) ^ 2 + (n.wy - wy) ^ 2)
            if d < bd then best, bd = n, d end
        end
    end
    return best and best.name
end
local function Fits(n, sk)
    local k = n.kind == "herb" and "h" or "o"
    if not sk[k] then return true end              -- 그 숙련도를 못 읽으면 다 (약초 · 광석 둘 다 나오게)
    return not n.req or n.req <= sk[k]             -- 캘 수 있는 것만
end
ns.GatherFits = Fits
-- 숙련 올리기 모드: 이름 → 필요 숙련도 (가장 낮은 것) · 숙련 색 (주황 꼭 · 노랑 자주 · 초록 가끔 · 회색 안 오름)
local nameReq
local function ReqOf(name)
    if not nameReq then
        nameReq = {}
        local function put(nm, r) if nm and r and (not nameReq[nm] or r < nameReq[nm]) then nameReq[nm] = r end end
        for id, v in pairs(QIDS) do put(GName(id), v[2]) end
        for id, g in pairs(ns.GDATA or {}) do put(GName(id, g), g[2]) end
    end
    return nameReq[name]
end
local function LvColor(req, lv)
    if not (req and lv) or lv < req then return end
    local d = lv - req
    if d < 25 then return "or" elseif d < 50 then return "ye" elseif d < 100 then return "gr" end
    return "gy"
end
local function LvMode() return DB().lvMode == true end
-- 숙련 모드에서 회색 (더 안 오름) 이면 길에서 빼요
local function LvSkip(n, sk)
    if relax or not LvMode() then return false end
    local k = n.kind == "herb" and "h" or "o"
    return LvColor(n.req or ReqOf(n.name), sk[k]) == "gy"
end
-- 고른 자리는 자리 · 숙련 · 고르기가 그대로면 다시 안 셈 (정류장에 닿을 때마다 끊기지 않게)
local pickCache
local Pick0
local function Pick(m)
    local d, sk = DB(), MySkills()
    local lag = Lag(sk)
    local key = table.concat({ m or 0, d.selV or 0, sk.h or -1, sk.o or -1, d.lvMode and 1 or 0, d.cluster or 45, d.questie == false and 0 or 1, #Nodes(m), lag or "-", relax and 1 or 0 }, ":")
    if pickCache and pickCache.key == key then return pickCache.list end
    local list = Pick0(m)
    -- 뒤처진 숙련 먼저: 앞선 쪽 자리는 뒤처진 쪽 자리 20m 안에 있을 때만 (가는 길 바로 옆)
    if lag then
        local low, keep = {}, {}
        for _, n in ipairs(list) do if (n.kind == "herb" and "h" or "o") == lag then low[#low + 1] = n end end
        if #low > 0 then
            for _, n in ipairs(list) do
                if (n.kind == "herb" and "h" or "o") == lag then keep[#keep + 1] = n
                elseif n.wx then
                    for _, l in ipairs(low) do if l.wx and Dist(n, l) < 20 then keep[#keep + 1] = n; break end end
                end
            end
            list = keep
        end
    end
    pickCache = { key = key, list = list }
    return list
end
Pick0 = function(m)
    local sel = DB().sel[m] or {}
    local out, own = {}, {}
    for _, n in ipairs(Nodes(m)) do
        if n.wx and sel[n.name] ~= false then own[#own + 1] = n end
    end
    local sk = MySkills()
    do local keep = {}; for _, n in ipairs(own) do if not LvSkip(n, sk) then keep[#keep + 1] = n; out[#out + 1] = n end end; own = keep end
    for _, n in ipairs(own) do n.also = nil end
    -- 가까운 Questie 자리는 한 정류장으로 묶어요 (같은 종류 · 45m)
    --   한 자리에 구리 · 주석처럼 여러 가지가 번갈아 나면 (게임이 그때그때 하나를 골라요) 이름을 같이 적어요
    local picked = {}
    local function Also(p, name)
        if p.name == name then return end
        p.also = p.also or {}
        for _, a in ipairs(p.also) do if a == name then return end end
        p.also[#p.also + 1] = name
    end
    for _, n in ipairs(QNodes(m)) do n.also = nil end
    for _, n in ipairs(QNodes(m)) do
        if n.wx and sel[n.name] ~= false and Fits(n, sk) and not LvSkip(n, sk) then
            local dup
            for _, o in ipairs(own) do if o.kind == n.kind and Dist(o, n) < MERGE_YD then dup = o; break end end
            if not dup then for _, p in ipairs(picked) do if p.kind == n.kind and Dist(p, n) < (DB().cluster or 45) then dup = p; break end end end
            if dup then
                if Dist(dup, n) < 8 then Also(dup, n.name) end   -- 정말 같은 자리에서 번갈아 나는 것만
            else picked[#picked + 1] = n; out[#out + 1] = n end
        end
    end
    return out
end
-- 보이는 이름: 「구리 광맥」 · 번갈아 나는 자리면 「구리 · 주석 광맥」
local function ShowName(n)
    if not n then return "" end
    if not n.also or #n.also == 0 then return n.name or "" end
    local names = { n.name }
    for _, a in ipairs(n.also) do names[#names + 1] = a end
    -- 끝말이 같으면 (… 광맥) 앞부분만 모아요
    local tail = names[1]:match("(%S+)$")
    local same = tail ~= nil
    for _, a in ipairs(names) do if a:match("(%S+)$") ~= tail or a == tail then same = false end end
    if same then
        local heads = {}
        for _, a in ipairs(names) do heads[#heads + 1] = a:sub(1, #a - #tail):gsub("%s+$", "") end
        return table.concat(heads, " · ") .. " " .. tail
    end
    return table.concat(names, " · ")
end
ns.GatherShowName = ShowName
local function Build(m, start)
    local pts = Pick(m)
    if #pts == 0 then return {} end
    local left, list = {}, {}
    for i, n in ipairs(pts) do left[i] = n end
    -- 내 자리에서 가장 가까운 곳부터
    local cur = start or left[1]
    while #left > 0 do
        local bi, bd = 1, math.huge
        for i, n in ipairs(left) do local dd = Dist(cur, n); if dd < bd then bi, bd = i, dd end end
        cur = table.remove(left, bi)
        list[#list + 1] = cur
    end
    -- 2-opt: 길이 꼬인 곳을 뒤집어서 풀어요
    local N = #list
    if N >= 4 then
        local improved, pass = true, 0
        while improved and pass < (N > 120 and 4 or N > 60 and 10 or 30) do
            improved, pass = false, pass + 1
            for i = 1, N - 2 do
                for k = i + 2, (i == 1) and (N - 1) or N do
                    local a, b = list[i], list[i + 1]
                    local c, dn = list[k], list[k % N + 1]
                    if Dist(a, c) + Dist(b, dn) + 0.01 < Dist(a, b) + Dist(c, dn) then
                        local lo, hi = i + 1, k
                        while lo < hi do list[lo], list[hi] = list[hi], list[lo]; lo, hi = lo + 1, hi - 1 end
                        improved = true
                    end
                end
            end
        end
    end
    -- 다시 짜기를 누를 때마다 반대 방향 (첫 정류장은 그대로 · 나머지를 거꾸로 돌기)
    if DB().dir == -1 and N >= 3 then
        local lo, hi = 2, N
        while lo < hi do list[lo], list[hi] = list[hi], list[lo]; lo, hi = lo + 1, hi - 1 end
    end
    return list
end
local function LoopLen(list)
    local s = 0
    local open = list == route.list and route.oneway
    for i = 1, #list - (open and 1 or 0) do s = s + Dist(list[i], list[i % #list + 1]) end
    return #list > 1 and s or 0
end

-- 가까운 곳 모드: 방금 캔 곳 · 넘긴 곳 (10분) 은 빼고, 내 자리에서 가장 가까운 곳부터 차례로
--   방향 보정: 거리가 비슷하면 지금 가는 쪽 (처음엔 내가 보는 쪽) 앞에 있는 곳을 먼저 · 뒤쪽은 최대 1.6배 멀게 쳐요
--   다시 짜기 (DB().dir = -1) = 반대쪽부터
local function NearList(m, here)
    local now = time()
    local left, list = {}, {}
    local spots = Spots()
    local held = {}
    for _, n in ipairs(Pick(m)) do
        if not DoneAt(n, spots) then
            -- 네 번 넘게 비고 한 번도 못 캔 자리는 빼요 (그것뿐이면 다시 넣어요)
            if ns.GStatDrop and ns.GStatDrop(n, m) then held[#held + 1] = n else left[#left + 1] = n end
        end
    end
    if #left == 0 then left = held end
    -- 훑는 길: 자리마다 들르지 않고, 미니맵 원이 후보를 다 덮는 「꺾는 곳」 몇 군데만 지나가요 (GatherTrack.lua)
    route.cand, route.sweep = nil, nil
    if DB().sweep == true and ns.GatherSweepPts then      -- 기본은 꺼짐 (자리마다 들르는 길) · 켜기 = /채집길 훑기
        local cand = {}
        for _, n in ipairs(left) do cand[#cand + 1] = n end
        if left ~= held then for _, n in ipairs(held) do cand[#cand + 1] = n end end   -- 훑을 때는 허탕 잦은 자리도 같이 봐요
        local okS, pts = pcall(ns.GatherSweepPts, cand, m)
        if okS and type(pts) == "table" and #pts > 0 then route.cand, route.sweep, left = cand, true, pts end
    end
    local hx, hy
    if here then
        local okF, f = pcall(GetPlayerFacing)
        if okF and type(f) == "number" and not Secret(f) then hx, hy = math.cos(f), math.sin(f) end
        if hx and DB().dir == -1 then hx, hy = -hx, -hy end
    end
    if ns.GStatPen then for _, n in ipairs(left) do n._pen = ns.GStatPen(n, m) end end
    local cur = here or left[1]
    while cur and #left > 0 do
        local bi, bs = 1, math.huge
        for i, n in ipairs(left) do
            local dd = Dist(cur, n)
            local sc = dd
            if hx and dd > 1 then
                local c = ((n.wx - cur.wx) * hx + (n.wy - cur.wy) * hy) / dd      -- 1 = 앞 · -1 = 뒤
                sc = dd * (1 + 0.3 * (1 - c))
            end
            if n._pen then sc = sc * n._pen end     -- 허탕이 잦은 자리는 뒤로 (점수는 위에서 한 번만 계산)
            if sc < bs then bi, bs = i, sc end
        end
        local nx = table.remove(left, bi)
        local dd = Dist(cur, nx)
        if dd > 1 then hx, hy = (nx.wx - cur.wx) / dd, (nx.wy - cur.wy) / dd end
        cur = nx
        list[#list + 1] = cur
    end
    -- 미니맵에서 고리를 눌러 고른 자리: 맨 먼저
    if route.pick then table.insert(list, 1, route.pick) end
    return list
end
NearRebuild = function()
    local m = route.map
    if not m then return end
    local mm, _, _, wx, wy = Me()
    local here = (mm == m and wx) and { wx = wx, wy = wy } or nil
    route.list, route.cur = NearList(m, here), 1
end
ns.GatherMarkDone = MarkDone
ns.GatherSweepAdvance = function()
    if not route.map then return end
    NearRebuild()
    if ns.GatherSplitRefresh then ns.GatherSplitRefresh() elseif Refresh then Refresh() end
end
-- 미니맵 고리를 눌러 그 자리로 (캐거나 닿거나 건너뛰면 훑는 길로 돌아와요)
ns.GatherPick = function(node)
    if not (route.map and node and node.wx) then return end
    route.pick = { x = node.x, y = node.y, wx = node.wx, wy = node.wy, kind = node.kind, name = node.name, also = node.also, req = node.req, db = true, picked = true }
    NearRebuild()
    if Refresh then Refresh() end
end
local Recommend   -- 아래에서 채워요 (추천 지역)
local function Start(m)
    local mm, x, y, wx, wy = Me()
    m = m or mm
    if not m then ns.Print(L("지금 자리를 알 수 없어요.")) return end
    local here = (mm == m and wx) and { wx = wx, wy = wy } or nil
    relax = false
    route.map, route.list, route.cur, route.lap = m, NearMode() and NearList(m, here) or Build(m, here), 1, 0
    -- 숙련 올리기 · 뒤처진 숙련 먼저로 걸렀더니 하나도 없으면: 거르기 없이 다 돌고 알려 줘요
    if #route.list == 0 and (DB().lvMode == true or DB().lagFirst) then
        relax = true
        route.list = NearMode() and NearList(m, here) or Build(m, here)
        if #route.list > 0 then
            local rec = Recommend and Recommend()
            local best = rec and rec[1] and rec[1].name
            ns.Print(L("이 지역엔 숙련이 오를 자리가 없어서 다 돌아요.") .. (best and (" " .. L("숙련 올리기 좋은 곳: ") .. best) or ""))
        end
    end
    do  -- 이 지역이 속한 대륙 (옆 지역 지도에도 같은 길을 그리려고)
        local okC, c = pcall(C_Map.GetWorldPosFromMapPos, m, CreateVector2D(0.5, 0.5))
        route.cont = okC and type(c) == "number" and c or nil
    end
    route.oneway = nil
    if #route.list == 0 then
        route.map = nil
        ns.Print(L("이 지역엔 아직 캔 자리가 없어요. 돌아다니며 캐면 길이 생겨요."))
    end
    DB().active = route.map
    if Refresh then Refresh() end
end
-- 숙련이 올라 회색이 된 것이 생기면 길을 다시 (숙련 모드일 때만)
function ns.GatherLvRebuild(force)
    if DB().lvMode ~= true and not force then return end
    if route.map and NearRebuild then NearRebuild() end
    if Refresh then Refresh() end
end
local function Stop()
    route.map, route.list, route.cur = nil, {}, 1
    route.pick, route.cand, route.sweep = nil, nil, nil
    DB().active = nil
    DB().goZone = nil
    if Refresh then Refresh() end
end
ns.GatherStart, ns.GatherStop = Start, Stop
-- 이 이름이 약초 · 광맥인가 (Leel Spot 동전 효과용) → "herb" / "ore" / nil
local nodeNames
function ns.GatherIsNode(name)
    if type(name) ~= "string" or Secret(name) then return end
    if not nodeNames then
        nodeNames = {}
        local O = QDB()
        for id, v in pairs(QIDS) do
            local ok, nm = pcall(function() return O and O.name(id) end)
            if ok and type(nm) == "string" then nodeNames[nm] = v[1] == "h" and "herb" or "ore" end
        end
        for id, g in pairs(ns.GDATA or {}) do
            local k = g[1] == "h" and "herb" or "ore"
            nodeNames[GName(id, g)] = k
            if g[3] ~= "" then nodeNames[g[3]] = k end
            if g[4] ~= "" then nodeNames[g[4]] = k end
        end
        for _, list in pairs(DB().nodes) do for _, n in ipairs(list) do nodeNames[n.name] = nodeNames[n.name] or n.kind end end
    end
    return nodeNames[name]
end
-- 채집 · 채광 모드: 켜면 이 지역 길 출발 + 채집 창 + 레이더 · 끄면 전부 그만
function ns.GatherModeOn() return route.map ~= nil end
-- 멀리서 반짝 (Leel Spot 반짝이와 같은 방법): 테두리 강조를 끄면 게임이 주울 수 있는 물건에 반짝이를 띄워요
--   채집 모드 동안만 켜고, 끌 때 원래 값으로 (Leel Spot 반짝이가 켜져 있으면 그대로 둬요)
local SPARK = { "outlineModeShowLootEffectWhenDisabled", "graphicsOutlineMode", "raidGraphicsOutlineMode" }
local function Sparkle(on)
    if InCombatLockdown() or not GetCVar then return end
    local d = DB()
    if on then
        if not d.sparkSaved then
            d.sparkSaved = {}
            for _, k in ipairs(SPARK) do d.sparkSaved[k] = GetCVar(k) end
        end
        pcall(SetCVar, "outlineModeShowLootEffectWhenDisabled", "1")
        pcall(SetCVar, "graphicsOutlineMode", "0")
        if GetCVar("raidGraphicsOutlineMode") then pcall(SetCVar, "raidGraphicsOutlineMode", "0") end
    elseif d.sparkSaved then
        local spot = _G.LeelSpotDB
        if not (spot and spot.on ~= false and spot.sparkle ~= false) then
            for k, v in pairs(d.sparkSaved) do if v ~= nil then pcall(SetCVar, k, v) end end
        end
        d.sparkSaved = nil
    end
end
ns.GatherSparkle = Sparkle
function ns.GatherMode()
    if not ns.db then return end
    if route.map then
        Sparkle(false)
        Stop(); sess.hidden = true
        ns.Print(L("채집 · 채광 모드를 껐어요."))
    else
        ns.db.gather = ns.db.gather or {}; ns.db.gather.on = true; ns.db.gather.radarOff = nil
        sess.hidden = nil
        Start()
        if route.map then Sparkle(true) end
        if route.map then
            ns.Print(L("채집 · 채광 모드 시작!"))
            if ns.GatherBanner then pcall(ns.GatherBanner) end
        end
    end
    if ns.GatherBadge then pcall(ns.GatherBadge) end
end

-- 모드 시작 알림 (B안): 지역 이름이 뜨듯 화면 위 큰 글씨가 펼쳐졌다 모이고 사라져요
local banner
function ns.GatherBanner()
    if not banner then
        local f = CreateFrame("Frame", "LeelUI_GatherBanner", UIParent)
        f:SetSize(460, 130); f:SetPoint("CENTER", UIParent, "CENTER", 0, 170); f:SetFrameStrata("HIGH"); f:EnableMouse(false)
        f.glow = f:CreateTexture(nil, "BACKGROUND"); f.glow:SetTexture(MEDIA .. "g_glow"); f.glow:SetBlendMode("ADD")
        f.glow:SetSize(420, 70); f.glow:SetPoint("CENTER", 0, -4); f.glow:SetVertexColor(PINK[1], PINK[2], PINK[3], 0.35)
        f.pick = f:CreateTexture(nil, "ARTWORK"); f.pick:SetTexture(MEDIA .. "g_pick"); f.pick:SetSize(38, 38); f.pick:SetPoint("BOTTOM", f, "TOP", -24, -40)
        f.shov = f:CreateTexture(nil, "ARTWORK"); f.shov:SetTexture(MEDIA .. "g_shovel"); f.shov:SetSize(38, 38); f.shov:SetPoint("BOTTOM", f, "TOP", 24, -40)
        f.shov:SetTexCoord(1, 0, 0, 1)
        f.t = f:CreateFontString(nil, "OVERLAY"); f.t:SetFont(ns.FONT, 28, "OUTLINE"); f.t:SetPoint("CENTER", 0, 0); f.t:SetTextColor(1, 1, 1)
        f.t:SetShadowColor(0, 0, 0, 1); f.t:SetShadowOffset(1, -2); f.t:SetText(L("채집 · 채광 모드"))
        f.lL = f:CreateTexture(nil, "ARTWORK"); f.lL:SetTexture(ns.WHITE); f.lL:SetHeight(1.5); f.lL:SetPoint("RIGHT", f, "CENTER", 0, -22)
        f.lR = f:CreateTexture(nil, "ARTWORK"); f.lR:SetTexture(ns.WHITE); f.lR:SetHeight(1.5); f.lR:SetPoint("LEFT", f, "CENTER", 0, -22)
        if f.lL.SetGradient and CreateColor then
            f.lL:SetGradient("HORIZONTAL", CreateColor(PINK[1], PINK[2], PINK[3], 0), CreateColor(PINK[1], PINK[2], PINK[3], 1))
            f.lR:SetGradient("HORIZONTAL", CreateColor(PINK[1], PINK[2], PINK[3], 1), CreateColor(PINK[1], PINK[2], PINK[3], 0))
        else f.lL:SetVertexColor(PINK[1], PINK[2], PINK[3], 0.8); f.lR:SetVertexColor(PINK[1], PINK[2], PINK[3], 0.8) end
        f.s = f:CreateFontString(nil, "OVERLAY"); f.s:SetFont(ns.FONT, 13, "OUTLINE"); f.s:SetPoint("TOP", f, "CENTER", 0, -30); f.s:SetTextColor(0.965, 0.76, 0.81)
        local function E(u) u = math.max(0, math.min(1, u)); return u * u * (3 - 2 * u) end
        f:SetScript("OnUpdate", function(self)
            local t = GetTime() - self.t0
            local IN, HOLD, OUT = 0.5, 1.8, 0.7
            local a
            if t < IN then a = E(t / IN) elseif t < IN + HOLD then a = 1 elseif t < IN + HOLD + OUT then a = 1 - E((t - IN - HOLD) / OUT) else self:Hide() return end
            self:SetAlpha(a)
            -- 글씨: 넓게 펼쳐졌다 모여요 (가로로 늘였다 줄이기)
            local u = E(t / (IN + 0.25))
            local sx = 1.45 - 0.45 * u
            if self.t.SetTextScale then self.t:SetTextScale(sx) end
            -- 밑줄: 가운데서 양옆으로
            local lw = 170 * E((t - 0.15) / 0.6)
            self.lL:SetWidth(math.max(0.1, lw)); self.lR:SetWidth(math.max(0.1, lw))
            -- 도구: 살짝 위에서 내려앉기
            local d = 10 * (1 - E(t / IN))
            self.pick:SetPoint("BOTTOM", self, "TOP", -24, -40 + d); self.shov:SetPoint("BOTTOM", self, "TOP", 24, -40 + d)
        end)
        f:Hide()
        banner = f
    end
    local sk = MySkills()
    local bits = {}
    if sk.h then bits[#bits + 1] = L("약초 ") .. sk.h end
    if sk.o then bits[#bits + 1] = L("채광 ") .. sk.o end
    bits[#bits + 1] = L("가까운 곳부터 ") .. #route.list .. L("곳")
    banner.s:SetText(table.concat(bits, "  ·  "))
    banner.t0 = GetTime()
    banner:SetAlpha(0); banner:Show()
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.UI_QUEST_ROLLING_FORWARD_01 or 170266) end
end

-- 다시 났을까 (대략): 0 = 방금 캠 · 1 = 곧 · 2 = 있을 듯
local function Fresh(n)
    if not n.t then return 3 end                   -- Questie 자료 (캔 적 없음)
    local dt = time() - (n.t or 0)
    if dt < 300 then return 0 elseif dt < 900 then return 1 end
    return 2
end
local FCOL = { [0] = { 0.55, 0.55, 0.55 }, [1] = { 1, 0.84, 0.42 }, [2] = { 0.56, 1, 0.56 }, [3] = { 0.95, 0.88, 0.9 } }

----------------------------------------------------------------------
-- 세계 지도: 정류장 번호 · 길 선 · 오른쪽 아래 작은 판 (캘 것 고르기 · 출발)
----------------------------------------------------------------------
local wm = { pins = {}, lines = {} }
local function Pin(i)
    local p = wm.pins[i]
    if p then return p end
    p = CreateFrame("Frame", nil, wm.ov)
    p.ring = p:CreateTexture(nil, "ARTWORK", nil, 0); p.ring:SetTexture(MEDIA .. "circle"); p.ring:SetAllPoints()
    p.dot = p:CreateTexture(nil, "ARTWORK", nil, 1); p.dot:SetTexture(MEDIA .. "circle")
    p.dot:SetPoint("TOPLEFT", 2, -2); p.dot:SetPoint("BOTTOMRIGHT", -2, 2)
    p.glow = p:CreateTexture(nil, "BACKGROUND"); p.glow:SetTexture(MEDIA .. "circle"); p.glow:SetBlendMode("ADD")
    p.glow:SetPoint("TOPLEFT", -6, 6); p.glow:SetPoint("BOTTOMRIGHT", 6, -6); p.glow:SetVertexColor(1, 1, 1, 0.5)
    p.n = p:CreateFontString(nil, "OVERLAY"); p.n:SetFont(ns.FONT, 9, "OUTLINE"); p.n:SetPoint("CENTER", 0, 0)
    -- 모양: 약초 = 잎 · 광석 = 보석 · 지나온 곳 = 회색 + 체크
    p.shape = p:CreateTexture(nil, "ARTWORK", nil, 2); p.shape:SetAllPoints()
    p.chk = p:CreateTexture(nil, "OVERLAY"); p.chk:SetTexture(MEDIA .. "g_check"); p.chk:SetPoint("TOPLEFT", -1, 1); p.chk:SetPoint("BOTTOMRIGHT", 1, -1)
    -- 다시 날 때까지 시계 고리 (B안): 10분 동안 초록 고리가 차올라요
    p.clk = CreateFrame("Cooldown", nil, p)
    p.clk:SetPoint("TOPLEFT", -4, 4); p.clk:SetPoint("BOTTOMRIGHT", 4, -4)
    if p.clk.SetSwipeTexture then p.clk:SetSwipeTexture(MEDIA .. "ring_thin") end
    if p.clk.SetSwipeColor then p.clk:SetSwipeColor(0.62, 0.96, 0.6, 1) end
    if p.clk.SetDrawEdge then p.clk:SetDrawEdge(false) end
    if p.clk.SetDrawBling then p.clk:SetDrawBling(false) end
    if p.clk.SetHideCountdownNumbers then p.clk:SetHideCountdownNumbers(true) end
    if p.clk.SetReverse then p.clk:SetReverse(true) end
    p.clk:Hide()
    function p:Clock(t)
        if t then
            if self.clkT ~= t then self.clkT = t; self.clk:SetCooldown(t - time() + GetTime(), SPOT_SEC) end
            self.clk:Show()
        else self.clkT = nil; self.clk:Hide() end
    end
    p:EnableMouse(true)
    p:SetScript("OnEnter", function(self)
        local n = self.node
        if not n then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(ShowName(n), 1, 1, 1)
        if n.also and #n.also > 0 then GameTooltip:AddLine(L("이 자리는 그때그때 이 중 하나가 나요 · 가까이 가면 Leel Spot 동전에 진짜 이름이 떠요"), 0.8, 0.8, 0.8, true) end
        local f = Fresh(n)
        if f == 3 then
            GameTooltip:AddLine(L("Questie 자료 자리 · 아직 안 캠"), FCOL[3][1], FCOL[3][2], FCOL[3][3])
        else
            local ago = math.floor((time() - (n.t or 0)) / 60)
            GameTooltip:AddLine(L(f == 0 and "방금 캠" or f == 1 and "곧 다시 날 듯" or "있을 듯") .. "  ·  " .. ago .. L("분 전"), FCOL[f][1], FCOL[f][2], FCOL[f][3])
            GameTooltip:AddLine(L("캔 횟수 ") .. (n.c or 1), 0.8, 0.8, 0.8)
        end
        if n.req then GameTooltip:AddLine(L("필요 숙련도 ") .. n.req, 0.8, 0.8, 0.8) end
        GameTooltip:Show()
    end)
    p:SetScript("OnLeave", function() GameTooltip:Hide() end)
    wm.pins[i] = p
    return p
end
local function Line(i)
    local l = wm.lines[i]
    if l then return l end
    l = wm.ov:CreateLine(nil, "BORDER")
    l:SetColorTexture(PINK[1], PINK[2], PINK[3], 0.85)
    wm.lines[i] = l
    return l
end

local function DrawMap(fast)
    local W = WorldMapFrame
    if not (W and W:IsShown() and wm.ov) then return end
    local m = W.GetMapID and W:GetMapID()
    wm.map = m
    local child = W.ScrollContainer.Child
    local cw, ch = child:GetSize()
    local sc = (W.ScrollContainer.GetCanvasScale and W.ScrollContainer:GetCanvasScale()) or 1
    wm.scale = sc
    local list
    -- 옆 지역 지도를 보고 있어도, 지금 따라가는 길이 그 지도 안에 걸쳐 있으면 그대로 그려요
    --   (지역 경계에 서 있으면 지도가 두 지역을 오가며 길이 나왔다 사라졌다 했어요)
    local proj
    if route.map and m and m ~= route.map and route.cont and C_Map.GetMapPosFromWorldPos and #route.list > 0 and On() then
        local inside = 0
        local function PJ(n)
            n._mp = n._mp or {}
            local c = n._mp[m]
            if c == nil then
                c = false
                if n.wx then
                    local ok, _, v = pcall(C_Map.GetMapPosFromWorldPos, route.cont, CreateVector2D(n.wx, n.wy), m)
                    if ok and v and v.x and not Secret(v.x) then c = { v.x, v.y } end
                end
                n._mp[m] = c
            end
            return c
        end
        for _, n in ipairs(route.list) do
            local c = PJ(n)
            if c and c[1] >= 0 and c[1] <= 1 and c[2] >= 0 and c[2] <= 1 then inside = inside + 1 end
        end
        if inside > 0 then proj = PJ end
    end
    if route.map == m or proj then list = route.list
    elseif m and route.map and On() then
        -- 따라가지 않는 지역: 미리 짜 둔 길 (캔 자리 수 · 고른 것이 바뀌면 다시)
        wm.cache = wm.cache or {}
        local key = #Nodes(m) .. ":" .. tostring(DB().selV or 0) .. ":" .. #QNodes(m) .. ":" .. tostring(DB().dir or 1)
        local c = wm.cache[m]
        if not c or c.key ~= key then c = { key = key, list = Build(m) }; wm.cache[m] = c end
        list = c.list
    else list = {} end
    if not On() or not route.map then list = {} end   -- 채집 · 채광 모드일 때만
    -- 지도 판 단위 → 그림판 단위 (지도 판은 확대 배율만큼 커져 있어요)
    local kz = child:GetEffectiveScale() / wm.ov:GetEffectiveScale()
    local active = route.map == m or proj ~= nil
    local N = #list
    wm.chev = wm.chev or {}
    local nch = 0
    local function P(n)
        if proj then
            local c = proj(n)
            if c then return c[1] * cw * kz, -c[2] * ch * kz end
            return -9999, 9999
        end
        return n.x * cw * kz, -n.y * ch * kz
    end
    local spotsNow = Spots()
    for i, n in ipairs(list) do
        local p = Pin(i)
        p.node = n
        local x, y = P(n)
        p:ClearAllPoints(); p:SetPoint("CENTER", child, "TOPLEFT", x, y)
        local k = (n.sweep and PINK) or (n.kind == "ore" and ORE or HERB)
        local doneT = active and not n.sweep and not n.picked and DoneAt(n, spotsNow, true)     -- 훑는 곳 · 눌러 고른 곳은 「지나옴」 표시를 안 해요
        local passed = active and (i < route.cur or doneT)
        p:Clock(passed and doneT or nil)
        local d = active and (i - route.cur) or 99      -- 0 = 지금 갈 곳 · 1 · 2 = 그다음
        p.glow:SetShown(d == 0)
        p.n:SetText(""); p.chk:Hide(); p.shape:Hide(); p.ring:Hide(); p.dot:Hide()
        if passed then
            -- 지나온 곳: 작은 회색 + 체크
            p:SetSize(9, 9)
            p.dot:Show(); p.dot:ClearAllPoints(); p.dot:SetAllPoints(); p.dot:SetVertexColor(0.5, 0.5, 0.5, 0.75)
            p.chk:Show(); p.chk:SetVertexColor(1, 1, 1, 0.9)
            p:SetFrameLevel(wm.ov:GetFrameLevel() + 1)
        elseif d >= 0 and d <= 2 then
            -- 다음 3곳: 번호 동그라미 (점점 작게)
            local sz = ({ 22, 18, 15 })[d + 1]
            p:SetSize(sz, sz)
            p.ring:Show(); p.ring:SetVertexColor(1, 1, 1, 1)
            p.dot:Show(); p.dot:ClearAllPoints(); p.dot:SetPoint("TOPLEFT", 2, -2); p.dot:SetPoint("BOTTOMRIGHT", -2, 2)
            p.dot:SetVertexColor(k[1], k[2], k[3], 1)
            p.n:SetFont(ns.FONT, ({ 11, 10, 9 })[d + 1], "OUTLINE"); p.n:SetText(d + 1); p.n:SetTextColor(1, 1, 1)
            p:SetFrameLevel(wm.ov:GetFrameLevel() + 6 - d)
        else
            -- 나머지: 잎 / 보석 모양 (방금 캔 곳은 흐리게)
            p:SetSize(12, 12)
            p.shape:Show(); p.shape:SetTexture(MEDIA .. ((n.sweep and "circle") or (n.kind == "ore" and "g_gem" or "g_leaf")))
            -- 멀리 있는 차례(15곳 뒤)는 흐리게: 지금 따라갈 부분만 또렷
            local far = active and d > 15
            p:SetSize(far and 9 or 12, far and 9 or 12)
            p.shape:SetVertexColor(k[1], k[2], k[3], (Fresh(n) == 0 and 0.5 or 1) * (far and 0.4 or 1))
            p:SetFrameLevel(wm.ov:GetFrameLevel() + 2)
        end
        p:Show()
        -- 길 선: 지나온 길 = 흐린 흰 줄 · 앞으로 갈 길 = 분홍 + 도는 방향 ﹥
        local l = Line(i)
        local b = list[i % N + 1]
        if N > 1 and not (active and (route.oneway or NearMode()) and i == N) then   -- 편도 · 가까운 곳: 끝 → 처음 선은 안 그려요
            local bx, by = P(b)
            local behind = active and i < route.cur
            l:SetThickness(behind and 1.5 or 2)
            l:SetStartPoint("TOPLEFT", child, x, y)
            l:SetEndPoint("TOPLEFT", child, bx, by)
            local farL = active and (i - route.cur) >= 15
            if behind then l:SetColorTexture(1, 1, 1, 0.3)
            elseif farL then l:SetColorTexture(PINK[1], PINK[2], PINK[3], 0.25)
            else l:SetColorTexture(PINK[1], PINK[2], PINK[3], active and 0.95 or 0.45) end
            l:SetThickness(behind and 1.5 or (farL and 1.5 or 2.5))
            l:Show()
            local dx, dy = bx - x, by - y
            if active and not behind and not farL and (dx * dx + dy * dy) > 18 * 18 then
                nch = nch + 1
                local c = wm.chev[nch]
                if not c then c = wm.ov:CreateTexture(nil, "ARTWORK", nil, 1); c:SetTexture(MEDIA .. "g_chev"); c:SetSize(9, 9); wm.chev[nch] = c end
                c:ClearAllPoints(); c:SetPoint("CENTER", child, "TOPLEFT", (x + bx) / 2, (y + by) / 2)
                c:SetRotation(math.atan2(dy, dx))
                c:SetVertexColor(PINK[1], PINK[2], PINK[3], 1)
                c:Show()
            end
        else l:Hide() end
    end
    for i = nch + 1, #wm.chev do wm.chev[i]:Hide() end
    for i = #list + 1, #wm.pins do wm.pins[i]:Hide() end
    for i = #list + 1, #wm.lines do wm.lines[i]:Hide() end
    -- 방금 캔 곳 (10분 안 · 길 목록에서 빠진 곳) 도 회색 ✓ 로 보여줘요 · 캔 자리가 기록된 걸 바로 알 수 있게
    if active and m then
        local inList, j = {}, 0
        for _, n in ipairs(list) do inList[n] = true end
        local now = time()
        local function Done(n)
            if n.seen then return end      -- 건너뛰거나 지나치기만 한 자리는 큰 지도에 안 그려요 (캔 자리만 ✓)
            if inList[n] or not n.x then return end
            if not proj and n.m and n.m ~= m then return end
            for _, o in ipairs(list) do if o.kind == n.kind and o.wx and n.wx and Dist(o, n) < 25 then return end end
            inList[n] = true
            j = j + 1
            local p = Pin(#list + j)
            p.node = n
            local x, y = P(n)
            p:ClearAllPoints(); p:SetPoint("CENTER", child, "TOPLEFT", x, y)
            p.glow:Hide(); p.n:SetText(""); p.shape:Hide(); p.ring:Hide()
            p:SetSize(9, 9)
            if n.seen then
                -- 훑어보기만 한 자리: 흐린 빈 고리 (✓ · 시계 없음) · 캔 자리만 ✓
                local k = n.kind == "ore" and ORE or HERB
                p.dot:Hide(); p.chk:Hide(); p:Clock(nil)
                p.shape:Show(); p.shape:SetTexture(MEDIA .. "ring_thin"); p.shape:SetVertexColor(k[1], k[2], k[3], 0.35)
            else
                p.dot:Show(); p.dot:ClearAllPoints(); p.dot:SetAllPoints(); p.dot:SetVertexColor(0.5, 0.5, 0.5, 0.75)
                p.chk:Show(); p.chk:SetVertexColor(1, 1, 1, 0.9)
                p:Clock(n.t)
            end
            p:SetFrameLevel(wm.ov:GetFrameLevel() + 1)
            p:Show()
        end
        for _, sp in ipairs(Spots()) do Done(sp) end
    end
    -- 다음 정류장 반짝이용으로 꽂은 게임 경유지 (노란 마름모) 는 지도에선 숨겨요 · 내 길 그림과 겹쳐서 헷갈려요
    local mine = ns.GatherBeaconMine and ns.GatherBeaconMine()
    if W.EnumeratePinsByTemplate then
        for pin in W:EnumeratePinsByTemplate("WaypointLocationPinTemplate") do pin:SetAlpha(mine and 0 or 1) end
    end
end

local function HookMap()
    local W = WorldMapFrame
    if not W or wm.ov then return end
    local child = W.ScrollContainer and W.ScrollContainer.Child
    if not child then return end
    wm.child = child
    -- 그림판은 지도 틀(ScrollContainer) 위에 따로: 지도 판 안쪽에 두면 다른 그림에 가려질 수 있어서
    --   자리는 지도 판 왼쪽 위를 기준으로 계산 (확대 · 끌기에도 따라와요) · 틀 밖은 잘라요
    wm.ov = CreateFrame("Frame", nil, W.ScrollContainer)
    wm.ov:SetAllPoints(W.ScrollContainer)
    pcall(wm.ov.SetClipsChildren, wm.ov, true)
    -- 지도 그림 · 다른 핀보다 위 (지도 판 자체가 높은 층을 써서 넉넉히)
    wm.ov:SetFrameLevel(math.min(W.ScrollContainer:GetFrameLevel() + 60, 9000))
    W:HookScript("OnShow", DrawMap)
    if W.OnMapChanged then hooksecurefunc(W, "OnMapChanged", DrawMap) end
    local acc = 0
    W:HookScript("OnUpdate", function(_, el)
        -- 확대 · 축소: 매 화면마다 자리만 다시 (안 그러면 길이 늦게 따라와요)
        local sc = W.ScrollContainer.GetCanvasScale and W.ScrollContainer:GetCanvasScale() or 1
        if sc ~= wm.scale then DrawMap(true) end
        acc = acc + el
        if acc < 0.25 then return end
        acc = 0
        local m = W.GetMapID and W:GetMapID()
        if m ~= wm.map or wm.fastPending then wm.fastPending = nil; DrawMap() end
    end)
end

----------------------------------------------------------------------
-- 화면 채집 줄 (3안): 평소엔 얇은 한 줄 · ▾ 펼치기 = 길 · 숙련도 · 캔 것
--   한 줄 = 당근 화살표 (다음 정류장 방향) · 다음 정류장 · 진행 · 약초 / 채광 숙련도 · 번 골드 · 캔 수
--   끌어서 옮기기 · 오른쪽 클릭 = 숨기기 (길도 그만)
----------------------------------------------------------------------
local hud
local SW, SH, EH = 600, 50, 158
local DIM = { 0.66, 0.58, 0.57 }
local function Divider(p, x)
    local t = p:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.WHITE); t:SetSize(1, 30); t:SetPoint("LEFT", x, 0)
    t:SetVertexColor(0.42, 0.29, 0.19, 0.8)
end
local function SkillBar(p, w)
    local f = CreateFrame("Frame", nil, p); f:SetSize(w, 12)
    f.l = ns.Font(f, 10.5, { 0.9, 0.84, 0.82 }); f.l:SetPoint("LEFT", 0, 0); f.l:SetWidth(30); f.l:SetJustifyH("LEFT")
    f.bg = f:CreateTexture(nil, "ARTWORK"); f.bg:SetTexture(ns.WHITE); f.bg:SetVertexColor(0.16, 0.12, 0.11, 1)
    f.bg:SetPoint("LEFT", 32, 0); f.bg:SetPoint("RIGHT", -30, 0); f.bg:SetHeight(5)
    f.fg = f:CreateTexture(nil, "ARTWORK", nil, 1); f.fg:SetTexture(ns.WHITE); f.fg:SetPoint("LEFT", f.bg, "LEFT", 0, 0); f.fg:SetHeight(5)
    f.v = ns.Font(f, 10.5, { 1, 1, 1 }); f.v:SetPoint("RIGHT", 0, 0)
    function f:Set(lv, mx, c)
        local W = self.bg:GetWidth()
        if not lv then self.fg:SetWidth(0.1); self.v:SetText("-"); return end
        local m = (mx and mx > 0) and mx or 300
        self.fg:SetWidth(math.max(0.1, W * math.min(1, lv / m))); self.fg:SetVertexColor(c[1], c[2], c[3], 1)
        self.v:SetText(lv)
    end
    return f
end
-- 다음에 캘 수 있게 되는 것 (내 숙련도보다 높은 것 중 가장 낮은 것)
local function NextUp(k, lv)
    if not lv then return end
    local best
    for id, v in pairs(QIDS) do if v[1] == k and v[2] > lv and (not best or v[2] < best[2]) then best = { id, v[2] } end end
    for id, g in pairs(ns.GDATA or {}) do if g[1] == k and g[2] > lv and (not best or g[2] < best[2]) then best = { id, g[2], g } end end
    if not best then return end
    return GName(best[1], best[3] or (ns.GDATA and ns.GDATA[best[1]])), best[2]
end
local function ZoneNames(m)
    local names, seen = {}, {}
    for _, n in ipairs(m and Nodes(m) or {}) do if not seen[n.name] then seen[n.name] = n.kind; names[#names + 1] = n.name end end
    local sk = MySkills()
    for _, n in ipairs(m and QNodes(m) or {}) do if not seen[n.name] and Fits(n, sk) then seen[n.name] = n.kind; names[#names + 1] = n.name end end
    table.sort(names)
    return names, seen
end
local function Btn(p, w, text, primary)
    local b = CreateFrame("Button", nil, p); b:SetSize(w, 22)
    if ns.RoundPlate then b.fill, b.edge = ns.RoundPlate(b, 7, primary and { PINK[1], PINK[2], PINK[3], 1 } or { 1, 1, 1, 0.06 }, primary and { 1, 0.85, 0.9, 1 } or { 1, 1, 1, 0.16 }) end
    b.t = ns.Font(b, 11.5, primary and { 0.16, 0.08, 0.1 } or { 0.85, 0.78, 0.76 }); b.t:SetPoint("CENTER"); b.t:SetText(L(text))
    b.t:SetShadowOffset(0, 0); b.t:SetShadowColor(0, 0, 0, 0)   -- 단추 글씨는 그림자 없이 (겹쳐 보이지 않게)
    return b
end

local W2 = 300
local function HLine(p) local t = p:CreateTexture(nil, "ARTWORK"); t:SetTexture(ns.WHITE); t:SetHeight(1); t:SetVertexColor(0.2, 0.15, 0.13, 1); return t end
local toast
local function Toast(id)
    if not toast then
        toast = CreateFrame("Frame", nil, UIParent); toast.leelKeep = true; toast:SetSize(230, 76); toast:SetFrameStrata("HIGH")
        if ns.RoundPlate then ns.RoundPlate(toast, 14, { 0.16, 0.1, 0.22, 0.96 }, { 0.78, 0.56, 1, 1 }) end
        local g = toast:CreateTexture(nil, "BACKGROUND", nil, -2); g:SetTexture(MEDIA .. "tile_glow"); g:SetBlendMode("ADD")
        g:SetPoint("TOPLEFT", -18, 16); g:SetPoint("BOTTOMRIGHT", 18, -16); g:SetVertexColor(0.78, 0.56, 1, 0.8)
        toast.h = ns.Font(toast, 12.5, { 0.91, 0.82, 1 }); toast.h:SetPoint("TOPLEFT", 14, -10); toast.h:SetText(L("귀한 거!"))
        toast.ic = toast:CreateTexture(nil, "ARTWORK"); toast.ic:SetSize(30, 30); toast.ic:SetPoint("BOTTOMLEFT", 14, 10); toast.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        toast.t = ns.Font(toast, 16, { 1, 1, 1 }); toast.t:SetPoint("LEFT", toast.ic, "RIGHT", 8, 0)
        local ag = toast:CreateAnimationGroup()
        local a1 = ag:CreateAnimation("Alpha"); a1:SetFromAlpha(0); a1:SetToAlpha(1); a1:SetDuration(0.25); a1:SetOrder(1)
        local a2 = ag:CreateAnimation("Alpha"); a2:SetFromAlpha(1); a2:SetToAlpha(0); a2:SetDuration(0.6); a2:SetStartDelay(4); a2:SetOrder(2)
        ag:SetScript("OnFinished", function() toast:Hide() end)
        toast.ag = ag
    end
    toast:ClearAllPoints()
    if hud and hud:IsShown() then toast:SetPoint("TOPLEFT", hud, "TOPRIGHT", 14, 0) else toast:SetPoint("TOP", UIParent, "TOP", 0, -160) end
    local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
    local okI, nm, _, _, _, _, _, _, _, _, tex = pcall(gi, id)
    toast.ic:SetTexture(okI and tex or 134400); toast.t:SetText(okI and nm or "")
    toast:Show(); toast.ag:Stop(); toast.ag:Play()
    if PlaySound and SOUNDKIT then pcall(PlaySound, SOUNDKIT.UI_EPICLOOT_TOAST or 31578) end
end
ns.GatherToast = Toast

local function MakeHud()
    hud = CreateFrame("Frame", "LeelUI_GatherHud", UIParent)
    hud:SetSize(W2, 200)
    local pt = DB().hudPt
    if pt then hud:SetPoint(pt[1], UIParent, pt[2], pt[3], pt[4]) else hud:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -260, -200) end
    hud:SetMovable(true); hud:EnableMouse(true); hud:RegisterForDrag("LeftButton"); hud:SetClampedToScreen(true)
    hud:SetFrameStrata("MEDIUM")
    hud:SetScript("OnDragStart", hud.StartMoving)
    hud:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local l, t = self:GetLeft(), self:GetTop()
        DB().hudPt = { "TOPLEFT", "BOTTOMLEFT", math.floor(l + 0.5), math.floor(t + 0.5) }
        self:ClearAllPoints(); self:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", DB().hudPt[3], DB().hudPt[4])
    end)
    hud:SetScript("OnMouseUp", function(_, b) if b == "RightButton" then sess.hidden = true; Stop() end end)
    if ns.RoundPlate then hud.bgFill, hud.bgEdge = ns.RoundPlate(hud, 16, { 0.09, 0.066, 0.055, 0.95 }, { 0.42, 0.29, 0.19, 1 }) end
    do local g = hud:CreateTexture(nil, "BACKGROUND", nil, 3); g:SetTexture(MEDIA .. "win_glow"); g:SetPoint("TOPLEFT", 1, -1); g:SetSize(W2 - 2, 220); g:SetVertexColor(0.88, 0.55, 0.28, 0.3); hud.bgGlow = g end
    -- 창 바탕 투명도 (30 ~ 100%) · 글씨 · 단추는 그대로 또렷
    function hud:ApplyAlpha()
        local a = tonumber(DB().hudAlpha) or 0.95
        -- 판은 테두리 판 위에 바탕 판이 겹친 구조라, 비칠 땐 테두리 판을 바탕 색으로 깔고 바탕 판은 비워요 (갈색 얼룩 없이 고르게)
        if self.bgFill and self.bgFill.SetColor then
            if a >= 0.9 then
                self.bgEdge:SetColor({ 0.42, 0.29, 0.19, 1 }); self.bgFill:SetColor({ 0.09, 0.066, 0.055, a })
            else
                self.bgEdge:SetColor({ 0.09, 0.066, 0.055, a }); self.bgFill:SetColor({ 0.09, 0.066, 0.055, 0 })
            end
        end
        if self.bgGlow then self.bgGlow:SetAlpha(a) end
        -- 전투 중 (C안): 바탕을 한 겹으로 흐리게 (겹친 판이 비쳐 빨갛게 물들지 않게) + 가장자리에 가는 빨간 선
        if self.fight and self.bgFill and self.bgFill.SetColor then
            self.bgEdge:SetColor({ 0.09, 0.066, 0.055, 0.6 }); self.bgFill:SetColor({ 0.09, 0.066, 0.055, 0 })
            if self.bgGlow then self.bgGlow:SetAlpha(0.3) end
        end
        if not self.fl then
            self.fl = {}
            for i = 1, 4 do local t = self:CreateTexture(nil, "OVERLAY", nil, 7); t:SetTexture(ns.WHITE); t:SetVertexColor(0.85, 0.32, 0.26, 0.9); self.fl[i] = t end
            local R = 14
            self.fl[1]:SetPoint("TOPLEFT", R, 0); self.fl[1]:SetPoint("TOPRIGHT", -R, 0); self.fl[1]:SetHeight(1.5)
            self.fl[2]:SetPoint("BOTTOMLEFT", R, 0); self.fl[2]:SetPoint("BOTTOMRIGHT", -R, 0); self.fl[2]:SetHeight(1.5)
            self.fl[3]:SetPoint("TOPLEFT", 0, -R); self.fl[3]:SetPoint("BOTTOMLEFT", 0, R); self.fl[3]:SetWidth(1.5)
            self.fl[4]:SetPoint("TOPRIGHT", 0, -R); self.fl[4]:SetPoint("BOTTOMRIGHT", 0, R); self.fl[4]:SetWidth(1.5)
        end
        for _, t in ipairs(self.fl) do t:SetShown(self.fight and true or false) end
        self:SetAlpha(self.fight and 0.75 or 1)
        -- 알약 · 단추도 같이 비치게
        for _, p in ipairs(self.pills or {}) do
            if p.fill then p.fill:SetColor({ 0.14, 0.105, 0.09 }, math.min(1, a + 0.05)); p.edge:SetColor({ 0.14, 0.105, 0.09 }, 0) end
        end
        if self.tone then
            self.tone(self.sk, true); self.tone(self.re, false)
            self.tone(self.go, not (route.map and #route.list > 0))
        end
        if self.al then
            local W = self.al.bar:GetWidth()
            local u = (a - 0.3) / 0.7
            self.al.fg:SetWidth(math.max(0.1, W * u)); self.al.th:ClearAllPoints(); self.al.th:SetPoint("CENTER", self.al.bar, "LEFT", W * u, 0)
            self.al.pct:SetText(math.floor(a * 100 + 0.5) .. "%")
        end
    end
    local X = 16
    -- 머리: 토끼 · 르엘 채집 · 시간 · 접기
    hud.bun = hud:CreateTexture(nil, "ARTWORK"); hud.bun:SetTexture(MEDIA .. "bunny"); hud.bun:SetSize(18, 18); hud.bun:SetPoint("TOPLEFT", X, -13)
    hud.title = ns.Font(hud, 14, PINK); hud.title:SetPoint("LEFT", hud.bun, "RIGHT", 6, 0)
    hud.tm = ns.Font(hud, 11, DIM); hud.tm:SetPoint("RIGHT", hud, "TOPRIGHT", -36, -22)
    -- 「전투 중」 배지 (시간 자리)
    do
        local b = CreateFrame("Frame", nil, hud); b:SetSize(52, 16); b:SetPoint("RIGHT", hud, "TOPRIGHT", -36, -22)
        if ns.RoundPlate then ns.RoundPlate(b, 8, { 0.35, 0.1, 0.08, 1 }, { 0.75, 0.28, 0.23, 1 }) end
        b.t = ns.Font(b, 10, { 1, 0.69, 0.63 }); b.t:SetPoint("CENTER", 0, 0); b.t:SetText(L("전투 중")); b.t:SetShadowOffset(0, 0)
        b:Hide()
        hud.fb = b
    end
    function hud:SetFight(on)
        on = on and true or false
        if self.fight == on then return end
        self.fight = on
        self.fb:SetShown(on); self.tm:SetShown(not on)
        self:ApplyAlpha()
    end
    do
        local fe = CreateFrame("Frame")
        fe:RegisterEvent("PLAYER_REGEN_DISABLED"); fe:RegisterEvent("PLAYER_REGEN_ENABLED")
        fe:SetScript("OnEvent", function(_, ev) hud:SetFight(ev == "PLAYER_REGEN_DISABLED") end)
    end
    -- B안: 마우스를 창에 올리면 제목 옆에 얇은 투명도 막대 (끌어서 30 ~ 100%)
    do
        local al = CreateFrame("Frame", nil, hud); al:SetSize(100, 16); al:SetPoint("RIGHT", hud, "TOPRIGHT", -36, -22)
        al.bar = al:CreateTexture(nil, "ARTWORK"); al.bar:SetTexture(ns.WHITE); al.bar:SetVertexColor(1, 1, 1, 0.14); al.bar:SetSize(64, 4); al.bar:SetPoint("LEFT", 0, 0)
        al.fg = al:CreateTexture(nil, "ARTWORK", nil, 1); al.fg:SetTexture(ns.WHITE); al.fg:SetVertexColor(PINK[1], PINK[2], PINK[3], 1); al.fg:SetHeight(4); al.fg:SetPoint("LEFT", al.bar, "LEFT", 0, 0)
        al.th = al:CreateTexture(nil, "OVERLAY"); al.th:SetTexture(MEDIA .. "circle"); al.th:SetSize(11, 11)
        al.pct = ns.Font(al, 10, DIM); al.pct:SetPoint("LEFT", al.bar, "RIGHT", 7, 0)
        al:EnableMouse(true)
        local function SetFromCursor()
            local x = GetCursorPosition() / al:GetEffectiveScale()
            local l = al.bar:GetLeft()
            if not l then return end
            local u = math.max(0, math.min(1, (x - l) / al.bar:GetWidth()))
            DB().hudAlpha = math.floor((0.3 + 0.7 * u) * 100 + 0.5) / 100
            hud:ApplyAlpha()
        end
        al:SetScript("OnMouseDown", function(self) self.drag = true; SetFromCursor() end)
        al:SetScript("OnMouseUp", function(self) self.drag = nil end)
        al:SetScript("OnUpdate", function(self) if self.drag then SetFromCursor() end end)
        al:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("창 투명도")); GameTooltip:AddLine(L("끌어서 바탕을 30 ~ 100% 로"), 0.8, 0.8, 0.8); GameTooltip:Show() end)
        al:SetScript("OnLeave", function() GameTooltip:Hide() end)
        al:Hide()
        hud.al = al
    end
    hud.mn = CreateFrame("Button", nil, hud); hud.mn:SetSize(22, 22); hud.mn:SetPoint("TOPRIGHT", -10, -10)
    hud.mn.t = ns.Font(hud.mn, 14, DIM); hud.mn.t:SetPoint("CENTER", 0, 1)
    hud.mn:SetScript("OnClick", function() DB().hudMini = not DB().hudMini; Refresh() end)
    hud.mn:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("접기 · 펼치기")); GameTooltip:AddLine(L("끌어서 옮기기 · 오른쪽 클릭 = 숨기기 (길도 그만)"), 0.8, 0.8, 0.8); GameTooltip:Show() end)
    hud.mn:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 큰 숫자 세 칸: 번 돈 · 캠 · 시간당 (위아래 선 · 사이 세로선)
    local CW = (W2 - 2 * X) / 3
    hud.l1 = HLine(hud); hud.l1:SetPoint("TOPLEFT", X, -38); hud.l1:SetPoint("TOPRIGHT", -X, -38)
    hud.l2 = HLine(hud); hud.l2:SetPoint("TOPLEFT", X, -88); hud.l2:SetPoint("TOPRIGHT", -X, -88)
    for i = 1, 2 do
        local v = hud:CreateTexture(nil, "ARTWORK"); v:SetTexture(ns.WHITE); v:SetSize(1, 32); v:SetVertexColor(0.2, 0.15, 0.13, 1)
        v:SetPoint("TOPLEFT", X + CW * i, -47)
    end
    local function Stat(i, col, cap)
        local v = ns.Font(hud, 19, col); v:SetPoint("TOP", hud, "TOPLEFT", X + CW * (i - 0.5), -45)
        local c = ns.Font(hud, 10, DIM); c:SetPoint("TOP", v, "BOTTOM", 0, -3); c:SetText(L(cap))
        return v, c
    end
    hud.g, hud.gh = Stat(1, { 1, 0.83, 0.42 }, "번 돈")
    hud.n, hud.nh = Stat(2, { 1, 1, 1 }, "캠")
    hud.ph, hud.phh = Stat(3, { 1, 1, 1 }, "시간당")
    -- 머리글
    local function Sec() local h = ns.Font(hud, 11, PINK); return h end
    hud.s1, hud.s2, hud.s3, hud.s4 = Sec(), Sec(), Sec(), Sec()
    hud.s4r = ns.Font(hud, 10, DIM); hud.s4r:SetText(L("오를 확률 높은 순"))
    -- 추천 지역 머리글: 누르면 접기 · 펼치기 (A안)
    hud.s4b = CreateFrame("Button", nil, hud); hud.s4b:SetSize(W2 - 2 * X, 16)
    hud.s4c = hud.s4b:CreateTexture(nil, "OVERLAY"); hud.s4c:SetTexture(MEDIA .. "g_chev"); hud.s4c:SetSize(10, 10); hud.s4c:SetPoint("LEFT", 0, 0); hud.s4c:SetVertexColor(PINK[1], PINK[2], PINK[3], 1)
    hud.s4:SetParent(hud.s4b); hud.s4:ClearAllPoints(); hud.s4:SetPoint("LEFT", hud.s4c, "RIGHT", 4, 0)
    hud.s4b:SetScript("OnClick", function() DB().recFold = not DB().recFold; Refresh() end)
    hud.s4b:SetScript("OnEnter", function() hud.s4:SetTextColor(1, 1, 1) end)
    hud.s4b:SetScript("OnLeave", function() hud.s4:SetTextColor(PINK[1], PINK[2], PINK[3]) end)
    hud.s1r = ns.Font(hud, 10, DIM)
    -- 길 진행 막대
    hud.pg = hud:CreateTexture(nil, "ARTWORK"); hud.pg:SetTexture(ns.WHITE); hud.pg:SetVertexColor(0.18, 0.14, 0.12, 1); hud.pg:SetSize(W2 - 2 * X, 3)
    hud.pgf = hud:CreateTexture(nil, "ARTWORK", nil, 1); hud.pgf:SetTexture(ns.WHITE); hud.pgf:SetVertexColor(PINK[1], PINK[2], PINK[3], 1); hud.pgf:SetHeight(3)
    hud.pgf:SetPoint("LEFT", hud.pg, "LEFT", 0, 0)
    -- [돈 벌기 | 숙련 올리기] 토글 (S1)
    do
        local lv = CreateFrame("Frame", nil, hud); lv:SetSize(W2 - 2 * X, 22)
        if ns.RoundPlate then lv.fill, lv.edge = ns.RoundPlate(lv, 11, { 0.11, 0.085, 0.075, 1 }, { 0.27, 0.22, 0.2, 1 }) end
        lv.b = {}
        for i, txt in ipairs({ "돈 벌기", "숙련 올리기" }) do
            local b = CreateFrame("Button", nil, lv); b:SetSize((W2 - 2 * X) / 2 - 2, 18)
            b:SetPoint("LEFT", lv, "LEFT", 2 + (i - 1) * ((W2 - 2 * X) / 2), 0)
            if ns.RoundPlate then b.fill, b.edge = ns.RoundPlate(b, 9, { 0.42, 0.76, 0.35, 1 }, { 0.42, 0.76, 0.35, 1 }) end
            b.t = ns.Font(b, 11, { 0.85, 0.8, 0.78 }); b.t:SetPoint("CENTER"); b.t:SetText(L(txt))
            b.t:SetShadowOffset(0, 0)
            b:SetScript("OnClick", function()
                local d = DB(); local want = (i == 2)
                if (d.lvMode == true) == want then return end
                d.lvMode = want or nil
                d.selV = (d.selV or 0) + 1
                if route.map then Start(route.map) else Refresh() end
            end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_TOP")
                if i == 2 then
                    GameTooltip:AddLine(L("숙련 올리기"), 1, 1, 1)
                    GameTooltip:AddLine(L("캘 것을 숙련 색으로 보여줘요 · 주황 = 꼭 오름 · 노랑 = 자주 · 초록 = 가끔"), 0.85, 0.85, 0.85, true)
                    GameTooltip:AddLine(L("회색 (더 안 오름) 자리는 길에서 빼요"), 0.85, 0.85, 0.85, true)
                else
                    GameTooltip:AddLine(L("돈 벌기"), 1, 1, 1)
                    GameTooltip:AddLine(L("캘 수 있는 것을 다 돌아요"), 0.85, 0.85, 0.85, true)
                end
                GameTooltip:Show()
            end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            lv.b[i] = b
        end
        function lv:Paint()
            local on = LvMode()
            for i, b in ipairs(self.b) do
                local sel = (i == 2) == on
                if b.fill then b.fill:SetColor({ 0.42, 0.76, 0.35 }, sel and 1 or 0); b.edge:SetColor({ 0.42, 0.76, 0.35 }, sel and 1 or 0) end
                if sel then b.t:SetTextColor(0.05, 0.08, 0.04) else b.t:SetTextColor(0.7, 0.64, 0.62) end
            end
        end
        hud.lv = lv
    end
    -- 캘 것 알약
    hud.pills = {}
    for i = 1, 8 do
        local p = CreateFrame("Button", nil, hud); p:SetHeight(20)
        if ns.RoundPlate then p.fill, p.edge = ns.RoundPlate(p, 10, { 0.14, 0.105, 0.09, 1 }, { 0.14, 0.105, 0.09, 1 }) end
        p.dot = p:CreateTexture(nil, "OVERLAY"); p.dot:SetTexture(MEDIA .. "circle"); p.dot:SetSize(7, 7); p.dot:SetPoint("LEFT", 9, 0)
        p.t = ns.Font(p, 11, { 1, 0.95, 0.93 }); p.t:SetPoint("LEFT", p.dot, "RIGHT", 5, 0)
        p:SetScript("OnClick", function(self)
            local m = hud.map; if not m or not self.name then return end
            local d = DB(); d.sel[m] = d.sel[m] or {}
            if d.sel[m][self.name] == false then d.sel[m][self.name] = nil else d.sel[m][self.name] = false end
            d.selV = (d.selV or 0) + 1
            if route.map == m then Start(m) else Refresh() end
        end)
        hud.pills[i] = p
    end
    local BW = math.floor((W2 - 2 * X - 12 - 30) / 2)
    -- 2안 은은한 색: 건너뛰기 = 옅은 분홍 바탕 + 얇은 분홍 테두리 · 나머지 = 옅은 회색
    local function Tone(b, pink)
        if b.edge and b.edge.SetColor then
            -- 단추는 늘 불투명 (테두리 판이 바탕에 비쳐 얼룩지지 않게) · 테두리는 또렷한 1px
            if pink then b.edge:SetColor({ 0.62, 0.42, 0.47 }, 1); b.fill:SetColor({ 0.25, 0.17, 0.18 }, 1)
            else b.edge:SetColor({ 0.27, 0.22, 0.2 }, 1); b.fill:SetColor({ 0.15, 0.12, 0.11 }, 1) end
        end
        local c = pink and { 0.965, 0.76, 0.81 } or { 0.85, 0.8, 0.78 }
        b.t:SetTextColor(c[1], c[2], c[3])
        if b.ic then b.ic:SetVertexColor(c[1], c[2], c[3], 1) end
    end
    -- 아이콘 + 글씨를 한 덩어리로 가운데 정렬
    local function Icon(b, tex, sz)
        b.ic = b:CreateTexture(nil, "OVERLAY"); b.ic:SetTexture(MEDIA .. tex); b.ic:SetSize(sz, sz)
        b.t:ClearAllPoints(); b.t:SetPoint("CENTER", math.floor((sz + 6) / 2), 0)
        b.ic:SetPoint("RIGHT", b.t, "LEFT", -6, 0)
    end
    hud.tone = Tone
    -- 접었을 때 (2안): 숙련도 얇은 막대 둘 한 줄 + 이름 붙은 알약 단추 셋
    do
        local half = math.floor((W2 - 2 * X - 12) / 2)
        hud.mh = SkillBar(hud, half); hud.mh.l:SetText(L("약초"))
        hud.mo = SkillBar(hud, half); hud.mo.l:SetText(L("채광"))
        for _, b in ipairs({ hud.mh, hud.mo }) do
            b.l:SetWidth(28)
            b.bg:ClearAllPoints(); b.bg:SetPoint("LEFT", 30, 0); b.bg:SetPoint("RIGHT", -24, 0); b.bg:SetHeight(4); b.fg:SetHeight(4)
        end
        local PW = math.floor((W2 - 2 * X - 12) / 3)
        local function Mini(text, tex, sz, pink, fn, tip)
            local b = Btn(hud, PW, text, false); b:SetHeight(26); Icon(b, tex, sz); Tone(b, pink)
            b:SetScript("OnClick", fn)
            b:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L(text)); if tip then GameTooltip:AddLine(L(tip), 0.8, 0.8, 0.8, true) end; GameTooltip:Show() end)
            b:SetScript("OnLeave", function() GameTooltip:Hide() end)
            b:Hide()
            return b
        end
        hud.mk = Mini("건너뛰기", "g_skip", 11, true, function() ns.GatherSkip() end, "캐기 어려운 곳이면 다음 정류장으로 바로 가요")
        hud.mr = Mini("다시 짜기", "g_redo", 12, false, function() local f = hud.re:GetScript("OnClick"); if f then f(hud.re) end end, "지금 자리에서 다시 짜요 · 누를 때마다 앞쪽부터 ↔ 반대쪽부터")
        hud.ms = Mini("그만", "g_stop", 9, false, function() if route.map and ns.GatherMode then ns.GatherMode() end end, "채집 길을 멈춰요")
        hud.mPW = PW
    end
    hud.sk = Btn(hud, BW, "건너뛰기", false)
    hud.sk:SetHeight(30); Icon(hud.sk, "g_skip", 12); Tone(hud.sk, true)
    hud.sk:SetScript("OnClick", function() ns.GatherSkip() end)
    hud.sk:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("이 자리 넘기기")); GameTooltip:AddLine(L("캐기 어려운 곳이면 다음 정류장으로 바로 가요"), 0.8, 0.8, 0.8); GameTooltip:AddLine(L("단축키: 르엘 UI 설정 › 채집 길에서 정해요"), 0.6, 0.6, 0.6); GameTooltip:Show() end)
    hud.sk:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hud.go = Btn(hud, BW, "출발", false)
    hud.go:SetHeight(30); Icon(hud.go, "g_stop", 10)
    hud.go:SetScript("OnClick", function() if route.map then Stop() else sess.hidden = nil; Start() end end)
    hud.go:SetScript("OnEnter", function(self) if route.map then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("그만")); GameTooltip:AddLine(L("채집 길을 멈춰요"), 0.8, 0.8, 0.8); GameTooltip:Show() end end)
    hud.go:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 5안 동그란 아이콘 단추: 건너뛰기 (분홍) · 다시 짜기 · 그만 · 아래 이름
    local function Round(icon, label, pink, onClick)
        local b = CreateFrame("Button", nil, hud); b:SetSize(64, 54)
        b.bg = b:CreateTexture(nil, "ARTWORK", nil, 0); b.bg:SetTexture(MEDIA .. "circle"); b.bg:SetSize(36, 36); b.bg:SetPoint("TOP", 0, 0)
        b.ring = b:CreateTexture(nil, "ARTWORK", nil, 1); b.ring:SetTexture(MEDIA .. "ring_thin"); b.ring:SetSize(37, 37); b.ring:SetPoint("CENTER", b.bg, "CENTER")
        b.ic = b:CreateTexture(nil, "OVERLAY"); b.ic:SetTexture(MEDIA .. icon); b.ic:SetSize(14, 14); b.ic:SetPoint("CENTER", b.bg, "CENTER", pink and 1 or 0, 0)
        b.t = ns.Font(b, 10.5, DIM); b.t:SetPoint("TOP", b, "TOP", 0, -40); b.t:SetText(L(label)); b.t:SetShadowOffset(0, 0)
        b.pink = pink
        function b:Paint(hover)
            if self.pink then
                self.bg:SetVertexColor(0.23, 0.137, 0.157, 1); self.ring:SetVertexColor(PINK[1], PINK[2], PINK[3], 1); self.ring:Show()
                self.ic:SetVertexColor(0.965, 0.76, 0.81, 1)
            else
                self.bg:SetVertexColor(hover and 0.2 or 0.141, hover and 0.16 or 0.106, hover and 0.15 or 0.094, 1)
                self.ring:SetVertexColor(1, 1, 1, 0.12); self.ring:SetShown(hover and true or false)
                self.ic:SetVertexColor(0.91, 0.86, 0.84, 1)
            end
            self.t:SetTextColor(hover and 1 or DIM[1], hover and 1 or DIM[2], hover and 1 or DIM[3])
        end
        -- B안 통통 튀게: 올리면 살짝 커지고 위로 · 누르면 쏙 눌렸다 튕김 + 퍼지는 고리 (스프링으로 움직여요)
        b.rp = b:CreateTexture(nil, "ARTWORK", nil, 2); b.rp:SetTexture(MEDIA .. "ring_thin"); b.rp:SetVertexColor(PINK[1], PINK[2], PINK[3], 1); b.rp:Hide()
        b.sc, b.v, b.oy, b.tsc, b.toy = 1, 0, 0, 1, 0
        local function Apply(self)
            local sc = self.sc
            self.bg:SetSize(36 * sc, 36 * sc); self.bg:ClearAllPoints(); self.bg:SetPoint("CENTER", self, "TOP", 0, -18 + self.oy)
            self.ring:SetSize(37 * sc, 37 * sc)
            self.ic:SetSize(14 * sc, 14 * sc)
        end
        b:SetScript("OnUpdate", function(self, el)
            el = math.min(el, 0.05)
            -- 크기: 스프링 (튕김) · 높이: 부드럽게
            self.v = (self.v + (self.tsc - self.sc) * 320 * el) * (1 - math.min(0.9, 14 * el))
            self.sc = self.sc + self.v * el
            self.oy = self.oy + (self.toy - self.oy) * math.min(1, el * 16)
            Apply(self)
            if self.rpT then
                local u = (GetTime() - self.rpT) / 0.45
                if u >= 1 then self.rp:Hide(); self.rpT = nil
                else
                    local r = 36 * (1 + 0.9 * u)
                    self.rp:SetSize(r, r); self.rp:ClearAllPoints(); self.rp:SetPoint("CENTER", self.bg, "CENTER"); self.rp:SetAlpha(1 - u); self.rp:Show()
                end
            end
        end)
        b:SetScript("OnEnter", function(self) self:Paint(true); self.tsc, self.toy = 1.1, 3 end)
        b:SetScript("OnLeave", function(self) self:Paint(false); self.tsc, self.toy = 1, 0 end)
        b:SetScript("OnMouseDown", function(self) self.tsc, self.toy = 0.86, 0 end)
        b:SetScript("OnMouseUp", function(self)
            local over = self:IsMouseOver()
            self.tsc, self.toy = over and 1.1 or 1, over and 3 or 0
            self.v = self.v + 6                                -- 튕김
            self.rpT = GetTime()
        end)
        b:SetScript("OnClick", onClick)
        b:Paint(false)
        Apply(b)
        return b
    end
    hud.rk = Round("g_skip", "건너뛰기", true, function() ns.GatherSkip() end)
    hud.rr = Round("g_redo", "다시 짜기", false, function() local f = hud.re:GetScript("OnClick"); if f then f(hud.re) end end)
    hud.rs = Round("g_stop", "그만", false, function() if route.map and ns.GatherMode then ns.GatherMode() end end)   -- 그만 = 채집 · 채광 모드 끄기 (창 · 레이더까지)
    hud.re = Btn(hud, BW, "다시 짜기", false)
    hud.re:SetHeight(30); Icon(hud.re, "g_redo", 13)
    Tone(hud.re, false)
    hud.re:SetScript("OnClick", function()
        local d = DB(); d.dir = (d.dir == -1) and 1 or -1
        Start(route.map)
        if route.map then ns.Print(L(d.dir == -1 and "다시 짰어요 · 이번엔 내 뒤쪽 (반대쪽) 부터 가요" or "다시 짰어요 · 내 앞쪽부터 가요")) end
    end)
    hud.re:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(L("다시 짜기")); GameTooltip:AddLine(L("지금 자리에서 다시 짜요 · 누를 때마다 앞쪽부터 ↔ 반대쪽부터"), 0.8, 0.8, 0.8, true); GameTooltip:Show() end)
    hud.re:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 추천 지역 (3줄): 순위 · 이름 · 캘 것 (색 글씨) · 출발 화살표
    hud.rec = {}
    for i = 1, 3 do
        local r = CreateFrame("Frame", nil, hud); r:SetSize(W2 - 2 * X, 40)
        r.rk = r:CreateTexture(nil, "ARTWORK"); r.rk:SetTexture(MEDIA .. "circle"); r.rk:SetSize(20, 20); r.rk:SetPoint("LEFT", 2, 0)
        r.rkt = ns.Font(r, 10.5, { 1, 1, 1 }); r.rkt:SetPoint("CENTER", r.rk, "CENTER", 0, 0); r.rkt:SetShadowOffset(0, 0)
        r.n = ns.Font(r, 12.5, { 1, 0.97, 0.95 }); r.n:SetPoint("TOPLEFT", 32, -5); r.n:SetWidth(W2 - 2 * X - 36); r.n:SetJustifyH("LEFT"); r.n:SetWordWrap(false)
        r.k = ns.Font(r, 10.5, { 1, 0.85, 0.29 }); r.k:SetPoint("TOPLEFT", r.n, "BOTTOMLEFT", 0, -3); r.k:SetWidth(W2 - 2 * X - 36); r.k:SetJustifyH("LEFT"); r.k:SetWordWrap(false)
        r.line = HLine(r); r.line:SetPoint("BOTTOMLEFT"); r.line:SetPoint("BOTTOMRIGHT")
        hud.rec[i] = r
    end
    -- 숙련도
    hud.bh = SkillBar(hud, W2 - 2 * X); hud.bh.l:SetText(L("약초"))
    hud.nhh = ns.Font(hud, 10, DIM); hud.nhh:SetWidth(W2 - 2 * X - 32); hud.nhh:SetJustifyH("LEFT")
    hud.bo = SkillBar(hud, W2 - 2 * X); hud.bo.l:SetText(L("채광"))
    hud.noo = ns.Font(hud, 10, DIM); hud.noo:SetWidth(W2 - 2 * X - 32); hud.noo:SetJustifyH("LEFT")
    -- 뒤처진 숙련 먼저 (B1): 「채광이 6 뒤처져요」 + [채광 먼저]
    hud.lagT = ns.Font(hud, 10.5, DIM)
    do
        local b = CreateFrame("Button", nil, hud); b:SetSize(80, 20)
        if ns.RoundPlate then b.fill, b.edge = ns.RoundPlate(b, 10, ORE, ORE) end
        b.t = ns.Font(b, 10.5, { 0.1, 0.07, 0.03 }); b.t:SetPoint("CENTER"); b.t:SetShadowOffset(0, 0)
        b:SetScript("OnClick", function()
            local d = DB(); d.lagFirst = not d.lagFirst or nil
            d.selV = (d.selV or 0) + 1
            if route.map then Start(route.map) else Refresh() end
        end)
        b:SetScript("OnEnter", function(self)
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            GameTooltip:AddLine(L("뒤처진 숙련 먼저"), 1, 1, 1)
            GameTooltip:AddLine(L("따라잡을 때까지 길을 뒤처진 쪽 자리 위주로 짜요 · 다른 쪽은 가는 길 20m 안일 때만"), 0.85, 0.85, 0.85, true)
            GameTooltip:AddLine(L("추천 지역 · 대륙 지도도 뒤처진 쪽 위주로 · 따라잡으면 저절로 둘 다"), 0.85, 0.85, 0.85, true)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        hud.lagB = b
    end
    -- 캔 것 (B안 아이콘 칸): 한 줄 6칸 · 오른쪽 위 개수 · 아래 번 돈 · 마우스 = 이름 · 2줄(12칸)까지 · 넘치면 마지막 칸 "+N"
    hud.loot = {}
    local CG = 5
    local CW = math.floor((W2 - 2 * X - CG * 5) / 6)
    hud.lootCW, hud.lootCG = CW, CG
    for i = 1, 12 do
        local r = CreateFrame("Button", nil, hud); r:SetSize(CW, 50)
        if ns.RoundRect then local o = ns.RoundRect(r, 7, { 1, 1, 1 }, "BACKGROUND", 0, 0); if o and o.SetColor then o:SetColor({ 1, 1, 1 }, 0.05) end
        else local t = r:CreateTexture(nil, "BACKGROUND"); t:SetAllPoints(); t:SetColorTexture(1, 1, 1, 0.05) end
        r.hl = r:CreateTexture(nil, "BORDER"); r.hl:SetTexture(MEDIA .. "circle"); r.hl:SetSize(44, 44); r.hl:SetPoint("CENTER", 0, 6); r.hl:SetVertexColor(1, 0.84, 0.42, 0.18); r.hl:Hide()
        r.ic = r:CreateTexture(nil, "ARTWORK"); r.ic:SetSize(28, 28); r.ic:SetPoint("TOP", 0, -6); r.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        r.q = r:CreateFontString(nil, "OVERLAY"); r.q:SetFont(ns.FONT, 10, "OUTLINE"); r.q:SetPoint("TOPRIGHT", r.ic, "TOPRIGHT", 5, 3); r.q:SetTextColor(1, 1, 1)
        r.v = ns.Font(r, 9.5, { 1, 0.84, 0.42 }); r.v:SetPoint("BOTTOM", 0, 4); r.v:SetWordWrap(false)
        r.more = ns.Font(r, 13, { 0.95, 0.7, 0.76 }); r.more:SetPoint("CENTER", 0, 0); r.more:Hide()
        r:SetScript("OnEnter", function(self)
            self.hl:Show()
            GameTooltip:SetOwner(self, "ANCHOR_TOP")
            if self.rest then
                GameTooltip:SetText(L("그 밖의 캔 것"))
                for _, e in ipairs(self.rest) do
                    local okI, nm = pcall((C_Item and C_Item.GetItemInfo) or GetItemInfo, e.id)
                    GameTooltip:AddDoubleLine((okI and nm or ("#" .. e.id)) .. "  ×" .. e.q, e.v > 0 and Money(e.v) or "", 1, 0.95, 0.93, 1, 0.84, 0.42)
                end
            elseif self.id then
                pcall(GameTooltip.SetItemByID, GameTooltip, self.id)
                GameTooltip:AddDoubleLine("×" .. (self.cnt or 0), (self.val or 0) > 0 and Money(self.val) or "", 1, 1, 1, 1, 0.84, 0.42)
            end
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function(self) self.hl:Hide(); GameTooltip:Hide() end)
        hud.loot[i] = r
    end
    hud.ltot = ns.Font(hud, 11, DIM); hud.ltot:SetJustifyH("LEFT")
    hud.ltotv = ns.Font(hud, 12, { 1, 0.84, 0.42 })
    hud.lline = HLine(hud); hud.lline:SetWidth(W2 - 2 * X)
    hud.empty = ns.Font(hud, 10.5, DIM); hud.empty:SetText(L("캐면 여기에 쌓여요"))
    hud.reset = CreateFrame("Button", nil, hud); hud.reset:SetSize(60, 16)
    hud.reset.t = ns.Font(hud.reset, 10, DIM); hud.reset.t:SetPoint("RIGHT"); hud.reset.t:SetText(L("기록 새로"))
    hud.reset:SetScript("OnClick", function() sess.n = 0; sess.items = {}; sess.order = {}; sess.start = nil; Refresh() end)
    hud:Hide()

    local slow = 0
    hud:SetScript("OnUpdate", function(self, el)
        slow = slow + el
        -- 시간 · 시간당 골드만 살짝 (전부 다시 그리면 5초마다 툭 끊겨요)
        if slow > 1 then
            slow = 0
            if sess.start then
                local sec = time() - sess.start
                self.tm:SetText(("%02d:%02d:%02d"):format(math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60))
                local total = 0
                for id, q in pairs(sess.items) do total = total + Price(id) * q end
                local mins = sec / 60
                self.ph:SetText(mins > 0.5 and Money(total / mins * 60) or "-")
            end
        end
        -- 마우스가 창 위에 있으면 시간 대신 투명도 막대
        local over = self:IsMouseOver() or self.al.drag
        if over ~= self.alShown then
            self.alShown = over
            self.al:SetShown(over and true or false); self.tm:SetShown(not over and not self.fight)
            self.fb:SetShown(not over and self.fight or false)
            if over then self:ApplyAlpha() end
        end
    end)
    hud:ApplyAlpha()
end

-- 정류장에 닿으면 다음으로 (창을 숨겨도 늘 돌아요)
do
    local adv = CreateFrame("Frame")
    local acc = 0
    adv:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        if acc < 0.15 then return end
        acc = 0
        if not route.map or #route.list == 0 or DB().goZone then return end
        local m, _, _, wx, wy = Me()
        local tgt = route.list[route.cur]
        if not (m and wx and tgt) or m ~= route.map then return end
        local me = { wx = wx, wy = wy }
        local d = Dist(me, tgt)
        local nxt = route.list[route.cur % #route.list + 1]
        local gathered = adv.gathered and GetTime() - adv.gathered < 1 and d < GATHER_YD
        adv.gathered = nil
        local reach = tgt.sweep and 25 or REACH_YD       -- 훑는 길의 꺾는 곳은 근처만 지나가도 돼요
        if gathered or d < reach or (nxt and not tgt.picked and not tgt.sweep and d > 60 and Dist(me, nxt) < d * 0.5 and Dist(me, nxt) < 80) then
            if route.oneway and route.cur >= #route.list then
                ns.Print(L("도착! 출발 → 도착 길을 다 돌았어요.")); Stop(); return
            end
            -- 닿았는데 안 캤으면 「허탕 후보」 (40초 안에 캐면 취소)
            if tgt.picked then route.pick = nil end
            if not tgt.sweep then
                if not gathered and d < REACH_YD and ns.GStatArrive then pcall(ns.GStatArrive, tgt, route.map) end
                MarkDone(tgt, route.map, not gathered)      -- 닿기만 한 자리는 ✓ 없이 (캐면 그때 ✓)
            else for _, c in ipairs(tgt.cover or {}) do MarkDone(c, route.map, true) end end
            if NearMode() then tgt.done = time(); NearRebuild()
            else route.cur = route.cur % #route.list + 1 end
            -- 길 다시 짜기와 그리기를 다른 프레임에 나눠서 (한 번에 몰리면 툭 끊겨요)
            if ns.GatherSplitRefresh then ns.GatherSplitRefresh() else Refresh() end
        end
    end)
    ns.GatherDidGather = function() adv.gathered = GetTime() end
end
-- 건너뛰기: 캐기 어려운 자리는 넘기고 다음 정류장으로
function ns.GatherSkip(quiet)
    if not route.map or #route.list == 0 then return end
    local n = route.list[route.cur]
    if route.oneway and route.cur >= #route.list then ns.Print(L("도착! 출발 → 도착 길을 다 돌았어요.")); Stop(); return end
    -- 미니맵에 보일 만큼 가까이서 넘겼으면 허탕으로 적어요 (멀리서 넘긴 건 안 적어요)
    if n and n.picked then route.pick = nil end
    if n and n.sweep then for _, c in ipairs(n.cover or {}) do MarkDone(c, route.map, true) end end
    if n and n.wx and ns.GStatMiss and not n.sweep then
        local mm, _, _, wx, wy = Me()
        -- 미니맵 안에 들어와 있던 자리를 넘겼을 때만 (노란 점이 없는 걸 보고 넘긴 것)
        local rng = ns.GatherTrackRange and ns.GatherTrackRange() or 120
        if mm == route.map and wx and Dist({ wx = wx, wy = wy }, n) < rng then pcall(ns.GStatMiss, n, route.map) end
    end
    if n and not n.sweep then MarkDone(n, route.map, true) end      -- 건너뛴 자리는 ✓ 없이
    if NearMode() then if n then n.skip = time() end; NearRebuild()
    else route.cur = route.cur % #route.list + 1 end
    local nx = route.list[route.cur]
    if quiet ~= true then ns.Print(("%s %s → %s"):format(L("넘겼어요:"), ShowName(n), ShowName(nx))) end
    Refresh()
end
_G.LeelUI_GatherSkip = function() ns.GatherSkip() end
_G.BINDING_NAME_LEELUI_GATHERSKIP = "채집 길: 이 자리 건너뛰기"

-- 추천 지역: 내 숙련도로 오를 확률이 높은 지역 (Questie 자리 · 숙련도 색)
--   주황 = 꼭 오름 (필요 숙련도 ~ +25) · 노랑 = 자주 (~ +50) · 초록 = 가끔 (~ +100) · 회색 = 안 오름
local function SkillColor(req, lv)
    if not (req and lv) or lv < req then return end
    local d = lv - req
    if d < 25 then return "or", 1 elseif d < 50 then return "ye", 0.55 elseif d < 100 then return "gr", 0.15 end
    return "gy", 0
end
local BADGE = { ["or"] = { 1, 0.54, 0.23 }, ye = { 1, 0.85, 0.29 }, gr = { 0.35, 0.77, 0.35 }, gy = { 0.47, 0.47, 0.47 } }
local recCache
-- 상대 진영 시작 지역은 빼요 (클래식 지도 번호) · 같은 대륙이면 조금 더 위로
local HOME = { Horde = { [1411] = true, [1412] = true, [1420] = true, [1421] = true },
               Alliance = { [1426] = true, [1429] = true, [1438] = true, [1439] = true, [1436] = true, [1432] = true } }
local function Continent(m)
    local i = 0
    while m and i < 6 do
        local info = C_Map.GetMapInfo(m)
        if not info then return end
        local CONT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
        if info.mapType == CONT then return m end
        m = info.parentMapID; i = i + 1
    end
end
Recommend = function()
    local sk = MySkills()
    local lag = Lag(sk)
    local key = tostring(sk.h) .. ":" .. tostring(sk.o) .. ":" .. tostring(DB().questie) .. ":" .. tostring(lag)
    if recCache and recCache.key == key then return recCache.list end
    local here = PlayerMap()
    QNodes(here or 0)                               -- Questie 자리 표 만들기
    local out = {}
    local fac = UnitFactionGroup and UnitFactionGroup("player")
    local foe = fac == "Horde" and HOME.Alliance or fac == "Alliance" and HOME.Horde or {}
    local myC = here and Continent(here)
    for m, list in pairs(qCache or {}) do
        local info = C_Map and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
        local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
        if info and info.mapType == ZONE and not foe[m] then
            local score, kinds, lagW = 0, {}, 0
            for _, n in ipairs(list) do
                local k = n.kind == "herb" and "h" or "o"
                local c, w = SkillColor(n.req, sk[k])
                if c and w > 0 then
                    if lag then w = w * (k == lag and 2 or 0.5) end    -- 뒤처진 쪽에 무게
                    if k == lag then lagW = lagW + w end
                    score = score + w
                    local e = kinds[n.name]
                    if not e then e = { name = n.name, n = 0, w = 0, c = c, cw = w }; kinds[n.name] = e end
                    e.n = e.n + 1; e.w = e.w + w
                    if w > e.cw then e.c, e.cw = c, w end
                end
            end
            if myC and Continent(m) == myC then score = score * 1.4 end
            if score > 0 then
                local kl = {}
                for _, e in pairs(kinds) do kl[#kl + 1] = e end
                table.sort(kl, function(a, b) return a.w > b.w end)
                out[#out + 1] = { map = m, name = info.name, score = score, kinds = kl, lag = lag and lagW / score >= 0.6 and lag or nil }
            end
        end
    end
    table.sort(out, function(a, b) return a.score > b.score end)
    recCache = { key = key, list = out }
    return out
end
-- 추천 지역으로 출발: 그 지역 (오르는 자리 가운데) 에 길잡이 핀 · 도착하면 저절로 그 지역 길
function ns.GatherGoZone(m)
    local sk = MySkills()
    local sx, sy, c = 0, 0, 0
    for _, n in ipairs(qCache and qCache[m] or {}) do
        local k = n.kind == "herb" and "h" or "o"
        local col, w = SkillColor(n.req, sk[k])
        if col and w >= 0.55 then sx, sy, c = sx + n.x, sy + n.y, c + 1 end
    end
    if c == 0 then for _, n in ipairs(qCache and qCache[m] or {}) do sx, sy, c = sx + n.x, sy + n.y, c + 1 end end
    if c == 0 then return end
    if m == PlayerMap() then DB().goZone = nil; Start(m); return end
    DB().goZone = m
    if ns.GatherBeaconClear then ns.GatherBeaconClear() end
    if C_Map.SetUserWaypoint and UiMapPoint then
        pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(m, sx / c, sy / c))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true) end
    end
    local info = C_Map.GetMapInfo and C_Map.GetMapInfo(m)
    ns.Print(("%s %s · %s"):format(L("추천 지역으로 길잡이를 꽂았어요:"), info and info.name or "?", L("도착하면 그 지역 채집 길이 저절로 시작돼요.")))
    Refresh()
end

local function PaintHud()
    if not hud then MakeHud() end
    local active = route.map and #route.list > 0
    if not On() or DB().hud == false or sess.hidden or not (active or sess.n > 0) then hud:Hide() return end
    local X = 16
    local mini = DB().hudMini
    local mins = sess.start and (time() - sess.start) / 60 or nil
    local function HMS(sec) sec = math.floor(sec or 0); return ("%02d:%02d:%02d"):format(math.floor(sec / 3600), math.floor(sec / 60) % 60, sec % 60) end
    hud.title:SetText(L("르엘 채집"))
    hud.tm:SetText(sess.start and HMS(time() - sess.start) or "")
    hud.mn.t:SetText(mini and "+" or "–")
    -- 큰 숫자
    local total = 0
    for id, q in pairs(sess.items) do total = total + Price(id) * q end
    hud.g:SetText(Money(total))
    hud.n:SetText(sess.n)
    hud.ph:SetText(mins and mins > 0.5 and Money(total / mins * 60) or "-")
    local y = -98
    local function Place(o, x, yy) o:ClearAllPoints(); o:SetPoint("TOPLEFT", hud, "TOPLEFT", x, yy) end
    local near = true
    -- 길 머리
    local N = #route.list
    local len = LoopLen(route.list)
    if near then
        if active and route.sweep then
            local left = 0
            for _, c in ipairs(route.cand or {}) do if not c.seenT then left = left + 1 end end
            hud.s1:SetText(("%s · %s %d%s"):format(L("훑는 길"), L("볼 자리"), left, L("곳")))
        else
            hud.s1:SetText(active and ("%s · %s %d%s"):format(L("가까운 곳부터"), L("남은"), N, L("곳")) or L("가까운 곳부터"))
        end
        hud.s1r:SetText("")
    else
        hud.s1:SetText(active and ("%s · %s %d/%d"):format(L("길"), L("정류장"), route.cur, N) or L("길"))
        hud.s1r:SetText(active and ("%s %d%s"):format(L("한 바퀴"), math.max(1, math.floor(len / SPEED / 60 + 0.5)), L("분")) or "")
    end
    Place(hud.s1, X, y)
    hud.s1r:ClearAllPoints(); hud.s1r:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -X, y)
    y = y - 17
    Place(hud.pg, X, y); hud.pg:SetShown(active and not near and true or false); hud.pgf:SetShown(active and not near and true or false)
    if active then hud.pgf:SetWidth(math.max(1, (W2 - 2 * X) * route.cur / math.max(1, N))) end
    y = y - 8
    -- 공대 모집 줄 (Q1): 공대에 있을 때만 · 「공대 18/40」 + 역할 + 막대 · 숫자를 누르면 목표 인원 (10 · 20 · 25 · 40)
    if IsInRaid and IsInRaid() then
        if not hud.rd then
            local rd = CreateFrame("Button", nil, hud); rd:SetSize(W2 - 2 * X, 24)
            rd.t = ns.Font(rd, 12, { 1, 0.93, 0.95 }); rd.t:SetPoint("TOPLEFT", 0, 0)
            rd.r = ns.Font(rd, 10, DIM); rd.r:SetPoint("TOPRIGHT", 0, -1)
            rd.bg = rd:CreateTexture(nil, "ARTWORK"); rd.bg:SetColorTexture(0.23, 0.18, 0.17, 1)
            rd.bg:SetPoint("TOPLEFT", 0, -16); rd.bg:SetPoint("TOPRIGHT", 0, -16); rd.bg:SetHeight(5)
            rd.f = rd:CreateTexture(nil, "OVERLAY"); rd.f:SetColorTexture(1, 0.62, 0.72, 1)
            rd.f:SetPoint("TOPLEFT", rd.bg, "TOPLEFT"); rd.f:SetHeight(5)
            rd:SetScript("OnClick", function()
                local d = DB(); local G = { 10, 20, 25, 40 }; local cur = d.raidGoal or 40; local nx = G[1]
                for i, v in ipairs(G) do if v == cur then nx = G[i % #G + 1] end end
                d.raidGoal = nx; Refresh()
            end)
            rd:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_LEFT")
                GameTooltip:AddLine(L("공대 모집"), 1, 1, 1)
                GameTooltip:AddLine(L("누르면 목표 인원이 바뀌어요 (10 · 20 · 25 · 40) · 다 차면 알림 + 소리"), 0.85, 0.85, 0.85, true)
                GameTooltip:Show()
            end)
            rd:SetScript("OnLeave", function() GameTooltip:Hide() end)
            hud.rd = rd
        end
        local n = GetNumGroupMembers() or 0
        local goal = DB().raidGoal or 40
        local tk, hl, dp = 0, 0, 0
        for i = 1, n do
            local okR, role = pcall(UnitGroupRolesAssigned, "raid" .. i)
            if okR and role == "TANK" then tk = tk + 1 elseif okR and role == "HEALER" then hl = hl + 1 elseif okR and role == "DAMAGER" then dp = dp + 1 end
        end
        local full = n >= goal
        hud.rd.t:SetText(L("공대") .. " " .. (full and "|cff8fe08f" or "|cffffffff") .. n .. "|r|cff8a7a74/" .. goal .. "|r" .. (full and ("  |cff8fe08f" .. L("다 찼어요") .. "|r") or ""))
        hud.rd.r:SetText((tk + hl + dp > 0) and (("%s %d · %s %d · %s %d"):format(L("탱"), tk, L("힐"), hl, L("딜"), dp)) or "")
        hud.rd.f:SetWidth(math.max(1, (W2 - 2 * X) * math.min(1, n / goal)))
        if full then hud.rd.f:SetColorTexture(0.56, 0.88, 0.56, 1) else hud.rd.f:SetColorTexture(1, 0.62, 0.72, 1) end
        Place(hud.rd, X, y); hud.rd:Show()
        y = y - 26
    elseif hud.rd then hud.rd:Hide() end
    local showFull = not mini
    for _, o in ipairs({ hud.mh, hud.mo, hud.mk, hud.mr, hud.ms }) do o:SetShown(mini and true or false) end
    hud.s1:SetShown(not mini); hud.s1r:SetShown(not mini)
    if mini then
        y = y + 25   -- 「가까운 곳부터 · 남은」 줄 자리를 숙련도 줄이
        local sk = MySkills()
        local half = math.floor((W2 - 2 * X - 12) / 2)
        Place(hud.mh, X, y); hud.mh:Set(sk.h, sk.hm, HERB)
        Place(hud.mo, X + half + 12, y); hud.mo:Set(sk.o, sk.om, ORE)
        y = y - 20
        local PW = hud.mPW
        Place(hud.mk, X, y); Place(hud.mr, X + PW + 6, y); Place(hud.ms, X + 2 * (PW + 6), y)
        y = y - 30
    end
    hud.lv:SetShown(showFull)
    for _, o in ipairs({ hud.rk, hud.rr, hud.rs, hud.go, hud.s2, hud.s3, hud.s4b, hud.s4r, hud.bh, hud.bo, hud.nhh, hud.noo, hud.empty, hud.reset }) do o:SetShown(showFull) end
    if not showFull then hud.lagT:Hide(); hud.lagB:Hide() end
    if not showFull then hud.lline:Hide(); hud.ltot:Hide(); hud.ltotv:Hide() end
    for _, p in ipairs(hud.pills) do if not showFull then p:Hide() end end
    for _, r in ipairs(hud.rec) do if not showFull then r:Hide() end end
    for _, r in ipairs(hud.loot) do if not showFull then r:Hide() end end
    if showFull then
        -- 캘 것 알약 (줄 바꿈)
        local m = route.map or PlayerMap()
        hud.map = m
        local names, seen = ZoneNames(m)
        local sel = (m and DB().sel[m]) or {}
        Place(hud.lv, X, y - 2); hud.lv:Paint(); y = y - 28
        local lvOn, skL = LvMode(), MySkills()
        local LVC = { ["or"] = { { 1, 0.54, 0.23 }, "꼭" }, ye = { { 1, 0.85, 0.29 }, "자주" }, gr = { { 0.35, 0.77, 0.35 }, "가끔" }, gy = { { 0.47, 0.47, 0.47 }, "안 오름" } }
        local px, py = X, y - 4
        for i, p in ipairs(hud.pills) do
            local nm = names[i]
            p.name = nm
            local lc
            if nm and lvOn then lc = LVC[LvColor(ReqOf(nm), skL[seen[nm] == "ore" and "o" or "h"]) or ""] end
            if nm then
                p.t:SetText(lc and (nm .. "  |cff8a7a74" .. L(lc[2]) .. "|r") or nm)
                local w = math.floor((p.t:GetStringWidth() or 40) + 30)
                p:SetWidth(w)
                if px + w > W2 - X then px = X; py = py - 24 end
                p:ClearAllPoints(); p:SetPoint("TOPLEFT", hud, "TOPLEFT", px, py)
                px = px + w + 6
                local on = sel[nm] ~= false and not (lc and lc[2] == "안 오름")
                local k = lc and lc[1] or (seen[nm] == "ore" and ORE or HERB)
                p.dot:SetVertexColor(k[1], k[2], k[3], on and 1 or 0.3)
                p.t:SetTextColor(on and 0.92 or 0.5, on and 0.87 or 0.45, on and 0.85 or 0.43)
                p:Show()
            else p:Hide() end
        end
        y = (#names > 0 and py - 28 or y - 4)
        -- 동그란 아이콘 단추 세 개 (길이 있을 때) · 길이 없으면 넓은 「출발」 하나
        hud.sk:Hide(); hud.re:Hide()
        local CW3 = (W2 - 2 * X) / 3
        for j, b in ipairs({ hud.rk, hud.rr, hud.rs }) do
            b:ClearAllPoints(); b:SetPoint("TOP", hud, "TOPLEFT", X + CW3 * (j - 0.5), y)
            b:SetShown(active and true or false)
        end
        if active then
            hud.go:Hide()
            y = y - 60
        else
            hud.go:ClearAllPoints(); hud.go:SetPoint("TOPLEFT", hud, "TOPLEFT", X, y); hud.go:SetWidth(W2 - 2 * X)
            hud.go.ic:SetShown(false); hud.go.t:ClearAllPoints(); hud.go.t:SetPoint("CENTER", 0, 0); hud.go.t:SetText(L("출발"))
            hud.tone(hud.go, true); hud.go:Show()
            y = y - 38
        end
        -- 숙련도
        local sk = MySkills()
        hud.s2:SetText(L("숙련도")); Place(hud.s2, X, y); y = y - 18
        Place(hud.bh, X, y); hud.bh:Set(sk.h, sk.hm, HERB); y = y - 14
        local hn, hr = NextUp("h", sk.h)
        hud.nhh:SetText(sk.h and (hn and (L("다음 · ") .. hn .. " " .. hr) or L("다 캘 수 있어요")) or L("약초 채집을 안 배웠어요"))
        Place(hud.nhh, X + 32, y); y = y - 20
        Place(hud.bo, X, y); hud.bo:Set(sk.o, sk.om, ORE); y = y - 14
        local on2, orq = NextUp("o", sk.o)
        hud.noo:SetText(sk.o and (on2 and (L("다음 · ") .. on2 .. " " .. orq) or L("다 캘 수 있어요")) or L("채광을 안 배웠어요"))
        Place(hud.noo, X + 32, y); y = y - 22
        local lk, gap = LagRaw(sk)
        if lk then
            local on = DB().lagFirst
            local c = lk == "o" and ORE or HERB
            local nm = lk == "o" and L("채광") or L("약초")
            hud.lagT:SetText(nm .. L("이 ") .. "|cffff9a5a" .. gap .. "|r" .. L(" 뒤처져요")); Place(hud.lagT, X, y - 3)
            local b = hud.lagB
            b.t:SetText(on and (nm .. L(" 먼저 켬")) or (nm .. L(" 먼저")))
            b:SetWidth(b.t:GetStringWidth() + 20)
            -- 꺼짐 = 어두운 속 + 금테 · 켬 = 꽉 찬 금빛 (테두리 판이 속 판 뒤에 깔려 있어서 속을 따로 칠해요)
            if b.fill then b.fill:SetColor(on and c or { 0.16, 0.12, 0.08 }, 1); b.edge:SetColor(c, 1) end
            b.t:SetTextColor(on and 0.1 or c[1], on and 0.07 or c[2], on and 0.03 or c[3])
            b:ClearAllPoints(); b:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -X, y)
            hud.lagT:Show(); b:Show()
            y = y - 28
        else
            hud.lagT:Hide(); hud.lagB:Hide()
            y = y - 4
        end
        -- 추천 지역
        local recs = Recommend()
        local here = PlayerMap()
        local fold = DB().recFold
        hud.s4:SetText(L("추천 지역")); Place(hud.s4b, X, y + 2)
        hud.s4c:SetRotation(fold and 0 or -math.pi / 2)
        hud.s4r:SetText(fold and (recs[1] and ("1위 · " .. recs[1].name) or "") or L("오를 확률 높은 순"))
        hud.s4r:ClearAllPoints(); hud.s4r:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -X, y)
        y = y - 18
        if fold then recs = {} end
        local HEX = { ["or"] = "ff9a4a", ye = "ffd84a", gr = "7ed07e", gy = "8a8a8a" }
        local shown = 0
        for _, r in ipairs(hud.rec) do if recs[_] then shown = _ end end
        for i, r in ipairs(hud.rec) do
            local e = recs[i]
            if e then
                local nm = e.name
                local okL, lo, hi = false, nil, nil
                if C_Map.GetMapLevels then okL, lo, hi = pcall(C_Map.GetMapLevels, e.map) end
                if okL and lo and hi and lo > 0 then nm = nm .. "  |cff8a7570" .. lo .. "-" .. hi .. "|r" end
                if e.map == here then nm = nm .. "  |cff8a7570· " .. L("여기") .. "|r" end
                if e.lag then nm = nm .. "  |cfff0c86a" .. (e.lag == "o" and L("채광 위주") or L("약초 위주")) .. "|r" end
                r.n:SetText(nm)
                local parts = {}
                for j = 1, math.min(3, #e.kinds) do local k = e.kinds[j]; parts[#parts + 1] = "|cff" .. (HEX[k.c] or "ffd84a") .. k.name .. "|r" end
                r.k:SetText(table.concat(parts, "  |cff6a5a56·|r  "))
                if i == 1 then r.rk:SetVertexColor(1, 0.83, 0.42, 1); r.rkt:SetTextColor(0.23, 0.15, 0.02)
                else r.rk:SetVertexColor(0.165, 0.125, 0.115, 1); r.rkt:SetTextColor(0.66, 0.57, 0.56) end
                r.rkt:SetText(i)
                r.line:SetShown(i < shown)
                Place(r, X, y); y = y - 42
                r:Show()
            else r:Hide() end
        end
        if #recs == 0 then y = y - 2 end
        y = y - 6
        -- 캔 것
        hud.s3:SetText(L("캔 것")); Place(hud.s3, X, y)
        hud.reset:ClearAllPoints(); hud.reset:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -X, y + 1)
        y = y - 18
        local list = {}
        for _, id in ipairs(sess.order) do list[#list + 1] = { id = id, q = sess.items[id], v = Price(id) * sess.items[id] } end
        table.sort(list, function(a, b) return a.v > b.v end)
        local gi = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local CW, CG = hud.lootCW, hud.lootCG
        local over = #list > 12
        local cnt, tot = 0, 0
        for _, e in ipairs(list) do cnt = cnt + e.q; tot = tot + e.v end
        for i, r in ipairs(hud.loot) do
            local e = list[i]
            r.rest = nil
            if e then
                local col, row = (i - 1) % 6, math.floor((i - 1) / 6)
                if over and i == 12 then
                    r.rest = {}
                    local rv = 0
                    for j = 12, #list do r.rest[#r.rest + 1] = list[j]; rv = rv + list[j].v end
                    r.ic:Hide(); r.q:SetText(""); r.more:SetText("+" .. (#list - 11)); r.more:Show()
                    r.v:SetText(rv > 0 and Money(rv) or ""); r.id = nil
                else
                    local okI, _, _, _, _, _, _, _, _, _, tex = pcall(gi, e.id)
                    r.ic:SetTexture(okI and tex or 134400); r.ic:Show(); r.more:Hide()
                    r.q:SetText(e.q > 1 and e.q or ""); r.v:SetText(e.v > 0 and Money(e.v) or "")
                    r.id, r.cnt, r.val = e.id, e.q, e.v
                end
                Place(r, X + col * (CW + CG), y - row * (50 + CG))
                r:Show()
            else r:Hide() end
        end
        local rows = math.min(2, math.ceil(#list / 6))
        y = y - rows * (50 + CG)
        hud.lline:SetShown(#list > 0); hud.ltot:SetShown(#list > 0); hud.ltotv:SetShown(#list > 0)
        if #list > 0 then
            y = y - 2
            Place(hud.lline, X, y); y = y - 6
            hud.ltot:SetText(("%d%s · %d%s"):format(#list, L("종"), cnt, L("개")))
            Place(hud.ltot, X, y)
            hud.ltotv:SetText(tot > 0 and Money(tot) or ""); hud.ltotv:ClearAllPoints(); hud.ltotv:SetPoint("TOPRIGHT", hud, "TOPRIGHT", -X, y)
            y = y - 16
        end
        hud.empty:SetShown(#list == 0)
        if #list == 0 then Place(hud.empty, X, y - 2); y = y - 18 end
        y = y - 8
    else
        y = y - 4
    end
    hud:SetHeight(-y + 4)
    hud:Show()
end

----------------------------------------------------------------------
-- 미니맵 점: 길 정류장 (번호)
----------------------------------------------------------------------
local mm = { dots = {}, lines = {} }
local MM_OUT = { 466 + 2 / 3, 400, 333 + 1 / 3, 266 + 2 / 3, 200, 133 + 1 / 3 }
local MM_IN = { 300, 240, 180, 120, 80, 50 }
local function MMDot(i)
    local d = mm.dots[i]
    if d then return d end
    d = CreateFrame("Frame", nil, Minimap); d:SetSize(12, 12); d:SetFrameLevel(Minimap:GetFrameLevel() + 8)
    d.ring = d:CreateTexture(nil, "ARTWORK", nil, 0); d.ring:SetTexture(MEDIA .. "circle"); d.ring:SetAllPoints()
    d.dot = d:CreateTexture(nil, "ARTWORK", nil, 1); d.dot:SetTexture(MEDIA .. "circle"); d.dot:SetPoint("TOPLEFT", 1.5, -1.5); d.dot:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    d.n = d:CreateFontString(nil, "OVERLAY"); d.n:SetFont(ns.FONT, 7, "OUTLINE"); d.n:SetPoint("CENTER", 0, 0); d.n:SetTextColor(0.1, 0.07, 0.03)
    d.shape = d:CreateTexture(nil, "ARTWORK", nil, 2); d.shape:SetAllPoints()
    -- 지금 갈 곳 (4안 숨쉬는 고리): 가운데 점 + 옅은 고리 + 퍼지는 고리
    d.pr = d:CreateTexture(nil, "ARTWORK", nil, 3); d.pr:SetTexture(MEDIA .. "ring_thin"); d.pr:SetSize(22, 22); d.pr:SetPoint("CENTER")
    d.pp = d:CreateTexture(nil, "ARTWORK", nil, 4); d.pp:SetTexture(MEDIA .. "ring_thin"); d.pp:SetSize(30, 30); d.pp:SetPoint("CENTER")
    local ag = d.pp:CreateAnimationGroup(); ag:SetLooping("REPEAT")
    local sc = ag:CreateAnimation("Scale"); sc:SetScaleFrom(0.3, 0.3); sc:SetScaleTo(1, 1); sc:SetDuration(1.4); sc:SetSmoothing("OUT")
    local al = ag:CreateAnimation("Alpha"); al:SetFromAlpha(1); al:SetToAlpha(0); al:SetDuration(1.4)
    d.ppA = ag
    d.ce = d:CreateTexture(nil, "ARTWORK", nil, 5); d.ce:SetTexture(MEDIA .. "circle"); d.ce:SetSize(10, 10); d.ce:SetPoint("CENTER"); d.ce:SetVertexColor(0.12, 0.08, 0.03, 1)
    d.cc = d:CreateTexture(nil, "ARTWORK", nil, 6); d.cc:SetTexture(MEDIA .. "circle"); d.cc:SetSize(7.5, 7.5); d.cc:SetPoint("CENTER")
    function d:Pulse(on, c)
        -- 가운데 점은 그리지 않아요: 게임이 찍는 노란 점 (추적) 이 고리 안에 그대로 보여야 해요
        self.pr:SetShown(on); self.pp:SetShown(on); self.ce:Hide(); self.cc:Hide()
        if on then
            self.pr:SetVertexColor(c[1], c[2], c[3], 0.55); self.pp:SetVertexColor(c[1], c[2], c[3], 1); self.cc:SetVertexColor(c[1], c[2], c[3], 1)
            if not self.ppA:IsPlaying() then self.ppA:Play() end
        else self.ppA:Stop() end
    end
    d:Pulse(false)
    -- 고리 누르기 = 그 자리로 안내 (마우스를 올리는 건 그대로 통과: 게임의 노란 점 풍선말이 보여야 해요)
    d:SetScript("OnMouseUp", function(self, btn)
        if btn == "LeftButton" and self.node and ns.GatherPick then ns.GatherPick(self.node) end
    end)
    d:EnableMouse(false)
    function d:Clickable(node)
        self.node = node
        local on = node ~= nil
        if self.clk ~= on then
            self.clk = on
            self:EnableMouse(on)
            if on and self.SetMouseMotionEnabled then pcall(self.SetMouseMotionEnabled, self, false) end
        end
    end
    mm.dots[i] = d
    return d
end
local function MMHideAll() for _, d in ipairs(mm.dots) do d:Hide() end; for _, l in ipairs(mm.lines) do l:Hide() end end
local mmF = CreateFrame("Frame")
local mmAcc = 0
mmF:SetScript("OnUpdate", function(_, el)
    mmAcc = mmAcc + el
    if mmAcc < 0.1 then return end
    mmAcc = 0
    if not (Minimap and route.map and #route.list > 0 and On() and DB().mmDots ~= false) then MMHideAll() return end
    local m, _, _, wx, wy = Me()
    if m ~= route.map or not wx then MMHideAll() return end
    local zoom = (Minimap:GetZoom() or 0) + 1
    local indoor = IsIndoors and IsIndoors()
    local diam = (indoor and MM_IN or MM_OUT)[zoom] or 466
    local rad = diam / 2
    local px = Minimap:GetWidth() / 2
    local rot = GetCVar and GetCVar("rotateMinimap") == "1"
    local f = 0
    if rot then local okF, ff = pcall(GetPlayerFacing); if okF and ff and not Secret(ff) then f = ff end end
    if not mm.lf then mm.lf = CreateFrame("Frame", nil, Minimap); mm.lf:SetAllPoints(Minimap); mm.lf:SetFrameLevel(Minimap:GetFrameLevel() + 7) end
    -- 정류장 자리 (미니맵 가운데 기준 픽셀)
    local pos = {}
    local c, sn = math.cos(-f), math.sin(-f)
    for i, n in ipairs(route.list) do
        -- 세계 좌표 차이 → 미니맵 (위 = 북쪽): 세계 x = 북쪽 · 세계 y = 서쪽
        local sx, sy = -(n.wy - wy), n.wx - wx
        if rot then sx, sy = sx * c - sy * sn, sx * sn + sy * c end
        pos[i] = { sx / rad * px, sy / rad * px }
    end
    -- 길 선: 동그란 미니맵 안쪽만 (원 밖으로 나가는 부분은 잘라요)
    local R = px * 0.95
    local N = #route.list
    local nl = 0
    local function Clip(ax, ay, bx, by)
        local dx, dy = bx - ax, by - ay
        local A = dx * dx + dy * dy
        if A < 1 then return end
        local B = 2 * (ax * dx + ay * dy)
        local Cc = ax * ax + ay * ay - R * R
        local disc = B * B - 4 * A * Cc
        if disc <= 0 then return end
        local sq = math.sqrt(disc)
        local t0, t1 = (-B - sq) / (2 * A), (-B + sq) / (2 * A)
        t0, t1 = math.max(0, t0), math.min(1, t1)
        if t0 >= t1 then return end
        return ax + dx * t0, ay + dy * t0, ax + dx * t1, ay + dy * t1
    end
    if N > 1 then
        for i = 1, N do
            local a1, b1 = pos[i], pos[i % N + 1]
            local x0, y0, x1, y1 = Clip(a1[1], a1[2], b1[1], b1[2])
            if x0 then
                nl = nl + 1
                local l = mm.lines[nl]
                if not l then l = mm.lf:CreateLine(nil, "ARTWORK"); mm.lines[nl] = l end
                local behind = i < route.cur
                local far = (i - route.cur) >= 15
                if behind then l:SetColorTexture(1, 1, 1, 0.3); l:SetThickness(1.5)
                elseif far then l:SetColorTexture(PINK[1], PINK[2], PINK[3], 0.3); l:SetThickness(1.5)
                else l:SetColorTexture(PINK[1], PINK[2], PINK[3], 0.95); l:SetThickness(2.5) end
                -- 선은 고리 바깥에서 멈춰요 (고리 안 = 게임의 노란 점 자리 · 선이 점을 가로지르지 않게)
                local ldx, ldy = x1 - x0, y1 - y0
                local ll = math.sqrt(ldx * ldx + ldy * ldy)
                if ll > 24 then
                    local ux, uy = ldx / ll, ldy / ll
                    x0, y0, x1, y1 = x0 + ux * 10, y0 + uy * 10, x1 - ux * 10, y1 - uy * 10
                    l:SetStartPoint("CENTER", Minimap, x0, y0); l:SetEndPoint("CENTER", Minimap, x1, y1)
                    l:Show()
                else l:Hide() end
            end
        end
    end
    for i = nl + 1, #mm.lines do mm.lines[i]:Hide() end
    for i, n in ipairs(route.list) do
        local d = MMDot(i)
        local sx, sy = pos[i][1], pos[i][2]
        local dist = math.sqrt(sx * sx + sy * sy)
        if dist < px * 0.94 then
            d:ClearAllPoints(); d:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
            local k = (n.sweep and PINK) or (n.kind == "ore" and ORE or HERB)
            local isCur = i == route.cur
            d.n:SetText("")
            d:Clickable(nil)
            if n.sweep then
                -- 훑는 길의 꺾는 곳: 분홍 작은 점 (지금 갈 곳은 분홍 숨쉬는 고리)
                d:Pulse(isCur, PINK)
                d.ring:Hide(); d.dot:Hide()
                d.shape:SetShown(not isCur)
                d.shape:SetTexture(MEDIA .. "circle"); d.shape:SetVertexColor(PINK[1], PINK[2], PINK[3], 0.9)
                d:SetSize(isCur and 30 or 5, isCur and 30 or 5); d:SetFrameLevel(Minimap:GetFrameLevel() + 8)
            else
            d:Pulse(isCur, k)
            if isCur then
                d.shape:Hide(); d.ring:Hide(); d.dot:Hide()
                d:SetSize(30, 30); d:SetFrameLevel(Minimap:GetFrameLevel() + 10)
            elseif i < route.cur then
                -- 지나온 정류장: 속이 빈 작은 회색 고리 (게임의 노란 점을 가리지 않게)
                d.ring:Hide(); d.dot:Hide(); d.shape:Show()
                d.shape:SetTexture(MEDIA .. "ring_thin"); d.shape:SetVertexColor(0.6, 0.6, 0.6, 0.5)
                d:SetSize(12, 12); d:SetFrameLevel(Minimap:GetFrameLevel() + 8)
            else
                -- 빈 고리로 (속이 찬 그림이면 게임의 노란 점을 가려요)
                d.ring:Hide(); d.dot:Hide(); d.shape:Show()
                d.shape:SetTexture(MEDIA .. "ring_thin")
                -- 지금 추적이 꺼진 종류는 흐리게 (노란 점이 안 뜨는 쪽이에요)
                local off = ns.gatherTrackKind and ns.gatherTrackKind ~= n.kind
                d.shape:SetVertexColor(k[1], k[2], k[3], (off and 0.35) or (Fresh(n) == 0 and 0.5) or 1)
                d:SetSize(16, 16); d:SetFrameLevel(Minimap:GetFrameLevel() + 9)
            end
            end
            d:Show()
        else d:Hide() end
    end
    -- 훑는 길: 아직 안 본 후보 자리 = 빈 고리 (누르면 그 자리로) · 지금 추적이 꺼진 종류는 흐리게
    local j = #route.list
    if route.sweep and route.cand then
        for _, n in ipairs(route.cand) do
            if n.wx and not n.seenT then
                local sx, sy = -(n.wy - wy), n.wx - wx
                if rot then sx, sy = sx * c - sy * sn, sx * sn + sy * c end
                sx, sy = sx / rad * px, sy / rad * px
                if math.sqrt(sx * sx + sy * sy) < px * 0.94 then
                    j = j + 1
                    local d = MMDot(j)
                    d:Pulse(false); d.n:SetText(""); d.ring:Hide(); d.dot:Hide(); d.shape:Show()
                    local k = (n.sweep and PINK) or (n.kind == "ore" and ORE or HERB)
                    local off = ns.gatherTrackKind and ns.gatherTrackKind ~= n.kind
                    d.shape:SetTexture(MEDIA .. "ring_thin"); d.shape:SetVertexColor(k[1], k[2], k[3], off and 0.35 or 1)
                    d:SetSize(16, 16); d:SetFrameLevel(Minimap:GetFrameLevel() + 9)
                    d:ClearAllPoints(); d:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
                    d:Clickable(n)
                    d:Show()
                end
            end
        end
    end
    -- 지나온 곳 · 방금 캔 곳 (10분): 길에서 빠져도 회색 점으로 보여줘요
    for _, sp in ipairs(Spots()) do
        if sp.m == route.map and sp.wx then
            -- 먼저 미니맵 안에 들어오는지 (대부분은 밖이라 여기서 끝나요) → 그다음에만 길 정류장과 겹치는지
            local sx, sy = -(sp.wy - wy), sp.wx - wx
            local inR = sx * sx + sy * sy < rad * rad
            local near = not inR
            if inR then
                for _, n in ipairs(route.list) do if n.kind == sp.kind and n.wx and Dist(n, sp) < 25 then near = true; break end end
            end
            if not near then
                if rot then sx, sy = sx * c - sy * sn, sx * sn + sy * c end
                sx, sy = sx / rad * px, sy / rad * px
                if math.sqrt(sx * sx + sy * sy) < px * 0.94 then
                    j = j + 1
                    local d = MMDot(j)
                    d:Pulse(false); d.n:SetText("")
                    -- 속이 빈 고리로: 넘긴 자리에 채집물이 떠 있으면 노란 점이 그대로 보여야 해요
                    d.ring:Hide(); d.dot:Hide(); d.shape:Show()
                    local k = sp.kind == "ore" and ORE or HERB
                    d.shape:SetTexture(MEDIA .. "ring_thin"); d.shape:SetVertexColor(k[1], k[2], k[3], 0.4)
                    d:SetSize(14, 14); d:SetFrameLevel(Minimap:GetFrameLevel() + 8)
                    d:Clickable(sp)      -- 본 자리도 누르면 갈 수 있어요 (노란 점이 떠 있을 때)
                    d:ClearAllPoints(); d:SetPoint("CENTER", Minimap, "CENTER", sx, sy)
                    d:Show()
                end
            end
        end
    end
    for i = j + 1, #mm.dots do mm.dots[i]:Hide() end
end)

----------------------------------------------------------------------
-- 투명 레이더 (A안): 캐릭터 둘레 크게 · 마우스 통과 · 길을 따라갈 때 저절로
--   위 = 내가 보는 쪽 · 정류장 (잎 / 보석) · 길 선 (앞 3구간 진하게) · 지금 갈 곳 흰 고리 + 이름 · 거리
--   전투 중엔 숨겨요 (허브에서 바꾸기)
----------------------------------------------------------------------
local rd
local RD_Y = 0.72          -- 원근 느낌으로 세로를 눌러요
local function RadarDot(i)
    local d = rd.dots[i]
    if d then return d end
    d = CreateFrame("Frame", nil, rd); d:SetSize(14, 14)
    d.shape = d:CreateTexture(nil, "ARTWORK", nil, 1); d.shape:SetAllPoints()
    rd.dots[i] = d
    return d
end
local function MakeRadar()
    rd = CreateFrame("Frame", "LeelUI_GatherRadar", UIParent)
    rd:SetSize(10, 10); rd:SetPoint("CENTER", UIParent, "CENTER", 0, -30)
    rd:SetFrameStrata("BACKGROUND"); rd:SetFrameLevel(5)
    rd:EnableMouse(false)
    rd.dots, rd.lines = {}, {}
    rd.cur = rd:CreateTexture(nil, "OVERLAY", nil, 2); rd.cur:SetTexture(MEDIA .. "ring_thin"); rd.cur:SetSize(34, 34); rd.cur:SetVertexColor(1, 1, 1, 1)
    rd.curG = rd:CreateTexture(nil, "OVERLAY", nil, 1); rd.curG:SetTexture(MEDIA .. "circle"); rd.curG:SetBlendMode("ADD"); rd.curG:SetSize(40, 40); rd.curG:SetVertexColor(1, 1, 1, 0.25)
    rd.lab = rd:CreateFontString(nil, "OVERLAY"); rd.lab:SetFont(ns.FONT, 13, "OUTLINE"); rd.lab:SetShadowOffset(1, -1)
    rd:Hide()
    local acc = 0
    rd:SetScript("OnUpdate", function(self, el)
        acc = acc + el
        if acc < 0.05 then return end
        acc = 0
        local R = tonumber(DB().radarR) or 380              -- 화면 반지름 (가로) · 테두리 원 없이 넓게
        -- 화면을 비웠을 땐 레이더를 더 크게 (넓어진 화면을 써요) · 아이콘 크기 따로
        local cl = ns.GatherCleanOn and ns.GatherCleanOn()
        if cl then R = R * 1.3 end
        local IS = (tonumber(DB().radarIcon) or 1) * (cl and 1.25 or 1)
        local RANGE = tonumber(DB().radarYd) or 320         -- 반지름이 몇 미터
        local m, _, _, wx, wy = Me()
        if not (m and wx) or m ~= route.map then
            for _, d in ipairs(self.dots) do d:Hide() end
            for _, l in ipairs(self.lines) do l:Hide() end
            self.cur:Hide(); self.curG:Hide(); self.lab:Hide(); if self.curS then self.curS:Hide() end
            return
        end
        local okF, f = pcall(GetPlayerFacing)
        if not (okF and f) or Secret(f) then f = 0 end
        local c, sn = math.cos(-f), math.sin(-f)
        -- 정류장 → 단위 원 자리 (1 = 레이더 가장자리)
        local P = {}
        for i, n in ipairs(route.list) do
            local sx, sy = -(n.wy - wy), n.wx - wx
            sx, sy = sx * c - sy * sn, sx * sn + sy * c
            P[i] = { sx / RANGE, sy / RANGE }
        end
        local function S(u, v) return u * R, v * R * RD_Y end
        -- 선 (5안): 정류장 사이를 곡선으로 · 가는 밝은 심 + 넓은 은은한 빛 · 멀수록 흐리게 (레이더 안쪽만)
        local N = #route.list
        local nl = 0
        local pts = {}
        for k = 0, math.min(N, 12) - 1 do
            local i = (route.cur - 1 + k) % N + 1
            local u, v = P[i][1], P[i][2]
            local len = math.sqrt(u * u + v * v)
            if len > 0.97 then
                if #pts > 0 then                        -- 테두리에서 자르기
                    local pu, pv = pts[#pts][1], pts[#pts][2]
                    local lo, hi = 0, 1
                    for _ = 1, 12 do
                        local mid = (lo + hi) / 2
                        local mu, mv = pu + (u - pu) * mid, pv + (v - pv) * mid
                        if mu * mu + mv * mv > 0.94 then hi = mid else lo = mid end
                    end
                    pts[#pts + 1] = { pu + (u - pu) * lo, pv + (v - pv) * lo }
                end
                break
            end
            pts[#pts + 1] = { u, v }
        end
        if N > 1 and #pts >= 2 then
            -- Catmull-Rom 곡선으로 촘촘히
            local sm = {}
            for i = 1, #pts - 1 do
                local p0, p1, p2, p3 = pts[i - 1] or pts[i], pts[i], pts[i + 1], pts[i + 2] or pts[i + 1]
                for s2 = 0, 9 do
                    local t = s2 / 10
                    local t2, t3 = t * t, t * t * t
                    local function cr(a0, a1, a2, a3) return 0.5 * ((2 * a1) + (-a0 + a2) * t + (2 * a0 - 5 * a1 + 4 * a2 - a3) * t2 + (-a0 + 3 * a1 - 3 * a2 + a3) * t3) end
                    sm[#sm + 1] = { cr(p0[1], p1[1], p2[1], p3[1]), cr(p0[2], p1[2], p2[2], p3[2]) }
                end
            end
            sm[#sm + 1] = pts[#pts]
            local total = #sm - 1
            -- 선 그림은 가장자리가 부드럽게 사라지는 그림 (흐림 효과처럼) · 겹치는 이음매가 안 보이게 살짝 겹쳐요
            local function L(tex, th, r, g, b, a, x0, y0, x1, y1)
                nl = nl + 1
                local l = self.lines[nl]
                if not l then l = self:CreateLine(nil, "ARTWORK"); self.lines[nl] = l end
                if l.tex ~= tex then l:SetTexture(MEDIA .. tex); l.tex = tex end
                l:SetThickness(th); l:SetVertexColor(r, g, b, a)
                l:SetStartPoint("CENTER", self, x0, y0); l:SetEndPoint("CENTER", self, x1, y1)
                l:Show()
            end
            for j = 1, total do
                local x0, y0 = S(sm[j][1], sm[j][2])
                local x1, y1 = S(sm[j + 1][1], sm[j + 1][2])
                local f2 = 1 - (j - 1) / math.max(1, total)          -- 1 = 가까운 곳 · 0 = 먼 곳
                local a = 0.1 + 0.85 * f2
                L("g_lglow", 18, PINK[1], PINK[2], PINK[3], 0.38 * a, x0, y0, x1, y1)   -- 넓은 은은한 빛
                L("g_lcore", 5, 1, 0.88, 0.92, a, x0, y0, x1, y1)                         -- 밝고 부드러운 심
            end
        end
        for i = nl + 1, #self.lines do self.lines[i]:Hide() end
        -- 정류장 모양
        local shown = 0
        for i, n in ipairs(route.list) do
            local u, v = P[i][1], P[i][2]
            if u * u + v * v < 0.94 and i >= route.cur then
                shown = shown + 1
                local d = RadarDot(shown)
                local k = (n.sweep and PINK) or (n.kind == "ore" and ORE or HERB)
                local x, y = S(u, v)
                local big = i == route.cur
                d:SetSize((big and 22 or 15) * IS, (big and 22 or 15) * IS)
                d:ClearAllPoints(); d:SetPoint("CENTER", self, "CENTER", x, y)
                d.shape:SetTexture(MEDIA .. ((n.sweep and "circle") or (n.kind == "ore" and "g_gem" or "g_leaf")))
                -- 가장자리로 갈수록 살짝 흐리게 (테두리 원 대신)
                local edge = math.sqrt(u * u + v * v)
                local fa = edge > 0.7 and math.max(0.35, 1 - (edge - 0.7) * 2.6) or 1
                d.shape:SetVertexColor(k[1], k[2], k[3], (Fresh(n) == 0 and 0.5 or 1) * fa)
                d:Show()
            end
        end
        for i = shown + 1, #self.dots do self.dots[i]:Hide() end
        -- 지금 갈 곳: 흰 고리 + 이름 · 거리 (레이더 밖이면 가장자리에)
        local t = route.list[route.cur]
        if t then
            local u, v = P[route.cur][1], P[route.cur][2]
            local len = math.sqrt(u * u + v * v)
            local out = len > 0.94
            if out then u, v = u / len * 0.94, v / len * 0.94 end
            local x, y = S(u, v)
            self.cur:ClearAllPoints(); self.cur:SetPoint("CENTER", self, "CENTER", x, y); self.cur:Show()
            self.curG:ClearAllPoints(); self.curG:SetPoint("CENTER", self, "CENTER", x, y); self.curG:Show()
            self.cur:SetAlpha(out and 0.6 or 1)
            -- 멀어서 가장자리에 붙어 있을 때도 고리 안에 잎 · 보석 모양을 넣어요
            if not self.curS then self.curS = self:CreateTexture(nil, "OVERLAY", nil, 3) end
            local kc = t.kind == "ore" and ORE or HERB
            self.curS:SetTexture(MEDIA .. (t.kind == "ore" and "g_gem" or "g_leaf"))
            self.cur:SetSize(34 * IS, 34 * IS); self.curG:SetSize(40 * IS, 40 * IS)
            self.curS:SetSize(18 * IS, 18 * IS); self.curS:SetVertexColor(kc[1], kc[2], kc[3], 1)
            self.curS:ClearAllPoints(); self.curS:SetPoint("CENTER", self, "CENTER", x, y); self.curS:Show()
            local me = { wx = wx, wy = wy }
            self.lab:ClearAllPoints()
            if x > R * 0.45 then self.lab:SetPoint("RIGHT", self.cur, "LEFT", -4, 0) else self.lab:SetPoint("LEFT", self.cur, "RIGHT", 4, 0) end
            self.lab:SetText(("%s · %dm"):format(ShowName(t), math.floor(Dist(me, t))))
            self.lab:Show()
        end
    end)
    local ev2 = CreateFrame("Frame")
    ev2:RegisterEvent("PLAYER_REGEN_DISABLED"); ev2:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev2:SetScript("OnEvent", function() if Refresh then Refresh() end end)
end
local function PaintRadar()
    if not rd then MakeRadar() end
    local fight = InCombatLockdown() or (UnitAffectingCombat and UnitAffectingCombat("player"))
    local show = On() and DB().radar ~= false and route.map and #route.list > 0
        and not DB().radarOff
    rd:SetShown(show and true or false)
    -- 전투 중 (C안): 숨기지 않고 흐리게
    rd:SetAlpha((fight and DB().radarFight ~= true) and 0.25 or 1)
end
ns.GatherRadarToggle = function()
    DB().radarOff = not DB().radarOff
    if Refresh then Refresh() end
end
-- 단축키 (게임 설정 › 단축키 › 애드온 › 르엘 UI)
_G.LeelUI_GatherRadarToggle = ns.GatherRadarToggle
_G.BINDING_HEADER_LEELUI = "르엘 UI"
_G.BINDING_NAME_LEELUI_GATHERRADAR = "채집 레이더 켜기 / 끄기"

----------------------------------------------------------------------
-- 멀리서 반짝: 다음 정류장에 게임 길잡이(경유지)를 꽂고, 그 화면 위치에 반짝이를 붙여요
--   게임 경유지는 세상 속 그 자리를 따라다니니 멀리서도 광맥 · 약초 위가 반짝여요
----------------------------------------------------------------------
local bc = { key = nil, mine = false }
local function BeaconOK()
    return C_Map and C_Map.SetUserWaypoint and UiMapPoint and C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint
end
-- B안: 곡괭이질 (광맥) · 삽질 (약초) + 바닥 빛웅덩이 + 내려칠 때 퍼지는 고리 · 불꽃 / 흙
--   도구 움직임은 매 프레임 직접 계산 (손잡이 끝을 축으로 돌리기)
local TOOL = 56
local CYCLE = 1.0
local function MakeSpark()
    local f = CreateFrame("Frame", "LeelUI_GatherSpark", UIParent)
    f:SetSize(10, 10); f:SetFrameStrata("BACKGROUND"); f:SetFrameLevel(1)
    f:EnableMouse(false)
    f.pool = f:CreateTexture(nil, "ARTWORK", nil, 0)
    f.pool:SetTexture(MEDIA .. "g_glow"); f.pool:SetBlendMode("ADD"); f.pool:SetSize(130, 36); f.pool:SetPoint("CENTER")
    f.ring = f:CreateTexture(nil, "ARTWORK", nil, 1)
    f.ring:SetTexture(MEDIA .. "ring_thin"); f.ring:SetBlendMode("ADD"); f.ring:SetPoint("CENTER"); f.ring:Hide()
    f.bits = {}
    for i = 1, 7 do
        local t = f:CreateTexture(nil, "OVERLAY", nil, 1)
        t:SetTexture(MEDIA .. "g_mote"); t:SetSize(6, 6); t:Hide()
        local ang = math.rad(25 + (i - 1) * 22)
        local r = 18 + (i * 7) % 16
        t.dx, t.dy = math.cos(ang) * r, math.sin(ang) * r * 0.9
        f.bits[i] = t
    end
    f.tool = f:CreateTexture(nil, "OVERLAY", nil, 2)
    f.tool:SetSize(TOOL, TOOL)
    f:Hide()
    bc.f = f; f.leelKeep = true
    return f
end
local function Tint(kind)
    local f = bc.f
    local herb = kind == "herb"
    f.herb = herb
    local c = herb and { 0.45, 1, 0.5 } or { 1, 0.78, 0.32 }
    f.c = c
    f.ring:SetVertexColor(c[1], c[2], c[3], 1)
    for _, t in ipairs(f.bits) do
        if herb then t:SetBlendMode("BLEND"); t:SetVertexColor(0.42, 0.29, 0.16, 1)    -- 흙
        else t:SetBlendMode("ADD"); t:SetVertexColor(1, 0.9, 0.5, 1) end              -- 불꽃
    end
    f.tool:SetTexture(MEDIA .. (herb and "g_shovel" or "g_pick"))
end
local function Ease(a, b, u, mode)
    u = math.max(0, math.min(1, u))
    if mode == "out" then u = 1 - (1 - u) * (1 - u) elseif mode == "in" then u = u * u
    else u = u * u * (3 - 2 * u) end
    return a + (b - a) * u
end
-- 한 프레임 그리기
local function Animate(f, now)
    local t = (now % CYCLE) / CYCLE
    -- 숨쉬는 빛웅덩이
    local c = f.c or { 1, 0.78, 0.32 }
    f.pool:SetVertexColor(c[1], c[2], c[3], 0.55 + 0.3 * (0.5 + 0.5 * math.sin(now * 5.5)))
    local ang, ox, oy, hit
    local px, py, vx, vy                      -- 축 자리 (f 가운데 기준) · 축 → 그림 가운데
    if f.herb then
        px, py, vx, vy = -2, 7, 14, 19
        hit = 0.47
        ox, oy, ang = 0, 0, 0
        if t < 0.35 then oy = Ease(0, 10, t / 0.35, "out")
        elseif t < 0.47 then local u = (t - 0.35) / 0.12; oy = Ease(10, -8, u, "in"); ox = Ease(0, 5, u, "in")
        elseif t < 0.65 then ox, oy = 5, -8; ang = Ease(0, 24, (t - 0.47) / 0.18, "out")
        else local u = (t - 0.65) / 0.35; ang = Ease(24, 0, u); ox = Ease(5, 0, u); oy = Ease(-8, 0, u) end
    else
        px, py, vx, vy = 3, 6, 11, 16
        hit = 0.52
        ox, oy = 0, 0
        if t < 0.4 then ang = Ease(0, 32, t / 0.4, "out")
        elseif t < 0.52 then ang = Ease(32, -16, (t - 0.4) / 0.12, "in")
        else ang = Ease(-16, 0, (t - 0.52) / 0.48) end
    end
    local r = math.rad(ang)
    local cs, sn = math.cos(r), math.sin(r)
    local cx = px + ox + vx * cs - vy * sn
    local cy = py + oy + vx * sn + vy * cs
    f.tool:ClearAllPoints(); f.tool:SetPoint("CENTER", f, "CENTER", cx, cy)
    f.tool:SetRotation(r)
    -- 내려친 뒤: 고리 · 불꽃 / 흙
    local age = (t - hit) % 1 * CYCLE
    if age < 0.45 then
        local u = age / 0.45
        local sc = Ease(0.3, 1.8, u, "out")
        f.ring:SetSize(70 * sc, 20 * sc); f.ring:SetAlpha(1 - u); f.ring:Show()
    else f.ring:Hide() end
    if age < 0.4 then
        local u = age / 0.4
        local e = 1 - (1 - u) * (1 - u)
        for _, b in ipairs(f.bits) do
            b:ClearAllPoints(); b:SetPoint("CENTER", f, "CENTER", b.dx * e, 2 + b.dy * e); b:SetAlpha(1 - u); b:Show()
        end
    else for _, b in ipairs(f.bits) do b:Hide() end end
end
-- 경유지 내리기 (우리가 꽂은 것만) · 원래 따라가던 퀘스트로 되돌리기
local function BeaconClear()
    if bc.f then bc.f:Hide() end
    if bc.mine and BeaconOK() then
        pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, false)
        if C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
        if bc.quest and C_SuperTrack.SetSuperTrackedQuestID then pcall(C_SuperTrack.SetSuperTrackedQuestID, bc.quest) end
    end
    bc.mine, bc.key, bc.quest = false, nil, nil
    DB().wpOurs = nil
end
local function Beacon()
    if DB().goZone then return end
    local n = route.map and route.list[route.cur]
    if not (n and On() and DB().beacon == true and BeaconOK()) then BeaconClear() return end
    -- 500m 안이면 게임 길잡이 핀을 꽂아요 (예전 150m → 더 멀리서도 곡괭이 · 삽이 보이게) · 그보다 멀면 핀 없이
    local mm, _, _, wx, wy = Me()
    local bd = (mm == route.map and wx) and Dist(n, { wx = wx, wy = wy }) or nil
    if not (bd and bd < 500) then BeaconClear() return end
    -- 노란 점이 보일 거리 안에 오면 핀을 뽑아요: 게임 핀 (노란 마름모) 이 미니맵에서 채집물의 노란 점을 가려요
    --   (나갔다 들어올 때 깜빡이지 않게 20m 더 나가야 다시 꽂아요)
    local tr = (ns.GatherTrackRange and ns.GatherTrackRange() or 105) + 10      -- 노란 점이 보이는 거리 (미니맵 반지름)
    if bd < tr then bc.near = true elseif bd > tr + 20 then bc.near = false end
    if bc.near and not n.sweep then BeaconClear() return end       -- 훑는 곳은 채집물 자리가 아니라서 핀을 그대로 둬요 (방향 표시)
    local key = route.map .. ":" .. route.cur .. ":" .. ("%.4f,%.4f"):format(n.x or 0, n.y or 0)
    if key == bc.key then return end
    if not bc.mine and C_SuperTrack.GetSuperTrackedQuestID then
        local ok, q = pcall(C_SuperTrack.GetSuperTrackedQuestID)
        if ok and type(q) == "number" and not Secret(q) and q > 0 then bc.quest = q end
    end
    local can = not C_Map.CanSetUserWaypointOnMap or C_Map.CanSetUserWaypointOnMap(route.map)
    if not can then BeaconClear() return end
    local ok = pcall(C_Map.SetUserWaypoint, UiMapPoint.CreateFromCoordinates(route.map, n.x, n.y))
    if not ok then return end
    pcall(C_SuperTrack.SetSuperTrackedUserWaypoint, true)
    bc.mine, bc.key, bc.kind = true, key, n.kind
    bc.sweep = n.sweep and true or false
    DB().wpOurs = true
    if not bc.f then MakeSpark() end
    Tint(n.kind)
end
-- 게임이 지금 잡은 채집물(softinteract)이 다음 자리 것인가 = Leel Spot 동전이 떠 있는가
local function SoftOnNode()
    local okE, ex = pcall(UnitExists, "softinteract")
    if not okE or Secret(ex) or not ex then return false end
    local okN, nm = pcall(UnitName, "softinteract")
    if not okN or type(nm) ~= "string" or Secret(nm) then return true end   -- 이름을 못 읽으면 동전이 떴다고 봐요
    local n = route.map and route.list[route.cur]
    if not n then return false end
    if n.name and nm == n.name then return true end
    if n.also then for _, a in ipairs(n.also) do if a == nm or (type(a) == "table" and a.name == nm) then return true end end end
    if ns.GatherGuessName and not n.name then return true end
    return false
end
-- 반짝이 위치: 게임 길잡이 화면 자리를 매 프레임 따라가요 (화면 밖 · 아주 가까우면 숨김 → 가까이선 Leel Spot 동전)
local bt = CreateFrame("Frame")
local lastCur, lastChk = nil, 0
bt:SetScript("OnUpdate", function(_, el)
    lastChk = lastChk + el
    if lastChk > 0.3 then
        lastChk = 0
        pcall(Beacon)
    end
    local f = bc.f
    if not f then return end
    if not (bc.mine and C_Navigation and C_Navigation.GetFrame) or DB().goZone or bc.sweep then f:Hide() return end   -- 훑는 곳에는 곡괭이 · 삽을 안 그려요
    local ok, nav = pcall(C_Navigation.GetFrame)
    local clamped = C_Navigation.WasClampedToScreen and select(2, pcall(C_Navigation.WasClampedToScreen))
    local d = C_Navigation.GetDistance and select(2, pcall(C_Navigation.GetDistance))
    -- 넘겨주기: Leel Spot 동전이 실제로 뜰 때(게임이 그 채집물을 잡았을 때)만 숨겨요 · 거리로 자르면 동전보다 먼저 사라져서
    --   동전이 끝내 안 잡혀도 3m 안이면 숨겨요 (발밑에서 겹치지 않게)
    --   동전이 떠도 6m 밖이면 계속 보여요 (게임이 멀리서도 잡아서 너무 빨리 사라졌어요)
    local dn = type(d) == "number" and not Secret(d) and d or nil
    if not (ok and nav) or clamped == true or (dn and dn < 2.5) or ((not dn or dn < 6) and SoftOnNode()) then f:Hide() return end
    local x, y = nav:GetCenter()
    if not x or Secret(x) then f:Hide() return end
    local s = nav:GetEffectiveScale() / UIParent:GetEffectiveScale()
    -- 멀수록 조금 작게
    local k = 1
    if type(d) == "number" and not Secret(d) then k = math.max(0.6, math.min(1.1, 1.15 - d / 500)) end
    f:SetScale(k)
    f:ClearAllPoints(); f:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x * s / k, y * s / k)
    f:Show()
    Animate(f, GetTime())
end)
ns.GatherBeaconClear = BeaconClear
ns.GatherBeaconMine = function() return bc.mine and not DB().goZone end
-- 게임 지도의 경유지 핀 (노란 마름모): 우리가 꽂은 동안은 안 보이게 (새로 생길 때도)
if WaypointLocationPinMixin and WaypointLocationPinMixin.OnAcquired then
    hooksecurefunc(WaypointLocationPinMixin, "OnAcquired", function(pin) if bc.mine then pin:SetAlpha(0) else pin:SetAlpha(1) end end)
end
do
    local wev = CreateFrame("Frame")
    wev:RegisterEvent("USER_WAYPOINT_UPDATED")
    wev:SetScript("OnEvent", function()
        C_Timer.After(0, function()
            local W = WorldMapFrame
            if W and W.EnumeratePinsByTemplate then
                for pin in W:EnumeratePinsByTemplate("WaypointLocationPinTemplate") do pin:SetAlpha(bc.mine and 0 or 1) end
            end
        end)
    end)
end

----------------------------------------------------------------------
Refresh = function()
    pcall(DrawMap)
    pcall(PaintHud)
    pcall(PaintRadar)
    pcall(Beacon)
    if ns.GatherBadge then pcall(ns.GatherBadge) end
end
ns.GatherRefresh = Refresh
-- 정류장에 닿았을 때: 화살표 · 레이더 먼저, 창 · 지도는 다음 프레임들에 나눠서
function ns.GatherSplitRefresh()
    pcall(Beacon); pcall(PaintRadar)
    C_Timer.After(0, function()
        pcall(PaintHud)
        C_Timer.After(0, function() pcall(DrawMap); if ns.GatherBadge then pcall(ns.GatherBadge) end end)
    end)
end

local boot = CreateFrame("Frame")
boot:RegisterEvent("PLAYER_LOGIN")
boot:RegisterEvent("ZONE_CHANGED_NEW_AREA")
boot:SetScript("OnEvent", function(_, e)
    if not ns.db then return end
    if e == "PLAYER_LOGIN" then
        C_Timer.After(1, function()
            pcall(HookMap)
            -- 지난번에 우리가 꽂아 둔 경유지 (노란 마름모) 가 남아 있으면 치워요
            if DB().wpOurs then
                DB().wpOurs = nil
                if C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
            end
            local a = DB().active
            if a and On() then Start(a) end
        end)
    else
        C_Timer.After(1, function()
            local m = PlayerMap()
            local g = DB().goZone
            if g and m == g then
                DB().goZone = nil
                if ns.GatherBeaconClear then ns.GatherBeaconClear() end
                if C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
                Start(m)
                if route.map then ns.Print(L("추천 지역 도착! 채집 길을 시작해요.")) end
            elseif route.map and m and m ~= route.map and not g and #Build(m) > 0 then
                Start(m)                                   -- 채집 모드 중 다른 지역으로 오면 그 지역 길로
            end
            Refresh()
        end)
    end
end)

SLASH_LEELGATHER1 = "/채집길"
SLASH_LEELGATHER2 = "/gatherroute"
SlashCmdList.LEELGATHER = function(msg)
    msg = (msg or ""):gsub("^%s+", ""):gsub("%s+$", "")
    if msg == "지우기" then
        local m = PlayerMap()
        if m then DB().nodes[m] = nil; DB().sel[m] = nil; if route.map == m then Stop() end; ns.Print(L("이 지역 캔 자리를 지웠어요.")) end
        Refresh()
        return
    end
    if msg == "숙련" then   -- 숙련도 오름 알림 미리 보기
        local sk = MySkills()
        SkillPop("h", (sk.h or 70) + 1, 1)
        C_Timer.After(0.5, function() SkillPop("o", (sk.o or 51) + 1, 1) end)
        return
    end
    if msg == "레이더" then
        ns.GatherRadarToggle()
        ns.Print(DB().radarOff and L("채집 레이더를 껐어요. 다시 켜기 = /채집길 레이더") or L("채집 레이더를 켰어요."))
        return
    end
    if msg == "훑기" or msg == "sweep" then
        DB().sweep = not (DB().sweep == true)
        ns.Print(DB().sweep ~= true and L("훑는 길을 껐어요. 자리마다 들르는 길로 돌아가요.") or L("훑는 길을 켰어요. 미니맵이 후보를 다 덮게만 지나가요."))
        route.pick = nil
        if route.map then NearRebuild(); if Refresh then Refresh() end end
        return
    end
    if msg == "추천지도" then if ns.GatherDistDebug then ns.GatherDistDebug() end return end
    if msg == "점검" then
        local m, x, y, wx = Me()
        local n = 0
        for _, t in pairs(DB().nodes) do n = n + #t end
        ns.Print(("채집 길 · 지도 %s · 내 자리 %s · 이 지역 캔 자리 %d · 전체 %d · 길 %s (%d)"):format(tostring(m), x and ("%.3f,%.3f"):format(x, y) or "모름",
            m and #Nodes(m) or 0, n, tostring(route.map), #route.list))
        if wm.ov then
            local p1 = wm.pins[1]
            local px, py = p1 and p1:GetCenter()
            ns.Print(("지도 그림: 층 %d (지도 판 %d) · 핀 %d · 1번 핀 %s · 보임 %s"):format(wm.ov:GetFrameLevel(), WorldMapFrame.ScrollContainer.Child:GetFrameLevel(),
                #wm.pins, px and ("%d,%d"):format(px, py) or "-", tostring(p1 and p1:IsVisible())))
        end
        local sk = MySkills()
        ns.Print(("Questie 자료 %s · 이 지역 자리 %d · 내 숙련도 약초 %s · 채광 %s"):format(QDB() and "있음" or "없음", m and #QNodes(m) or 0,
            tostring(sk.h or "-"), tostring(sk.o or "-")))
        -- 지역 번호 짝 (Questie 지역 → 게임 지도)
        local a2u = QAreaMap()
        local areas = {}
        if a2u then for a, u in pairs(a2u) do if u == m then areas[#areas + 1] = tostring(a) end end end
        local fit, w = 0, 0
        for _, n in ipairs(m and QNodes(m) or {}) do if Fits(n, sk) then fit = fit + 1 end; if n.wx then w = w + 1 end end
        local mi = m and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
        ns.Print(("지도 %s (%s) · 짝 지역 %s · 숙련도 맞는 자리 %d · 좌표 있는 자리 %d · 짝 표 %s"):format(tostring(m), mi and mi.name or "?",
            #areas > 0 and table.concat(areas, ",") or "없음", fit, w, a2u and "있음" or "없음"))
        local cnt = {}
        for _, n in ipairs(m and QNodes(m) or {}) do local k = (n.name or "?") .. "(" .. tostring(n.req) .. ")"; cnt[k] = (cnt[k] or 0) + 1 end
        local parts = {}
        for k, v in pairs(cnt) do parts[#parts + 1] = k .. " " .. v end
        ns.Print("이 지도 Questie 자리: " .. (#parts > 0 and table.concat(parts, " · ") or "없음"))
        return
    end
    if route.map then Stop(); ns.Print(L("채집 길을 그만 따라가요.")) else Start() end
end

----------------------------------------------------------------------
-- 채집할 때 화면 비우기: 길을 따라가는 동안 미니맵 · 채팅 · 채집 것들만 남기고 나머지는 투명하게
--   전투가 시작되면 바로 다 돌아와요 (투명도만 바꿔서 전투 중에도 안전) · 전투 끝나고 3초 뒤 다시 비워요
--   길을 그만두면 다 돌아와요 · 허브 › 채집 길 › 채집할 때 화면 비우기
----------------------------------------------------------------------
do
    local KEEP = { "Chat", "Minimap", "LeelUI_Gather", "Tooltip", "UIErrors", "NamePlate", "StaticPopup", "DropDown",
                   "Loot", "Container", "WorldMap", "LeelUI_Bag", "LeelUI_Veil", "GroupLoot", "Roll", "LeelUI_Hub", "LeelUI_Spot", "LeelSpot",
                   "QuickJoin", "GeneralDock", "Cursor", "RaidWarning", "Alert", "Mirror", "Breath", "Cast",
                   "Merchant", "Mail", "Gossip", "QuestFrame", "LeelQuestBoard", "Trade", "Bank", "Auction", "Taxi", "Settings", "GameMenu",
                   "Interface", "Communities", "Friends", "Guild", "LFG", "PVP", "Talent", "Spell", "Character", "Inspect", "Macro",
                   "Binding", "ItemRef", "Stack", "Help", "Bag", "Popup", "Dialog", "Map", "Loss", "LeelUI_GatherForm" }
    local STRATA_KEEP = { DIALOG = true, FULLSCREEN = true, FULLSCREEN_DIALOG = true, TOOLTIP = true }
    local faded = {}          -- [frame] = 원래 투명도
    local isOn, wantAt = false, 0
    local function Keep(f)
        if f.leelKeep or f.IsForbidden and f:IsForbidden() then return true end
        local nm = f.GetName and f:GetName()
        if nm and UIPanelWindows and UIPanelWindows[nm] then return true end
        if nm then for _, k in ipairs(KEEP) do if nm:find(k, 1, true) then return true end end end
        local okS, st = pcall(f.GetFrameStrata, f)
        if okS and STRATA_KEEP[st] then return true end
        -- 미니맵 · 채팅에 붙어 있는 이름 없는 장식 (르엘 미니맵 껍데기 등)
        local okP, _, rel = pcall(f.GetPoint, f, 1)
        if okP and rel and (rel == Minimap or rel == MinimapCluster or rel == ChatFrame1) then return true end
        return false
    end
    local function Want()
        local d = DB()
        return On() and d.clean ~= false and route.map ~= nil and #route.list > 0
            and not InCombatLockdown() and not UnitAffectingCombat("player") and not UnitIsDeadOrGhost("player")
    end
    local fade = { t0 = 0, dir = 0 }
    local fr = CreateFrame("Frame")
    local function Apply(u)   -- u = 0 (다 보임) ~ 1 (다 숨김)
        for f, a in pairs(faded) do pcall(f.SetAlpha, f, a * (1 - u)) end
    end
    local function Scan(instant)
        for _, f in ipairs({ UIParent:GetChildren() }) do
            local forb = f.IsForbidden and f:IsForbidden()
            if not forb and not faded[f] then
                local okS, sh = pcall(f.IsShown, f)
                if okS and sh and not Keep(f) then
                    local okA, a = pcall(f.GetAlpha, f)
                    if okA and type(a) == "number" and a > 0.05 then faded[f] = a; if instant then pcall(f.SetAlpha, f, 0) end end
                end
            end
        end
    end
    local function Hide()
        if isOn then return end
        isOn = true
        Scan(false)
        fade.t0, fade.dir = GetTime(), 1
        fr:Show()
    end
    local function ShowAll(now)
        if not isOn and not next(faded) then return end
        isOn = false
        if now then Apply(0); wipe(faded); fr:Hide()
        else fade.t0, fade.dir = GetTime(), -1; fr:Show() end
    end
    fr:Hide()
    fr:SetScript("OnUpdate", function(self)
        local u = math.min(1, (GetTime() - fade.t0) / 0.35)
        if fade.dir > 0 then Apply(u) else Apply(1 - u) end
        if u >= 1 then
            self:Hide()
            if fade.dir < 0 then wipe(faded) end
        end
    end)
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("PLAYER_REGEN_DISABLED"); ev:RegisterEvent("PLAYER_REGEN_ENABLED")
    ev:SetScript("OnEvent", function(_, e)
        if e == "PLAYER_REGEN_DISABLED" then ShowAll(true)          -- 전투: 바로
        else wantAt = GetTime() + 3 end                              -- 끝: 3초 뒤
    end)
    C_Timer.NewTicker(0.5, function()
        if Want() then
            if GetTime() >= wantAt then
                if isOn then
                    if not fr:IsShown() then
                        Scan(true)
                        -- 스스로 투명도를 되돌리는 창 (추적판 등) 은 다시 0
                        for f in pairs(faded) do local okA, a = pcall(f.GetAlpha, f); if okA and type(a) == "number" and a > 0.01 then pcall(f.SetAlpha, f, 0) end end
                    end
                else Hide() end
            end
        elseif isOn then
            ShowAll(InCombatLockdown() or UnitAffectingCombat("player"))
        end
    end)
    ns.GatherCleanOff = function() ShowAll(true) end
    ns.GatherCleanOn = function() return isOn end
end

----------------------------------------------------------------------
-- 드루이드: 채집 길 동안 변신 단추 줄 (D1) + 알아서 고르는 단축키 하나 (D2)
--   단축키는 채집 길을 따라갈 때만 걸려요 (평소엔 그 키 원래대로) · 물속 = 바다표범 · 땅 = 치타 · 정류장 가까이 = 변신 풀기
--   보안 단추라 전투 중엔 그대로 멈춰 있어요
----------------------------------------------------------------------
do
    local _, cls = UnitClass("player")
    if cls == "DRUID" then
        local SPN = (C_Spell and C_Spell.GetSpellName) or function(id) return (GetSpellInfo(id)) end
        local AQUA, TRAVEL, CAT = 1066, 783, 768
        local bar = CreateFrame("Frame", "LeelUI_GatherFormBar", UIParent)
        bar.leelKeep = true; bar:SetSize(10, 40); bar:SetFrameStrata("MEDIUM"); bar:Hide()
        if ns.RoundPlate then ns.RoundPlate(bar, 9, { 0.07, 0.06, 0.05, 0.88 }, { 0.27, 0.22, 0.2, 1 }) end
        bar.btns = {}
        local down = GetCVarBool and GetCVarBool("ActionButtonUseKeyDown")
        local smart = CreateFrame("Button", "LeelUI_GatherFormBtn", UIParent, "SecureActionButtonTemplate")
        smart:SetSize(1, 1); smart:SetPoint("CENTER", UIParent, "BOTTOMLEFT", -50, -50)
        smart:RegisterForClicks(down and "AnyDown" or "AnyUp")
        smart:SetAttribute("type", "macro"); smart:SetAttribute("macrotext", "")
        bar.lab = ns.Font(bar, 11, { 0.85, 0.95, 0.8 }); bar.lab:SetPoint("BOTTOM", bar, "TOP", 0, 4)
        local bound, lastSig = false, nil
        local function Forms()
            local t = {}
            for i = 1, (GetNumShapeshiftForms and GetNumShapeshiftForms() or 0) do
                local icon, active, castable, sid = GetShapeshiftFormInfo(i)
                t[#t + 1] = { i = i, icon = icon, active = active, sid = sid }
            end
            return t
        end
        local function FormIdx(forms, sid) for _, f in ipairs(forms) do if f.sid == sid then return f.i end end end
        local function Want()
            local d = DB()
            return On() and d.druidBar ~= false and route.map ~= nil and #route.list > 0 and not UnitIsDeadOrGhost("player")
        end
        local function Build(forms)
            for i, f in ipairs(forms) do
                local b = bar.btns[i]
                if not b then
                    b = CreateFrame("Button", "LeelUI_GatherForm" .. i, bar, "SecureActionButtonTemplate")
                    b:SetSize(30, 30); b:RegisterForClicks(down and "AnyDown" or "AnyUp")
                    b.ic = b:CreateTexture(nil, "ARTWORK"); b.ic:SetAllPoints(); b.ic:SetTexCoord(0.08, 0.92, 0.08, 0.92)
                    b.hl = b:CreateTexture(nil, "OVERLAY"); b.hl:SetTexture(MEDIA .. "ring_thin"); b.hl:SetPoint("TOPLEFT", -5, 5); b.hl:SetPoint("BOTTOMRIGHT", 5, -5)
                    b.hl:SetVertexColor(1, 0.83, 0.42, 1)
                    b:SetScript("OnEnter", function(self) if self.sid then GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetSpellByID(self.sid); GameTooltip:Show() end end)
                    b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                    bar.btns[i] = b
                end
                b:ClearAllPoints(); b:SetPoint("LEFT", bar, "LEFT", 6 + (i - 1) * 36, 0)
                b.sid = f.sid
                b:SetAttribute("type", "macro")
                local nm = f.sid and SPN(f.sid)
                -- 이미 그 변신이면 누르면 풀기 · 아니면 그 변신으로
                b:SetAttribute("macrotext", nm and ("/cancelform [form:" .. f.i .. "]\n/cast [noform:" .. f.i .. "] " .. nm) or "")
                b:Show()
            end
            for i = #forms + 1, #bar.btns do bar.btns[i]:Hide() end
            bar:SetWidth(12 + #forms * 36 - 6)
        end
        local function Near()
            local tgt = route.list[route.cur]
            local m, _, _, wx, wy = Me()
            if not (tgt and wx and m == route.map) then return false end
            return Dist({ wx = wx, wy = wy }, tgt) < 9
        end
        local function Tick()
            if InCombatLockdown() then return end
            local want = Want()
            local forms = want and Forms() or {}
            if not want or #forms == 0 then
                if bar:IsShown() then bar:Hide() end
                if bound then ClearOverrideBindings(smart); bound = false end
                return
            end
            -- 줄 자리: 르엘 채집 창 바로 아래 (화면 좌표로 · 보안 단추라 창에 붙이지 않아요)
            local h = _G.LeelUI_GatherHud
            bar:ClearAllPoints()
            if h and h:IsShown() and h:GetLeft() then
                bar:SetPoint("TOPLEFT", UIParent, "BOTTOMLEFT", h:GetLeft(), h:GetBottom() - 22)
            else bar:SetPoint("CENTER", UIParent, "CENTER", 0, -220) end
            local sig = ""
            for _, f in ipairs(forms) do sig = sig .. tostring(f.sid) .. "," end
            if sig ~= lastSig then lastSig = sig; Build(forms) end
            local cur = GetShapeshiftForm and GetShapeshiftForm() or 0
            for i, f in ipairs(forms) do if bar.btns[i] then bar.btns[i].ic:SetTexture(f.icon); bar.btns[i].hl:SetShown(f.active and true or false) end end
            bar:Show()
            -- 알아서 고르는 단추
            local ai, ti = FormIdx(forms, AQUA), FormIdx(forms, TRAVEL) or FormIdx(forms, CAT)
            local text, lab
            local swim = IsSwimming and IsSwimming()
            if Near() then
                if cur > 0 then text, lab = "/cancelform", "변신 풀고 캐기" else text, lab = "", "캐세요" end
            elseif swim and ai then
                text = "/cast [swimming,noform:" .. ai .. "] " .. SPN(AQUA); lab = (cur == ai) and "바다표범으로 이동 중" or "바다표범 변신"
            elseif ti then
                local sid = forms[ti] and forms[ti].sid
                text = "/cast [noswimming,noform:" .. ti .. "] " .. (SPN(sid) or ""); lab = (sid == TRAVEL) and ((cur == ti) and "치타로 이동 중" or "치타 변신") or ((cur == ti) and "표범으로 이동 중" or "표범 변신")
            else text, lab = "", "" end
            if smart:GetAttribute("macrotext") ~= text then smart:SetAttribute("macrotext", text) end
            local key = DB().formKey
            if key == nil then key = "F" end
            if key ~= "" then
                if not bound or bound ~= key then ClearOverrideBindings(smart); SetOverrideBindingClick(smart, true, key, "LeelUI_GatherFormBtn", "LeftButton"); bound = key end
                bar.lab:SetText(lab ~= "" and ("|cffffd36b[" .. key .. "]|r " .. L(lab)) or "")
            else
                if bound then ClearOverrideBindings(smart); bound = false end
                bar.lab:SetText("")
            end
        end
        C_Timer.NewTicker(0.25, function() pcall(Tick) end)
        ns.GatherFormApply = function() lastSig = nil; if bound and not InCombatLockdown() then ClearOverrideBindings(smart); bound = false end; pcall(Tick) end
    end
end


----------------------------------------------------------------------
-- 대륙 지도 숙련 맞춤 (M4): 채집 길을 따라가는 동안 대륙 지도를 열면 내 숙련이 잘 오르는 지역 1 · 2 · 3 을 밝게
--   지역 위에 주황 빛 + 번호 배지 · 마우스 = 캘 것 목록 · 누르면 그 지역으로 출발
--   오른쪽 아래 [둘 다 · 채광 · 약초] = 무엇 기준으로 고를지
----------------------------------------------------------------------
do
    local df, bar, badges = nil, nil, {}
    local lastScale, lastMap
    local CONT = Enum and Enum.UIMapType and Enum.UIMapType.Continent or 2
    local ZONE = Enum and Enum.UIMapType and Enum.UIMapType.Zone or 3
    local function IsCont(m)
        local info = m and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
        return info and info.mapType == CONT
    end
    local function Kind() local k = DB().distKind; if k ~= "ore" and k ~= "herb" then k = "both" end; return k end
    local rects = {}
    local function Rect(um, m)
        rects[m] = rects[m] or {}
        local r = rects[m][um]
        if r == nil then
            r = false
            if C_Map.GetMapRectOnMap then
                local ok, a, b, c, d = pcall(C_Map.GetMapRectOnMap, um, m)
                if ok and type(a) == "number" and not Secret(a) and b > a and d > c then r = { a, b, c, d } end
            end
            rects[m][um] = r
        end
        return r
    end
    -- 이 대륙에서 숙련이 잘 오르는 지역 (무엇 기준 = 둘 다 / 채광 / 약초)
    local sc = {}
    local function Best(m)
        local sk, kind = MySkills(), Kind()
        local lag = kind == "both" and Lag(sk) or nil
        local key = table.concat({ m, kind, sk.h or -1, sk.o or -1, DB().questie == false and 0 or 1, lag or "-" }, ":")
        if sc.key == key then return sc.list end
        QNodes(PlayerMap() or 0)
        local fac = UnitFactionGroup and UnitFactionGroup("player")
        local foe = fac == "Horde" and HOME.Alliance or fac == "Alliance" and HOME.Horde or {}
        local out = {}
        for um, list in pairs(qCache or {}) do
            local info = C_Map.GetMapInfo and C_Map.GetMapInfo(um)
            if info and info.mapType == ZONE and not foe[um] and Continent(um) == m and Rect(um, m) then
                local score, kinds = 0, {}
                for _, n in ipairs(list) do
                    local k = n.kind == "herb" and "h" or "o"
                    if kind == "both" or (kind == "ore" and k == "o") or (kind == "herb" and k == "h") then
                        local c, w = SkillColor(n.req, sk[k])
                        if c and w > 0 then
                            if lag then w = w * (k == lag and 2 or 0.5) end
                            score = score + w
                            local e = kinds[n.name]
                            if not e then e = { name = n.name, n = 0, w = 0, c = c, cw = w, k = k }; kinds[n.name] = e end
                            e.n = e.n + 1; e.w = e.w + w
                            if w > e.cw then e.c, e.cw = c, w end
                        end
                    end
                end
                if score > 0 then
                    local kl = {}
                    for _, e in pairs(kinds) do kl[#kl + 1] = e end
                    table.sort(kl, function(a, b) return a.w > b.w end)
                    out[#out + 1] = { map = um, name = info.name, score = score, kinds = kl }
                end
            end
        end
        table.sort(out, function(a, b) return a.score > b.score end)
        sc = { key = key, list = out }
        return out
    end
    local Draw
    local function MakeBar(W)
        bar = CreateFrame("Frame", nil, W.ScrollContainer)
        bar:SetPoint("BOTTOMRIGHT", W.ScrollContainer, "BOTTOMRIGHT", -10, 10); bar:SetSize(10, 24)   -- 왼쪽 위 = Leel Quest [고른 퀘만] · 왼쪽 아래 = 좌표
        bar:SetFrameLevel(math.min(W.ScrollContainer:GetFrameLevel() + 80, 9100))
        if ns.RoundPlate then ns.RoundPlate(bar, 12, { 0.1, 0.085, 0.07, 0.92 }, { 0.35, 0.29, 0.23, 1 }) end
        bar.lab = ns.Font(bar, 11, { 1, 0.66, 0.35 }); bar.lab:SetPoint("LEFT", bar, "LEFT", 10, 0); bar.lab:SetText(L("숙련 맞춤"))
        bar.b = {}
        local x = 10 + bar.lab:GetStringWidth() + 8
        for i, it in ipairs({ { "both", "둘 다" }, { "ore", "채광" }, { "herb", "약초" } }) do
            local b = CreateFrame("Button", nil, bar)
            b.t = ns.Font(b, 11, { 0.85, 0.8, 0.75 }); b.t:SetPoint("CENTER"); b.t:SetShadowOffset(0, 0); b.t:SetText(L(it[2]))
            local w = b.t:GetStringWidth() + 18
            b:SetSize(w, 20); b:SetPoint("LEFT", bar, "LEFT", x, 0); x = x + w
            if ns.RoundPlate then b.fill, b.edge = ns.RoundPlate(b, 10, ORE, ORE) end
            b.id = it[1]
            b:SetScript("OnClick", function() DB().distKind = b.id; Draw(true) end)
            bar.b[i] = b
        end
        bar:SetWidth(x + 4)
        function bar:Paint()
            local k, sk = Kind(), MySkills()
            for _, b in ipairs(self.b) do
                local on = b.id == k
                local c = b.id == "herb" and HERB or b.id == "both" and { 1, 0.66, 0.35 } or ORE
                if b.fill then b.fill:SetColor(c, on and 1 or 0); b.edge:SetColor(c, on and 1 or 0) end
                local txt = b.id == "ore" and (L("채광") .. " " .. (sk.o or "-")) or b.id == "herb" and (L("약초") .. " " .. (sk.h or "-")) or L("둘 다")
                b.t:SetText(txt)
                if on then b.t:SetTextColor(0.08, 0.06, 0.03) else b.t:SetTextColor(0.85, 0.8, 0.75) end
            end
            -- 숙련 숫자가 붙어 글씨가 길어지니 너비 다시
            local x = 10 + self.lab:GetStringWidth() + 8
            for _, b in ipairs(self.b) do
                local w = b.t:GetStringWidth() + 18
                b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("LEFT", self, "LEFT", x, 0); x = x + w
            end
            self:SetWidth(x + 4)
        end
    end
    local function Badge(i)
        local b = badges[i]
        if b then return b end
        b = CreateFrame("Button", nil, df)
        b:SetSize(28, 28)
        b.gl = df:CreateTexture(nil, "BACKGROUND"); b.gl:SetTexture(MEDIA .. "g_glow"); b.gl:SetBlendMode("BLEND")
        b.bg = b:CreateTexture(nil, "ARTWORK"); b.bg:SetTexture(MEDIA .. "circle"); b.bg:SetAllPoints(); b.bg:SetVertexColor(1, 0.83, 0.42, 1)
        b.rg = b:CreateTexture(nil, "OVERLAY"); b.rg:SetTexture(MEDIA .. "pring"); b.rg:SetPoint("TOPLEFT", -3, 3); b.rg:SetPoint("BOTTOMRIGHT", 3, -3); b.rg:SetVertexColor(0.16, 0.1, 0.02, 1)
        b.t = ns.Font(b, 15, { 0.16, 0.1, 0.02 }); b.t:SetPoint("CENTER", 0, 0); b.t:SetShadowOffset(0, 0)
        b.n = ns.Font(b, 12, { 1, 0.9, 0.6 }); b.n:SetPoint("LEFT", b, "RIGHT", 5, 5)
        b.s = ns.Font(b, 10, { 1, 0.66, 0.35 }); b.s:SetPoint("TOPLEFT", b.n, "BOTTOMLEFT", 0, -1)
        b:SetScript("OnEnter", function(self)
            local r = self.rec; if not r then return end
            GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
            GameTooltip:AddLine(self.idx .. " · " .. r.name, 1, 0.84, 0.42)
            for j, e in ipairs(r.kinds) do
                if j > 7 then break end
                local c = BADGE[e.c] or BADGE.gy
                local word = e.c == "or" and L("꼭 오름") or e.c == "ye" and L("자주") or e.c == "gr" and L("가끔") or ""
                GameTooltip:AddDoubleLine(e.name .. "  |cff8a7a74" .. word .. "|r", e.n .. L("곳"), c[1], c[2], c[3], 0.8, 0.8, 0.8)
            end
            GameTooltip:AddLine(L("누르면 이 지역으로 출발"), 0.42, 0.76, 0.35)
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        b:SetScript("OnClick", function(self) if self.rec and ns.GatherGoZone then ns.GatherGoZone(self.rec.map) end end)
        badges[i] = b
        return b
    end
    local function HideBadges() for _, b in ipairs(badges) do b:Hide(); b.gl:Hide() end end
    Draw = function()
        local W = WorldMapFrame
        if not (W and W:IsShown() and W.ScrollContainer) then return end
        local m = W.GetMapID and W:GetMapID()
        local on = On() and route.map ~= nil and IsCont(m)   -- 채집 길을 따라갈 때만
        if not df then
            df = CreateFrame("Frame", nil, W.ScrollContainer)
            df:SetAllPoints(W.ScrollContainer); pcall(df.SetClipsChildren, df, true)
            df:SetFrameLevel(math.min(W.ScrollContainer:GetFrameLevel() + 65, 9000))   -- 지도 판보다 위 (판이 높은 층을 써요)
            MakeBar(W)
        end
        bar:SetShown(on and true or false)
        if not on then HideBadges(); return end
        bar:Paint()
        local child = W.ScrollContainer.Child
        local cw, ch = child:GetSize()
        local kz = child:GetEffectiveScale() / df:GetEffectiveScale()
        HideBadges()
        local n = 0
        for _, r in ipairs(Best(m)) do
            local rc = Rect(r.map, m)
            n = n + 1
            local b = Badge(n); b.rec, b.idx = r, n
            local cx, cy = (rc[1] + rc[2]) / 2 * cw * kz, -(rc[3] + rc[4]) / 2 * ch * kz
            local gw, gh = (rc[2] - rc[1]) * cw * kz * 0.95, (rc[4] - rc[3]) * ch * kz * 0.95
            b.gl:ClearAllPoints(); b.gl:SetPoint("CENTER", child, "TOPLEFT", cx, cy); b.gl:SetSize(gw, gh)
            b.gl:SetVertexColor(1, 0.5, 0.15, n == 1 and 0.75 or 0.6); b.gl:Show()
            b.t:SetText(n); b.n:SetText(r.name)
            local top = r.kinds[1]
            b.s:SetText(top and (top.name .. " " .. top.n .. L("곳")) or "")
            if Kind() == "both" and Lag() and top and top.k == Lag() then b.s:SetText((Lag() == "o" and L("채광 위주") or L("약초 위주")) .. " · " .. b.s:GetText()) end
            b:ClearAllPoints(); b:SetPoint("CENTER", child, "TOPLEFT", cx - 20, cy)
            b:Show()
            if n >= 3 then break end
        end
    end
    ns.GatherDistDraw = Draw
    -- /채집길 추천지도 : 지금 대륙에서 고른 지역 (점검용)
    ns.GatherDistDebug = function()
        local W = WorldMapFrame
        local m = (W and W.GetMapID and W:GetMapID()) or (PlayerMap() and Continent(PlayerMap()))
        m = m and (IsCont(m) and m or Continent(m))
        local list = m and Best(m) or {}
        ns.Print(("추천 지도: 대륙 %s · 지역 %d곳 · 길 %s"):format(tostring(m), #list, tostring(route.map)))
        for i, r in ipairs(list) do
            if i > 6 then break end
            local rc = Rect(r.map, m)
            ns.Print(("  %d. %s (%d) 점수 %.0f · 칸 %s"):format(i, r.name or "?", r.map, r.score, rc and ("%.2f-%.2f"):format(rc[1], rc[2]) or "없음"))
        end
    end
    local hooked
    local function Hook()
        local W = WorldMapFrame
        if hooked or not W then return end
        hooked = true
        W:HookScript("OnShow", function() pcall(Draw) end)
        if W.OnMapChanged then hooksecurefunc(W, "OnMapChanged", function() pcall(Draw) end) end
        local acc = 0
        W:HookScript("OnUpdate", function(_, el)
            acc = acc + el
            if acc < 0.05 then return end
            acc = 0
            local s2 = W.ScrollContainer.GetCanvasScale and W.ScrollContainer:GetCanvasScale() or 1
            local m = W.GetMapID and W:GetMapID()
            if s2 ~= lastScale or m ~= lastMap then lastScale, lastMap = s2, m; pcall(Draw) end
        end)
    end
    local he = CreateFrame("Frame")
    he:RegisterEvent("PLAYER_LOGIN"); he:RegisterEvent("ADDON_LOADED")
    he:SetScript("OnEvent", function() if WorldMapFrame then Hook() end end)
    if WorldMapFrame then Hook() end
end

----------------------------------------------------------------------
-- 공대 모집 알림 (Q3): 채집 길 동안 누가 들어오거나 나가면 화면 위에 짧게 · 목표 인원이 다 차면 큰 알림 + 소리
----------------------------------------------------------------------
do
    local prev, wasFull
    local toast, big
    local function Plate(w, h, y, fill, edge)
        local f = CreateFrame("Frame", nil, UIParent); f.leelKeep = true
        f:SetSize(w, h); f:SetPoint("TOP", UIParent, "TOP", 0, y); f:SetFrameStrata("HIGH"); f:EnableMouse(false); f:Hide()
        if ns.RoundPlate then ns.RoundPlate(f, h / 2, fill, edge) end
        f.t = ns.Font(f, 13, { 1, 0.95, 0.96 }); f.t:SetPoint("CENTER", 0, 0)
        f:SetScript("OnUpdate", function(self)
            local left = (self.until_ or 0) - GetTime()
            if left <= 0 then self:Hide() else self:SetAlpha(math.min(1, left / 0.6)) end
        end)
        return f
    end
    local function Show(f, txt, secs)
        f.t:SetText(txt); f:SetWidth(math.max(160, f.t:GetStringWidth() + 40))
        f.until_ = GetTime() + secs; f:SetAlpha(1); f:Show()
    end
    local function Names()
        local t, n = {}, GetNumGroupMembers() or 0
        for i = 1, n do
            local ok, nm = pcall(UnitName, "raid" .. i)
            if ok and type(nm) == "string" and not Secret(nm) then t[nm] = select(2, UnitClass("raid" .. i)) or true end
        end
        return t, n
    end
    local ev = CreateFrame("Frame")
    ev:RegisterEvent("GROUP_ROSTER_UPDATE")
    ev:SetScript("OnEvent", function()
        if not (IsInRaid and IsInRaid()) then prev, wasFull = nil, nil; return end
        local cur, n = Names()
        local goal = DB().raidGoal or 40
        local full = n >= goal
        if prev and On() and route.map then
            if not toast then toast = Plate(220, 28, -150, { 0.09, 0.07, 0.06, 0.92 }, { 0.42, 0.35, 0.31 }) end
            for nm, cls in pairs(cur) do
                if not prev[nm] then
                    local c = type(cls) == "string" and RAID_CLASS_COLORS and RAID_CLASS_COLORS[cls]
                    local hex = c and ("|cff%02x%02x%02x"):format(c.r * 255, c.g * 255, c.b * 255) or "|cffffffff"
                    Show(toast, ("+1 %s%s|r %s · %d/%d"):format(hex, nm, L("들어왔어요"), n, goal), 3.5)
                end
            end
            for nm in pairs(prev) do
                if not cur[nm] then Show(toast, ("-1 %s %s · %d/%d"):format(nm, L("나갔어요"), n, goal), 3.5) end
            end
            if full and not wasFull then
                if not big then big = Plate(300, 46, -190, { 1, 0.62, 0.72, 0.97 }, { 0.95, 0.5, 0.63 }); big.t:SetTextColor(0.16, 0.06, 0.08); big.t:SetFont(ns.FONT, 18, "") end
                Show(big, ("%s · %d/%d"):format(L("공대가 다 찼어요"), n, goal), 6)
                pcall(PlaySound, SOUNDKIT and SOUNDKIT.READY_CHECK or 8960, "Master")
            end
        end
        prev, wasFull = cur, full
        pcall(Refresh)
    end)
end

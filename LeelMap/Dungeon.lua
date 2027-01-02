-- Leel Map / Dungeon.lua
-- 던전 경로 지도 (B안): 던전 안에서 M → 르엘 지도 위에 그 던전 지도 + 분홍 경로 선 · 방향 화살표
--   · 우두머리 순서 번호 (잡으면 ✓ · 다음 차례는 반짝) · 위에 "다음" 알약 · 번호에 마우스 = 한국어 메모
--   · 층 단추 · 계단(↓↑) 누르면 그 층으로 · 게임이 알려주는 방 이름으로 "여기" 표시
-- 데이터: DungeonData.lua (Forever Dungeon Routes 의 경로 데이터 · MIT)
-- 지도 그림은 게임 것: 고전 던전 = 지도 그림 12장, 포에버 새 던전 = 미니맵 그림 조각

local ADDON, ns = ...
local MEDIA = "Interface\\AddOns\\" .. ADDON .. "\\media\\"
local NUM = MEDIA .. "BarlowCondensed-ExtraBoldItalic.ttf"
local MAP_W, MAP_H, TILE = 1002, 668, 256
local ACC = { 0.949, 0.702, 0.761 }
local INK = { 0.12, 0.08, 0.075 }

local function T(s) local L = _G.LeelUI; if L and L.L then return L.L(s) end return s end
local function IsKo() return (GetLocale and GetLocale() == "koKR") or (_G.LeelUI and _G.LeelUI.lang == "ko") end
local function Pick(ko, en) if IsKo() or not en or en == "" then return ko end return en end
local function FontOf() local L = _G.LeelUI; return (L and L.FONT) or STANDARD_TEXT_FONT end
local function MakeFS(parent, size, color, layer)
    local fs = parent:CreateFontString(nil, layer or "OVERLAY")
    fs:SetFont(FontOf(), size, "")
    if color then fs:SetTextColor(color[1], color[2], color[3], color[4] or 1) end
    fs:SetShadowColor(0, 0, 0, 0.9); fs:SetShadowOffset(1, -1)
    return fs
end
local function DB()
    LeelMapDB = LeelMapDB or {}
    return LeelMapDB
end

----------------------------------------------------------------------
-- 지금 던전 · 층 찾기
----------------------------------------------------------------------
local D
local function Data() D = D or ns.DungeonData; return D end
-- 길 고르기 (DungeonData 의 ways): 고른 길이 있으면 그 길로 만든 경로를 · 없으면 원래 경로를 줘요
--   원래 경로 (routes) 의 멈춤 번호는 드랍 목록이 쓰니까 절대 바꾸지 않아요
ns.wayHooks = {}
local wayMade, waySig = {}, {}
function ns.WayOf(key)
    local W = key and Data() and D.ways and D.ways[key]
    if not W then return end
    local db = LeelMapDB
    -- first = 아직 안 골랐을 때의 길 (첨탑 하층: 요즘 파티는 대부분 부네부터) · 「전부」를 고르면 def
    if W.first and db and not (db.wayFirst and db.wayFirst[key]) then db.wayFirst = db.wayFirst or {}; db.wayFirst[key] = true; if db.pickBy and db.pickBy[key] == "all" then db.pickBy[key] = nil end end
    local id = (db and db.way and db.way[key]) or W.first and not (db and db.pickBy and (db.pickBy[key] == "all" or db.pickBy[key] == "last")) and W.first or W.def
    local r = LeelMapDB and LeelMapDB.drun          -- 도는 걸 보고 이번 판만 바꾼 길
    if r and r.key == key and r.autoWay and not (ns.DungeonPreview and ns.DungeonPreview()) then id = r.autoWay end
    if id then for _, w in ipairs(W) do if w.id == id then
        if W.alt and r and r.key == key and r.halFirst and W.alt[id] then return W.alt[id] end          -- 할리콘을 먼저 잡은 판
        return w
    end end end
end
function ns.WayKey(w)          -- 이 길에 쓰는 열쇠를 가지고 있나
    if not w.need then return false end
    local fn = C_Item and C_Item.GetItemCount or GetItemCount
    local ok, n = pcall(fn or function() return 0 end, w.need)
    return ok and type(n) == "number" and not (issecretvalue and issecretvalue(n)) and n > 0 or false
end
function ns.RouteOf(key)
    local base = key and Data() and D.routes[key]
    if not base then return end
    local w = ns.WayOf(key)
    local has = w and ns.WayKey(w)
    local sig = w and (w.id .. (has and "+" or "")) or ""
    if (waySig[key] or "") ~= sig then waySig[key] = sig; for _, f in ipairs(ns.wayHooks) do f(key) end end
    if not w then return base end
    local ck = key .. ":" .. sig
    if wayMade[ck] then return wayMade[ck] end
    local r = { main = has and w.key or w.main or base.main, side = w.side or not w.main and base.side or {}, notes = base.notes, links = base.links, stops = {} }
    local used = {}
    local function Add(s)
        local a = w.at and w.at[s[6]]
        local must = w.must and w.must[s[6]]          -- 우두머리는 선택이지만 그 자리는 꼭 들러야 하는 곳 (구체자의 정원 콘솔 4개)
        if a or must then
            local c = {}; for k, v in pairs(s) do c[k] = v end
            if a then c[2], c[3], c[4] = a[1], a[2], a[3] end
            if must then c[1], c.opt = "boss", must end
            s = c
        end
        r.stops[#r.stops + 1] = s
    end
    for _, n in ipairs(not has and w.orderNo or w.order) do for _, s in ipairs(base.stops) do if s[6] == n and not used[s] then used[s] = true; Add(s); break end end end
    for _, s in ipairs(base.stops) do if not used[s] and s[6] ~= w.drop then Add(s) end end          -- drop: 이 길에서는 만날 수 없는 우두머리
    wayMade[ck] = r
    return r
end
local byKey = {}
local function Dungeon(key)
    if not next(byKey) and Data() then for _, d in ipairs(D.dungeons) do byKey[d.key] = d end end
    return byKey[key]
end
local function InList(t, v) for _, x in ipairs(t) do if x == v then return true end end return false end

-- 방 이름 (게임이 알려주는 작은 지역 이름) → { 층, u, v }
local function RoomHere(key)
    local rooms = Data() and D.rooms[key]
    if not rooms then return end
    local names = { GetSubZoneText and GetSubZoneText(), GetMinimapZoneText and GetMinimapZoneText() }
    -- 띄어쓰기 · 대소문자 · 숫자 앞 공백이 자료와 달라도 맞춰요 ("메아리동굴" = "메아리 동굴", "제3 발굴지" = "제 3 발굴지")
    local function K(t) return (t:gsub("%s+", ""):lower()) end
    for _, nm in ipairs(names) do
        if type(nm) == "string" and nm ~= "" and not (issecretvalue and issecretvalue(nm)) then
            local kn = K(nm)
            for _, r in ipairs(rooms) do
                if r[1] == nm or r[2] == nm or K(r[1]) == kn or K(r[2]) == kn then
                    local h = { floor = r[3], u = r[4], v = r[5], name = r[1] }
                    if ns.DungeonRoomFix then ns.DungeonRoomFix(key, h) end
                    return h
                end
            end
        end
    end
end

local ckT, ckV = 0, nil
local CurrentKeyRaw
-- 한 인스턴스에 날개가 여럿인데 게임이 지도 번호 · 지역 이름을 안 줄 때 (포에버 혈투의 전장):
--   ① 내가 고른 날개 (경로 지도 왼쪽 [동쪽 · 서쪽 · 북쪽]) ② 들어오기 직전 바깥 자리에서 가장 가까운 입구
local WINGX = {   -- 페랄라스 지도 좌표 (0~100) · 고르면 그 자리도 배워요
    diremaul_north = { { 62.5, 24.9 } },
    diremaul_west = { { 60.3, 30.2 } },
    diremaul_east = { { 64.8, 30.1 }, { 77.1, 36.9 } },
}
local function OutsideMark()
    if IsInInstance() then return end
    local mid = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if not mid or (issecretvalue and issecretvalue(mid)) then return end
    local ok, pos = pcall(C_Map.GetPlayerMapPosition, mid, "player")
    if not ok or not pos then return end
    local okx, x, y = pcall(pos.GetXY, pos)
    if not okx or not x or (issecretvalue and (issecretvalue(x) or issecretvalue(y))) then return end
    local okn, mi = pcall(C_Map.GetMapInfo, mid)
    DB().lastOut = { name = okn and mi and mi.name or "", x = x * 100, y = y * 100, t = time() }
end
local function ByEntrance(cands)
    local lo = DB().lastOut
    -- 들어오기 직전(입장 2분 안)에 남긴 바깥 자리만 · 던전 안에서 오래 있어도 그대로 써요
    local et = DB().enterT
    if not lo or not et or (lo.t or 0) > et or (et - (lo.t or 0)) > 120 then return nil end
    -- 스트라솔름: 정문은 역병지대 지도 왼쪽 · 정비용 입구(후문)는 오른쪽
    if cands[1] and cands[1].inst == 329 and type(lo.name) == "string" and (lo.name:find("동부 역병지대", 1, true) or lo.name:find("Eastern Plaguelands", 1, true)) then
        return lo.x > 38 and "stratholme_ud" or "stratholme"
    end
    -- 입구 앞에서는 게임이 대륙 지도(동부 왕국) 자리를 줘요: 정문 55.0 · 정비용 57.0
    if cands[1] and cands[1].inst == 329 and type(lo.name) == "string" and (lo.name:find("동부 왕국", 1, true) or lo.name:find("Eastern Kingdoms", 1, true)) and lo.y > 14 and lo.y < 22 and lo.x > 52 and lo.x < 60 then
        return lo.x > 56 and "stratholme_ud" or "stratholme"
    end
    if not (type(lo.name) == "string" and (lo.name:find("페랄라스", 1, true) or lo.name:find("Feralas", 1, true))) then return nil end
    local best, bd
    local learned = DB().wingSeen or {}
    for _, d in ipairs(cands) do
        local pts = {}
        for _, p in ipairs(WINGX[d.key] or {}) do pts[#pts + 1] = p end
        for _, p in ipairs(learned[d.key] or {}) do pts[#pts + 1] = p end
        for _, p in ipairs(pts) do
            local dd = (p[1] - lo.x) ^ 2 + (p[2] - lo.y) ^ 2
            if not bd or dd < bd then best, bd = d.key, dd end
        end
    end
    if bd and bd < 64 then return best end   -- 8칸 안쪽만
end
local function CurrentKey()
    -- 1초에 한 번만 다시 찾아요 (지도 열려 있는 동안 여러 곳에서 자주 불러요)
    local now = GetTime()
    if now - ckT < 1 then return ckV end
    ckT, ckV = now, CurrentKeyRaw()
    return ckV
end
function CurrentKeyRaw()
    if not Data() then return end
    local inInst, kind = IsInInstance()
    if not inInst or (kind ~= "party" and kind ~= "raid") then return end
    local iname, _, _, _, _, _, _, instID = GetInstanceInfo()
    if issecretvalue and issecretvalue(instID) then instID = nil end
    local cands = {}
    if instID then for _, d in ipairs(D.dungeons) do if d.inst == instID then cands[#cands + 1] = d end end end
    if #cands == 0 then
        -- 인스턴스 번호가 데이터와 다를 때 (포에버 패치 등): 인스턴스 이름 · 지역 이름으로
        local names = { iname, GetRealZoneText and GetRealZoneText(), GetZoneText and GetZoneText() }
        for _, nm in ipairs(names) do
            if type(nm) == "string" and nm ~= "" and not (issecretvalue and issecretvalue(nm)) then
                for _, d in ipairs(D.dungeons) do if d.ko == nm or d.en == nm then cands[#cands + 1] = d end end
                if #cands == 0 then
                    -- "혈투의 전장" 처럼 날개 이름 앞부분만 같을 때
                    for _, d in ipairs(D.dungeons) do if d.ko:sub(1, #nm) == nm or d.en:sub(1, #nm) == nm then cands[#cands + 1] = d end end
                end
                if #cands > 0 then break end
            end
        end
    end
    if #cands <= 1 then return cands[1] and cands[1].key end
    local pick = DB().wingPick
    if pick and (pick.inst == nil or pick.inst == instID) then
        for _, d in ipairs(cands) do if d.key == pick.key then return d.key end end
    end
    -- 한 인스턴스에 여러 날개 (붉은십자군 수도원 · 혈투의 전장 …): 게임 지도 번호 · 방 이름으로
    local mid = C_Map and C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    if mid and not (issecretvalue and issecretvalue(mid)) then
        for _, d in ipairs(cands) do if InList(d.floors, mid) then return d.key end end
    end
    -- 지도 번호가 데이터와 다를 때 (포에버 번호 등): 지금 지도 이름 = 그 날개 층 이름이면
    if mid and not (issecretvalue and issecretvalue(mid)) and C_Map and C_Map.GetMapInfo then
        local okM, mi = pcall(C_Map.GetMapInfo, mid)
        local mname = okM and mi and mi.name
        if type(mname) == "string" and mname ~= "" and not (issecretvalue and issecretvalue(mname)) then
            for _, d in ipairs(cands) do
                for _, fl in ipairs(d.floors or {}) do
                    local okF, fi = pcall(C_Map.GetMapInfo, fl)
                    if okF and fi and fi.name == mname then return d.key end
                end
            end
        end
    end
    for _, d in ipairs(cands) do if RoomHere(d.key) then return d.key end end
    -- 작은 지역 이름에 날개 이름이 들어 있으면 (혈투의 전장: 고르독 = 북쪽 · 굽이나무 = 동쪽 · 왕궁 정원 = 서쪽)
    local WING = {
        diremaul_north = { "고르독", "Gordok" },
        diremaul_east = { "굽이나무", "엘드레타르", "Warpwood", "Eldreth" },
        diremaul_west = { "왕궁", "귀족", "이몰타르", "Capital", "Highborne", "Immol" },
    }
    local subs = { GetSubZoneText and GetSubZoneText(), GetMinimapZoneText and GetMinimapZoneText() }
    if mid and not (issecretvalue and issecretvalue(mid)) and C_Map and C_Map.GetMapInfo then
        local okM, mi = pcall(C_Map.GetMapInfo, mid); if okM and mi then subs[#subs + 1] = mi.name end
    end
    for _, nm in ipairs(subs) do
        if type(nm) == "string" and nm ~= "" and not (issecretvalue and issecretvalue(nm)) then
            for _, d in ipairs(cands) do
                for _, w in ipairs(WING[d.key] or {}) do if nm:find(w, 1, true) then return d.key end end
            end
        end
    end
    return ByEntrance(cands) or cands[1].key
end

----------------------------------------------------------------------
-- 이번 판 기록 (잡은 우두머리)
----------------------------------------------------------------------
local function Run(key)
    local pk, pr = nil, nil
    if ns.DungeonPreview then pk, pr = ns.DungeonPreview() end
    if pk and pk == key then return pr end
    local db = DB()
    local r = db.drun
    if not r or r.key ~= key then
        -- 날개를 잠깐 잘못 알아봐도 (죽고 다시 들어올 때) 기록을 잃지 않게: 하던 판은 옆에 두었다가 그 던전으로 돌아오면 이어요
        db.runOld = db.runOld or {}
        if r then db.runOld[r.key] = (next(r.done or {}) or r.go) and r or nil end
        local o = db.runOld[key]; db.runOld[key] = nil
        if o and not o.stale and time() - (o.t or 0) < 30 * 60 then r = o
        else r = { key = key, t = time(), t0 = time(), done = {}, kt = {} } end
        db.drun = r
    end
    return r
end
local function StopDone(run, s)
    local enc = s[9]
    if not enc or #enc == 0 then return run.done["s:" .. s[5]] end
    for _, e in ipairs(enc) do if run.done[e] then return true end end
    return false
end
-- 우두머리만 번호 (순서대로) · 다음 차례
local function Bosses(route)
    local list = {}
    for _, s in ipairs(route.stops) do if s[1] == "boss" then list[#list + 1] = s end end
    return list
end
-- 마지막으로 잡은 우두머리 (전투 끝 기록)
local function LastBoss(run, bosses)
    if not run.lastEnc then return end
    for i, bs in ipairs(bosses) do
        if bs[9] then for _, e in ipairs(bs[9]) do if e == run.lastEnc then return bs, i end end
        elseif run.lastEnc == "s:" .. bs[5] then return bs, i end
    end
end
-- 다음 차례: 경로 순서대로가 기본이지만, 순서를 건너뛰어 잡고 있으면 (거꾸로 도는 파티 등)
--   마지막으로 잡은 우두머리에서 가장 가까운 남은 우두머리 (같은 층 먼저)
--   직팟: 건너뛰기로 한 우두머리는 없는 셈 쳐요
--   콘솔만 채우고 우두머리는 안 잡은 곳 (opt): 뒤 우두머리를 둘 잡았거나 마지막을 잡았으면 지나간 걸로 쳐요 · hand = 손으로 건너뛴 것만
local function Skipped(key, bs, hand)
    local a = DB().skip; a = a and key and a[key]
    if a and a[bs[6]] then return true end
    local run = DB().drun
    if hand or not run or run.key ~= key or StopDone(run, bs) then return false end
    if run.want == bs[6] then return false end          -- 지금 그 우두머리 방에 들어와 있어요
    if run.pass and run.pass[bs[6]] then return true end          -- 안 잡고 지나간 선택 우두머리 (첨탑 하층 둠하울)
    -- 안 잡아도 막보까지 가는 우두머리: 그 뒤 우두머리를 잡았으면 지나친 거예요 (스칼로맨스에서 잔다이스가 자꾸 다음으로 나오던 일)
    local need = ns.DungeonNeed and ns.DungeonNeed[key]
    if need and not need[bs[6]] then
        local on
        for _, s in ipairs(ns.RouteOf(key).stops) do
            if s == bs then on = true elseif on and s[1] == "boss" and StopDone(run, s) then return true end
        end
    end
    if not bs.opt then return false end
    local on, n, last = false, 0, nil
    for _, s in ipairs(ns.RouteOf(key).stops) do
        if s == bs then on = true
        elseif on and s[1] == "boss" and not (bs.opt ~= "console" and bs.opt ~= true and s.opt) then last = s; if StopDone(run, s) then n = n + 1 end end
    end
    if bs.opt == "troll" or bs.opt == "kill" or bs.opt == "pass" then return n > 0 end          -- 트롤 여섯은 꼭 잡아야 해요: 잠말란을 잡았으면 다 잡은 셈
    return n >= 2 or (last and StopDone(run, last)) and true or false
end
local function NextBoss(run, bosses)
    -- 순서와 다르게 먼저 싸우고 있으면 (스트라솔름 후문 2번부터 …) 그 우두머리가 지금 차례예요 · 전멸해도 2분은 그대로
    local ft = ns.DungeonFight or ns.DungeonFought
    if ft and ft.key == run.key and (ft == ns.DungeonFight or GetTime() - (ft.t or 0) < 120) then
        for i, bs in ipairs(bosses) do if bs == ft.s and not StopDone(run, bs) then return i end end
    end
    if run.want then for i, bs in ipairs(bosses) do if bs[6] == run.want and not StopDone(run, bs) and not Skipped(run.key, bs) then return i end end end
    -- 안 잡은 앞 우두머리로 되돌아가는 중이면 그 우두머리가 다음 (지도가 뒤로 걷는 걸 알아채면 적어 둬요)
    if run.turn and run.backEnc == run.lastEnc then
        for i, bs in ipairs(bosses) do if bs[6] == run.turn and not StopDone(run, bs) and not Skipped(run.key, bs) then return i end end
    end
    local first
    for i, bs in ipairs(bosses) do if not StopDone(run, bs) and not Skipped(run.key, bs) then first = i; break end end
    if not first then return end
    local lb, li = LastBoss(run, bosses)
    if not lb or li == first - 1 or ns.DungeonNeed and ns.DungeonNeed[run.key] then return first end          -- 꼭 잡을 우두머리가 정해진 던전은 순서대로 남은 첫 우두머리
    if li < first then
        local gap = false
        for i = li + 1, first - 1 do if not Skipped(run.key, bosses[i]) then gap = true end end
        if not gap then return first end
    end
    local best, bd
    for i, bs in ipairs(bosses) do
        if not StopDone(run, bs) and not Skipped(run.key, bs) then
            local d = (bs[3] - lb[3]) ^ 2 + (bs[4] - lb[4]) ^ 2 + ((bs[2] ~= lb[2]) and 4 or 0)
            if not bd or d < bd then best, bd = i, d end
        end
    end
    return best or first
end

-- 지금 여기쯤 (B안): 화면에 뜬 몹 이름표 · 내 대상 · 마우스 · 우두머리 전투로 본 「근처」 멈춤
--   게임이 던전 안 좌표를 안 줘서 (포에버) 경로 자료의 우두머리 · 희귀 · 선택 몹 이름으로 짚어요
local seen = { key = nil, s = nil, t = 0 }
local nameIdx = {}      -- [던전 열쇠] = { [이름] = 멈춤 } · 띄어쓰기 · 대소문자는 달라도 맞춰요
local function NameKey(n) return (n:gsub("%s+", ""):lower()) end
local function StopByName(key, nm)
    local map = nameIdx[key]
    if not map then
        map = {}; nameIdx[key] = map
        local route = Data() and ns.RouteOf(key)
        if route then
            for _, st in ipairs(route.stops) do
                if st[1] == "boss" or st[1] == "rare" or st[1] == "optional" then
                    for _, n in ipairs({ st[5], st[6] }) do if type(n) == "string" and n ~= "" then map[NameKey(n)] = st end end
                end
            end
        end
    end
    return map[NameKey(nm)]
end
-- 지금 지도에 없는 이름인데 같은 던전 다른 쪽(정문 · 정비용 …)의 우두머리면: 그쪽 지도로 바꿔요
local function OtherWing(key, nm)
    local inst
    for _, d in ipairs(D.dungeons) do if d.key == key then inst = d.inst end end
    if not inst then return end
    for _, d in ipairs(D.dungeons) do
        if d.inst == inst and d.key ~= key then
            local st = StopByName(d.key, nm)
            if st and st[1] == "boss" then
                DB().wingPick = { key = d.key, inst = inst }; ckT = 0
                return st
            end
        end
    end
end
local Paint
local function Saw(st)
    local key = CurrentKey()
    if not (key and st) then return end
    local changed = seen.s ~= st or GetTime() - seen.t > 20
    seen.key, seen.s, seen.t = key, st, GetTime()
    if changed and V and V:IsShown() and Paint then Paint() end
    if changed and ns.DungeonNearToast then pcall(ns.DungeonNearToast, key, st) end
end
local function SawUnit(u)
    if not (IsInInstance and IsInInstance()) then return end
    local ok, nm = pcall(UnitName, u)
    if not ok or type(nm) ~= "string" or (issecretvalue and issecretvalue(nm)) then return end
    local key = CurrentKey()
    if not key then return end
    local st = StopByName(key, nm) or OtherWing(key, nm)
    -- 멀리서 파티의 대상을 따라 잡은 거면 (안 보이는 거리): 근처가 아니에요
    local okV, vis = pcall(UnitIsVisible, u)
    if okV and vis == false then return end
    Saw(st)
end
do
    local pe = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "PLAYER_TARGET_CHANGED", "UPDATE_MOUSEOVER_UNIT", "ENCOUNTER_START", "ENCOUNTER_END", "PLAYER_ENTERING_WORLD" }) do pcall(pe.RegisterEvent, pe, e) end
    -- 내가 그 싸움에 있었나 (늦게 들어왔거나 멀리 있을 때 파티가 잡은 것은 잡은 표시만 · 내 자리는 그대로 · 2027-01-01 나락 입구에서 심판장으로 튀던 일)
    local wait
    local function InFight() if not UnitAffectingCombat then return true end local ok, v = pcall(UnitAffectingCombat, "player"); return ok and not (issecretvalue and issecretvalue(v)) and v and true or false end
    local function Join()
        ns.DungeonMine = true
        if wait then ns.DungeonFight = wait; Saw(wait.s); wait = nil; if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end end
    end
    pcall(pe.RegisterEvent, pe, "PLAYER_REGEN_DISABLED")
    function ns.DungeonWasThere() return ns.DungeonMine or InFight() end
    pe:SetScript("OnEvent", function(_, e, a1)
        if e == "PLAYER_REGEN_DISABLED" then Join() return end
        if e == "PLAYER_ENTERING_WORLD" then ns.DungeonMine, wait = nil, nil end
        if e == "NAME_PLATE_UNIT_ADDED" then SawUnit(a1)
        elseif e == "PLAYER_TARGET_CHANGED" then SawUnit("target")
        elseif e == "UPDATE_MOUSEOVER_UNIT" then SawUnit("mouseover")
        elseif e == "ENCOUNTER_END" or e == "PLAYER_ENTERING_WORLD" then
            local f = ns.DungeonFight
            if f then f.t = GetTime() end
            ns.DungeonFought = e == "ENCOUNTER_END" and f or nil
            ns.DungeonFight, wait = nil, nil
        elseif e == "ENCOUNTER_START" then
            ns.DungeonMine = nil
            if InFight() then Join() end
            if not a1 or (issecretvalue and issecretvalue(a1)) then return end
            local key = CurrentKey()
            if not (key and Data()) then return end
            local function Find(k)
                local route = ns.RouteOf(k)
                for _, st in ipairs(route and route.stops or {}) do
                    if st[9] then for _, id in ipairs(st[9]) do if id == a1 then return st end end end
                end
            end
            local st = Find(key)
            if not st then       -- 같은 던전 다른 쪽(정문 · 후문)의 우두머리면 그쪽 지도로
                local inst
                for _, d in ipairs(D.dungeons) do if d.key == key then inst = d.inst end end
                for _, d in ipairs(D.dungeons) do
                    if not st and inst and d.inst == inst and d.key ~= key then
                        st = Find(d.key)
                        if st then key = d.key; DB().wingPick = { key = key, inst = inst }; ckT = 0 end
                    end
                end
            end
            if not st then return end
            wait = { key = key, s = st }
            if ns.DungeonMine then Join() end
            if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end
        end
    end)
end
function ns.DungeonSeen() return seen end
-- 게임이 우두머리 전투로 안 알려 주는 작은 우두머리 (가라앉은 사원 트롤 여섯): 이름표가 죽은 걸 보거나, 싸우던 이름표가 사라지고 싸움이 끝나면 잡은 걸로 적어요
do
    local plate, gone, t = {}, {}, 0
    local NPC = { [264773] = "Bossman Toof" }
    local function Read(fn, u) local ok, v = pcall(fn, u); if ok and not (issecretvalue and issecretvalue(v)) then return v end end
    local function Troll(u)
        local key = CurrentKey()
        local route = key and D.ways and D.ways[key] and ns.RouteOf(key)
        if not route then return end
        local nm, guid = Read(UnitName, u), Read(UnitGUID, u)
        nm = type(nm) == "string" and NameKey(nm) or nil
        local who = type(guid) == "string" and NPC[tonumber((select(6, strsplit("-", guid)))) or 0]          -- 한국어 이름을 모르는 우두머리는 몬스터 번호로
        for _, s in ipairs(route.stops) do if (s.opt == "troll" or s.opt == "kill") and (who == s[6] or nm and (NameKey(s[5]) == nm or NameKey(s[6]) == nm)) then return s, key end end
    end
    local function Kill(s)
        local key = CurrentKey()
        if key and not StopDone(Run(key), s) and ns.DungeonKilled then ns.DungeonKilled(key, s[9] and s[9][1] or "s:" .. s[5]) end
    end
    local f = CreateFrame("Frame")
    for _, e in ipairs({ "NAME_PLATE_UNIT_ADDED", "NAME_PLATE_UNIT_REMOVED", "PLAYER_REGEN_DISABLED", "PLAYER_REGEN_ENABLED", "PLAYER_ENTERING_WORLD" }) do pcall(f.RegisterEvent, f, e) end
    f:SetScript("OnEvent", function(_, e, u)
        if e == "NAME_PLATE_UNIT_ADDED" then
            local s = Troll(u)
            plate[u] = s and { s = s } or nil
            if s then gone[s[6]] = nil end
        elseif e == "NAME_PLATE_UNIT_REMOVED" then
            local p = plate[u]; plate[u] = nil
            if not p then return end
            if Read(UnitIsDead, u) == true then Kill(p.s) elseif p.hot then gone[p.s[6]] = { s = p.s, t = GetTime() } end
        elseif e == "PLAYER_REGEN_DISABLED" then gone = {}
        elseif e == "PLAYER_REGEN_ENABLED" then
            if Read(UnitIsDeadOrGhost, "player") ~= false then gone = {} return end
            for _, g in pairs(gone) do Kill(g.s) end
            gone = {}
        else plate, gone = {}, {} end
    end)
    f:SetScript("OnUpdate", function(_, el)
        t = t + el
        if t < 0.3 then return end
        t = 0
        if not next(plate) then return end
        for u, p in pairs(plate) do
            if Read(UnitIsDead, u) == true then plate[u] = nil; Kill(p.s) return end
            if Read(UnitAffectingCombat, u) == true and Read(UnitAffectingCombat, "player") then p.hot = true end
        end
    end)
end
-- 가라앉은 사원: 발코니도 아래 큰 방도 이름이 「희생의 구덩이」라서, 트롤이 남았으면 위층으로 봐요
-- 마라우돈: 어느 입구로 들어왔는지 첫 방 이름으로 알아서 맞는 길로 바꿔요 (판마다 한 번 · 아직 아무도 안 잡았을 때만)
ns.WAYDOOR = { gnomeregan = { ["기계공학 연구소"] = "back" }, uldaman = { ["메아리 동굴"] = "back" }, maraudon = { ["썩은포자 동굴"] = "all", ["악의 동굴"] = "purple", ["대지노래 폭포"] = "princess" } }
-- 첨탑 하층: 지역 이름이 여러 층에 걸쳐 있어서 잡은 우두머리로 자리를 골라요 (2027-01-01 실제 판 기록으로 맞춤)
function ns.SpireRoom(key, h)
    local n, run, got = h.name, Run(key), {}
    for _, s in ipairs(D.routes[key].stops) do if StopDone(run, s) then got[s[6]] = true end end
    local omokk, voone, vosh, smold, zig, hal, wyrm = got["Highlord Omokk"], got["War Master Voone"], got["Shadow Hunter Vosh'gajin"], got["Mother Smolderweb"], got["Quartermaster Zigris"], got["Halycon"], got["Overlord Wyrmthalak"]
    if hal and not zig then run.halFirst = true end
    if n == "할리콘의 둥지" or n == "창고" or n == "전투의 방" then run.pass = run.pass or {}; run.pass["Urok Doomhowl"] = true end
    if not omokk and not got["Urok Doomhowl"] and ((ns.WayOf(key) or {}).id or ""):sub(1, 3) == "low" then run.pass = run.pass or {}; run.pass["Urok Doomhowl"] = true end          -- 오모크의 머리가 없으면 부를 수 없어요
    h.min = nil          -- 이 이름이면 적어도 여기까지는 왔어요
    h.max = nil          -- 이 이름 안에서는 여기보다 더 갈 수 없어요 (이름이 바뀌는 경계)
    if n == "검은바위 첨탑" and not (omokk or voone) then h.max = ((ns.WayOf(key) or {}).id or ""):sub(1, 3) == "low" and { 253, 0.4132, 0.448 } or { 253, 0.477, 0.452 } return end
    if n == "전투의 방" and not wyrm then run.pass = run.pass or {}; run.pass["Quartermaster Zigris"] = true; if not hal then run.pass["Halycon"], run.pass["Gizrul the Slavener"] = true, true end end      -- 안 잡고 올라왔으면 지나친 것
    if n == "모크둠" then
        -- 부네도 안 잡고 오모크에게 왔으면 정식 길 · 거미 굴에서 올라오다 이 이름이 잠깐 스치면 자리를 옮기지 않아요
        if not voone and not vosh and not omokk and not run.autoWay and ((ns.WayOf(key) or {}).id or ""):sub(1, 3) == "low" and not (ns.DungeonPreview and ns.DungeonPreview()) then
            run.autoWay = "all"; run.refix = 3; if ns.DungeonOverRefresh then C_Timer.After(0, ns.DungeonOverRefresh) end
        elseif voone and not wyrm and not omokk and ns.DungeonSpot then
            local fl, x, y = ns.DungeonSpot(key); if fl then h.floor, h.u, h.v, h.exact = fl, x, y, true end
        end
        return
    end
    if n == "할리콘의 둥지" then if not zig and not hal and not run.halFirst then run.halFirst = true; run.refix = 3 end; h.floor, h.u, h.v, h.exact = 254, 0.3735, 0.827, true return end
    if n == "전투의 방" then h.floor, h.u, h.v, h.exact = 255, 0.513, 0.5985, not wyrm or nil return end
    if n ~= "호드마르 도시" and n ~= "타즈알라올" and n ~= "그물걸이 통로" then return end
    -- 오모크를 안 잡고 아래로 먼저 왔으면: 이번 판만 「부네부터」 길로
    if n == "타즈알라올" and not omokk and not run.autoWay and (ns.WayOf(key) or {}).id == "all" and not (ns.DungeonPreview and ns.DungeonPreview()) then
        run.autoWay = "low"; if ns.DungeonOverRefresh then C_Timer.After(0, ns.DungeonOverRefresh) end
    end
    local low = ((ns.WayOf(key) or {}).id or ""):sub(1, 3) == "low"
    local function At(f, u, v) h.floor, h.u, h.v = f, u, v; h.exact = true end
    if n == "타즈알라올" then if vosh then h.max = { 251, 0.5386, 0.6695 } elseif low and not voone then h.min = { 250, 0.6505, 0.4905 } end
    elseif n == "그물걸이 통로" then if smold then h.max = { 251, 0.498, 0.7379 } end
    elseif wyrm then h.max = nil
    elseif hal or zig or got["Urok Doomhowl"] or smold then h.max = { 255, 0.505, 0.5988 }
    elseif vosh then h.max = { 250, 0.5400, 0.7022 }
    elseif low and not voone then h.max = { 250, 0.6505, 0.4905 } end
    local fl, x, y, room
    if ns.DungeonSpot then fl, x, y, room = ns.DungeonSpot(key) end
    if fl and (room == n or n == "호드마르 도시" and room == "모크둠" and smold and not wyrm) and (n == "호드마르 도시" or fl == 250 or fl == 251) then
        if n == "타즈알라올" and vosh then At(251, 0.5386, 0.6695) else At(fl, x, y) end
        return
    end          -- 이 이름 안에서 걷는 중이면 짐작한 자리를 그대로
    if n == "타즈알라올" then
        if not voone and low then At(250, 0.6505, 0.4905) elseif not voone then At(251, 0.6326, 0.577) end
    elseif n == "그물걸이 통로" then
        if not smold then At(250, 0.54, 0.7022) else At(251, 0.633, 0.74) end
    elseif wyrm then At(255, 0.505, 0.5988)
    elseif hal or zig then if zig then At(254, 0.5118, 0.8073) else At(254, 0.381, 0.799) end
        if hal and zig and run.halFirst ~= true then At(254, 0.381, 0.799) end
    elseif got["Urok Doomhowl"] then At(253, 0.4434, 0.5904)
    elseif smold then At(252, 0.492, 0.7265)
    elseif vosh then At(250, 0.526, 0.692)
    elseif voone then At(250, 0.6505, 0.4905)
    elseif omokk then At(252, 0.4727, 0.5827)
    elseif low then At(253, 0.4138, 0.455)
    else At(252, 0.4948, 0.4531) end
end
-- 이 방에 왔으면 그 앞의 안 잡아도 되는 우두머리는 지나친 거예요
ns.ROOMPASS = { scholomance = { ["대형 납골당"] = { "Jandice Barov" }, ["스칼로맨스 강당>"] = { "Marduk Blackpool", "Vectus" }, ["교장의 연구실"] = { "Jandice Barov", "Marduk Blackpool", "Vectus", "Ras Frostwhisper" } } }
ns.ROOMWANT = { scholomance = { ["연구소"] = "Ras Frostwhisper", ["저주받은 자의 전당"] = "Doctor Theolen Krastinov", ["집회실"] = "Instructor Malicia", ["라베니안 납골당"] = "The Ravenian", ["바로브 가문 납골당"] = "Lord Alexei Barov", ["어둠의 납골당"] = "Lady Illucia Barov", ["비밀의 전당"] = "Lorekeeper Polkelt" } }
function ns.DungeonRoomFix(key, h)
    -- 대형 납골당은 위층(307)의 큰 방 이름이자 들창어금니가 있는 아래층(308) 이름이에요: 계단을 내려간 걸로 짐작될 때만 아래층
    if key == "scholomance" and h.name == "대형 납골당" and ns.DungeonSpot then
        local f, _, v = ns.DungeonSpot(key)
        if f == 308 and v > 0.55 then h.exact = nil else h.floor, h.u, h.v = 307, 0.3520, 0.6500 end
    end
    -- 교장 직팟으로 골랐는데 「소환의 방」이 떴으면 뛰어내리지 않고 계단으로 걸어간 것: 이번 판만 보통 길로 (2027-01-02 실제 판)
    if key == "scholomance" and h.name == "소환의 방" and not (ns.DungeonPreview and ns.DungeonPreview()) and (ns.WayOf(key) or {}).id == "head" then
        local r, got = Run(key), nil
        for _, s in ipairs(D.routes[key].stops) do if s[6] == "Rattlegore" and StopDone(r, s) then got = true end end
        if not got and not r.autoWay then r.autoWay = "all"; r.refix = 3; r.redo = "성골 보관실"; if ns.DungeonOverRefresh then C_Timer.After(0, ns.DungeonOverRefresh) end end
    end
    -- 순서와 달라도 그 우두머리 방에 들어왔으면 그 우두머리가 다음 (스칼로맨스 연구소 = 라스 · 2027-01-02)
    local wr = ns.ROOMWANT[key]
    if wr and not (ns.DungeonPreview and ns.DungeonPreview()) then Run(key).want = wr[h.name] end
    local ps = ns.ROOMPASS[key] and ns.ROOMPASS[key][h.name]
    if ps and not (ns.DungeonPreview and ns.DungeonPreview()) then local r = Run(key); r.pass = r.pass or {}; for _, n in ipairs(ps) do r.pass[n] = true end end
    local wd = ns.WAYDOOR[key]
    local id = wd and wd[h.name]
    if id then
        local r = Run(key)
        if not r.wayDoor and not next(r.done) and not (ns.DungeonPreview and ns.DungeonPreview()) then
            r.wayDoor = id
            local w = ns.WayOf(key)
            if w and w.id ~= id then
                C_Timer.After(0, function()
                    local hit
                    for _, x in ipairs(D.ways[key]) do if x.id == id and x.ko then hit = x end end
                    ns.DungeonWaySet(key, hit)
                    if not hit then ns.DungeonWayAll(key) end
                    ns.DungeonWayTouch(); if ns.DungeonOverRefresh then ns.DungeonOverRefresh() end
                    print("|cfff2b3c2[" .. T("르엘 지도") .. "]|r " .. (T("들어온 입구에 맞춰 길을 바꿨어요: %s")):format(T(hit and hit.ko or "전부")))
                end)
            end
        end
    end
    -- 첨탑 하층 "호드마르 도시" 는 세 층에 걸친 이름: 잡은 우두머리로 어느 쪽인지 골라요 (둠하울 앞에서 오모크 방으로 튀던 일)
    if key == "lowerblackrock" then ns.SpireRoom(key, h) end
    -- 하이잘 정상: 「뿌리의 나선로」 는 땅 위 반달라 자리와 그 밑 둥근 방이 같이 쓰는 이름 · 산 위 우두머리를 거의 다 잡았으면 아래
    if key == "hyjalsummit" and h.name == "뿌리의 나선로" then
        local r, n = Run(key), 0
        for _, s in ipairs(D.routes[key].stops) do if s[2] == 1029811 and StopDone(r, s) then n = n + 1 end end
        if n < 7 then h.floor, h.u, h.v = 1029811, 0.2804, 0.4034 end
    end
    if key ~= "sunkentemple" then return end
    local run = Run(key)
    if h.floor == 220 and h.name ~= "희생의 구덩이" then run.low = true elseif h.floor ~= 220 then run.low = nil end
    if h.name ~= "희생의 구덩이" or run.low then return end
    for _, s in ipairs(ns.RouteOf(key).stops) do
        if s.opt == "troll" and not StopDone(run, s) and not Skipped(key, s) then h.floor = s[2]; return end
    end
end

----------------------------------------------------------------------
-- 화면
----------------------------------------------------------------------
local V                 -- 덮개 (지도 칸 전체)
local cv                -- 1002x668 그림판 (크기에 맞게 늘이고 줄여요)
local cur = { key = nil, floor = nil }
local hiddenByUser = false
local openMapID, openT
local previewKey     -- 허브 미리 보기 (던전 밖에서도)
local seenKey        -- 던전 밖: OpenMap 이나 게임 지도가 띄운 던전 지도 (그 던전 경로로 바꿔 보여줘요)

local pools = { tex = {}, arr = {}, line = {}, btn = {} }
local used = { tex = 0, arr = 0, line = 0, btn = 0 }
local function ResetPools()
    for _, k in ipairs({ "tex", "arr", "line", "btn" }) do
        for i = 1, #pools[k] do pools[k][i]:Hide() end
        used[k] = 0
    end
end
local function Tex(layer, sub, arrow)
    local k = arrow and "arr" or "tex"
    used[k] = used[k] + 1
    local t = pools[k][used[k]]
    if not t then t = (arrow and V.arrowLayer or cv):CreateTexture(nil, "BACKGROUND"); pools[k][used[k]] = t end
    t:SetDrawLayer(layer or "BACKGROUND", sub or 0)
    t:SetVertexColor(1, 1, 1, 1); t:SetTexCoord(0, 1, 0, 1); t:SetRotation(0)
    t:ClearAllPoints(); t:Show()
    return t
end
local function Line(x1, y1, x2, y2, w, r, g, b, a, sub, glow)
    used.line = used.line + 1
    local l = pools.line[used.line]
    if not l then l = V.lineLayer:CreateLine(nil, "ARTWORK"); pools.line[used.line] = l end
    l:SetDrawLayer("ARTWORK", sub or 0)
    if glow then
        -- 내비게이션 빛: 가운데가 진하고 가장자리로 흐려지는 그림을 선 굵기 방향으로
        l:SetTexture(MEDIA .. "glowline"); l:SetVertexColor(r, g, b, a or 1); l:SetBlendMode("ADD")
    else
        l:SetBlendMode("BLEND"); l:SetColorTexture(r, g, b, a or 1)
    end
    l:SetThickness(w)
    l:SetStartPoint("TOPLEFT", cv, x1 * MAP_W, -y1 * MAP_H)
    l:SetEndPoint("TOPLEFT", cv, x2 * MAP_W, -y2 * MAP_H)
    l:Show()
    return l
end
local function Pin(size)
    used.btn = used.btn + 1
    local b = pools.btn[used.btn]
    if not b then
        b = CreateFrame("Button", nil, V.pinLayer)
        b.bg = b:CreateTexture(nil, "ARTWORK"); b.bg:SetTexture(MEDIA .. "circle"); b.bg:SetAllPoints()
        b.ring = b:CreateTexture(nil, "BORDER"); b.ring:SetTexture(MEDIA .. "circle")
        b.ring:SetPoint("TOPLEFT", -3, 3); b.ring:SetPoint("BOTTOMRIGHT", 3, -3)
        b.glow = b:CreateTexture(nil, "BACKGROUND"); b.glow:SetTexture(MEDIA .. "circle")
        b.glow:SetPoint("TOPLEFT", -9, 9); b.glow:SetPoint("BOTTOMRIGHT", 9, -9); b.glow:SetBlendMode("ADD")
        b.fs = b:CreateFontString(nil, "OVERLAY"); b.fs:SetFont(NUM, 19, ""); b.fs:SetPoint("CENTER", 0, 0)
        b.icon = b:CreateTexture(nil, "OVERLAY"); b.icon:SetPoint("CENTER"); b.icon:SetSize(14, 14)
        -- 르엘 BiS: 이 우두머리가 주는 "내게 좋은 템" 아이콘 (금빛 테 = BiS · 초록 테 = 업그레이드)
        b.dropEdge = b:CreateTexture(nil, "OVERLAY", nil, 5); b.dropEdge:SetSize(24, 24); b.dropEdge:SetPoint("LEFT", b, "RIGHT", 2, 8)
        b.drop = b:CreateTexture(nil, "OVERLAY", nil, 6); b.drop:SetPoint("TOPLEFT", b.dropEdge, "TOPLEFT", 2, -2); b.drop:SetPoint("BOTTOMRIGHT", b.dropEdge, "BOTTOMRIGHT", -2, 2)
        b.drop:SetTexCoord(0.08, 0.92, 0.08, 0.92)
        b.dropN = b:CreateFontString(nil, "OVERLAY"); b.dropN:SetFont(NUM, 13, "OUTLINE"); b.dropN:SetPoint("BOTTOMLEFT", b.dropEdge, "BOTTOMRIGHT", 1, -2)
        -- B안 메달: 금테 · 해골 · 번호 리본 · 템 동전
        b.rim = b:CreateTexture(nil, "ARTWORK", nil, 2); b.rim:SetTexture(MEDIA .. "med_rim")
        b.rim:SetPoint("TOPLEFT", -2, 2); b.rim:SetPoint("BOTTOMRIGHT", 2, -2)
        b.skull = b:CreateTexture(nil, "ARTWORK", nil, 3); b.skull:SetTexture(MEDIA .. "med_skull"); b.skull:SetPoint("CENTER", 0, 1)
        b.rib = b:CreateTexture(nil, "OVERLAY", nil, 1); b.rib:SetTexture(MEDIA .. "med_ribbon"); b.rib:SetSize(22, 12)
        b.rib:SetPoint("CENTER", b, "BOTTOM", 0, -2)
        b.ribfs = b:CreateFontString(nil, "OVERLAY", nil, 2); b.ribfs:SetFont(NUM, 11, ""); b.ribfs:SetPoint("CENTER", b.rib, "CENTER", 0, 0)
        b.coin = b:CreateTexture(nil, "OVERLAY", nil, 3); b.coin:SetTexture(MEDIA .. "circle"); b.coin:SetSize(9, 9)
        b.coin:SetPoint("CENTER", b, "TOPRIGHT", -3, -3)
        b.coinRim = b:CreateTexture(nil, "OVERLAY", nil, 2); b.coinRim:SetTexture(MEDIA .. "circle"); b.coinRim:SetSize(12, 12)
        b.coinRim:SetPoint("CENTER", b.coin); b.coinRim:SetVertexColor(0.1, 0.07, 0.04, 1)
        b:SetScript("OnLeave", function() GameTooltip:Hide() end)
        pools.btn[used.btn] = b
    end
    b:SetSize(size, size)
    b:SetFrameLevel(V.pinLayer:GetFrameLevel() + 2)
    b.glow:Hide(); b.icon:Hide(); b.icon:SetRotation(0); b.fs:SetText("")
    b.drop:Hide(); b.dropEdge:Hide(); b.dropN:SetText(""); b.drops = nil
    b.rim:Hide(); b.rim:SetDesaturated(false); b.rim:SetVertexColor(1, 1, 1, 1); b.skull:Hide(); b.rib:Hide(); b.rib:SetDesaturated(false); b.ribfs:SetText("")
    b.coin:Hide(); b.coinRim:Hide(); b.ring:Hide(); b.bg:Show(); b:SetAlpha(1)
    b.glow:SetTexture(MEDIA .. "circle"); b.glow:SetBlendMode("ADD")
    b.glow:ClearAllPoints(); b.glow:SetPoint("TOPLEFT", -9, 9); b.glow:SetPoint("BOTTOMRIGHT", 9, -9)
    b:SetScript("OnEnter", nil); b:SetScript("OnClick", nil)
    b:ClearAllPoints(); b:Show()
    return b
end
local function Place(f, x, y) f:SetPoint("CENTER", cv, "TOPLEFT", x * MAP_W, -y * MAP_H) end

-- 지도 그림
-- 미니맵 조각 그림 넣기 · 기울어진 조각은 네모 밖으로 나간 자리를 비워요 (안 그러면 가장자리 색이 늘어나 옆 조각을 덮어요)
function ns.TileArt(t, p)
    local out
    for i = 6, 13 do if p[i] < -0.001 or p[i] > 1.001 then out = true break end end
    local wrap = out and "CLAMPTOBLACKADDITIVE" or "CLAMP"
    t:SetTexture(p[1], wrap, wrap)
    if out then -- 반 칸만큼 안쪽을 찍어 이음매의 가는 검은 선을 없애요
        local e = 1 / 512
        local function k(x) return e + x * (1 - 2 * e) end
        t:SetTexCoord(k(p[6]), k(p[7]), k(p[8]), k(p[9]), k(p[10]), k(p[11]), k(p[12]), k(p[13]))
        return
    end
    t:SetTexCoord(p[6], p[7], p[8], p[9], p[10], p[11], p[12], p[13])
end

local function DrawArt(floor)
    local info = D.floors[floor]
    V.noArt:Hide()
    if info and info.tiles then
        for i = 1, 12 do
            local row, col = math.floor((i - 1) / 4), (i - 1) % 4
            local w = math.min(TILE, MAP_W - col * TILE)
            local h = math.min(TILE, MAP_H - row * TILE)
            local t = Tex("BACKGROUND", 0)
            t:SetTexture(info.tiles[i])
            t:SetSize(w, h)
            t:SetPoint("TOPLEFT", cv, "TOPLEFT", col * TILE, -row * TILE)
            t:SetTexCoord(0, w / TILE, 0, h / TILE)
        end
    elseif info and info.mm then
        for _, p in ipairs(info.mm) do
            local t = Tex("BACKGROUND", math.max(-7, math.min(7, (p[14] or 0) + 1)))
            ns.TileArt(t, p)
            t:SetSize(p[4], p[5])
            t:SetPoint("TOPLEFT", cv, "TOPLEFT", p[2], -p[3])
        end
    else
        V.noArt:Show()
    end
end

-- 큰 길을 우두머리(멈춤)마다 구간으로 나눠요: 구간 = 앞 멈춤 → 이 멈춤까지 가는 길
--   멈춤은 길이 그 근처를 처음 제대로 지나가는 곳에서 잘라요 (가장 가까운 거리 + 12픽셀 안에 처음 든 점)
local legCache = {}
ns.wayHooks[#ns.wayHooks + 1] = function(key) legCache[key], nameIdx[key] = nil, nil end
----------------------------------------------------------------------
-- 공물 런: 우두머리를 살려 두고 마지막만 잡는 길 (혈투의 전장 북쪽)
--   길 = 첫 마당 남쪽 (몰다르 · 크리그 · 펜구스를 살리고 지나간 판과 견줘 봤어요) · 함정 자리는 어림
----------------------------------------------------------------------
ns.TRIB = {
    diremaul_north = {
        floor = 235, last = "King Gordok",
        pts = { 0.7187, 0.9054, 0.7165, 0.8927, 0.7084, 0.8819, 0.6968, 0.8752, 0.6771, 0.8672, 0.6144, 0.8631, 0.5956, 0.8578, 0.5763, 0.8537, 0.5651, 0.847, 0.5571, 0.8336, 0.5508, 0.8101, 0.5428, 0.7899, 0.5316, 0.7819, 0.5069, 0.7792, 0.4863, 0.779, 0.3993, 0.7801, 0.3804, 0.7825, 0.3594, 0.7802, 0.3318, 0.7801, 0.3093, 0.7767, 0.298, 0.7726, 0.2901, 0.7672, 0.2818, 0.7577, 0.277, 0.7476, 0.2752, 0.7406, 0.2742, 0.7247, 0.2712, 0.7044, 0.269, 0.6433, 0.2669, 0.6146, 0.2669, 0.5981, 0.2637, 0.5718, 0.262, 0.5653, 0.2601, 0.5624, 0.2579, 0.5631, 0.2459, 0.5831, 0.2426, 0.5932, 0.2414, 0.6148, 0.2418, 0.6571, 0.241, 0.6678, 0.2391, 0.6732, 0.236, 0.6731, 0.2346, 0.6708, 0.233, 0.6616, 0.2324, 0.6259, 0.2332, 0.6061, 0.2346, 0.5944, 0.238, 0.5827, 0.2527, 0.5514, 0.2576, 0.547, 0.2704, 0.5489, 0.2741, 0.5546, 0.2752, 0.5593, 0.2771, 0.6003, 0.2834, 0.6372, 0.2836, 0.6499, 0.2847, 0.6552, 0.2927, 0.657, 0.3101, 0.655, 0.3145, 0.6527, 0.3169, 0.6481, 0.3184, 0.636, 0.3208, 0.5649, 0.3178, 0.5028, 0.3178, 0.4723, 0.3124, 0.3595, 0.3133, 0.318, 0.3169, 0.2851, 0.3164, 0.2648 },
        -- 할 일: { 자리 u, v, 한글, 영어, 설명, 영어 설명 } · 마지막 번호 = 왕
        steps = {
            { 0.6413, 0.8645, "남쪽 통로로", "South walkway", "몰다르와 크리그를 피해 지나가기", "Slip past Mol'dar and Kreeg" },
            { 0.495, 0.7781, "펜구스 상자 열쇠", "Fengus's chest key", "펜구스가 비켰을 때 가운데 상자 열기", "Open the chest while Fengus is away" },
            { 0.2539, 0.5683, "함정으로 슬립킥 얼리기", "Freeze Slip'kik", "비켰을 때 함정을 고치고 기다리기", "Fix the trap while he is away, then wait" },
            { 0.2857, 0.5582, "노트에게 오우거 옷", "Ogre suit from Knot", "옷부터 받고 풀어 주기 (풀면 떠나요)", "Get the suit first, then free him" },
            { 0.3174, 0.4998, "크롬크러쉬에게 말 걸기", "Talk to Kromcrush", "안 보이는 데서 옷 입기 · 비킬 때까지 말 걸기", "Suit up out of sight · talk until he leaves" },
        },
        pin = { ["Guard Mol'dar"] = true, ["Stomper Kreeg"] = true, ["Cho'Rush the Observer"] = true },      -- 지도에 「살리기」 표시를 할 우두머리 (나머지는 할 일 번호와 겹쳐요)
        need = { { 15994, 1 }, { 3829, 1 }, { 8170, 8 }, { 14048, 4 }, { 14341, 2 }, { 18240, 1 } },          -- 함정: 앞 둘 · 오우거 옷: 뒤 넷
    },
}
function ns.TribOn(key)
    local t = key and ns.TRIB[key]
    if t and DB().pickBy and DB().pickBy[key] == "trib" then return t end
end
local function NeedText(t)
    local out = {}
    for _, n in ipairs(t.need) do
        local nm = C_Item and C_Item.GetItemNameByID and C_Item.GetItemNameByID(n[1]) or GetItemInfo and (GetItemInfo(n[1]))
        if not nm and C_Item and C_Item.RequestLoadItemDataByID then pcall(C_Item.RequestLoadItemDataByID, n[1]) end
        local fn = C_Item and C_Item.GetItemCount or GetItemCount
        local have = fn and fn(n[1]) or 0
        if type(have) ~= "number" then have = 0 end
        out[#out + 1] = { nm or ("#" .. n[1]), have, n[2] }
    end
    return out
end

local function Legs(key, route)
    local tb = ns.TribOn(key)
    if tb then
        if not tb.legs then
            local si = #route.stops
            for i, s in ipairs(route.stops) do if s[6] == tb.last then si = i end end
            tb.legs = { { floor = tb.floor, pts = tb.pts, stop = si } }
        end
        return tb.legs
    end
    if legCache[key] then return legCache[key] end
    local legs = {}
    local si = 1
    local stops = route.stops
    for _, p in ipairs(route.main) do
        local floor, pts = p[1], p[4]
        local n = #pts / 2
        local from = 1
        local upto = p[5]          -- 이 구간에서 잡을 마지막 우두머리 ("" = 지나가기만 · 없으면 층이 같은 데까지)
        while stops[si] and stops[si][2] == floor and upto ~= "" do
            if stops[si][6] == upto then upto = "" end
            local sx, sy = stops[si][3] * MAP_W, stops[si][4] * MAP_H
            local best = math.huge
            for k = from, n do
                local dx, dy = pts[2 * k - 1] * MAP_W - sx, pts[2 * k] * MAP_H - sy
                local d = math.sqrt(dx * dx + dy * dy)
                if d < best then best = d end
            end
            if best > 60 then
                si = si + 1   -- 큰 길이 그 근처로 안 가요 (곁길 끝 · 희귀): 건너뛰어요
            else
            local cut = n
            for k = from, n do
                local dx, dy = pts[2 * k - 1] * MAP_W - sx, pts[2 * k] * MAP_H - sy
                if math.sqrt(dx * dx + dy * dy) <= best + 12 then cut = k; break end
            end
            local seg = {}
            for k = from, cut do seg[#seg + 1] = pts[2 * k - 1]; seg[#seg + 1] = pts[2 * k] end
            legs[#legs + 1] = { floor = floor, pts = seg, stop = si }
            from = cut
            si = si + 1
            end
        end
        -- 이 층의 남은 길은 다음 멈춤으로 가는 길 (다른 층에 있어요)
        if from < n then
            local seg = {}
            for k = from, n do seg[#seg + 1] = pts[2 * k - 1]; seg[#seg + 1] = pts[2 * k] end
            legs[#legs + 1] = { floor = floor, pts = seg, stop = math.min(si, #stops) }
        end
    end
    legCache[key] = legs
    return legs
end

-- 선 하나: 지금 갈 길 = 진한 분홍 + 테두리 + 화살표 · 앞으로 = 연한 분홍 · 지나온 길 = 흐린 회색 · 곁길 = 흰 점선 느낌
-- 점선 (on 픽셀 그리고 off 픽셀 비우기)
local function Dash(pts, on, off, w, r, g, b, a, sub)
    local n = #pts
    local drawing, carry = true, 0
    for j = 1, n - 3, 2 do
        local x1, y1, x2, y2 = pts[j] * MAP_W, pts[j + 1] * MAP_H, pts[j + 2] * MAP_W, pts[j + 3] * MAP_H
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local pos = 0
        while len > 0 and pos < len do
            local seg = math.max(0.5, (drawing and on or off) - carry)
            local fits = pos + seg <= len
            local e = fits and (pos + seg) or len
            if drawing then Line((x1 + dx * pos / len) / MAP_W, (y1 + dy * pos / len) / MAP_H, (x1 + dx * e / len) / MAP_W, (y1 + dy * e / len) / MAP_H, w, r, g, b, a, sub) end
            if fits then carry = 0; drawing = not drawing else carry = carry + (len - pos) end
            pos = e
            if not fits then break end
        end
    end
end
-- B안: 지금 갈 길 = 발자국 (번갈아 왼발 · 오른발) · 나머지 = 갈색 점선
local function DrawPath(pts, style)
    local n = #pts
    if n < 4 then return end
    if style == "later" then Dash(pts, 2.2, 5, 2.4, 0.29, 0.2, 0.125, 0.62, 0); return
    elseif style == "walked" then Dash(pts, 2.2, 5, 2.2, 0.29, 0.2, 0.125, 0.32, -1); return
    elseif style ~= "now" then Dash(pts, 2, 6, 1.8, 0.29, 0.2, 0.125, 0.4, -1); return end
    -- 발자국 아래 아주 옅은 분홍 빛 (밝은 지도에서도 길이 보이게)
    for j = 1, n - 3, 2 do Line(pts[j], pts[j + 1], pts[j + 2], pts[j + 3], 14, ACC[1], ACC[2], ACC[3], 0.28, 1, true) end
    local acc, STEP, k = 6, 13, 0
    for j = 1, n - 3, 2 do
        local x1, y1, x2, y2 = pts[j] * MAP_W, pts[j + 1] * MAP_H, pts[j + 2] * MAP_W, pts[j + 3] * MAP_H
        local dx, dy = x2 - x1, y2 - y1
        local len = math.sqrt(dx * dx + dy * dy)
        local pos = 0
        while len > 0 and acc + (len - pos) >= STEP do
            pos = pos + (STEP - acc); acc = 0; k = k + 1
            local f = pos / len
            local side = (k % 2 == 0) and 3.6 or -3.6
            local nx, ny = -dy / len, dx / len
            local t = Tex("OVERLAY", 3, true)
            t:SetTexture(MEDIA .. "med_step"); t:SetSize(7, 14)
            t:SetVertexColor(0.42, 0.16, 0.24, 0.92)
            t:SetPoint("CENTER", cv, "TOPLEFT", x1 + dx * f + nx * side, -(y1 + dy * f + ny * side))
            t:SetRotation(math.atan2(-dy, dx) - math.pi / 2)
        end
        acc = acc + (len - pos)
    end
end

local function TipStop(self)
    local s = self.stop
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetText((self.num and (self.num .. " · ") or "") .. Pick(s[5], s[6]), ACC[1], ACC[2], ACC[3])
    local note = Pick(s[7], s[8])
    if note and note ~= "" then GameTooltip:AddLine(note, 1, 1, 1, true) end
    if s.opt then GameTooltip:AddLine(s.opt == "console" and T("콘솔은 꼭 채워요 · 우두머리는 건너뛰어도 돼요") or s.opt == "troll" and T("여섯을 다 잡아야 잠말란의 방이 열려요") or s.opt == "kill" and T("게임이 안 알려 줘서 이름표로 확인해요 · 안 되면 직접 체크해 주세요") or T("선택 · 안 잡아도 돼요"), 0.7, 0.7, 0.7)
    elseif s[1] == "optional" then GameTooltip:AddLine(T("선택 · 안 잡아도 돼요"), 0.7, 0.7, 0.7)
    elseif s[1] == "rare" then GameTooltip:AddLine(T("희귀 · 있을 때만"), 0.7, 0.7, 0.7) end
    -- 르엘 BiS: 내게 좋은 드랍
    if self.drops and #self.drops > 0 then
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine((T("내게 좋은 드랍 %d개")):format(#self.drops), 0.96, 0.78, 0.42)
        for _, it in ipairs(self.drops) do
            local right = it.bis and "BiS" or it.gainText or (it.gain and ("+%.0f%%"):format(it.gain)) or T("빈 칸")
            local r, g, bb = 0.5, 0.86, 0.6
            if it.bis then r, g, bb = 0.96, 0.78, 0.42 end
            GameTooltip:AddDoubleLine("|T" .. (it.icon or 134400) .. ":16:16:0:0|t " .. (it.name or "?") .. "  |cffa8928f" .. (it.slot or "") .. "|r", right, 1, 1, 1, r, g, bb)
        end
    end
    GameTooltip:AddLine(self.done and T("잡았어요 · 오른쪽 클릭 = 되돌리기") or T("오른쪽 클릭 = 잡았어요로 표시"), 0.55, 0.55, 0.55)
    GameTooltip:Show()
end

local function ToggleDone(s)
    local run = Run(cur.key)
    local enc = s[9]
    local k = (enc and enc[1]) or ("s:" .. s[5])
    if StopDone(run, s) then
        if enc then for _, e in ipairs(enc) do run.done[e] = nil end end
        run.done["s:" .. s[5]] = nil
    else run.done[k] = true end
    Paint()
end

function Paint()
    if not V or not V:IsShown() or not cur.key then return end
    local route = ns.RouteOf(cur.key)
    local dg = Dungeon(cur.key)
    ResetPools()
    DrawArt(cur.floor)
    if route then
        for _, p in ipairs(route.side) do if p[1] == cur.floor then DrawPath(p[3], "side") end end
    end
    local run = Run(cur.key)
    if route then
        -- 구간마다: 그 멈춤을 잡았으면 지나온 길 · 아직이고 그 앞 우두머리를 다 잡았으면 지금 갈 길 · 나머지는 앞으로
        local legs = Legs(cur.key, route)
        local firstOpenBoss
        for i, s in ipairs(route.stops) do if s[1] == "boss" and not StopDone(run, s) then firstOpenBoss = i; break end end
        -- 거꾸로 · 건너뛰며 도는 중이면: 마지막으로 잡은 우두머리 ↔ 다음 우두머리 사이만 「지금 갈 길」
        local nowLo, nowHi
        do
            local bl = Bosses(route)
            local ni = NextBoss(run, bl)
            local lb = LastBoss(run, bl)
            local nb = ni and bl[ni]
            local nIdx, lIdx
            for i, st in ipairs(route.stops) do if st == nb then nIdx = i end; if st == lb then lIdx = i end end
            if nIdx and lIdx and nIdx ~= firstOpenBoss then nowLo, nowHi = math.min(nIdx, lIdx), math.max(nIdx, lIdx) end
        end
        -- 그 우두머리로 가는 구간이 따로 없으면 (다른 멈춤 구간에 묻혔으면) 그다음 구간까지가 지금 갈 길
        if firstOpenBoss then
            local tgt
            for _, lg in ipairs(legs) do if lg.stop >= firstOpenBoss and (not tgt or lg.stop < tgt) then tgt = lg.stop end end
            firstOpenBoss = tgt or firstOpenBoss
        end
        local order = { walked = 1, later = 2, now = 3 }
        local todo = {}
        for _, lg in ipairs(legs) do
            if lg.floor == cur.floor then
                local s = route.stops[lg.stop]
                local st
                if nowLo and lg.stop > nowLo and lg.stop <= nowHi then st = "now"
                elseif s and StopDone(run, s) then st = "walked"
                elseif not s then st = firstOpenBoss and "later" or "walked"
                elseif not nowLo and firstOpenBoss and lg.stop <= firstOpenBoss then st = "now"
                else st = "later" end
                todo[#todo + 1] = { lg, st }
            end
        end
        table.sort(todo, function(a, b) return order[a[2]] < order[b[2]] end)   -- 지금 갈 길이 맨 위에
        for _, t in ipairs(todo) do DrawPath(t[1].pts, t[2]) end
    end
    local bosses = route and Bosses(route) or {}
    local nextIdx = NextBoss(run, bosses)
    if route then
        -- 우두머리 번호 · 선택/희귀 점
        local bi = 0
        local drops
        if _G.LeelUI_BiSDungeonDrops then
            local okD, dd = pcall(_G.LeelUI_BiSDungeonDrops, cur.key)
            if okD then drops = dd end
        end
        for si, s in ipairs(route.stops) do
            local isBoss = s[1] == "boss"
            if isBoss then bi = bi + 1 end
            if s[2] == cur.floor then
                local done = StopDone(run, s)
                local nxt = isBoss and bi == nextIdx
                local b = Pin(isBoss and (done and 26 or (nxt and 36 or 30)) or 16)
                b.stop, b.num, b.done = s, isBoss and bi or nil, done
                Place(b, s[3], s[4])
                b.rim:Show()
                if isBoss then
                    local sz = b:GetWidth()
                    b.skull:SetSize(sz * 0.62, sz * 0.62); b.skull:Show()
                    b.rib:Show(); b.ribfs:SetText(tostring(bi))
                    if done then
                        b.bg:SetVertexColor(0.24, 0.22, 0.21, 1)
                        b.rim:SetDesaturated(true); b.rim:SetVertexColor(0.72, 0.7, 0.66, 1)
                        b.skull:SetVertexColor(0.56, 0.53, 0.49, 1)
                        b.rib:SetDesaturated(true); b.ribfs:SetTextColor(0.62, 0.6, 0.56)
                    elseif nxt then
                        b.bg:SetVertexColor(0.23, 0.12, 0.15, 1)
                        b.skull:SetVertexColor(1, 0.84, 0.88, 1); b.ribfs:SetTextColor(1, 0.84, 0.88)
                        b.glow:SetTexture(MEDIA .. "glow_soft"); b.glow:ClearAllPoints(); b.glow:SetPoint("CENTER"); b.glow:SetSize(sz * 2.4, sz * 2.4)
                        b.glow:SetVertexColor(1, 0.75, 0.82, 0.7); b.glow:Show()
                        b:SetFrameLevel(V.pinLayer:GetFrameLevel() + 4)
                    else
                        b.bg:SetVertexColor(0.165, 0.11, 0.07, 1)
                        b.skull:SetVertexColor(0.96, 0.906, 0.776, 1); b.ribfs:SetTextColor(0.96, 0.906, 0.776)
                    end
                else
                    -- 선택 · 희귀: 은빛 테 + 별
                    b.bg:SetVertexColor(0.165, 0.11, 0.07, 1)
                    b.rim:SetDesaturated(true); b.rim:SetVertexColor(1, 1, 1, 1)
                    b.icon:SetTexture(MEDIA .. "med_star"); b.icon:SetSize(11, 11); b.icon:SetVertexColor(0.93, 0.91, 0.87, 1); b.icon:Show()
                    if done then b:SetAlpha(0.5) end
                end
                -- 르엘 BiS: 이 멈춤에서 나오는 내게 좋은 템
                local dl = drops and drops[si]
                if dl and #dl > 0 then
                    -- 템 아이콘 대신 작은 동전 (금 = BiS · 초록 = 업그레이드) · 목록은 마우스를 올리면
                    b.drops = dl
                    local bis = false
                    for _, it in ipairs(dl) do if it.bis then bis = true end end
                    if bis then b.coin:SetVertexColor(1, 0.82, 0.35, 1) else b.coin:SetVertexColor(0.5, 0.86, 0.6, 1) end
                    b.coin:Show(); b.coinRim:Show()
                end
                -- 르엘 BiS 에서 "던전 경로 보기": 그 템이 나오는 멈춤을 금빛으로
                if cur.star == si and cur.starKey == cur.key then
                    local sz = b:GetWidth()
                    b.glow:SetTexture(MEDIA .. "glow_soft"); b.glow:ClearAllPoints(); b.glow:SetPoint("CENTER"); b.glow:SetSize(sz * 2.6, sz * 2.6)
                    b.glow:SetVertexColor(1, 0.82, 0.35, 0.9); b.glow:Show(); b:SetAlpha(1)
                    b.rim:SetDesaturated(false); b.rim:SetVertexColor(1, 1, 1, 1)
                end
                b:RegisterForClicks("RightButtonUp")
                b:SetScript("OnEnter", TipStop)
                b:SetScript("OnClick", function(self) ToggleDone(self.stop) end)
            end
        end
        -- 메모 (노란 !)
        for _, n in ipairs(route.notes) do
            if n[1] == cur.floor then
                local b = Pin(20)
                Place(b, n[2], n[3])
                b.bg:Hide()
                b.icon:SetTexture(MEDIA .. "med_note"); b.icon:SetSize(20, 20); b.icon:SetVertexColor(1, 1, 1, 1); b.icon:Show()
                b.text = Pick(n[4], n[5])
                b:SetScript("OnEnter", function(self)
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("메모"), 1, 0.82, 0.35)
                    GameTooltip:AddLine(self.text, 1, 1, 1, true); GameTooltip:Show()
                end)
            end
        end
        -- 계단 · 층 잇기 (누르면 그 층으로)
        for _, l in ipairs(route.links) do
            if l[1] == cur.floor then
                local b = Pin(22)
                Place(b, l[2], l[3])
                b.bg:SetVertexColor(0.165, 0.11, 0.07, 1); b.rim:Show()
                local up = l[5] == "^"
                b.icon:SetTexture(MEDIA .. "exit_glyph"); b.icon:SetSize(14, 14); b.icon:SetVertexColor(0.62, 0.89, 0.75, 1)
                b.icon:SetRotation(up and (math.pi / 2) or (-math.pi / 2)); b.icon:Show()
                b.to = l[4]
                b:RegisterForClicks("LeftButtonUp")
                b:SetScript("OnEnter", function(self)
                    local fi = D.floors[self.to]
                    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
                    GameTooltip:SetText(T(up and "위층으로" or "아래층으로"), 0.62, 0.89, 0.75)
                    if fi then GameTooltip:AddLine(Pick(fi.ko, fi.en), 1, 1, 1) end
                    GameTooltip:AddLine(T("누르면 그 층 지도"), 0.55, 0.55, 0.55); GameTooltip:Show()
                end)
                b:SetScript("OnClick", function(self) cur.floor = self.to; Paint() end)
            end
        end
    end
    -- 지금 여기쯤: ① 몹 이름표 · 우두머리 전투로 본 멈춤 (30초) ② 게임이 알려주는 방 ③ 보스 진행 (잡은 곳 → 다음 우두머리 사이)
    local here = RoomHere(cur.key)
    local near = (seen.key == cur.key and seen.s and GetTime() - seen.t < 30) and seen.s or nil
    if near then here = { floor = near[2], u = near[3], v = near[4], name = Pick(near[5], near[6]), near = true } end
    V.here:Hide(); V.guess:Hide()
    V.here.t0 = here and here.near and seen.t or nil
    if not here and route then
        local nx = nextIdx and bosses[nextIdx]
        local pv = LastBoss(run, bosses) or (nextIdx and nextIdx > 1 and bosses[nextIdx - 1]) or nil
        local pf, px, py
        if pv then pf, px, py = pv[2], pv[3], pv[4]
        else local m1 = route.main[1]; if m1 and #m1[4] >= 2 then pf, px, py = m1[1], m1[4][1], m1[4][2] end end
        if nx and pf == nx[2] and pf == cur.floor then
            local g = V.guess
            g:ClearAllPoints(); Place(g, px + (nx[3] - px) * 0.45, py + (nx[4] - py) * 0.45)
            g.tag.fs:SetText(T("지금 여기쯤"))
            g.tag:SetWidth(g.tag.fs:GetStringWidth() + 22)
            g:Show()
        end
    end
    if here and here.floor == cur.floor then
        local hr = V.here
        hr:ClearAllPoints(); Place(hr, here.u, here.v)
        hr.name = here.name
        hr.near = here.near
        hr.tag.fs:SetText((here.near and T("근처") or T("여기쯤")) .. " · " .. tostring(here.name))
        hr.tag:SetWidth(hr.tag.fs:GetStringWidth() + 20)
        hr.tag:ClearAllPoints()
        if here.u > 0.72 then hr.tag:SetPoint("RIGHT", hr, "LEFT", -6, 0) else hr.tag:SetPoint("LEFT", hr, "RIGHT", 6, 0) end
        hr:Show()
    end
    -- C안: 다음 우두머리 옆에 분홍 꼬리표 · 입구에 "출발" · 왼쪽 위 작은 진행 칩
    V.tag:Hide(); V.start:Hide()
    local s = nextIdx and bosses[nextIdx]
    if s and s[2] == cur.floor then
        V.tag.fs:SetText(Pick(s[5], s[6]))
        V.tag:SetWidth(math.max(V.tag.fs:GetStringWidth(), V.tag.k:GetStringWidth()) + 22)
        V.tag:ClearAllPoints()
        if s[3] > 0.72 then V.tag:SetPoint("RIGHT", cv, "TOPLEFT", s[3] * MAP_W - 40, -s[4] * MAP_H)
        else V.tag:SetPoint("LEFT", cv, "TOPLEFT", s[3] * MAP_W + 26, -s[4] * MAP_H) end
        V.tag.stop, V.tag.num = s, nextIdx
        V.tag:Show()
    end
    local m1 = route and route.main[1]
    if m1 and m1[1] == cur.floor and #m1[4] >= 2 then
        V.start:ClearAllPoints(); V.start:SetPoint("CENTER", cv, "TOPLEFT", m1[4][1] * MAP_W, -m1[4][2] * MAP_H)
        V.start:Show()
    end
    local chip = V.pill
    local doneN = 0
    for _, bs in ipairs(bosses) do if StopDone(run, bs) then doneN = doneN + 1 end end
    if s and s[2] ~= cur.floor then
        local fl = D.floors[s[2]]
        chip.fs:SetText(doneN .. "/" .. #bosses .. "   |cffa99692" .. T("다음") .. "|r " .. Pick(s[5], s[6])
            .. (fl and ("  |cff9fe3c0(" .. Pick(fl.ko, fl.en) .. ")|r") or ""))
    elseif s then chip.fs:SetText(doneN .. "/" .. #bosses .. (near and ("   |cffffd36b" .. T("근처") .. " " .. Pick(near[5], near[6]) .. "|r") or ""))
    elseif #bosses > 0 then chip.fs:SetText("|cff9fe3c0" .. #bosses .. "/" .. #bosses .. "  " .. T("다 잡았어요") .. "|r")
    else chip.fs:SetText(Pick(dg.ko, dg.en)) end
    chip.stop, chip.num = s, nextIdx
    chip:SetWidth(chip.fs:GetStringWidth() + 46)
    -- 날개 단추: 같은 인스턴스에 날개가 여럿이면 (혈투의 전장 동 · 서 · 북) · 게임이 못 알려 줄 때 직접 고르기
    V.wingBtns = V.wingBtns or {}
    for _, b in ipairs(V.wingBtns) do b:Hide() end
    local wings = {}
    if dg and dg.inst then for _, d in ipairs(D.dungeons) do if d.inst == dg.inst then wings[#wings + 1] = d end end end
    local nFloors = (dg and #dg.floors > 1) and #dg.floors or 0
    if #wings > 1 then
        for i, d in ipairs(wings) do
            local b = V.wingBtns[i]
            if not b then
                b = CreateFrame("Button", nil, V)
                b:SetSize(56, 22)
                b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(MEDIA .. "pill22")
                b.fs = MakeFS(b, 12); b.fs:SetPoint("CENTER")
                b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                V.wingBtns[i] = b
            end
            b:SetFrameLevel(V:GetFrameLevel() + 20)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", V, "TOPLEFT", 12, -48 - (nFloors + (nFloors > 0 and 0.4 or 0)) * 26 - (i - 1) * 26)
            local nm = Pick(d.ko, d.en) or d.key
            b.fs:SetText((nm:match("%((.-)%)") or nm:match(":%s*(.+)$") or nm))
            local on = d.key == cur.key
            if on then b.bg:SetVertexColor(0.62, 0.89, 0.75, 1); b.fs:SetTextColor(0.1, 0.2, 0.15)
            else b.bg:SetVertexColor(0.2, 0.15, 0.14, 0.95); b.fs:SetTextColor(0.85, 0.78, 0.76) end
            b.key = d.key
            b:SetScript("OnClick", function(self)
                local inInst = IsInInstance()
                if inInst then
                    local _, _, _, _, _, _, _, iid = GetInstanceInfo()
                    if issecretvalue and issecretvalue(iid) then iid = nil end
                    DB().wingPick = { key = self.key, inst = iid }
                    -- 들어오기 직전 바깥 자리 = 이 날개 입구로 배워 둬요
                    local lo = DB().lastOut
                    if lo and (time() - (lo.t or 0)) < 1800 then
                        DB().wingSeen = DB().wingSeen or {}
                        local l = DB().wingSeen[self.key] or {}
                        DB().wingSeen[self.key] = l
                        if #l < 6 then l[#l + 1] = { lo.x, lo.y } end
                    end
                else
                    previewKey = self.key
                end
                ckT = 0; cur.floor = nil
                if ns.DungeonUpdate then ns.DungeonUpdate(true) end
            end)
            b:SetScript("OnEnter", function(self)
                GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(Pick(d.ko, d.en) or "")
                GameTooltip:AddLine(T("다른 날개면 눌러서 바꿔요"), 0.8, 0.75, 0.73, true); GameTooltip:Show()
            end)
            b:Show()
        end
    end
    -- 층 단추
    for i, b in ipairs(V.floorBtns) do b:Hide() end
    if dg and #dg.floors > 1 then
        for i, f in ipairs(dg.floors) do
            local b = V.floorBtns[i]
            if not b then
                b = CreateFrame("Button", nil, V)
                b:SetSize(56, 22)
                b.bg = b:CreateTexture(nil, "BACKGROUND"); b.bg:SetAllPoints(); b.bg:SetTexture(MEDIA .. "pill22")
                b.fs = MakeFS(b, 12); b.fs:SetPoint("CENTER")
                b:SetScript("OnLeave", function() GameTooltip:Hide() end)
                V.floorBtns[i] = b
            end
            b:SetFrameLevel(V:GetFrameLevel() + 20)
            b:ClearAllPoints(); b:SetPoint("TOPLEFT", V, "TOPLEFT", 12, -48 - (i - 1) * 26)
            b.fs:SetText(i .. T("층"))
            local on = f == cur.floor
            if on then b.bg:SetVertexColor(ACC[1], ACC[2], ACC[3], 1); b.fs:SetTextColor(0.23, 0.11, 0.14)
            else b.bg:SetVertexColor(0.2, 0.15, 0.14, 0.95); b.fs:SetTextColor(0.85, 0.78, 0.76) end
            b.floor = f
            b:SetScript("OnClick", function(self) cur.floor = self.floor; cur.manualT = GetTime(); Paint() end)
            b:SetScript("OnEnter", function(self)
                local fi = D.floors[self.floor]
                if fi then GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(Pick(fi.ko, fi.en)); GameTooltip:Show() end
            end)
            b:Show()
        end
    end
end

-- 크기 맞추기 (지도 칸에 꽉 · 비율 그대로)
local function Fit()
    if not V then return end
    local w, h = V:GetWidth(), V:GetHeight()
    if not w or w < 10 or not h or h < 10 then return end
    local s = math.min(w / MAP_W, h / MAP_H)
    cv:SetScale(s)
    cv:ClearAllPoints(); cv:SetPoint("CENTER", V, "CENTER", 0, 0)
end

local function Build()
    local wm = WorldMapFrame
    local sc = wm.ScrollContainer
    V = CreateFrame("Frame", "LeelMap_DungeonView", wm)
    V:SetAllPoints(sc)
    V:SetFrameLevel(sc:GetFrameLevel() + 40)
    V:EnableMouse(true)
    V.bg = V:CreateTexture(nil, "BACKGROUND", nil, -8); V.bg:SetAllPoints(); V.bg:SetColorTexture(0.06, 0.045, 0.04, 1)
    cv = CreateFrame("Frame", nil, V); cv:SetSize(MAP_W, MAP_H)
    V.lineLayer = CreateFrame("Frame", nil, cv); V.lineLayer:SetAllPoints(cv); V.lineLayer:SetFrameLevel(cv:GetFrameLevel() + 2)
    V.arrowLayer = CreateFrame("Frame", nil, cv); V.arrowLayer:SetAllPoints(cv); V.arrowLayer:SetFrameLevel(cv:GetFrameLevel() + 4)
    V.pinLayer = CreateFrame("Frame", nil, cv); V.pinLayer:SetAllPoints(cv); V.pinLayer:SetFrameLevel(cv:GetFrameLevel() + 6)
    V.noArt = MakeFS(cv, 16, { 0.6, 0.55, 0.53 }); V.noArt:SetPoint("CENTER")
    V.noArt:SetText(T("이 층은 게임에 지도 그림이 없어요 · 경로만 보여줘요"))
    -- 왼쪽 위: 작은 진행 칩 (몇 마리 잡았나 · 다음이 다른 층이면 그 이름) + 끄기
    local pill = CreateFrame("Button", nil, V)
    pill:SetHeight(26); pill:SetPoint("TOPLEFT", V, "TOPLEFT", 12, -10); pill:SetFrameLevel(V:GetFrameLevel() + 20)
    pill.bg = pill:CreateTexture(nil, "BACKGROUND"); pill.bg:SetAllPoints(); pill.bg:SetTexture(MEDIA .. "pill22")
    pill.bg:SetVertexColor(0.1, 0.075, 0.07, 0.92)
    pill.ic = pill:CreateTexture(nil, "ARTWORK"); pill.ic:SetTexture(MEDIA .. "icon"); pill.ic:SetSize(18, 18); pill.ic:SetPoint("LEFT", 6, 0)
    pill.fs = MakeFS(pill, 13, ACC); pill.fs:SetPoint("LEFT", pill.ic, "RIGHT", 6, 0)
    pill:SetScript("OnEnter", function(self)
        local dg = Dungeon(cur.key)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT")
        GameTooltip:SetText(dg and Pick(dg.ko, dg.en) or "", ACC[1], ACC[2], ACC[3])
        local s = self.stop
        if s then
            GameTooltip:AddLine(T("다음") .. " · " .. self.num .. " " .. Pick(s[5], s[6]), 1, 1, 1)
            local note = Pick(s[7], s[8]); if note and note ~= "" then GameTooltip:AddLine(note, 0.85, 0.85, 0.85, true) end
            if s[2] ~= cur.floor then GameTooltip:AddLine(T("누르면 그 층 지도"), 0.55, 0.55, 0.55) end
        end
        GameTooltip:AddLine(T("오른쪽 클릭 = 새 판 (잡은 표시 지우기)"), 0.95, 0.70, 0.76)
        GameTooltip:AddLine(" ")
        GameTooltip:AddLine(T("경로 데이터: Forever Dungeon Routes (Checkov23, MIT)"), 0.45, 0.45, 0.45)
        GameTooltip:Show()
    end)
    pill:SetScript("OnLeave", function() GameTooltip:Hide() end)
    pill:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    pill:SetScript("OnClick", function(self, btn)
        if btn == "RightButton" then
            DB().drun = nil
            print("|cfff2b3c2[르엘 지도]|r " .. T("새 판으로 시작해요 · 잡은 표시를 지웠어요"))
            Paint(); return
        end
        if self.stop then cur.floor = self.stop[2]; Paint() end
    end)
    V.pill = pill
    local off = CreateFrame("Button", nil, V)
    off:SetSize(26, 26); off:SetPoint("LEFT", pill, "RIGHT", 6, 0); off:SetFrameLevel(V:GetFrameLevel() + 20)
    off.bg = off:CreateTexture(nil, "BACKGROUND"); off.bg:SetAllPoints(); off.bg:SetTexture(MEDIA .. "circle")
    off.bg:SetVertexColor(0.1, 0.075, 0.07, 0.92)
    off.ic = off:CreateTexture(nil, "ARTWORK"); off.ic:SetTexture(MEDIA .. "ic_x"); off.ic:SetSize(14, 14); off.ic:SetPoint("CENTER")
    off.ic:SetVertexColor(0.85, 0.78, 0.76)
    off:SetScript("OnClick", function() hiddenByUser = true; V:Hide() end)
    off:SetScript("OnEnter", function(self)
        self.ic:SetVertexColor(ACC[1], ACC[2], ACC[3])
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOMRIGHT"); GameTooltip:SetText(T("경로 지도 끄기"))
        GameTooltip:AddLine(T("지도를 다시 열면 또 떠요 · 아예 끄기는 허브 > 지도"), 0.7, 0.7, 0.7, true); GameTooltip:Show()
    end)
    off:SetScript("OnLeave", function(self) self.ic:SetVertexColor(0.85, 0.78, 0.76); GameTooltip:Hide() end)
    -- 다음 우두머리 옆 분홍 꼬리표 (지도 위 · 지도와 같이 커지고 작아져요)
    local tag = CreateFrame("Button", nil, V.pinLayer)
    -- B안 깃발: 어두운 몸통 + 금 선 + 오른쪽 홈
    tag:SetHeight(34); tag:SetFrameLevel(V.pinLayer:GetFrameLevel() + 8)
    tag.bg = tag:CreateTexture(nil, "BACKGROUND"); tag.bg:SetAllPoints(); tag.bg:SetColorTexture(0.165, 0.11, 0.07, 0.94)
    local GOLD = { 0.79, 0.59, 0.24 }
    for _, e in ipairs({ { "TOPLEFT", "TOPRIGHT" }, { "BOTTOMLEFT", "BOTTOMRIGHT" } }) do
        local t = tag:CreateTexture(nil, "BORDER"); t:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1); t:SetHeight(1.5)
        t:SetPoint(e[1]); t:SetPoint(e[2])
    end
    local le = tag:CreateTexture(nil, "BORDER"); le:SetColorTexture(GOLD[1], GOLD[2], GOLD[3], 1); le:SetWidth(1.5)
    le:SetPoint("TOPLEFT"); le:SetPoint("BOTTOMLEFT")
    tag.tip = tag:CreateTexture(nil, "BACKGROUND"); tag.tip:SetTexture(MEDIA .. "med_flag")
    tag.tip:SetPoint("TOPLEFT", tag, "TOPRIGHT", 0, 2.4); tag.tip:SetPoint("BOTTOMLEFT", tag, "BOTTOMRIGHT", 0, -2.4); tag.tip:SetWidth(18)
    tag.k = tag:CreateFontString(nil, "OVERLAY"); tag.k:SetFont(FontOf(), 10, ""); tag.k:SetPoint("TOPLEFT", 10, -4)
    tag.k:SetTextColor(GOLD[1] + 0.1, GOLD[2] + 0.1, GOLD[3]); tag.k:SetText(T("다음"))
    tag.fs = tag:CreateFontString(nil, "OVERLAY"); tag.fs:SetFont(FontOf(), 14, ""); tag.fs:SetPoint("BOTTOMLEFT", 10, 4)
    tag.fs:SetTextColor(1, 0.84, 0.88)
    tag:SetScript("OnEnter", function(self) TipStop(self) end)
    tag:RegisterForClicks("RightButtonUp")
    tag:SetScript("OnClick", function(self) if self.stop then ToggleDone(self.stop) end end)
    tag:SetScript("OnLeave", function() GameTooltip:Hide() end)
    V.tag = tag
    -- 입구 "출발"
    local start = CreateFrame("Frame", nil, V.pinLayer)
    start:SetSize(22, 22); start:SetFrameLevel(V.pinLayer:GetFrameLevel() + 7)
    start.bg = start:CreateTexture(nil, "BACKGROUND"); start.bg:SetAllPoints(); start.bg:SetTexture(MEDIA .. "circle")
    start.bg:SetVertexColor(0.165, 0.11, 0.07, 1)
    start.rim = start:CreateTexture(nil, "ARTWORK"); start.rim:SetTexture(MEDIA .. "med_rim"); start.rim:SetPoint("TOPLEFT", -2, 2); start.rim:SetPoint("BOTTOMRIGHT", 2, -2)
    start.ic = start:CreateTexture(nil, "OVERLAY"); start.ic:SetTexture(MEDIA .. "med_door"); start.ic:SetSize(13, 13); start.ic:SetPoint("CENTER", 0, -1)
    start.ic:SetVertexColor(1, 0.906, 0.64)
    start:EnableMouse(true)
    start:SetScript("OnEnter", function(self) GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("입구")); GameTooltip:Show() end)
    start:SetScript("OnLeave", function() GameTooltip:Hide() end)
    V.start = start
    -- 여기쯤: 게임이 던전 안 좌표를 안 줘서 방 이름으로 짚어요 · 퍼지는 고리 + 꼬리표
    local hr = CreateFrame("Frame", nil, V.pinLayer)
    hr:SetSize(22, 22); hr:SetFrameLevel(V.pinLayer:GetFrameLevel() + 30)
    hr.wave = hr:CreateTexture(nil, "BACKGROUND"); hr.wave:SetTexture(MEDIA .. "circle"); hr.wave:SetPoint("CENTER")
    hr.wave:SetVertexColor(1, 0.75, 0.82, 0.6)
    hr.wave2 = hr:CreateTexture(nil, "BACKGROUND"); hr.wave2:SetTexture(MEDIA .. "circle"); hr.wave2:SetPoint("CENTER")
    hr.wave2:SetVertexColor(1, 0.75, 0.82, 0.6)
    hr.ring = hr:CreateTexture(nil, "OVERLAY", nil, 2); hr.ring:SetTexture(MEDIA .. "med_rim"); hr.ring:SetSize(22, 22); hr.ring:SetPoint("CENTER")
    hr.dot = hr:CreateTexture(nil, "OVERLAY"); hr.dot:SetTexture(MEDIA .. "circle"); hr.dot:SetSize(17, 17); hr.dot:SetPoint("CENTER")
    hr.dot:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
    hr.tag = CreateFrame("Frame", nil, hr); hr.tag:SetHeight(22)
    hr.tag.bg = hr.tag:CreateTexture(nil, "BACKGROUND"); hr.tag.bg:SetAllPoints(); hr.tag.bg:SetTexture(MEDIA .. "pill22")
    hr.tag.bg:SetVertexColor(0.165, 0.11, 0.07, 0.92)
    hr.tag.rim = hr.tag:CreateTexture(nil, "BORDER"); hr.tag.rim:SetAllPoints(); hr.tag.rim:SetTexture(MEDIA .. "pill22rim")
    hr.tag.rim:SetVertexColor(0.79, 0.59, 0.24, 1)
    hr.tag.fs = hr.tag:CreateFontString(nil, "OVERLAY"); hr.tag.fs:SetFont(FontOf(), 13, ""); hr.tag.fs:SetPoint("CENTER")
    hr.tag.fs:SetTextColor(1, 0.84, 0.88)
    hr:EnableMouse(true)
    hr:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("여기 (대략)"), 1, 0.84, 0.36)
        GameTooltip:AddLine(self.name or "", 1, 1, 1)
        GameTooltip:AddLine(self.near and T("화면에 이 몹이 보였어요 (이름표 · 대상 · 전투) · 30초 동안 서서히 흐려져요")
            or T("게임이 던전 안 내 자리를 안 알려줘서 지금 있는 구역으로 짚어요"), 0.55, 0.55, 0.55, true); GameTooltip:Show()
    end)
    hr:SetScript("OnLeave", function() GameTooltip:Hide() end)
    hr:SetScript("OnUpdate", function(self)
        local t = GetTime()
        for k, w in ipairs({ self.wave, self.wave2 }) do
            local p = ((t + (k - 1) * 0.8) % 1.6) / 1.6
            w:SetSize(22 + 40 * p, 22 + 40 * p); w:SetAlpha((1 - p) * 0.7)
        end
        -- 이름표로 본 「근처」는 30초 동안 서서히 흐려져요
        if self.t0 then
            local age = t - self.t0
            if age > 30 then self.t0 = nil; self:Hide(); if Paint then Paint() end return end
            self:SetAlpha(1 - math.max(0, age - 10) / 25)
        else self:SetAlpha(1) end
    end)
    hr:Hide()
    V.here = hr
    -- 지금 여기쯤 (보스 진행): 잡은 곳 → 다음 우두머리 사이에 분홍 번짐 + 꼬리표
    local gs = CreateFrame("Frame", nil, V.pinLayer)
    gs:SetSize(24, 24); gs:SetFrameLevel(V.pinLayer:GetFrameLevel() + 6)
    gs.glow = gs:CreateTexture(nil, "BACKGROUND"); gs.glow:SetTexture(MEDIA .. "glow_soft"); gs.glow:SetBlendMode("ADD")
    gs.glow:SetPoint("CENTER"); gs.glow:SetSize(56, 56); gs.glow:SetVertexColor(ACC[1], ACC[2], ACC[3], 0.6)
    gs.dot = gs:CreateTexture(nil, "ARTWORK"); gs.dot:SetTexture(MEDIA .. "circle"); gs.dot:SetSize(9, 9); gs.dot:SetPoint("CENTER")
    gs.dot:SetVertexColor(0.42, 0.16, 0.24, 1)
    gs.tag = CreateFrame("Frame", nil, gs); gs.tag:SetHeight(22); gs.tag:SetPoint("BOTTOM", gs, "TOP", 0, 4)
    gs.tag.bg = gs.tag:CreateTexture(nil, "BACKGROUND"); gs.tag.bg:SetAllPoints(); gs.tag.bg:SetTexture(MEDIA .. "pill22")
    gs.tag.bg:SetVertexColor(0.165, 0.11, 0.07, 0.92)
    gs.tag.rim = gs.tag:CreateTexture(nil, "BORDER"); gs.tag.rim:SetAllPoints(); gs.tag.rim:SetTexture(MEDIA .. "pill22rim")
    gs.tag.rim:SetVertexColor(0.79, 0.59, 0.24, 1)
    gs.tag.fs = gs.tag:CreateFontString(nil, "OVERLAY"); gs.tag.fs:SetFont(FontOf(), 13, ""); gs.tag.fs:SetPoint("CENTER")
    gs.tag.fs:SetTextColor(1, 0.89, 0.92)
    gs:EnableMouse(true)
    gs:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT"); GameTooltip:SetText(T("지금 여기쯤"))
        GameTooltip:AddLine(T("게임이 던전 안 내 자리를 안 알려줘서, 잡은 우두머리와 다음 우두머리 사이로 짚었어요. 몹을 보면 그 자리로 옮겨가요."), 0.8, 0.75, 0.73, true)
        GameTooltip:Show()
    end)
    gs:SetScript("OnLeave", function() GameTooltip:Hide() end)
    gs:SetScript("OnUpdate", function(self)
        local p = (math.sin(GetTime() * 2.2) + 1) / 2
        self.glow:SetAlpha(0.35 + 0.3 * p)
    end)
    gs:Hide()
    V.guess = gs
    -- 아래 가운데 범례 한 줄
    local lg = CreateFrame("Frame", nil, V)
    lg:SetHeight(24); lg:SetPoint("BOTTOM", V, "BOTTOM", 0, 10); lg:SetFrameLevel(V:GetFrameLevel() + 20)
    lg.bg = lg:CreateTexture(nil, "BACKGROUND"); lg.bg:SetAllPoints(); lg.bg:SetTexture(MEDIA .. "pill22")
    lg.bg:SetVertexColor(0.1, 0.075, 0.07, 0.85)
    lg.rim = lg:CreateTexture(nil, "BORDER"); lg.rim:SetAllPoints(); lg.rim:SetTexture(MEDIA .. "pill22rim"); lg.rim:SetVertexColor(0.79, 0.59, 0.24, 0.8)
    local x = 12
    local function Item(build, label)
        local f = CreateFrame("Frame", nil, lg); f:SetSize(16, 16); f:SetPoint("LEFT", lg, "LEFT", x, 0)
        build(f)
        local fs = MakeFS(lg, 11.5, { 0.93, 0.88, 0.8 }); fs:SetPoint("LEFT", f, "RIGHT", 4, 0); fs:SetText(T(label))
        x = x + 20 + fs:GetStringWidth() + 12
    end
    local function Medal(f, icon, col, desat)
        local bg = f:CreateTexture(nil, "ARTWORK"); bg:SetTexture(MEDIA .. "circle"); bg:SetAllPoints(); bg:SetVertexColor(0.165, 0.11, 0.07, 1)
        local rm = f:CreateTexture(nil, "ARTWORK", nil, 2); rm:SetTexture(MEDIA .. "med_rim"); rm:SetPoint("TOPLEFT", -1, 1); rm:SetPoint("BOTTOMRIGHT", 1, -1)
        if desat then rm:SetDesaturated(true) end
        local ic = f:CreateTexture(nil, "OVERLAY"); ic:SetTexture(icon); ic:SetSize(10, 10); ic:SetPoint("CENTER"); ic:SetVertexColor(col[1], col[2], col[3])
        return ic
    end
    Item(function(f) Medal(f, MEDIA .. "med_skull", { 0.96, 0.906, 0.776 }) end, "우두머리")
    Item(function(f) Medal(f, MEDIA .. "med_star", { 0.93, 0.91, 0.87 }, true) end, "선택 · 희귀")
    Item(function(f) local t = f:CreateTexture(nil, "ARTWORK"); t:SetTexture(MEDIA .. "med_note"); t:SetAllPoints() end, "메모")
    Item(function(f) local ic = Medal(f, MEDIA .. "exit_glyph", { 0.62, 0.89, 0.75 }); ic:SetRotation(-math.pi / 2) end, "계단")
    Item(function(f) local c = f:CreateTexture(nil, "ARTWORK"); c:SetTexture(MEDIA .. "circle"); c:SetSize(8, 8); c:SetPoint("CENTER"); c:SetVertexColor(1, 0.82, 0.35) end, "템")
    Item(function(f)
        for k = 0, 1 do
            local t = f:CreateTexture(nil, "ARTWORK"); t:SetTexture(MEDIA .. "med_step"); t:SetSize(5, 10)
            t:SetPoint("CENTER", -3 + k * 6, k == 0 and -2 or 2); t:SetVertexColor(0.85, 0.45, 0.55)
        end
    end, "지금 갈 길")
    lg:SetWidth(x)
    V.legend = lg
    V.floorBtns = {}
    V:SetScript("OnSizeChanged", Fit)
    -- 경로 지도가 떠 있는 동안: 아래 세계 지도 핀(던전 입구 · 퀘스트 …)이 비쳐 보이지 않게 지도 그림판을 감추고,
    --   겹치는 좌표 알약 · "고른 퀘만" 스위치도 잠깐 숨겨요 (닫으면 그대로)
    local function Cover(on)
        local wm = WorldMapFrame
        local sc = wm.ScrollContainer
        if sc and sc.Child then sc.Child:SetAlpha(on and 0 or 1) end
        for _, f in ipairs({ wm.leelCoordsPill, wm.leelQuestOnly }) do
            if f then f:SetAlpha(on and 0 or 1); pcall(f.EnableMouse, f, not on) end
        end
    end
    V:SetScript("OnShow", function(self)
        Fit(); Paint(); Cover(true)
        -- 다른 애드온의 큰 지도 판이 위에 덮으면 그보다 위로
        C_Timer.After(0.05, function()
            if not self:IsShown() then return end
            local wm, sc = WorldMapFrame, WorldMapFrame.ScrollContainer
            local top = self:GetFrameLevel()
            for _, ch in ipairs({ wm:GetChildren() }) do
                if ch ~= self and ch:IsShown() and ch.GetFrameLevel and ch ~= wm.BorderFrame and ch ~= wm.NavBar and ch ~= sc
                    and ch ~= wm.leelQuestOnly then
                    local l, r = ch:GetLeft(), ch:GetRight()
                    local sl, sr = sc:GetLeft(), sc:GetRight()
                    if l and sl and r and sr and (r - l) > (sr - sl) * 0.6 and ch:GetFrameStrata() == self:GetFrameStrata() then
                        top = math.max(top, ch:GetFrameLevel() + 30)
                    end
                end
            end
            if top > self:GetFrameLevel() then self:SetFrameLevel(math.min(top, 9000)) end
        end)
    end)
    V:SetScript("OnHide", function() Cover(false) end)
    V:Hide()
end

-- 입체 지도가 있는 던전은 게임 지도 위에 예전 길을 안 그려요 (Shift + M = 깨끗한 게임 지도 · 공격대는 그대로)
local function Solid(key) return ns.DungeonSolid and ns.DungeonSolid(key) or false end
-- 지도를 열 때 · 바뀔 때
local function Update(opening)
    if not WorldMapFrame or not WorldMapFrame:IsShown() then return end
    local db = DB()
    if db.droute == false then if V then V:Hide() end return end
    local key = CurrentKey() or previewKey or seenKey
    if not key or not Data() or not ns.RouteOf(key) or Solid(key) then if V then V:Hide() end return end
    if opening and key == previewKey and key ~= CurrentKey() then opening = false end
    if opening then
        hiddenByUser = false
        openMapID = WorldMapFrame:GetMapID()
        openT = GetTime()
        -- 층: 방 이름 > 게임 지도 번호 > 다음 우두머리 층 > 첫 층
        local dg = Dungeon(key)
        local floor
        local here = RoomHere(key)
        if here then floor = here.floor end
        if not floor then
            local mid = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
            if mid and not (issecretvalue and issecretvalue(mid)) and InList(dg.floors, mid) and not (D.floors[mid] and D.floors[mid].split) then floor = mid end
        end
        if not floor then
            local run = Run(key)
            for _, s in ipairs(Bosses(ns.RouteOf(key))) do if not StopDone(run, s) then floor = s[2]; break end end
        end
        cur.key, cur.floor = key, floor or dg.floors[1]
    end
    if hiddenByUser then return end
    if not V then Build() end
    cur.key = key
    if not cur.floor then cur.floor = Dungeon(key).floors[1] end
    V:Show(); Fit(); Paint()
end
ns.DungeonUpdate = Update

----------------------------------------------------------------------
-- 내 위치 (던전 안 · DungeonPos.lua 의 위치 찾기)
----------------------------------------------------------------------
local LOC = ns.DungeonLocator
local me
local function MeMarker()
    if me then return me end
    me = CreateFrame("Frame", nil, V.pinLayer)
    me:SetSize(22, 22)
    me.glow = me:CreateTexture(nil, "BACKGROUND"); me.glow:SetTexture(MEDIA .. "circle"); me.glow:SetBlendMode("ADD")
    me.glow:SetPoint("CENTER"); me.glow:SetSize(52, 52); me.glow:SetVertexColor(ACC[1], ACC[2], ACC[3], 0.5)
    me.ring = me:CreateTexture(nil, "BORDER"); me.ring:SetTexture(MEDIA .. "circle"); me.ring:SetAllPoints()
    me.ring:SetVertexColor(1, 1, 1, 1)
    me.dot = me:CreateTexture(nil, "ARTWORK"); me.dot:SetTexture(MEDIA .. "circle")
    me.dot:SetPoint("TOPLEFT", 3, -3); me.dot:SetPoint("BOTTOMRIGHT", -3, 3); me.dot:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
    me.arrow = me:CreateTexture(nil, "OVERLAY"); me.arrow:SetTexture("Interface\\Minimap\\MinimapArrow")
    me.arrow:SetPoint("CENTER"); me.arrow:SetSize(30, 30)
    me.fs = MakeFS(me, 11.5, ACC); me.fs:SetPoint("BOTTOM", me, "TOP", 0, 6); me.fs:SetText(T("나"))
    me:EnableMouse(true)
    me:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(T("내 위치"))
        GameTooltip:AddLine(self.held and T("전투 중이라 마지막 자리예요") or T("비행 조련사까지 거리로 잰 자리 (몇 야드 오차)"), 0.8, 0.75, 0.73, true)
        GameTooltip:Show()
    end)
    me:SetScript("OnLeave", function() GameTooltip:Hide() end)
    return me
end
local function InsideMap(u, v) return u and u >= -0.02 and u <= 1.02 and v >= -0.02 and v <= 1.02 end

-- 위치 찾기가 돌아도 되는 때: 지도에 지금 들어와 있는 던전이 떠 있을 때만
if LOC then
    LOC.want = function()
        if not (V and V:IsVisible() and cur.key) then return end
        local k = CurrentKey()
        if k ~= cur.key then return end
        return k, Dungeon(k).floors
    end
end

local meT = 0
local function UpdateMe()
    if not (LOC and V and V:IsVisible() and cur.key and cur.key == CurrentKey()) then if me then me:Hide() end return end
    local x, y, held = LOC.Get(cur.key)
    if not x then if me then me:Hide() end return end
    local dg = Dungeon(cur.key)
    local u, v = LOC.ToFloor(cur.floor, x, y)
    if not InsideMap(u, v) then
        -- 다른 층에 있어요: 층을 직접 고른 지 15초 지났으면 따라가요
        local found
        for _, f in ipairs(dg.floors) do
            local fu, fv = LOC.ToFloor(f, x, y)
            if InsideMap(fu, fv) then found = f; u, v = fu, fv; break end
        end
        if not found then if me then me:Hide() end return end
        if GetTime() - (cur.manualT or -100) < 15 then if me then me:Hide() end return end
        cur.floor = found
        Paint()
    end
    if V.guess then V.guess:Hide() end   -- 진짜 자리가 있으면 「여기쯤」 짐작은 숨겨요
    local m = MeMarker()
    m:SetFrameLevel(V.pinLayer:GetFrameLevel() + 30)
    m:ClearAllPoints(); Place(m, u, v)
    m.held = held
    m:SetAlpha(held and 0.45 or 1)
    local w = D.world[cur.floor]
    local face = GetPlayerFacing and GetPlayerFacing()
    if type(face) == "number" and not (issecretvalue and issecretvalue(face)) and w and not w.f then
        m.arrow:SetRotation(face); m.arrow:Show(); m.dot:Hide()
    else
        m.arrow:Hide(); m.dot:Show()
    end
    local p = (GetTime() % 1.6) / 1.6
    m.glow:SetSize(30 + 34 * p, 30 + 34 * p); m.glow:SetAlpha((1 - p) * (held and 0.2 or 0.6))
    m:Show()
end
-- 게임이 직접 그리는 내 화살표 · 파티원 점 (UnitPositionFrame): 좌표를 애드온에 안 주고 게임이 그려 줘서 던전 안에서도 돼요
--   경로 지도 그림(cv)과 같은 칸에 그 층 지도 번호를 주면, 내가 그 층에 있을 때 화살표가 떠요
local upf, upfFloor
local function UpdateUPF()
    local show = V and V:IsVisible() and cur.key and cur.floor and cur.key == CurrentKey() and not (LeelMapDB and LeelMapDB.dpos == false)
    if not show then if upf then upf:Hide() end return end
    if not upf then
        local ok, f = pcall(CreateFrame, "UnitPositionFrame", nil, V.pinLayer, "UnitPositionFrameTemplate")
        if not ok or not f then upf = false return end
        f:SetAllPoints(cv)
        pcall(f.SetPinTexture, f, "player", "Interface\\WorldMap\\WorldMapArrow")
        pcall(f.SetPinSize, f, "player", 30)
        pcall(f.SetPinSize, f, "party", 14)
        pcall(f.SetPinSize, f, "raid", 12)
        upf = f
    end
    if upf == false then return end
    upf:SetFrameLevel(V.pinLayer:GetFrameLevel() + 31)
    if upfFloor ~= cur.floor then
        upfFloor = cur.floor
        pcall(upf.SetUiMapID, upf, D.floors[cur.floor] and D.floors[cur.floor].ui or cur.floor)
        if upf.SetNeedsFullUpdate then pcall(upf.SetNeedsFullUpdate, upf) end
    end
    upf:Show()
    if upf.UpdatePlayerPins then pcall(upf.UpdatePlayerPins, upf) end
end
local meFrame = CreateFrame("Frame")
meFrame:SetScript("OnUpdate", function(_, el)
    meT = meT + el
    if meT < 0.15 then return end
    meT = 0
    UpdateMe()
    UpdateUPF()
end)

-- 화면 위 작은 칸 (던전 안 · 지도를 닫았을 때): 던전 이름 · 다음 우두머리 · 근처 / 여기쯤 · 진행 칸
--   누르면 지도 · 오른쪽 클릭 = 끄기 (/르엘던전위치 막대 로 다시 켜요) · 끌어서 옮기기
local hud
local function HudBuild()
    hud = CreateFrame("Button", "LeelMap_DungeonHud", UIParent)
    hud:SetSize(260, 42); hud:SetFrameStrata("MEDIUM"); hud:SetClampedToScreen(true); hud:SetMovable(true)
    hud:RegisterForDrag("LeftButton"); hud:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    local pos = DB().dhudPos
    if pos then hud:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else hud:SetPoint("TOP", 0, -70) end
    hud.bg = hud:CreateTexture(nil, "BACKGROUND"); hud.bg:SetTexture(MEDIA .. "pill32"); hud.bg:SetAllPoints()
    hud.bg:SetVertexColor(INK[1], INK[2], INK[3], 0.92)
    hud.fs = MakeFS(hud, 13, { 1, 1, 1 }); hud.fs:SetPoint("TOP", 0, -7)
    hud.dots = {}
    hud:SetScript("OnDragStart", hud.StartMoving)
    hud:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, _, x, y = self:GetPoint()
        DB().dhudPos = { p, x, y }
    end)
    hud:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            DB().dhud = false; hud:Hide()
            print("|cfff2b3c2[르엘 지도]|r " .. T("던전 위 작은 칸을 껐어요 · /르엘던전위치 막대 로 다시 켜요"))
            return
        end
        if InCombatLockdown() then print("|cfff2b3c2[르엘 지도]|r " .. T("전투가 끝나면 지도를 열 수 있어요")); return end
        if ToggleWorldMap then ToggleWorldMap() elseif WorldMapFrame then WorldMapFrame:Show() end
    end)
    hud:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_BOTTOM"); GameTooltip:SetText(T("르엘 지도 · 지금 여기쯤"))
        GameTooltip:AddLine(T("클릭: 지도 · 오른쪽 클릭: 끄기 · 끌어서 옮기기"), 0.8, 0.75, 0.73, true)
        GameTooltip:AddLine(T("근처 = 화면에 보인 몹 · 여기쯤 = 방 이름 · 칸 = 우두머리 진행 (노랑 = 지금 가는 곳)"), 0.6, 0.56, 0.55, true)
        GameTooltip:Show()
    end)
    hud:SetScript("OnLeave", function() GameTooltip:Hide() end)
end
local function HudPaint()
    local key = (IsInInstance and IsInInstance()) and CurrentKey() or nil
    local want = key and DB().dhud == true and not (WorldMapFrame and WorldMapFrame:IsShown())
    if not want then if hud then hud:Hide() end return end
    local route = Data() and ns.RouteOf(key)
    local dg = Dungeon(key)
    if not (route and dg) then if hud then hud:Hide() end return end
    if not hud then HudBuild() end
    local run = Run(key)
    local bosses = Bosses(route)
    local nextIdx = NextBoss(run, bosses)
    local parts = { "|cfff2b3c2" .. Pick(dg.ko, dg.en) .. "|r" }
    local nx = nextIdx and bosses[nextIdx]
    if nx then parts[#parts + 1] = T("다음") .. " |cfff2b3c2" .. Pick(nx[5], nx[6]) .. "|r"
    elseif #bosses > 0 then parts[#parts + 1] = "|cff9fe3c0" .. T("다 잡았어요") .. "|r" end
    local near = (seen.key == key and seen.s and GetTime() - seen.t < 30) and seen.s or nil
    if near then parts[#parts + 1] = "|cffffd36b" .. T("근처") .. " " .. Pick(near[5], near[6]) .. "|r"
    else local rm = RoomHere(key); if rm then parts[#parts + 1] = "|cffffd36b" .. T("여기쯤") .. " " .. rm.name .. "|r" end end
    hud.fs:SetText(table.concat(parts, "  |cff8a7a76·|r  "))
    -- 우두머리 진행 칸
    local n = #bosses
    local dw, gap = 18, 4
    for i = 1, math.max(n, #hud.dots) do
        local d = hud.dots[i]
        if i <= n then
            if not d then d = hud:CreateTexture(nil, "ARTWORK"); d:SetTexture(MEDIA .. "pill22"); d:SetSize(dw, 6); hud.dots[i] = d end
            d:ClearAllPoints(); d:SetPoint("BOTTOMLEFT", hud, "BOTTOM", -((n * dw + (n - 1) * gap) / 2) + (i - 1) * (dw + gap), 7)
            if StopDone(run, bosses[i]) then d:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
            elseif i == nextIdx then d:SetVertexColor(1, 0.83, 0.42, 1)
            else d:SetVertexColor(0.3, 0.24, 0.23, 1) end
            d:Show()
        elseif d then d:Hide() end
    end
    hud:SetWidth(math.max(160, hud.fs:GetStringWidth() + 40, n * (dw + gap) + 30))
    hud:Show()
end
C_Timer.NewTicker(1, function() local ok = pcall(HudPaint); if not ok and hud then hud:Hide() end end)

-- 던전 진행 카드 (오른쪽): 우두머리 목록 · 잡은 시간 · 다음 우두머리 (노란 줄) · 근처 꼬리표 · 걸린 시간
--   머리줄 클릭 = 접기/펴기 · 끌어서 옮기기 · 오른쪽 클릭 = 끄기 (/르엘던전위치 카드 로 다시 켜요)
local YEL = { 1, 0.85, 0.42 }
local function Clock(sec)
    sec = math.max(0, math.floor(sec or 0))
    local h, m, x = math.floor(sec / 3600), math.floor(sec % 3600 / 60), sec % 60
    if h > 0 then return string.format("%d:%02d:%02d", h, m, x) end
    return string.format("%d:%02d", m, x)
end
local function KillAt(run, bs)
    if not (run.kt and bs[9]) then return end
    for _, e in ipairs(bs[9]) do if run.kt[e] then return run.kt[e] end end
end
local function Flat(f, edge, ea)
    local bg = f:CreateTexture(nil, "BACKGROUND", nil, -7); bg:SetAllPoints(); bg:SetColorTexture(0.055, 0.047, 0.065, 0.92)
    local function L(p1, p2, w, h)
        local t = f:CreateTexture(nil, "BORDER"); t:SetColorTexture(edge[1], edge[2], edge[3], ea)
        t:SetPoint(p1); t:SetPoint(p2); if w then t:SetWidth(w) else t:SetHeight(h) end
    end
    L("TOPLEFT", "TOPRIGHT", nil, 1); L("BOTTOMLEFT", "BOTTOMRIGHT", nil, 1)
    L("TOPLEFT", "BOTTOMLEFT", 1); L("TOPRIGHT", "BOTTOMRIGHT", 1)
    local acc = f:CreateTexture(nil, "ARTWORK", nil, 7); acc:SetColorTexture(edge[1], edge[2], edge[3], 1)
    acc:SetPoint("TOPLEFT", 0, 0); acc:SetPoint("BOTTOMLEFT", 0, 0); acc:SetWidth(2)
end
----------------------------------------------------------------------
-- 직팟: 안 잡을 우두머리 고르기 (던전마다 기억) · DB().skip[던전][영어 이름] = true
----------------------------------------------------------------------
local pickN = 0        -- 고른 게 바뀔 때마다 하나씩 (지도가 길을 다시 만들어요)
local function SkipSet(key) local a = DB().skip; return a and a[key] end
local function Changed()
    pickN = pickN + 1
    if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end
    if V and V:IsShown() then Paint() end
    if ns.DungeonOverRefresh then pcall(ns.DungeonOverRefresh) end
end
local function SetSkips(key, keep)      -- keep(번호, 우두머리) = true 면 잡아요 · nil 이면 전부
    local db = DB(); db.skip = db.skip or {}
    local set, n, left = {}, 0, 0
    if keep then
        for i, b in ipairs(Bosses(ns.RouteOf(key))) do if keep(i, b) then left = left + 1 else set[b[6]] = true; n = n + 1 end end
        if left == 0 then return false end
    end
    db.skip[key] = n > 0 and set or nil
    return true
end
-- 진행 중인 퀘스트 목표 글에 이름이 나오는 우두머리
local function QuestBosses(key)
    local text = {}
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo and C_QuestLog.GetQuestObjectives then
        for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
            local info = C_QuestLog.GetInfo(i)
            if info and not info.isHeader and info.questID then
                for _, o in ipairs(C_QuestLog.GetQuestObjectives(info.questID) or {}) do
                    if type(o.text) == "string" and not o.finished then text[#text + 1] = o.text end
                end
            end
        end
    end
    local hit, all = {}, table.concat(text, "\n")
    for _, b in ipairs(Bosses(ns.RouteOf(key))) do
        if (b[5] ~= "" and all:find(b[5], 1, true)) or (b[6] ~= "" and all:find(b[6], 1, true)) then hit[b[6]] = true end
    end
    return hit
end
-- 막보까지 가려면 꼭 잡아야 하는 우두머리 (열쇠 · 문 · 나타나는 조건)
local PRESET_NEED = {
    scholomance = { ["Rattlegore"] = true, ["Lorekeeper Polkelt"] = true, ["Doctor Theolen Krastinov"] = true, ["Instructor Malicia"] = true,
        ["The Ravenian"] = true, ["Lord Alexei Barov"] = true, ["Lady Illucia Barov"] = true },
    stratholme_ud = { ["Nerub'enkan"] = true, ["Baroness Anastari"] = true, ["Maleki the Pallid"] = true, ["Ramstein the Gorger"] = true },
}
ns.DungeonNeed = { scholomance = PRESET_NEED.scholomance }
local PRESET = {
    { "all", "전부", function() return nil end, "모든 우두머리" },
    { "last", "막보만", function(key) local n, nd = #Bosses(ns.RouteOf(key)), PRESET_NEED[key] or {}; return function(i, b) return i == n or nd[b[6]] end end, "마지막 우두머리로 곧장 · 열쇠나 문 때문에 꼭 잡아야 하는 우두머리는 남겨요 (스칼로맨스 · 스트라솔름)" },
    { "quest", "내 퀘스트", function(key) local h = QuestBosses(key); return function(_, b) return h[b[6]] end end, "진행 중인 퀘스트 목표에 이름이 나오는 우두머리" },
    { "gear", "내 템", function(key)
        local ok, d = false, nil
        if _G.LeelUI_BiSDungeonDrops then ok, d = pcall(_G.LeelUI_BiSDungeonDrops, key) end
        local h = {}
        if ok and d then for si, s in ipairs(D.routes[key].stops) do if d[si] then h[s[6]] = true end end end
        return function(_, b) return h[b[6]] end
    end, "르엘 BiS 가 내게 좋다고 보는 템을 주는 우두머리" },
    { "trib", "공물 런", function(key) local tb = ns.TRIB[key]; return function(_, b) return b[6] == tb.last end end, "우두머리를 살려 두고 왕만 잡는 길 · 많이 살릴수록 공물 상자가 좋아져요" },
}

-- 이 던전에서 보일 단추: 길 고르기가 있으면 전부 · 길들 · 내 템
local function PresetOf(key)
    local W = key and Data() and D.ways and D.ways[key]
    if not W or not (W[1] and W[1].ko) then return ns.TRIB[key] and PRESET or { PRESET[1], PRESET[2], PRESET[3], PRESET[4] } end
    W.defs = W.defs or (function()
        local l = { PRESET[1] }
        for _, w in ipairs(W) do if w.ko then l[#l + 1] = { w.id, w.ko, nil, w.tip, w } end end
        l[#l + 1] = PRESET[4]
        return l
    end)()
    return W.defs
end
function ns.DungeonWaySet(key, w)      -- w = 길 (nil = 원래 길)
    local db = DB(); db.way = db.way or {}; db.pickBy = db.pickBy or {}
    db.way[key] = w and w.id or nil
    if db.drun and db.drun.key == key then db.drun.autoWay = nil end
    if not w then return end
    local hit = {}
    for _, n in ipairs(w.keep) do hit[n] = true end
    if w.nokey and not ns.WayKey(w) then for _, n in ipairs(w.nokey) do hit[n] = true end end
    SetSkips(key, function(_, b) return hit[b[6]] end)
    db.pickBy[key] = w.id
end

----------------------------------------------------------------------
-- 던전 진행 카드: 평소 = 글자만 (마우스 통과) · 마우스를 올리면 = 직팟 고르기 · 기록
----------------------------------------------------------------------
local card
local CARD_W = 292
local function Rest(run, bosses)      -- 잡기로 한 우두머리만
    local l = {}
    for i, b in ipairs(bosses) do if not Skipped(run.key, b) then l[#l + 1] = i end end
    return l
end
local function OutFS(parent, size, col) local fs = parent:CreateFontString(nil, "OVERLAY"); fs:SetFont(FontOf(), size, "OUTLINE"); fs:SetTextColor(col[1], col[2], col[3]); fs:SetShadowColor(0, 0, 0, 0.8); fs:SetShadowOffset(1, -1); return fs end
local function PlaceCard()
    card:ClearAllPoints()
    local p = DB().dcardAt
    if p then card:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", p[1], p[2]); return end
    local old = DB().dcardPos     -- 예전 카드 자리 이어받기
    if old then card:SetPoint(old[1], UIParent, old[1], old[2], old[3]) else card:SetPoint("TOPRIGHT", UIParent, "TOPRIGHT", -24, -250) end
    local r, t = card:GetRight(), card:GetTop()
    if r and t then card:ClearAllPoints(); card:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", r, t); DB().dcardAt = { r, t } end
end
function ns.PlaceDungeonCard() PlaceCard() end
function ns.DungeonCardOver() return card and card.dock and card:IsShown() and card:IsMouseOver() and true or false end
-- 쐐기판은 작은 던전 지도 바로 밑 오른쪽 끝에 붙어요 (지도를 옮기면 같이) · 따로 두기 = /르엘던전위치 따로
function ns.CardDock(c)
    local m = DB().dcardFree ~= true and DB().dover ~= false and ns.DungeonSmallMap and ns.DungeonSmallMap() or nil
    if m then
        local k = m:GetScale() or 1
        if c.dock ~= m or c.dockK ~= k then c.dock, c.dockK = m, k; c:SetScale(k); c:ClearAllPoints(); c:SetPoint("TOPRIGHT", m, "BOTTOMRIGHT", -4, -4) end
    elseif c.dock ~= false then c.dock, c.dockK, c.dodge = false, nil, nil; c:SetScale(1); PlaceCard() end
    return m
end
function ns.DungeonWayAll(key) if DB().drun and DB().drun.key == key then DB().drun.autoWay = nil end SetSkips(key, nil); DB().pickBy = DB().pickBy or {}; DB().pickBy[key] = "all" end
function ns.DungeonWayTouch() Changed() end
function ns.DungeonTribSet(key, on)
    if not ns.TRIB[key] or not Data() then return end
    DB().pickBy = DB().pickBy or {}
    if on then SetSkips(key, function(_, b) return b[6] == ns.TRIB[key].last end); DB().pickBy[key] = "trib"
    else SetSkips(key, nil); DB().pickBy[key] = "all" end
    Changed()
end
-- 화면 자리 (UIParent 기준 왼 · 아래 · 오른 · 위)
local function Box(f)
    if not (f and f.IsVisible and f:IsVisible() and f.GetLeft) then return end
    local l, b, r, t = f:GetLeft(), f:GetBottom(), f:GetRight(), f:GetTop()
    if not (l and b and r and t) then return end
    local k = f:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return l * k, b * k, r * k, t * k
end
-- 퀘스트 목록과 겹치면 비켜요 (직접 끌어 놓은 자리는 그대로): 목록 왼쪽 · 던전 지도가 있으면 그 아래
local function DodgeCard()
    if card.dock or DB().dcardMine or card.open or card.moving then return end
    local p = DB().dcardAt
    if not p then return end
    local W, H = card:GetWidth(), card:GetHeight()
    local r, t = p[1], p[2]
    local function Hits(l, b, rr, tt) return l and r - W < rr and r > l and t - H < tt and t > b end
    for _, n in ipairs({ "ForgLevelingFrame", "Questie_BaseFrame", "ObjectiveTrackerFrame", "WatchFrame" }) do
        local l, b, rr, tt = Box(_G[n])
        if Hits(l, b, rr, tt) then r = l - 18; if r - W < 0 then r = math.min(UIParent:GetWidth() - 10, rr + W + 18) end; break end
    end
    local l, b, rr, tt = Box(_G.LeelMap_DungeonOver)
    if l then b = b - 48; if Hits(l, b, rr, tt) then t = math.max(H + 10, b - 8) end end
    local sg = math.floor(r) .. ":" .. math.floor(t)
    if card.dodge ~= sg then card.dodge = sg; card:ClearAllPoints(); card:SetPoint("TOPRIGHT", UIParent, "BOTTOMLEFT", r, t) end
end
local function CardBuild()
    card = CreateFrame("Frame", "LeelMap_DungeonCard", UIParent)
    card:SetSize(CARD_W, 200); card:SetFrameStrata("MEDIUM"); card:SetClampedToScreen(true); card:SetMovable(true); card:EnableMouse(false)
    PlaceCard()
    card.bg = CreateFrame("Frame", nil, card); card.bg:SetPoint("TOPLEFT", -10, 10); card.bg:SetPoint("BOTTOMRIGHT", 10, -10); card.bg:SetFrameLevel(card:GetFrameLevel()); card.bg:EnableMouse(false)
    card.bg:Hide()      -- 안 보여요: 펼친 동안 마우스가 머무는 자리만 재요
    local hd = CreateFrame("Button", nil, card)
    hd:SetPoint("TOPLEFT"); hd:SetPoint("TOPRIGHT"); hd:SetHeight(46); hd:EnableMouse(false)
    hd:RegisterForDrag("LeftButton"); hd:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    card.hd = hd
    card.name = OutFS(hd, 14, ACC); card.name:SetPoint("TOPRIGHT", 0, 0)
    card.clock = OutFS(hd, 26, { 1, 1, 1 }); card.clock:SetPoint("TOPRIGHT", 0, -17)
    card.count = OutFS(hd, 14, YEL); card.count:SetPoint("BOTTOMRIGHT", card.clock, "BOTTOMLEFT", -9, 3)
    card.bar0 = card:CreateTexture(nil, "ARTWORK"); card.bar0:SetColorTexture(0.2, 0.17, 0.19, 0.85); card.bar0:SetSize(180, 4); card.bar0:SetPoint("TOPRIGHT", 0, -50)
    card.bar = card:CreateTexture(nil, "ARTWORK", nil, 2); card.bar:SetColorTexture(ACC[1], ACC[2], ACC[3], 1); card.bar:SetHeight(4); card.bar:SetPoint("LEFT", card.bar0, "LEFT")
    hd:SetScript("OnDragStart", function()
        if card.dock and ns.DungeonMapDrag then card.mapDrag = true; ns.DungeonMapDrag(true); return end      -- 지도째로
        card.moving = true; card:StartMoving()
    end)
    hd:SetScript("OnDragStop", function()
        if card.mapDrag then card.mapDrag = nil; ns.DungeonMapDrag(false); return end
        card:StopMovingOrSizing(); card.moving = nil
        local r, t = card:GetRight(), card:GetTop()
        if r and t then DB().dcardAt = { r, t }; DB().dcardMine = true; PlaceCard() end
    end)
    hd:SetScript("OnClick", function(_, btn)
        if btn == "RightButton" then
            DB().dcard = false; card:Hide()
            print("|cfff2b3c2[르엘 지도]|r " .. T("진행 카드를 껐어요 · /르엘던전위치 카드 로 다시 켜요"))
            return
        end
        DB().dcardMin = not DB().dcardMin
        ns.DungeonCardPaint()
    end)
    hd:SetScript("OnEnter", function(self)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(T("르엘 지도 · 던전 진행"))
        GameTooltip:AddLine(T("끌어서 옮기기 · 클릭: 평소에 다음 우두머리만 / 목록도 · 오른쪽 클릭: 끄기"), 0.8, 0.75, 0.73, true)
        GameTooltip:Show()
    end)
    hd:SetScript("OnLeave", function() GameTooltip:Hide() end)
    -- 묶음 단추
    card.chips = {}
    for i = 1, 5 do
        local b = CreateFrame("Button", nil, card)
        b:SetSize(66, 22); b:SetPoint("TOPLEFT", (i - 1) * 72, -60)
        b.fs = OutFS(b, 13, { 0.72, 0.67, 0.67 }); b.fs:SetPoint("CENTER")
        b:SetScript("OnClick", function()
            local key = card.key
            if not key then return end
            local p = PresetOf(key)[i]
            if not p then return end
            if p[5] then ns.DungeonWaySet(key, p[5]); Changed() return end
            local was = DB().way and DB().way[key]
            if was then DB().way[key] = nil end
            if not SetSkips(key, p[3](key)) then if was then DB().way[key] = was end print("|cfff2b3c2[르엘 지도]|r " .. T("여기에 맞는 우두머리가 없어요") .. ": " .. T(p[2])) return end
            DB().pickBy = DB().pickBy or {}; DB().pickBy[key] = p[1]
            Changed()
        end)
        b:SetScript("OnEnter", function(self)
            local p = PresetOf(card.key)[i]
            if not p then return end
            if not self.on then self.fs:SetTextColor(1, 1, 1) end
            GameTooltip:SetOwner(self, "ANCHOR_TOP"); GameTooltip:SetText(T(p[2])); GameTooltip:AddLine(T(p[4]), 0.8, 0.75, 0.73, true)
            if p[5] and p[5].need then
                local has = ns.WayKey(p[5])
                GameTooltip:AddLine(has and T("어둠괴철로 열쇠: 있음 (가까운 문으로 가요)") or T("어둠괴철로 열쇠: 없음 (법의 심판장 쪽으로 돌아가요)"), has and 0.47 or 1, has and 1 or 0.7, has and 0.78 or 0.6, true)
            end
            if p[1] == "trib" and ns.TRIB[card.key] then
                GameTooltip:AddLine(T("준비물 (앞 둘 = 함정 · 나머지 = 오우거 옷)"), YEL[1], YEL[2], YEL[3])
                for _, n in ipairs(NeedText(ns.TRIB[card.key])) do
                    local ok = n[2] >= n[3]
                    GameTooltip:AddDoubleLine(n[1], n[2] .. " / " .. n[3], 0.9, 0.87, 0.86, ok and 0.47 or 1, ok and 1 or 0.6, ok and 0.78 or 0.6)
                end
                GameTooltip:AddLine(T("안쪽 문: 도적 자물쇠 따기 · 대장장이 열쇠 · 기계공학 폭탄 중 하나"), 0.8, 0.75, 0.73, true)
            end
            GameTooltip:Show()
        end)
        b:SetScript("OnLeave", function(self) if not self.on then self.fs:SetTextColor(0.72, 0.67, 0.67) end GameTooltip:Hide() end)
        b:Hide(); card.chips[i] = b
    end
    card.more = OutFS(card, 13, { 0.72, 0.67, 0.67 })
    card.rows = {}
    -- Shift: 지도와 쐐기판이 한 덩어리로 잡혀요 (어느 쪽을 끌어도 같이)
    local gb = CreateFrame("Frame", nil, card); gb:SetPoint("TOPLEFT", -4, 4); gb:SetPoint("BOTTOMRIGHT", 4, -4); gb:SetFrameLevel(card:GetFrameLevel() + 30)
    gb.t = gb:CreateTexture(nil, "BACKGROUND"); gb.t:SetAllPoints(); gb.t:SetColorTexture(1, 0.69, 0.77, 0.22)
    gb:EnableMouse(true); gb:RegisterForDrag("LeftButton"); gb:Hide()
    gb:SetScript("OnDragStart", function() if card.dock and ns.DungeonMapDrag then card.mapDrag = true; ns.DungeonMapDrag(true) end end)
    local function Drop() if card.mapDrag then card.mapDrag = nil; ns.DungeonMapDrag(false) end end
    gb:SetScript("OnDragStop", Drop); gb:SetScript("OnHide", Drop)
    card.gb = gb
    -- 마우스가 0.25초 머물면 펼치고, 떠나면 0.4초 뒤 접어요 (평소엔 마우스가 그대로 통과해요)
    local t, hold = 0, 0
    card:SetScript("OnUpdate", function(self, el)
        t = t + el
        if t < 0.1 then return end
        local d = t; t = 0
        if self.moving then return end
        local shift = self.dock and (self.mapDrag or (ns.DungeonMoving and ns.DungeonMoving()) or (IsShiftKeyDown and IsShiftKeyDown())) and true or false
        if shift then
            if self.open then self.open = false; hold = 0; ns.DungeonCardPaint() end
            self.gb:Show(); self.gb.t:SetShown(self.mapDrag or self:IsMouseOver() or self.dock:IsMouseOver() or (ns.DungeonMoving and ns.DungeonMoving()) or false)
            if ns.DungeonMoveMouse then ns.DungeonMoveMouse() end
            self.wasShift = true
            return
        elseif self.wasShift then self.wasShift = nil; self.gb:Hide(); if ns.DungeonMoveMouse then ns.DungeonMoveMouse() end end
        local over = (self.open and self.bg or self):IsMouseOver() and not InCombatLockdown() and not (IsMouselooking and IsMouselooking())
        if InCombatLockdown() and self.open then self.open = false; hold = 0; ns.DungeonCardPaint() return end
        if (over and true or false) == (self.open and true or false) then hold = 0 return end
        hold = hold + d
        if hold >= (self.open and 0.4 or 0.25) then hold = 0; self.open = over and true or false; ns.DungeonCardPaint() end
    end)
end
local function CardRow(i)
    local r = card.rows[i]
    if r then return r end
    r = CreateFrame("Button", nil, card)
    r:SetSize(CARD_W, 24); r:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    -- 금빛은 따로 둔 틀에 그려요: 번짐(그라데이션)을 건 그림은 게임에서 투명도가 안 먹어서, 틀째로 숨기고 흐리게 해요
    r.hl = CreateFrame("Frame", nil, r); r.hl:SetPoint("TOPLEFT", 0, 0); r.hl:SetPoint("BOTTOMRIGHT", 6, 0); r.hl:SetFrameLevel(math.max(0, r:GetFrameLevel() - 1))
    r.hl.t = r.hl:CreateTexture(nil, "BACKGROUND"); r.hl.t:SetAllPoints(); r.hl.t:SetColorTexture(1, 1, 1, 1)
    if not (r.hl.t.SetGradient and CreateColor and pcall(r.hl.t.SetGradient, r.hl.t, "HORIZONTAL", CreateColor(YEL[1], YEL[2], YEL[3], 0), CreateColor(YEL[1], YEL[2], YEL[3], 0.34))) then r.hl.t:SetColorTexture(YEL[1], YEL[2], YEL[3], 0.18) end
    r.hl.a = 0; r.hl:SetAlpha(0); r.hl:Hide()
    -- 마우스를 댄 줄: 금빛이 번지고 「빼기 / 넣기」가 떠요
    function r.Hov(on)
        r.hov = on
        local n, f = r.nc, r.ic
        if on and r.act then r.name:SetTextColor(1, 1, 1); r.info:SetText(r.act); r.info:SetTextColor(1, 0.91, 0.66)
        elseif n then r.name:SetTextColor(n[1], n[2], n[3]); r.info:SetText(r.it); r.info:SetTextColor(f[1], f[2], f[3]) end
    end
    r:SetScript("OnUpdate", function(self, el)
        local h, to = self.hl, self.hov and 1 or 0
        if h.a == to then return end
        h.a = to > h.a and math.min(1, h.a + el * 7) or math.max(0, h.a - el * 5)
        h:SetAlpha(h.a); h:SetShown(h.a > 0)
    end)
    r.name = OutFS(r, 14, { 1, 1, 1 }); r.info = OutFS(r, 13, ACC); r.delta = OutFS(r, 12, { 0.47, 1, 0.78 })
    r:SetScript("OnEnter", function(self)
        local bs = self.bs
        if not bs then return end
        self.Hov(true)
        GameTooltip:SetOwner(self, "ANCHOR_LEFT"); GameTooltip:SetText(Pick(bs[5], bs[6]))
        local note = Pick(bs[7], bs[8])
        if note and note ~= "" then GameTooltip:AddLine(note, 0.85, 0.8, 0.78, true) end
        GameTooltip:AddLine(T("클릭: 잡기 / 건너뛰기 · 오른쪽 클릭: 잡았어요 표시"), 0.6, 0.56, 0.55, true)
        GameTooltip:Show()
    end)
    r:SetScript("OnLeave", function(self) self.Hov(false); GameTooltip:Hide() end)
    r:SetScript("OnHide", function(self) self.hov = nil; self.hl.a = 0; self.hl:SetAlpha(0); self.hl:Hide() end)
    r:SetScript("OnClick", function(self, btn)
        local key, bs = card.key, self.bs
        if not (key and bs) then return end
        local run = Run(key)
        if btn == "RightButton" then
            local e = bs[9]
            if StopDone(run, bs) then
                if e then for _, x in ipairs(e) do run.done[x] = nil end end
                run.done["s:" .. bs[5]] = nil
            else run.done[(e and e[1]) or ("s:" .. bs[5])] = true end
            run.hand = true          -- 손으로 표시한 판은 기록에 안 넣어요
        else
            local set = SkipSet(key) or {}
            local on = not set[bs[6]]
            if on then
                local left = 0
                for _, b in ipairs(Bosses(ns.RouteOf(key))) do if not set[b[6]] then left = left + 1 end end
                if left <= 1 then print("|cfff2b3c2[르엘 지도]|r " .. T("하나는 남겨 두세요")) return end
            end
            local new = {}
            for k in pairs(set) do new[k] = true end
            new[bs[6]] = on or nil
            SetSkips(key, function(_, b) return not new[b[6]] end)
            DB().pickBy = DB().pickBy or {}; DB().pickBy[key] = next(new) and "own" or "all"
        end
        Changed()
    end)
    card.rows[i] = r
    return r
end
-- 최고 기록: 같은 우두머리들을 다 잡은 판끼리만 견줘요
local function BestKey(key, bosses)
    local l = {}
    for i, b in ipairs(bosses) do if not Skipped(key, b) then l[#l + 1] = i end end
    local w = ns.WayOf(key)
    return key .. (w and w.ko and "/" .. w.id or "") .. ":" .. table.concat(l, ",")
end
-- 고른 길에서는 잡기로 한 우두머리만 1, 2, 3 …
function ns.WayNo(key, bosses, i)
    local w = ns.WayOf(key)
    if not (w and w.ko) then return tostring(i) end
    if Skipped(key, bosses[i]) then return "-" end
    local n = 0
    for j = 1, i do if not Skipped(key, bosses[j]) then n = n + 1 end end
    return tostring(n)
end
-- 메달 줄 (3번 시안 · 2026-12-30): 지도 번호와 같은 메달을 잡은 순서대로 한 줄로 · 다음 우두머리만 크게
--   마우스를 대면 목록(고르기)으로 펼쳐져요 · /르엘던전위치 줄 · 목록 · 메달 = 모양 바꾸기
--   모양 셋: 줄 (처음) · 목록 (쐐기판) · 메달
function ns.DungeonCardStyle() local v = DB().dcardStyle; return (v == "medal" or v == "list") and v or "line" end
function ns.DungeonMedalHide() local m = card and card.md; if m then m:Hide() end end
-- 낱말 단위 줄바꿈: fs 의 글씨 크기로 재서 W 안에 들어가게 \n 을 넣어요
function ns.WrapWords(fs, text, W)
    local g = fs.GetUnboundedStringWidth and "GetUnboundedStringWidth" or "GetStringWidth"
    local function Len(t) fs:SetText(t); return fs[g](fs) or 0 end
    local all = Len(text)
    if all <= W - 2 then return text end
    local function Try(max)
        local out, cur = {}, nil
        for w in text:gmatch("%S+") do
            local t = cur and (cur .. " " .. w) or w
            if cur and Len(t) > max then out[#out + 1] = cur; cur = w else cur = t end
        end
        out[#out + 1] = cur
        return out
    end
    local best = Try(W - 4)
    local n = #best
    for k = 1, 6 do      -- 줄 수가 그대로면 폭을 조금씩 줄여 고르게
        local l = Try((W - 4) * (1 - k * 0.07))
        if #l > n then break end
        best = l
    end
    return table.concat(best, "\n")
end
-- 내 최고 기록과 견주기 (「시간 다듬기」 3번 · 2026-12-30): 마지막으로 잡은 우두머리(공물은 지난 할 일)까지 걸린 시간 차이 (초) · 기록이 없으면 nil
--   다음 우두머리를 지난번에 잡은 때가 이미 지났으면, 그때부터는 늦어지는 만큼 계속 늘어나요
function ns.DungeonPace(key, run, bosses, rest, nextIdx, best, all, fin)
    if not best then return end
    if fin then return all - best.all end
    local old, at = best.kt or {}, nil
    local df
    for _, i in ipairs(rest) do
        local ka, o = StopDone(run, bosses[i]) and KillAt(run, bosses[i]), old[bosses[i][6]]
        if ka and o and (not at or ka > at) then at, df = ka, ka - run.t0 - o end
    end
    local due = nextIdx and old[bosses[nextIdx][6]]
    local tb = ns.TribOn(key)
    if tb and run.st and best.st then
        local n = 0
        for i = 1, #tb.steps do if run.st[i] then n = i end end
        if n > 0 and best.st[n] then df = run.st[n] - best.st[n] end
        due = best.st[n + 1] or due
    end
    if due and all > due and all - due > (df or 0) then df = all - due end
    return df
end
-- 공물 런: 할 일을 지난 때 (내 자리 어림이라 몇 초는 다를 수 있어요)
function ns.DungeonStepTimes(key, run, all)
    local tb = ns.TribOn(key)
    local now = tb and ns.DungeonTribAt and ns.DungeonTribAt(key)
    if not now then return end
    run.st = run.st or {}
    for i = 1, #tb.steps do if i >= now then run.st[i] = nil elseif not run.st[i] then run.st[i] = all end end
end
-- 한 줄 (「길만 남기기」 2번 · 2026-12-30): 왼쪽 시간 · 오른쪽 다음 갈 곳과 거리 · 할 일이 있으면 밑에 설명 한 줄
function ns.DungeonLineRow(key, run, bosses, nextIdx, near, left, W, jump, df)
    local m = card.lr
    if not m then
        m = CreateFrame("Frame", nil, card); m:SetAllPoints(); m:EnableMouse(false); card.lr = m
        m.nm, m.di, m.tx = OutFS(m, 17, YEL), OutFS(m, 13, { 0.47, 1, 0.78 }), OutFS(m, 12.5, { 0.88, 0.84, 0.83 })
        m.nm:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, -3); m.tx:SetJustifyH("RIGHT"); m.tx:SetWordWrap(true)
        m.dl = OutFS(m, 15, { 0.47, 1, 0.78 }); m.dl:SetFont(NUM, 15, "OUTLINE")
    end
    m:Show()
    -- 시간 옆 작은 숫자: 초록 - = 내 기록보다 빠름 · 빨강 + = 느림
    if df then
        df = math.floor(df)
        m.dl:SetText((df == 0 and "" or df < 0 and "-" or "+") .. Clock(math.abs(df)))
        if df <= 0 then m.dl:SetTextColor(0.47, 1, 0.66) else m.dl:SetTextColor(1, 0.51, 0.51) end
    else m.dl:SetText("") end
    local cw = (card.clock:GetStringWidth() or 0)
    local dw = df and (m.dl:GetStringWidth() or 0) + 7 or 0
    local nb, tb = nextIdx and bosses[nextIdx], ns.TribOn(key)
    -- 순서와 달라도 눈앞에 있는 우두머리를 보여 줘요 (공물 런 할 일은 그대로)
    if near and nb and near ~= nb and not tb and not ns.DungeonFight and not StopDone(run, near) and not Skipped(key, near) then
        for _, b in ipairs(bosses) do if b == near then nb = b end end
    end
    local nm, di, tx = "", "", ""
    if not nb then nm = T("다 잡았어요"); m.nm:SetTextColor(0.62, 0.89, 0.75)
    else
        m.nm:SetTextColor(YEL[1], YEL[2], YEL[3])
        nm = Pick(nb[5], nb[6])
        local far = left
        if tb then m.tat = ns.DungeonTribAt and ns.DungeonTribAt(key) or m.tat or 1 end
        local st = tb and tb.steps[m.tat]
        if st then nm, tx = Pick(st[3], st[4]), Pick(st[5], st[6]) or ""; far = ns.DungeonStepLeft and ns.DungeonStepLeft(key, st) or nil; near = nil
        elseif jump then tx = T("안마당으로 뛰어내려서 왼쪽 문으로")
        elseif near == nb or (left and left <= 150) then
            local sh = LeelMapDungeonData and LeelMapDungeonData.short and LeelMapDungeonData.short[nb[6]]      -- 한 줄짜리가 있으면 그걸로 (긴 설명은 던전 창에)
            tx = (sh and (tb and sh[3] and Pick(sh[3], sh[4]) or Pick(sh[1], sh[2])) or Pick(nb[7], nb[8])) or ""
        end      -- 우두머리 설명은 가까이 갔을 때만
        di = near == nb and T("근처") or far and (T("약 %dm")):format(far) or ""
    end
    m.nm:SetText(nm); m.di:SetText(di)
    -- 한 줄에 다 안 들어가면 (긴 이름 · 영어) 거리는 아랫줄로
    local nw = m.nm:GetStringWidth() or 0
    local low = nw + (m.di:GetStringWidth() or 0) + cw + dw + 21 > W
    -- 이름이 아주 길면 견준 숫자도 시계 밑으로
    local under = df and nw + cw + dw + 12 > W
    m.dl:ClearAllPoints()
    if under then m.dl:SetPoint("TOPLEFT", card, "TOPLEFT", 0, -25) else m.dl:SetPoint("BOTTOMLEFT", card.clock, "BOTTOMRIGHT", 7, 2) end
    m.di:ClearAllPoints()
    if low then m.di:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, -25) else m.di:SetPoint("RIGHT", m.nm, "LEFT", -9, 0) end
    local y = (under or low and di ~= "") and -42 or -26
    m.tx:SetText(tx); m.tx:SetShown(tx ~= "")
    if tx ~= "" then
        -- 한 줄로 (조금 길면 왼쪽으로 더 나가요) · 아주 길 때만 띄어쓰기에서 줄을 바꿔요 (게임은 한글을 글자 중간에서 끊어서)
        m.tx:ClearAllPoints(); m.tx:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, y)
        if m.txFor ~= tx or m.txW ~= W then
            m.txFor, m.txW = tx, W; m.tx:SetWidth(0)
            m.txS = ns.WrapWords(m.tx, tx, W + 60)
        end
        m.tx:SetWidth(W + 60); m.tx:SetText(m.txS)
        y = y - math.max(14, m.tx:GetStringHeight() or 14) - 4
    end
    return y
end
function ns.DungeonMedals(key, run, bosses, rest, nextIdx, near, left, best, W)
    local m = card.md
    if not m then m = CreateFrame("Frame", nil, card); m:SetAllPoints(); m:EnableMouse(false); m.p, m.ln = {}, {}; card.md = m
        m.nm, m.di = OutFS(m, 17, YEL), OutFS(m, 13, { 0.47, 1, 0.78 }); m.l, m.r = OutFS(m, 12, { 0.8, 0.74, 0.74 }), OutFS(m, 12, { 0.8, 0.74, 0.74 })
        m.l:SetFont(NUM, 13, "OUTLINE"); m.r:SetFont(NUM, 13, "OUTLINE")
        m.tx = OutFS(m, 12, { 0.86, 0.82, 0.81 }); m.tx:SetJustifyH("RIGHT"); m.tx:SetWordWrap(true)
    end
    m:Show()
    -- 순서: 잡은 것(잡은 때 순) → 다음 → 남은 것
    local killed, later = {}, {}
    for _, i in ipairs(rest) do
        if StopDone(run, bosses[i]) then killed[#killed + 1] = i elseif i ~= nextIdx then later[#later + 1] = i end
    end
    table.sort(killed, function(a, b)
        local x, y = KillAt(run, bosses[a]) or 0, KillAt(run, bosses[b]) or 0
        if x ~= y then return x < y end
        return a < b
    end)
    local l, at = {}, nil
    for _, i in ipairs(killed) do l[#l + 1] = i end
    if nextIdx then l[#l + 1] = nextIdx; at = #l end
    for _, i in ipairs(later) do l[#l + 1] = i end
    -- 공물 런: 할 일 1 ~ 5 와 왕(마지막 번호)이 메달 · 지도에 있는 번호와 같아요
    local tb, step = ns.TribOn(key), nil
    if tb then
        l, at = {}, nil
        local kd = not nextIdx
        local now = ns.DungeonTribAt and ns.DungeonTribAt(key) or m.tat or 1          -- 자리를 놓쳤으면 마지막으로 안 할 일 그대로
        m.tat = now
        for i, st in ipairs(tb.steps) do
            l[i] = { no = i, done = kd or i < now, cur = not kd and i == now }
            if l[i].cur then at, step = i, st end
        end
        l[#l + 1] = { no = #tb.steps + 1, done = kd, cur = not kd and now > #tb.steps }
        if l[#l].cur then at = #l end
    else m.tat = nil end
    -- 일곱보다 많으면: 다음 우두머리 앞뒤로 일곱만 · 못 보인 수는 양 끝에 +N
    local MAX, from = 7, 1
    if #l > MAX then from = math.max(1, math.min(#l - MAX + 1, (at or #l) - 3)) end
    local to = math.min(#l, from + MAX - 1)
    local n, SM, BG, CY = to - from + 1, 28, 44, -50
    local lo, hi = from - 1, #l - to
    local x0, x1 = (at == from and BG or SM) / 2 + 2 + (lo > 0 and 20 or 0), W - (at == to and BG or SM) / 2 - 2 - (hi > 0 and 20 or 0)
    local gap = n > 1 and math.min(74, (x1 - x0) / (n - 1)) or 0
    x0 = x1 - gap * (n - 1)          -- 오른쪽에 붙여요 (지도와 같은 쪽)
    m.l:SetText(lo > 0 and "+" .. lo or ""); m.l:ClearAllPoints(); m.l:SetPoint("LEFT", card, "TOPLEFT", 0, CY)
    m.r:SetText(hi > 0 and "+" .. hi or ""); m.r:ClearAllPoints(); m.r:SetPoint("RIGHT", card, "TOPRIGHT", 0, CY)
    for k = 1, math.max(n, #m.p) do
        local d = m.p[k]
        if k > n then d:Hide(); if d.a then d.a:Hide(); d.b:Hide() end
        else
            if not d then
                d = CreateFrame("Frame", nil, m); m.p[k] = d; d:EnableMouse(false)
                local function C(sub) local t = d:CreateTexture(nil, "ARTWORK", nil, sub); t:SetTexture(MEDIA .. "circle", nil, nil, "TRILINEAR"); t:SetPoint("CENTER"); return t end
                d.o, d.rim, d.bg = C(0), C(1), C(2); d.o:SetVertexColor(0, 0, 0, 0.75)
                d.no = d:CreateFontString(nil, "OVERLAY"); d.no:SetPoint("CENTER", 0, 0)
                d.ck = d:CreateTexture(nil, "OVERLAY", nil, 2); d.ck:SetTexture("Interface\\RaidFrame\\ReadyCheck-Ready"); d.ck:SetSize(15, 15); d.ck:SetPoint("BOTTOMRIGHT", 5, -4)
                d.t = OutFS(d, 12, { 0.85, 0.71, 0.75 }); d.t:SetFont(NUM, 13, "OUTLINE"); d.t:SetPoint("TOP", d, "BOTTOM", 0, -2)
                d.a = m:CreateTexture(nil, "BACKGROUND", nil, 1); d.a:SetHeight(5); d.a:SetColorTexture(0, 0, 0, 0.75)
                d.b = m:CreateTexture(nil, "BACKGROUND", nil, 2); d.b:SetHeight(2.5)
            end
            local i = l[from + k - 1]
            local it = tb and i or nil
            local bs = not it and bosses[i] or nil
            local done, cur
            if it then done, cur = it.done, it.cur else done, cur = StopDone(run, bs), i == nextIdx end
            local z, x = cur and BG or SM, x0 + gap * (k - 1)
            d:SetSize(z, z); d:ClearAllPoints(); d:SetPoint("CENTER", card, "TOPLEFT", x, CY)
            d.o:SetSize(z + 3, z + 3); d.rim:SetSize(z, z); d.bg:SetSize(z - (cur and 6 or 5), z - (cur and 6 or 5))
            local rc = cur and YEL or done and { 0.55, 0.51, 0.52 } or ACC
            local bc = cur and { 0.42, 0.32, 0.06 } or done and { 0.28, 0.25, 0.26 } or { 0.35, 0.1, 0.19 }
            d.rim:SetVertexColor(rc[1], rc[2], rc[3], 1); d.bg:SetVertexColor(bc[1], bc[2], bc[3], 1)
            d.no:SetFont(NUM, cur and 25 or 16, "OUTLINE"); d.no:SetText(it and it.no or ns.WayNo(key, bosses, i))
            if done then d.no:SetTextColor(0.72, 0.68, 0.68) else d.no:SetTextColor(1, 1, 1) end
            d.ck:SetShown(done and true or false)
            -- 잡은 시간: 내 기록보다 빠르면 초록 · 느리면 빨강
            local ka = done and bs and KillAt(run, bs)
            local old = ka and best and best.kt and best.kt[bs[6]]
            d.t:SetText(ka and Clock(ka - run.t0) or "")
            if old and ka - run.t0 <= old then d.t:SetTextColor(0.47, 1, 0.66) elseif old then d.t:SetTextColor(1, 0.55, 0.5) else d.t:SetTextColor(0.85, 0.71, 0.75) end
            d:Show()
            -- 앞 메달과 잇는 줄: 지나온 곳 = 분홍 · 남은 곳 = 회색
            d.a:SetShown(k > 1); d.b:SetShown(k > 1)
            if k > 1 then
                for _, t in ipairs({ d.a, d.b }) do t:ClearAllPoints(); t:SetPoint("LEFT", card, "TOPLEFT", x - gap, CY); t:SetWidth(math.max(1, gap)) end
                if done or cur then d.b:SetColorTexture(ACC[1], ACC[2], ACC[3], 1) else d.b:SetColorTexture(0.45, 0.38, 0.4, 1) end
            end
            if cur then m.cx = x end
        end
    end
    -- 큰 메달 밑: 이름 · 남은 거리 (화면 끝에 걸리면 안쪽으로 밀어요)
    local nb = nextIdx and bosses[nextIdx]
    if nb then
        m.nm:SetText(step and Pick(step[3], step[4]) or Pick(nb[5], nb[6])); m.nm:SetTextColor(YEL[1], YEL[2], YEL[3])
        m.di:SetText(near == nb and T("근처") or left and (T("약 %dm")):format(left) or T("다음"))
    else m.nm:SetText(T("다 잡았어요")); m.nm:SetTextColor(0.62, 0.89, 0.75); m.di:SetText(""); m.cx = W end
    m.di:SetTextColor(0.47, 1, 0.78)
    local tx = ""
    if tb and nb then
        -- 할 일일 땐 살린 수 · 한 줄 설명
        local n, live = 0, 0
        for _, b in ipairs(bosses) do if b[6] ~= tb.last then n = n + 1; if not StopDone(run, b) then live = live + 1 end end end
        if step then
            m.di:SetText(T("살린 우두머리") .. "  " .. live .. " / " .. n)
            if live < n then m.di:SetTextColor(1, 0.6, 0.55) end
            tx = Pick(step[5], step[6]) or ""
        end
    end
    m.tx:SetText(tx); m.tx:SetShown(tx ~= "")
    local half = math.max(m.nm:GetStringWidth() or 0, m.di:GetStringWidth() or 0) / 2
    local cx = math.max(half, math.min(W - half, m.cx or W))
    m.nm:ClearAllPoints(); m.nm:SetPoint("TOP", card, "TOPLEFT", cx, -84)
    m.di:ClearAllPoints(); m.di:SetPoint("TOP", card, "TOPLEFT", cx, -104)
    if tx ~= "" then
        -- 설명은 이름 쪽에 붙여요: 큰 메달이 왼쪽이면 왼쪽 · 가운데면 가운데 · 오른쪽이면 오른쪽
        local side = cx < W * 0.36 and "LEFT" or cx > W * 0.64 and "RIGHT" or "CENTER"
        m.tx:SetWidth(W); m.tx:SetJustifyH(side); m.tx:ClearAllPoints(); m.tx:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, -124)
        return -128 - math.max(14, m.tx:GetStringHeight() or 14)
    end
    return -120
end
function ns.DungeonCardPaint()
    -- 지도 밑에 붙인 뒤 처음 한 번: 접어 둔 목록을 펴요 (다음 우두머리만 보이게 돼 있던 것)
    if DB().dcardV ~= 2 then DB().dcardV = 2; DB().dcardMin = nil end
    local pv = ns.DungeonPreview and ns.DungeonPreview() or nil
    local key = pv or (IsInInstance and IsInInstance()) and CurrentKey() or nil
    if not key or DB().dcard == false then if card then card:Hide() end return end
    local route = Data() and ns.RouteOf(key)
    local dg = Dungeon(key)
    if not (route and dg) then if card then card:Hide() end return end
    local bosses = Bosses(route)
    if #bosses == 0 then if card then card:Hide() end return end
    if not card then CardBuild() end
    local run = Run(key)
    run.t0 = run.t0 or time()
    -- 시계는 첫 전투부터 (run.go) · 그 전에는 0:00 에서 기다려요
    local wait = not pv and not run.go and not next(run.done)
    if wait then run.t0 = time() end
    run.t = time()   -- 던전 안에 있는 동안 「마지막으로 본 때」
    card.key = key
    local nextIdx = NextBoss(run, bosses)
    local near = (seen.key == key and seen.s and GetTime() - seen.t < 30) and seen.s or nil
    local rest = Rest(run, bosses)
    local doneN, last = 0, nil
    for _, i in ipairs(rest) do
        if StopDone(run, bosses[i]) then
            doneN = doneN + 1
            local at = KillAt(run, bosses[i]); if at and (not last or at > last) then last = at end
        end
    end
    local fin = doneN == #rest
    local all = (fin and last or time()) - run.t0
    -- 기록
    DB().best = DB().best or {}
    local bk = BestKey(key, bosses)
    local best = DB().best[bk]
    if fin and last and not run.hand and not pv and run.saved ~= bk then
        local kt, ok = {}, true
        for _, i in ipairs(rest) do local at = KillAt(run, bosses[i]); if at then kt[bosses[i][6]] = at - run.t0 else ok = false end end
        run.saved = bk
        run.old = best       -- 이번 판은 지난 기록과 견줘요
        if ok and all > 0 and (not best or all < best.all) then DB().best[bk] = { all = all, kt = kt, st = run.st } end
    end
    if run.saved == bk then best = run.old end
    if not fin and not pv then ns.DungeonStepTimes(key, run, all) end
    local open = card.open and not InCombatLockdown()
    local dock = not card.moving and ns.CardDock(card) or nil
    local no = dock and #dg.floors > 1 and ns.DungeonFloorNow and ns.DungeonFloorNow(key)
    local jump = dock and nextIdx and bosses[nextIdx][6] == "Immol'thar" and ns.DungeonUpper and ns.DungeonUpper(key)
    card.name:SetText(jump and T("안마당으로 뛰어내려서 왼쪽 문으로") or Pick(dg.ko, dg.en) .. (no and "  " .. (T("%d층")):format(no) or ""))
    if jump then card.name:SetTextColor(0.47, 1, 0.78) else card.name:SetTextColor(ACC[1], ACC[2], ACC[3]) end
    card.clock:SetText(Clock(all)); card.count:SetText(doneN .. " / " .. #rest)
    if fin then card.clock:SetTextColor(0.62, 0.89, 0.75) elseif wait then card.clock:SetTextColor(0.62, 0.57, 0.57) else card.clock:SetTextColor(1, 1, 1) end
    card.bg:SetShown(open); card.hd:EnableMouse(open)
    local W = dock and math.max(200, math.min(290, dock:GetWidth() - 14)) or 180
    card.bar0:SetWidth(W); card.bar:SetWidth(math.max(1, W * doneN / math.max(1, #rest)))
    if open then W = math.max(W, CARD_W) end
    -- 메달 줄이면: 이름은 왼쪽, 시계는 조금 작게 · 막대와 n / n 은 숨겨요 (펼치면 원래대로)
    local style = not open and ns.DungeonCardStyle() or "list"
    local medal, line = style == "medal", style == "line"
    if style ~= "list" then W = dock and W or 290 end
    if card.style ~= style then
        card.style = style
        card.name:ClearAllPoints(); card.name:SetPoint(medal and "TOPLEFT" or "TOPRIGHT", 0, medal and -4 or 0)
        card.clock:ClearAllPoints(); card.clock:SetPoint(line and "TOPLEFT" or "TOPRIGHT", 0, style == "list" and -17 or 0); card.clock:SetFont(line and NUM or FontOf(), line and 24 or style == "list" and 26 or 20, "OUTLINE")
        card.name:SetShown(not line)
    end
    local lst = style == "list"
    card.count:SetShown(lst); card.bar0:SetShown(lst); card.bar:SetShown(lst)
    local by = DB().pickBy and DB().pickBy[key] or (SkipSet(key) and "own" or D.ways and D.ways[key] and D.ways[key].first or "all")
    local tb = ns.TribOn(key)
    local defs, cx = PresetOf(key), 0
    for i = #card.chips, 1, -1 do
        local b, d = card.chips[i], defs[i]
        b:SetShown((open and d) and true or false)
        if d then
            b.on = by == d[1]
            b.fs:SetText(T(d[2]))
            if b.on then b.fs:SetTextColor(YEL[1], YEL[2], YEL[3]) elseif not (b:IsShown() and b:IsMouseOver()) then b.fs:SetTextColor(0.72, 0.67, 0.67) end
            local w = (b.fs:GetStringWidth() or 40) + 12
            b:SetWidth(w); b:ClearAllPoints(); b:SetPoint("TOPRIGHT", 6 - cx, -58); cx = cx + w
        end
    end
    -- 보일 줄: 펼치면 전부 · 평소엔 방금 잡은 하나 + 앞으로 넷 (일곱 이하면 전부)
    local show, hidden = {}, 0
    if open then for i = 1, #bosses do show[i] = i end
    elseif DB().dcardMin then if nextIdx then show[1] = nextIdx end
    elseif #rest <= 7 then show = rest
    else
        local lastAt, li
        for _, i in ipairs(rest) do local at = StopDone(run, bosses[i]) and (KillAt(run, bosses[i]) or 0); if at and (not lastAt or at >= lastAt) then lastAt, li = at, i end end
        if li then show[1] = li end
        if nextIdx then show[#show + 1] = nextIdx end
        local n = 0
        for _, i in ipairs(rest) do
            if i ~= nextIdx and not StopDone(run, bosses[i]) then
                if n < 3 then show[#show + 1] = i; n = n + 1 else hidden = hidden + 1 end
            end
        end
    end
    local left = ns.DungeonLeft and ns.DungeonLeft(key)
    local y = open and -90 or -62
    if medal then show, hidden = {}, 0; y = ns.DungeonMedals(key, run, bosses, rest, nextIdx, near, left, best, W) else ns.DungeonMedalHide() end
    if line then show, hidden = {}, 0; y = ns.DungeonLineRow(key, run, bosses, nextIdx, near, left, W, jump, ns.DungeonPace(key, run, bosses, rest, nextIdx, best, all, fin)) elseif card.lr then card.lr:Hide() end
    for k = 1, math.max(#show, #card.rows) do
        local r = show[k] and CardRow(k) or card.rows[k]
        if not show[k] then r:Hide(); r.bs = nil
        else
            local i = show[k]
            local bs = bosses[i]
            local done, cur, off = StopDone(run, bs), i == nextIdx, Skipped(key, bs)
            local h = cur and 27 or 24
            r.bs = bs
            r:EnableMouse(open)
            r:ClearAllPoints(); r:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, y); r:SetSize(W, h); y = y - h
            local at = done and KillAt(run, bs)
            local info, ic = "", ACC
            if at then info = Clock(at - run.t0)
            elseif cur then
                ic = { 0.47, 1, 0.78 }
                info = near == bs and T("근처") or (left and (T("약 %dm")):format(left)) or T("다음")
            elseif near == bs and not done then info, ic = T("근처"), YEL
            elseif open and off then info, ic = tb and T("살리기") or T("건너뛰기"), tb and { 0.43, 0.88, 0.75 } or { 0.55, 0.51, 0.51 } end
            local c = cur and YEL or (done or off) and { 0.6, 0.56, 0.56 } or { 0.95, 0.92, 0.91 }
            r.name:SetFont(FontOf(), cur and 18 or 14, "OUTLINE"); r.name:SetText(Pick(bs[5], bs[6])); r.name:SetTextColor(c[1], c[2], c[3])
            r.info:SetText(info); r.info:SetTextColor(ic[1], ic[2], ic[3]); r.delta:SetText("")
            r.name:ClearAllPoints(); r.info:ClearAllPoints(); r.delta:ClearAllPoints()
            r.name:SetPoint("RIGHT", 0, 0); r.info:SetPoint("RIGHT", r.name, "LEFT", -9, 0)
            r.nc, r.it, r.ic = c, info, ic
            r.act = open and not done and (tb and (off and T("잡기") or T("살리기")) or off and T("넣기") or T("빼기")) or nil
            local b = open and at and best and best.kt and best.kt[bs[6]]
            if b then
                local df = math.floor(at - run.t0 - b)
                r.delta:SetText((df <= 0 and "-" or "+") .. Clock(math.abs(df)))
                if df <= 0 then r.delta:SetTextColor(0.47, 1, 0.78) else r.delta:SetTextColor(1, 0.51, 0.51) end
                r.delta:SetPoint("RIGHT", r.info, "LEFT", -8, 0)
            end
            r.Hov(open and r.hov or nil)
            r:Show()
        end
    end
    card.more:ClearAllPoints()
    if hidden > 0 then card.more:SetText((T("+ %d명 더")):format(hidden)); card.more:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, y - 4); card.more:Show(); y = y - 22
    else card.more:Hide() end
    -- 공물 런: 살린 우두머리 수 · 할 일 (지금 할 일 = 노랑 · 지난 일 = 회색)
    card.trib = card.trib or {}
    local tl = {}
    if tb and lst and not (DB().dcardMin and not open) then
        local n, live = 0, 0
        for _, b in ipairs(bosses) do if b[6] ~= tb.last then n = n + 1; if not StopDone(run, b) then live = live + 1 end end end
        tl[1] = { T("살린 우두머리") .. "  " .. live .. " / " .. n, live == n and { 0.43, 0.88, 0.75 } or { 1, 0.6, 0.55 }, 14 }
        local at = ns.DungeonTribAt and ns.DungeonTribAt(key)
        for i, s in ipairs(tb.steps) do
            local c = fin and { 0.6, 0.56, 0.56 } or at and i < at and { 0.6, 0.56, 0.56 } or at == i and YEL or { 0.95, 0.92, 0.91 }
            tl[#tl + 1] = { i .. "  " .. Pick(s[3], s[4]), c, 14 }
        end
        y = y - 8
    end
    for i = 1, math.max(#tl, #card.trib) do
        local fs = card.trib[i]
        if not fs then fs = OutFS(card, 14, { 1, 1, 1 }); card.trib[i] = fs end
        if tl[i] then
            fs:SetText(tl[i][1]); fs:SetTextColor(tl[i][2][1], tl[i][2][2], tl[i][2][3])
            fs:ClearAllPoints(); fs:SetPoint("TOPRIGHT", card, "TOPRIGHT", 0, y); fs:Show(); y = y - 20
        else fs:Hide() end
    end
    card:SetWidth(open and W or math.max(200, W))
    card:SetHeight(-y)
    -- 큰 지도를 띄운 동안: 카드가 층 이름을 가려서 잠깐 숨기고, 시간만 큰 지도 제목 옆에 적어요
    local big = ns.DungeonBigTime and ns.DungeonBigTime(Clock(all))
    card:SetShown(not big or card.open or card.moving or false)
    DodgeCard()
end
C_Timer.NewTicker(1, function() local ok = pcall(ns.DungeonCardPaint); if not ok and card then card:Hide() end end)

-- 처치 알림 (위 가운데, 8초): 「X 처치 · 시간 · n / 7」 · 「다음 · Y」 · 메모 한 줄 · 잡은 곳 → 다음 우두머리 길 그림
--   + 이름판이 보이면 「근처 · 이름」 작은 알림 (4초)
local toast, near
-- 글자만 크게 (판 없이): 가운데 금빛 선이 양쪽으로 펴지고 → 위에 처치 · 아래에 다음 우두머리 이름이 떠요
local function Ease(t) t = math.max(0, math.min(1, t)); return 1 - (1 - t) ^ 3 end
local function LineBuild(f, half, h)
    f.half, f.ln = half, {}
    for i = 1, 2 do
        local g = f:CreateTexture(nil, "ARTWORK", nil, 0); g:SetTexture(MEDIA .. "glowline"); g:SetHeight(h * 7); g:SetBlendMode("ADD")
        local c = f:CreateTexture(nil, "ARTWORK", nil, 1); c:SetTexture("Interface\\Buttons\\WHITE8X8"); c:SetHeight(h)
        for _, t in ipairs({ g, c }) do
            t:SetPoint(i == 1 and "RIGHT" or "LEFT", f.mid, "CENTER", 0, 0); t:SetWidth(1)
            local a = t == g and 0.35 or 1
            -- 가운데는 진하고 끝으로 갈수록 옅어져요
            local ok = CreateColor and t.SetGradient and pcall(t.SetGradient, t, "HORIZONTAL",
                CreateColor(YEL[1], YEL[2], YEL[3], i == 1 and 0 or a), CreateColor(YEL[1], YEL[2], YEL[3], i == 1 and a or 0))
            if not ok then t:SetVertexColor(YEL[1], YEL[2], YEL[3], a * 0.6) end
            f.ln[#f.ln + 1] = t
        end
    end
end
local function LineWide(f, k) for _, t in ipairs(f.ln) do t:SetWidth(math.max(1, f.half * k)) end end
-- 밝은 곳에서도 읽히게 글자 뒤에 옅은 그늘
local function Shade(f, w, h, a)
    local t = f:CreateTexture(nil, "BACKGROUND"); t:SetTexture(MEDIA .. "glow_soft"); t:SetVertexColor(0, 0, 0, a)
    t:SetPoint("CENTER", f, "CENTER", 0, 0); t:SetSize(w, h); return t
end
local TOAST_SEC = 6.5
local function ToastBuild()
    toast = CreateFrame("Button", "LeelMap_DungeonToast", UIParent)
    toast:SetSize(320, 96); toast:SetFrameStrata("HIGH"); toast:SetClampedToScreen(true); toast:SetMovable(true)
    local pos = DB().dtoastPos
    if pos then toast:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else toast:SetPoint("TOP", UIParent, "TOP", 0, -110) end
    toast:RegisterForDrag("LeftButton"); toast:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    toast:SetScript("OnDragStart", toast.StartMoving)
    toast:SetScript("OnDragStop", function(self)
        self:StopMovingOrSizing()
        local p, _, _, x, y = self:GetPoint()
        DB().dtoastPos = { p, x, y }
    end)
    toast:SetScript("OnClick", function(self, btn)
        self:Hide()
        if btn == "LeftButton" and not InCombatLockdown() and ToggleWorldMap then ToggleWorldMap() end
    end)
    toast.sh = Shade(toast, 560, 190, 0.55)
    toast.mid = CreateFrame("Frame", nil, toast); toast.mid:SetSize(2, 2); toast.mid:SetPoint("TOP", 0, -23)
    LineBuild(toast, 230, 2)
    toast.k = MakeFS(toast, 13, ACC); toast.k:SetPoint("BOTTOM", toast.mid, "CENTER", 0, 8)
    toast.nb = MakeFS(toast, 30, YEL); toast.nb:SetShadowOffset(2, -2)
    toast.lb = MakeFS(toast, 14, { 0.87, 0.82, 0.78 }); toast.lb:SetPoint("RIGHT", toast.nb, "LEFT", -9, -2)
    toast.dots = {}
    toast:SetScript("OnUpdate", function(self, el)
        self.age = (self.age or 0) + el
        local a, left = self.age, TOAST_SEC - self.age
        if left <= 0 then self:Hide(); return end
        self:SetAlpha(math.min(1, left / 0.7))
        LineWide(self, math.min(Ease(a / 0.45), Ease(left / 0.7)))
        self.sh:SetAlpha(Ease(a / 0.4))
        self.k:SetAlpha(Ease((a - 0.12) / 0.35))
        local e = Ease((a - 0.28) / 0.4)
        self.nb:SetAlpha(e); self.lb:SetAlpha(e)
        self.nb:ClearAllPoints(); self.nb:SetPoint("TOP", self.mid, "CENTER", self.off or 0, -9 + (1 - e) * 12)
        for i, d in ipairs(self.dots) do
            if d:IsShown() then
                local x = Ease((a - 0.5 - i * 0.05) / 0.25)
                if d.now then x = x * (0.7 + 0.3 * math.sin(a * 5)) end      -- 다음 차례는 숨 쉬듯
                d:SetAlpha(x)
            end
        end
    end)
end
-- 진행 점: 분홍 = 잡음 · 금색 = 다음 · 옅은 흰색 = 남음
local function ToastDots(run, bosses, nb)
    for _, d in ipairs(toast.dots) do d:Hide() end
    local n = #bosses
    for i, bs in ipairs(bosses) do
        local d = toast.dots[i]
        if not d then d = toast:CreateTexture(nil, "OVERLAY"); d:SetTexture(MEDIA .. "circle"); toast.dots[i] = d end
        local done = StopDone(run, bs)
        d.now = bs == nb
        d:SetSize(d.now and 10 or 7, d.now and 10 or 7)
        if d.now then d:SetVertexColor(YEL[1], YEL[2], YEL[3], 1)
        elseif done then d:SetVertexColor(ACC[1], ACC[2], ACC[3], 1)
        else d:SetVertexColor(1, 1, 1, 0.28) end
        d:ClearAllPoints(); d:SetPoint("CENTER", toast.mid, "CENTER", (i - (n + 1) / 2) * 15, -57); d:Show()
    end
end
function ns.DungeonKillToast(key, encID, test)
    if DB().dtoast == false and not test then return end
    local route = Data() and ns.RouteOf(key)
    if not route then return end
    local bosses = Bosses(route)
    local run = Run(key)
    local kb, ki
    for i, bs in ipairs(bosses) do
        if bs[9] then for _, e in ipairs(bs[9]) do if e == encID then kb, ki = bs, i end end end
    end
    if not kb then return end   -- 곁 우두머리 (가즈릴라 등) 는 알림 없이
    if not toast then ToastBuild() end
    local fake
    if test and not StopDone(run, kb) then fake = kb[9][1]; run.done[fake] = true; run.lastEnc0 = run.lastEnc; run.lastEnc = fake end
    local at = KillAt(run, kb)
    local tm = (at and run.t0) and (" · " .. Clock(at - run.t0)) or ""
    toast.k:SetText(Pick(kb[5], kb[6]) .. " " .. T("처치") .. tm)
    local ni = NextBoss(run, bosses)
    local nb = ni and bosses[ni]
    if nb then
        toast.lb:SetText(T("다음")); toast.lb:Show()
        toast.nb:SetText(Pick(nb[5], nb[6])); toast.nb:SetTextColor(YEL[1], YEL[2], YEL[3])
        toast.off = ((toast.lb:GetStringWidth() or 0) + 9) / 2      -- 「다음」 까지 합쳐서 가운데
    else
        toast.lb:Hide(); toast.off = 0
        toast.nb:SetText(T("다 잡았어요")); toast.nb:SetTextColor(0.62, 0.89, 0.75)
    end
    ToastDots(run, bosses, nb)
    local w = (toast.nb:GetStringWidth() or 200) + (toast.off or 0) * 2
    toast:SetSize(math.max(200, w + 30), 96); toast.sh:SetWidth(math.max(420, w * 1.7))
    if fake then run.done[fake] = nil; run.lastEnc = run.lastEnc0; run.lastEnc0 = nil end
    toast.age = 0
    toast:SetAlpha(0); toast:Show()
    if near then near:Hide() end
end
local nearLast = {}
function ns.DungeonNearToast(key, st, test)
    if not test then
        if DB().dtoast == false or not st or st[1] == "rare" then return end
        if not (IsInInstance and IsInInstance()) then return end
        if StopDone(Run(key), st) then return end
        if toast and toast:IsShown() then return end
        if nearLast[st] and GetTime() - nearLast[st] < 90 then return end
        nearLast[st] = GetTime()
    end
    if not near then
        -- 처치 알림과 같은 모양으로 조금 작게
        near = CreateFrame("Frame", "LeelMap_DungeonNear", UIParent)
        near:SetSize(200, 40); near:SetFrameStrata("HIGH")
        near:SetPoint("TOP", UIParent, "TOP", 0, -240)
        near.sh = Shade(near, 360, 100, 0.5)
        near.mid = CreateFrame("Frame", nil, near); near.mid:SetSize(2, 2); near.mid:SetPoint("BOTTOM", 0, 4)
        LineBuild(near, 130, 1)
        near.fs = MakeFS(near, 21, YEL); near.lb = MakeFS(near, 12, { 0.87, 0.82, 0.78 })
        near.lb:SetPoint("RIGHT", near.fs, "LEFT", -7, -1)
        near:SetScript("OnUpdate", function(self, el)
            self.age = (self.age or 0) + el
            local left = 4 - self.age
            if left <= 0 then self:Hide(); return end
            self:SetAlpha(math.min(1, left / 0.6))
            local e = Ease(self.age / 0.35)
            LineWide(self, math.min(e, Ease(left / 0.6))); self.sh:SetAlpha(e); self.fs:SetAlpha(e); self.lb:SetAlpha(e)
            self.fs:ClearAllPoints(); self.fs:SetPoint("BOTTOM", self.mid, "CENTER", self.off or 0, 7 - (1 - e) * 8)
        end)
    end
    near.lb:SetText(T("근처")); near.fs:SetText(Pick(st[5], st[6]))
    near.off = ((near.lb:GetStringWidth() or 0) + 7) / 2
    near.sh:SetWidth(math.max(300, (near.fs:GetStringWidth() or 150) * 1.9))
    near.age = 0; near:SetAlpha(0); near:Show()
end

SLASH_LEELDPOS1 = "/르엘던전위치"
SLASH_LEELDPOS2 = "/leeldpos"
SlashCmdList.LEELDPOS = function(msg)
    if not LOC then return end
    msg = (msg or ""):lower()
    if msg == "카드" or msg == "card" then
        if DB().dcard == false then DB().dcard = nil else DB().dcard = false end
        print("|cfff2b3c2[르엘 지도]|r " .. (DB().dcard == false and T("던전 진행 카드: 꺼짐") or T("던전 진행 카드: 켜짐")))
        if ns.DungeonCardPaint then ns.DungeonCardPaint() end
    elseif msg == "따로" or msg == "free" then
        DB().dcardFree = not DB().dcardFree or nil
        print("|cfff2b3c2[르엘 지도]|r " .. (DB().dcardFree and T("진행 카드: 지도와 따로") or T("진행 카드: 지도 밑에 붙임")))
        if ns.DungeonCardPaint then ns.DungeonCardPaint() end
        if ns.DungeonOverRefresh then ns.DungeonOverRefresh() end
    elseif msg == "새판" or msg == "new" then
        DB().drun = nil
        local key = CurrentKey()
        if key then Run(key) end
        print("|cfff2b3c2[르엘 지도]|r " .. T("던전 기록을 새로 시작했어요 (잡은 우두머리 · 시간)"))
        if ns.DungeonCardPaint then ns.DungeonCardPaint() end
        if V and V:IsShown() then Paint() end
    elseif msg == "알림" or msg == "toast" then
        if DB().dtoast == false then DB().dtoast = nil else DB().dtoast = false end
        print("|cfff2b3c2[르엘 지도]|r " .. (DB().dtoast == false and T("처치 알림: 꺼짐") or T("처치 알림: 켜짐")))
    elseif msg == "알림시험" or msg == "toasttest" then
        local key = CurrentKey() or "zulfarrak"
        local route = Data() and ns.RouteOf(key)
        local b = route and Bosses(route)
        if b and b[1] and b[1][9] then ns.DungeonKillToast(key, b[1][9][1], true) end
        -- 이어서 「근처」 알림도 보여 줘요
        if b and b[2] then C_Timer.After(TOAST_SEC + 0.3, function() ns.DungeonNearToast(key, b[2], true) end) end
    elseif msg == "메달" or msg == "medal" or msg == "목록" or msg == "list" or msg == "줄" or msg == "line" then
        DB().dcardStyle = (msg == "메달" or msg == "medal") and "medal" or (msg == "목록" or msg == "list") and "list" or nil
        local v = ns.DungeonCardStyle()
        print("|cfff2b3c2[르엘 지도]|r " .. (v == "medal" and T("진행 카드: 메달 줄") or v == "list" and T("진행 카드: 목록 (쐐기판)") or T("진행 카드: 한 줄")))
        ns.DungeonCardPaint()
    elseif msg == "막대" or msg == "bar" then
        DB().dhud = not (DB().dhud == true)
        print("|cfff2b3c2[르엘 지도]|r " .. (DB().dhud ~= true and T("던전 위 작은 칸: 꺼짐") or T("던전 위 작은 칸: 켜짐")))
        HudPaint()
    elseif msg == "끄기" or msg == "off" then LeelMapDB = LeelMapDB or {}; LeelMapDB.dpos = false; print("|cfff2b3c2[르엘 지도]|r " .. T("던전 내 위치: 꺼짐"))
    elseif msg == "켜기" or msg == "on" then LeelMapDB = LeelMapDB or {}; LeelMapDB.dpos = nil; LOC.Reset(); print("|cfff2b3c2[르엘 지도]|r " .. T("던전 내 위치: 켜짐"))
    else
        local u = (upf == nil and "아직") or (upf == false and "못 만듦") or ((upf:IsShown() and "보임" or "숨김") .. " · 층 " .. tostring(upfFloor) .. " · 지도 " .. tostring(cur.key) .. "/" .. tostring(CurrentKey()))
        print("|cfff2b3c2[르엘 지도]|r " .. T("던전 내 위치") .. ": " .. LOC.Describe() .. " · 게임 화살표: " .. u)
    end
end

-- 던전 밖에서 던전 지도를 볼 때: 게임 지도가 던전 층으로 바뀌었거나 OpenMap 이 던전 지도를 띄우면 → 그 던전 경로
local function Trim(t) return (t:gsub("^%s+", ""):gsub("%s+$", "")) end
local function NameKey(nm)
    if type(nm) ~= "string" or nm == "" or not Data() then return end
    if issecretvalue and issecretvalue(nm) then return end
    nm = Trim(nm:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
    for _, d in ipairs(D.dungeons) do if d.ko == nm or d.en == nm then return d.key end end
    -- OpenMap 카드: "검은바위 첨탑 (Lower Blackrock Spire)" · 길면 끝이 "..." 로 잘려요
    local ko, en = nm:match("^(.-)%s*%((.*)$")
    if en then
        en = Trim(en:gsub("%)%s*$", ""):gsub("%.%.%.$", ""):gsub("…$", "")):lower()
        if #en >= 4 then
            for _, d in ipairs(D.dungeons) do
                local de = d.en:lower()
                if de == en or de:sub(1, #en) == en then return d.key end
            end
            -- 영어 이름 앞의 "The " 같은 차이: 포함으로 한 번 더
            for _, d in ipairs(D.dungeons) do if d.en:lower():find(en, 1, true) then return d.key end end
        end
        ko = Trim(ko)
        for _, d in ipairs(D.dungeons) do if d.ko == ko then return d.key end end
        -- 한국어 이름이 앞부분만 같을 때 (검은바위 첨탑 → 하층 · 상층): 하나뿐이면 그것
        local hit
        for _, d in ipairs(D.dungeons) do
            if d.ko:sub(1, #ko) == ko then if hit then hit = nil; break end hit = d.key end
        end
        return hit
    end
end
local function FloorKey(mid)
    if not mid or not Data() then return end
    for _, d in ipairs(D.dungeons) do if InList(d.floors, mid) then return d.key, mid end end
end
-- OpenMap 이 필드에서 던전 입구를 눌렀을 때 띄우는 작은 카드 ("통곡의 동굴  15-24") 찾기
local omCard
local function FindCard()
    if omCard then return omCard end
    for _, c in ipairs({ WorldMapFrame:GetChildren() }) do
        if type(c) == "table" and c.title and c.close and c.back and c.title.GetText then omCard = c; return c end
    end
end
local function TextKey(t)
    if type(t) ~= "string" or (issecretvalue and issecretvalue(t)) then return end
    t = t:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    for part in (t .. ","):gmatch("([^,]+),") do
        local nm = part:gsub("%s+%d+%s*%-%s*%d+%s*$", "")
        local k = NameKey(nm)
        if k then return k end
    end
end
-- 지도 위에 떠 있는 작은 이름표 (OpenMap 입구 카드 · 다른 애드온 알림) 글자에서 던전 이름 찾기
local function ScanKey(f, depth)
    for _, r in ipairs({ f:GetRegions() }) do
        if r.GetText and r:IsVisible() then
            local k = TextKey(r:GetText())
            if k then return k end
        end
    end
    if depth > 0 then
        for _, c in ipairs({ f:GetChildren() }) do
            if c ~= V and c:IsVisible() and c ~= WorldMapFrame.ScrollContainer then
                local k = ScanKey(c, depth - 1)
                if k then return k end
            end
        end
    end
end
local scanT, scanKey = 0, nil
local function CardKey()
    local c = FindCard()
    if c and c:IsVisible() and c.title and c.title:IsVisible() then
        local k = TextKey(c.title:GetText())
        if k then return k end
    end
    if GetTime() - scanT < 1 then return scanKey end
    scanT, scanKey = GetTime(), nil
    for _, ch in ipairs({ WorldMapFrame:GetChildren() }) do
        if ch ~= V and ch:IsVisible() and ch ~= WorldMapFrame.ScrollContainer then
            local k = ScanKey(ch, 2)
            if k then scanKey = k; return k end
        end
    end
    -- 지도 위에 붙은 입구 카드 (지도 그림 안쪽): "스트라솔름  58-60" 처럼 레벨 범위가 붙은 글자만
    local sc = WorldMapFrame.ScrollContainer
    local child = sc and sc.Child
    if child then
        for _, ch in ipairs({ child:GetChildren() }) do
            if ch:IsVisible() then
                for _, r in ipairs({ ch:GetRegions() }) do
                    if r.GetText and r:IsVisible() then
                        local t = r:GetText()
                        if type(t) == "string" and not (issecretvalue and issecretvalue(t)) and t:find("%d+%s*%-%s*%d+%s*$") and t:find("%S%s+%d") then
                            local k = TextKey(t)
                            if k then scanKey = k; return k end
                        end
                    end
                end
            end
        end
    end
end
local watch = CreateFrame("Frame")
local wt = 0
watch:SetScript("OnUpdate", function(_, el)
    wt = wt + el
    if wt < 0.3 then return end
    wt = 0
    if not WorldMapFrame or not WorldMapFrame:IsShown() or CurrentKey() or previewKey then return end
    if DB().droute == false then return end
    local key, floor
    local omv = _G.OpenMapDungeonView
    if omv and omv:IsVisible() and omv.where and omv.where.GetText then key = NameKey(omv.where:GetText()) end
    if not key then key, floor = FloorKey(WorldMapFrame:GetMapID()) end
    if not key then key = CardKey() end
    if key and Solid(key) then key, floor = nil, nil end
    if key ~= seenKey then
        seenKey = key
        if key and ns.RouteOf(key) then
            hiddenByUser = false
            if not V then Build() end
            cur.key, cur.floor = key, floor or Dungeon(key).floors[1]
            openMapID = nil
            V:Show(); Fit(); Paint()
        elseif V and V:IsShown() then
            V:Hide()
        end
    elseif key and floor and V and V:IsShown() and cur.floor ~= floor then
        cur.floor = floor; Paint()
    end
end)

local ev = CreateFrame("Frame")
ev:RegisterEvent("PLAYER_LOGIN")
-- 던전 밖에 유령으로 있으면: 어느 판에서 죽었는지 적어 둬요
function ns.GhostMark()
    if IsInInstance() then return end
    local r = DB().drun
    local ok, dead = pcall(UnitIsDeadOrGhost, "player")
    if ok and dead == true and r and not r.stale and time() - (r.t or 0) < 30 * 60 then DB().ghost = { key = r.key, t = time() } end
end
C_Timer.NewTicker(3, function() OutsideMark(); ns.GhostMark() end)
ev:RegisterEvent("ENCOUNTER_END")
ev:RegisterEvent("BOSS_KILL")
ev:RegisterEvent("PLAYER_REGEN_DISABLED"); ev:RegisterEvent("ENCOUNTER_START")          -- 첫 전투 = 시계 시작
ev:RegisterEvent("PLAYER_ENTERING_WORLD")
ev:RegisterEvent("ZONE_CHANGED_INDOORS")
ev:RegisterEvent("ZONE_CHANGED")
ev:RegisterEvent("GROUP_LEFT")
ev:RegisterEvent("CHAT_MSG_SYSTEM")
-- "○○ 인스턴스가 초기화되었습니다" 글을 찾는 틀 (게임 문구에서 만들어요)
local resetPat
do
    local t = _G.INSTANCE_RESET_SUCCESS
    if type(t) == "string" then resetPat = "^" .. t:gsub("([%(%)%.%+%-%*%?%[%]%^%$])", "%%%1"):gsub("%%%%s", ".+") .. "$" end
end
function ns.DungeonKilled(key, id, away)
    local run = Run(key)
    if away and not run.done[id] then
        run.done[id] = true; run.t = time(); run.kt = run.kt or {}; run.kt[id] = time()
        if V and V:IsShown() then Paint() end
        if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end
        return
    elseif away then return end
    run.done[id] = true; run.t = time()
    run.lastEnc, run.lastT = id, time()   -- 「지금 여기쯤」: 마지막으로 잡은 우두머리 자리에서 다음으로
    run.kt = run.kt or {}; if not run.kt[id] then run.kt[id] = time() end
    if V and V:IsShown() then Paint() end
    if ns.DungeonKillToast then pcall(ns.DungeonKillToast, key, id) end
    if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end
end
ev:SetScript("OnEvent", function(_, e, a1, _, _, _, a5)
    if e == "PLAYER_REGEN_DISABLED" or e == "ENCOUNTER_START" then
        local key = IsInInstance() and CurrentKey()
        local r = key and Run(key)
        if r and not r.go then
            r.go = true
            if not next(r.done) then r.t0 = time(); if ns.DungeonCardPaint then pcall(ns.DungeonCardPaint) end end
        end
        return
    end
    ckT = 0   -- 지역이 바뀌면 지금 던전을 다시 찾아요
    if e == "PLAYER_ENTERING_WORLD" or e == "ZONE_CHANGED" or e == "ZONE_CHANGED_INDOORS" then
        if not IsInInstance() then DB().wingPick = nil; DB().enterT = nil; OutsideMark(); ns.GhostMark()
        elseif e == "PLAYER_ENTERING_WORLD" and not DB().enterT then
            DB().enterT = time()
            -- 죽어서 나갔다 돌아온 거면: 하던 날개 그대로 (정비용에서 죽고 왔는데 정문으로 알던 일 · 2026-12-31)
            local g, inst = DB().ghost, select(8, GetInstanceInfo())
            DB().ghost = nil
            if g and time() - (g.t or 0) < 30 * 60 and not (issecretvalue and issecretvalue(inst)) then
                for _, d in ipairs(Data() and D.dungeons or {}) do if d.key == g.key and d.inst == inst and not DB().wingPick then DB().wingPick = { key = g.key, inst = inst } end end
            end
        end
    end
    if e == "PLAYER_LOGIN" then
        if ns.ApplyOpenMapDungeons then ns.ApplyOpenMapDungeons() end
        if WorldMapFrame then
            WorldMapFrame:HookScript("OnShow", function() ckT = 0; C_Timer.After(0, function() Update(true) end) end)
            WorldMapFrame:HookScript("OnHide", function() previewKey = nil; seenKey = nil; cur.star, cur.starKey = nil, nil; if V then V:Hide() end end)
            -- 다른 지역으로 넘겨 보면 경로 지도는 비켜요 (다시 열면 또 떠요)
            hooksecurefunc(WorldMapFrame, "OnMapChanged", function()
                if not (V and V:IsShown() and openMapID and WorldMapFrame:GetMapID() ~= openMapID) then return end
                -- 연 직후(1.5초 안) 다른 애드온(던전 도감 등)이 지도를 바꾼 거면: 비키지 말고 경로 지도를 지켜요
                if openT and GetTime() - openT < 1.5 then openMapID = WorldMapFrame:GetMapID(); return end
                V:Hide(); hiddenByUser = true
            end)
        end
    elseif e == "ENCOUNTER_END" or e == "BOSS_KILL" then
        local id = a1
        local ok = (e == "BOSS_KILL") or (a5 == 1)
        if not ok or not id or (issecretvalue and issecretvalue(id)) then return end
        local key = CurrentKey()
        if key then ns.DungeonKilled(key, id, ns.DungeonWasThere and not ns.DungeonWasThere()) end
    elseif e == "GROUP_LEFT" then
        -- 파티를 떠나면 그 판은 끝: 다음에 들어가면 새 판 (같은 던전이어도)
        if DB().drun then DB().drun.stale = true end
        DB().runOld, DB().ghost = nil, nil
    elseif e == "CHAT_MSG_SYSTEM" then
        if resetPat and type(a1) == "string" and not (issecretvalue and issecretvalue(a1)) and a1:find(resetPat) then
            DB().drun, DB().runOld, DB().ghost = nil, nil, nil
            if V and V:IsShown() then Paint() end
        end
    elseif e == "PLAYER_ENTERING_WORLD" then
        -- 다른 던전에 들어가거나 · 파티를 떠났다 오거나 · 오래 지나면 새 판
        local key = CurrentKey()
        if key then
            local r = DB().drun
            -- 던전 밖에 30분 넘게 있었으면 새 판 (던전 안에 있는 동안은 진행 카드가 1초마다 r.t 를 새로 적어요)
            if r and (r.stale or (time() - (r.t or 0)) > 30 * 60) then DB().drun = nil end          -- 다른 던전이면 Run 이 옆에 치워 둬요
            local rr = Run(key)
            -- 아직 싸우지 않았으면 시계는 멈춰 있어요 (첫 전투부터)
            if not next(rr.done) and not rr.go then rr.t0 = time() end
            rr.t = time(); rr.t0 = rr.t0 or time(); rr.kt = rr.kt or {}
        end
    else
        if V and V:IsShown() then Paint() end
    end
end)

-- OpenMap 던전 지도 끄기 (르엘 경로 지도만 쓰기) · 허브 > 지도 에서 다시 켤 수 있어요
--   OpenMap 의 설정 "Dungeon maps" (OpenMapDB.worldmap.dungeonMaps) 를 그대로 바꿔요
function ns.ApplyOpenMapDungeons()
    local om = _G.OpenMapDB and _G.OpenMapDB.worldmap
    if not om then return end
    local off = DB().omDungeonOff ~= false
    if off then om.dungeonMaps = false
    elseif DB().omDungeonTouched then om.dungeonMaps = true end
    DB().omDungeonTouched = true
    -- 지금 떠 있는 OpenMap 던전 지도도 닫아요
    if off and _G.OpenMapDungeonView and _G.OpenMapDungeonView:IsShown() then pcall(_G.OpenMapDungeonView.Hide, _G.OpenMapDungeonView) end
end
_G.LeelMap_ApplyOpenMapDungeons = ns.ApplyOpenMapDungeons

-- 허브 미리 보기 · 슬래시: /lmap 던전 (던전 밖에서도 아무 던전이나)
function ns.DungeonPreview(key, star)
    if not Data() then return end
    key = key or "deadmines"
    if not Dungeon(key) then return end
    if Solid(key) then ns.DungeonSolidOpen(key) return end
    previewKey = key
    if not WorldMapFrame:IsShown() then ToggleWorldMap() end
    if not V then Build() end
    cur.key, cur.floor = key, Dungeon(key).floors[1]
    cur.star, cur.starKey = star, star and key or nil
    -- 금빛 멈춤이 있는 층으로
    local st = star and D.routes[key] and D.routes[key].stops[star]
    if st and InList(Dungeon(key).floors, st[2]) then cur.floor = st[2] end
    hiddenByUser = false
    openMapID = WorldMapFrame:GetMapID()
    V:Show(); Fit(); Paint()
end
_G.LeelMap_DungeonPreview = ns.DungeonPreview
-- 던전 전체 지도 오버레이 (DungeonOver.lua) 가 같이 쓰는 것들
ns.DX = { CurrentKey = CurrentKey, RoomHere = RoomHere, Run = Run, Bosses = Bosses, NextBoss = NextBoss, StopDone = StopDone, Legs = Legs, Skipped = Skipped, PickN = function() return pickN end }
-- 지금 있는 던전 열쇠 (르엘 UI 선입 보드가 불러요)
_G.LeelMap_CurrentDungeonKey = function() local ok, k = pcall(CurrentKeyRaw); return ok and k or nil end

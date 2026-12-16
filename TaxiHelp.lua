-- LeelUI / TaxiHelp.lua
-- 비행 지도 도우미 (A + B): 비행 조련사 지도를 열면 왼쪽에 작은 판
--   A · 검색칸: 이름 · 지역을 치면 갈 수 있는 비행 지점 후보 (시간 순)
--       고르면 지도에 블리자드 경로 선 + 오른쪽 경로 카드 (경유지 · 구간 시간 · 갈아타기 · 총 시간 · 비용) + [바로 날아가기]
--   B · 퀘스트 있는 곳: 퀘스트 목록의 지역 머리글로 세어, 그 지역 비행 지점에 "퀘 3" · "반납 2" 배지 + 목록 (가까운 순)
--   시간: 비행 띠가 저장한 구간 시간 (없으면 거리 ÷ 비행 속도로 "약")
--   허브 > 액션바 > "비행 지도 도우미" · /르엘비행지도 = 켜고 끄기

local _, ns = ...
local C = ns.C
local L = function(s) return ns.L and ns.L(s) or s end

local function DB() return ns.db or {} end
local function On() return DB().taxiHelp ~= false end

local function Short(name)
    if type(name) ~= "string" then return "?" end
    return name:match("^(.-)%s*%(") or name:match("^[^,]+") or name
end
local function Zone(name)
    if type(name) ~= "string" then return nil end
    return name:match("%((.-)%)") or name:match(",%s*(.+)$")
end
local function Clock(s)
    s = math.max(0, math.floor(s + 0.5))
    return ("%d:%02d"):format(math.floor(s / 60), s % 60)
end
local function Norm(s) return type(s) == "string" and s:gsub("[%s%p]", ""):lower() or "" end

----------------------------------------------------------------------
-- 비행 지점 · 경로 · 시간
----------------------------------------------------------------------
local nodes = {}      -- { slot, name, short, zone, cost, here }
local test            -- 시험 모드 (/르엘비행지도 시험): 비행 조련사 없이 세계 지도 위에서
local function ReadNodes()
    wipe(nodes)
    if test then
        for k, v in pairs(test.meta) do nodes[k] = v end
        for i, nd in ipairs(test.nodes) do
            local c = {}; for k, v in pairs(nd) do c[k] = v end
            nodes[i] = c
        end
        return
    end
    local n = NumTaxiNodes and NumTaxiNodes() or 0
    for i = 1, n do
        local ty = TaxiNodeGetType and TaxiNodeGetType(i)
        local nm = TaxiNodeName and TaxiNodeName(i)
        if nm and (ty == "REACHABLE" or ty == "CURRENT") then
            nodes[#nodes + 1] = { slot = i, name = nm, short = Short(nm), zone = Zone(nm), cost = TaxiNodeCost and TaxiNodeCost(i) or 0, here = (ty == "CURRENT") }
        end
    end
    -- 지점 위치 (대륙 지도 위 0~1) · 비행 지점을 모르는 지역에서 가장 가까운 곳 찾기용
    local mapID = GetTaxiMapID and GetTaxiMapID()
    local pos = {}
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and mapID then
        local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
        if ok and type(list) == "table" then
            for _, nd in ipairs(list) do
                if nd.slotIndex and nd.position then local x, y = nd.position:GetXY(); pos[nd.slotIndex] = { x, y } end
            end
        end
    end
    for _, nd in ipairs(nodes) do
        nd.p = pos[nd.slot]
        if not nd.p and TaxiNodePosition then local ok, x, y = pcall(TaxiNodePosition, nd.slot); if ok and x then nd.p = { x, y } end end
    end
    -- 내 위치의 대륙 지도 (GetTaxiMapID가 없거나 비행 지도에 세계 좌표가 없을 때 대신)
    local cont
    if C_Map and C_Map.GetBestMapForUnit then
        local m = C_Map.GetBestMapForUnit("player")
        for _ = 1, 6 do
            local info = m and C_Map.GetMapInfo and C_Map.GetMapInfo(m)
            if not info then break end
            if info.mapType == 2 then cont = m; break end
            m = info.parentMapID
        end
    end
    nodes.map = mapID or cont
    nodes.cont = cont
end

-- 비행 지점을 모르는 지역: 그 지역 가운데에서 가장 가까운 아는 지점
--   비행 지도(예: 1463)는 지역 지도를 자식으로 안 가져서, 세계 좌표(야드)로 비교해요
local function WorldOf(mapID, x, y)
    if not (mapID and C_Map and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, cont, v = pcall(C_Map.GetWorldPosFromMapPos, mapID, CreateVector2D(x, y))
    if ok and cont and v then local wx, wy = v:GetXY(); if wx then return cont, wx, wy end end
end
local zoneIds, zoneList
local function ZoneId(title)
    if not zoneIds then
        zoneIds, zoneList = {}, {}
        if C_Map and C_Map.GetMapChildrenInfo then
            for _, root in ipairs({ 946, 947 }) do
                local ok, kids = pcall(C_Map.GetMapChildrenInfo, root, nil, true)
                if ok and type(kids) == "table" then
                    for _, k in ipairs(kids) do
                        if k.name and not zoneIds[Norm(k.name)] then
                            zoneIds[Norm(k.name)] = k.mapID
                            if k.mapType == 3 then zoneList[#zoneList + 1] = { name = k.name, id = k.mapID } end
                        end
                    end
                end
            end
        end
    end
    if title == nil then return end
    return zoneIds[Norm(title)]
end
local function ZoneCenter(title)
    local id = ZoneId(title)
    if not id then return end
    return WorldOf(id, 0.5, 0.5)
end
local FlightMasters  -- 아래에서 채워요
local function NodeW(nd)
    if nd.p and not nd.w then
        nd.w = { WorldOf(nodes.map, nd.p[1], nd.p[2]) }
        if not nd.w[1] and nodes.cont then nd.w = { WorldOf(nodes.cont, nd.p[1], nd.p[2]) } end
        -- 비행 지도 좌표는 대충이라, 가까운 비행 조련사(Questie 실제 위치)가 있으면 그 자리로 맞춰요
        local w = nd.w
        if w[1] and FlightMasters then
            local best, bd
            for _, fm in ipairs(FlightMasters()) do
                if fm.cont == w[1] then
                    local d = (fm.wx - w[2]) ^ 2 + (fm.wy - w[3]) ^ 2
                    if not bd or d < bd then best, bd = fm, d end
                end
            end
            if best and bd < 600 * 600 then nd.w = { best.cont, best.wx, best.wy }; nd.fm = best end
        end
    end
    return nd.w
end

-- 경로: 비행 띠와 같은 방법 (구간마다 저장 시간 · 없으면 거리 ÷ 속도)
local function Route(slot)
    local mapID = GetTaxiMapID and GetTaxiMapID()
    local mw, mh = 1, 1
    if mapID and C_Map and C_Map.GetMapWorldSize then
        local a, b = C_Map.GetMapWorldSize(mapID); if a and a > 0 then mw, mh = a, b end
    end
    local pos = {}
    if C_TaxiMap and C_TaxiMap.GetAllTaxiNodes and mapID then
        local ok, list = pcall(C_TaxiMap.GetAllTaxiNodes, mapID)
        if ok and type(list) == "table" then
            for _, nd in ipairs(list) do
                if nd.slotIndex and nd.position then local x, y = nd.position:GetXY(); pos[nd.slotIndex] = { x, y } end
            end
        end
    end
    local function P(s)
        local p = pos[s]
        if not p and TaxiNodePosition then local ok, x, y = pcall(TaxiNodePosition, s); if ok and x then p = { x, y } end end
        return p
    end
    local hops = (GetNumRoutes and GetNumRoutes(slot)) or 0
    if hops < 1 then return end
    local stops = {}
    for hop = 1, hops do
        if hop == 1 then
            local s = TaxiGetNodeSlot(slot, hop, true)
            stops[1] = { name = TaxiNodeName(s), p = P(s) }
        end
        local d = TaxiGetNodeSlot(slot, hop, false)
        stops[#stops + 1] = { name = TaxiNodeName(d), p = P(d) }
    end
    local times = (ns.db and ns.db.flyTimes) or {}
    local speed = (ns.db and ns.db.flySpeed) or 20
    local total, guess = 0, false
    for k = 2, #stops do
        local a, b = stops[k - 1], stops[k]
        local t = times[Short(a.name) .. "|" .. Short(b.name)]
        if not t then
            guess = true
            if a.p and b.p then
                t = math.sqrt(((b.p[1] - a.p[1]) * mw) ^ 2 + ((b.p[2] - a.p[2]) * mh) ^ 2) / speed
            else t = 60 end
        end
        b.t = t; total = total + t
    end
    return { stops = stops, total = total, guess = guess, slot = slot }
end
local routeCache = {}
local function RouteOf(slot)
    if test then return test.routes[slot] end
    local r = routeCache[slot]
    if r == nil then local ok, v = pcall(Route, slot); r = ok and v or false; routeCache[slot] = r end
    return r or nil
end

-- 비행 지점이 없는 곳까지 가장 빠른 길: (비행 시간 + 내린 곳에서 탈것/걸어서) 이 가장 짧은 지점
local DIRS = { "북", "북동", "동", "남동", "남", "남서", "서", "북서" }
local function Ride()
    local lv = UnitLevel and UnitLevel("player") or 60
    if type(lv) == "number" and lv >= 40 then return 11, L("탈것") end
    return 7, L("걸어서")
end
-- 아직 등록 안 한 비행 조련사 위치 (Questie 자료: 비행 조련사 NPC · 내 진영 · 아는 지점과 150야드 넘게 떨어진 것)
local fmCache
function FlightMasters()
    if fmCache then return fmCache end
    local QL = _G.QuestieLoader
    if not (QL and QL.ImportModule) then return {} end
    local okT, TF = pcall(QL.ImportModule, QL, "Townsfolk")
    local okD, QDB = pcall(QL.ImportModule, QL, "QuestieDB")
    local okZ, ZDB = pcall(QL.ImportModule, QL, "ZoneDB")
    local ids = okT and TF and TF.townsfolk and TF.townsfolk["Flight Master"]
    if not (ids and okD and QDB and QDB.QueryNPCSingle and okZ and ZDB) then return {} end   -- Questie가 아직 준비 안 됨 (다음에 다시)
    fmCache = {}
    local me = (UnitFactionGroup("player") == "Horde") and "H" or "A"
    for _, id in ipairs(ids) do
        local okF, fr = pcall(QDB.QueryNPCSingle, id, "friendlyToFaction")
        if okF and type(fr) == "string" and fr:find(me, 1, true) then
            local okS, spawns = pcall(QDB.QueryNPCSingle, id, "spawns")
            local okN, nm = pcall(QDB.QueryNPCSingle, id, "name")
            if okS and type(spawns) == "table" then
                for area, list in pairs(spawns) do
                    local okU, ui = pcall(ZDB.GetUiMapIdByAreaId, ZDB, area)
                    if okU and ui and type(list) == "table" then
                        for _, xy in ipairs(list) do
                            if xy[1] and xy[1] >= 0 then
                                local c, wx, wy = WorldOf(ui, xy[1] / 100, xy[2] / 100)
                                if c then fmCache[#fmCache + 1] = { id = id, name = okN and nm, map = ui, cont = c, wx = wx, wy = wy } end
                            end
                        end
                    end
                end
            end
        end
    end
    return fmCache
end
-- 그 지역의 미등록 비행 조련사
local function UnknownFM(title)
    local zid = ZoneId(title)
    if not zid then return end
    for _, fm in ipairs(FlightMasters()) do
        if fm.map == zid then
            local known = false
            for _, nd in ipairs(nodes) do
                local w = NodeW(nd)
                if nd.fm == fm or (w and w[1] == fm.cont and w[2] and ((w[2] - fm.wx) ^ 2 + (w[3] - fm.wy) ^ 2) < 150 * 150) then known = true end
            end
            if not known then return fm end
        end
    end
end

-- 땅으로 이어진 지역 (산맥 · 바다를 넘어가지 않게) · 오리지널 지도 기준
--   예: 동부 역병지대는 서부 역병지대로만 들어가요 (동부 내륙지에서는 산에 막혀 못 가요)
local LINKS = {
    -- 동부 왕국
    { "티리스팔 숲", "은빛소나무 숲" }, { "티리스팔 숲", "서부 역병지대" }, { "서부 역병지대", "동부 역병지대" },
    { "은빛소나무 숲", "힐스브래드 구릉지" }, { "힐스브래드 구릉지", "알터랙 산맥" }, { "알터랙 산맥", "서부 역병지대" },
    { "힐스브래드 구릉지", "동부 내륙지" }, { "힐스브래드 구릉지", "아라시 고원" }, { "아라시 고원", "저습지" },
    { "저습지", "던 모로" }, { "저습지", "모단 호수" }, { "던 모로", "모단 호수" }, { "모단 호수", "황야의 땅" },
    { "황야의 땅", "이글거리는 협곡" }, { "이글거리는 협곡", "불타는 평원" }, { "불타는 평원", "붉은마루 산맥" },
    { "붉은마루 산맥", "엘윈 숲" }, { "붉은마루 산맥", "그늘숲" }, { "엘윈 숲", "서부 몰락지대" }, { "엘윈 숲", "그늘숲" },
    { "서부 몰락지대", "그늘숲" }, { "그늘숲", "가시덤불 골짜기" }, { "그늘숲", "죽음의 고개" }, { "죽음의 고개", "슬픔의 늪" },
    { "슬픔의 늪", "저주받은 땅" },
    -- 와우 포에버 새 지역: 강물터(리버글레이드) = 황야의 땅 · 붉은마루 산맥에서 걸어 들어가요 · 남쪽 파우더퓨즈 항구 ↔ 타나리스 배
    { "강물터", "황야의 땅" }, { "강물터", "붉은마루 산맥" },
    -- 칼림도어
    { "듀로타", "불모의 땅" }, { "불모의 땅", "잿빛 골짜기" }, { "불모의 땅", "돌발톱 산맥" }, { "불모의 땅", "멀고어" },
    { "불모의 땅", "먼지진흙 습지대" }, { "불모의 땅", "버섯구름 봉우리" }, { "잿빛 골짜기", "돌발톱 산맥" },
    { "잿빛 골짜기", "악령의 숲" }, { "잿빛 골짜기", "아즈샤라" }, { "잿빛 골짜기", "어둠의 해안" }, { "악령의 숲", "여명의 설원" },
    { "여명의 설원", "하이잘 산" },        -- 포에버: 남쪽 여명의 설원 어둠속삭임 협곡으로
    { "돌발톱 산맥", "잊혀진 땅" }, { "잊혀진 땅", "페랄라스" }, { "페랄라스", "버섯구름 봉우리" }, { "버섯구름 봉우리", "타나리스" },
    { "타나리스", "운고로 분화구" }, { "타나리스", "실리더스" }, { "운고로 분화구", "실리더스" },
}
local ADJ
local function Adj()
    if ADJ then return ADJ end
    ADJ = {}
    for _, l in ipairs(LINKS) do
        local a, b = Norm(L(l[1])), Norm(L(l[2]))
        ADJ[a] = ADJ[a] or {}; ADJ[b] = ADJ[b] or {}
        ADJ[a][#ADJ[a] + 1] = l[2]; ADJ[b][#ADJ[b] + 1] = l[1]
    end
    return ADJ
end
-- 지역 a → b 사이에 거쳐 가는 지역들 (a · b 빼고) · 길이 없으면 nil
local function ZonePath(a, b)
    local adj = Adj()
    local na, nb = Norm(a), Norm(b)
    if na == nb then return {} end
    if not (adj[na] and adj[nb]) then return end
    local prev, q, seen = {}, { na }, { [na] = true }
    local names = {}
    while #q > 0 do
        local cur = table.remove(q, 1)
        if cur == nb then break end
        for _, nxt in ipairs(adj[cur] or {}) do
            local k = Norm(nxt)
            if not seen[k] then seen[k] = true; prev[k] = cur; names[k] = nxt; q[#q + 1] = k end
        end
    end
    if not seen[nb] then return end
    local path = {}
    local k = prev[nb]
    while k and k ~= na do table.insert(path, 1, names[k]); k = prev[k] end
    return path
end

-- 땅길 점들: 출발 자리 → (거쳐 가는 지역마다 곧은 선에 가까운 점) → 목적지 · 길로 이어지지 않으면 nil
local function GroundPts(w, fromZone, title, cont, x, y)
    if not (w and w[1] == cont and w[2]) then return end
    local path = fromZone and ZonePath(fromZone, title)
    if path == nil and not (fromZone and Adj()[Norm(fromZone)] and Adj()[Norm(title)]) then path = {} end   -- 표에 없는 지역은 곧장
    if not path then return end
    local pts = { { w[2], w[3] } }
    for _, z in ipairs(path) do
        local zid = ZoneId(z)
        local c1, ax, ay = WorldOf(zid, 0.08, 0.08)
        local c2, bx, by = WorldOf(zid, 0.92, 0.92)
        if c1 and c1 ~= cont then return end
        if c1 and c2 then
            local minX, maxX, minY, maxY = math.min(ax, bx), math.max(ax, bx), math.min(ay, by), math.max(ay, by)
            local px, py = pts[#pts][1], pts[#pts][2]
            local cx, cy = (minX + maxX) / 2, (minY + maxY) / 2
            local dx, dy = x - px, y - py
            local l2 = dx * dx + dy * dy
            local t = l2 > 0 and math.max(0, math.min(1, ((cx - px) * dx + (cy - py) * dy) / l2)) or 0
            local qx, qy = px + dx * t, py + dy * t
            pts[#pts + 1] = { math.max(minX, math.min(maxX, qx)), math.max(minY, math.min(maxY, qy)) }
        end
    end
    pts[#pts + 1] = { x, y }
    local dist = 0
    for i = 2, #pts do dist = dist + math.sqrt((pts[i][1] - pts[i - 1][1]) ^ 2 + (pts[i][2] - pts[i - 1][2]) ^ 2) end
    return pts, path, dist * 1.15                     -- 길은 조금 굽어요
end
local function DirOf(fx, fy, x, y)
    local ang = math.deg((math.atan2 or math.atan)(-(y - fy), x - fx)) % 360    -- 세계 좌표: x = 북 · y = 서 → 0 = 북 · 90 = 동
    return DIRS[math.floor((ang + 22.5) / 45) % 8 + 1]
end

-- 배 · 비행선 · 하늘배 (와우 포에버 노선 · 타는 곳 좌표 = 그 지역 지도 0~100)
--   출처: foreverwowmap.com/transport · wowforeveratlas.com · urgametips.com (2026-11 기준)
--   포에버에서 새로 생긴 것: 스톰윈드 ↔ 아우버다인 · 메네실 → 사우스쇼어 → 아우버다인 → 메네실 (한 방향 순환)
--                          타나리스(증기바퀴 항구) ↔ 강물터(파우더퓨즈 항구)
local PORTS = {
    uc_gg = { "티리스팔 숲", 61.9, 58.9, "언더시티 비행선 (그롬골행)", "언더시티" },
    uc_org = { "티리스팔 숲", 60.6, 58.9, "언더시티 비행선 (오그리마행)", "언더시티" },
    gg_org = { "가시덤불 골짜기", 31.2, 30.4, "그롬골 비행선 (오그리마행)", "그롬골" },
    gg_uc = { "가시덤불 골짜기", 31.5, 29.1, "그롬골 비행선 (언더시티행)", "그롬골" },
    org_gg = { "듀로타", 50.5, 12.7, "오그리마 비행선 (그롬골행)", "오그리마" },
    org_uc = { "듀로타", 51.0, 13.9, "오그리마 비행선 (언더시티행)", "오그리마" },
    bb = { "가시덤불 골짜기", 25.7, 73.1, "무법항 배", "무법항" },
    rat = { "불모의 땅", 63.8, 38.8, "톱니항 배", "톱니항" },
    tan = { "타나리스", 68.6, 23.0, "증기바퀴 항구 배", "증기바퀴 항구" },
    rg = { "강물터", 80.6, 54.6, "파우더퓨즈 항구 배", "파우더퓨즈 항구" },
    men_th = { "저습지", 4.7, 63.8, "메네실 배 (테라모어행)", "메네실 항구" },
    men_ss = { "저습지", 4.5, 56.7, "메네실 배 (사우스쇼어행)", "메네실 항구" },
    ther = { "먼지진흙 습지대", 71.7, 56.7, "테라모어 배", "테라모어" },
    ss = { "힐스브래드 구릉지", 50.7, 70.4, "사우스쇼어 배", "사우스쇼어" },
    aub_men = { "어둠의 해안", 32.3, 44.1, "아우버다인 배 (메네실행)", "아우버다인" },
    aub_ru = { "어둠의 해안", 33.3, 39.8, "아우버다인 배 (루테란행)", "아우버다인" },
    aub_sw = { "어둠의 해안", 30.5, 40.9, "아우버다인 배 (스톰윈드행)", "아우버다인" },
    ru = { "텔드랏실", 54.8, 97.2, "루테란 마을 배", "루테란 마을" },
    sw = { "스톰윈드", 21.8, 56.9, "스톰윈드 항구 배", "스톰윈드 항구" },
    fea_a = { "페랄라스", 43.1, 42.8, "페더문 배", "페더문 요새" },
    fea_b = { "페랄라스", 31.0, 39.5, "잊혀진 해안 배", "잊혀진 해안" },
}
-- { 타는 곳, 내리는 곳, 진영 (H · A · N), 걸리는 시간(초, 기다림 포함) }
local BOATS = {
    { "uc_gg", "gg_uc", "H", 210 }, { "gg_uc", "uc_gg", "H", 210 },
    { "uc_org", "org_uc", "H", 210 }, { "org_uc", "uc_org", "H", 210 },
    { "org_gg", "gg_org", "H", 210 }, { "gg_org", "org_gg", "H", 210 },
    { "bb", "rat", "N", 210 }, { "rat", "bb", "N", 210 },
    { "tan", "rg", "N", 210 }, { "rg", "tan", "N", 210 },
    { "men_th", "ther", "A", 210 }, { "ther", "men_th", "A", 210 },
    { "men_ss", "ss", "A", 180 }, { "ss", "aub_men", "A", 210 }, { "aub_men", "men_ss", "A", 210 },   -- 한 방향 순환
    { "aub_ru", "ru", "A", 150 }, { "ru", "aub_ru", "A", 150 },
    { "aub_sw", "sw", "A", 240 }, { "sw", "aub_sw", "A", 240 },
    { "fea_a", "fea_b", "A", 90 }, { "fea_b", "fea_a", "A", 90 },
}
local portW = {}
local function PortW(k)
    if portW[k] == nil then
        local d = PORTS[k]
        local id = d and ZoneId(d[1])
        local c, x, y
        if id then c, x, y = WorldOf(id, d[2] / 100, d[3] / 100) end
        portW[k] = c and { c, x, y } or false
    end
    return portW[k] or nil
end

-- 르엘 던전 「받으러 가는 길」도 같은 배 · 비행선 노선을 써요
function ns.TaxiTransports() return PORTS, BOATS, PortW end

local function Via(title)
    local cont, x, y = ZoneCenter(title)
    local fm = UnknownFM(title)
    if fm then cont, x, y = fm.cont, fm.wx, fm.wy end      -- 지역 가운데 대신 그 지역 비행 조련사까지
    if not cont then return end
    local spd, how = Ride()
    local best
    local function Air(nd)
        if nd.here then return 0 end
        local r = RouteOf(nd.slot); return r and r.total or 1e9
    end
    -- 1) 비행 지점에서 내려 땅으로
    for _, nd in ipairs(nodes) do
        local w = NodeW(nd)
        local pts, path, dist = GroundPts(w, nd.zone, title, cont, x, y)
        if pts then
            local ground = dist / spd
            local air = Air(nd)
            local tot = air + ground
            if not best or tot < best.total then
                best = { node = nd, title = title, fm = fm, wx = x, wy = y, cont = cont, ground = ground, air = air, total = tot, dist = dist, how = how, path = path, pts = pts,
                    dir = DirOf(w[2], w[3], x, y), guess = true }
            end
        end
    end
    -- 2) 배 · 비행선을 끼우면 더 빠른가
    local me = (UnitFactionGroup("player") == "Horde") and "H" or "A"
    for _, bl in ipairs(BOATS) do
        if bl[3] == "N" or bl[3] == me then
            do
                local ka, kb, BT = bl[1], bl[2], bl[4] or 210
                local A, B = PortW(ka), PortW(kb)
                if A and B and B[1] == cont then
                    local after, apath, adist = GroundPts(B, PORTS[kb][1], title, cont, x, y)
                    if after then
                        -- 배 타는 곳까지: 비행 + 땅
                        for _, nd in ipairs(nodes) do
                            local w = NodeW(nd)
                            local pre, _, pdist = GroundPts(w, nd.zone, PORTS[ka][1], A[1], A[2], A[3])
                            if pre then
                                local air = Air(nd)
                                local tot = air + pdist / spd + BT + adist / spd
                                if not best or tot < best.total then
                                    best = { node = nd, title = title, fm = fm, wx = x, wy = y, cont = cont, ground = adist / spd, air = air, total = tot, dist = adist, how = how,
                                        path = apath, pts = after, dir = DirOf(B[2], B[3], x, y), guess = true,
                                        boat = { from = PORTS[ka][4], to = PORTS[kb][5], t = BT, pre = pdist / spd, preDist = pdist, a = A, b = B, preDir = DirOf(w[2], w[3], A[2], A[3]) } }
                                end
                            end
                        end
                    end
                end
            end
        end
    end
    return best
end
local function Meters(yd)
    local m = yd * 0.9144
    if m >= 1000 then return ("%.1fkm"):format(m / 1000) end
    return ("%dm"):format(math.floor(m / 10 + 0.5) * 10)
end

----------------------------------------------------------------------
-- 퀘스트 지역 세기 (퀘스트 목록의 지역 머리글 기준)
----------------------------------------------------------------------
local function QuestZones()
    local z = {}
    -- Leel Quest가 있으면 그 판과 같은 지역으로 (완료 = 반납 NPC 지역 · 하는 중 = 목표 지역)
    local spots = _G.LeelQuestSpots and _G.LeelQuestSpots()
    if type(spots) == "table" and #spots > 0 then
        for _, sp in ipairs(spots) do
            local zn = sp.zone
            if type(zn) == "string" and zn ~= "" and zn ~= "기타" then
                local k = Norm(zn)
                local e = z[k] or { q = 0, done = 0, title = zn, spots = {} }; z[k] = e
                if sp.done then e.done = e.done + 1 else e.q = e.q + 1 end
                e.spots[#e.spots + 1] = sp
            end
        end
        return z
    end
    local cur, curTitle
    local function add(title, header, done)
        if header then cur = Norm(title); curTitle = title; return end
        if not cur or cur == "" then return end
        local e = z[cur] or { q = 0, done = 0, title = curTitle }; z[cur] = e
        if done then e.done = e.done + 1 else e.q = e.q + 1 end
    end
    if C_QuestLog and C_QuestLog.GetNumQuestLogEntries and C_QuestLog.GetInfo then
        local n = C_QuestLog.GetNumQuestLogEntries() or 0
        for i = 1, n do
            local info = C_QuestLog.GetInfo(i)
            if info then
                local done = false
                if not info.isHeader and info.questID and C_QuestLog.IsComplete then
                    local ok, r = pcall(C_QuestLog.IsComplete, info.questID); done = ok and r and true or false
                end
                add(info.title, info.isHeader, done)
            end
        end
    elseif GetNumQuestLogEntries and GetQuestLogTitle then
        local n = GetNumQuestLogEntries() or 0
        for i = 1, n do
            local title, _, _, isHeader, _, _, isComplete = GetQuestLogTitle(i)
            add(title, isHeader, isComplete == 1 or isComplete == true)
        end
    end
    return z
end
local function ZoneInfo(qz, zone)
    if not zone then return end
    local k = Norm(zone)
    if qz[k] then qz[k].hit = true; return qz[k] end
    for key, e in pairs(qz) do
        if #key >= 4 and #k >= 4 and (key:find(k, 1, true) or k:find(key, 1, true)) then e.hit = true; return e end
    end
end

----------------------------------------------------------------------
-- 지도 위 지점 찾기 (옛 비행 창 TaxiButtonN · 새 비행 지도 핀 둘 다)
----------------------------------------------------------------------
local function MapFrame()
    if test then return ns.taxiTestWin end
    if FlightMapFrame and FlightMapFrame:IsShown() then return FlightMapFrame end
    if TaxiFrame and TaxiFrame:IsShown() then return TaxiFrame end
    if TaxiRouteMap and TaxiRouteMap:IsShown() then return TaxiRouteMap end
end
local function PinOf(slot)
    if test then local f = test.pins[slot]; if f and f:IsVisible() then return f, "fake" end; return end
    local b = _G["TaxiButton" .. slot]
    if b and b:IsShown() then return b, "old" end
    if FlightMapFrame and FlightMapFrame.EnumerateAllPins then
        local ok, found = pcall(function()
            for pin in FlightMapFrame:EnumerateAllPins() do
                local d = pin.taxiNodeData
                if d and d.slotIndex == slot then return pin end
            end
        end)
        if ok and found then return found, "new" end
    end
end
local function Take(slot)
    if test then print("|cfff2b3c2[르엘 비행]|r " .. L("시험 모드라 실제로 날지는 않아요")); return end
    if TakeTaxiNode then TakeTaxiNode(slot) end
end
local hovered
local rt   -- 시험 모드 비행 길 (분홍 점선)
local function Unhover()
    if rt then for _, d in ipairs(rt) do d:Hide() end end
    if not hovered then return end
    local pin, kind = hovered[1], hovered[2]
    hovered = nil
    if kind == "fake" then return end
    pcall(function()
        if kind == "new" and pin.OnMouseLeave then pin:OnMouseLeave()
        else local s = pin:GetScript("OnLeave"); if s then s(pin) end end
    end)
end
local function Hover(slot)
    Unhover()
    local pin, kind = PinOf(slot)
    if not pin then return end
    hovered = { pin, kind }
    if kind == "fake" then
        -- 경유지 이름 → 가짜 핀 · 사이를 분홍 점으로
        local r = test.routes[slot]
        if not r then return end
        local byName = {}
        for _, nd in ipairs(test.nodes) do byName[nd.name] = test.pins[nd.slot] end
        rt = rt or {}
        if not rt.f then rt.f = CreateFrame("Frame", nil, UIParent); rt.f:SetAllPoints(); rt.f:SetFrameStrata("FULLSCREEN_DIALOG"); rt.f:EnableMouse(false) end
        local k = 0
        for i = 2, #r.stops do
            local a, b = byName[r.stops[i - 1].name], byName[r.stops[i].name]
            local ax, ay, bx, by
            if a then ax, ay = a:GetCenter() end
            if b then bx, by = b:GetCenter() end
            if ax and ay and bx and by then
                local sc = a:GetEffectiveScale() / UIParent:GetEffectiveScale()
                ax, ay, bx, by = ax * sc, ay * sc, bx * sc, by * sc
                local n = math.max(2, math.min(80, math.floor(math.sqrt((bx - ax) ^ 2 + (by - ay) ^ 2) / 7)))
                for j = 0, n do
                    k = k + 1
                    local d = rt[k]
                    if not d then d = rt.f:CreateTexture(nil, "OVERLAY"); d:SetTexture(ns.MEDIA .. "circle"); d:SetSize(5, 5); d:SetVertexColor(1, 0.56, 0.67, 1); rt[k] = d end
                    d:SetDrawLayer("OVERLAY", 7)
                    d:ClearAllPoints(); d:SetPoint("CENTER", UIParent, "BOTTOMLEFT", ax + (bx - ax) * j / n, ay + (by - ay) * j / n); d:Show()
                end
            end
        end
        for i = k + 1, #rt do rt[i]:Hide() end
        return
    end
    pcall(function()
        if kind == "new" and pin.OnMouseEnter then pin:OnMouseEnter()
        else local s = pin:GetScript("OnEnter"); if s then s(pin) end end
    end)
end

----------------------------------------------------------------------
-- 지도 위 파란 길: 내릴 지점 → 미등록 비행 조련사 (또는 지역 가운데)
--   아는 지점들의 (세계 좌표 ↔ 화면 위치) 로 맞춤 식을 만들어 세계 좌표를 지도 위 자리로 바꿔요
----------------------------------------------------------------------
local ov
local function ScreenOf(fr)
    local x, y = fr:GetCenter()
    if not x then return end
    local k = fr:GetEffectiveScale() / UIParent:GetEffectiveScale()
    return x * k, y * k
end
local function Solve3(m, r)
    local function det(a) return a[1][1] * (a[2][2] * a[3][3] - a[2][3] * a[3][2]) - a[1][2] * (a[2][1] * a[3][3] - a[2][3] * a[3][1]) + a[1][3] * (a[2][1] * a[3][2] - a[2][2] * a[3][1]) end
    local d = det(m)
    if math.abs(d) < 1e-9 then return end
    local out = {}
    for c = 1, 3 do
        local a = { { m[1][1], m[1][2], m[1][3] }, { m[2][1], m[2][2], m[2][3] }, { m[3][1], m[3][2], m[3][3] } }
        for row = 1, 3 do a[row][c] = r[row] end
        out[c] = det(a) / d
    end
    return out
end
local function FitMap()
    local pts = {}
    for _, nd in ipairs(nodes) do
        local pin = PinOf(nd.slot)
        local w = NodeW(nd)
        if pin and w and w[2] then
            local sx, sy = ScreenOf(pin)
            if sx then pts[#pts + 1] = { w[2], w[3], sx, sy } end
        end
    end
    if #pts < 3 then return end
    local mx, my = 0, 0
    for _, q in ipairs(pts) do mx = mx + q[1]; my = my + q[2] end
    mx, my = mx / #pts, my / #pts
    local M = { { 0, 0, 0 }, { 0, 0, 0 }, { 0, 0, 0 } }
    local RX, RY = { 0, 0, 0 }, { 0, 0, 0 }
    for _, q in ipairs(pts) do
        local v = { (q[1] - mx) / 1000, (q[2] - my) / 1000, 1 }
        for i = 1, 3 do
            for j = 1, 3 do M[i][j] = M[i][j] + v[i] * v[j] end
            RX[i] = RX[i] + v[i] * q[3]; RY[i] = RY[i] + v[i] * q[4]
        end
    end
    local ax, ay = Solve3(M, RX), Solve3(M, RY)
    if not (ax and ay) then return end
    return function(wx, wy)
        local a, b = (wx - mx) / 1000, (wy - my) / 1000
        return ax[1] * a + ax[2] * b + ax[3], ay[1] * a + ay[2] * b + ay[3]
    end
end
local function HideVia() if ov then ov:Hide() end end
local function DrawVia(via)
    HideVia()
    if not via then return end
    local fit = FitMap()
    local pin = PinOf(via.node.slot)
    if not (fit and pin) then return end
    local x1, y1 = ScreenOf(pin)
    local x2, y2 = fit(via.wx, via.wy)
    if not (x1 and x2) then return end
    local line = { { x1, y1 } }
    local label = via.fm and (via.title .. " · " .. L("미등록 비행 지점")) or (via.title .. " · " .. L("지역 가운데"))
    local nw = NodeW(via.node)
    local otherCont = via.boat and nw and via.boat.b[1] ~= nw[1]
    if otherCont then
        -- 다른 대륙으로 가는 배: 이 지도에는 배 타는 곳까지만 · 표시도 그 자리에
        x2, y2 = fit(via.boat.a[2], via.boat.a[3]); line[2] = { x2, y2 }
        label = via.boat.from .. "  →  " .. via.title
    elseif via.boat then
        -- 내릴 곳 → 배 타는 곳 (점) · 배 내린 곳부터 다시 이어서
        local ax, ay = fit(via.boat.a[2], via.boat.a[3]); line[2] = { ax, ay }
        local bx, by = fit(via.pts[1][1], via.pts[1][2]); line[3] = { bx, by, jump = true }
    end
    if not otherCont then for i = 2, #(via.pts or {}) do local a, b = fit(via.pts[i][1], via.pts[i][2]); line[#line + 1] = { a, b } end end
    if #line < 2 then line[2] = { x2, y2 } end
    if not ov then
        ov = CreateFrame("Frame", nil, UIParent); ov:SetAllPoints(UIParent); ov:SetFrameStrata("HIGH"); ov:SetFrameLevel(60); ov:EnableMouse(false)
        ov.dots = {}
        ov.mk = CreateFrame("Frame", nil, ov); ov.mk:SetSize(26, 26)
        local ring = ov.mk:CreateTexture(nil, "BACKGROUND"); ring:SetTexture(ns.MEDIA .. "circle"); ring:SetAllPoints(); ring:SetVertexColor(0.55, 0.82, 1, 1)
        local inner = ov.mk:CreateTexture(nil, "BORDER"); inner:SetTexture(ns.MEDIA .. "circle"); inner:SetPoint("TOPLEFT", 3, -3); inner:SetPoint("BOTTOMRIGHT", -3, 3); inner:SetVertexColor(0.09, 0.12, 0.18, 1)
        ov.mk.q = ns.Font(ov.mk, 13, { 0.75, 0.9, 1 }); ov.mk.q:SetPoint("CENTER", 0, 0); ov.mk.q:SetText("?")
        ov.lbl = CreateFrame("Frame", nil, ov); ov.lbl:SetHeight(20)
        ov.lbl.bg = ns.RoundRect(ov.lbl, 10, { 0.09, 0.12, 0.18 }, "BACKGROUND", 0, 0); ov.lbl.bg:SetColor({ 0.09, 0.12, 0.18 }, 0.92)
        ov.lbl.fs = ns.Font(ov.lbl, 11.5, { 0.75, 0.9, 1 }); ov.lbl.fs:SetPoint("CENTER", 0, 0)
    end
    -- 점선 (거쳐 가는 지역 가운데를 따라 꺾여요)
    local k = 0
    for seg = 2, #line do
        local ax, ay, bx, by = line[seg - 1][1], line[seg - 1][2], line[seg][1], line[seg][2]
        local dx, dy = bx - ax, by - ay
        local boatSeg = line[seg].jump
        local n = math.max(2, math.min(80, math.floor(math.sqrt(dx * dx + dy * dy) / 7)))
        for i = 1, n do
            k = k + 1
            local d = ov.dots[k]
            if not d then d = ov:CreateTexture(nil, "ARTWORK"); d:SetTexture(ns.MEDIA .. "circle"); d:SetSize(6, 6); d:SetVertexColor(0.55, 0.82, 1, 1); ov.dots[k] = d end
            local t = i / n
            if boatSeg then d:SetVertexColor(0.75, 0.68, 1, (i % 2 == 0) and 1 or 0) else d:SetVertexColor(0.55, 0.82, 1, 1) end
            d:ClearAllPoints(); d:SetPoint("CENTER", UIParent, "BOTTOMLEFT", ax + dx * t, ay + dy * t); d:Show()
        end
    end
    for i = k + 1, #ov.dots do ov.dots[i]:Hide() end
    ov.mk:ClearAllPoints(); ov.mk:SetPoint("CENTER", UIParent, "BOTTOMLEFT", x2, y2)
    ov.lbl.fs:SetText(label)
    ov.mk.q:SetText(otherCont and L("배") or "?")
    ov.lbl:SetWidth(ov.lbl.fs:GetStringWidth() + 18)
    -- 이름표는 점선이 오는 반대쪽에 (내릴 지점 · 배지를 가리지 않게)
    local fromY = line[#line - 1][2]
    ov:SetFrameStrata(test and "FULLSCREEN_DIALOG" or "HIGH")
    ov.lbl:ClearAllPoints()
    if fromY > y2 then ov.lbl:SetPoint("TOP", ov.mk, "BOTTOM", 0, -4) else ov.lbl:SetPoint("BOTTOM", ov.mk, "TOP", 0, 4) end
    ov:Show()
end

----------------------------------------------------------------------
-- 판
----------------------------------------------------------------------
local P            -- 왼쪽 판
local card         -- 오른쪽 경로 카드
local badges = {}  -- 지도 배지
local ROW_H = 24

local function Bg(f, a)
    local rim = ns.RoundRect(f, 12, { 0.95, 0.70, 0.76 }, "BACKGROUND", 0, 0); rim:SetColor({ 0.95, 0.70, 0.76 }, 0.45)
    local bg = ns.RoundRect(f, 11, { 0.094, 0.063, 0.067 }, "BACKGROUND", 1, 1); bg:SetColor({ 0.094, 0.063, 0.067 }, a or 0.96)
end

local function Coin(copper)
    copper = tonumber(copper) or 0
    local g, sv, c = math.floor(copper / 10000), math.floor(copper / 100) % 100, copper % 100
    local I = "|TInterface\\MoneyFrame\\UI-%sIcon:12:12:2:0|t"
    local out = {}
    if g > 0 then out[#out + 1] = g .. I:format("Gold") end
    if sv > 0 then out[#out + 1] = sv .. I:format("Silver") end
    if c > 0 or #out == 0 then out[#out + 1] = c .. I:format("Copper") end
    return table.concat(out, " ")
end

-- B안 판: 한 줄 = 갈 곳 (이름 · ?/! 기호 · "달려서 3분") · 누르면 그 자리에서 1·2·3 단계로 펼쳐져요
local GOLD0 = { 0.96, 0.78, 0.42 }
local BLUE = { 0.55, 0.82, 1 }
local function Mins(sec)
    sec = math.max(0, sec or 0)
    if sec < 60 then return (L("%d초")):format(math.floor(sec + 0.5)) end
    return (L("%d분")):format(math.floor(sec / 60 + 0.5))
end
local function MiniSym(parent)
    local s = CreateFrame("Frame", nil, parent); s:SetSize(14, 14)
    s.edge = s:CreateTexture(nil, "BACKGROUND"); s.edge:SetTexture(ns.MEDIA .. "circle"); s.edge:SetAllPoints(); s.edge:SetVertexColor(0.11, 0.08, 0.09, 1)
    s.fill = s:CreateTexture(nil, "BORDER"); s.fill:SetTexture(ns.MEDIA .. "circle"); s.fill:SetPoint("TOPLEFT", 1.5, -1.5); s.fill:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    s.ch = s:CreateFontString(nil, "OVERLAY"); s.ch:SetFont(ns.NUM or ns.FONT, 10, ""); s.ch:SetPoint("CENTER", 0.5, 0); s.ch:SetTextColor(0.11, 0.08, 0.09)
    s.n = s:CreateFontString(nil, "OVERLAY"); s.n:SetFont(ns.NUM or ns.FONT, 9, "OUTLINE"); s.n:SetPoint("LEFT", s, "RIGHT", 0, 4)
    return s
end
-- 줄에 쓸 말: 어떻게 가는지 (오른쪽 파랑/분홍 글자)
local function HowText(it)
    if it.here then return L("지금 여기"), C.tx2 or { 0.66, 0.59, 0.57 } end
    local v = it.via
    -- 오른쪽 위는 짧게: 한 가지로 가면 "달려서 4분" · 섞이면 "총 22분" (자세한 건 펼쳐서)
    if v and v.boat then return (L("총 %s")):format(Mins(v.total)), { 0.75, 0.68, 1 } end
    if v then
        if v.node.here or (v.air or 0) <= 0 then return (L("달려서 %s")):format(Mins(v.ground)), BLUE end
        return (L("총 %s")):format(Mins(v.total)), C.acc
    end
    local r = RouteOf(it.n.slot)
    return (L("날아서 %s")):format(Mins(r and r.total or 0)), C.acc
end
local function SubText(it)
    if it.here then return L("여기서 할 일") end
    local v = it.via
    if v and v.boat then
        local parts = {}
        if (v.air or 0) > 0 then parts[#parts + 1] = (L("날아서 %s")):format(Mins(v.air)) end
        parts[#parts + 1] = (L("배 %s")):format(Mins(v.boat.t + v.boat.pre))
        if v.ground >= 20 then parts[#parts + 1] = (L("달려서 %s")):format(Mins(v.ground)) end
        return table.concat(parts, " + ") .. "  ·  " .. (L("%s행")):format(v.boat.to)
    end
    if v then
        if v.node.here or (v.air or 0) <= 0 then
            return (L("%s에서 %s쪽으로")):format(v.node.short, v.dir) .. ((v.path and #v.path > 0) and (" · " .. table.concat(v.path, " → ") .. L(" 거쳐")) or "")
        end
        return (L("날아서 %s + 달려서 %s")):format(Mins(v.air), Mins(v.ground)) .. "  ·  " .. (L("%s에서 내려 %s쪽으로")):format(v.node.short, v.dir)
    end
    local r = RouteOf(it.n.slot)
    local hops = r and (#r.stops - 2) or 0
    return (it.n.zone or "") .. (hops > 0 and ("  ·  " .. (L("%d번 갈아타기")):format(hops)) or "")
end

local function MakeRow(parent)
    local r = CreateFrame("Button", nil, parent); r:SetHeight(44)
    r.bg = ns.RoundRect(r, 8, { 1, 1, 1 }, "BACKGROUND", 0, 0); r.bg:SetColor({ 1, 1, 1 }, 0)
    r.name = ns.Font(r, 13.5, C.tx); r.name:SetPoint("TOPLEFT", 10, -7); r.name:SetJustifyH("LEFT"); r.name:SetWordWrap(false); r.name:SetWidth(130)
    r.how = ns.Font(r, 11.5, BLUE); r.how:SetPoint("TOPRIGHT", -10, -8)
    r.sub = ns.Font(r, 11, { 0.62, 0.55, 0.53 }); r.sub:SetPoint("TOPLEFT", 10, -26); r.sub:SetPoint("RIGHT", -10, 0); r.sub:SetJustifyH("LEFT"); r.sub:SetWordWrap(false)
    r.s1 = MiniSym(r); r.s2 = MiniSym(r)
    r:SetScript("OnEnter", function(self) if P.selItem ~= self.item then self.bg:SetColor({ 1, 1, 1 }, 0.05) end end)
    r:SetScript("OnLeave", function(self) if P.selItem ~= self.item then self.bg:SetColor({ 1, 1, 1 }, 0) end end)
    r:RegisterForClicks("LeftButtonUp")
    r:SetScript("OnClick", function(self)
        local it = self.item
        if not it then return end
        local now = GetTime()
        if P.selItem == it and self.lastClick and now - self.lastClick < 0.4 then
            local slot = it.via and it.via.node or it.n
            if slot and not slot.here then Take(slot.slot) end
            return
        end
        self.lastClick = now
        P.Select(it)
    end)
    return r
end
local function PaintSyms(r, e)
    r.s1:Hide(); r.s2:Hide()
    if not e then return end
    local x = math.min(r.name:GetStringWidth() or 0, 130) + 16
    local function put(s, ch, col, n)
        s.ch:SetText(ch); s.fill:SetVertexColor(col[1], col[2], col[3], 1); s.n:SetText(n > 1 and n or ""); s.n:SetTextColor(col[1], col[2], col[3])
        s:ClearAllPoints(); s:SetPoint("LEFT", r, "TOPLEFT", x, -15); s:Show()
        x = x + 17 + (n > 1 and 7 or 0)
    end
    if e.done > 0 then put(r.s1, "?", GOLD0, e.done) end
end

-- 펼친 단계 (고른 줄 바로 아래)
local function BuildExp(f)
    local x = CreateFrame("Frame", nil, f); x:SetHeight(100)
    x.bg = ns.RoundRect(x, 9, C.acc, "BACKGROUND", 0, 0); x.bg:SetColor(C.acc, 0.07)
    x.steps = {}
    for i = 1, 5 do
        local st = {}
        st.dot = x:CreateTexture(nil, "ARTWORK"); st.dot:SetTexture(ns.MEDIA .. "circle"); st.dot:SetSize(20, 20)
        st.num = x:CreateFontString(nil, "OVERLAY"); st.num:SetFont(ns.NUM or ns.FONT, 11, ""); st.num:SetTextColor(0.11, 0.08, 0.09); st.num:SetPoint("CENTER", st.dot, "CENTER", 0.5, 0)
        st.bar = x:CreateTexture(nil, "BORDER"); st.bar:SetColorTexture(1, 1, 1, 0.16); st.bar:SetWidth(2)
        st.t = ns.Font(x, 13, C.tx); st.t:SetJustifyH("LEFT"); st.t:SetWordWrap(true)
        st.s = ns.Font(x, 11, { 0.62, 0.55, 0.53 }); st.s:SetJustifyH("LEFT"); st.s:SetWordWrap(true); st.s:SetWidth(196)
        x.steps[i] = st
    end
    local b = CreateFrame("Button", nil, x); b:SetHeight(30)
    b.bg = ns.RoundRect(b, 9, C.acc, "BACKGROUND", 0, 0)
    b.fs = ns.Font(b, 13, C.ink or { 0.11, 0.08, 0.08 }); b.fs:SetShadowColor(0, 0, 0, 0); b.fs:SetPoint("CENTER")
    b:SetScript("OnClick", function() if x.slot then Take(x.slot) end end)
    b:SetScript("OnEnter", function() b.bg:SetColor({ 1, 0.8, 0.85 }, 1) end)
    b:SetScript("OnLeave", function() b.bg:SetColor(C.acc, 1) end)
    x.go = b
    x.note = ns.Font(x, 11, BLUE); x.note:SetJustifyH("CENTER")
    x:Hide()
    return x
end
local function PaintExp(x, it)
    local steps = {}
    local v = it.via
    local land = v and v.node or it.n
    if not land.here then
        local r = RouteOf(land.slot)
        local mids = {}
        if r then for i = 2, #r.stops - 1 do mids[#mids + 1] = Short(r.stops[i].name) end end
        steps[#steps + 1] = { (L("%s까지 날기")):format(land.short),
            Clock(r and r.total or 0) .. "  ·  " .. Coin(land.cost) .. (#mids > 0 and ("  ·  " .. table.concat(mids, ", ") .. L(" 갈아타기")) or ""), C.acc }
    end
    if v and v.boat then
        local bt = v.boat
        if bt.pre > 20 then steps[#steps + 1] = { (L("%s 타는 곳까지 달리기")):format(bt.from), Meters(bt.preDist) .. "  ·  " .. Clock(bt.pre) .. "  ·  " .. bt.preDir .. L("쪽"), BLUE } end
        steps[#steps + 1] = { (L("%s 타고 %s까지")):format(bt.from, bt.to), L("기다리는 시간 포함 약 ") .. Clock(bt.t), { 0.75, 0.68, 1 } }
    end
    if v and not (v.boat and v.ground < 20) then
        steps[#steps + 1] = { ((land.here and not v.boat) and L("%s쪽으로 달리기") or L("내려서 %s쪽으로 달리기")):format(v.dir),
            Meters(v.dist) .. "  ·  " .. Clock(v.ground) .. ((v.path and #v.path > 0) and ("  ·  " .. table.concat(v.path, " → ") .. L(" 거쳐")) or ""), BLUE }
    end
    if v and v.fm then steps[#steps + 1] = { (L("%s 비행 지점 찍기")):format(v.title), L("다음부터는 바로 날아가요"), GOLD0 } end
    local y = -10
    for i, st in ipairs(x.steps) do
        local d = steps[i]
        if d then
            st.dot:ClearAllPoints(); st.dot:SetPoint("TOPLEFT", 10, y); st.dot:SetVertexColor(d[3][1], d[3][2], d[3][3], 1); st.num:SetText(i)
            st.t:ClearAllPoints(); st.t:SetPoint("TOPLEFT", 38, y - 2); st.t:SetWidth(210); st.t:SetText(d[1])
            local th = math.max(16, st.t:GetStringHeight() or 16)
            st.s:ClearAllPoints(); st.s:SetPoint("TOPLEFT", 38, y - 4 - th); st.s:SetText(d[2])
            local h = 6 + th + (st.s:GetStringHeight() or 12)
            if steps[i + 1] then st.bar:ClearAllPoints(); st.bar:SetPoint("TOP", st.dot, "BOTTOM", 0, -1); st.bar:SetHeight(h - 18); st.bar:Show() else st.bar:Hide() end
            st.dot:Show(); st.num:Show(); st.t:Show(); st.s:Show()
            y = y - h - 8
        else st.dot:Hide(); st.num:Hide(); st.t:Hide(); st.s:Hide(); st.bar:Hide() end
    end
    if land.here then
        x.go:Hide(); x.slot = nil
        x.note:ClearAllPoints(); x.note:SetPoint("TOPLEFT", 10, y - 2); x.note:SetPoint("RIGHT", -10, 0)
        x.note:SetText(v and L("여기서 바로 출발하세요") or L("여기서 할 일이에요")); x.note:Show()
        y = y - 22
    else
        x.note:Hide(); x.slot = land.slot
        x.go:ClearAllPoints(); x.go:SetPoint("TOPLEFT", 10, y - 2); x.go:SetPoint("RIGHT", -10, 0)
        x.go.fs:SetText((L("%s로 날아가기")):format(land.short)); x.go:Show()
        y = y - 40
    end
    x:SetHeight(-y + 6)
end

local function Build()
    local f = CreateFrame("Frame", "LeelUI_TaxiHelp", UIParent)
    f:SetSize(280, 420); f:SetFrameStrata("HIGH"); f:EnableMouse(true)
    Bg(f)
    f.head = ns.Font(f, 15, C.tx); f.head:SetPoint("TOPLEFT", 14, -13); f.head:SetText(L("어디로 갈까요?"))
    local eb = CreateFrame("EditBox", "LeelUI_TaxiSearch", f)
    eb:SetHeight(30); eb:SetPoint("TOPLEFT", 10, -38); eb:SetPoint("TOPRIGHT", -10, -38)
    eb:SetAutoFocus(false); eb:SetFontObject(ChatFontNormal); eb:SetTextInsets(28, 8, 0, 0)
    if ns.FONT then pcall(eb.SetFont, eb, ns.FONT, 13, "") end
    ns.RoundRect(eb, 9, { 0.16, 0.11, 0.12 }, "BACKGROUND", 0, 0)
    local mag = eb:CreateTexture(nil, "ARTWORK"); mag:SetTexture("Interface\\Common\\UI-Searchbox-Icon"); mag:SetSize(14, 14); mag:SetPoint("LEFT", 9, -1)
    mag:SetVertexColor(C.acc[1], C.acc[2], C.acc[3], 1)
    eb.ph = ns.Font(eb, 12.5, { 0.48, 0.42, 0.40 }); eb.ph:SetPoint("LEFT", 28, 0); eb.ph:SetText(L("지역 · 비행 지점 찾기"))
    eb:SetScript("OnTextChanged", function(self) self.ph:SetShown(self:GetText() == ""); f.selItem = nil; f.Refresh() end)
    eb:SetScript("OnEscapePressed", function(self) self:SetText(""); self:ClearFocus() end)
    eb:SetScript("OnEnterPressed", function(self) self:ClearFocus(); local it = f.items and f.items[1]; if it then f.Select(it) end end)
    f.eb = eb
    f.cap1 = ns.Font(f, 11, { 0.62, 0.55, 0.53 }); f.cap2 = ns.Font(f, 11, { 0.62, 0.55, 0.53 })
    f.rows = {}
    f.exp = BuildExp(f)
    f.more = CreateFrame("Button", nil, f); f.more:SetHeight(26)
    f.more.bg = ns.RoundRect(f.more, 8, { 1, 1, 1 }, "BACKGROUND", 0, 0); f.more.bg:SetColor({ 1, 1, 1 }, 0.04)
    f.more.fs = ns.Font(f.more, 11.5, { 0.66, 0.59, 0.57 }); f.more.fs:SetPoint("LEFT", 10, 0); f.more.fs:SetPoint("RIGHT", -10, 0); f.more.fs:SetJustifyH("LEFT"); f.more.fs:SetWordWrap(true)
    f.more:SetScript("OnClick", function() f.moreOpen = not f.moreOpen; f.Layout() end)
    f.foot = ns.Font(f, 10.5, { 0.48, 0.42, 0.40 }); f.foot:SetText(L("누르면 지도에 길 · 두 번 = 바로 출발"))
    f:Hide()

    function f.Select(it)
        if f.selItem == it then f.selItem = nil; Unhover(); HideVia(); f.Layout(); return end   -- 다시 누르면 접기
        f.selItem = it
        local land = it.via and it.via.node or it.n
        if land.here then Unhover() else Hover(land.slot) end
        pcall(DrawVia, it.via)
        f.Layout()
    end

    -- 줄 목록 만들기
    function f.Refresh()
        local q = Norm(eb:GetText())
        local items, hereItems = {}, {}
        local qz = QuestZones()
        if q ~= "" then
            for _, n in ipairs(nodes) do
                if not n.here and (Norm(n.name):find(q, 1, true) or Norm(n.zone):find(q, 1, true)) then
                    local r = RouteOf(n.slot)
                    items[#items + 1] = { n = n, title = n.short, t = r and r.total or 1e9, e = ZoneInfo(qz, n.zone) }
                end
            end
            ZoneId("")
            local have = {}
            for _, n in ipairs(nodes) do if n.zone then have[Norm(n.zone)] = true end end
            for _, z in ipairs(zoneList or {}) do
                if Norm(z.name):find(q, 1, true) and not have[Norm(z.name)] then
                    local v = Via(z.name)
                    if v and v.total < 1e8 then items[#items + 1] = { n = v.node, via = v, title = z.name, t = v.total, e = qz[Norm(z.name)] } end
                end
            end
            table.sort(items, function(a, b) return a.t < b.t end)
            while #items > 8 do table.remove(items) end
        else
            for _, n in ipairs(nodes) do
                local e = ZoneInfo(qz, n.zone)
                if e and e.done > 0 then          -- 반납할 것만 (받은 퀘는 안 보여줘요)
                    if n.here then hereItems[#hereItems + 1] = { n = n, here = true, title = n.short, t = 0, e = e }
                    else local r = RouteOf(n.slot); items[#items + 1] = { n = n, title = n.short, t = r and r.total or 1e9, e = e } end
                end
            end
            local others = {}
            for _, e in pairs(qz) do
                if not e.hit and e.title and e.done > 0 then
                    local v = Via(e.title)
                    if v then items[#items + 1] = { n = v.node, via = v, title = e.title, t = v.total, e = e }
                    else others[#others + 1] = e end
                end
            end
            table.sort(items, function(a, b) return a.t < b.t end)
            f.others = others
        end
        f.items, f.hereItems, f.searching = items, hereItems, q ~= ""
        -- 배지용 (지도에 있는 지점만)
        local ql = {}
        for _, it in ipairs(hereItems) do ql[#ql + 1] = { n = it.n, e = it.e } end
        for _, it in ipairs(items) do if it.e and not it.via then ql[#ql + 1] = { n = it.n, e = it.e } end end
        f.ql = ql
        f.Layout()
    end

    -- 줄 놓기 (고른 줄 아래에 단계 펼치기)
    function f.Layout()
        local y = -76
        local k = 0
        local function row(it)
            k = k + 1
            local r = f.rows[k]
            if not r then r = MakeRow(f); f.rows[k] = r end
            r.item = it
            r.name:SetText(it.title)
            local how, col = HowText(it)
            r.how:SetText(how); r.how:SetTextColor(col[1], col[2], col[3])
            r.sub:SetText(SubText(it))
            PaintSyms(r, it.e)
            local sel = (f.selItem == it)
            r.bg:SetColor(sel and C.acc or { 1, 1, 1 }, sel and 0.12 or 0)
            r:ClearAllPoints(); r:SetPoint("TOPLEFT", 8, y); r:SetPoint("RIGHT", -8, 0); r:Show()
            y = y - 46
            if sel then
                PaintExp(f.exp, it)
                f.exp:ClearAllPoints(); f.exp:SetPoint("TOPLEFT", 8, y); f.exp:SetPoint("RIGHT", -8, 0); f.exp:Show()
                y = y - f.exp:GetHeight() - 6
            end
        end
        f.exp:Hide()
        f.cap1:Hide(); f.cap2:Hide()
        if #f.hereItems > 0 then
            f.cap1:ClearAllPoints(); f.cap1:SetPoint("TOPLEFT", 14, y); f.cap1:SetText(L("여기 · ") .. f.hereItems[1].title); f.cap1:Show(); y = y - 16
            for _, it in ipairs(f.hereItems) do row(it) end
            y = y - 4
        end
        if #f.items > 0 and not f.searching then
            f.cap2:ClearAllPoints(); f.cap2:SetPoint("TOPLEFT", 14, y); f.cap2:SetText(L("가야 할 곳")); f.cap2:Show(); y = y - 16
        end
        for _, it in ipairs(f.items) do row(it) end
        if #f.items == 0 and #f.hereItems == 0 then
            f.cap2:ClearAllPoints(); f.cap2:SetPoint("TOPLEFT", 14, y - 4); f.cap2:SetText(f.searching and L("찾는 곳이 없어요") or L("이 지도에 퀘스트 있는 곳이 없어요")); f.cap2:Show(); y = y - 24
        end
        for i = k + 1, #f.rows do f.rows[i]:Hide(); f.rows[i].item = nil end
        -- 다른 대륙 (접기)
        local others = (not f.searching) and f.others or {}
        if #others > 0 then
            local txt
            if f.moreOpen then
                local parts = {}
                for _, e in ipairs(others) do
                    local tag = {}
                    if e.done > 0 then tag[#tag + 1] = "|cfff4c66a" .. (L("반납 %d")):format(e.done) .. "|r" end
                    parts[#parts + 1] = e.title .. " " .. table.concat(tag, " ")
                end
                txt = L("다른 대륙 · 던전") .. "  |TInterface\\Buttons\\Arrow-Up-Up:11:11:0:-3|t\n" .. table.concat(parts, "\n")
            else
                txt = (L("다른 대륙 · 던전 %d곳")):format(#others) .. "  |TInterface\\Buttons\\Arrow-Down-Up:11:11:0:-3|t"
            end
            f.more.fs:SetText(txt)
            local h = math.max(26, (f.more.fs:GetStringHeight() or 14) + 12)
            f.more:SetHeight(h)
            f.more:ClearAllPoints(); f.more:SetPoint("TOPLEFT", 8, y - 4); f.more:SetPoint("RIGHT", -8, 0); f.more:Show()
            y = y - h - 8
        else f.more:Hide() end
        f.foot:ClearAllPoints(); f.foot:SetPoint("TOPLEFT", 14, y - 6); y = y - 24
        f:SetHeight(-y + 4)
    end
    return f
end

-- 지도 배지: 퀘스트 있는 지점 옆에 작은 알약
-- 지도 배지 (A안): 반납 = 금빛 ? · 받은 퀘 = 분홍 ! · 핀 오른쪽 위에 작게 · 2개 이상이면 옆에 숫자
local GOLD = { 0.96, 0.78, 0.42 }
local function Sym(parent)
    local s = CreateFrame("Frame", nil, parent); s:SetSize(15, 15)
    s.edge = s:CreateTexture(nil, "BACKGROUND"); s.edge:SetTexture(ns.MEDIA .. "circle"); s.edge:SetAllPoints(); s.edge:SetVertexColor(0.11, 0.08, 0.09, 1)
    s.fill = s:CreateTexture(nil, "BORDER"); s.fill:SetTexture(ns.MEDIA .. "circle"); s.fill:SetPoint("TOPLEFT", 1.5, -1.5); s.fill:SetPoint("BOTTOMRIGHT", -1.5, 1.5)
    s.ch = s:CreateFontString(nil, "OVERLAY"); s.ch:SetFont(ns.NUM or ns.FONT, 11, ""); s.ch:SetPoint("CENTER", 0.5, 0); s.ch:SetTextColor(0.11, 0.08, 0.09)
    s.n = s:CreateFontString(nil, "OVERLAY"); s.n:SetFont(ns.NUM or ns.FONT, 10, "OUTLINE"); s.n:SetPoint("LEFT", s, "RIGHT", 0, 3)
    return s
end
local function Badge(i)
    local b = badges[i]
    if b then return b end
    b = CreateFrame("Frame", nil, UIParent); b:SetSize(40, 16); b:SetFrameStrata("HIGH"); b:EnableMouse(false)
    b.a = Sym(b); b.b = Sym(b)
    badges[i] = b
    return b
end
local function SetSym(s, ch, col, n)
    s.ch:SetText(ch); s.fill:SetVertexColor(col[1], col[2], col[3], 1)
    s.n:SetText(n > 1 and n or ""); s.n:SetTextColor(col[1], col[2], col[3])
    s:Show()
    return 15 + (n > 1 and (s.n:GetStringWidth() + 2) or 0)
end
local function HideBadges() for _, b in ipairs(badges) do b:Hide(); b:ClearAllPoints() end end
local function PaintBadges()
    HideBadges()
    if not (P and P.ql) then return end
    local k = 0
    for _, e in ipairs(P.ql) do
        local pin = (not e.missing) and PinOf(e.n.slot)
        if pin then
            k = k + 1
            local b = Badge(k)
            local x = 0
            b.a:Hide(); b.b:Hide()
            if e.e.done > 0 then
                b.a:ClearAllPoints(); b.a:SetPoint("LEFT", b, "LEFT", x, 0)
                x = x + SetSym(b.a, "?", GOLD, e.e.done) + 2
            end

            b:SetWidth(math.max(16, x))
            b:SetParent(pin); b:SetFrameStrata(pin:GetFrameStrata() or "HIGH"); b:SetFrameLevel((pin:GetFrameLevel() or 1) + 20)
            b:SetScale(1 / math.max(0.2, pin:GetEffectiveScale() / UIParent:GetEffectiveScale()))
            b:ClearAllPoints(); b:SetPoint("BOTTOMLEFT", pin, "TOPRIGHT", -6, -8)
            b:Show()
        end
    end
end

----------------------------------------------------------------------
-- 열기 · 닫기
----------------------------------------------------------------------
local PrepPaint   -- 아래 (C안 · 던전 길 갈 지점)
local function Open()
    if not On() then return end
    P = P or Build()
    wipe(routeCache)
    pcall(ReadNodes)
    if not test then pcall(function()
        -- 시험 모드용으로 이 대륙의 비행 지점 · 경로를 저장해 둬요
        if not (ns.db and nodes.cont) then return end
        local snap = { meta = { map = nodes.map, cont = nodes.cont }, nodes = {}, routes = {} }
        for _, nd in ipairs(nodes) do
            local w = NodeW(nd)
            snap.nodes[#snap.nodes + 1] = { slot = nd.slot, name = nd.name, short = nd.short, zone = nd.zone, cost = nd.cost, here = nd.here, w = w and w[1] and { w[1], w[2], w[3] } or nil }
            local r = not nd.here and RouteOf(nd.slot)
            if r then
                local st = {}
                for i, x in ipairs(r.stops) do st[i] = { name = x.name, t = x.t } end
                snap.routes[nd.slot] = { stops = st, total = r.total, guess = r.guess, slot = nd.slot }
            end
        end
        ns.db.taxiSnap = ns.db.taxiSnap or {}
        ns.db.taxiSnap[nodes.cont] = snap
    end) end
    P.selItem = nil; HideVia()
    if card then card:Hide() end
    P.eb:SetText("")
    local mf = MapFrame()
    P:ClearAllPoints()
    -- 지도 왼쪽에 자리가 없으면 (지도가 화면 왼쪽 끝) 오른쪽에 · 경로 카드는 판 아래로
    P.side = "left"
    if mf then
        local l = mf:GetLeft() or 0
        local sc = mf:GetEffectiveScale() / UIParent:GetEffectiveScale()
        if l * sc < 290 then
            P.side = "right"; P:SetPoint("TOPLEFT", mf, "TOPRIGHT", 10, -40)
        else
            P:SetPoint("TOPRIGHT", mf, "TOPLEFT", -10, -60)
        end
    else P:SetPoint("LEFT", UIParent, "LEFT", 40, 60) end
    P:SetClampedToScreen(true)
    local strata = test and "FULLSCREEN_DIALOG" or "HIGH"
    P:SetFrameStrata(strata); if card then card:SetFrameStrata(strata) end
    P:Show()
    pcall(P.Refresh)
    -- 새 비행 지도는 핀이 조금 늦게 깔려요
    C_Timer.After(0.15, function() if P:IsShown() then pcall(PaintBadges) end end)
    C_Timer.After(0.6, function() if P:IsShown() then pcall(PaintBadges) end end)
    C_Timer.After(0.3, function() if MapFrame() then pcall(PrepPaint) end end)
end
----------------------------------------------------------------------
-- C안 · 르엘 던전 「받으러 가는 길」: 비행 지도에서 갈 지점만 크게 · 나머지는 흐리게
--   갈 지점 = 던전 길 지금 단계의 비행 조각 도착지 (세계 좌표로 가장 가까운 아는 지점)
--   [다 보기] 를 누르면 이번에 연 동안은 흐림을 풀어요
----------------------------------------------------------------------
local LMM = "Interface\\AddOns\\LeelMap\\media\\"
local pf          -- 표시 틀 (갈 지점에 붙어요)
local pfState = {}
local function PrepDest()
    local G = _G.LeelDungeonPrep
    if not G then return end
    local ok, PR = pcall(G)
    if not (ok and type(PR) == "table" and PR.plan) then return end
    local p1 = PR.plan[PR.i]
    local fly
    for _, sg in ipairs((p1 and p1.segs) or {}) do if sg.kind == "fly" then fly = sg; break end end
    if not (fly and fly.to) then
        -- 비행 구간이 없는 단계: 왜 표시가 없는지 알려 주려고 (걸어가는 구간)
        local w = p1 and p1.segs and p1.segs[1]
        return nil, PR, (w and w.kind == "walk") and (w.short or "") or nil
    end
    local best, bd
    for _, nd in ipairs(nodes) do
        local w = NodeW(nd)
        if w and w[1] == fly.to.c and w[2] then
            local d = (w[2] - fly.to.x) ^ 2 + (w[3] - fly.to.y) ^ 2
            if not bd or d < bd then best, bd = nd, d end
        end
    end
    if best and bd < 400 * 400 and not best.here then return best, PR end
end
function PrepPaint()
    if pfState.off then return end
    local dest, PR, walk = PrepDest()
    -- 걸어가는 구간이면 지도 위에 한 줄 (표시가 빠진 게 아니라는 것)
    local MF = MapFrame()
    if walk and MF and not dest then
        if not pfState.note then
            local n = CreateFrame("Frame", nil, MF); n:SetFrameStrata("HIGH"); n:SetHeight(24)
            n.bg = n:CreateTexture(nil, "BACKGROUND"); n.bg:SetTexture("Interface\\Buttons\\WHITE8X8"); n.bg:SetAllPoints(); n.bg:SetVertexColor(0.1, 0.06, 0.07, 0.9)
            n.bar = n:CreateTexture(nil, "BORDER"); n.bar:SetTexture("Interface\\Buttons\\WHITE8X8"); n.bar:SetPoint("TOPLEFT"); n.bar:SetPoint("BOTTOMLEFT"); n.bar:SetWidth(3); n.bar:SetVertexColor(0.95, 0.7, 0.76, 1)
            n.t = n:CreateFontString(nil, "OVERLAY"); n.t:SetFont(ns.FONT, 11.5, ""); n.t:SetPoint("LEFT", 10, 0); n.t:SetTextColor(1, 0.84, 0.88)
            pfState.note = n
        end
        local n = pfState.note
        n:SetParent(MF); n:ClearAllPoints(); n:SetPoint("BOTTOM", MF, "BOTTOM", 0, 14)
        n.t:SetText(L("던전 준비 · 이 구간은 걸어가요") .. (walk ~= "" and (" (" .. walk .. ")") or "") .. " · " .. L("더 빠른 아는 비행 지점이 없어요"))
        n:SetWidth((n.t:GetStringWidth() or 200) + 22)
        n:Show()
    elseif pfState.note then pfState.note:Hide() end
    if not dest then
        if pf then pf:Hide() end
        for _, v in ipairs(pfState.veil or {}) do v:Hide() end
        pfState.dest = nil; return
    end
    local pin = PinOf(dest.slot)
    if not pin then return end
    pfState.dest = dest.slot
    -- 나머지 지점 흐리게: 핀 위에 어두운 동그라미를 덮어요 (게임이 핀 투명도를 다시 칠해도 그대로)
    pfState.veil = pfState.veil or {}
    local vi = 0
    for _, nd in ipairs(nodes) do
        local pn = PinOf(nd.slot)
        if pn and nd.slot ~= dest.slot and not nd.here then
            vi = vi + 1
            local v = pfState.veil[vi]
            if not v then
                v = CreateFrame("Frame", nil, UIParent); v:SetFrameStrata("FULLSCREEN_DIALOG"); v:EnableMouse(false)
                v.t = v:CreateTexture(nil, "ARTWORK"); v.t:SetTexture(ns.MEDIA .. "circle"); v.t:SetAllPoints(); v.t:SetVertexColor(0.16, 0.12, 0.08, 0.72)
                pfState.veil[vi] = v
            end
            local w = math.max(18, math.min(40, (pn:GetWidth() or 24) + 6))
            v:SetSize(w, w); v:ClearAllPoints(); v:SetPoint("CENTER", pn, "CENTER", 0, 0); v:Show()
        end
    end
    for i = vi + 1, #pfState.veil do pfState.veil[i]:Hide() end
    if not pf then
        pf = CreateFrame("Button", nil, UIParent)
        pf:SetFrameStrata("FULLSCREEN_DIALOG"); pf:SetSize(60, 60)
        pf.glow = pf:CreateTexture(nil, "BACKGROUND"); pf.glow:SetTexture(LMM .. "glow_soft"); pf.glow:SetBlendMode("ADD")
        pf.glow:SetPoint("CENTER"); pf.glow:SetSize(70, 70); pf.glow:SetVertexColor(1, 0.6, 0.72, 0.45)
        pf.ring = pf:CreateTexture(nil, "ARTWORK"); pf.ring:SetTexture(LMM .. "med_rim"); pf.ring:SetPoint("CENTER"); pf.ring:SetSize(46, 46)
        pf.ring:SetDesaturated(true); pf.ring:SetVertexColor(1, 0.72, 0.8, 1)
        -- 금테 단계 번호
        pf.bd = CreateFrame("Frame", nil, pf); pf.bd:SetSize(24, 24); pf.bd:SetPoint("CENTER", pf, "CENTER", 30, 6)
        pf.bdc = pf.bd:CreateTexture(nil, "ARTWORK"); pf.bdc:SetTexture(ns.MEDIA .. "circle"); pf.bdc:SetAllPoints(); pf.bdc:SetVertexColor(0.165, 0.11, 0.07, 1)
        pf.bdr = pf.bd:CreateTexture(nil, "OVERLAY"); pf.bdr:SetTexture(LMM .. "med_rim"); pf.bdr:SetPoint("TOPLEFT", -2, 2); pf.bdr:SetPoint("BOTTOMRIGHT", 2, -2)
        pf.n = ns.Font(pf.bd, 12, { 1, 0.906, 0.64 }); pf.n:SetPoint("CENTER", 0, 0)
        -- 이름 + 작은 글
        pf.t = ns.Font(pf, 15, { 1, 1, 1 }); pf.t:SetPoint("TOP", pf, "BOTTOM", 0, 2); pf.t:SetShadowColor(0.16, 0.1, 0.12, 1); pf.t:SetShadowOffset(1, -1)
        pf.s = ns.Font(pf, 11, { 1, 0.75, 0.82 }); pf.s:SetPoint("TOP", pf.t, "BOTTOM", 0, -2); pf.s:SetShadowColor(0, 0, 0, 1)
        -- [다 보기]
        pf.all = CreateFrame("Button", nil, pf); pf.all:SetSize(56, 18); pf.all:SetPoint("TOP", pf.s, "BOTTOM", 0, -4)
        pf.all.bg = pf.all:CreateTexture(nil, "BACKGROUND"); pf.all.bg:SetTexture(ns.MEDIA .. "pill22"); pf.all.bg:SetAllPoints(); pf.all.bg:SetVertexColor(0.1, 0.07, 0.07, 0.85)
        pf.all.t = ns.Font(pf.all, 11, { 0.85, 0.8, 0.78 }); pf.all.t:SetPoint("CENTER"); pf.all.t:SetText(L("다 보기"))
        pf.all:SetScript("OnClick", function()
            pfState.off = true; pf:Hide()
            for _, v in ipairs(pfState.veil or {}) do v:Hide() end
        end)
        pf:EnableMouse(false)   -- 지점 핀 클릭은 그대로 (이 틀이 가로막지 않게)
        local acc = 0
        pf:SetScript("OnUpdate", function(self, el)
            acc = acc + el
            local k = 1 + 0.08 * math.sin(GetTime() * 4)
            self.ring:SetSize(46 * k, 46 * k)
            if acc > 0.5 then acc = 0; pcall(PrepPaint) end   -- 지도 확대 · 이동 · 핀 다시 깔림
        end)
    end
    pf:ClearAllPoints(); pf:SetPoint("CENTER", pin, "CENTER", 0, 0)
    pf.n:SetText(PR.i)
    pf.t:SetText(dest.short or dest.name or "")
    pf.s:SetText((L("던전 길 · %s 가기 전")):format(PR.name or ""))
    pf:Show()
end
local function PrepClear()
    if pf then pf:Hide() end
    for _, v in ipairs(pfState.veil or {}) do v:Hide() end
    local keep, note = pfState.veil, pfState.note
    if note then note:Hide() end
    pfState = { veil = keep, note = note }
end

local function Close()
    Unhover(); HideVia(); PrepClear()
    if P then P:Hide(); P.eb:ClearFocus() end
    if card then card:Hide() end
    HideBadges()
end

local ev = CreateFrame("Frame")
ev:RegisterEvent("TAXIMAP_OPENED"); ev:RegisterEvent("TAXIMAP_CLOSED")
ev:SetScript("OnEvent", function(_, e)
    if e == "TAXIMAP_OPENED" then C_Timer.After(0.05, function() pcall(Open) end) else pcall(Close) end
end)

function ns.TaxiHelpToggle(v)
    if ns.db then ns.db.taxiHelp = v and true or false end
    if not v then pcall(Close) elseif MapFrame() then pcall(Open) end
end

SLASH_LEELTAXIHELP1 = "/르엘비행지도"; SLASH_LEELTAXIHELP2 = "/leeltaxi"
SlashCmdList.LEELTAXIHELP = function(msg)
    if msg and (msg:find("시험") or msg == "test") then
        if test then ns.TaxiHelpTestStop() else ns.TaxiHelpTestStart() end
        return
    end
    if msg and msg:find("진단") or msg == "diag" then
        local p = function(t) print("|cfff2b3c2[르엘 비행]|r " .. t) end
        pcall(ReadNodes)
        p("대륙 지도 " .. tostring(nodes.map) .. " · GetTaxiMapID " .. tostring(GetTaxiMapID and GetTaxiMapID()) .. " · 아는 지점 " .. #nodes)
        for _, nd in ipairs(nodes) do
            local w = nd.p and { WorldOf(nodes.map, nd.p[1], nd.p[2]) }
            p("  " .. nd.short .. " (" .. tostring(nd.zone) .. ") " .. (nd.p and ("%.2f,%.2f"):format(nd.p[1], nd.p[2]) or "위치 없음") .. " · 대륙 " .. tostring(w and w[1]))
        end
        local qz = QuestZones()
        for _, nd in ipairs(nodes) do ZoneInfo(qz, nd.zone) end
        for k, e in pairs(qz) do
            local cont = ZoneCenter(e.title or k)
            local vv = Via(e.title or k); local nr = vv and vv.node
            p("퀘 지역 " .. tostring(e.title) .. " 퀘" .. e.q .. " 반납" .. e.done .. (e.hit and " · 지점 있음" or (" · 지도 " .. tostring(ZoneId(e.title or k)) .. " 대륙 " .. tostring(cont) .. " → " .. (nr and nr.short or "없음"))))
        end
        return
    end
    local v = not On()
    ns.TaxiHelpToggle(v)
    print("|cfff2b3c2[르엘]|r " .. L("비행 지도 도우미") .. ": " .. (v and L("켬") or L("끔")))
end

----------------------------------------------------------------------
-- 시험 모드: 비행 조련사 없이 세계 지도(대륙) 위에서 판 · 배지 · 경로 카드 · 파란 길을 봐요
--   마지막으로 연 비행 지도(이 대륙)를 그대로 써요 · 한 번도 안 열었으면 세계 지도의 비행 지점으로 어림
----------------------------------------------------------------------
local function PlayerCont()
    if not (C_Map and C_Map.GetBestMapForUnit) then return end
    local m = C_Map.GetBestMapForUnit("player")
    for _ = 1, 6 do
        local info = m and C_Map.GetMapInfo(m)
        if not info then return end
        if info.mapType == 2 then return m end
        m = info.parentMapID
    end
end
function ns.TaxiHelpTestStop()
    if not test then return end
    test = nil
    pcall(Close)
    if ns.taxiTestWin and ns.taxiTestWin:IsShown() then ns.taxiTestWin:Hide() end
end
function ns.TaxiHelpTestStart()
    local p = function(t) print("|cfff2b3c2[르엘 비행]|r " .. t) end
    if InCombatLockdown() then p(L("전투 중에는 시험할 수 없어요")); return end
    local cont = PlayerCont()
    if not cont then p(L("대륙을 못 찾았어요")); return end
    local snap = ns.db and ns.db.taxiSnap and ns.db.taxiSnap[cont]
    local T = { meta = { map = cont, cont = cont }, nodes = {}, routes = {}, pins = {} }
    if snap then
        T.meta = snap.meta
        for _, nd in ipairs(snap.nodes) do T.nodes[#T.nodes + 1] = nd end
        for k, r in pairs(snap.routes) do T.routes[k] = r end
    elseif C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
        -- 비행 지도를 한 번도 안 열었으면: 세계 지도의 비행 지점 · 곧장 날아가는 어림 시간
        local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, cont)
        if ok and type(list) == "table" then
            local px, py
            local pm = C_Map.GetBestMapForUnit("player")
            local pp = pm and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(pm, "player")
            local pc
            if pp then pc, px, py = WorldOf(pm, pp:GetXY()) end
            for i, n in ipairs(list) do
                -- 내 진영 · 중립만 (같은 곳이 진영마다 따로 있어서 두 번 나오지 않게)
                local myF = (UnitFactionGroup("player") == "Horde") and 1 or 2
                local fOK = (n.faction == nil) or n.faction == 0 or n.faction == myF
                if n.name and n.position and fOK and (n.state == nil or n.state ~= 2) then
                    local c, wx, wy = WorldOf(cont, n.position:GetXY())
                    if c then T.nodes[#T.nodes + 1] = { slot = i, name = n.name, short = Short(n.name), zone = Zone(n.name), cost = 0, w = { c, wx, wy } } end
                end
            end
            -- 나와 가장 가까운 곳 = 출발
            local here, bd
            for _, nd in ipairs(T.nodes) do
                if px and nd.w[1] == pc then local d = (nd.w[2] - px) ^ 2 + (nd.w[3] - py) ^ 2; if not bd or d < bd then here, bd = nd, d end end
            end
            here = here or T.nodes[1]
            if here then
                here.here = true
                local spd = (ns.db and ns.db.flySpeed) or 20
                for _, nd in ipairs(T.nodes) do
                    if nd ~= here then
                        local t = math.sqrt((nd.w[2] - here.w[2]) ^ 2 + (nd.w[3] - here.w[3]) ^ 2) / spd
                        T.routes[nd.slot] = { stops = { { name = here.name }, { name = nd.name, t = t } }, total = t, guess = true, slot = nd.slot }
                    end
                end
            end
        end
    end
    if #T.nodes == 0 then p(L("이 대륙 비행 지점을 못 찾았어요 · 비행 조련사 지도를 한 번 열면 저장돼요")); return end
    -- 비행 지도 모양 시험 창: 대륙 지도 그림 + 가짜 비행 지점 핀
    local win = ns.taxiTestWin
    if not win then
        win = CreateFrame("Frame", "LeelUI_TaxiTestWin", UIParent)
        win:SetSize(600, 620); win:SetPoint("LEFT", UIParent, "LEFT", 20, 20)
        win:SetFrameStrata("HIGH"); win:EnableMouse(true); win:SetMovable(true); win:RegisterForDrag("LeftButton")
        win:SetScript("OnDragStart", win.StartMoving); win:SetScript("OnDragStop", win.StopMovingOrSizing)
        win:SetClampedToScreen(true)
        local rim = ns.RoundRect(win, 12, { 0.95, 0.70, 0.76 }, "BACKGROUND", 0, 0); rim:SetColor({ 0.95, 0.70, 0.76 }, 0.5)
        local bg = ns.RoundRect(win, 11, { 0.07, 0.05, 0.05 }, "BACKGROUND", 1, 1); bg:SetColor({ 0.07, 0.05, 0.05 }, 0.97)
        win.title = ns.Font(win, 13, C.tx); win.title:SetPoint("TOP", 0, -10)
        local x = CreateFrame("Button", nil, win); x:SetSize(22, 22); x:SetPoint("TOPRIGHT", -8, -6)
        x.fs = ns.Font(x, 16, C.acc); x.fs:SetPoint("CENTER"); x.fs:SetText("×")
        x:SetScript("OnClick", function() ns.TaxiHelpTestStop() end)
        win.map = CreateFrame("Frame", nil, win); win.map:SetPoint("TOPLEFT", 10, -34); win.map:SetPoint("BOTTOMRIGHT", -10, 10)
        win.map:SetClipsChildren(true)
        win.tiles = {}
        win:SetScript("OnHide", function() if test then ns.TaxiHelpTestStop() end end)
        ns.taxiTestWin = win
    end
    win.title:SetText(L("비행 지도 (시험)") .. " · " .. ((C_Map.GetMapInfo(cont) or {}).name or ""))
    -- 핀 자리 (대륙 지도 위 0~1)
    local spots = {}
    local x0, x1, y0, y1 = 1, 0, 1, 0
    for _, nd in ipairs(T.nodes) do
        if nd.w and C_Map.GetMapPosFromWorldPos then
            local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, nd.w[1], CreateVector2D(nd.w[2], nd.w[3]), cont)
            if ok and pos then
                local x, y = pos:GetXY()
                spots[#spots + 1] = { nd, x, y }
                x0, x1, y0, y1 = math.min(x0, x), math.max(x1, x), math.min(y0, y), math.max(y1, y)
            end
        end
    end
    -- 보이는 범위: 비행 지점들이 다 들어오게 확대 (여백 6%) · 창 비율에 맞춰 넓혀요
    local mw, mh = 580, 576
    local layers = C_Map.GetMapArtLayers and C_Map.GetMapArtLayers(cont)
    local L1 = layers and layers[1]
    local aw, ah = (L1 and L1.layerWidth) or 1000, (L1 and L1.layerHeight) or 667
    if x1 < x0 then x0, x1, y0, y1 = 0, 1, 0, 1 end
    local padx, pady = (x1 - x0) * 0.06 + 0.02, (y1 - y0) * 0.06 + 0.02
    x0, x1, y0, y1 = math.max(0, x0 - padx), math.min(1, x1 + padx), math.max(0, y0 - pady), math.min(1, y1 + pady)
    local vw, vh = (x1 - x0) * aw, (y1 - y0) * ah            -- 보이는 범위 (지도 그림 픽셀)
    local k = math.min(mw / vw, mh / vh)
    local cx, cy = (x0 + x1) / 2 * aw, (y0 + y1) / 2 * ah
    local ox, oy = mw / 2 - cx * k, mh / 2 - cy * k          -- 지도 그림 (0,0) 이 놓일 자리
    local sx, sy = aw * k, ah * k
    for _, t in ipairs(win.tiles) do t:Hide() end
    if L1 and L1.tileWidth then
        local tex = C_Map.GetMapArtLayerTextures and C_Map.GetMapArtLayerTextures(cont, 1) or {}
        local cols = math.ceil(L1.layerWidth / L1.tileWidth)
        local tw, th = L1.tileWidth * k, L1.tileHeight * k
        for i, fid in ipairs(tex) do
            local t = win.tiles[i]
            if not t then t = win.map:CreateTexture(nil, "BACKGROUND"); win.tiles[i] = t end
            local col, row = (i - 1) % cols, math.floor((i - 1) / cols)
            t:SetTexture(fid); t:SetSize(tw, th); t:ClearAllPoints()
            t:SetPoint("TOPLEFT", win.map, "TOPLEFT", ox + col * tw, -(oy + row * th)); t:Show()
        end
    end
    win.pins = win.pins or {}
    for _, f in ipairs(win.pins) do f:Hide() end
    for used, sp in ipairs(spots) do
        local nd, x, y = sp[1], sp[2], sp[3]
        local f = win.pins[used]
        if not f then
            f = CreateFrame("Frame", nil, win.map); f:SetSize(20, 20); f:SetFrameLevel(win.map:GetFrameLevel() + 5)
            f.t = f:CreateTexture(nil, "ARTWORK"); f.t:SetAllPoints()
            win.pins[used] = f
        end
        f.t:SetTexture(nd.here and "Interface\\TaxiFrame\\UI-Taxi-Icon-Green" or "Interface\\TaxiFrame\\UI-Taxi-Icon-White")
        f:ClearAllPoints(); f:SetPoint("CENTER", win.map, "TOPLEFT", ox + x * sx, -(oy + y * sy)); f:Show()
        T.pins[nd.slot] = f
    end
    win:Show()
    test = T
    p(snap and L("시험 모드: 마지막으로 연 비행 지도로 보여요 · 창을 닫으면 끝나요")
        or L("시험 모드: 세계 지도의 비행 지점으로 어림해요 (경유지 없이 곧장) · 창을 닫으면 끝나요"))
    C_Timer.After(0.1, function() pcall(Open) end)
end

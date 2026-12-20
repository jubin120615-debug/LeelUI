-- LeelUI / DungeonQuest.lua
-- 르엘 던전 오른쪽 칸 「퀘스트」 탭 (A안): 고른 던전의 퀘를 상태별로
--   받음(진행) · 받으러 가기(어디서) · 선행 퀘 필요 · 레벨 부족 · 지금은 못 받음 · 다 함
--   퀘 자료는 Questie가 켜져 있을 때 게임 안에서 그 자료를 읽어요 (복사하지 않음)
--   Questie가 없으면: 퀘스트 일지에서 이 던전 이름 묶음에 있는 퀘만
local ADDON, ns = ...
local L = function(s) return ns.L and ns.L(s) or s end
local GOLD = { 1, 0.82, 0 }
local DIM = { 0.62, 0.6, 0.57 }
local TXT = { 0.95, 0.93, 0.9 }

----------------------------------------------------------------------
-- Questie 자료 읽기 (모두 pcall · 실패하면 조용히 「받은 퀘만」)
----------------------------------------------------------------------
local function Mod(name)
    local QL = _G.QuestieLoader
    if not (QL and QL.ImportModule) then return end
    local ok, m = pcall(QL.ImportModule, QL, name)
    if ok and type(m) == "table" then return m end
end
local function QDB()
    local m = Mod("QuestieDB")
    if m and type(m.QueryQuestSingle) == "function" and type(m.QuestPointers) == "table" then return m end
end
local function Ready()
    local Q = _G.Questie
    if Q and Q.API and Q.API.isReady ~= nil then return Q.API.isReady and true or false end
    return QDB() ~= nil
end
local function QS(db, id, k)
    local ok, v = pcall(db.QueryQuestSingle, id, k)
    if ok then return v end
end
local function NS(db, id, k)
    if not db.QueryNPCSingle then return end
    local ok, v = pcall(db.QueryNPCSingle, id, k)
    if ok then return v end
end
local function OS(db, id, k)
    if not db.QueryObjectSingle then return end
    local ok, v = pcall(db.QueryObjectSingle, id, k)
    if ok then return v end
end

-- 던전 → 지역 번호 (Questie의 zoneOrSort): 고전 던전은 아는 번호 + 이름으로 한 번 더 찾기
local AREA_FIX = {
    ragefire = 2437, deadmines = 1581, wailingcaverns = 718, shadowfang = 209, blackfathom = 719, stockade = 717,
    razorfenkraul = 491, gnomeregan = 133, sm_graveyard = 796, sm_library = 796, sm_armory = 796, sm_cathedral = 796,
    razorfendowns = 722, uldaman = 1337, zulfarrak = 1176, maraudon = 2100, sunkentemple = 1477, blackrockdepths = 1584,
    lowerblackrock = 1583, upperblackrock = 1583, diremaul_east = 2557, diremaul_west = 2557, diremaul_north = 2557,
    scholomance = 2057, stratholme = 2017, stratholme_ud = 2017, moltencore = 2717, onyxia = 2159, blackwinglair = 2677,
    zulgurub = 1977, ruinsofahnqiraj = 3429, templeofahnqiraj = 3428, naxxramas = 3456,
}
-- Questie 가 그 던전 퀘를 다른 번호(바깥 지역 번호)로 묶어 둔 곳: 이름이 안 맞아도 빠지지 않게 같이 봐요
ns.DQ_AREA_ALT = {
    razorfenkraul = { 1717 }, uldaman = { 1517 }, zulfarrak = { 978 }, sunkentemple = { 1417 },
    gnomeregan = { 721 }, ruinsoflordaeron = { 153, 16611 },
}
local function Norm(s)
    if type(s) ~= "string" then return "" end
    return (s:lower():gsub("[%s%p]", ""))
end
local function AreaName(id)
    if C_Map and C_Map.GetAreaInfo then local ok, n = pcall(C_Map.GetAreaInfo, id); if ok and n then return n end end
end

-- 직업 · 전문기술 퀘(묶음이 지역이 아님)는 목표 자리로: 잡을 몹 · 주울 템을 떨구는 몹 · 물체가 사는 지역
local function IS(db, id, k)
    if not db.QueryItemSingle then return end
    local ok, v = pcall(db.QueryItemSingle, id, k)
    if ok then return v end
end
local function ObjAreas(db, id, set)
    local o = QS(db, id, "objectives")
    if type(o) ~= "table" then return end
    local function Spawns(sp)
        if type(set) == "function" then return set(sp) end
        if type(sp) == "table" then for a in pairs(sp) do set[a] = true end end
    end
    local function Npc(n) if n then Spawns(NS(db, n, "spawns")) end end
    if type(o[1]) == "table" then for _, c in pairs(o[1]) do if type(c) == "table" then Npc(c[1]) end end end
    if type(o[2]) == "table" then for _, c in pairs(o[2]) do if type(c) == "table" and c[1] then Spawns(OS(db, c[1], "spawns")) end end end
    if type(o[3]) == "table" then
        for _, c in pairs(o[3]) do
            if type(c) == "table" and c[1] then
                local nd = IS(db, c[1], "npcDrops")
                if type(nd) == "table" then local k = 0; for _, n in pairs(nd) do k = k + 1; if k > 30 then break end; Npc(n) end end
                local od = IS(db, c[1], "objectDrops")
                if type(od) == "table" then local k = 0; for _, ob in pairs(od) do k = k + 1; if k > 30 then break end; Spawns(OS(db, ob, "spawns")) end end
            end
        end
    end
    if type(o[5]) == "table" then
        for _, kc in pairs(o[5]) do if type(kc) == "table" and type(kc[1]) == "table" then for _, n in ipairs(kc[1]) do Npc(n) end end end
    end
end

-- 지역 번호 → 퀘 번호 목록 (Questie 전체를 한 번만 · 여러 프레임에 나눠서)
local byArea, building, built
local function BuildIndex(done)
    if built then return done and done() end
    if building then return end
    local db = QDB()
    if not db then return end
    building = true
    local idx = {}
    local co = coroutine.create(function()
        local n = 0
        for id in pairs(db.QuestPointers) do
            local z = QS(db, id, "zoneOrSort")
            if type(z) == "number" and z > 0 then
                local t = idx[z]; if not t then t = {}; idx[z] = t end
                t[#t + 1] = id
            elseif type(z) == "number" and z < 0 then
                -- 직업 · 전문기술 퀘: 목표가 있는 지역마다 (던전 퀘 「소랜루크 수정구」 같은 것)
                local set = {}
                ObjAreas(db, id, set)
                for a in pairs(set) do
                    local t = idx[a]; if not t then t = {}; idx[a] = t end
                    t[#t + 1] = id
                end
                n = n + 4
            end
            n = n + 1
            if n % 400 == 0 then coroutine.yield() end
        end
    end)
    local f = CreateFrame("Frame")
    f:SetScript("OnUpdate", function(self)
        local ok, err = coroutine.resume(co)
        if not ok or coroutine.status(co) == "dead" then
            self:SetScript("OnUpdate", nil)
            building = false
            if ok then byArea, built = idx, true end
            if done then done() end
        end
    end)
end

local areaOf = {}
local function DungeonInfo(key)
    local LD = _G.LeelMapDungeonData or (ns.LD and ns.LD())
    if LD then for _, d in ipairs(LD.dungeons) do if d.key == key then return d end end end
end
local function AreasFor(key)
    if areaOf[key] then return areaOf[key] end
    local out, seen = {}, {}
    local function Add(a) if a and not seen[a] then seen[a] = true; out[#out + 1] = a end end
    Add(AREA_FIX[key])
    for _, a in ipairs(ns.DQ_AREA_ALT[key] or {}) do Add(a) end
    local d = DungeonInfo(key)
    if d and byArea then
        local want = {}
        for _, nm in ipairs({ d.ko, d.en }) do
            if type(nm) == "string" then
                want[Norm(nm)] = true
                local base = nm:match("^(.-)%s+%-%s+") or nm:match("^(.-)%s*%(")
                if base then want[Norm(base)] = true end
                local base2 = nm:match("^(.-):")
                if base2 then want[Norm(base2)] = true end
            end
        end
        for a in pairs(byArea) do
            local n = AreaName(a)
            if n and want[Norm(n)] then Add(a) end
        end
    end
    if byArea then areaOf[key] = out end
    return out
end

----------------------------------------------------------------------
-- 퀘 하나의 상태
----------------------------------------------------------------------
-- 종족 묶음 숫자가 32비트를 넘어요 (포에버 새 종족 = 33번째 자리 이상): 위 · 아래로 나눠서 견줘요
--   그냥 bit.band 로 하면 위쪽이 잘려서 「내 종족 퀘가 아님」으로 잘못 걸러졌어요 (호드 전용 던전 퀘가 통째로 빠짐)
local function Band(a, b)
    if not (bit and bit.band and type(a) == "number" and type(b) == "number") then return 0 end
    local W = 4294967296
    local lo = bit.band(a % W, b % W)
    local hi = bit.band(math.floor(a / W), math.floor(b / W))
    return (hi ~= 0 or lo ~= 0) and 1 or 0
end
local function MyBits()
    local _, _, race = UnitRace("player")
    local _, _, cls = UnitClass("player")
    return race and 2 ^ (race - 1) or 0, cls and 2 ^ (cls - 1) or 0
end
local function Done(id)
    if C_QuestLog and C_QuestLog.IsQuestFlaggedCompleted then local ok, v = pcall(C_QuestLog.IsQuestFlaggedCompleted, id); if ok and v ~= nil then return v end end
    if IsQuestFlaggedCompleted then return IsQuestFlaggedCompleted(id) end
    local Q = _G.Questie
    return Q and Q.db and Q.db.char and Q.db.char.complete and Q.db.char.complete[id] and true or false
end
local function InLog(id)
    if C_QuestLog and C_QuestLog.GetLogIndexForQuestID then
        local i = C_QuestLog.GetLogIndexForQuestID(id)
        return i and i > 0
    end
    if GetQuestLogIndexByID then local i = GetQuestLogIndexByID(id); return i and i > 0 end
end
local function Progress(id)
    local have, need = 0, 0
    if C_QuestLog and C_QuestLog.GetQuestObjectives then
        for _, o in ipairs(C_QuestLog.GetQuestObjectives(id) or {}) do
            need = need + 1; if o.finished then have = have + 1 end
        end
    end
    local comp = C_QuestLog and C_QuestLog.IsComplete and C_QuestLog.IsComplete(id)
    return have, need, comp
end
local function Title(db, id)
    local t = C_QuestLog and C_QuestLog.GetTitleForQuestID and C_QuestLog.GetTitleForQuestID(id)
    if (not t or t == "") and C_QuestLog and C_QuestLog.RequestLoadQuestByID then pcall(C_QuestLog.RequestLoadQuestByID, id) end
    if (not t or t == "") and db then t = QS(db, id, "name") end
    return t or ("#" .. id)
end
-- 같은 이름 연퀘 번호: 「고대 신들에 대한 충성」 1/2 · 2/2 (이름이 같은 앞 · 뒤 퀘가 있을 때만)
local tagCache = {}
local Chain   -- 아래에서 채워요 (선행 퀘 사슬)
local function SameTag(db, id)
    if tagCache[id] ~= nil then return tagCache[id] or nil end
    local t = Title(db, id)
    if t:sub(1, 1) == "#" then return end
    local function Pre(q)
        for _, k in ipairs({ "preQuestSingle", "preQuestGroup" }) do
            local ps = QS(db, q, k)
            if type(ps) == "table" then for _, p in ipairs(ps) do if Title(db, p) == t then return p end end end
        end
    end
    local idx, cur, seen, preds = 1, id, { [id] = true }, {}
    for _ = 1, 8 do
        local p = Pre(cur)
        if not p or seen[p] then break end
        seen[p] = true; idx = idx + 1; cur = p
        table.insert(preds, 1, p)
    end
    local total; total, cur = idx, id
    for _ = 1, 8 do
        local nx = QS(db, cur, "nextQuestInChain")
        if type(nx) ~= "number" or nx <= 0 or seen[nx] or Title(db, nx) ~= t then break end
        seen[nx] = true; total = total + 1; cur = nx
    end
    local r = total > 1 and (idx .. "/" .. total) or false
    tagCache[id] = r
    -- 앞 퀘들도 같은 번호로 (Questie에 「다음 퀘」가 없을 때)
    if r then for i, p in ipairs(preds) do tagCache[p] = i .. "/" .. total end end
    return r or nil
end
local function TitleT(db, id)
    local tg = SameTag(db, id)
    return Title(db, id) .. (tg and (" " .. tg) or "")
end

-- 퀘 준 사람 · 자리: { name, area, x, y, inDungeon, item }
local function Starter(db, id, areas, sbOver)
    local sb = sbOver or QS(db, id, "startedBy")
    if type(sb) ~= "table" then return end
    local inD = {}
    for _, a in ipairs(areas) do inD[a] = true end
    local function FromSpawns(name, spawns)
        if type(spawns) ~= "table" then return { name = name } end
        local best
        for area, pts in pairs(spawns) do
            if type(pts) == "table" and pts[1] then
                local p = pts[1]
                local e = { name = name, area = area, x = p[1], y = p[2], inDungeon = inD[area] or false }
                if not best or (best.inDungeon and not e.inDungeon) then best = e end
            end
        end
        return best or { name = name }
    end
    local npc = type(sb[1]) == "table" and sb[1][1]
    if npc then
        local nm
        if db.GetNPC then local ok, o = pcall(db.GetNPC, db, npc); if ok and type(o) == "table" then nm = o.name end end
        nm = nm or NS(db, npc, "name")
        return FromSpawns(nm, NS(db, npc, "spawns"))
    end
    local obj = type(sb[2]) == "table" and sb[2][1]
    if obj then return FromSpawns(OS(db, obj, "name"), OS(db, obj, "spawns")) end
    local item = type(sb[3]) == "table" and sb[3][1]
    if item then
        local f = (C_Item and C_Item.GetItemInfo) or GetItemInfo
        local ok, n = pcall(f, item)
        return { item = item, name = ok and n or nil }
    end
end

-- 상대 진영 퀘: 종족 제한이 비어 있어도, 주는 NPC가 상대 진영 편이면 못 받아요 (다르나서스의 「타엘리드 찾기」 등)
local function OtherFaction(db, id)
    if ns.db and ns.db.dqFacDbg then ns.db.dqFacDbg = nil end   -- 예전 점검 기록 치우기
    local sb = QS(db, id, "startedBy")
    local npc = type(sb) == "table" and type(sb[1]) == "table" and sb[1][1]
    if not npc then return false end
    local horde = UnitFactionGroup("player") == "Horde"
    -- 먼저 자리: NPC가 상대 진영 수도 · 시작 지역에만 있으면 못 받아요
    --   (Questie 자료에 진영이 「둘 다」로 적힌 NPC가 있어요 · 다르나서스의 「타엘리드 찾기」)
    local enemy = horde and { [1519] = 1, [1537] = 1, [1657] = 1, [141] = 1, [1] = 1, [12] = 1 }
        or { [1637] = 1, [1638] = 1, [1497] = 1, [14] = 1, [215] = 1, [85] = 1 }
    local sp = NS(db, npc, "spawns")
    if type(sp) == "table" then
        local any, all = false, true
        for area in pairs(sp) do any = true; if not enemy[area] then all = false end end
        if any and all then return true end
    end
    local fr = NS(db, npc, "friendlyToFaction")
    if type(fr) == "string" and fr ~= "" then return not fr:find(horde and "H" or "A", 1, true) end
    return false
end
local SORT = { log = 1, get = 2, item = 3, pre = 4, lvl = 5, no = 6, done = 7 }
-- 우두머리 번호 (르엘 지도 경로와 같은 순서) · 이름(ko/en)으로 찾기
local function BossNum(key, name)
    if type(name) ~= "string" or name == "" then return end
    local LD = _G.LeelMapDungeonData
    local route = LD and LD.routes and LD.routes[key]
    if not route then return end
    local want = Norm(name)
    local n = 0
    for _, st in ipairs(route.stops or {}) do
        if st[1] == "boss" then
            n = n + 1
            if Norm(st[5]) == want or Norm(st[6]) == want then return n, st[5] end
        end
    end
end
-- 던전 안에서 받는 퀘: 어디쯤 (템을 떨구는 우두머리 · 퀘 주는 NPC가 우두머리면 그 번호)
local function Inside(db, key, e)
    local f = e.from
    if not f then return false end
    if f.item then
        local nd = IS and IS(db, f.item, "npcDrops")
        local names, best = {}, nil
        if type(nd) == "table" then
            local k = 0
            for _, npc in pairs(nd) do
                k = k + 1; if k > 12 then break end
                local nm
                if db.GetNPC then local ok, o = pcall(db.GetNPC, db, npc); if ok and type(o) == "table" then nm = o.name end end
                nm = nm or NS(db, npc, "name")
                if nm then
                    names[#names + 1] = nm
                    local bn, bk = BossNum(key, nm)
                    if bn and not best then best = { bn, bk or nm } end
                end
            end
        end
        if best then e.boss, e.bossName = best[1], best[2]
        elseif names[1] then e.dropBy = names[1] end
        return true
    end
    if f.inDungeon then
        local bn, bk = BossNum(key, f.name)
        if bn then e.boss, e.bossName = bn, bk end
        return true
    end
    return false
end
-- 이 던전 퀘 목록 (정렬됨) · 못 읽으면 nil, 이유
local function List(key)
    local db = QDB()
    if not db then return nil, _G.QuestieLoader and "wait" or "noquestie" end
    if not Ready() then return nil, "wait" end
    if not built then BuildIndex(function() if ns.DungeonRepaint then ns.DungeonRepaint() end end); return nil, "build" end
    local areas = AreasFor(key)
    if #areas == 0 then return {}, "noarea" end
    local Corr = Mod("QuestieCorrections")
    local hidden = Corr and Corr.hiddenQuests
    local rb, cb = MyBits()
    local lv = UnitLevel("player") or 1
    local out, seenQ = {}, {}
    for _, a in ipairs(areas) do
        for _, id in ipairs(byArea[a] or {}) do
            local skip = (hidden and hidden[id]) or seenQ[id]
            seenQ[id] = true
            local races = QS(db, id, "requiredRaces")
            if not skip and type(races) == "number" and races > 0 and rb > 0 and Band(races, rb) == 0 then skip = true end
            local cls = QS(db, id, "requiredClasses")
            if not skip and type(cls) == "number" and cls > 0 and cb > 0 and Band(cls, cb) == 0 then skip = true end
            if not skip and not InLog(id) and not Done(id) and OtherFaction(db, id) then skip = true end
            if not skip then
                local e = { id = id, title = TitleT(db, id) }
                local req = QS(db, id, "requiredLevel") or 0
                e.req = req
                e.qlv = QS(db, id, "questLevel")
                if Done(id) then e.st = "done"
                elseif InLog(id) then
                    e.st = "log"; e.have, e.need, e.comp = Progress(id)
                else
                    -- 선행 퀘
                    local pre
                    local ps = QS(db, id, "preQuestSingle")
                    if type(ps) == "table" and #ps > 0 then
                        local any = false
                        for _, p in ipairs(ps) do if Done(p) then any = true end end
                        if not any then pre = ps[1] end
                    end
                    local pg = QS(db, id, "preQuestGroup")
                    if not pre and type(pg) == "table" then
                        for _, p in ipairs(pg) do if not Done(p) then pre = p; break end end
                    end
                    if pre then e.st = "pre"; e.pre = pre; e.preTitle = TitleT(db, pre)
                    elseif req > lv then e.st = "lvl"
                    else
                        local ok, doable = true, true
                        if db.IsDoable then ok, doable = pcall(db.IsDoable, id) end
                        e.st = (ok and doable == false) and "no" or "get"
                    end
                    e.from = Starter(db, id, areas)
                    -- 템으로 시작하는 퀘 (던전에서 떨어지는 쪽지 등): Questie는 「못 받음」이라 하지만 템을 주우면 받아요
                    if (e.st == "no" or e.st == "get") and e.from and e.from.item then e.st = "item" end
                end
                out[#out + 1] = e
            end
        end
    end
    -- 같은 퀘의 진영별 판 (서로 「하나만」): 내 종족용이 있으면 누구나용은 빼요 (「국가 기밀」이 두 번 나오지 않게)
    do
        local have = {}
        for _, e in ipairs(out) do have[e.id] = e end
        local keep = {}
        for _, e in ipairs(out) do
            local drop = false
            local ex = QS(db, e.id, "exclusiveTo")
            if type(ex) == "table" and e.st ~= "log" and e.st ~= "done" then
                local mine = type(QS(db, e.id, "requiredRaces")) == "number" and QS(db, e.id, "requiredRaces") > 0
                for _, o in ipairs(ex) do
                    local oe = have[o]
                    if oe and not oe.dropped and Title(db, o) == Title(db, e.id) then
                        local omine = type(QS(db, o, "requiredRaces")) == "number" and QS(db, o, "requiredRaces") > 0
                        if oe.st == "log" or oe.st == "done" or (omine and not mine) or (omine == mine and o < e.id) then drop = true end
                    end
                end
            end
            if drop then e.dropped = true else keep[#keep + 1] = e end
        end
        out = keep
    end
    for _, e in ipairs(out) do e.title = TitleT(db, e.id) end
    -- 던전 안에서 받는 퀘 (받음 · 다 함은 빼고)
    for _, e in ipairs(out) do
        if e.st ~= "log" and e.st ~= "done" then
            local ok, v = pcall(Inside, db, key, e)
            e.inside = ok and v or false
        end
    end
    table.sort(out, function(a, b)
        local ia, ib = a.inside and 1 or 0, b.inside and 1 or 0
        if ia ~= ib then return ia < ib end
        if a.inside and b.inside and (a.boss or 99) ~= (b.boss or 99) then return (a.boss or 99) < (b.boss or 99) end
        if SORT[a.st] ~= SORT[b.st] then return SORT[a.st] < SORT[b.st] end
        if (a.req or 0) ~= (b.req or 0) then return (a.req or 0) < (b.req or 0) end
        return a.id < b.id
    end)
    return out
end

-- Questie 없이: 퀘스트 일지에서 이 던전 이름 묶음
local function LogOnly(key)
    local d = DungeonInfo(key)
    if not d then return {} end
    local want = { [Norm(d.ko)] = true, [Norm(d.en)] = true }
    local base = d.ko and (d.ko:match("^(.-)%s+%-%s+") or d.ko:match("^(.-)%s*%("))
    if base then want[Norm(base)] = true end
    local out, head = {}, nil
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) then return out end
    for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info = C_QuestLog.GetInfo(i)
        if info then
            if info.isHeader then head = Norm(info.title)
            elseif head and want[head] and info.questID then
                local e = { id = info.questID, title = info.title, st = "log" }
                e.have, e.need, e.comp = Progress(info.questID)
                out[#out + 1] = e
            end
        end
    end
    return out
end

----------------------------------------------------------------------
-- 지도 표시 (게임 웨이포인트)
----------------------------------------------------------------------
-- 퀘 받는 곳 르엘 핀 (A): 분홍 고리 + 금색 「!」 + 이름 카드 · 게임 노란 마름모는 지도에서 숨겨요
local qpin
local function PinFrame()
    local W = _G.WorldMapFrame
    local child = W and W.ScrollContainer and W.ScrollContainer.Child
    if not child then return end
    if qpin and qpin.f then return qpin.f end
    local U = ns.DUI
    -- 지도 판(child) 위 다른 그림(르엘 지도 던전 표시 등)에 가리지 않게: 지도 틀 위 덮개에 그려요 (틀 밖은 잘려요)
    local ov = CreateFrame("Frame", nil, W.ScrollContainer)
    ov:SetAllPoints(W.ScrollContainer)
    pcall(ov.SetClipsChildren, ov, true)
    ov:SetFrameLevel(math.min(W.ScrollContainer:GetFrameLevel() + 90, 9000))
    local f = CreateFrame("Frame", nil, ov)
    f:SetSize(44, 44)
    local C = "Interface\\AddOns\\LeelMap\\media\\circle"
    f.glow = f:CreateTexture(nil, "BACKGROUND"); f.glow:SetTexture(C); f.glow:SetSize(50, 50); f.glow:SetPoint("CENTER"); f.glow:SetVertexColor(0.95, 0.7, 0.76, 0.3); f.glow:SetBlendMode("ADD")
    f.ring = f:CreateTexture(nil, "BORDER"); f.ring:SetTexture(C); f.ring:SetSize(34, 34); f.ring:SetPoint("CENTER"); f.ring:SetVertexColor(0.95, 0.7, 0.76, 1)
    f.core = f:CreateTexture(nil, "ARTWORK"); f.core:SetTexture(C); f.core:SetSize(26, 26); f.core:SetPoint("CENTER"); f.core:SetVertexColor(0.165, 0.063, 0.094, 1)
    f.ex = f:CreateFontString(nil, "OVERLAY"); f.ex:SetFont(ns.FONT or STANDARD_TEXT_FONT, 17, "OUTLINE"); f.ex:SetPoint("CENTER", 0, 0); f.ex:SetTextColor(1, 0.85, 0.42); f.ex:SetText("!")
    -- 이름 카드
    local cd = CreateFrame("Frame", nil, f); cd:SetPoint("LEFT", f, "RIGHT", 2, 0); cd:SetHeight(36)
    cd.bg = cd:CreateTexture(nil, "BACKGROUND"); cd.bg:SetTexture("Interface\\Buttons\\WHITE8X8"); cd.bg:SetAllPoints(); cd.bg:SetVertexColor(0.08, 0.055, 0.04, 0.92)
    cd.bar = cd:CreateTexture(nil, "BORDER"); cd.bar:SetTexture("Interface\\Buttons\\WHITE8X8"); cd.bar:SetPoint("TOPLEFT"); cd.bar:SetPoint("BOTTOMLEFT"); cd.bar:SetWidth(3); cd.bar:SetVertexColor(0.95, 0.7, 0.76, 1)
    cd.t = (U and U.Font) and U.Font(cd, 12.5, { 1, 0.85, 0.42 }) or cd:CreateFontString(nil, "OVERLAY", "GameFontNormal")
    cd.t:SetPoint("TOPLEFT", 10, -5)
    cd.s = (U and U.Font) and U.Font(cd, 10.5, { 0.8, 0.75, 0.66 }) or cd:CreateFontString(nil, "OVERLAY", "GameFontHighlightSmall")
    cd.s:SetPoint("TOPLEFT", 10, -20)
    f.card = cd
    local ph = 0
    f:SetScript("OnUpdate", function(self, el)
        ph = ph + el
        self.glow:SetAlpha(0.12 + 0.18 * (0.5 + 0.5 * math.sin(ph * 2.4)))
    end)
    -- 지도가 떠 있는 동안 자리 · 지역 바뀜 따라가기 (핀이 숨어 있어도 돌아요)
    local drv = CreateFrame("Frame", nil, W)
    local acc = 0
    local lastSc
    drv:SetScript("OnUpdate", function(_, el)
        acc = acc + el
        local sc = W.ScrollContainer.GetCanvasScale and W.ScrollContainer:GetCanvasScale()
        if sc ~= lastSc then lastSc = sc; acc = 1 end   -- 확대 · 축소 중엔 매 화면
        if acc < 0.1 then return end
        acc = 0
        if qpin and qpin.p then pcall(ns.DQPinDraw) end
    end)
    qpin = qpin or {}
    qpin.f = f
    return f
end
function ns.DQPinDraw()
    local W = _G.WorldMapFrame
    local f = qpin and qpin.f
    if not f then return end
    local P = qpin.p
    if not (P and W and W:IsShown()) then f:Hide(); return end
    -- 퀘를 받았으면 끝
    if P.id and (InLog(P.id) or Done(P.id)) then qpin.p = nil; f:Hide(); return end
    local m = W.GetMapID and W:GetMapID()
    local x, y
    if m == P.ui then x, y = P.x / 100, P.y / 100
    elseif m then
        P.proj = P.proj or {}
        local c = P.proj[m]
        if c == nil then
            c = false
            local ok, wc, wp = pcall(C_Map.GetWorldPosFromMapPos, P.ui, CreateVector2D(P.x / 100, P.y / 100))
            if ok and wc and wp then
                local ok2, _, v = pcall(C_Map.GetMapPosFromWorldPos, wc, wp, m)
                if ok2 and v and v.x and v.x >= 0 and v.x <= 1 and v.y >= 0 and v.y <= 1 then c = { v.x, v.y } end
            end
            P.proj[m] = c
        end
        if c then x, y = c[1], c[2] end
    end
    if not x then f:Hide(); return end
    local child = W.ScrollContainer.Child
    local cw, ch = child:GetSize()
    local sc = (W.ScrollContainer.GetCanvasScale and W.ScrollContainer:GetCanvasScale()) or 1
    if not sc or sc <= 0 then sc = 1 end
    f:ClearAllPoints(); f:SetPoint("CENTER", child, "TOPLEFT", x * cw * sc, -y * ch * sc)
    f.card:SetShown(m == P.ui)
    f:Show()
end
local function PinSet(e, ui, f)
    local fr = PinFrame()
    if not fr then return end
    qpin.p = { ui = ui, x = f.x, y = f.y, id = e.id }
    fr.card.t:SetText(e.title or "?")
    fr.card.s:SetText((f.name or "") .. (" · %.0f, %.0f"):format(f.x, f.y))
    fr.card:SetWidth(math.max(fr.card.t:GetStringWidth() or 60, fr.card.s:GetStringWidth() or 60) + 20)
    local W = _G.WorldMapFrame
    if W and not qpin.hooked then
        qpin.hooked = true
        W:HookScript("OnShow", function() if ns.DQPinDraw then ns.DQPinDraw() end end)
    end
end

local function Waypoint(e)
    local f = e.from
    if not (f and f.area and f.x) then return false end
    local ZD = Mod("ZoneDB")
    local ui
    if ZD and ZD.GetUiMapIdByAreaId then local ok, v = pcall(ZD.GetUiMapIdByAreaId, ZD, f.area); if ok then ui = v end end
    local an = AreaName(f.area) or "?"
    if ui and C_Map and C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(ui) and UiMapPoint then
        -- 게임 목표 지점(노란 마름모)은 안 꽂아요 · 르엘 핀만 · 예전에 르엘이 꽂아 둔 마름모가 남아 있으면 치워요
        if C_Map.GetUserWaypoint and C_Map.ClearUserWaypoint then
            local ok, wp = pcall(C_Map.GetUserWaypoint)
            local old = qpin and qpin.p
            if ok and wp and wp.position then
                local function Near(m, x, y) return wp.uiMapID == m and math.abs(wp.position.x - x / 100) < 0.003 and math.abs(wp.position.y - y / 100) < 0.003 end
                if Near(ui, f.x, f.y) or (old and Near(old.ui, old.x, old.y)) then pcall(C_Map.ClearUserWaypoint) end
            end
        end
        print(("|cfff2b3c2[" .. L("르엘 던전") .. "]|r " .. L("지도에 표시했어요") .. " · %s · %s (%.0f, %.0f)"):format(e.title, an, f.x, f.y))
        -- 큰 지도를 그 지역으로 열어서 받는 자리를 바로 보여 줘요
        local function OpenMap()
            local wm = _G.WorldMapFrame
            if not wm then return end
            if not wm:IsShown() then
                if _G.OpenWorldMap then pcall(_G.OpenWorldMap, ui) elseif _G.ToggleWorldMap then _G.ToggleWorldMap() end
            end
            if wm.SetMapID then pcall(wm.SetMapID, wm, ui) end
        end
        pcall(PinSet, e, ui, f)
        if ns.DungeonMapPeek then ns.DungeonMapPeek(OpenMap) else OpenMap() end
        if ns.DQPinDraw then C_Timer.After(0.05, function() pcall(ns.DQPinDraw) end) end
    else
        print(("|cfff2b3c2[" .. L("르엘 던전") .. "]|r %s · %s (%.0f, %.0f)"):format(e.title, an, f.x, f.y))
    end
    return true
end

----------------------------------------------------------------------
-- 그리기
----------------------------------------------------------------------
local CHIP = {
    log  = { "받음", { 0.13, 0.25, 0.16 }, { 0.55, 0.89, 0.65 } },
    get  = { "받으러 가기", { 0.29, 0.22, 0.09 }, { 1, 0.85, 0.42 } },
    item = { "템 줍기", { 0.27, 0.2, 0.1 }, { 0.95, 0.75, 0.45 } },
    inside = { "던전 안", { 0.18, 0.13, 0.27 }, { 0.8, 0.7, 0.96 } },
    pre  = { "선행 퀘 필요", { 0.23, 0.16, 0.25 }, { 0.84, 0.7, 0.95 } },
    lvl  = { "레벨 부족", { 0.25, 0.13, 0.13 }, { 0.95, 0.6, 0.6 } },
    no   = { "지금은 못 받음", { 0.18, 0.18, 0.18 }, { 0.7, 0.7, 0.7 } },
    done = { "다 함", { 0.16, 0.16, 0.16 }, { 0.55, 0.55, 0.55 } },
}
local RH = 38
local qb, qscroll = nil, 0
local qd, selQ        -- 오른쪽 「자세히」 칸 · 고른 퀘
local DW = 330

local function Build(bb)
    local U = ns.DUI
    qb = CreateFrame("Frame", nil, bb)
    qb:SetPoint("TOPLEFT", 6, -34); qb:SetPoint("BOTTOMRIGHT", -(DW + 16), 40)
    -- 오른쪽: 고른 퀘 자세히 (연퀘 사슬 · 받는 곳 · 할 일 · 지도)
    qd = CreateFrame("Frame", nil, bb)
    qd:SetPoint("TOPRIGHT", -8, -34); qd:SetPoint("BOTTOMRIGHT", -8, 40); qd:SetWidth(DW)
    U.Box(qd, { 0.06, 0.05, 0.04 }, { 0.3, 0.24, 0.15 }, 1, 1)
    qd.h = U.Font(qd, 14, GOLD); qd.h:SetPoint("TOPLEFT", 10, -10); qd.h:SetWidth(DW - 20); qd.h:SetWordWrap(true); qd.h:SetJustifyH("LEFT")
    qd.m = U.Font(qd, 10.5, { 0.6, 0.55, 0.45 }); qd.m:SetWidth(DW - 20); qd.m:SetWordWrap(true); qd.m:SetJustifyH("LEFT")
    qd.secs, qd.lines = {}, {}
    for i = 1, 3 do local f = U.Font(qd, 11, { 0.91, 0.79, 0.54 }); f:SetJustifyH("LEFT"); qd.secs[i] = f end
    qd.vl = U.Tex(qd, "BORDER", { 0.42, 0.34, 0.21 }, 1); qd.vl:SetWidth(2)
    for i = 1, 6 do
        local l = { }
        l.dot = qd:CreateTexture(nil, "ARTWORK"); l.dot:SetTexture("Interface\\AddOns\\LeelMap\\media\\circle"); l.dot:SetSize(10, 10)
        l.t = U.Font(qd, 11.5, TXT); l.t:SetWidth(DW - 44); l.t:SetJustifyH("LEFT")
        l.s = U.Font(qd, 10, { 0.6, 0.55, 0.45 }); l.s:SetWidth(DW - 44); l.s:SetJustifyH("LEFT"); l.s:SetWordWrap(true)
        qd.lines[i] = l
    end
    qd.where = U.Font(qd, 11.5, TXT); qd.where:SetWidth(DW - 20); qd.where:SetWordWrap(true); qd.where:SetJustifyH("LEFT")
    qd.obj = U.Font(qd, 11, { 0.82, 0.8, 0.76 }); qd.obj:SetWidth(DW - 20); qd.obj:SetWordWrap(true); qd.obj:SetJustifyH("LEFT")
    qd.go = U.Btn(qd, L("지도에 표시"), true, 90); qd.go:SetHeight(20)
    qd.empty = U.Font(qd, 12, DIM); qd.empty:SetPoint("CENTER"); qd.empty:SetText(L("왼쪽에서 퀘를 고르세요"))
    qb:EnableMouseWheel(true)
    qb:SetScript("OnMouseWheel", function(_, d) qscroll = math.max(0, qscroll - d); ns.DungeonRepaint() end)
    qb.msg = U.Font(qb, 12, DIM); qb.msg:SetPoint("TOP", 0, -40); qb.msg:SetWidth(240); qb.msg:SetWordWrap(true); qb.msg:SetJustifyH("CENTER")
    qb.rows = {}
    for i = 1, 22 do
        local r = CreateFrame("Button", nil, qb); r:SetHeight(RH)
        r:SetPoint("TOPLEFT", 0, -(i - 1) * RH); r:SetPoint("TOPRIGHT", 0, -(i - 1) * RH)
        r.sep = U.Tex(r, "BORDER", { 0.2, 0.16, 0.11 }, 1); r.sep:SetPoint("BOTTOMLEFT", 2, 0); r.sep:SetPoint("BOTTOMRIGHT", -2, 0); r.sep:SetHeight(1)
        r.hi = U.Tex(r, "BACKGROUND", { 1, 1, 1 }, 0); r.hi:SetAllPoints()
        r.cbg = U.Tex(r, "ARTWORK", { 0.2, 0.2, 0.2 }, 1); r.cbg:SetHeight(16); r.cbg:SetPoint("TOPLEFT", 4, -4)
        r.chip = U.Font(r, 10.5); r.chip:SetPoint("CENTER", r.cbg, "CENTER", 0, 0)
        r.t = U.Font(r, 12, TXT); r.t:SetPoint("LEFT", r.cbg, "RIGHT", 6, 0); r.t:SetPoint("RIGHT", r, "RIGHT", -52, 0)
        -- 던전 안 퀘: 금테 우두머리 번호 (르엘 지도와 같은 번호)
        r.med = CreateFrame("Frame", nil, r); r.med:SetSize(16, 16); r.med:SetPoint("TOPLEFT", 4, -4)
        r.med.c = r.med:CreateTexture(nil, "ARTWORK"); r.med.c:SetTexture("Interface\\AddOns\\LeelMap\\media\\circle"); r.med.c:SetAllPoints(); r.med.c:SetVertexColor(0.165, 0.11, 0.07, 1)
        r.med.r = r.med:CreateTexture(nil, "OVERLAY"); r.med.r:SetTexture("Interface\\AddOns\\LeelMap\\media\\med_rim"); r.med.r:SetPoint("TOPLEFT", -2, 2); r.med.r:SetPoint("BOTTOMRIGHT", 2, -2)
        r.med.n = U.Font(r.med, 9.5, { 1, 0.906, 0.64 }); r.med.n:SetPoint("CENTER", 0, 0); r.med.n:SetJustifyH("CENTER")
        r.med:Hide()
        -- 연퀘 사슬 줄: 왼쪽 세로 줄 + 점
        r.vl = U.Tex(r, "BORDER", { 0.42, 0.34, 0.21 }, 1); r.vl:SetWidth(2); r.vl:SetPoint("TOP", r, "TOPLEFT", 16, 0); r.vl:SetPoint("BOTTOM", r, "BOTTOMLEFT", 16, 0); r.vl:Hide()
        r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetTexture("Interface\\AddOns\\LeelMap\\media\\circle"); r.dot:SetSize(9, 9); r.dot:SetPoint("CENTER", r, "LEFT", 16, 0); r.dot:Hide()
        -- 「던전 안에서 받는 퀘」 머리 띠
        r.head = U.Tex(r, "BACKGROUND", { 0.59, 0.43, 0.86 }, 0.22); r.head:SetPoint("TOPLEFT", 0, -8); r.head:SetPoint("BOTTOMRIGHT", 0, 8)
        r.headBar = U.Tex(r, "BORDER", { 0.66, 0.54, 0.88 }, 1); r.headBar:SetPoint("TOPLEFT", r.head, "TOPLEFT"); r.headBar:SetPoint("BOTTOMLEFT", r.head, "BOTTOMLEFT"); r.headBar:SetWidth(3)
        r.headT = U.Font(r, 11.5, { 0.8, 0.7, 0.96 }); r.headT:SetPoint("LEFT", r.head, "LEFT", 10, 0)
        r.head:Hide(); r.headBar:Hide(); r.headT:Hide()
        r.s = U.Font(r, 10.5, { 0.6, 0.55, 0.45 }); r.s:SetPoint("TOPLEFT", 6, -22); r.s:SetPoint("RIGHT", r, "RIGHT", -52, 0)
        r.b = U.Btn(r, L("지도"), false, 44); r.b:SetHeight(19); r.b:SetPoint("RIGHT", -2, 0)
        r:SetScript("OnEnter", function(self)
            self.hi:SetVertexColor(1, 0.85, 0.42, (self.e and self.e.id == selQ) and 0.12 or 0.05)
            local e = self.e
            if not e then return end
            GameTooltip:SetOwner(self, "ANCHOR_LEFT")
            GameTooltip:SetText(e.title, 1, 0.82, 0)
            if e.qlv then GameTooltip:AddLine((L("퀘 레벨 %d · %d레벨부터")):format(e.qlv, e.req or 1), 0.8, 0.8, 0.8) end
            if e.st == "pre" and e.preTitle then GameTooltip:AddLine(L("먼저 할 퀘") .. ": " .. e.preTitle, 0.84, 0.7, 0.95, true) end
            local f = e.from
            if f then
                if f.item then GameTooltip:AddLine(L("템으로 시작") .. ": " .. (f.name or ("#" .. f.item)), 0.9, 0.9, 0.9, true)
                else
                    local where = f.area and (AreaName(f.area) or "?") or "?"
                    GameTooltip:AddLine(L("퀘 주는 곳") .. ": " .. where .. (f.x and (" (%.0f, %.0f)"):format(f.x, f.y) or ""), 0.9, 0.9, 0.9, true)
                    if f.name then GameTooltip:AddLine(f.name, 0.75, 0.75, 0.75) end
                end
            end
            local db = QDB()
            local ot = db and QS(db, e.id, "objectivesText")
            if type(ot) == "table" and ot[1] then GameTooltip:AddLine(" "); GameTooltip:AddLine(table.concat(ot, " "), 0.7, 0.7, 0.7, true) end
            GameTooltip:AddLine(" ")
            GameTooltip:AddLine(L("퀘 자료: Questie"), 0.5, 0.5, 0.5)
            GameTooltip:Show()
        end)
        r:SetScript("OnLeave", function(self)
            local on = self.e and self.e.id == selQ
            self.hi:SetVertexColor(1, 0.85, 0.42, on and 0.09 or 0); GameTooltip:Hide()
        end)
        r:SetScript("OnClick", function(self) if self.e then selQ = self.e.id; ns.DungeonRepaint() end end)
        r:Hide()
        qb.rows[i] = r
    end
    return qb
end

local function SubText(e)
    if e.inside then
        local f = e.from or {}
        if e.boss then
            if f.item then return (L("%d번 %s가 떨궈요")):format(e.boss, e.bossName or "") .. (f.name and (" · " .. f.name) or "") end
            return (L("%d번 %s 근처")):format(e.boss, e.bossName or "")
        end
        if f.item then return (e.dropBy and (L("%s가 떨궈요")):format(e.dropBy) or L("던전에서 주워요")) .. (f.name and (" · " .. f.name) or "") end
        return L("던전 안") .. (f.name and (" · " .. f.name) or "")
    end
    if e.st == "log" then
        if e.comp then return L("다 했어요 · 보고하러 가요") end
        if e.need and e.need > 0 then return (L("목표 %d / %d")):format(e.have, e.need) end
        return L("하는 중")
    elseif e.st == "pre" then
        if (e.nChain or 0) > 0 then return (L("먼저 앞 퀘 %d개를 끝내야 받을 수 있어요")):format(e.nChain) end
        return L("먼저") .. ": " .. (e.preTitle or "?")
    elseif e.st == "lvl" then return (L("%d레벨부터")):format(e.req or 0)
    elseif e.st == "done" then return ""
    end
    local f = e.from
    if not f then return "" end
    if f.item then return L("이 템을 주우면 시작") .. (f.name and (" · " .. f.name) or "") end
    if f.inDungeon then return L("던전 안") .. (f.name and (" · " .. f.name) or "") end
    local where = f.area and AreaName(f.area) or nil
    local s = where or ""
    if f.name then s = s .. (s ~= "" and " · " or "") .. f.name end
    if f.x then s = s .. (" (%.0f, %.0f)"):format(f.x, f.y) end
    return s
end

-- 오른쪽 「자세히」 칸
local function Loc(db, id, areas)
    local f = Starter(db, id, areas)
    if not f then return nil, f end
    if f.item then return L("이 템을 주우면 시작") .. (f.name and (" · " .. f.name) or ""), f end
    local w = f.inDungeon and L("던전 안") or (f.area and AreaName(f.area)) or nil
    local t = (w or "") .. (f.name and ((w and " · " or "") .. f.name) or "")
    if f.x and not f.inDungeon then t = t .. (" (%.0f, %.0f)"):format(f.x, f.y) end
    return t, f
end
local function PaintDetail(e, key)
    if not qd then return end
    local db = QDB()
    for _, f in ipairs(qd.secs) do f:Hide() end
    for _, l in ipairs(qd.lines) do l.dot:Hide(); l.t:Hide(); l.s:Hide() end
    qd.vl:Hide(); qd.where:Hide(); qd.obj:Hide(); qd.go:Hide(); qd.m:Hide()
    if not e then qd.h:SetText(""); qd.empty:Show(); return end
    qd.empty:Hide()
    qd.h:SetText(e.title or "?")
    local y = -10 - (qd.h:GetStringHeight() or 16) - 3
    local meta = {}
    if e.qlv then meta[#meta + 1] = (L("퀘 레벨 %d · %d레벨부터")):format(e.qlv, e.req or 1) end
    local st = SubText(e)
    if st and st ~= "" then meta[#meta + 1] = st end
    qd.m:SetText(table.concat(meta, "\n")); qd.m:ClearAllPoints(); qd.m:SetPoint("TOPLEFT", 10, y); qd.m:Show()
    y = y - (qd.m:GetStringHeight() or 12) - 10
    local si = 0
    local function Sec(txt)
        si = si + 1
        local f = qd.secs[si]
        f:SetText(txt); f:ClearAllPoints(); f:SetPoint("TOPLEFT", 10, y); f:Show()
        y = y - 17
    end
    local areas = db and AreasFor(key) or {}
    -- 연퀘 사슬: 앞 퀘(다 한 건 빼고) → 이 퀘
    local ch = e.chain
    if not ch and db and Chain and e.st ~= "done" then ch = {}; pcall(Chain, db, e.id, ch, {}, 0) end
    if db and ch and #ch > 0 then
        Sec(L("연퀘 사슬"))
        local items = {}
        for _, p in ipairs(ch) do
            local lt = InLog(p) and L("받았어요 · 하는 중") or Loc(db, p, areas)
            items[#items + 1] = { t = TitleT(db, p), s = lt, now = InLog(p) }
        end
        items[#items + 1] = { t = e.title .. " · " .. L("이 퀘"), s = nil, me = true }
        if #items > 6 then
            local more = #items - 5
            local keep = {}
            for i = 1, 4 do keep[i] = items[i] end
            keep[5] = { t = (L("… 앞 퀘 %d개 더")):format(more), more = true }
            keep[6] = items[#items]
            items = keep
        end
        local top = y
        for i, it in ipairs(items) do
            local l = qd.lines[i]
            l.dot:ClearAllPoints(); l.dot:SetPoint("TOPLEFT", 14, y - 3)
            l.dot:SetVertexColor(unpack(it.me and { 0.95, 0.6, 0.72 } or it.now and { 1, 0.85, 0.42 } or { 0.55, 0.44, 0.25 }))
            l.dot:SetShown(not it.more)
            l.t:ClearAllPoints(); l.t:SetPoint("TOPLEFT", 32, y); l.t:SetText(it.t); l.t:Show()
            l.t:SetTextColor(unpack(it.more and DIM or TXT))
            y = y - 15
            if it.s and it.s ~= "" then
                l.s:ClearAllPoints(); l.s:SetPoint("TOPLEFT", 32, y); l.s:SetText(it.s); l.s:Show()
                y = y - (l.s:GetStringHeight() or 12) - 2
            end
            y = y - 5
        end
        qd.vl:ClearAllPoints(); qd.vl:SetPoint("TOP", qd, "TOPLEFT", 19, top - 6); qd.vl:SetPoint("BOTTOM", qd, "TOPLEFT", 19, y + 14); qd.vl:Show()
        y = y - 6
    end
    -- 받는 곳
    if db and e.st ~= "log" and e.st ~= "done" then
        local w = Loc(db, e.id, areas)
        if w and w ~= "" then
            Sec(L("받는 곳"))
            qd.where:SetText(w); qd.where:ClearAllPoints(); qd.where:SetPoint("TOPLEFT", 10, y); qd.where:Show()
            y = y - (qd.where:GetStringHeight() or 14) - 10
        end
    end
    -- 할 일
    local ot = db and QS(db, e.id, "objectivesText")
    if type(ot) == "table" and ot[1] then
        Sec(L("할 일"))
        qd.obj:SetText(table.concat(ot, " ")); qd.obj:ClearAllPoints(); qd.obj:SetPoint("TOPLEFT", 10, y); qd.obj:SetPoint("BOTTOM", qd, "BOTTOM", 0, 36); qd.obj:Show()
    end
    local canMap = not e.inside and e.from and e.from.area and e.from.x and not e.from.inDungeon and e.st ~= "done" and e.st ~= "log"
    if canMap then
        qd.go:ClearAllPoints(); qd.go:SetPoint("BOTTOMLEFT", 10, 8)
        qd.go:SetScript("OnClick", function() Waypoint(e) end)
        qd.go:Show()
    end
end

-- bb = 오른쪽 칸 · key = 던전 · 돌려줌: 아래 줄 글
function ns.DQPaint(bb, key)
    if not qb then Build(bb) end
    qb:Show()
    local list, why = List(key)
    local note
    if not list then
        if why == "noquestie" then
            list = LogOnly(key)
            note = L("Questie가 켜져 있으면 이 던전 퀘를 다 보여 줘요 · 지금은 받은 퀘만")
        elseif why == "wait" or why == "build" then
            list = {}
            qb.msg:SetText(L("Questie 퀘 자료를 읽는 중이에요…")); qb.msg:Show()
        end
    else qb.msg:Hide() end
    if list and #list == 0 and why ~= "wait" and why ~= "build" then
        qb.msg:SetText(note or L("이 던전 퀘를 찾지 못했어요")); qb.msg:Show()
    elseif list and #list > 0 then qb.msg:Hide() end
    -- 보여 줄 줄: 밖 퀘 → 「던전 안에서 받는 퀘 n」 머리 → 안 퀘
    local rowsL, nIn = {}, 0
    for _, e in ipairs(list) do if e.inside then nIn = nIn + 1 end end
    local headDone = false
    local db = QDB()
    local areas = db and AreasFor(key) or {}
    -- 연퀘 = 카드 하나: 사슬 끝 퀘 기준으로 묶고, 사슬 안에 든 퀘는 따로 줄을 안 만들어요
    local ancOf = {}
    for _, e in ipairs(list) do
        if e.st == "pre" and db and Chain and not e.inside then
            local ch = {}
            pcall(Chain, db, e.id, ch, {}, 0)
            e.nChain = #ch
            e.chain = ch
            for _, p in ipairs(ch) do ancOf[p] = true end
        end
    end
    local function ShortLoc(id)
        local f = Starter(db, id, areas)
        if not f then return "" end
        if f.item then return L("템 줍기") end
        if f.inDungeon then return L("던전 안") end
        return f.area and AreaName(f.area) or (f.name or "")
    end
    for _, e in ipairs(list) do
        if e.inside and not headDone then headDone = true; rowsL[#rowsL + 1] = { head = true, n = nIn } end
        if e.inside or not ancOf[e.id] then
            if e.chain and #e.chain > 0 and not ancOf[e.id] then
                local nodes, nowSet = {}, false
                for _, p in ipairs(e.chain) do
                    local nd = { id = p, title = TitleT(db, p), sub = ShortLoc(p) }
                    if InLog(p) then nd.st = "log" elseif not nowSet then nd.st = "now"; nowSet = true; nd.from = Starter(db, p, areas) else nd.st = "wait" end
                    nodes[#nodes + 1] = nd
                end
                nodes[#nodes + 1] = { id = e.id, title = e.title, sub = ShortLoc(e.id), st = "goal" }
                rowsL[#rowsL + 1] = { card = true, goal = e, nodes = nodes }
            else
                rowsL[#rowsL + 1] = e
            end
        end
    end
    local vis = math.max(1, math.floor((qb:GetHeight() or 400) / RH))
    qscroll = math.max(0, math.min(qscroll, #rowsL - vis))
    local nGet, nLog = 0, 0
    for _, e in ipairs(list) do if e.st == "get" and not e.inside then nGet = nGet + 1 elseif e.st == "log" then nLog = nLog + 1 end end
    local H, yy = qb:GetHeight() or 400, 0
    local W = qb:GetWidth() or 480
    local perRow = math.max(2, math.floor((W - 12) / 92))
    for i, r in ipairs(qb.rows) do
        local e = rowsL[i + qscroll]
        local h = e and (e.chainRow and 20 or e.card and (30 + math.ceil(#e.nodes / perRow) * 44 + 4) or RH) or RH
        if type(r.nd) == "table" then for _, n in ipairs(r.nd) do n.f:Hide() end end
        if type(r.cardBg) == "table" then r.cardBg:Hide() end
        r.b:ClearAllPoints(); r.b:SetPoint("RIGHT", -2, 0)
        if e and yy + h > H then e = nil end
        r:ClearAllPoints(); r:SetPoint("TOPLEFT", 0, -yy); r:SetPoint("TOPRIGHT", 0, -yy); r:SetHeight(h)
        if e then yy = yy + h end
        r.e = (e and not e.head and not e.chainRow) and (e.card and e.goal or e) or nil
        r.vl:SetShown(e and e.chainRow and true or false); r.dot:SetShown(e and e.chainRow and not e.more and true or false)
        if not e then r:Hide()
        elseif e.card then
            -- 연퀘 카드: [연퀘 n단계] 「끝 퀘」까지 + 1 → 2 → 3 번호 길
            r.head:Hide(); r.headBar:Hide(); r.headT:Hide(); r.med:Hide(); r.sep:Show(); r.s:SetText("")
            if type(r.cardBg) ~= "table" then
                r.cardBg = r:CreateTexture(nil, "BACKGROUND"); r.cardBg:SetTexture("Interface\\Buttons\\WHITE8X8")
                r.cardBg:SetPoint("TOPLEFT", 2, -2); r.cardBg:SetPoint("BOTTOMRIGHT", -2, 3)
            end
            r.cardBg:SetVertexColor(0.79, 0.64, 0.35, 0.07); r.cardBg:Show()
            r.cbg:Show(); r.chip:Show()
            r.chip:SetText((L("연퀘 %d단계")):format(#e.nodes)); r.chip:SetTextColor(0.9, 0.71, 0.94)
            r.cbg:SetVertexColor(0.23, 0.14, 0.25, 1); r.cbg:SetWidth((r.chip:GetStringWidth() or 30) + 12)
            r.cbg:ClearAllPoints(); r.cbg:SetPoint("TOPLEFT", 4, -5)
            r.t:ClearAllPoints(); r.t:SetPoint("LEFT", r.cbg, "RIGHT", 6, 0); r.t:SetPoint("RIGHT", r, "RIGHT", -52, 0)
            r.t:SetText((L("「%s」까지")):format(e.goal.title)); r.t:SetTextColor(1, 0.85, 0.42)
            r.hi:SetVertexColor(1, 0.85, 0.42, e.goal.id == selQ and 0.09 or 0)
            local nowN
            for _, n in ipairs(e.nodes) do if n.st == "now" then nowN = n end end
            r.b:ClearAllPoints(); r.b:SetPoint("TOPRIGHT", -2, -3)
            local canMap = nowN and nowN.from and nowN.from.area and nowN.from.x and not nowN.from.inDungeon
            r.b:SetShown(canMap and true or false)
            r.b:SetScript("OnClick", function() if nowN then Waypoint({ title = nowN.title, from = nowN.from }) end end)
            -- 번호 길
            if type(r.nd) ~= "table" then r.nd = {} end
            local U = ns.DUI
            local sp = math.floor((W - 12) / perRow)
            for k, n in ipairs(e.nodes) do
                local nd = r.nd[k]
                if not nd then
                    nd = { f = CreateFrame("Frame", nil, r) }
                    nd.f:SetSize(sp, 42)
                    nd.ln = nd.f:CreateTexture(nil, "BORDER"); nd.ln:SetTexture("Interface\\Buttons\\WHITE8X8"); nd.ln:SetHeight(2)
                    nd.c = nd.f:CreateTexture(nil, "ARTWORK"); nd.c:SetTexture("Interface\\AddOns\\LeelMap\\media\\circle"); nd.c:SetSize(16, 16); nd.c:SetPoint("TOP", 0, -1)
                    nd.r = nd.f:CreateTexture(nil, "OVERLAY"); nd.r:SetTexture("Interface\\AddOns\\LeelMap\\media\\med_rim"); nd.r:SetPoint("TOPLEFT", nd.c, -2, 2); nd.r:SetPoint("BOTTOMRIGHT", nd.c, 2, -2)
                    nd.n = U.Font(nd.f, 9, { 1, 0.906, 0.64 }); nd.n:SetPoint("CENTER", nd.c, "CENTER", 0, 0)
                    nd.t = U.Font(nd.f, 10, TXT); nd.t:SetPoint("TOP", nd.c, "BOTTOM", 0, -2); nd.t:SetJustifyH("CENTER"); nd.t:SetWordWrap(false)
                    nd.s = U.Font(nd.f, 9, { 0.6, 0.55, 0.45 }); nd.s:SetPoint("TOP", nd.t, "BOTTOM", 0, -1); nd.s:SetJustifyH("CENTER"); nd.s:SetWordWrap(false)
                    r.nd[k] = nd
                end
                local col, row = (k - 1) % perRow, math.floor((k - 1) / perRow)
                nd.f:SetSize(sp, 42)
                nd.f:ClearAllPoints(); nd.f:SetPoint("TOPLEFT", r, "TOPLEFT", 6 + col * sp, -28 - row * 44)
                nd.t:SetWidth(sp - 6); nd.s:SetWidth(sp - 6)
                nd.n:SetText(k); nd.t:SetText(n.title); nd.s:SetText(n.st == "log" and L("받음") or n.sub or "")
                local fill, rim, num, tc = { 0.165, 0.11, 0.07 }, { 1, 1, 1 }, { 1, 0.906, 0.64 }, TXT
                if n.st == "now" then fill, num = { 1, 0.85, 0.42 }, { 0.16, 0.1, 0.05 }; tc = { 1, 0.9, 0.6 }
                elseif n.st == "log" then fill, rim, num = { 0.18, 0.35, 0.23 }, { 0.6, 1, 0.7 }, { 0.8, 0.96, 0.85 }
                elseif n.st == "goal" then fill, rim, num = { 0.25, 0.1, 0.16 }, { 1, 0.6, 0.75 }, { 1, 0.85, 0.9 }
                end
                nd.c:SetVertexColor(fill[1], fill[2], fill[3], 1); nd.r:SetVertexColor(rim[1], rim[2], rim[3], 1)
                nd.n:SetTextColor(num[1], num[2], num[3]); nd.t:SetTextColor(tc[1], tc[2], tc[3])
                -- 다음 마디까지 줄 (같은 줄에 있을 때만)
                local hasNext = k < #e.nodes and col < perRow - 1
                nd.ln:ClearAllPoints()
                if hasNext then
                    nd.ln:SetPoint("LEFT", nd.c, "RIGHT", 3, 0); nd.ln:SetWidth(math.max(4, sp - 22))
                    local lc = n.st == "log" and { 0.37, 0.75, 0.48 } or { 0.42, 0.34, 0.21 }
                    nd.ln:SetVertexColor(lc[1], lc[2], lc[3], 1); nd.ln:Show()
                else nd.ln:Hide() end
                nd.f:Show()
            end
            r:Show()
        elseif e.chainRow then
            r.cbg:Hide(); r.chip:Hide(); r.b:Hide(); r.med:Hide(); r.sep:Hide(); r.s:SetText("")
            r.head:Hide(); r.headBar:Hide(); r.headT:Hide()
            r.t:ClearAllPoints(); r.t:SetPoint("LEFT", r, "LEFT", 26, 0); r.t:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            if e.more then r.t:SetText("|cff9a8c74" .. (L("… 앞 퀘 %d개 더")):format(e.more) .. "|r")
            else
                r.t:SetText(e.title .. (e.sub and ("  |cff9a8c74" .. e.sub .. "|r") or ""))
                r.dot:SetVertexColor(unpack(e.now and { 1, 0.85, 0.42 } or { 0.55, 0.44, 0.25 }))
            end
            r.t:SetTextColor(0.88, 0.84, 0.78)
            r:Show()
        elseif e.head then
            r.cbg:Hide(); r.chip:Hide(); r.t:SetText(""); r.s:SetText(""); r.b:Hide(); r.med:Hide(); r.sep:Hide()
            r.head:Show(); r.headBar:Show(); r.headT:Show()
            r.headT:SetText((L("던전 안에서 받는 퀘 %d")):format(e.n))
            r:Show()
        else
            r.head:Hide(); r.headBar:Hide(); r.headT:Hide(); r.sep:Show(); r.cbg:Show(); r.chip:Show()
            local c = CHIP[e.inside and (e.st == "item" and "item" or "inside") or e.st]
            local lab = L(c[1])
            if e.st == "log" and e.comp then lab = L("보고") end
            r.chip:SetText(lab); r.chip:SetTextColor(c[3][1], c[3][2], c[3][3])
            r.cbg:SetVertexColor(c[2][1], c[2][2], c[2][3], 1); r.cbg:SetWidth((r.chip:GetStringWidth() or 30) + 12)
            -- 우두머리 번호는 칩 자리에 (칩은 오른쪽 끝으로)
            r.cbg:ClearAllPoints(); r.t:ClearAllPoints()
            if e.inside and e.boss then
                r.med:Show(); r.med.n:SetText(e.boss)
                r.cbg:SetPoint("TOPRIGHT", -4, -4)
                r.t:SetPoint("LEFT", r.med, "RIGHT", 6, 0); r.t:SetPoint("RIGHT", r.cbg, "LEFT", -4, 0)
            else
                r.med:Hide()
                r.cbg:SetPoint("TOPLEFT", 4, -4)
                r.t:SetPoint("LEFT", r.cbg, "RIGHT", 6, 0); r.t:SetPoint("RIGHT", r, "RIGHT", -52, 0)
            end
            r.t:SetText(e.title); r.t:SetTextColor(unpack(e.st == "done" and { 0.55, 0.55, 0.55 } or TXT))
            r.s:SetText(SubText(e))
            r.hi:SetVertexColor(1, 0.85, 0.42, e.id == selQ and 0.09 or 0)
            local canMap = not e.inside and e.from and e.from.area and e.from.x and not e.from.inDungeon and (e.st == "get" or e.st == "pre" or e.st == "lvl")
            r.b:SetShown(canMap and true or false)
            r.b:SetScript("OnClick", function() Waypoint(e) end)
            r:Show()
        end
    end
    -- 고른 퀘 (없으면 받으러 갈 첫 퀘)
    local selE
    for _, e in ipairs(list or {}) do if e.id == selQ then selE = e end end
    if not selE then
        for _, want in ipairs({ "pre", "get", "log" }) do
            for _, e in ipairs(list or {}) do if not selE and e.st == want and not e.inside then selE = e end end
        end
        selE = selE or (list and list[1])
        selQ = selE and selE.id
    end
    PaintDetail(selE, key)
    local nPre = 0
    for _, e in ipairs(list) do if e.st == "pre" and not e.inside then nPre = nPre + 1 end end
    if type(bb.s) == "table" then bb.s:SetText((L("밖 %d · 던전 안 %d")):format(#list - nIn, nIn)) end
    if ns.DQRouteButton then ns.DQRouteButton(bb, key, (not note) and (nGet + nPre) or 0) end
    if note then return note end
    if not list or #list == 0 then return "" end
    return (L("받으러 갈 퀘 %d · 받은 퀘 %d · 퀘 자료: Questie")):format(nGet, nLog)
end
function ns.DQHide() if qb then qb:Hide() end; if ns.DQRouteHide then ns.DQRouteHide() end end

----------------------------------------------------------------------
-- B안: 받으러 가는 길 (가까운 순서 · 같은 자리 묶기 · 마지막은 던전 입구) + 따라가기
--   화살표는 게임 길 표시(웨이포인트)를 써요 · 퀘를 받으면 저절로 다음 단계
--   받은 퀘는 퀘스트 일지에 들어가서, 그다음은 르엘 퀘스트가 이어서 안내해요
----------------------------------------------------------------------
local function UiOf(area)
    local ZD = Mod("ZoneDB")
    if ZD and ZD.GetUiMapIdByAreaId then local ok, v = pcall(ZD.GetUiMapIdByAreaId, ZD, area); if ok then return v end end
end
local function WPos(ui, x, y)
    if not (ui and C_Map.GetWorldPosFromMapPos and CreateVector2D) then return end
    local ok, cont, pos = pcall(C_Map.GetWorldPosFromMapPos, ui, CreateVector2D(x / 100, y / 100))
    if ok and cont and pos then return cont, pos.x, pos.y end
end
local function PlayerW()
    local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local p = m and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(m, "player")
    if p then return WPos(m, p.x * 100, p.y * 100) end
end
local function MapName(ui)
    local i = ui and C_Map.GetMapInfo and C_Map.GetMapInfo(ui)
    return i and i.name or "?"
end

-- 「하기」 자리: 게임이 지도에 찍는 퀘 표시(노란 …)를 먼저 써요 · 없으면 Questie 목표(몹 · 물체 · 템 떨구는 몹)가 가장 많은 지역
--   { ui, x, y (0~100), where } · 5초 동안 기억
local doCache = {}
local function DoSpot(db, id, areas)
    local hit = doCache[id]
    if hit and GetTime() - hit.t < 5 then return hit.v or nil end
    local v
    if InLog(id) and C_QuestLog and C_QuestLog.GetQuestsOnMap then
        local tries, seen = {}, {}
        local function Add(m) if type(m) == "number" and m > 0 and not seen[m] then seen[m] = true; tries[#tries + 1] = m end end
        if _G.GetQuestUiMapID then local ok, m = pcall(_G.GetQuestUiMapID, id); if ok then Add(m) end end
        local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
        for _ = 1, 3 do
            if m then Add(m); local i = C_Map.GetMapInfo and C_Map.GetMapInfo(m); m = i and i.parentMapID end
        end
        for _, mm in ipairs(tries) do
            local ok, list = pcall(C_QuestLog.GetQuestsOnMap, mm)
            if ok and type(list) == "table" then
                for _, q in ipairs(list) do
                    if q.questID == id and q.x and (q.x > 0 or q.y > 0) then
                        local ui, x, y = mm, q.x * 100, q.y * 100
                        -- 대륙 · 세계 지도에서 찾았으면 그 자리의 지역 지도로 바꿔요 (이름 · 거리 계산용)
                        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(mm)
                        if info and info.mapType and info.mapType <= 2 and C_Map.GetMapInfoAtPosition and C_Map.GetMapPosFromWorldPos then
                            local okc, ch = pcall(C_Map.GetMapInfoAtPosition, mm, q.x, q.y)
                            local wc, wx, wy = WPos(mm, x, y)
                            if okc and ch and ch.mapID and ch.mapID ~= mm and wc then
                                local okp, _, pos = pcall(C_Map.GetMapPosFromWorldPos, wc, CreateVector2D(wx, wy), ch.mapID)
                                if okp and pos then ui, x, y = ch.mapID, pos.x * 100, pos.y * 100 end
                            end
                        end
                        v = { ui = ui, x = x, y = y, where = MapName(ui) }
                        break
                    end
                end
            end
            if v then break end
        end
    end
    if not v and db then
        local inD, pts = {}, {}
        for _, a in ipairs(areas or {}) do inD[a] = true end
        pcall(ObjAreas, db, id, function(sp)
            if type(sp) ~= "table" then return end
            for area, list in pairs(sp) do
                if not inD[area] and type(list) == "table" then
                    for _, p in ipairs(list) do
                        if type(p) == "table" and type(p[1]) == "number" and p[1] > 0 and type(p[2]) == "number" then   -- (-1, -1) = 던전 안
                            pts[area] = pts[area] or {}
                            if #pts[area] < 200 then table.insert(pts[area], p) end
                        end
                    end
                end
            end
        end)
        local best
        for area, list in pairs(pts) do if not best or #list > #pts[best] then best = area end end
        local ui = best and UiOf(best)
        if ui then
            local sx, sy = 0, 0
            for _, p in ipairs(pts[best]) do sx = sx + p[1]; sy = sy + p[2] end
            sx, sy = sx / #pts[best], sy / #pts[best]
            local bp, bd   -- 한가운데에서 가장 가까운 실제 자리
            for _, p in ipairs(pts[best]) do
                local d = (p[1] - sx) ^ 2 + (p[2] - sy) ^ 2
                if not bd or d < bd then bp, bd = p, d end
            end
            v = { ui = ui, x = bp[1], y = bp[2], where = AreaName(best) or MapName(ui) }
        end
    end
    doCache[id] = { t = GetTime(), v = v or false }
    return v
end
-- 따라가는 길의 「하기」 단계에 자리를 채워요 (예전에 짠 길 · 목표가 바뀌어 표시가 옮겨간 때)
local function DoFill(R)
    if not (R and R.steps) then return end
    local db, areas
    for k = R.i or 1, #R.steps do
        local st = R.steps[k]
        if not st.entrance and (st.doLoc or not st.ui) then
            local a
            for _, x in ipairs(st.acts or {}) do
                if x.k == "do" and x.id and not Done(x.id) and not (InLog(x.id) and C_QuestLog.IsComplete and C_QuestLog.IsComplete(x.id)) then a = x; break end
            end
            if a then
                db = db or QDB()
                areas = areas or (R.key and AreasFor(R.key)) or {}
                local sp = DoSpot(db, a.id, areas)
                if sp then st.ui, st.x, st.y, st.where, st.doLoc = sp.ui, sp.x, sp.y, sp.where, true end
            end
        end
    end
end

-- 폴스타처럼: 이 던전 퀘를 다 받는 길 · 연퀘(선행 퀘)는 첫 퀘까지 거슬러 · 내 퀘스트 일지도 확인
--   할 일(act) = accept 받기 · do 목표 하기 · turnin 보고 · enter 던전 입구
--   단계(step) = 같은 자리에서 하는 할 일 묶음 { ui, x, y, where, who, acts = { {k, id, title} } }
local function Mine(db, id)
    local rb, cb = MyBits()
    local races = QS(db, id, "requiredRaces")
    if type(races) == "number" and races > 0 and rb > 0 and Band(races, rb) == 0 then return false end
    local cls = QS(db, id, "requiredClasses")
    if type(cls) == "number" and cls > 0 and cb > 0 and Band(cls, cb) == 0 then return false end
    if not InLog(id) and OtherFaction(db, id) then return false end
    local Corr = Mod("QuestieCorrections")
    if Corr and Corr.hiddenQuests and Corr.hiddenQuests[id] then return false end
    return true
end
local function HasObjs(db, id)
    local o = QS(db, id, "objectives")
    if type(o) == "table" then for k = 1, 6 do if type(o[k]) == "table" and next(o[k]) then return true end end end
    local x = QS(db, id, "extraObjectives")
    return type(x) == "table" and next(x) ~= nil
end
local function Finisher(db, id, areas)
    local fb = QS(db, id, "finishedBy")
    if type(fb) ~= "table" then return end
    -- Starter 와 같은 방식으로 자리 찾기 (NPC → 물체)
    return Starter(db, id, areas, { fb[1], fb[2] })
end
-- 선행 퀘 사슬 (첫 퀘부터) · 다 한 것은 빼요
Chain = function(db, id, out, seen, depth)
    if depth > 10 or seen[id] then return end
    seen[id] = true
    local ps = QS(db, id, "preQuestSingle")
    if type(ps) == "table" and #ps > 0 then
        local any = false
        for _, p in ipairs(ps) do if Done(p) then any = true end end
        if not any then
            local pick
            for _, p in ipairs(ps) do if InLog(p) then pick = p end end   -- 이미 받은 갈래가 있으면 그것
            if not pick then for _, p in ipairs(ps) do if Mine(db, p) then pick = p; break end end end
            if pick then Chain(db, pick, out, seen, depth + 1); out[#out + 1] = pick end
        end
    end
    local pg = QS(db, id, "preQuestGroup")
    if type(pg) == "table" then
        for _, p in ipairs(pg) do
            if not Done(p) and Mine(db, p) then Chain(db, p, out, seen, depth + 1); out[#out + 1] = p end
        end
    end
end

function ns.DQRouteBuild(key)
    local list = List(key)
    if type(list) ~= "table" then return nil end
    local db = QDB()
    if not db then return nil end
    local areas = AreasFor(key)
    local acts, byKey = {}, {}
    local function Act(k, id, title, loc, dep)
        local kk = k .. ":" .. id
        local a = byKey[kk]
        if not a then
            a = { k = k, id = id, title = title, deps = {} }
            if loc and loc.area and loc.x and not loc.inDungeon then
                a.ui = UiOf(loc.area); a.x, a.y = loc.x, loc.y
                a.where = AreaName(loc.area) or (a.ui and MapName(a.ui)); a.who = loc.name
            end
            if k == "do" then
                local okS, sp = pcall(DoSpot, db, id, areas)
                if okS and sp then a.ui, a.x, a.y, a.where, a.doLoc = sp.ui, sp.x, sp.y, sp.where, true end
            end
            byKey[kk] = a; acts[#acts + 1] = a
        end
        if dep then a.deps[dep] = true end
        return a
    end
    -- 퀘 하나를 끝내는 할 일들 (받기 → 하기 → 보고) · 마지막 할 일을 돌려줘요
    local function Through(qid, dep, cp)
        local title = TitleT(db, qid)
        if Done(qid) then return dep end
        local last = dep
        if InLog(qid) then
            local comp = C_QuestLog.IsComplete and C_QuestLog.IsComplete(qid)
            if not comp then last = Act("do", qid, title, nil, last); last.cp = last.cp or cp end
        else
            last = Act("accept", qid, title, Starter(db, qid, areas), last)
            last.cp = last.cp or cp
            if HasObjs(db, qid) then last = Act("do", qid, title, nil, last); last.cp = last.cp or cp end
        end
        local tn = Act("turnin", qid, title, Finisher(db, qid, areas), last)
        tn.cp = tn.cp or cp
        return tn
    end
    local nTarget = 0
    local excl = { lvl = {}, item = {}, no = {} }
    local insideL, afterL
    for _, e in ipairs(list) do
        if e.inside then
            insideL = insideL or {}
            insideL[#insideL + 1] = { title = e.title, boss = e.boss, item = e.from and e.from.item and true or false }
        elseif excl[e.st] then table.insert(excl[e.st], e.title) end
        if (e.st == "get" or e.st == "pre") and not e.inside then
            local chain = {}
            Chain(db, e.id, chain, {}, 0)
            -- 앞 퀘가 템(던전 쪽지 등)으로 시작하면 던전 전에는 못 받아요: 길에서 빼고 「안에서 받기」로
            local itemP
            for _, p in ipairs(chain) do
                if not InLog(p) and not Done(p) then
                    local f = Starter(db, p, areas)
                    if f and f.item then itemP = p; break end
                end
            end
            if itemP then
                afterL = afterL or {}
                afterL[#afterL + 1] = { title = e.title, item = true, after = TitleT(db, itemP) }
            else
                local last
                for i, p in ipairs(chain) do last = Through(p, last, { i, #chain + 1, e.title }) end
                local acc = Act("accept", e.id, e.title, e.from, last)
                acc.target = true
                if #chain > 0 then acc.cp = acc.cp or { #chain + 1, #chain + 1, e.title } end
                nTarget = nTarget + 1
            end
        end
    end
    if afterL then insideL = insideL or {}; for _, q in ipairs(afterL) do insideL[#insideL + 1] = q end end
    -- 순서: 앞 할 일을 다 한 것 중에서 가장 가까운 곳 (자리 없는 「하기」는 바로)
    for _, a in ipairs(acts) do if a.ui then a.c, a.wx, a.wy = WPos(a.ui, a.x, a.y) end end
    local cc, cx, cy = PlayerW()
    local placed, order = {}, {}
    -- 할 일이 적으면(9개까지) 모든 순서를 견줘요: 걷는 거리 합 + 마지막에 던전 입구까지 · 대륙을 건너면 크게 얹어요
    --   → 던전 근처 일은 맨 뒤로, 먼 곳(다른 대륙 · 수도)은 먼저 (입구 앞을 두 번 지나지 않게)
    do
        local n = #acts
        local ec, ex, ey
        if ns.BiSEntrance then
            local okE, m, x, y = pcall(ns.BiSEntrance, key)
            if okE and m then ec, ex, ey = WPos(m, x or 50, y or 50) end   -- 자리를 모르는 새 던전은 그 지역 한가운데
        end
        if n > 1 and n <= 9 then
            local FAR = 15000
            local bestC, bestO
            local cur, used = {}, {}
            local function Go(k, c, x, y, cost)
                if bestC and cost >= bestC then return end
                if k > n then
                    local f = 0
                    if ec and c then f = (c == ec) and math.sqrt((x - ex) ^ 2 + (y - ey) ^ 2) or FAR end
                    if not bestC or cost + f < bestC then
                        bestC = cost + f; bestO = {}
                        for j = 1, n do bestO[j] = cur[j] end
                    end
                    return
                end
                for i = 1, n do
                    local a = acts[i]
                    if not used[a] then
                        local ready = true
                        for d in pairs(a.deps) do if not used[d] then ready = false; break end end
                        if ready then
                            local nc, nx, ny, add = c, x, y, 0
                            if a.wx then
                                if c then add = (a.c == c) and math.sqrt((a.wx - x) ^ 2 + (a.wy - y) ^ 2) or FAR end
                                nc, nx, ny = a.c, a.wx, a.wy
                            end
                            used[a] = true; cur[k] = a
                            Go(k + 1, nc, nx, ny, cost + add)
                            used[a] = nil
                        end
                    end
                end
            end
            Go(1, cc, cx, cy, 0)
            if bestO and #bestO == n then order = bestO end
        end
    end
    while #order < #acts do
        local best, bd
        for i, a in ipairs(acts) do
            if not placed[a] then
                local ready = true
                for d in pairs(a.deps) do if not placed[d] then ready = false; break end end
                if ready then
                    local dd
                    if a.k == "do" and not a.wx then dd = -1
                    elseif cc and a.c == cc and a.wx then dd = (a.wx - cx) ^ 2 + (a.wy - cy) ^ 2
                    else dd = 1e12 + i end
                    if not bd or dd < bd then best, bd = a, dd end
                end
            end
        end
        if not best then break end
        placed[best] = true; order[#order + 1] = best
        if best.c then cc, cx, cy = best.c, best.wx, best.wy end
    end
    -- 같은 자리 연달아 = 한 단계
    local steps = {}
    for _, a in ipairs(order) do
        local last = steps[#steps]
        local act = { k = a.k, id = a.id, title = a.title, target = a.target, cp = a.cp }
        if last and a.ui and last.ui == a.ui and math.abs(last.x - a.x) < 2.5 and math.abs(last.y - a.y) < 2.5 then
            last.acts[#last.acts + 1] = act
        elseif last and a.k == "do" and not a.ui and not last.entrance and last.acts[#last.acts].id == a.id then
            last.acts[#last.acts + 1] = act   -- 받자마자 하기: 같은 줄
        else
            steps[#steps + 1] = { ui = a.ui, x = a.x, y = a.y, where = a.where, who = a.who, doLoc = a.doLoc, acts = { act } }
        end
    end
    if ns.BiSEntrance and #steps > 0 then
        local m, x, y = ns.BiSEntrance(key)
        if m and x then
            local d = DungeonInfo(key)
            steps[#steps + 1] = { ui = m, x = x, y = y, where = MapName(m), who = d and d.ko, acts = { { k = "enter" } }, entrance = true, inside = insideL }
        end
    end
    return steps, nTarget, excl
end

----------------------------------------------------------------------
-- 가는 방법 (폴스타처럼): 귀환석 · 비행 · 탈것/걸어서 + 어림 시간
--   비행 지점 = 비행 조련사 지도를 열 때 저장한 아는 지점 (TaxiHelp · ns.db.taxiSnap) · 없으면 세계 지도의 비행 지점
--   비행 속도 = 비행 띠가 배운 값 (ns.db.flySpeed) · 시간은 「약」
----------------------------------------------------------------------
local HEARTH = 6948
local nodeCache = {}
local function NormN(s2) return type(s2) == "string" and s2:gsub("[%s%p]", ""):lower() or "" end
local function ShortN(n) return type(n) == "string" and (n:match("^(.-)%s*%(") or n:match("^[^,]+") or n) or "?" end
local function KnownNodes(wc)
    if nodeCache[wc] then return nodeCache[wc] end
    local out = {}
    for _, snap in pairs((ns.db and ns.db.taxiSnap) or {}) do
        for _, nd in ipairs(snap.nodes or {}) do
            if nd.w and nd.w[1] == wc and nd.w[2] then out[#out + 1] = { name = nd.short or ShortN(nd.name), full = nd.name, c = wc, x = nd.w[2], y = nd.w[3], known = true } end
        end
    end
    if #out == 0 and C_TaxiMap and C_TaxiMap.GetTaxiNodesForMap then
        local myF = (UnitFactionGroup("player") == "Horde") and 1 or 2
        for _, cm in ipairs({ 1414, 1415 }) do
            local ok, list = pcall(C_TaxiMap.GetTaxiNodesForMap, cm)
            if ok and type(list) == "table" then
                for _, n in ipairs(list) do
                    if n.name and n.position and (n.faction == nil or n.faction == 0 or n.faction == myF) and n.state ~= 2 then
                        local c, x, y = WPos(cm, n.position.x * 100, n.position.y * 100)
                        if c == wc then out[#out + 1] = { name = ShortN(n.name), full = n.name, c = c, x = x, y = y } end
                    end
                end
            end
        end
    end
    nodeCache[wc] = out
    return out
end
local tev = CreateFrame("Frame"); pcall(tev.RegisterEvent, tev, "TAXIMAP_CLOSED")
tev:SetScript("OnEvent", function() C_Timer.After(0.5, function() wipe(nodeCache) end) end)
local function D2(a, b) return math.sqrt((a.x - b.x) ^ 2 + (a.y - b.y) ^ 2) end
local function Nearest(list, p)
    local best, bd
    for _, n in ipairs(list) do local d = D2(n, p); if not bd or d < bd then best, bd = n, d end end
    return best, bd
end
local function RideSpeed()
    local lv = UnitLevel("player") or 1
    if lv >= 40 then return 11, L("탈것") end
    return 7, L("걸어서")
end
local function Clock(t) t = math.max(0, math.floor(t + 0.5)); return ("%d:%02d"):format(math.floor(t / 60), t % 60) end
-- 거리는 르엘 퀘스트처럼 m (312m · 4.2km)
local function Yd(d) return d >= 1000 and ("%.1fkm"):format(d / 1000) or ("%dm"):format(d) end
-- 귀환석: 묶은 곳 이름 → 비행 지점 이름으로 자리 찾기 · 재사용 대기 중이거나 없으면 nil
local function HearthSpot()
    if not (GetBindLocation and (GetItemCount and GetItemCount(HEARTH) or 0) > 0) then return end
    local cdf = (C_Container and C_Container.GetItemCooldown) or GetItemCooldown
    if cdf then local st, dur = cdf(HEARTH); if st and dur and st > 0 and (st + dur - GetTime()) > 60 then return end end
    local bind = NormN(GetBindLocation())
    if bind == "" then return end
    for _, wc in ipairs({ 0, 1 }) do
        for _, n in ipairs(KnownNodes(wc)) do
            local nn, nf = NormN(n.name), NormN(n.full)
            if nn:find(bind, 1, true) or bind:find(nn, 1, true) or nf:find(bind, 1, true) then return { c = n.c, x = n.x, y = n.y, name = GetBindLocation() } end
        end
    end
end
-- 구간 조각(seg) = { kind = walk · fly · boat · hearth · far, text, to = {c, x, y}, t }
--   같은 대륙: 탈것/걸어서 · 아는 비행 지점 · (훨씬 빠르면) 귀환석
-- 지역 사이 길목 (르엘이 직접 만든 자료): { 지역 A, 지역 B, 좌표 기준 지도, x, y, 이름 }
--   다른 지역으로 걸어갈 때는 직선이 아니라 이 길목들을 거쳐 가는 거리로 재요 (산 · 강으로 막힌 곳)
local GW = { list = {
    -- 칼림도어
    { 1411, 1454, 1411, 45.5, 12.0, "오그리마 정문" },
    { 1411, 1413, 1413, 62.5, 19.5, "남부분노 강 다리" },
    { 1412, 1456, 1412, 39.5, 27.0, "썬더 블러프 승강기" },
    { 1412, 1413, 1413, 41.5, 58.5, "멀고어 길목" },
    { 1413, 1440, 1413, 48.5, 5.5, "잿빛 골짜기 남쪽 길" },
    { 1413, 1442, 1413, 35.5, 27.5, "돌발톱 산맥 길목" },
    { 1413, 1445, 1413, 50.5, 77.5, "먼지진흙 습지대 길" },
    { 1413, 1441, 1413, 44.0, 91.0, "버섯구름 봉우리 승강기" },
    { 1442, 1440, 1442, 78.0, 43.0, "탈론딥 통로" },
    { 1442, 1443, 1443, 53.5, 4.5, "잿더미 골짜기 길" },
    { 1443, 1444, 1444, 44.5, 8.0, "쌍둥이 바위산 길" },
    { 1444, 1441, 1444, 88.5, 43.0, "페랄라스 동쪽 길" },
    { 1441, 1446, 1446, 51.5, 21.0, "타나리스 북쪽 고개" },
    { 1446, 1449, 1446, 27.0, 52.0, "운고로 내리막길" },
    { 1449, 1451, 1449, 29.0, 22.0, "실리더스 길" },
    { 1440, 1439, 1440, 29.0, 13.5, "어둠의 해안 길" },
    { 1440, 1448, 1440, 55.5, 29.0, "악령의 숲 남쪽 길" },
    { 1440, 1447, 1440, 94.0, 48.0, "아즈샤라 길" },
    { 1448, 1452, 1448, 65.0, 8.0, "나무구렁 요새" },
    { 1448, 1450, 1448, 65.0, 8.5, "나무구렁 요새" },
    { 1438, 1457, 1438, 36.0, 54.0, "다르나서스 입구" },
    -- 동부 왕국
    { 1420, 1458, 1420, 61.5, 65.0, "언더시티 입구" },
    { 1420, 1421, 1421, 67.5, 5.0, "은빛소나무 숲 북쪽 길" },
    { 1420, 1422, 1420, 83.0, 69.0, "보루" },
    { 1421, 1424, 1424, 14.0, 47.0, "힐스브래드 서쪽 길" },
    { 1424, 1416, 1416, 47.0, 82.0, "알터랙 남쪽 길" },
    { 1424, 1417, 1417, 20.0, 29.0, "소라딘의 성벽" },
    { 1424, 1425, 1425, 6.5, 45.5, "동부 내륙지 길" },
    { 1416, 1422, 1422, 44.0, 86.0, "안돌할 남쪽 길" },
    { 1422, 1423, 1422, 69.5, 50.0, "쏜드로릴 강 다리" },
    { 1417, 1437, 1437, 51.0, 9.0, "탄돌 교각" },
    { 1437, 1432, 1432, 25.5, 10.5, "던 알가즈" },
    { 1432, 1426, 1426, 86.0, 51.0, "남부 관문 통로" },
    { 1432, 1418, 1432, 46.5, 77.0, "황야의 땅 북쪽 길" },
    { 1426, 1455, 1426, 53.0, 35.0, "아이언포지 정문" },
    { 1418, 1427, 1418, 4.5, 61.0, "이글거리는 협곡 길" },
    { 1427, 1428, 1427, 35.0, 84.0, "검은바위 산" },
    { 1428, 1433, 1433, 47.0, 14.0, "붉은마루 북쪽 길" },
    { 1433, 1429, 1429, 93.0, 72.0, "세 갈래 길" },
    { 1433, 1431, 1431, 92.0, 11.0, "그늘숲 동쪽 다리" },
    { 1429, 1453, 1429, 32.0, 50.0, "스톰윈드 정문" },
    { 1429, 1436, 1429, 21.0, 80.0, "서부 몰락지대 다리" },
    { 1429, 1431, 1431, 45.0, 12.0, "그늘숲 북쪽 다리" },
    { 1436, 1431, 1431, 8.0, 63.0, "그늘숲 서쪽 다리" },
    { 1431, 1434, 1434, 39.0, 3.0, "가시덤불 북쪽 길" },
    { 1431, 1430, 1431, 91.5, 41.0, "저승바람 고개 서쪽" },
    { 1430, 1435, 1435, 4.0, 36.0, "슬픔의 늪 서쪽 길" },
    { 1435, 1419, 1419, 52.0, 10.0, "저주받은 땅 길" },
} }
-- 길목 자리(세계 좌표)와 길목끼리 가장 짧은 거리 (한 번만)
function GW.Build()
    if GW.g then return end
    local g = {}
    for _, r in ipairs(GW.list) do
        local c, x, y = WPos(r[3], r[4], r[5])
        if c then g[#g + 1] = { za = r[1], zb = r[2], c = c, x = x, y = y, name = r[6] } end
    end
    local n = #g
    local sp, nx = {}, {}
    for i = 1, n do
        sp[i], nx[i] = {}, {}
        for j = 1, n do
            local gi, gj = g[i], g[j]
            if i == j then sp[i][j] = 0
            elseif gi.c == gj.c and (gi.za == gj.za or gi.za == gj.zb or gi.zb == gj.za or gi.zb == gj.zb) then
                sp[i][j] = D2(gi, gj); nx[i][j] = j
            end
        end
    end
    for k = 1, n do for i = 1, n do
        local ik = sp[i][k]
        if ik then for j = 1, n do
            local kj = sp[k][j]
            if kj and (not sp[i][j] or ik + kj < sp[i][j]) then sp[i][j] = ik + kj; nx[i][j] = nx[i][k] end
        end end
    end end
    GW.g, GW.sp, GW.nx = g, sp, nx
end
-- 이 자리가 어느 지역 지도인지 (비행 지점 · 귀환 자리처럼 지도를 모르는 자리)
function GW.ZoneOf(p)
    if p.ui then return p.ui end
    if p.zone ~= nil then return p.zone or nil end
    p.zone = false
    local cm = p.c == 1 and 1414 or p.c == 0 and 1415 or nil
    if cm and C_Map.GetMapPosFromWorldPos and C_Map.GetMapInfoAtPosition and CreateVector2D then
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, p.c, CreateVector2D(p.x, p.y), cm)
        if ok and pos then
            local ok2, info = pcall(C_Map.GetMapInfoAtPosition, cm, pos.x, pos.y)
            if ok2 and type(info) == "table" and info.mapID and info.mapID ~= cm then p.zone = info.mapID end
        end
    end
    return p.zone or nil
end
-- 걸어서 a → b: 거리 · 거쳐 갈 길목들 (같은 지역이거나 길목을 모르면 직선)
function GW.Walk(a, b)
    local d = D2(a, b)
    local za, zb = GW.ZoneOf(a), GW.ZoneOf(b)
    if not za or not zb or za == zb then return d end
    GW.Build()
    local g, sp = GW.g, GW.sp
    local bi, bj, bd
    for i, gi in ipairs(g) do
        if gi.c == a.c and (gi.za == za or gi.zb == za) then
            local da = D2(a, gi)
            for j, gj in ipairs(g) do
                if (gj.za == zb or gj.zb == zb) and sp[i][j] then
                    local t = da + sp[i][j] + D2(gj, b)
                    if not bd or t < bd then bi, bj, bd = i, j, t end
                end
            end
        end
    end
    if not bd then return d * 1.3, nil, true end   -- 길목을 모르는 지역: 직선에 조금 얹어요
    local via, k, guard = {}, bi, 0
    while k and guard < 40 do
        via[#via + 1] = g[k]
        if k == bj then break end
        k = GW.nx[k][bj]; guard = guard + 1
    end
    return bd, via
end
-- 걷는 시간: 길은 직선보다 조금 돌아가요
local function WalkT(d, rs) return d * (d > 500 and 1.2 or 1) / rs end
-- 걷기 조각 글: 「걸어서 4.6km · 탈론딥 통로 지나서」
function GW.Text(rn, d, via)
    local t = rn .. " " .. Yd(d)
    if via and via[1] then
        local names, seen = {}, {}
        for _, v in ipairs(via) do if not seen[v.name] and #names < 2 then seen[v.name] = true; names[#names + 1] = L(v.name) end end
        t = t .. " · " .. (L("%s 지나서")):format(table.concat(names, " → "))
    end
    return t
end
local function Same(a, b, state, segs)
    local rs, rn = RideSpeed()
    local fs = (ns.db and ns.db.flySpeed) or 20
    local d, via = GW.Walk(a, b)
    local best = WalkT(d, rs)
    local plan, alt
    local nodes = KnownNodes(a.c)
    if #nodes > 1 and d > 500 then
        -- 탈 곳 = 걸어서 가장 가까운 아는 지점 · 내릴 곳 = 아는 지점을 다 견줘요
        local nA, dA, viaA
        for _, n in ipairs(nodes) do
            local dn, vn = GW.Walk(a, n)
            if not dA or dn < dA then nA, dA, viaA = n, dn, vn end
        end
        local bestT, nearB, nearD
        for _, nB in ipairs(nodes) do
            if nA and nB ~= nA then
                local dB, viaB = GW.Walk(nB, b)
                if not nearD or dB < nearD then nearB, nearD = nB, dB end
                local ft = D2(nA, nB) / fs * 1.15
                local tt = WalkT(dA, rs) + ft + WalkT(dB, rs) + 15
                if tt < best * 0.9 and (not bestT or tt < bestT) then bestT = tt; plan = { nA, nB, dA, ft, dB, viaA, viaB } end
            end
        end
        if plan then best = bestT end
        -- 걸어가게 됐으면 이유를 알려 줘요
        if not plan and d > 1200 then
            if nearB and nearD < d then alt = (L("가까운 아는 비행 지점: %s (거기서 %s)")):format(nearB.name, Yd(nearD))
            else alt = L("더 빠른 아는 비행 지점이 없어요") end
        end
    end
    local hb = state.hearth
    if hb and hb.c == b.c and d > 1500 then
        local th = 10 + WalkT(GW.Walk(hb, b), rs)
        if th < best * 0.7 then
            segs[#segs + 1] = { kind = "hearth", text = L("귀환석") .. " → " .. hb.name, short = hb.name, stop = hb.name, to = { c = hb.c, x = hb.x, y = hb.y }, t = 10 }
            state.hearth = nil
            return 10 + Same(hb, b, state, segs)
        end
    end
    if plan then
        local nA, nB = plan[1], plan[2]
        if plan[3] > 60 then segs[#segs + 1] = { kind = "walk", text = (L("비행 조련사까지 %s")):format(rn) .. " (" .. nA.name .. ")", short = Yd(plan[3]), stop = nA.name, to = { c = nA.c, x = nA.x, y = nA.y }, t = WalkT(plan[3], rs), via = plan[6] } end
        segs[#segs + 1] = { kind = "fly", text = (L("비행 %s → %s · 약 %s")):format(nA.name, nB.name, Clock(plan[4])) .. (nA.known and "" or (" · " .. L("모르는 지점일 수 있어요"))), short = nB.name, stop = nB.name, to = { c = nB.c, x = nB.x, y = nB.y }, t = plan[4] }
        if plan[5] > 60 then segs[#segs + 1] = { kind = "walk", text = GW.Text(rn, plan[5], plan[7]), short = Yd(plan[5]), to = { c = b.c, x = b.x, y = b.y }, t = WalkT(plan[5], rs), via = plan[7] } end
    else
        segs[#segs + 1] = { kind = "walk", text = GW.Text(rn, d, via), short = Yd(d), to = { c = b.c, x = b.x, y = b.y }, t = WalkT(d, rs), via = via, alt = alt }
    end
    return best
end
-- 다른 대륙: 귀환석 · 배 · 비행선 (르엘 비행 지도 도우미의 노선) 중 가장 빠른 것
local function Cross(a, b, state, segs)
    local opts = {}
    local hb = state.hearth
    if hb and hb.c == b.c then
        local tmp = { hearth = nil }
        opts[#opts + 1] = { t = 10 + Same(hb, b, tmp, {}), hearth = hb }
    end
    local PORTS, BOATS, PortW
    if ns.TaxiTransports then PORTS, BOATS, PortW = ns.TaxiTransports() end
    if BOATS and PortW then
        local my = (UnitFactionGroup("player") == "Horde") and "H" or "A"
        for _, bl in ipairs(BOATS) do
            if bl[3] == my or bl[3] == "N" then
                local A, B = PortW(bl[1]), PortW(bl[2])
                if A and B and A[1] == a.c and B[1] == b.c then
                    local pa, pb = { c = A[1], x = A[2], y = A[3] }, { c = B[1], x = B[2], y = B[3] }
                    local t1 = Same(a, pa, { hearth = state.hearth }, {})
                    local t2 = Same(pb, b, {}, {})
                    opts[#opts + 1] = { t = t1 + bl[4] + t2, boat = bl, pa = pa, pb = pb }
                end
            end
        end
    end
    local best
    for _, o in ipairs(opts) do if not best or o.t < best.t then best = o end end
    if not best then
        segs[#segs + 1] = { kind = "far", text = L("배 · 비행선으로 다른 대륙"), short = L("다른 대륙") }
        return nil
    end
    if best.hearth then
        segs[#segs + 1] = { kind = "hearth", text = L("귀환석") .. " → " .. best.hearth.name, short = best.hearth.name, stop = best.hearth.name, to = { c = best.hearth.c, x = best.hearth.x, y = best.hearth.y }, t = 10 }
        state.hearth = nil
        return 10 + Same(best.hearth, b, state, segs)
    end
    local bl = best.boat
    local from, to = PORTS[bl[1]], PORTS[bl[2]]
    local t1 = Same(a, best.pa, state, segs)
    -- 마지막 걷기 조각 글을 「타는 곳까지」로
    local last = segs[#segs]
    if last and last.kind == "walk" then last.text = last.text .. " · " .. (L("%s 타는 곳")):format(from[4]); last.stop = from[5] end
    local zep = from[4]:find("비행선", 1, true)
    segs[#segs + 1] = { kind = "boat", zep = zep and true or false, text = (L(zep and "비행선 타기 → %s · 약 %s" or "배 타기 → %s · 약 %s")):format(to[5], Clock(bl[4])), short = to[5], stop = to[5], to = { c = best.pb.c, x = best.pb.x, y = best.pb.y }, t = bl[4] }
    local t2 = Same(best.pb, b, state, segs)
    return t1 + bl[4] + t2
end
-- 한 구간 a → b: 조각들 · 시간(모르면 nil) · 거리(같은 대륙일 때)
local function Leg(a, b, state)
    local segs = {}
    local t
    if a.c ~= b.c then t = Cross(a, b, state, segs)
    else t = Same(a, b, state, segs) end
    local legs = {}
    for _, sg in ipairs(segs) do legs[#legs + 1] = sg.text end
    return legs, t, (a.c == b.c) and D2(a, b) or nil, segs
end
-- 지금 자리에서 남은 단계마다 가는 방법 (2초 캐시 · 비행 중엔 그대로)
local planCache = { t = 0 }
local function Plan(R)
    if planCache.R == R and planCache.i == R.i and (GetTime() - planCache.t < 2 or (UnitOnTaxi and UnitOnTaxi("player"))) then return planCache.p end
    pcall(DoFill, R)
    local out = { total = 0, yd = 0 }
    local pc, px, py = PlayerW()
    local cur = pc and { c = pc, x = px, y = py, ui = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player") or nil } or nil
    local state = { hearth = HearthSpot() }
    for k = R.i, #R.steps do
        local st = R.steps[k]
        local c, x, y
        if st.ui then c, x, y = WPos(st.ui, st.x, st.y) end
        if c and cur then
            local legs, t, d, segs = Leg(cur, { c = c, x = x, y = y, ui = st.ui }, state)
            out[k] = { legs = legs, t = t, segs = segs, to = { c = c, x = x, y = y } }
            for _, sg in ipairs(segs) do if sg.alt then out[k].alt = sg.alt end end
            if t then out.total = out.total + t else out.unknown = true end
            if d then out.yd = out.yd + d end
            cur = { c = c, x = x, y = y, ui = st.ui }
        end
    end
    -- 지금 갈 곳 = 지금 단계의 첫 조각 끝 (비행 조련사 · 타는 곳 · 퀘 주는 사람)
    local p1 = out[R.i]
    local sg = p1 and p1.segs and p1.segs[1]
    out.target = (sg and sg.via and sg.via[1] and { c = sg.via[1].c, x = sg.via[1].x, y = sg.via[1].y }) or (sg and sg.to) or (p1 and p1.to)
    out.targetText = sg and sg.text
    planCache = { R = R, i = R.i, t = GetTime(), p = out }
    return out
end
-- 세계 좌표 → 지도 % (그 지도 밖이면 0~100 밖)
local function MapXY(w, m)
    if not (w and m and C_Map.GetMapPosFromWorldPos and CreateVector2D) then return end
    local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, w.c, CreateVector2D(w.x, w.y), m)
    if ok and pos then return pos.x * 100, pos.y * 100 end
end
-- 르엘 퀘스트 지도 점선: 지금 단계의 조각 끝들 → 다음 단계들
local function Points(R, m)
    local plan = Plan(R)
    local out = {}
    local p1 = plan[R.i]
    if p1 and p1.segs then
        for _, sg in ipairs(p1.segs) do
            for _, v in ipairs(sg.via or {}) do
                local vx, vy = MapXY(v, m)
                if vx then out[#out + 1] = { vx, vy, R.i, false, { title = L(v.name) } } end
            end
            if sg.to and sg.kind ~= "hearth" then
                local x, y = MapXY(sg.to, m)
                if x then out[#out + 1] = { x, y, R.i, false, { title = sg.text } } end
            end
        end
    end
    for k = R.i + 1, math.min(#R.steps, R.i + 3) do
        local pk = plan[k]
        if pk and pk.to then
            local x, y = MapXY(pk.to, m)
            if x then out[#out + 1] = { x, y, k, false, { title = ns.DQStepText and ns.DQStepText(R.steps[k]) or "" } } end
        end
    end
    return out
end
-- 게임 길 표시도 「지금 갈 곳」으로 (지도 밖이면 대륙 지도에)
local function SetWPWorld(w)
    if not (w and C_Map.SetUserWaypoint and UiMapPoint) then return end
    local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local tries = {}
    for _ = 1, 4 do if m then tries[#tries + 1] = m; local i = C_Map.GetMapInfo(m); m = i and i.parentMapID end end
    tries[#tries + 1] = 1414; tries[#tries + 1] = 1415
    for _, mm in ipairs(tries) do
        local x, y = MapXY(w, mm)
        if x and x >= 0 and x <= 100 and y >= 0 and y <= 100 and C_Map.CanSetUserWaypointOnMap(mm) then
            C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(mm, x / 100, y / 100))
            if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
            return true
        end
    end
end

-- 아직 남은 일: 다른 곳에 보고할 완료 퀘 (이 길에 없는 것) · 그 보고 NPC가 길 위 지역이면 「가는 길에」
local function Pending(R)
    local inRoute = {}
    for _, st in ipairs(R.steps) do for _, a in ipairs(st.acts or {}) do if a.id then inRoute[a.id] = true end end end
    local uis = {}
    for _, st in ipairs(R.steps) do if st.ui then uis[st.ui] = true end end
    local out = { n = 0, onWay = 0, list = {} }
    if not (C_QuestLog and C_QuestLog.GetNumQuestLogEntries) then return out end
    local db = QDB()
    for i = 1, C_QuestLog.GetNumQuestLogEntries() or 0 do
        local info = C_QuestLog.GetInfo(i)
        local id = info and not info.isHeader and info.questID
        if id and not inRoute[id] and C_QuestLog.IsComplete and C_QuestLog.IsComplete(id) then
            local where, way
            local f = db and Finisher(db, id, {})
            if f and f.area then
                where = AreaName(f.area)
                local ui = UiOf(f.area)
                way = ui and uis[ui] or false
            end
            out.n = out.n + 1
            if way then out.onWay = out.onWay + 1 end
            out.list[#out.list + 1] = { title = info.title, where = where, who = f and f.name, way = way }
        end
    end
    return out
end

-- 따라가기 상태 (다시 불러와도 이어서): ns.db.dqRoute = { key, name, i, steps }
local nav
local function RDB() return ns.db end
local function ActDone(a)
    if a.k == "enter" then return IsInInstance and select(1, IsInInstance()) and true or false end
    if a.k == "accept" then return InLog(a.id) or Done(a.id) end
    if a.k == "turnin" then return Done(a.id) end
    if a.k == "do" then return Done(a.id) or (InLog(a.id) and C_QuestLog.IsComplete and C_QuestLog.IsComplete(a.id)) or false end
    return true
end
local function StepDone(st)
    for _, a in ipairs(st.acts or {}) do if not ActDone(a) then return false end end
    return true
end
local function SetWP(st)
    if not (st and st.ui and st.x) then return end
    if C_Map.CanSetUserWaypointOnMap and C_Map.CanSetUserWaypointOnMap(st.ui) and UiMapPoint then
        C_Map.SetUserWaypoint(UiMapPoint.CreateFromCoordinates(st.ui, st.x / 100, st.y / 100))
        if C_SuperTrack and C_SuperTrack.SetSuperTrackedUserWaypoint then C_SuperTrack.SetSuperTrackedUserWaypoint(true) end
    end
end
local VERB = { accept = "받기", ["do"] = "하기", turnin = "보고" }
local VERB_EN = { accept = "pick up", ["do"] = "do", turnin = "turn in" }
local function ActText(a)
    if a.k == "enter" then return L("던전 입구") end
    local en = ns.EnOn and ns.EnOn()
    return "「" .. (a.title or "?") .. "」 " .. ((en and VERB_EN or VERB)[a.k] or "")
end
-- 같은 일끼리 묶어서: 「A」 · 「B」 받기 / 「C」 보고
local function StepText(st)
    local en = ns.EnOn and ns.EnOn()
    local order, by = {}, {}
    for _, a in ipairs(st.acts or {}) do
        if a.k == "enter" then return L("던전 입구") end
        if not ActDone(a) or #st.acts == 1 then
            if not by[a.k] then by[a.k] = {}; order[#order + 1] = a.k end
            table.insert(by[a.k], "「" .. (a.title or "?") .. "」")
        end
    end
    local t = {}
    for _, k in ipairs(order) do t[#t + 1] = table.concat(by[k], " · ") .. " " .. ((en and VERB_EN or VERB)[k] or "") end
    return table.concat(t, " / ")
end
ns.DQActText, ns.DQActDone, ns.DQStepText = ActText, ActDone, StepText
function ns.DQVerb(k) return ((ns.EnOn and ns.EnOn()) and VERB_EN or VERB)[k] or k end
-- 연퀘 위치: 「연퀘 1/2」 (단계에 사슬 퀘가 있으면)
function ns.DQStepChain(st)
    for _, a in ipairs(st and st.acts or {}) do
        if a.cp and not ActDone(a) then return (L("연퀘 %d/%d")):format(a.cp[1], a.cp[2]) end
    end
end

local NavPaint
local function NavBuild()
    local U = ns.DUI
    nav = CreateFrame("Frame", "LeelDungeon_QuestNav", UIParent)
    nav:SetSize(380, 52); nav:SetFrameStrata("MEDIUM"); nav:SetClampedToScreen(true); nav:SetMovable(true); nav:EnableMouse(true)
    nav:RegisterForDrag("LeftButton")
    nav:SetScript("OnDragStart", nav.StartMoving)
    nav:SetScript("OnDragStop", function(self) self:StopMovingOrSizing(); local p, _, _, x, y = self:GetPoint(); ns.db.dqNavPos = { p, x, y } end)
    local pos = ns.db and ns.db.dqNavPos
    if pos then nav:SetPoint(pos[1], UIParent, pos[1], pos[2], pos[3]) else nav:SetPoint("TOP", UIParent, "TOP", 0, -150) end
    U.Box(nav, { 0.07, 0.055, 0.04 }, { 0.79, 0.59, 0.24 }, 0.9, 0.93)
    nav.n = U.Font(nav, 11, GOLD); nav.n:SetPoint("TOPLEFT", 10, -8)
    nav.d = U.Font(nav, 11, { 0.62, 0.89, 0.75 }); nav.d:SetPoint("LEFT", nav.n, "RIGHT", 8, 0)
    nav.t = U.Font(nav, 12.5, TXT); nav.t:SetPoint("TOPLEFT", 10, -27); nav.t:SetPoint("RIGHT", nav, "RIGHT", -104, 0)
    nav.nx = U.Btn(nav, L("다음"), false, 44); nav.nx:SetHeight(20); nav.nx:SetPoint("RIGHT", -52, 0)
    nav.x = U.Btn(nav, L("끝"), false, 40); nav.x:SetHeight(20); nav.x:SetPoint("RIGHT", -8, 0)
    nav.nx:SetScript("OnClick", function() local R = ns.db.dqRoute; if R then R.i = R.i + 1; NavPaint(true) end end)
    nav.x:SetScript("OnClick", function() ns.DQNavStop() end)
    local acc = 0
    nav:SetScript("OnUpdate", function(self, el)
        acc = acc + el; if acc < 0.5 then return end; acc = 0
        local dist = C_Navigation and C_Navigation.GetDistance and C_Navigation.GetDistance()
        self.d:SetText((dist and dist > 0) and ("%dm"):format(dist) or "")
    end)
end
function NavPaint(setWP)
    local R = ns.db and ns.db.dqRoute
    if not R then if nav then nav:Hide() end return end
    -- 이미 된 단계는 건너뛰어요
    while R.steps[R.i] and StepDone(R.steps[R.i]) do R.i = R.i + 1; setWP = true end
    local st = R.steps[R.i]
    if not st then
        ns.db.dqRoute = nil
        if nav then nav:Hide() end
        if ns.PillToast then ns.PillToast(L("받으러 가는 길을 다 왔어요"), "hb_bag") end
        if _G.LeelQuestRefresh then pcall(_G.LeelQuestRefresh) end
        return
    end
    do
        local okP, plan = pcall(Plan, R)
        local tg = okP and plan and plan.target
        local key = tg and ("%d:%d:%d"):format(tg.c, tg.x, tg.y) or ("s" .. R.i)
        if R.wpKey ~= key then
            R.wpKey = key
            if not (tg and SetWPWorld(tg)) then SetWP(st) end
        end
    end
    -- 르엘 퀘스트 추적 창이 보이면 그쪽 「던전 준비」 모드로 (이 작은 띠는 숨겨요)
    if _G.LeelQuestTrackerShown and _G.LeelQuestTrackerShown() then
        if nav then nav:Hide() end
        if _G.LeelQuestRefresh then pcall(_G.LeelQuestRefresh) end
        return
    end
    if not nav then NavBuild() end
    nav.n:SetText((L("%s 가기 전 · %d / %d")):format(R.name or "", R.i, #R.steps))
    nav.t:SetText((st.where or L("목표 하기")) .. (st.who and (" · " .. st.who) or "") .. "  —  " .. StepText(st))
    nav:Show()
end
-- 르엘 퀘스트(Leel Quest) 추적 창 「던전 준비」 모드가 읽어 가요
_G.LeelDungeonPrep = function()
    local R = ns.db and ns.db.dqRoute
    if not (R and R.steps and R.steps[R.i]) then return end
    local okP, plan = pcall(Plan, R)
    local okE, pend = pcall(Pending, R)
    return { name = R.name, i = R.i, n = #R.steps, steps = R.steps, text = StepText, done = StepDone, actText = ActText, actDone = ActDone,
        plan = okP and plan or nil, pending = okE and pend or nil, excl = R.excl, clock = Clock, yd = Yd,
        verb = function(k) return ((ns.EnOn and ns.EnOn()) and VERB_EN or VERB)[k] or k end,
        -- 「하기」가 뭘 하라는 건지: 받은 퀘면 게임의 남은 목표 줄, 아니면 Questie 의 할 일 글
        todo = function(a)
            if not a or a.k ~= "do" or not a.id then return end
            if C_QuestLog and C_QuestLog.GetQuestObjectives then
                local ok, o = pcall(C_QuestLog.GetQuestObjectives, a.id)
                if ok and type(o) == "table" then
                    local t = {}
                    for _, x in ipairs(o) do
                        if x and not x.finished and type(x.text) == "string" and x.text ~= "" then t[#t + 1] = x.text end
                    end
                    if #t > 0 then return table.concat(t, " · ") end
                end
            end
            local db = QDB()
            local ot = db and QS(db, a.id, "objectivesText")
            if type(ot) == "table" and ot[1] then return table.concat(ot, " ") end
        end,
        target = okP and plan and plan.target or nil,
        points = function(m) local ok2, v = pcall(Points, R, m); return ok2 and v or {} end,
        next = function() R.i = R.i + 1; NavPaint(true) end, stop = function() ns.DQNavStop() end }
end
function ns.DQNavStart(key, steps, excl)
    local d = DungeonInfo(key)
    ns.db.dqRoute = { key = key, name = d and d.ko or key, i = 1, steps = steps, excl = excl, ver = 3 }
    NavPaint(true)
end
function ns.DQNavStop()
    if ns.db then ns.db.dqRoute = nil end
    if nav then nav:Hide() end
    if C_Map.ClearUserWaypoint then pcall(C_Map.ClearUserWaypoint) end
    if _G.LeelQuestRefresh then pcall(_G.LeelQuestRefresh) end
end
-- 작은 띠는 르엘 퀘스트 추적 창이 안 보일 때만: 1초마다 확인 (다시 불러올 때 추적 창이 늦게 떠도 겹치지 않게)
C_Timer.NewTicker(1, function()
    local R = ns.db and ns.db.dqRoute
    if not R then if nav and nav:IsShown() then nav:Hide() end return end
    -- 예전 계산으로 짠 길은 버려요 (상대 진영 퀘가 섞여 있을 수 있어요)
    if R.ver ~= 3 then
        ns.DQNavStop()
        print("|cfff2b3c2[" .. L("르엘 던전") .. "]|r " .. L("길 계산이 바뀌어서 따라가던 길을 지웠어요 · [받으러 가는 길]을 다시 눌러 주세요"))
        return
    end
    local trkOn = _G.LeelQuestTrackerShown and _G.LeelQuestTrackerShown()
    if trkOn then
        if nav and nav:IsShown() then nav:Hide(); if _G.LeelQuestRefresh then pcall(_G.LeelQuestRefresh) end end
    elseif not (nav and nav:IsShown()) then
        pcall(NavPaint)
    end
end)
local nev = CreateFrame("Frame")
nev:RegisterEvent("PLAYER_LOGIN"); nev:RegisterEvent("QUEST_ACCEPTED"); nev:RegisterEvent("PLAYER_ENTERING_WORLD")
nev:RegisterEvent("QUEST_LOG_UPDATE")
pcall(nev.RegisterEvent, nev, "QUEST_TURNED_IN")
nev:SetScript("OnEvent", function(_, ev)
    if not (ns.db and ns.db.dqRoute) then return end
    C_Timer.After(ev == "PLAYER_LOGIN" and 2 or 0.3, function() pcall(NavPaint, true) end)
end)

-- 길 보기 (오른쪽 칸 안)
local rv
local function RouteView(bb, key)
    local U = ns.DUI
    if not rv then
        rv = CreateFrame("Frame", nil, bb)
        rv:SetPoint("TOPLEFT", 6, -34); rv:SetPoint("BOTTOMRIGHT", -6, 40)
        rv:SetFrameLevel(bb:GetFrameLevel() + 5)
        U.Box(rv, { 0.085, 0.07, 0.055 }, { 0.24, 0.19, 0.12 }, 1, 1)
        rv.h = U.Font(rv, 13, GOLD); rv.h:SetPoint("TOPLEFT", 8, -8)
        rv.msg = U.Font(rv, 12, DIM); rv.msg:SetPoint("TOP", 0, -60); rv.msg:SetWidth(240); rv.msg:SetWordWrap(true); rv.msg:SetJustifyH("CENTER")
        rv.rows = {}
        for i = 1, 10 do
            local r = CreateFrame("Frame", nil, rv); r:SetHeight(40)
            r:SetPoint("TOPLEFT", 4, -30 - (i - 1) * 42); r:SetPoint("TOPRIGHT", -4, -30 - (i - 1) * 42)
            r.dot = r:CreateTexture(nil, "ARTWORK"); r.dot:SetTexture("Interface\\AddOns\\LeelMap\\media\\circle"); r.dot:SetSize(20, 20); r.dot:SetPoint("TOPLEFT", 4, -2)
            r.dot:SetVertexColor(0.165, 0.11, 0.07, 1)
            r.rim = r:CreateTexture(nil, "OVERLAY"); r.rim:SetTexture("Interface\\AddOns\\LeelMap\\media\\med_rim"); r.rim:SetPoint("TOPLEFT", r.dot, -2, 2); r.rim:SetPoint("BOTTOMRIGHT", r.dot, 2, -2)
            r.num = U.Font(r, 11, { 1, 0.906, 0.64 }); r.num:SetPoint("CENTER", r.dot, "CENTER", 0, 0); r.num:SetJustifyH("CENTER")
            r.a = U.Font(r, 12, TXT); r.a:SetPoint("TOPLEFT", 32, -2); r.a:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            r.b = U.Font(r, 10.5, { 0.6, 0.55, 0.45 }); r.b:SetPoint("TOPLEFT", 32, -20); r.b:SetPoint("RIGHT", r, "RIGHT", -4, 0)
            rv.rows[i] = r
        end
        rv.back = U.Btn(rv, L("목록으로"), false, 70); rv.back:SetHeight(20); rv.back:SetPoint("BOTTOMLEFT", 6, 6)
        rv.go = U.Btn(rv, L("따라가기"), true, 80); rv.go:SetHeight(20); rv.go:SetPoint("BOTTOMRIGHT", -6, 6)
        rv.back:SetScript("OnClick", function() rv:Hide(); ns.DungeonRepaint() end)
    end
    local steps, nq, excl = ns.DQRouteBuild(key)
    steps, nq = steps or {}, nq or 0
    local d = DungeonInfo(key)
    rv.h:SetText((L("%s 가기 전 · %d단계 · 던전 퀘 %d")):format(d and d.ko or "", #steps, nq))
    rv.msg:SetShown(nq == 0); rv.msg:SetText(L("받으러 갈 퀘가 없어요"))
    rv.steps = steps
    local maxR = math.max(1, math.min(#rv.rows, math.floor(((rv:GetHeight() or 400) - 64) / 42)))
    rv.off = math.max(0, math.min(rv.off or 0, #steps - maxR))
    for i, r in ipairs(rv.rows) do
        local k = i + rv.off
        local st = steps[k]
        if not st or nq == 0 or i > maxR then r:Hide()
        else
            r.num:SetText(k)
            r.a:SetText(st.entrance and (L("던전 입구") .. " · " .. (st.who or "")) or ((st.where or L("목표 하기")) .. (st.who and (" · " .. st.who) or "")))
            r.b:SetText(st.entrance and (st.where or "") or StepText(st))
            r:Show()
        end
    end
    rv.go:SetShown(nq > 0)
    rv:EnableMouseWheel(true)
    rv:SetScript("OnMouseWheel", function(_, dlt) rv.off = math.max(0, (rv.off or 0) - dlt); RouteView(bb, key) end)
    rv.go:SetScript("OnClick", function() ns.DQNavStart(key, steps, excl); rv:Hide(); ns.DungeonRepaint() end)
    rv:Show()
end
local rbtn
function ns.DQRouteHide() if rv then rv:Hide() end; if rbtn then rbtn:Hide() end end
function ns.DQRouteButton(bb, key, nGet)
    if not rbtn then
        rbtn = ns.DUI.Btn(bb, L("받으러 가는 길"), true, 100); rbtn:SetPoint("BOTTOMRIGHT", -10, 8)
    end
    rbtn:SetScript("OnClick", function() RouteView(bb, key) end)
    rbtn:SetShown((nGet or 0) > 0)
end

----------------------------------------------------------------------
-- 새 던전 입구 자리 (자료가 없는 곳): ① 한 번 들어가면 들어가기 직전 자리를 기억 ② 게임 지도의 던전 표시에서 이름으로 찾기
--   ns.DQEntrance(key) → 지도, x, y (0~100) · 자리를 모르고 지역만 알면 지도만
----------------------------------------------------------------------
ns.DQ_ENT_ZONE = { excavationsite = 1437, alcazprison = 1445 }   -- 이름으로 확실한 지역만 (저습지 · 먼지진흙 습지대의 알카즈 섬)
-- 지금 자리를 지역 지도 기준으로: { m, x, y }
function ns.DQHere()
    local m = C_Map.GetBestMapForUnit and C_Map.GetBestMapForUnit("player")
    local p = m and C_Map.GetPlayerMapPosition and C_Map.GetPlayerMapPosition(m, "player")
    if not p then return end
    local x, y = p.x * 100, p.y * 100
    local wc, wx, wy = WPos(m, x, y)
    local z = m
    for _ = 1, 4 do
        local info = C_Map.GetMapInfo and C_Map.GetMapInfo(z)
        if not info or info.mapType == 3 or not info.parentMapID or info.parentMapID == 0 then break end
        z = info.parentMapID
    end
    local zi = C_Map.GetMapInfo and C_Map.GetMapInfo(z)
    if z ~= m and zi and zi.mapType == 3 and wc and C_Map.GetMapPosFromWorldPos then
        local ok, _, pos = pcall(C_Map.GetMapPosFromWorldPos, wc, CreateVector2D(wx, wy), z)
        if ok and pos and pos.x > 0 and pos.x < 1 and pos.y > 0 and pos.y < 1 then return { z, pos.x * 100, pos.y * 100 } end
    end
    return { m, x, y }
end
-- 게임 지도의 던전 표시를 한 번 훑어요 (두 대륙의 지역 지도 전부) · 이름 → { m, x, y }
function ns.DQEntScan()
    if ns.dqEntIdx then return ns.dqEntIdx end
    local idx, n, api = {}, 0, {}
    local function Put(name, m, pos)
        if type(name) == "string" and name ~= "" and pos and pos.x then
            local k = Norm(name)
            if not idx[k] then idx[k] = { m, pos.x * 100, pos.y * 100 }; n = n + 1 end
        end
    end
    local maps = {}
    for _, cm in ipairs({ 1414, 1415 }) do
        local ok, ch = pcall(C_Map.GetMapChildrenInfo, cm, 3, true)
        if ok and type(ch) == "table" then for _, i in ipairs(ch) do maps[#maps + 1] = i.mapID end end
    end
    for _, m in ipairs(maps) do
        if C_EncounterJournal and C_EncounterJournal.GetDungeonEntrancesForMap then
            local ok, list = pcall(C_EncounterJournal.GetDungeonEntrancesForMap, m)
            if ok and type(list) == "table" then api.ej = true; for _, e in ipairs(list) do Put(e.name, m, e.position) end end
        end
        if C_AreaPoiInfo and C_AreaPoiInfo.GetAreaPOIForMap and C_AreaPoiInfo.GetAreaPOIInfo then
            local ok, ids = pcall(C_AreaPoiInfo.GetAreaPOIForMap, m)
            if ok and type(ids) == "table" then
                api.poi = true
                for _, id in ipairs(ids) do
                    local ok2, info = pcall(C_AreaPoiInfo.GetAreaPOIInfo, m, id)
                    if ok2 and type(info) == "table" then Put(info.name, m, info.position) end
                end
            end
        end
    end
    ns.dqEntIdx = idx
    -- 점검용: 무엇을 찾았는지 저장 (르엘이 저장 파일로 확인)
    if ns.db then
        local names = {}
        for k in pairs(idx) do if #names < 60 then names[#names + 1] = k end end
        ns.db.dqEntScan = { maps = #maps, n = n, ej = api.ej or false, poi = api.poi or false, names = names }
    end
    return idx
end
function ns.DQEntrance(key)
    local learned = ns.db and ns.db.dqEntLearn and ns.db.dqEntLearn[key]
    if learned and learned[1] and learned[2] then return learned[1], learned[2], learned[3] end
    -- Questie 가 아는 던전 입구 (알카즈 감옥 등 새 던전도 들어 있어요)
    local ZD = Mod("ZoneDB")
    if ZD and ZD.GetDungeonLocation then
        for _, a in ipairs(AreasFor(key)) do
            local okZ, loc = pcall(ZD.GetDungeonLocation, ZD, a)
            local p = okZ and type(loc) == "table" and loc[1]
            if type(p) == "table" and p[1] and type(p[2]) == "number" and p[2] > 0 then
                local ui = UiOf(p[1])
                if ui then return ui, p[2], p[3] end
            end
        end
    end
    local d = DungeonInfo(key)
    if d then
        local ok, idx = pcall(ns.DQEntScan)
        if ok and type(idx) == "table" then
            for _, nm in ipairs({ d.ko, d.en }) do
                local k = Norm(nm)
                local hit = k ~= "" and idx[k]
                if not hit and k ~= "" then
                    for ik, v in pairs(idx) do if (#k >= 9 and ik:find(k, 1, true)) or (#ik >= 12 and k:find(ik, 1, true)) then hit = v; break end end
                end
                if hit then return hit[1], hit[2], hit[3] end
            end
        end
    end
    return ns.DQ_ENT_ZONE[key]
end
-- 밖에서 2초마다 자리를 적어 두고, 던전에 들어가면 그 자리를 입구로 기억해요 (자료 없는 던전만)
C_Timer.NewTicker(2, function()
    if IsInInstance and select(1, IsInInstance()) then return end
    local ok, h = pcall(ns.DQHere)
    if ok and h then ns.dqLastOut = h end
end)
ns.dqEntF = CreateFrame("Frame")
ns.dqEntF:RegisterEvent("PLAYER_ENTERING_WORLD")
ns.dqEntF:SetScript("OnEvent", function()
    C_Timer.After(1, function()
        if not (ns.db and IsInInstance and select(1, IsInInstance()) and ns.dqLastOut and GetInstanceInfo) then return end
        local inst = select(8, GetInstanceInfo())
        local LD = _G.LeelMapDungeonData or (ns.LD and ns.LD())
        for _, d in ipairs(LD and LD.dungeons or {}) do
            if d.inst and d.inst == inst then
                local e = ns.BIS_ENTRANCE and ns.BIS_ENTRANCE[d.key]
                if not (e and e[2]) then
                    ns.db.dqEntLearn = ns.db.dqEntLearn or {}
                    local was = ns.db.dqEntLearn[d.key]
                    ns.db.dqEntLearn[d.key] = { ns.dqLastOut[1], ns.dqLastOut[2], ns.dqLastOut[3] }
                    if not was then print("|cfff2b3c2[" .. L("르엘 던전") .. "]|r " .. (L("%s 입구 자리를 기억했어요")):format(d.ko or d.key)) end
                end
            end
        end
        ns.dqLastOut = nil
    end)
end)
